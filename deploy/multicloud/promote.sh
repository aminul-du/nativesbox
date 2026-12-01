#!/usr/bin/env bash
set -euo pipefail

OVERLAY="${1:-local-kind}"
OVERLAY_DIR="deploy/multicloud/overlays/${OVERLAY}"

if [[ ! -d "$OVERLAY_DIR" ]]; then
  echo "Unknown overlay '$OVERLAY'. Expected: local-kind | kata-4 | gvisor" >&2
  exit 2
fi

echo "Rendering NativeSBox overlay: $OVERLAY"
if command -v kubectl >/dev/null 2>&1; then
  kubectl kustomize "$OVERLAY_DIR"
else
  echo "kubectl not installed; YAML structure present at $OVERLAY_DIR"
  ls -la "$OVERLAY_DIR"
fi
