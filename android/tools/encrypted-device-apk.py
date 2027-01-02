"""Manual protected-source, ephemeral debug-only APK transport (not release signing)."""
import base64
import hashlib
import json
import os
from pathlib import Path
import re
import secrets
import subprocess
import sys
import tempfile
import zipfile

REPO = "Mohan-Pednekar-Studio/panchatarka"
OWNER_ID = "1738302"
ENGINE = "eaee8d111b322d4e0e63c318075edf1d2ac93ba7"
PACKAGE = "com.mohanpednekar.panchatarka"
APK_NAME = "panchatarka-device-test.apk"
CIPHER_NAME = "panchatarka-device-test.cms"
SIGNATURE = re.compile(r"META-INF/(?:MANIFEST\.MF|[^/]+\.(?:SF|RSA|DSA|EC)|SIG-[^/]+)\Z", re.I)

def require(value, message):
    if not value:
        raise ValueError(message)

def run(*args, **kwargs):
    return subprocess.run(args, check=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE, **kwargs).stdout

def sha(path):
    with path.open("rb") as source:
        return hashlib.file_digest(source, "sha256").hexdigest()

def guard(env):
    # No implicit dispatch, branch, re-run, alternate actor or source.
    require(env.get("GITHUB_REPOSITORY") == REPO and
            env.get("GITHUB_EVENT_NAME") == "workflow_dispatch" and
            env.get("GITHUB_REF") == "refs/heads/main" and
            env.get("PROTECTED_REF") == "true" and
            env.get("GITHUB_ACTOR_ID") == OWNER_ID and
            env.get("GITHUB_RUN_ATTEMPT") == "1", "Not an authorized first-attempt protected-main dispatch")
    require(re.fullmatch(r"[0-9]+", env.get("GITHUB_RUN_ID", "")), "Invalid run identity")
    requested = env.get("REQUESTED_SHA", "")
    require(re.fullmatch(r"[0-9a-f]{40}", requested) and
            requested == env.get("GITHUB_SHA") == env.get("EXPECTED_SHA"),
            "Dispatch SHA differs from checked-out candidate")
    require(env.get("ENCRYPTED_DEVICE_APK") == "true", "Explicit encrypted handoff is disabled")

def validate_recipient(encoded, expected, folder):
    require(re.fullmatch(r"[A-Za-z0-9+/]+={0,2}", encoded) and len(encoded) <= 4096,
            "Recipient must be one bounded canonical DER base64 certificate")
    der = base64.b64decode(encoded, validate=True)
    require(base64.b64encode(der).decode() == encoded and
            re.fullmatch(r"[0-9a-f]{64}", expected) and
            hashlib.sha256(der).hexdigest() == expected, "Recipient fingerprint mismatch")
    raw = folder / "recipient.der"
    raw.write_bytes(der)
    require(run("openssl", "x509", "-inform", "DER", "-in", str(raw), "-outform", "DER") == der,
            "Recipient certificate contains noncanonical or trailing data")
    pem = folder / "recipient.pem"
    pem.write_bytes(run("openssl", "x509", "-inform", "DER", "-in", str(raw), "-outform", "PEM"))
    pub = run("openssl", "x509", "-in", str(pem), "-pubkey", "-noout")
    detail = run("openssl", "rsa", "-pubin", "-text", "-noout", input=pub).decode()
    require("Public-Key: (3072 bit)" in detail, "Recipient must be an RSA-3072 certificate")
    run("openssl", "x509", "-in", str(pem), "-checkend", "0", "-noout")
    return pem

def compare_payload(unsigned, signed):
    def index(archive):
        infos = archive.infolist()
        require(len({i.filename for i in infos}) == len(infos), "Duplicate APK ZIP entry")
        return {i.filename: i for i in infos}
    with zipfile.ZipFile(unsigned) as left, zipfile.ZipFile(signed) as right:
        a, b = index(left), index(right)
        require(not any(SIGNATURE.fullmatch(n) for n in a), "Unexpected unsigned signature entry")
        require(set(a) == set(b), "Changed APK payload names")
        for name, info in a.items():
            peer = b[name]
            require(info.file_size == peer.file_size and info.compress_type == peer.compress_type,
                    "Changed APK payload shape")
            with left.open(info) as x, right.open(peer) as y:
                require(hashlib.file_digest(x, "sha256").digest() == hashlib.file_digest(y, "sha256").digest(),
                        "Changed APK payload bytes")

def seal(payload, cert, output):
    require(not output.exists(), "Cipher output already exists")
    run("openssl", "cms", "-encrypt", "-binary", "-aes-256-gcm",
        "-in", str(payload), "-outform", "DER", "-out", str(output),
        "-recip", str(cert), "-keyopt", "rsa_padding_mode:oaep",
        "-keyopt", "rsa_oaep_md:sha256", "-keyopt", "rsa_mgf1_md:sha256")
    require(output.stat().st_size > payload.stat().st_size, "Incomplete encrypted envelope")

def bundle(signed, receipt, destination):
    with zipfile.ZipFile(destination, "x", compression=zipfile.ZIP_STORED) as archive:
        archive.write(signed, APK_NAME)
        archive.writestr("receipt.json", json.dumps(receipt, indent=2, sort_keys=True) + "\n")

