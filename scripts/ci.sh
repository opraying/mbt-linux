#!/usr/bin/env bash
# Main CI gate: tree integrity, LinuxTools tests, 0-warning check across all
# packages & examples, host native tests, and examples/hello smoke.
# Pass --docker to also run the full Linux libgtk-4.so.1 + Xvfb suite.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

echo "==> 1. check-tree"
./scripts/check-tree.sh

echo "==> 2. host native tests"
./scripts/linux-build.sh test

echo "==> 3. whole-module 0-warning check (one moon process)"
./scripts/linux-build.sh check

echo "==> 4. examples/hello"
moon run examples/hello --target native

if [[ "${1:-}" == "--docker" ]]; then
  echo "==> Linux Docker matrix"
  ./scripts/test-linux-docker.sh
fi
