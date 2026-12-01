#!/usr/bin/env bash
set -euo pipefail

echo "=== [1/2] Checking CLI & Script Syntax ==="
bash -n nativesbox/cli/run.sh scripts/gen-local-certs.sh deploy/local/bootstrap.sh
echo "Shell scripts syntax OK."

echo "=== [2/2] Checking Bubblewrap Availability ==="
if command -v bwrap >/dev/null 2>&1; then
  echo "Bubblewrap found: $(bwrap --version)"
else
  echo "Bubblewrap not yet installed (install via: sudo apt-get install -y bubblewrap)"
fi
