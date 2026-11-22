#!/usr/bin/env bash
# Clone the gtk-rs reference trees and snapshot the .gir files LinuxTools reads.
#
#   reference/gir-files      GIR snapshot (gtk-rs/gir-files)
#   reference/gtk-rs-core    glib / gio / gobject Rust crates (port reference)
#   reference/gtk4-rs        gdk4 / gsk4 / gtk4 Rust crates (port reference)
#   metadata/gir/*.gir       the snapshot LinuxTools generates from
#
# Rust is only a reference here; nothing in this module builds or links it.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

mkdir -p reference metadata/gir
clone() {
  local url="$1" dir="$2"
  if [[ -d "reference/${dir}/.git" ]]; then
    echo "==> reference/${dir} present"
  else
    echo "==> clone ${url}"
    git clone --depth 1 "${url}" "reference/${dir}"
  fi
}
# Pinned so a cold checkout regenerates the committed API byte-for-byte
# (override with GIR_FILES_REV=<sha|branch>).
GIR_FILES_REV="${GIR_FILES_REV:-fe7ca3e797b319c078a93b24b3964865d8392607}"
if [[ ! -d reference/gir-files/.git ]]; then
  echo "==> fetch gtk-rs/gir-files @ ${GIR_FILES_REV}"
  git init -q reference/gir-files
  git -C reference/gir-files remote add origin https://github.com/gtk-rs/gir-files.git
fi
if [[ "$(git -C reference/gir-files rev-parse HEAD 2>/dev/null)" != "${GIR_FILES_REV}" ]]; then
  git -C reference/gir-files fetch -q --depth 1 origin "${GIR_FILES_REV}"
  git -C reference/gir-files checkout -q --detach FETCH_HEAD
fi
clone https://github.com/gtk-rs/gtk-rs-core.git gtk-rs-core
clone https://github.com/gtk-rs/gtk4-rs.git gtk4-rs

GIRS=(GLib-2.0 GObject-2.0 Gio-2.0 GLibUnix-2.0 GioUnix-2.0 cairo-1.0 Pango-1.0 PangoCairo-1.0 GdkPixbuf-2.0
  Graphene-1.0 HarfBuzz-0.0 freetype2-2.0 xlib-2.0 Gdk-4.0 GdkWayland-4.0 GdkX11-4.0 Gsk-4.0 Gtk-4.0)
for g in "${GIRS[@]}"; do
  if [[ -f "reference/gir-files/${g}.gir" ]]; then
    cp "reference/gir-files/${g}.gir" "metadata/gir/${g}.gir"
  else
    echo "warn: reference/gir-files/${g}.gir missing" >&2
  fi
done
# Not in gtk-rs/gir-files: taken from the Ubuntu 24.04 floor distro's
# /usr/share/gir-1.0 (the -dev packages in scripts/docker/Dockerfile), either
# on this host or from the mbt-linux-ci image when the host lacks them.
SYS_GIRS=(Adw-1 GtkSource-5 Gst-1.0 GstBase-1.0 GstAudio-1.0 GstVideo-1.0 GstApp-1.0 GstTag-1.0
  JavaScriptCore-6.0 WebKit-6.0 Notify-0.7 Rsvg-2.0 Secret-1 Soup-3.0)
SYS_DIR="${GIR_SYSTEM_DIR:-/usr/share/gir-1.0}"
missing=()
for g in "${SYS_GIRS[@]}"; do
  if [[ -f "${SYS_DIR}/${g}.gir" ]]; then
    cp "${SYS_DIR}/${g}.gir" "metadata/gir/${g}.gir"
  elif [[ ! -f "metadata/gir/${g}.gir" ]]; then
    missing+=("${g}.gir")
  fi
done
if [[ ${#missing[@]} -gt 0 ]]; then
  if command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; then
    IMAGE="${LINUX_DOCKER_IMAGE:-mbt-linux-ci}"
    docker image inspect "${IMAGE}" >/dev/null 2>&1 || docker build -t "${IMAGE}" scripts/docker
    echo "==> ${#missing[@]} GIRs from ${IMAGE}:/usr/share/gir-1.0"
    docker run --rm "${IMAGE}" tar -C /usr/share/gir-1.0 -cf - "${missing[@]}" | tar -xf - -C metadata/gir
  else
    echo "warn: missing ${missing[*]} (install the -dev packages, set GIR_SYSTEM_DIR, or start Docker)" >&2
  fi
fi
echo "==> metadata/gir: $(ls metadata/gir | wc -l | tr -d ' ') files"