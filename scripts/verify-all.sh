#!/usr/bin/env bash
set -euo pipefail

bash -n nativesbox/cli/run.sh scripts/gen-local-certs.sh deploy/local/bootstrap.sh
if command -v bwrap >/dev/null 2>&1; then
  echo "Bubblewrap active: $(bwrap --version)"
fi
