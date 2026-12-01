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
    $( [ -d /lib64 ] && echo --ro-bind /lib64 /lib64 ) \
    --bind "${WORKSPACE}" /workspace \
    "${NET_ARGS[@]}" \
    --chdir /workspace \
    -- "$@"
else
  echo "[nativesbox] bwrap not installed; falling back to direct execution (install 'bubblewrap' for full jail isolation)" >&2
  cd "${WORKSPACE}"
  exec "$@"
fi
