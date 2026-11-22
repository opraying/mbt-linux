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
clone https://github.com/gtk-rs/gir-files.git gir-files
clone https://github.com/gtk-rs/gtk-rs-core.git gtk-rs-core
clone https://github.com/gtk-rs/gtk4-rs.git gtk4-rs

GIRS=(GLib-2.0 GObject-2.0 Gio-2.0 GLibUnix-2.0 GioUnix-2.0 cairo-1.0 Pango-1.0 PangoCairo-1.0 GdkPixbuf-2.0
  Graphene-1.0 HarfBuzz-0.0 freetype2-2.0 Gdk-4.0 GdkWayland-4.0 GdkX11-4.0 Gsk-4.0 Gtk-4.0)
for g in "${GIRS[@]}"; do
  if [[ -f "reference/gir-files/${g}.gir" ]]; then
    cp "reference/gir-files/${g}.gir" "metadata/gir/${g}.gir"
  else
    echo "warn: reference/gir-files/${g}.gir missing" >&2
  fi
done
echo "==> metadata/gir: $(ls metadata/gir | wc -l | tr -d ' ') files"
