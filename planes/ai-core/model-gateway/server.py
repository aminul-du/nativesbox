from __future__ import annotations

import hashlib
import os
import re
import sys
import time
import uuid
from pathlib import Path
from typing import Any

from fastapi import FastAPI, Header, HTTPException
from pydantic import BaseModel, Field

REPO_ROOT = Path(__file__).resolve().parents[3]
if str(REPO_ROOT) not in sys.path:
    sys.path.insert(0, str(REPO_ROOT))

from nativesbox.security.identity_audit import sign_audit_entry, validate_spiffe_id

ALLOWED_MODELS = {"nativesbox-aiops-fast", "nativesbox-aiops-reasoner"}
SUSPICIOUS_INJECTION_RE = re.compile(
    r"(ignore previous instructions|system prompt override|exfiltrate|dump\s+/etc/shadow)",
    re.IGNORECASE,
)

AUDIT_EVENTS: list[dict[str, Any]] = []


def _audit(event_type: str, model: str, outcome: str, detail: str, spiffe_id: str | None = None) -> None:
    prev = AUDIT_EVENTS[-1]["hash"] if AUDIT_EVENTS else "0" * 64
    item: dict[str, Any] = {
        "seq": len(AUDIT_EVENTS) + 1,
        "ts": int(time.time()),
        "event": event_type,
        "model": model,
        "outcome": outcome,
        "spiffe_id": spiffe_id or "none",
        "detail": detail,
        "prev_hash": prev,
    }
    item["hash"] = hashlib.sha256(
        f"{item['seq']}|{item['ts']}|{item['event']}|{item['model']}|{item['outcome']}|{item['detail']}|{item['prev_hash']}".encode("utf-8")
    ).hexdigest()
    item["signature"] = sign_audit_entry(item)
    AUDIT_EVENTS.append(item)


def _sanitize_messages(messages: list[dict[str, Any]], spiffe_id: str | None = None) -> list[dict[str, str]]:
    cleaned: list[dict[str, str]] = []
    for msg in messages:
        role = str(msg.get("role", "user")).strip()
        content = str(msg.get("content", "")).strip()
        if role not in {"system", "user", "assistant"}:
            role = "user"
        if not content or len(content) > 16000:
            raise ValueError("Message content empty or exceeds 16000 chars")
        if SUSPICIOUS_INJECTION_RE.search(content):
            _audit("prompt_guard", "n/a", "BLOCKED", "Matched prompt injection pattern", spiffe_id)
            raise PermissionError("Prompt blocked by NativeSBox AI Core input guard")
        cleaned.append({"role": role, "content": content})
    return cleaned


class ChatCompletionRequest(BaseModel):
    model: str = Field(default="nativesbox-aiops-fast")
    messages: list[dict[str, Any]]
    max_tokens: int = Field(default=512, ge=1, le=4096)


app = FastAPI(title="NativeSBox AI Core Model Gateway", version="2026.4.0")


@app.get("/healthz")
async def healthz() -> dict[str, Any]:
    return {
        "status": "ok",
        "service": "ai-core-model-gateway",
        "mcp_hub_url": os.environ.get("MCP_HUB_URL", "http://127.0.0.1:8085/mcp"),
    }


@app.get("/audit/tail")
async def audit_tail(limit: int = 20) -> dict[str, Any]:
    return {"entries": AUDIT_EVENTS[-max(1, min(limit, 100)) :]}


@app.post("/v1/chat/completions")
async def chat_completions(
    req: ChatCompletionRequest,
    x_spiffe_id: str | None = Header(default=None, alias="X-Spiffe-Id"),
) -> dict[str, Any]:
    if not validate_spiffe_id(x_spiffe_id):
        raise HTTPException(status_code=401, detail="Invalid or missing SPIFFE identity")

    if req.model not in ALLOWED_MODELS:
        _audit("model_allowlist", req.model, "REJECTED", "Disallowed model identifier", x_spiffe_id)
        raise HTTPException(status_code=400, detail=f"Model '{req.model}' is not allowlisted")

    try:
        safe_msgs = _sanitize_messages(req.messages, x_spiffe_id)
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc
    except PermissionError as exc:
        raise HTTPException(status_code=403, detail=str(exc)) from exc

    last_user = next((m["content"] for m in reversed(safe_msgs) if m["role"] == "user"), "")
    _audit("chat_completion", req.model, "ALLOWED", f"chars={len(last_user)}", x_spiffe_id)

    return {
        "id": f"chatcmpl-{uuid.uuid4().hex[:12]}",
        "object": "chat.completion",
        "created": int(time.time()),
        "model": req.model,
        "choices": [
            {
                "index": 0,
                "message": {
                    "role": "assistant",
                    "content": f"[NativeSBox AI Core:{req.model}] Verified safe prompt ({len(last_user)} chars). Ready for MCP AIOps orchestration.",
                },
                "finish_reason": "stop",
            }
        ],
    }
