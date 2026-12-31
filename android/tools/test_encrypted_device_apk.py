"""Real local OpenSSL transport tests; no APK, Android SDK, provider or network."""
import base64
import hashlib
import importlib.util
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
import zipfile

spec = importlib.util.spec_from_file_location("encrypted", Path(__file__).with_name("encrypted-device-apk.py"))
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)

class EncryptedDeviceTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.d = Path(self.temp.name)
        self.pem, self.key, self.encoded, self.digest = self.recipient("correct", 3072)
    def recipient(self, name, size):
        key, pem = self.d / (name + ".key"), self.d / (name + ".pem")
        m.run("openssl", "req", "-x509", "-newkey", f"rsa:{size}", "-nodes",
              "-keyout", str(key), "-out", str(pem), "-days", "1", "-subj", "/CN=Test only")
        der = m.run("openssl", "x509", "-in", str(pem), "-outform", "DER")
        return pem, key, base64.b64encode(der).decode(), hashlib.sha256(der).hexdigest()
    def guard_env(self):
        return {"GITHUB_REPOSITORY":m.REPO, "GITHUB_EVENT_NAME":"workflow_dispatch",
            "GITHUB_REF":"refs/heads/main", "PROTECTED_REF":"true", "GITHUB_ACTOR_ID":m.OWNER_ID,
            "GITHUB_RUN_ATTEMPT":"1", "GITHUB_RUN_ID":"15", "GITHUB_SHA":"a"*40,
            "EXPECTED_SHA":"a"*40, "REQUESTED_SHA":"a"*40, "ENCRYPTED_DEVICE_APK":"true"}
    def test_guard(self):
        m.guard(self.guard_env())
        for k, v in {"GITHUB_REPOSITORY":"fork/anything", "GITHUB_EVENT_NAME":"pull_request",
                "GITHUB_REF":"refs/heads/topic", "PROTECTED_REF":"false", "GITHUB_ACTOR_ID":"2",
                "GITHUB_RUN_ATTEMPT":"2", "GITHUB_RUN_ID":"x", "REQUESTED_SHA":"b"*40,
                "GITHUB_SHA":"b"*40, "EXPECTED_SHA":"b"*40, "ENCRYPTED_DEVICE_APK":"false"}.items():
            with self.subTest(k=k), self.assertRaises(ValueError):
                m.guard(dict(self.guard_env(), **{k:v}))
    def test_recipient(self):
        m.validate_recipient(self.encoded, self.digest, self.d)
        for encoded, digest in [(self.encoded, "0"*64), (self.encoded+"\n", self.digest),
                                ("A"*4097, self.digest)]:
            with self.assertRaises(ValueError):
                m.validate_recipient(encoded, digest, self.d)
        extra = base64.b64decode(self.encoded) + b"extra"
        with self.assertRaises(ValueError):
            m.validate_recipient(base64.b64encode(extra).decode(), hashlib.sha256(extra).hexdigest(), self.d)
        _, _, encoded, digest = self.recipient("weak", 2048)
        with self.assertRaises(ValueError):
            m.validate_recipient(encoded, digest, self.d)
    def test_real_hybrid_authenticated_encryption(self):
        cert = m.validate_recipient(self.encoded, self.digest, self.d)
        plain, cipher = self.d/"plain.zip", self.d/"output.cms"
        # Cheap repeatable CI by default; full observed APK size is a separate
        # local regression invocation without adding another workflow/job.
        size = 135_229_450 if os.environ.get("PANCHA_CRYPTO_FULL_SIZE") == "1" else 1_048_576
        apk = self.d/"fake.apk"
        with apk.open("wb") as f:
            f.truncate(size)
        m.bundle(apk, {"schema":1,"signed_sha256":m.sha(apk)}, plain)
        m.seal(plain, cert, cipher)
        output = self.d/"out"
        args = ["openssl", "cms", "-decrypt", "-binary", "-inform", "DER"]
        m.run(*args, "-in", str(cipher), "-recip", str(self.pem), "-inkey", str(self.key), "-out", str(output))
        self.assertEqual(m.sha(plain), m.sha(output))
        with zipfile.ZipFile(output) as z:
            self.assertEqual(z.namelist(), [m.APK_NAME, "receipt.json"])
        self.assertNotEqual(m.sha(plain), m.sha(cipher))
        # Flip final authentication tag byte, not an ASN.1 length/tag.
        with cipher.open("r+b") as f:
            f.seek(-1, os.SEEK_END); original=f.read(1); f.seek(-1, os.SEEK_END); f.write(bytes([original[0]^1]))
        with self.assertRaises(subprocess.CalledProcessError):
            m.run(*args, "-in", str(cipher), "-recip", str(self.pem), "-inkey", str(self.key), "-out", str(output))
        with cipher.open("r+b") as f:
            f.seek(-1, os.SEEK_END); f.write(original)
        wrong_pem, wrong_key, _, _ = self.recipient("wrong", 3072)
        with self.assertRaises(subprocess.CalledProcessError):
            m.run(*args, "-in", str(cipher), "-recip", str(wrong_pem), "-inkey", str(wrong_key), "-out", str(output))
        with self.assertRaises(ValueError): m.seal(plain, cert, cipher)
    def test_signature_report_requires_v2_v3_and_one_signer(self):
        lines = ["Verified using v2 scheme (APK Signature Scheme v2): true",
            "Verified using v3 scheme (APK Signature Scheme v3): true",
            "Number of signers: 1", "Signer #1 certificate SHA-256 digest: " + "a"*64]
        self.assertEqual(m.verified_debug_signer("\n".join(lines)), "a"*64)
        for i in range(4):
            with self.assertRaises(ValueError):
                m.verified_debug_signer("\n".join(lines[:i]+lines[i+1:]))
        with self.assertRaises(ValueError):
            m.verified_debug_signer("\n".join(lines).replace("signers: 1", "signers: 2"))
        with self.assertRaises(ValueError):
            m.verified_debug_signer("\n".join(lines).replace("Scheme v3): true", "Scheme v3): false"))
    def test_payload_comparison(self):
        unsigned, signed = self.d/"unsigned.apk", self.d/"signed.apk"
        with zipfile.ZipFile(unsigned, "w") as z:
            z.writestr("classes.dex", b"exact")
            z.writestr("lib/arm64-v8a/libtest.so", b"native")
        with zipfile.ZipFile(signed, "w") as z:
            z.writestr("classes.dex", b"exact")
            z.writestr("lib/arm64-v8a/libtest.so", b"native")
        m.compare_payload(unsigned, signed)
        with zipfile.ZipFile(signed,"w") as z:
            z.writestr("classes.dex", b"alter")
            z.writestr("lib/arm64-v8a/libtest.so", b"native")
        with self.assertRaises(ValueError): m.compare_payload(unsigned, signed)
        with zipfile.ZipFile(signed,"w") as z:
            z.writestr("classes.dex", b"exact")
            z.writestr("lib/arm64-v8a/libtest.so", b"native")
            z.writestr("extra.dex", b"bad")
        with self.assertRaises(ValueError): m.compare_payload(unsigned, signed)

if __name__ == "__main__":
    unittest.main()
