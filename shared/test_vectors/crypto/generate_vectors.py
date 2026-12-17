"""Generates deterministic cross-platform Golden Crypto Vectors for FairQ iOS & Android."""
import base64
import hashlib
import json
import os
import struct
import unicodedata
from cryptography.hazmat.primitives.ciphers.aead import AESGCM

OUT_DIR = os.path.dirname(os.path.abspath(__file__))
ITERATIONS = 600_000
MAGIC = b"FAIRQBKP"


def encrypt_archive(plaintext: bytes, secret_utf8: bytes, key_mode: int, salt: bytes, nonce: bytes) -> bytes:
    header = MAGIC + struct.pack(">HHB3s", 1, 1, key_mode, b"\x00\x00\x00") + salt
    assert len(header) == 32
    key = hashlib.pbkdf2_hmac("sha256", secret_utf8, salt, ITERATIONS, dklen=32)
    ct_and_tag = AESGCM(key).encrypt(nonce, plaintext, header)
    return header + nonce + ct_and_tag


def make_hash_vector(label: str, credential: str, salt_hex: str) -> dict:
    salt = bytes.fromhex(salt_hex)
    nfc = unicodedata.normalize("NFC", credential)
    dk = hashlib.pbkdf2_hmac("sha256", nfc.encode("utf-8"), salt, ITERATIONS, dklen=32)
    encoded = f"pbkdf2_sha256${ITERATIONS}${base64.b64encode(salt).decode()}${base64.b64encode(dk).decode()}"
    return {
        "label": label,
        "credential": credential,
        "salt_hex": salt_hex,
        "iterations": ITERATIONS,
        "encoded_hash": encoded,
    }


def main() -> None:
    expected_payload = {
        "schema_version": 1,
        "source_platform": "ios",
        "salon_name": "Tiệm Nail & Spa Golden",
        "app_language": "vi",
        "last_reset_date": "2026-12-16",
        "cached_tier": "pro",
        "technicians": [
            {"id": "tech-1", "display_name": "Linh Nguyễn", "preset_id": "tech_f_01", "active_status": "active"},
            {"id": "tech-2", "display_name": "Minh Trần", "preset_id": "tech_m_01", "active_status": "active"},
        ],
    }
    payload_bytes = json.dumps(expected_payload, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    with open(os.path.join(OUT_DIR, "expected_payload.json"), "wb") as f:
        f.write(payload_bytes)

    # 1. Password mode archive (preserves spaces & casing, UTF-8 NFC)
    pw_nfd = "  Spa Tie\u0302\u0323m 2026!  "
    pw_nfc = unicodedata.normalize("NFC", pw_nfd)
    pw_salt = bytes.fromhex("00112233445566778899aabbccddeeff")
    pw_nonce = bytes.fromhex("0102030405060708090a0b0c")
    pw_archive = encrypt_archive(payload_bytes, pw_nfc.encode("utf-8"), 1, pw_salt, pw_nonce)
    with open(os.path.join(OUT_DIR, "backup_password_v1.fairqbackup"), "wb") as f:
        f.write(pw_archive)

    # 2. Recovery Key mode archive (canonical ASCII uppercase, hyphens & spaces stripped)
    rk_raw = "abcd-ef23 4567-ghij-klmn-opqr"
    rk_canonical = rk_raw.replace("-", "").replace(" ", "").upper()
    rk_salt = bytes.fromhex("ffeeddccbbaa99887766554433221100")
    rk_nonce = bytes.fromhex("1112131415161718191a1b1c")
    rk_archive = encrypt_archive(payload_bytes, rk_canonical.encode("utf-8"), 2, rk_salt, rk_nonce)
    with open(os.path.join(OUT_DIR, "backup_recovery_key_v1.fairqbackup"), "wb") as f:
        f.write(rk_archive)

    vectors = {
        "format_version": 1,
        "schema_version": 1,
        "pbkdf2_iterations": ITERATIONS,
        "expected_payload_file": "expected_payload.json",
        "archives": {
            "password": {
                "file": "backup_password_v1.fairqbackup",
                "key_mode": 1,
                "secret_nfd": pw_nfd,
                "secret_nfc": pw_nfc,
                "salt_hex": pw_salt.hex(),
                "nonce_hex": pw_nonce.hex(),
            },
            "recovery_key": {
                "file": "backup_recovery_key_v1.fairqbackup",
                "key_mode": 2,
                "secret_raw": rk_raw,
                "secret_canonical": rk_canonical,
                "salt_hex": rk_salt.hex(),
                "nonce_hex": rk_nonce.hex(),
            },
        },
        "pin_hashes": [
            make_hash_vector("tech_pin_4", "4829", "102030405060708090a0b0c0d0e0f001"),
            make_hash_vector("owner_pin_6", "905173", "a1b2c3d4e5f60718293a4b5c6d7e8f90"),
            make_hash_vector("owner_passcode_alnum", "FairQOwner2026", "55aa55aa55aa55aa1234567890abcdef"),
        ],
    }
    with open(os.path.join(OUT_DIR, "crypto_vectors.json"), "w", encoding="utf-8") as f:
        json.dump(vectors, f, ensure_ascii=False, indent=2)

    print("Generated:", sorted(os.listdir(OUT_DIR)))


if __name__ == "__main__":
    main()
