#!/usr/bin/env bash
set -euo pipefail

echo "=== [1/4] Shell Syntax & Security Hygiene ==="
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

echo "=== [2/4] Sandbox Runtime Check ==="
if command -v bwrap >/dev/null 2>&1; then
  echo "Bubblewrap active: $(bwrap --version)"
else
  echo "Bubblewrap missing; install with: sudo apt-get install -y bubblewrap"
fi

echo "=== [3/4] Local Certs & Python/Go Sanity Check ==="
test -f ./.local-certs/mesh-ca.crt
python3 -m py_compile planes/aiops/mcp-aiops-hub/server.py planes/ai-core/model-gateway/server.py tests/e2e/test_aiops_planes.py

echo "=== [4/4] Multi-Cloud Overlay Render Check ==="
./deploy/multicloud/promote.sh local-kind >/dev/null
./deploy/multicloud/promote.sh kata-4 >/dev/null
./deploy/multicloud/promote.sh gvisor >/dev/null
echo "All NativeSBox verification checks passed."
