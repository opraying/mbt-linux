#!/usr/bin/env bash
# Main CI gate: tree integrity, LinuxTools tests, 0-warning check across all
# packages & examples, host native tests, examples/hello smoke, library floor
# gate and (when a baseline exists) the public API diff.
# Pass --docker to also run the full Linux libgtk-4.so.1 + Xvfb suite.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

echo "==> 1. check-tree"
./scripts/check-tree.sh

echo "==> 1b. extern-abi"
node ./scripts/check-c-extern-abi.mjs

echo "==> 1c. mbt-idioms"
node ./scripts/check-mbt-idioms.mjs

echo "==> 1d. moonfmt (tracked MoonBit sources)"
./scripts/check-fmt.sh

echo "==> 2. host native tests"
./scripts/linux-build.sh test

echo "==> 3. whole-module 0-warning check (one moon process)"
./scripts/linux-build.sh check

echo "==> 4. examples/hello"
moon run examples/hello --target native

echo "==> 5. library floor gate (no symbol newer than max_version)"
./scripts/check-min-version.sh

if [[ -n "${API_BASELINE_DIR:-}" ]]; then
  baseline="$API_BASELINE_DIR"
else
  baseline_root="$(cd ../.. && pwd)/mbt-platforms/api-baselines/linux"
  latest=""
  if [[ -d "$baseline_root" ]]; then
    latest="$(ls -1 "$baseline_root" 2>/dev/null | grep -E '^[0-9]+\.[0-9]+\.[0-9]+$' | sort -t. -k1,1n -k2,2n -k3,3n | tail -n 1 || true)"
  fi
  baseline="${latest:+$baseline_root/$latest}"
fi
if [[ -n "$baseline" && -d "$baseline" ]]; then
  echo "==> 6. API diff vs $baseline"
  ./scripts/api-snapshot.sh diff "$baseline"
else
  echo "==> 6. API diff skipped (no baseline under ${baseline_root:-$baseline}; set API_BASELINE_DIR)"
fi

if [[ "${1:-}" == "--docker" ]]; then
  echo "==> Linux Docker matrix"
  ./scripts/test-linux-docker.sh
fi