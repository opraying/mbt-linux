#!/usr/bin/env bash
# Run core tests under AddressSanitizer or ThreadSanitizer via MOON_CC.
#
# Usage:
#   ./scripts/sanitize.sh address
#   ./scripts/sanitize.sh thread
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

SAN="${1:-address}"
case "${SAN}" in
  address|thread) ;;
  *)
    echo "usage: $0 [address|thread]" >&2
    exit 2
    ;;
esac

export LINUX_SANITIZE="${SAN}"
export MOON_CC="${PWD}/scripts/sanitize-cc/cc"
if [[ "$(uname -s)" == "Darwin" && "${SAN}" == "address" ]]; then
  export ASAN_OPTIONS="${ASAN_OPTIONS:-detect_leaks=0:halt_on_error=1}"
else
  export ASAN_OPTIONS="${ASAN_OPTIONS:-halt_on_error=1}"
fi
export TSAN_OPTIONS="${TSAN_OPTIONS:-halt_on_error=1}"

PKGS=(LinuxRuntime GLib GObject Gio)
echo "==> sanitizer=${SAN} MOON_CC=${MOON_CC} pkgs=${PKGS[*]}"
for p in "${PKGS[@]}"; do
  echo "==> moon test ${p} (${SAN})"
  moon test "${p}" --target native
done
