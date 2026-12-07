#!/usr/bin/env bash
# Run Linux tests under AddressSanitizer or ThreadSanitizer inside the
# mbt-linux-ci Docker container via MOON_CC.
#
# Usage:
#   ./scripts/sanitize-linux-docker.sh                        # address, default packages
#   ./scripts/sanitize-linux-docker.sh [address|thread]       # specified sanitizer, default packages
#   ./scripts/sanitize-linux-docker.sh [address|thread] Pkg...
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

if [[ $# -gt 0 ]]; then
  case "$1" in
    address|thread)
      SAN="$1"
      shift
      ;;
    *)
      echo "usage: $0 [address|thread] [Pkg ...]" >&2
      exit 2
      ;;
  esac
else
  SAN="address"
fi

PKGS=("$@")
if [[ ${#PKGS[@]} -eq 0 ]]; then
  if [[ "$SAN" == "address" ]]; then
    PKGS=(LinuxRuntime Posix GLib GObject Gio Portal Sqlite3 Audio Cairo Pango Gdk Gsk Secret Gst GstVideo Soup Gtk Adw)
  else
    PKGS=(LinuxRuntime Posix GLib GObject Gio Sqlite3 Audio Cairo Pango Gdk Gsk Secret Gst GstVideo Gtk Adw)
  fi
fi

IMAGE="${LINUX_DOCKER_IMAGE:-mbt-linux-ci}"
if [[ "${LINUX_DOCKER_REBUILD:-0}" == 1 ]] || ! docker image inspect "${IMAGE}" >/dev/null 2>&1; then
  echo "==> docker build ${IMAGE}"
  docker build -t "${IMAGE}" scripts/docker
fi

docker_env=(-e "SAN=${SAN}" -e "PKGS=${PKGS[*]}")
if [[ -n "${ASAN_OPTIONS+x}" ]]; then
  docker_env+=(-e "ASAN_OPTIONS=${ASAN_OPTIONS}")
fi
if [[ -n "${UBSAN_OPTIONS+x}" ]]; then
  docker_env+=(-e "UBSAN_OPTIONS=${UBSAN_OPTIONS}")
fi
if [[ -n "${LSAN_OPTIONS+x}" ]]; then
  docker_env+=(-e "LSAN_OPTIONS=${LSAN_OPTIONS}")
fi
if [[ -n "${TSAN_OPTIONS+x}" ]]; then
  docker_env+=(-e "TSAN_OPTIONS=${TSAN_OPTIONS}")
fi

docker run --rm --init "${docker_env[@]}" -v "$PWD":/src:ro "${IMAGE}" bash -c '
  set -uo pipefail
  export LINUX_SANITIZE="${SAN}"
  export MOON_CC="/work/scripts/sanitize-cc/cc"
  export MOON_AR="/usr/bin/ar"
  export ASAN_OPTIONS="${ASAN_OPTIONS:-detect_leaks=1:halt_on_error=1}"
  export UBSAN_OPTIONS="${UBSAN_OPTIONS:-print_stacktrace=1:halt_on_error=1}"
  export LSAN_OPTIONS="${LSAN_OPTIONS:-suppressions=/work/scripts/lsan-linux.supp}"
  export TSAN_OPTIONS="${TSAN_OPTIONS:-halt_on_error=1:suppressions=/work/scripts/tsan-linux.supp}"
  export WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1
  export WEBKIT_DISABLE_DMABUF_RENDERER=1

  mkdir -p /work && cd /src
  tar --exclude=./_build --exclude=./_cache --exclude=./_release --exclude=./.git \
      --exclude=./reference --exclude=./metadata --exclude=./.direnv --exclude=./scratchpad \
      -cf - . | tar -xf - -C /work
  cd /work

  echo "==> sanitizer=${SAN} MOON_CC=${MOON_CC}; $(moon version | head -1); gtk4 $(pkg-config --modversion gtk4); glib $(pkg-config --modversion glib-2.0)"

  for p in $PKGS; do
    if [[ ! -d "$p" ]]; then
      echo "linux-sanitize (${SAN}) $p: no such package" >&2
      exit 1
    fi
    pkg_tsan_opts="${TSAN_OPTIONS}"
    if [[ "${SAN}" == "thread" && ( "$p" == "Gtk" || "$p" == "Adw" ) && "${pkg_tsan_opts}" != *"detect_deadlocks="* ]]; then
      # Uninstrumented GTK4/GLib/Mesa lock pairs cross shared-library boundaries
      # on Ubuntu 24.04, overflowing GCC libtsan'\''s fixed 64-entry per-thread lock
      # table (`sanitizer_deadlock_detector.h:67 CHECK n_all_locks_ < 0x40`).
      # Keep detect_deadlocks=1 enabled for all non-GTK packages.
      pkg_tsan_opts="${pkg_tsan_opts}:detect_deadlocks=0"
    fi
    if [[ "$p" == "Portal" ]]; then
      out="$(TSAN_OPTIONS="${pkg_tsan_opts}" timeout 180 dbus-run-session -- moon test "$p" --target native 2>&1)"
      rc=$?
    else
      out="$(TSAN_OPTIONS="${pkg_tsan_opts}" timeout 180 xvfb-run -a moon test "$p" --target native 2>&1)"
      rc=$?
    fi
    line="$(echo "$out" | grep -E "Total tests" | tail -1)"
    echo "linux-sanitize (${SAN}) $p: ${line:-ERROR (exit $rc)}"
    if [[ $rc -ne 0 || -z "$line" || "$line" != *"failed: 0."* ]]; then
      echo "$out" | tail -50
      exit 1
    fi
  done
'
