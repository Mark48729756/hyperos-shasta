"""Проверка подписи .hpk (аналог Gatekeeper): гибрид Ed25519 + ML-DSA-65 (FIPS 204).
Подпись лежит рядом: app.hpk.hsig (JSON). Доверенные разработчики: /etc/hyperos/trust/<имя>/
  ed25519.pub.pem и mldsa65.pub.pem. Нужны ОБЕ подписи: сломают один алгоритм, второй всё равно защитит.
Нужен OpenSSL 3.5+ (в базовой системе есть)."""
import base64, json, os, re, subprocess, tempfile
from pathlib import Path

OPENSSL = os.environ.get("HYPEROS_OPENSSL", "openssl")
TRUST = Path(os.environ.get("HYPEROS_TRUST", "/etc/hyperos/trust"))
NAME = re.compile(r"^[A-Za-z0-9._-]{1,64}$")


def _run(*args):
    return subprocess.run([OPENSSL, *args], capture_output=True)


def verify_one(pub, msg, sig):
    return _run("pkeyutl", "-verify", "-pubin", "-inkey", str(pub), "-rawin",
                "-in", str(msg), "-sigfile", str(sig)).returncode == 0


def check(hpk):
    """-> (state, text); state: trusted | unsigned | invalid"""
    hpk = Path(hpk)
    hsig = Path(str(hpk) + ".hsig")
    if not hsig.exists():
        return "unsigned", "Не подписано: разработчик неизвестен"
    try:
        meta = json.loads(hsig.read_text())
        signer = meta["signer"]
        ed = base64.b64decode(meta["ed25519"], validate=True)
        pq = base64.b64decode(meta["mldsa65"], validate=True)
        if not NAME.match(signer):
            raise ValueError("signer")
    except Exception:
        return "invalid", "Файл подписи повреждён"
    kd = TRUST / signer
    ed_pub, pq_pub = kd / "ed25519.pub.pem", kd / "mldsa65.pub.pem"
    if not (ed_pub.exists() and pq_pub.exists()):
        return "unsigned", f"Подписано неизвестным разработчиком «{signer}»"
    with tempfile.TemporaryDirectory() as d:
        e, q = Path(d, "e.sig"), Path(d, "q.sig")
        e.write_bytes(ed); q.write_bytes(pq)
        if verify_one(ed_pub, hpk, e) and verify_one(pq_pub, hpk, q):
            return "trusted", f"Подпись проверена: {signer} (Ed25519 + ML-DSA-65)"
    return "invalid", "ПОДПИСЬ НЕ СОВПАДАЕТ: файл изменён или подделан"