def verified_debug_signer(verification):
    digest = re.findall(r"^Signer #1 certificate SHA-256 digest: ([0-9a-f]{64})$", verification, re.M)
    require(len(digest) == 1, "Missing exact debug signer certificate fingerprint")
    for version in (2, 3):
        require(f"Verified using v{version} scheme (APK Signature Scheme v{version}): true" in verification.splitlines(),
                f"Missing v{version} signature")
    require("Number of signers: 1" in verification.splitlines(), "Unexpected signers")
    return digest[0]

def package(env):
    guard(env)
    workspace = Path(env["GITHUB_WORKSPACE"]).resolve(strict=True)
    require(run("git", "-C", str(workspace), "rev-parse", "HEAD").decode().strip() == env["REQUESTED_SHA"],
            "Checkout mismatch")
    sdk = Path(env["ANDROID_HOME"])
    tools = sdk / "build-tools/35.0.0"
    aapt = sdk / "build-tools/34.0.0/aapt2"
    signer, align = tools / "apksigner", tools / "zipalign"
    unsigned = workspace / "android/app/build/outputs/apk/debug/app-debug-unsigned.apk"
    tmp = Path(env["RUNNER_TEMP"])
    output = tmp / CIPHER_NAME
    require(not output.exists(), "Cipher output already exists")
    # The previous mandatory step ran the exact unsigned native closure auditor.
    # Recheck input alignment, identity and digest before any signing.
    try:
        with tempfile.TemporaryDirectory(prefix="pancha-device-private-", dir=tmp) as scratch:
            folder = Path(scratch)
            cert = validate_recipient(env["RECIPIENT_CERT"], env["RECIPIENT_SHA256"], folder)
            def badging(apk):
                text = run(str(aapt), "dump", "badging", str(apk)).decode()
                require(re.search(r"^package: name='com\.mohanpednekar\.panchatarka' versionCode='1' versionName='0\.1\.0'", text, re.M) and
                        "sdkVersion:'26'" in text.splitlines() and
                        "targetSdkVersion:'35'" in text.splitlines() and
                        not re.search(r"^uses-permission", text, re.M), "Unexpected APK identity or permissions")
                return text
            before = badging(unsigned)
            run(str(align), "-c", "-P", "16", "4", str(unsigned))
            require(subprocess.run([str(signer), "verify", str(unsigned)], stdout=subprocess.DEVNULL,
                        stderr=subprocess.DEVNULL).returncode != 0, "Input already signed")
            unsigned_hash = sha(unsigned)
            signing_env = dict(env, PANCHA_EPHEMERAL_PASS=secrets.token_hex(32))
            key = folder / "throwaway-debug.p12"
            signed = folder / APK_NAME
            run(str(Path(env["JAVA_HOME"]) / "bin/keytool"), "-genkeypair", "-noprompt",
                "-storetype", "PKCS12", "-keystore", str(key), "-alias", "device-test-only",
                "-keyalg", "RSA", "-keysize", "2048", "-validity", "7",
                "-dname", "CN=PanchaTarka ephemeral device test",
                "-storepass:env", "PANCHA_EPHEMERAL_PASS", env=signing_env)
            key.chmod(0o600)
            run(str(signer), "sign", "--ks", str(key), "--ks-key-alias", "device-test-only",
                "--ks-pass", "env:PANCHA_EPHEMERAL_PASS", "--v1-signing-enabled", "false",
                "--v2-signing-enabled", "true", "--v3-signing-enabled", "true",
                "--v4-signing-enabled", "false", "--out", str(signed), str(unsigned), env=signing_env)
            key.unlink()
            del signing_env["PANCHA_EPHEMERAL_PASS"]
            verification = run(str(signer), "verify", "--verbose", "--print-certs", str(signed)).decode()
            debug_cert = verified_debug_signer(verification)
            run(str(align), "-c", "-P", "16", "4", str(signed))
            require(badging(signed) == before, "APK badging changed during signing")
            compare_payload(unsigned, signed)
            require(sha(unsigned) == unsigned_hash, "Original APK changed")
            receipt = {"schema": 1, "purpose": "internal-device-test-only", "repository": REPO,
                "source": env["REQUESTED_SHA"], "engine": ENGINE, "run_id": env["GITHUB_RUN_ID"],
                "run_attempt": 1, "recipient_cert_sha256": env["RECIPIENT_SHA256"], "package": PACKAGE,
                "unsigned_sha256": unsigned_hash, "signed_sha256": sha(signed),
                "signed_bytes": signed.stat().st_size, "debug_cert_sha256": debug_cert}
            payload = folder / "payload.zip"
            bundle(signed, receipt, payload)
            seal(payload, cert, output)
        print("Encrypted device test envelope SHA256:", sha(output))
    except BaseException:
        output.unlink(missing_ok=True)
        raise
    finally:
        unsigned.unlink(missing_ok=True)

if __name__ == "__main__":
    os.umask(0o077)
    try:
        if sys.argv[1:] == ["validate"]:
            guard(os.environ)
            with tempfile.TemporaryDirectory(prefix="pancha-recipient-") as scratch:
                validate_recipient(os.environ["RECIPIENT_CERT"], os.environ["RECIPIENT_SHA256"], Path(scratch))
        elif sys.argv[1:] == ["package"]:
            package(os.environ)
        else:
            raise ValueError("Expected validate or package")
    except (ValueError, KeyError, OSError, subprocess.CalledProcessError):
        # Never echo input, subprocess environment, private material or paths.
        sys.exit("Encrypted Android device package validation failed")
