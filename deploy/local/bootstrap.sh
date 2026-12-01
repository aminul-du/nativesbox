#!/usr/bin/env bash
set -euo pipefail

echo "=== [1/2] Starting Local NativeSBox Jail Smoke Check ==="
./nativesbox/cli/run.sh --name local-bootstrap --workspace "$(pwd)" -- echo "NativeSBox local jail active inside $(pwd)"

echo "=== [2/2] Local Bootstrap Complete ==="
