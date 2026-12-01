from __future__ import annotations

import hashlib
import hmac
import json
import os
import re
import sys
import time
import uuid
from pathlib import Path
from typing import Any

from fastapi import FastAPI, Header, HTTPException, Response
from pydantic import BaseModel, Field

REPO_ROOT = Path(__file__).resolve().parents[3]
if str(REPO_ROOT) not in sys.path:
    sys.path.insert(0, str(REPO_ROOT))

from nativesbox.security.identity_audit import sign_audit_entry, validate_spiffe_id

PROTOCOL_VERSION = "2026-07-28"
SAFE_CMD_RE = re.compile(r"^[A-Za-z0-9_./ \-]+$")
READONLY_PREFIXES = ("show ", "display ", "get ")

SESSIONS: dict[str, dict[str, Any]] = {}
AUDIT_LOG: list[dict[str, Any]] = []


def _record_audit(tool: str, status: str, detail: dict[str, Any], spiffe_id: str | None = None) -> None:
    prev_hash = AUDIT_LOG[-1]["hash"] if AUDIT_LOG else "0" * 64
    entry: dict[str, Any] = {
        "seq": len(AUDIT_LOG) + 1,
        "ts": int(time.time()),
        "tool": tool,
        "status": status,
        "spiffe_id": spiffe_id or "none",
        "detail": detail,
        "prev_hash": prev_hash,
    }
    digest = hashlib.sha256(json.dumps(entry, sort_keys=True).encode("utf-8")).hexdigest()
    entry["hash"] = digest
    entry["signature"] = sign_audit_entry(entry)
    AUDIT_LOG.append(entry)


class JsonRpcRequest(BaseModel):
    jsonrpc: str = Field(default="2026-07-28")
    id: int | str | None = None
    method: str
    params: dict[str, Any] = Field(default_factory=dict)


TOOLS: list[dict[str, Any]] = [
    {
        "name": "gnmic_query_telemetry",
        "description": "Query OpenConfig telemetry state from a gNMI target or collector.",
        "inputSchema": {
            "type": "object",
            "required": ["target", "path"],
            "properties": {
                "target": {"type": "string"},
                "path": {"type": "string"},
            },
        },
    },
    {
        "name": "netmiko_show_command",
        "description": "Execute a validated read-only show/display command against a network device.",
        "inputSchema": {
            "type": "object",
            "required": ["host", "command"],
            "properties": {
                "host": {"type": "string"},
                "command": {"type": "string"},
            },
        },
    },
    {
        "name": "netmiko_apply_approved_config",
        "description": "Apply configuration commands only when accompanied by a valid 64-char HMAC approval token.",
        "inputSchema": {
            "type": "object",
            "required": ["host", "config_commands", "approval_token"],
            "properties": {
                "host": {"type": "string"},
                "config_commands": {"type": "array", "items": {"type": "string"}},
                "approval_token": {"type": "string"},
            },
        },
    },
    {
        "name": "webterminal_audit_tail",
        "description": "Return recent hash-chained AIOps audit records.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "limit": {"type": "integer", "default": 20},
            },
        },
    },
]


