# certificates.py FOLDER: an authority with an intermediate one, an expired certificate and a new one
import datetime, sys
from pathlib import Path
from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec
from cryptography.x509.oid import NameOID

folder = Path(sys.argv[1])
now = datetime.datetime.now(datetime.timezone.utc)
day = datetime.timedelta(days=1)

def write(name, *items):
    with open(folder / name, "wb") as file:
        for item in items:
            if isinstance(item, x509.Certificate): file.write(item.public_bytes(serialization.Encoding.PEM))
            else: file.write(item.private_bytes(serialization.Encoding.PEM, serialization.PrivateFormat.PKCS8, serialization.NoEncryption()))

def certificate(name, key, issuer, issuer_key, start, end, authority=False):
    subject = x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, name)])
    builder = (x509.CertificateBuilder().subject_name(subject).issuer_name(issuer.subject if issuer else subject)
        .public_key(key.public_key()).serial_number(x509.random_serial_number()).not_valid_before(start).not_valid_after(end)
        .add_extension(x509.BasicConstraints(ca=authority, path_length=None), critical=True))
    if not authority: builder = builder.add_extension(x509.SubjectAlternativeName([x509.DNSName(name)]), critical=False)
    return builder.sign(issuer_key, hashes.SHA256())

keys = {name: ec.generate_private_key(ec.SECP256R1()) for name in ("root", "between", "before", "after", "other")}
root = certificate("Practice Root", keys["root"], None, keys["root"], now - 900 * day, now + 3000 * day, True)
between = certificate("Practice Intermediate", keys["between"], root, keys["root"], now - 800 * day, now + 1000 * day, True)
before = certificate("shop.example", keys["before"], between, keys["between"], now - 91 * day, now - 1 * day)
after = certificate("shop.example", keys["after"], between, keys["between"], now - 1 * day, now + 89 * day)
write("root.crt", root)
write("intermediate.crt", between)
write("old-chain.crt", before, between)
write("old.key", keys["before"])
write("shop.crt", after)
write("key-1.pem", keys["other"])
write("key-2.pem", keys["after"])
write("key-3.pem", keys["before"])
