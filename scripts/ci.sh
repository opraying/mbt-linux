#!/usr/bin/env bash
# Main CI gate: tree integrity, GtkTools tests, 0-warning check across all
# packages & examples, host native tests, and examples/hello smoke.
# Pass --docker to also run the full Linux libgtk-4.so.1 + Xvfb suite.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

echo "==> check-tree"
./scripts/check-tree.sh

echo "==> GtkTools unit tests"
moon test GtkTools --target native

echo "==> 0-warning check (all packages + examples)"
./scripts/linux-build.sh check

echo "==> host native tests"
./scripts/linux-build.sh test

echo "==> examples/hello"
moon run examples/hello --target native

if [[ "${1:-}" == "--docker" ]]; then
  echo "==> Linux Docker matrix"
  ./scripts/test-linux-docker.sh
fi
