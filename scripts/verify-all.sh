#!/usr/bin/env bash
set -euo pipefail

echo "=== [1/3] Shell Syntax & Security Hygiene ==="
bash -n nativesbox/cli/run.sh scripts/gen-local-certs.sh deploy/local/bootstrap.sh
test -f SECURITY.md

if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  if git ls-files | grep -E '(^|/)\.env$|\.pem$|\.key$|^(\.ssh/id_)'; then
    echo "ERROR: Sensitive key or env file tracked in git!" >&2
    exit 1
  fi
fi

echo "=== [2/3] Sandbox Runtime Check ==="
if command -v bwrap >/dev/null 2>&1; then
  echo "Bubblewrap active: $(bwrap --version)"
else
  echo "Bubblewrap missing; install with: sudo apt-get install -y bubblewrap"
fi

echo "=== [3/3] Local Certs Check ==="
test -f ./.local-certs/mesh-ca.crt
echo "All local baseline checks passed."
