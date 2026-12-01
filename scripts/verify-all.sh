#!/usr/bin/env bash
set -euo pipefail

echo "=== [1/5] Shell Syntax & Security Hygiene ==="
bash -n nativesbox/cli/run.sh scripts/gen-local-certs.sh deploy/local/bootstrap.sh deploy/multicloud/promote.sh
test -f SECURITY.md
test -f infra/cilium/tetragon-nativesbox-policy.yaml
test -f infra/cilium/network-policies.yaml

if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  if git ls-files | grep -E '(^|/)\.env$|\.pem$|\.key$|^(\.ssh/id_)'; then
    echo "ERROR: Sensitive key or env file tracked in git!" >&2
    exit 1
  fi
fi

echo "=== [2/5] Sandbox Runtime Check ==="
if command -v bwrap >/dev/null 2>&1; then
  echo "Bubblewrap active: $(bwrap --version)"
else
  echo "Bubblewrap missing; install with: sudo apt-get install -y bubblewrap"
fi

echo "=== [3/5] Local Certs, Python & Vendor Sanity Check ==="
test -f ./.local-certs/mesh-ca.crt
python3 -m py_compile planes/aiops/mcp-aiops-hub/server.py planes/ai-core/model-gateway/server.py nativesbox/security/identity_audit.py tests/e2e/test_aiops_planes.py
if command -v go >/dev/null 2>&1 && [[ -d planes/aiops/webrtc-gateway/vendor ]]; then
  (cd planes/aiops/webrtc-gateway && go build -mod=vendor -o /tmp/webrtc-verify-bin .)
  rm -f /tmp/webrtc-verify-bin
fi

echo "=== [4/5] Multi-Cloud Overlay Render Check ==="
./deploy/multicloud/promote.sh local-kind >/dev/null
./deploy/multicloud/promote.sh kata-4 >/dev/null
./deploy/multicloud/promote.sh gvisor >/dev/null

echo "=== [5/5] All NativeSBox Vendor-Native Verification Checks Passed ==="
