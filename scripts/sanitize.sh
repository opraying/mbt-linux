#!/usr/bin/env bash
# Run core tests under AddressSanitizer+UBSan or ThreadSanitizer via MOON_CC.
#
# Usage:
#   ./scripts/sanitize.sh address [Pkg ...]
#   ./scripts/sanitize.sh thread [Pkg ...]
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

SAN="${1:-address}"
case "${SAN}" in
  address|thread)
    if [[ $# -gt 0 ]]; then shift; fi
    ;;
  *)
    echo "usage: $0 [address|thread] [Pkg ...]" >&2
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
export UBSAN_OPTIONS="${UBSAN_OPTIONS:-print_stacktrace=1:halt_on_error=1}"
export TSAN_OPTIONS="${TSAN_OPTIONS:-halt_on_error=1}"

PKGS=("$@")
if [[ ${#PKGS[@]} -eq 0 ]]; then
  PKGS=(LinuxRuntime Posix GLib GObject Gio Sqlite3 Audio Cairo)
  pc_has() {
    pkg-config --exists "$1" 2>/dev/null ||
      PKG_CONFIG_PATH="/opt/homebrew/lib/pkgconfig:/usr/local/lib/pkgconfig" pkg-config --exists "$1" 2>/dev/null
  }
  if pc_has pango; then PKGS+=(Pango); fi
  if pc_has gtk4; then PKGS+=(Gdk Gsk); fi
  if pc_has libsecret-1; then PKGS+=(Secret); fi
  if pc_has gstreamer-video-1.0; then PKGS+=(GstVideo); fi
fi

TARGET_DIR="_build/sanitize-${SAN}"
echo "==> sanitizer=${SAN} MOON_CC=${MOON_CC} target_dir=${TARGET_DIR} pkgs=${PKGS[*]}"
for p in "${PKGS[@]}"; do
  echo "==> moon test ${p} (${SAN})"
  moon test "${p}" --target native --target-dir "${TARGET_DIR}"
done
