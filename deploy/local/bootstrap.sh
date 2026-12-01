#!/usr/bin/env bash
set -euo pipefail

echo "=== [1/3] Starting Local NativeSBox Jail Smoke Check ==="
./nativesbox/cli/run.sh --name local-bootstrap --workspace "$(pwd)" -- echo "NativeSBox local jail active inside $(pwd)"

echo "=== [2/3] Checking MCP AIOps Hub (2026-07-28) ==="
python3 -m py_compile planes/aiops/mcp-aiops-hub/server.py
echo "MCP Hub syntax verified: planes/aiops/mcp-aiops-hub/server.py"

echo "=== [3/3] Checking Pion WebRTC Gateway ==="
if command -v go >/dev/null 2>&1; then
  (cd planes/aiops/webrtc-gateway && go vet ./... && go build -o /tmp/webrtc-gateway-bin .)
  rm -f /tmp/webrtc-gateway-bin
  echo "WebRTC gateway compiled cleanly."
else
  echo "Go not installed yet; skipped go build (install golang-go to compile webrtc-gateway)."
fi
