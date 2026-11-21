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
  generate [Pkg ...] [--with-deps] [--force]
                           Run GtkTools GIR -> MoonBit + C generator.
  check [Pkg ...]          Run 0-warning `moon check` across packages (or all).
  test [Pkg ...]           Run `moon test` on packages (default: host-linkable set).
  build <path>             Run `moon build <path> --target native`.
  run <path> [-- args...]  Run `moon run <path> --target native`.
  publish-check [Pkg ...]  Verify generated symlinks + 0-warning check.
  pack [--generate] [--check]
                           Stage consumer SDK tarball under _release/.
EOF
}

if [[ $# -eq 0 ]]; then
  usage
  exit 1
fi

CMD="$1"
shift

all_packages() {
  local p
  echo "GtkRuntime"
  echo "GtkTools"
  for p in */translation-config.toml; do
    echo "${p%%/translation-config.toml}"
  done
  if [[ -d Portal ]]; then
    echo "Portal"
  fi
}

host_test_packages() {
  if [[ "$(uname -s)" == "Darwin" ]]; then
    if pkg-config --exists gtk4 2>/dev/null || PKG_CONFIG_PATH="/opt/homebrew/lib/pkgconfig:/usr/local/lib/pkgconfig" pkg-config --exists gtk4 2>/dev/null; then
      echo "GtkRuntime GtkTools GLib GObject Gio GLibUnix Portal Cairo Graphene Pango PangoCairo GdkPixbuf Gdk Gsk Gtk"
    else
      echo "GtkRuntime GtkTools GLib GObject Gio GLibUnix Portal Cairo"
    fi
  else
    echo "GtkRuntime GtkTools GLib GObject Gio GLibUnix GioUnix Portal Cairo Graphene Pango PangoCairo GdkPixbuf Gdk GdkWayland GdkX11 Gsk Gtk Adw Rsvg Secret Notify Soup GtkSource Gst GstBase GstAudio GstVideo JavaScriptCore WebKit"
  fi
}

case "${CMD}" in
  generate)
    moon run GtkTools --target native -- generate "$@"
    ;;
  check)
    PKGS=("$@")
    if [[ ${#PKGS[@]} -eq 0 ]]; then
      while IFS= read -r line; do
        PKGS+=("${line}")
      done < <(all_packages)
      for ex in examples/*/; do
        [[ -f "${ex}moon.pkg" ]] && PKGS+=("${ex%/}")
      done
    fi
    fail=0
    for p in "${PKGS[@]}"; do
      if ! out="$(moon check "${p}" --target native --deny-warn 2>&1)"; then
        echo "check FAIL: ${p}" >&2
        echo "${out}" >&2
        fail=1
      else
        echo "check ok: ${p}"
      fi
    done
    exit "${fail}"
    ;;
  test)
    PKGS=("$@")
    if [[ ${#PKGS[@]} -eq 0 ]]; then
      read -r -a PKGS <<< "$(host_test_packages)"
    fi
    fail=0
    for p in "${PKGS[@]}"; do
      echo "==> moon test ${p}"
      moon test "${p}" --target native || fail=1
    done
    exit "${fail}"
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
  -h|--help|help)
    usage
    ;;
  *)
    echo "error: unknown command '${CMD}'" >&2
    usage >&2
    exit 1
    ;;
esac
