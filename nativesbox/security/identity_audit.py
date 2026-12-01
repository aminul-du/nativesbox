from __future__ import annotations

import hashlib
import hmac
import os
import time
from typing import Any


def validate_spiffe_id(spiffe_id: str | None, allowed_prefixes: tuple[str, ...] = ("spiffe://nativesbox.local/",)) -> bool:
    if os.environ.get("NATIVESBOX_REQUIRE_SPIFFE", "0") != "1":
        return True
    if not spiffe_id:
        return False
    return spiffe_id.startswith(allowed_prefixes)


def sign_audit_entry(entry: dict[str, Any], signing_key: str | None = None) -> str:
    key = signing_key if signing_key is not None else os.environ.get("NATIVESBOX_AUDIT_HMAC_KEY", "nativesbox-dev-audit-key")
    canonical = (
        f"{entry.get('seq')}|{entry.get('ts')}|{entry.get('event', entry.get('tool', ''))}|"
        f"{entry.get('prev_hash', '')}"
    ).encode("utf-8")
    digest = hashlib.sha256(canonical).hexdigest()
    sig = hmac.new(key.encode("utf-8"), digest.encode("utf-8"), hashlib.sha256).hexdigest()
    return f"sha256:{digest}:hmac:{sig}"


def now_epoch() -> int:
    return int(time.time())
