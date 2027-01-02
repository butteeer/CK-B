#!/usr/bin/env python3
"""
The virtual machines of CK-B: three Ubuntu nodes with a cluster made by kubeadm.

The jumphost controls them over HTTP. Nobody else can reach this port.

  GET  /status         Can virtual machines run on this computer, and which clusters are prepared?
  POST /start?state=X  Starts a cluster, or resets the running one. Answers with lines while it
                       works: "STEP prepare 1 5", "STEP machines", and at the end "OK" or "ERROR why"
  POST /stop           Turns the machines off, also in the middle of a start
  GET  /kubeconfig     Access to the running cluster. There is none in the state "empty".

A state is a saved moment of all three machines, with their disks and memory. Loading it takes
seconds and undoes everything that was done since. The first start downloads Ubuntu and
Kubernetes and makes the states, which takes some minutes.
"""

import fcntl
import hashlib
import json
import os
import platform
import shutil
import signal
import socket
import stat
import subprocess
import sys
import threading
import time
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlparse

KUBERNETES = '1.37.4'  # The version of the CKA and CKS exams
OLDER_KUBERNETES = '1.36.8'  # Where upgrades start
UBUNTU = 'https://cloud-images.ubuntu.com/minimal/releases/noble/release'
UBUNTU_IMAGE = 'ubuntu-24.04-minimal-cloudimg-amd64.img'

# Name: address, CPUs, memory in MB. kubeadm wants 2 CPUs and 2 GB for a control plane.
NODES = {
    'cp1': ('10.10.0.10', 2, 2048),
    'worker1': ('10.10.0.11', 1, 1024),
    'worker2': ('10.10.0.12', 1, 1024),
}
GATEWAY = '10.10.0.1'
BUILDER = '10.10.0.9'  # The machine that becomes the image of all nodes
ENDPOINT = 'cluster-endpoint'  # Name of the control plane, so that more of them can be added

# Machines that are made together, with the states they are saved in, and the free disk space in GB to make them
SETS = {
    'current': {'image': 'node.qcow2', 'version': KUBERNETES, 'empty': 'empty', 'cluster': 'ready', 'disk': 12},
    'older': {'image': 'older-node.qcow2', 'version': OLDER_KUBERNETES, 'empty': None, 'cluster': 'upgrade', 'disk': 8},
}
STATES = {state: name for name, one in SETS.items() for state in (one['empty'], one['cluster']) if state}

# Used by questions, and ready on every node because downloads take long
EXTRA_IMAGES = ['docker.io/library/nginx:1.27-alpine', 'docker.io/library/busybox:1.36']

SETUP = 1  # Raise this when write_seed or make_cluster change, so that everybody gets new machines

NEEDED_MB = sum(memory for _, _, memory in NODES.values()) + 300
# The access tokens in a saved cluster expire. They are renewed after a start, but until then new Pods
# wait. So an older state is saved again as soon as its tokens are new.
REFRESH_AFTER = float(os.environ.get('REFRESH_AFTER_HOURS', 12)) * 3600
# The certificates of kubeadm are valid for a year
REBUILD_AFTER = 300 * 86400

HERE = Path(__file__).resolve().parent
DATA = Path(os.environ.get('DATA', '/data'))
RUN = Path('/run/vm-cluster')
KEY = DATA / 'key'


def log(message):
    print(time.strftime('[%Y-%m-%d %H:%M:%S]'), message, flush=True)


class Problem(Exception):
    """Something that the user should read"""


class Cancelled(Exception):
    """The machines were stopped during a start, or nobody waits for it anymore"""


def source_stamp():
    """Changes with everything the saved machines are made from, so that an update makes new ones"""
    digest = hashlib.sha256(json.dumps([SETUP, KUBERNETES, OLDER_KUBERNETES, UBUNTU_IMAGE, NODES, ENDPOINT, EXTRA_IMAGES]).encode())
    for file in [HERE / 'calico.yaml', *sorted((HERE / 'guest').iterdir())]:
        digest.update(file.read_bytes())
    return digest.hexdigest()[:12]


