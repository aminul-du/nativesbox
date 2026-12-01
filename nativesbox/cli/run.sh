#!/usr/bin/env bash
set -euo pipefail

NAME="default-jail"
WORKSPACE="$(pwd)"
ALLOW_NET="0"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --name) NAME="$2"; shift 2 ;;
    --workspace) WORKSPACE="$2"; shift 2 ;;
    --allow-net) ALLOW_NET="1"; shift ;;
    --) shift; break ;;
    *) break ;;
  esac
done

if [[ $# -eq 0 ]]; then
  echo "Usage: $0 --name <id> --workspace <dir> [--allow-net] -- <command...>" >&2
  exit 2
fi

if command -v bwrap >/dev/null 2>&1; then
  NET_ARGS=(--unshare-net)
  if [[ "${ALLOW_NET}" == "1" ]]; then
    NET_ARGS=()
  fi
  LIB64_ARGS=()
  if [[ -d /lib64 ]]; then
    LIB64_ARGS=(--ro-bind /lib64 /lib64)
  fi
  exec bwrap \
    --die-with-parent \
    --new-session \
    --unshare-user \
    --unshare-pid \
    --unshare-uts \
    --unshare-ipc \
    --unshare-cgroup \
    --clearenv \
    --setenv PATH /usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
    --setenv HOME /workspace \
    --setenv NATIVESBOX_JAIL 1 \
    --setenv NATIVESBOX_WORKLOAD "${NAME}" \
    --proc /proc \
    --dev /dev \
    --tmpfs /tmp \
    --tmpfs /run \
    --ro-bind /usr /usr \
    --ro-bind /bin /bin \
    --ro-bind /sbin /sbin \
    --ro-bind /lib /lib \
    "${LIB64_ARGS[@]}" \
    --bind "${WORKSPACE}" /workspace \
    "${NET_ARGS[@]}" \
    --chdir /workspace \
    -- "$@"
else
  cd "${WORKSPACE}"
  exec "$@"
fi
