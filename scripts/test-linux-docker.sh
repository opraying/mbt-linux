#!/usr/bin/env bash
# Run the Linux tests inside a container with the real libgtk-4.so.1, Xvfb and
# MoonBit (scripts/docker/Dockerfile: Ubuntu 24.04, GTK 4.14, GLib 2.80).
#
# Usage:
#   ./scripts/test-linux-docker.sh                 # default package set + examples
#   ./scripts/test-linux-docker.sh LinuxRuntime GLib # only these packages
#   LINUX_DOCKER_REBUILD=1 ./scripts/test-linux-docker.sh   # rebuild the image
#
# The tree is copied into the container (without _build / _cache / .git) so the
# host's macOS build products never mix with the Linux ones. generated/ is
# copied: the container needs neither the GIR snapshot nor LinuxTools.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

IMAGE="${LINUX_DOCKER_IMAGE:-mbt-linux-ci}"
if [[ "${LINUX_DOCKER_REBUILD:-0}" == 1 ]] || ! docker image inspect "${IMAGE}" >/dev/null 2>&1; then
  echo "==> docker build ${IMAGE}"
  docker build -t "${IMAGE}" scripts/docker
fi

PKGS=("$@")
if [[ ${#PKGS[@]} -eq 0 ]]; then
  PKGS=(LinuxRuntime Posix GLib GObject Gio GLibUnix GioUnix Portal Sqlite3 Audio Cairo Graphene Pango PangoCairo GdkPixbuf Gdk GdkWayland GdkX11 Gsk Gtk Adw Rsvg Secret Notify Soup GtkSource Gst GstBase GstAudio GstVideo GstApp JavaScriptCore WebKit)
fi

docker run --rm --init -e "PKGS=${PKGS[*]}" -v "$PWD":/src:ro "${IMAGE}" bash -c '
  set -uo pipefail
  export WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1
  export WEBKIT_DISABLE_DMABUF_RENDERER=1
  mkdir -p /work && cd /src
  tar --exclude=./_build --exclude=./_cache --exclude=./_release --exclude=./.git \
      --exclude=./reference --exclude=./metadata --exclude=./.direnv --exclude=./scratchpad \
      -cf - . | tar -xf - -C /work
  cd /work
  echo "==> $(moon version | head -1); gtk4 $(pkg-config --modversion gtk4); libadwaita $(pkg-config --modversion libadwaita-1 2>/dev/null || echo none); glib $(pkg-config --modversion glib-2.0)"
  fail=0
  echo "==> moon check --deny-warn --target native"
  moon check --deny-warn --target native || fail=1
  for p in $PKGS; do
    [[ -d "$p" ]] || { echo "skip $p (no such package)"; continue; }
    if [[ "$p" == "Portal" || "$p" == "Gio" ]]; then
      out="$(dbus-run-session -- moon test --deny-warn "$p" --target native 2>&1)"
    else
      out="$(xvfb-run -a moon test --deny-warn "$p" --target native 2>&1)"
    fi
    line="$(echo "$out" | grep -E "Total tests" | tail -1)"
    echo "linux $p: ${line:-ERROR}"
    if [[ -z "$line" || "$line" != *"failed: 0."* ]]; then echo "$out" | tail -30; fail=1; fi
  done
  if [[ -d examples/hello ]]; then
    echo "==> examples/hello"
    moon run examples/hello --target native || fail=1
  fi
  if [[ -d examples/counter ]]; then
    echo "==> xvfb-run examples/counter --smoke"
    xvfb-run -a moon run examples/counter --target native -- --smoke || fail=1
  fi
  if [[ -d examples/showcase ]]; then
    echo "==> xvfb-run examples/showcase --smoke"
    xvfb-run -a moon run examples/showcase --target native -- --smoke || fail=1
  fi
  if [[ -d examples/adw_showcase ]]; then
    echo "==> xvfb-run examples/adw_showcase --smoke"
    xvfb-run -a moon run examples/adw_showcase --target native -- --smoke || fail=1
  fi
  if [[ -d examples/code_studio ]]; then
    echo "==> xvfb-run examples/code_studio --smoke"
    xvfb-run -a moon run examples/code_studio --target native -- --smoke || fail=1
  fi
  if [[ -d examples/web_studio ]]; then
    echo "==> xvfb-run examples/web_studio --smoke"
    xvfb-run -a moon run examples/web_studio --target native -- --smoke || fail=1
  fi
  exit $fail
'