def _execute_tool(name: str, args: dict[str, Any], spiffe_id: str | None = None) -> dict[str, Any]:
    if name == "gnmic_query_telemetry":
        target = str(args.get("target", "")).strip()
        path = str(args.get("path", "")).strip()
        if not target or not path.startswith("/"):
            raise ValueError("Invalid target or OpenConfig path (must start with '/')")
        result = {
            "target": target,
            "path": path,
            "mode": "local-lab-simulated",
            "sample": {"oper-status": "UP", "in-octets": 1048576},
        }
        _record_audit(name, "ALLOWED", {"target": target, "path": path}, spiffe_id)
        return result

    if name == "netmiko_show_command":
        host = str(args.get("host", "")).strip()
        cmd = str(args.get("command", "")).strip()
        if not host or not cmd:
            raise ValueError("host and command are required")
        if not SAFE_CMD_RE.match(cmd):
            _record_audit(name, "REJECTED_CHARS", {"host": host, "command": cmd}, spiffe_id)
            raise ValueError("Command contains disallowed shell/control characters")
        if not cmd.lower().startswith(READONLY_PREFIXES):
            _record_audit(name, "DENIED_MUTATION", {"host": host, "command": cmd}, spiffe_id)
            raise PermissionError("Only read-only show/display/get commands are permitted here")
        result = {
            "host": host,
            "command": cmd,
            "status": "ok",
            "output": f"[{host}] read-only check passed for: {cmd}",
        }
        _record_audit(name, "ALLOWED", {"host": host, "command": cmd}, spiffe_id)
        return result

    if name == "netmiko_apply_approved_config":
        secret = os.environ.get("AIOPS_APPROVAL_HMAC_SECRET", "")
        host = str(args.get("host", "")).strip()
        cmds = args.get("config_commands")
        token = str(args.get("approval_token", "")).strip()
        if not secret or len(token) != 64 or not isinstance(cmds, list) or not cmds:
            _record_audit(name, "DENIED_MISSING_APPROVAL", {"host": host}, spiffe_id)
            raise PermissionError("Valid HMAC approval token and config_commands are required")
        expected = hmac.new(
            secret.encode("utf-8"),
            f"{host}:{'|'.join(str(c) for c in cmds)}".encode("utf-8"),
            hashlib.sha256,
        ).hexdigest()
        if not hmac.compare_digest(expected, token):
            _record_audit(name, "DENIED_INVALID_TOKEN", {"host": host}, spiffe_id)
            raise PermissionError("Approval token HMAC verification failed")
        _record_audit(name, "APPROVED_APPLIED", {"host": host, "count": len(cmds)}, spiffe_id)
        return {"host": host, "applied": len(cmds), "status": "verified-dry-run"}

    if name == "webterminal_audit_tail":
        limit = max(1, min(int(args.get("limit", 20)), 100))
        return {"entries": AUDIT_LOG[-limit:]}

    raise KeyError(f"Unknown tool: {name}")


app = FastAPI(title="NativeSBox AIOps MCP Hub", version="2026.4.0")


@app.get("/healthz")
async def healthz() -> dict[str, str]:
    return {"status": "ok", "service": "mcp-aiops-hub", "protocol": PROTOCOL_VERSION}


@app.post("/mcp")
async def mcp_endpoint(
    req: JsonRpcRequest,
    response: Response,
    mcp_session_id: str | None = Header(default=None, alias="Mcp-Session-Id"),
    x_spiffe_id: str | None = Header(default=None, alias="X-Spiffe-Id"),
) -> dict[str, Any]:
    if not validate_spiffe_id(x_spiffe_id):
        raise HTTPException(status_code=401, detail="Invalid or missing SPIFFE identity")

    if req.method == "initialize":
        sid = mcp_session_id or str(uuid.uuid4())
        SESSIONS[sid] = {"created_at": int(time.time()), "protocolVersion": PROTOCOL_VERSION}
        response.headers["Mcp-Session-Id"] = sid
        return {
            "jsonrpc": "2.0",
            "id": req.id,
            "result": {
                "protocolVersion": PROTOCOL_VERSION,
                "serverInfo": {"name": "nativesbox-mcp-aiops-hub", "version": "2026.4.0"},
                "capabilities": {"tools": {}},
            },
        }

    if req.method == "tools/list":
        return {"jsonrpc": "2.0", "id": req.id, "result": {"tools": TOOLS}}

    if req.method == "tools/call":
        tool_name = str(req.params.get("name", ""))
        tool_args = req.params.get("arguments") or {}
        if not isinstance(tool_args, dict):
            raise HTTPException(status_code=400, detail="arguments must be a JSON object")
        try:
            payload = _execute_tool(tool_name, tool_args, x_spiffe_id)
            return {
                "jsonrpc": "2.0",
                "id": req.id,
                "result": {
                    "content": [{"type": "text", "text": json.dumps(payload)}],
                    "isError": False,
                },
            }
        except (ValueError, PermissionError, KeyError) as exc:
            return {
                "jsonrpc": "2.0",
                "id": req.id,
                "result": {
                    "content": [{"type": "text", "text": str(exc)}],
                    "isError": True,
                },
            }

    raise HTTPException(status_code=400, detail=f"Unsupported MCP method: {req.method}")
