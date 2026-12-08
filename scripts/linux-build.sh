#!/usr/bin/env bash
# Unified generate, check, test, build, run, publish-check, and pack CLI for mbt-linux.
#
# Usage:
#   ./scripts/linux-build.sh generate [Pkg ...] [--with-deps] [--force]
#   ./scripts/linux-build.sh check [Pkg ...]
#   ./scripts/linux-build.sh test [Pkg ...]
#   ./scripts/linux-build.sh build <pkg_or_example>
#   ./scripts/linux-build.sh run <pkg_or_example> [-- args...]
#   ./scripts/linux-build.sh publish-check [Pkg ...]
#   ./scripts/linux-build.sh pack [--generate] [--check]
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
cd "${REPO_ROOT}"

usage() {
  cat <<'EOF'
Usage:
  ./scripts/linux-build.sh <command> [args...]

Commands:
  generate [Pkg ...] [--with-deps] [-j N|--jobs N] [--force]
                           Run LinuxTools GIR -> MoonBit + C generator.
  check [Pkg ...]          Run ONE `moon check --deny-warn --target native` (whole module or named Pkg ...).
  test [Pkg ...]           Run `moon test --target native` on packages (default: host-linkable set).
  build <path>             Run `moon build <path> --target native`.
  run <path> [-- args...]  Run `moon run <path> --target native`.
  publish-check [Pkg ...]  Verify generated symlinks + 0-warning check.
  pack [--generate] [--check] [-j N]
                           Stage consumer SDK tarball under _release/.
EOF
}

if [[ $# -eq 0 ]]; then
  usage
  exit 1
fi

CMD="$1"
shift

strip_pkg_prefix() {
  local p="$1"
  p="${p#opraying/linux/}"
  p="${p#linux/}"
  echo "${p}"
}

host_test_packages() {
  if [[ "$(uname -s)" == "Darwin" ]]; then
    if pkg-config --exists gtk4 2>/dev/null || PKG_CONFIG_PATH="/opt/homebrew/lib/pkgconfig:/usr/local/lib/pkgconfig" pkg-config --exists gtk4 2>/dev/null; then
      echo "LinuxRuntime LinuxTools Posix GLib GObject Gio GLibUnix Portal Sqlite3 Audio Cairo Graphene Pango PangoCairo GdkPixbuf Gdk Gsk Gtk"
    else
      echo "LinuxRuntime LinuxTools Posix GLib GObject Gio GLibUnix Portal Sqlite3 Audio Cairo"
    fi
  else
    echo "LinuxRuntime LinuxTools Posix GLib GObject Gio GLibUnix GioUnix Portal Sqlite3 Audio Cairo Graphene Pango PangoCairo GdkPixbuf Gdk GdkWayland GdkX11 Gsk Gtk Adw Rsvg Secret Notify Soup GtkSource Gst GstBase GstAudio GstVideo GstApp JavaScriptCore WebKit"
  fi
}

case "${CMD}" in
  generate)
    gen_args=()
    while [[ $# -gt 0 ]]; do
      case "$1" in
        -j|--jobs)
          if [[ $# -lt 2 ]]; then
            echo "error: $1 requires an integer" >&2
            exit 1
          fi
          # Accepted for CLI parity; LinuxTools currently runs in one process.
          shift 2
          ;;
        -j*|--jobs=*)
          shift
          ;;
        -h|--help)
          usage
          exit 0
          ;;
        --*)
          gen_args+=("$1")
          shift
          ;;
        *)
          gen_args+=("$(strip_pkg_prefix "$1")")
          shift
          ;;
      esac
    done
    moon run LinuxTools --target native --release -- generate ${gen_args[@]+"${gen_args[@]}"}
    # moon is layout-sensitive: the formatter's output is the canonical form.
    # Normalise everything the generator wrote (moon.pkg files and
    # generated/**/*.generated.mbt) with moonfmt.
    ./scripts/check-fmt.sh write >/dev/null
    ;;
  check)
    PKGS=()
    for a in "$@"; do
      case "$a" in
        -h|--help) usage; exit 0 ;;
        *) PKGS+=("$(strip_pkg_prefix "$a")") ;;
      esac
    done
    if [[ ${#PKGS[@]} -eq 0 ]]; then
      moon check --deny-warn --target native
    else
      moon check --deny-warn --target native "${PKGS[@]}"
    fi
    ;;
  test)
    PKGS=()
    for a in "$@"; do
      case "$a" in
        -h|--help) usage; exit 0 ;;
        *) PKGS+=("$(strip_pkg_prefix "$a")") ;;
      esac
    done
    if [[ ${#PKGS[@]} -eq 0 ]]; then
      read -r -a PKGS <<< "$(host_test_packages)"
    fi
    moon test --target native "${PKGS[@]}"
    ;;
  build)
    moon build "$@" --target native
    ;;
  run)
    moon run "$@" --target native
    ;;
  publish-check)
    ./scripts/check-tree.sh
    "$0" check "$@"
    ;;
  pack)
    ./scripts/pack-sdk.sh "$@"
    ;;
  fmt)
    ./scripts/check-fmt.sh write
    ;;
  fmt-check)
    ./scripts/check-fmt.sh check
    ;;
  -h|--help|help)
    usage
    ;;
  *)
    echo "error: unknown command '${CMD}'" >&2
    usage >&2
    exit 1
    ;;
esac
