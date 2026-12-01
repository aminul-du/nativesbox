#!/usr/bin/env bash
set -euo pipefail

echo "=== [1/4] Starting Local NativeSBox Jail Smoke Check ==="
./nativesbox/cli/run.sh --name local-bootstrap --workspace "$(pwd)" -- echo "NativeSBox local jail active inside $(pwd)"

echo "=== [2/4] Checking MCP AIOps Hub (2026-07-28) ==="
python3 -m py_compile planes/aiops/mcp-aiops-hub/server.py
echo "MCP Hub syntax verified."

echo "=== [3/4] Checking AI Core Model Gateway ==="
python3 -m py_compile planes/ai-core/model-gateway/server.py
echo "AI Core Model Gateway syntax verified."

echo "=== [4/4] Checking Pion WebRTC Gateway ==="
if command -v go >/dev/null 2>&1; then
  (cd planes/aiops/webrtc-gateway && go vet ./... && go build -o /tmp/webrtc-gateway-bin .)
  rm -f /tmp/webrtc-gateway-bin
  echo "WebRTC gateway compiled cleanly."
else
  echo "Go not installed; skipped go build."
fi