def calico_images():
    lines = (HERE / 'calico.yaml').read_text().splitlines()
    return sorted({line.split()[-1] for line in lines if line.strip().startswith(('image:', '- image:'))})


# --- What this computer can do ---

def make_device(path, major, minor):
    """The devices are made here and not in docker-compose.yaml. There, a computer without them could not start CK-B."""
    if not os.path.exists(path):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        os.mknod(path, 0o660 | stat.S_IFCHR, os.makedev(major, minor))


def has_kvm():
    try:
        make_device('/dev/kvm', 10, 232)
        make_device('/dev/net/tun', 10, 200)
        with open('/dev/net/tun', 'rb'), open('/dev/kvm', 'rb') as kvm:
            return fcntl.ioctl(kvm, 0xAE00) == 12  # KVM_GET_API_VERSION
    except OSError:
        return False


def free_memory_mb():
    with open('/proc/meminfo') as file:
        return next(int(line.split()[1]) // 1024 for line in file if line.startswith('MemAvailable:'))


# --- The machines ---

class Machines:
    def __init__(self):
        self.lock = threading.Lock()  # Held during a whole start or stop
        self.cancelled = False
        self.commands = set()  # Running programs, to end them with a stop
        self.running = None  # Name of the set that is on
        self.state = None
        self.folder = DATA / source_stamp()
        self.can_run = platform.machine() == 'x86_64' and has_kvm()

    # Programs and connections

    def check(self):
        if self.cancelled:
            raise Cancelled()

    def call(self, command, stdin=None, timeout=60):
        """Run a program. Returns its exit code and output."""
        self.check()
        process = subprocess.Popen(command, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors='replace')
        self.commands.add(process)
        try:
            output, _ = process.communicate(stdin or '', timeout=timeout)
        except subprocess.TimeoutExpired:
            process.kill()
            output, _ = process.communicate()
            return 124, output + f'\nNo answer after {timeout} seconds'
        finally:
            self.commands.discard(process)
        self.check()
        return process.returncode, output

    def must(self, command, **options):
        code, output = self.call(command, **options)
        if code != 0:
            raise RuntimeError(f'{" ".join(map(str, command))[-300:]} failed with {code}: {output.strip()[-800:]}')
        return output

    @staticmethod
    def ssh(address, command):
        return ['ssh', '-q', '-i', str(KEY), '-o', 'BatchMode=yes', '-o', 'ConnectTimeout=3', '-o', 'StrictHostKeyChecking=no',
                '-o', 'UserKnownHostsFile=/dev/null', '-o', 'ServerAliveInterval=5', f'candidate@{address}', command]

    def guest(self, address, command, **options):
        return self.must(self.ssh(address, command), **options)

    def wait_for(self, what, test, seconds, pause=0.3):
        end = time.time() + seconds
        while time.time() < end:
            self.check()
            if test():
                return
            time.sleep(pause)
        raise RuntimeError(f'{what} took longer than {seconds} seconds')

    def wait_for_ssh(self, address, seconds=90):
        self.wait_for(f'The start of {address}', lambda: self.call(self.ssh(address, 'true'), timeout=10)[0] == 0, seconds)

    @staticmethod
    def each(action, names=NODES):
        """Do something on all machines at the same time"""
        with ThreadPoolExecutor(len(names)) as pool:
            return list(pool.map(action, names))

    # One machine

    def write_seed(self, name, address):
        """The settings that a new machine reads at its first start"""
        folder = RUN / f'seed-{name}'
        folder.mkdir(parents=True, exist_ok=True)
        hosts = ''.join(f'      {ip} {node}\n' for node, (ip, _, _) in NODES.items())
        (folder / 'meta-data').write_text(f'instance-id: {name}-1\nlocal-hostname: {name}\n')
        (folder / 'user-data').write_text(f'''#cloud-config
hostname: {name}
users:
  - name: candidate
    shell: /bin/bash
    sudo: ALL=(ALL) NOPASSWD:ALL
    ssh_authorized_keys: ["{KEY.with_suffix('.pub').read_text().strip()}"]
runcmd: [passwd --delete candidate]
write_files:
  - path: /etc/hosts
    content: |
      127.0.0.1 localhost
{hosts}      {NODES['cp1'][0]} {ENDPOINT}
''')
        # Without a fixed name for the network card, Ubuntu waits two minutes for the wrong one
        (folder / 'network-config').write_text(f'''version: 2
ethernets:
  nic:
    match: {{macaddress: "{self.mac(address)}"}}
    set-name: eth0
    addresses: [{address}/24]
    routes: [{{to: default, via: {GATEWAY}}}]
    nameservers: {{addresses: [{GATEWAY}]}}
''')
        self.must(['genisoimage', '-quiet', '-output', str(RUN / f'{name}.iso'), '-volid', 'cidata', '-joliet', '-rock',
                   *(str(folder / file) for file in ('user-data', 'meta-data', 'network-config'))])

    @staticmethod
    def mac(address):
        return f'52:54:00:10:10:{int(address.rsplit(".", 1)[1]):02x}'

    def turn_on(self, name, disk, address, cpus, memory, state=None):
        tap = f'tap-{name}'
        if not os.path.exists(f'/sys/class/net/{tap}'):
            self.must(['ip', 'tuntap', 'add', tap, 'mode', 'tap'])
            self.must(['ip', 'link', 'set', tap, 'master', 'br0', 'up'])
        if not (RUN / f'{name}.iso').exists():
            self.write_seed(name, address)
        (RUN / f'{name}.qmp').unlink(missing_ok=True)
        self.must([
            'qemu-system-x86_64', '-name', name, '-enable-kvm', '-cpu', 'host', '-smp', str(cpus), '-m', str(memory),
            '-nodefaults', '-display', 'none', '-daemonize', '-pidfile', str(RUN / f'{name}.pid'),
            '-serial', f'file:{RUN}/{name}.log', '-qmp', f'unix:{RUN}/{name}.qmp,server,nowait',
            # Only the saved states matter, and they are written completely when they are saved
            '-drive', f'file={disk},if=virtio,discard=unmap,cache=unsafe',
            '-drive', f'file={RUN}/{name}.iso,if=virtio,format=raw,readonly=on',
            '-netdev', f'tap,id=n0,ifname={tap},script=no,downscript=no', '-device', f'virtio-net-pci,netdev=n0,mac={self.mac(address)}',
            '-device', 'virtio-balloon-pci,free-page-reporting=on',
            *(['-loadvm', state] if state else []),
        ])

    @staticmethod
    def pid(name):
        try:
            number = int((RUN / f'{name}.pid').read_text())
            # A program that has ended stays in the list as "Z" until its parent notices. It still uses
            # its disk while other threads of it are left.
            is_over = Path(f'/proc/{number}/stat').read_text().rsplit(')', 1)[1].split()[0] == 'Z'
            return None if is_over and len(os.listdir(f'/proc/{number}/task')) == 1 else number
        except (OSError, ValueError):
            return None

    def turn_off(self, name):
        number = self.pid(name)
        if not number:
            return
        os.kill(number, signal.SIGKILL)
        while self.pid(name):
            time.sleep(0.05)
        (RUN / f'{name}.pid').unlink(missing_ok=True)

    def turn_all_off(self):
        self.each(self.turn_off, [*NODES, 'builder'])
        for name in SETS:
            (self.folder / name / 'in-use').unlink(missing_ok=True)
        self.running = self.state = None

    @staticmethod
    def monitor(name, *commands):
        """Send commands to the monitor of a machine. They answer nothing when they work."""
        with socket.socket(socket.AF_UNIX) as connection:
            connection.settimeout(120)
            connection.connect(str(RUN / f'{name}.qmp'))
            stream = connection.makefile('rw')
            stream.readline()

            def send(command, **arguments):
                stream.write(json.dumps({'execute': command, 'arguments': arguments}) + '\n')
                stream.flush()
                while True:
                    line = stream.readline()
                    if not line:
                        raise RuntimeError(f'{name} was turned off')
                    answer = json.loads(line)
                    if 'error' in answer:
                        raise RuntimeError(f'{name}: {answer["error"]["desc"]}')
                    if 'return' in answer:
                        return answer['return']

            send('qmp_capabilities')
            for command in commands:
                output = send('human-monitor-command', **{'command-line': command})
                if output.strip():
                    raise RuntimeError(f'{name}: {command}: {output.strip()}')

    def set_clock(self, name):
        """A loaded machine still has the time at which it was saved"""
        address = NODES[name][0]
        self.wait_for(f'{name}', lambda: self.call(self.ssh(address, f'sudo date -s @{time.time():.2f}'), timeout=10)[0] == 0, 60)

    # Saved states

    def disk(self, set_name, name):
        return self.folder / set_name / f'{name}.qcow2'

    def saved_at(self, set_name):
        try:
            return json.loads((self.folder / set_name / 'saved.json').read_text())
        except (OSError, ValueError):
            return {}

    def is_prepared(self, state):
        saved = self.saved_at(STATES[state])
        return state in saved and time.time() - saved['built'] < REBUILD_AFTER

    def save(self, folder, state):
        def one(name):
            address = NODES[name][0]
            self.guest(address, 'sync; echo 3 | sudo tee /proc/sys/vm/drop_caches > /dev/null')
            self.monitor(name, 'stop', f'savevm {state}', 'cont')
            self.set_clock(name)
        self.each(one)
        os.sync()
        file = folder / 'saved.json'
        saved = json.loads(file.read_text()) if file.exists() else {'built': time.time()}
        file.write_text(json.dumps({**saved, state: time.time()}))

    def load(self, state):
        set_name = STATES[state]
        mark = self.folder / set_name / 'in-use'
        if self.running != set_name:
            self.turn_all_off()
            mark.touch()
            self.running = set_name
            self.each(lambda name: self.turn_on(name, self.disk(set_name, name), *NODES[name], state=state))
        else:
            self.each(lambda name: self.monitor(name, f'loadvm {state}', 'cont'))
        self.state = state
        self.each(self.set_clock)
        if state == SETS[set_name]['empty']:
            return
        self.wait_for_cluster()
        if time.time() - self.saved_at(set_name)[state] > REFRESH_AFTER:
            log(f'Renewing the saved state {state}')
            self.start_test_pods()
            self.save(self.folder / set_name, state)

    def load_again(self, state):
        try:
            self.load(state)
        except RuntimeError as error:
            # For example when the computer lost its power while the state was renewed
            log(f'The saved machines are broken, they will be made again: {error}')
            self.turn_all_off()
            shutil.rmtree(self.folder / STATES[state])
            raise Problem('The virtual machines did not start. Try again, then they are made again, which takes some minutes.') from error

    def check_disks(self):
        """A computer that lost its power can leave broken disks behind. Make those again."""
        for set_name in SETS:
            if not (self.folder / set_name / 'in-use').exists():
                continue
            codes = [subprocess.run(['qemu-img', 'check', '-q', str(self.disk(set_name, name))], capture_output=True).returncode for name in NODES]
            log(f'The machines {set_name} were not turned off. Disk check: {codes}')
            if any(code not in (0, 3) for code in codes):  # 3 only means some wasted space
                shutil.rmtree(self.folder / set_name)
            else:
                (self.folder / set_name / 'in-use').unlink()

    # The cluster

    def kubectl(self, command, **options):
        return self.call(self.ssh(NODES['cp1'][0], f'sudo kubectl --kubeconfig /etc/kubernetes/admin.conf --request-timeout=5s {command}'), **options)

    def wait_for_cluster(self, seconds=120):
        def is_ready():
            code, output = self.kubectl('get nodes --no-headers', timeout=15)
            return code == 0 and [line.split()[1] for line in output.splitlines()] == ['Ready'] * len(NODES)
        self.wait_for('The cluster', is_ready, seconds)

    def wait_for_pods(self, seconds=180):
        def are_ready():
            code, output = self.kubectl('get pods -A --no-headers', timeout=15)
            rows = [line.split() for line in output.splitlines()]
            return code == 0 and len(rows) > 10 and all(row[2].split('/')[0] == row[2].split('/')[1] for row in rows)
        self.wait_for('The Pods of the cluster', are_ready, seconds, pause=1)

    def start_test_pods(self):
        """New Pods only start when all access tokens are valid"""
        def one(name):
            pod = f'vm-cluster-test-{name}'
            pod_settings = json.dumps({'spec': {'nodeName': name, 'terminationGracePeriodSeconds': 0}})
            self.kubectl(f"run {pod} -n kube-system --image=busybox:1.36 --restart=Never --overrides='{pod_settings}' -- sleep 600", timeout=20)
            self.wait_for(f'A new Pod on {name}', lambda: self.kubectl(f'wait pod {pod} -n kube-system --for=condition=Ready --timeout=4s', timeout=15)[0] == 0, 150)
            self.kubectl(f'delete pod {pod} -n kube-system --now', timeout=30)
        self.each(one, [name for name in NODES if name != 'cp1'])

    def make_cluster(self, version):
        control_plane = NODES['cp1'][0]
        output = self.guest(control_plane, f'sudo bash -s -- {version} {control_plane} {ENDPOINT}', stdin=(HERE / 'guest' / 'control-plane.sh').read_text(), timeout=240)
        join = output.strip().splitlines()[-1]
        self.each(lambda name: self.guest(NODES[name][0], f'sudo {join}', timeout=180), [name for name in NODES if name != 'cp1'])
        self.guest(control_plane, 'kubectl apply --server-side -f -', stdin=(HERE / 'calico.yaml').read_text())
        self.wait_for_cluster(240)
        self.wait_for_pods()

    # The first start

    def download_ubuntu(self, target):
        with urllib.request.urlopen(f'{UBUNTU}/SHA256SUMS', timeout=30) as answer:
            sums = dict(reversed(line.split()) for line in answer.read().decode().splitlines())
        expected = sums[f'*{UBUNTU_IMAGE}']
        digest = hashlib.sha256()
        part = target.with_suffix('.part')
        with urllib.request.urlopen(f'{UBUNTU}/{UBUNTU_IMAGE}', timeout=60) as answer, open(part, 'wb') as file:
            while block := answer.read(1 << 20):
                self.check()
                digest.update(block)
                file.write(block)
        if digest.hexdigest() != expected:
            raise RuntimeError('The downloaded Ubuntu image is damaged')
        part.rename(target)

    def make_image(self, target, base, script, *values):
        """Start a machine, run a script in it, and keep its disk"""
        part = target.with_suffix('.part')
        part.unlink(missing_ok=True)
        (RUN / 'builder.iso').unlink(missing_ok=True)
        self.must(['qemu-img', 'create', '-q', '-f', 'qcow2', '-b', str(base), '-F', 'qcow2', str(part), '20G'])
        self.turn_on('builder', part, BUILDER, min(4, os.cpu_count() or 1), 2048)
        self.wait_for_ssh(BUILDER)
        self.call(self.ssh(BUILDER, 'cloud-init status --wait > /dev/null'), timeout=90)
        self.guest(BUILDER, f'sudo bash -s -- {" ".join(values)}', stdin=(HERE / 'guest' / script).read_text(), timeout=1500)
        self.guest(BUILDER, 'sudo bash -s', stdin=(HERE / 'guest' / 'finish.sh').read_text())
        self.wait_for('Turning a machine off', lambda: not self.pid('builder'), 60)
        part.rename(target)

    def prepare(self, set_name, tell):
        one = SETS[set_name]
        image = self.folder / one['image']
        ubuntu = self.folder / 'ubuntu.qcow2'
        node = self.folder / SETS['current']['image']
        folder = self.folder / set_name
        part = self.folder / f'{set_name}.part'

        def create_disks():
            part.mkdir()
            for name in NODES:
                (RUN / f'{name}.iso').unlink(missing_ok=True)
                self.must(['qemu-img', 'create', '-q', '-f', 'qcow2', '-b', str(image), '-F', 'qcow2', str(part / f'{name}.qcow2')])

            def start(name):
                self.turn_on(name, part / f'{name}.qcow2', *NODES[name])
                self.wait_for_ssh(NODES[name][0])
                self.guest(NODES[name][0], 'cloud-init status --wait > /dev/null', timeout=90)
            self.each(start)
            if one['empty']:
                self.save(part, one['empty'])

        def finish():
            self.save(part, one['cluster'])
            self.turn_all_off()
            part.rename(folder)

        # The images are kept, also when a later step fails
        steps = []
        if not ubuntu.exists():
            steps.append(lambda: self.download_ubuntu(ubuntu))
        if not node.exists():
            steps.append(lambda: self.make_image(node, ubuntu, 'node.sh', KUBERNETES, *calico_images(), *EXTRA_IMAGES))
        if image != node and not image.exists():
            steps.append(lambda: self.make_image(image, node, 'older-node.sh', OLDER_KUBERNETES))
        steps += [create_disks, lambda: self.make_cluster(one['version']), finish]

        self.turn_all_off()
        shutil.rmtree(part, ignore_errors=True)
        shutil.rmtree(folder, ignore_errors=True)
        for number, step in enumerate(steps):
            tell(f'STEP prepare {number} {len(steps)}')
            began = time.time()
            step()
            log(f'Part {number + 1} of {len(steps)} took {time.time() - began:.0f} s')

    # What the jumphost asks for

    def find_problem(self, state):
        """Why this state cannot start here. Returns a short name and a text for the user, or nothing twice."""
        disk = SETS[STATES[state]]['disk']
        if platform.machine() != 'x86_64':
            return 'processor', 'Virtual machines need an Intel or AMD processor.'
        if not self.can_run:
            return 'virtualization', 'This computer cannot run virtual machines, or virtualization is turned off in its BIOS.'
        if not self.running and free_memory_mb() < NEEDED_MB:
            return 'memory', f'The virtual machines need {NEEDED_MB / 1000:.1f} GB of free memory. Close other programs and try again.'
        if not self.is_prepared(state) and shutil.disk_usage(DATA).free < disk << 30:
            return 'disk', f'The virtual machines need {disk} GB of free disk space.'
        return None, None

    def status(self):
        reason, message = self.find_problem('ready')
        return {
            'available': not reason,
            'reason': reason,
            'message': message,
            'prepared': {state: self.is_prepared(state) for state in STATES},
            'state': self.state,
        }

    def start(self, state, tell):
        with self.lock:
            self.cancelled = False
            _, problem = self.find_problem(state)
            if problem:
                raise Problem(problem)
            self.folder.mkdir(parents=True, exist_ok=True)
            # States of an older version of CK-B
            for old in DATA.iterdir():
                if old.is_dir() and old != self.folder and len(old.name) == 12:
                    log(f'Deleting the machines of an older version, {old.name}')
                    shutil.rmtree(old)
            try:
                if not self.is_prepared(state):
                    try:
                        self.prepare(STATES[state], tell)
                    except (RuntimeError, OSError) as error:
                        log(f'Making the machines failed: {error}')
                        raise Problem('The virtual machines could not be made. This downloads Ubuntu and Kubernetes, so check the internet connection and try again.') from error
                tell('STEP machines')
                began = time.time()
                try:
                    self.load(state)
                except RuntimeError as error:
                    log(f'Starting from the saved state failed: {error}')
                    self.turn_all_off()
                    self.load_again(state)
                log(f'{state} is ready after {time.time() - began:.1f} s')
            except BaseException:
                self.turn_all_off()
                raise

    def stop(self):
        self.cancelled = True
        for process in list(self.commands):
            process.kill()
        with self.lock:
            self.turn_all_off()
            self.cancelled = False

    def kubeconfig(self):
        if self.state not in [one['cluster'] for one in SETS.values()]:
            return None
        return self.guest(NODES['cp1'][0], 'sudo cat /etc/kubernetes/admin.conf')


# --- The network of the machines ---

def set_up_network():
    def run(*command):
        subprocess.run(command, check=True)
    if not os.path.exists('/sys/class/net/br0'):
        # Always the same address, because saved machines remember it. With another one, they would
        # send their answers to nobody for up to half a minute.
        run('ip', 'link', 'add', 'br0', 'address', Machines.mac(GATEWAY), 'type', 'bridge')
        run('ip', 'addr', 'add', f'{GATEWAY}/24', 'dev', 'br0')
        run('ip', 'link', 'set', 'br0', 'up')
        run('iptables', '-t', 'nat', '-A', 'POSTROUTING', '-s', f'{GATEWAY}/24', '!', '-o', 'br0', '-j', 'MASQUERADE')
    # The DNS server of Docker only answers inside this container
    subprocess.Popen(['dnsmasq', '--keep-in-foreground', '--interface=br0', '--bind-interfaces', '--no-hosts', '--cache-size=1000'])


# --- HTTP ---

class Handler(BaseHTTPRequestHandler):
    machines = None

    def log_message(self, *_):
        pass

    def send(self, code, text, kind='text/plain'):
        self.send_response(code)
        self.send_header('Content-Type', kind)
        self.send_header('Content-Length', str(len(text.encode())))
        self.end_headers()
        self.wfile.write(text.encode())

    def do_GET(self):
        path = urlparse(self.path).path
        if path == '/status':
            self.send(200, json.dumps(self.machines.status()), 'application/json')
        elif path == '/kubeconfig':
            text = self.machines.kubeconfig()
            self.send(200, text) if text else self.send(404, 'There is no cluster\n')
        else:
            self.send(404, 'Not found\n')

    def do_POST(self):
        address = urlparse(self.path)
        if address.path == '/stop':
            self.machines.stop()
            self.send(200, 'OK\n')
            return
        state = parse_qs(address.query).get('state', ['ready'])[0]
        if address.path != '/start' or state not in STATES:
            self.send(404, 'Not found\n')
            return

        # No length, the connection closes at the end
        self.send_response(200)
        self.send_header('Content-Type', 'text/plain')
        self.end_headers()

        def tell(line):
            try:
                self.wfile.write(f'{line}\n'.encode())
                self.wfile.flush()
            except ConnectionError as error:
                raise Cancelled() from error

        log(f'Starting {state}')
        try:
            self.machines.start(state, tell)
            tell('OK')
        except Cancelled:
            log('The start was cancelled')
        except Exception as error:
            log(f'ERROR: {error!r}')
            text = error if isinstance(error, Problem) else 'The virtual machines could not be started. The log of vm-cluster says why.'
            try:
                tell(f'ERROR {text}')
            except Cancelled:
                pass


def main():
    DATA.mkdir(parents=True, exist_ok=True)
    RUN.mkdir(parents=True, exist_ok=True)
    if not KEY.exists():
        subprocess.run(['ssh-keygen', '-q', '-t', 'ed25519', '-N', '', '-C', 'practice', '-f', str(KEY)], check=True)
    machines = Machines()
    log(f'Virtual machines can run here: {machines.can_run}')
    if machines.can_run:
        set_up_network()
        machines.check_disks()
    Handler.machines = machines

    def end(*_):
        machines.turn_all_off()
        os._exit(0)
    signal.signal(signal.SIGTERM, end)
    signal.signal(signal.SIGINT, end)
    ThreadingHTTPServer(('0.0.0.0', 8080), Handler).serve_forever()


if __name__ == '__main__':
    sys.exit(main())
