"""Log in through PAM like a program, without the waiting time after a wrong password.

Usage: pam.py SERVICE STEP...
  wrong, right: try to log in as mia    reset: forget all failures
  SECONDS: pretend that so much time has passed
Prints one letter for each login: y or n
"""
import ctypes, ctypes.util, os, subprocess, sys

USER, PASSWORD = b"mia", b"Correct-Horse-7"
pam, libc = ctypes.CDLL("libpam.so.0"), ctypes.CDLL(None)
libc.calloc.restype = ctypes.c_void_p
libc.strdup.restype = ctypes.c_void_p


class Message(ctypes.Structure):
    _fields_ = [("style", ctypes.c_int), ("text", ctypes.c_char_p)]


class Response(ctypes.Structure):
    _fields_ = [("text", ctypes.c_void_p), ("code", ctypes.c_int)]


TALK = ctypes.CFUNCTYPE(ctypes.c_int, ctypes.c_int, ctypes.POINTER(ctypes.POINTER(Message)), ctypes.POINTER(ctypes.POINTER(Response)), ctypes.c_void_p)
DELAY = ctypes.CFUNCTYPE(None, ctypes.c_int, ctypes.c_uint, ctypes.c_void_p)


class Conversation(ctypes.Structure):
    _fields_ = [("talk", TALK), ("data", ctypes.c_void_p)]


def login(service, password):
    def talk(count, messages, responses, _):
        answers = ctypes.cast(libc.calloc(count, ctypes.sizeof(Response)), ctypes.POINTER(Response))
        for i in range(count):
            if messages[i].contents.style in (1, 2):
                answers[i].text = libc.strdup(password)
        responses[0] = answers
        return 0

    handle, conversation, delay = ctypes.c_void_p(), Conversation(TALK(talk), None), DELAY(lambda *_: None)
    if pam.pam_start(service, USER, ctypes.byref(conversation), ctypes.byref(handle)):
        sys.exit("PAM cannot be started")
    pam.pam_set_item(handle, 10, delay)  # PAM_FAIL_DELAY
    result = pam.pam_authenticate(handle, 0) or pam.pam_acct_mgmt(handle, 0)
    pam.pam_end(handle, result)
    return not result


def reset():
    subprocess.run(["faillock", "--user", USER.decode(), "--reset"], capture_output=True)


def age(seconds):
    for folder in ("/run/faillock", "/var/log/faillock", "/var/lib/faillock"):
        path = f"{folder}/{USER.decode()}"
        if os.path.exists(path):
            data = bytearray(open(path, "rb").read())
            for end in range(64, len(data) + 1, 64):
                time = int.from_bytes(data[end - 8:end], sys.byteorder)
                data[end - 8:end] = max(0, time - seconds).to_bytes(8, sys.byteorder)
            with open(path, "r+b") as file:
                file.write(data)


result = ""
for step in sys.argv[2:]:
    if step == "reset":
        reset()
    elif step.isdigit():
        age(int(step))
    else:
        result += "ny"[login(sys.argv[1].encode(), PASSWORD if step == "right" else b"wrong")]
reset()
print(result)
