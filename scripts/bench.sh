#!/usr/bin/env bash
# Run LinuxRuntime micro-benchmarks (`LINUX_BENCH=1`) and report generated code
# and tarball sizes.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

echo "==> Runtime micro-benchmarks (LINUX_BENCH=1)"
LINUX_BENCH=1 moon test LinuxRuntime --target native

echo ""
echo "==> Generated C/MoonBit footprint"
du -sh generated/*
if [[ -f _release/linux-0.1.0.tar.gz ]]; then
  ls -lh _release/linux-0.1.0.tar.gz
fi
