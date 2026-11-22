#!/bin/bash
# API freeze helper. Compares every package's public interface
# (`<Pkg>/pkg.generated.mbti`, written by moon check / moon info) against a
# saved baseline.
#
#   scripts/api-snapshot.sh save [DIR]   # copy current .mbti files to DIR
#   scripts/api-snapshot.sh diff [DIR]   # report removed (breaking) / added lines
# DIR defaults to $API_BASELINE_DIR, else the shared 0.1.0 baseline
# (<workspace>/mbt-platforms/api-baselines/linux/0.1.0 for <workspace>/github/mbt-linux).
set -euo pipefail
cd "$(dirname "$0")/.."
default_dir="${API_BASELINE_DIR:-$(cd ../.. && pwd)/mbt-platforms/api-baselines/linux/0.1.0}"
cmd="${1:-}"; dir="${2:-$default_dir}"
# LinuxTools (the generator) is not shipped (.moonignore), so not public API.
pkgs() { for f in */pkg.generated.mbti; do p="${f%%/*}"; [[ "$p" == LinuxTools ]] || echo "$p"; done; }
case "$cmd" in
  save)
    rm -rf "$dir"; mkdir -p "$dir"
    n=0; for p in $(pkgs); do cp "$p/pkg.generated.mbti" "$dir/$p.mbti"; n=$((n + 1)); done
    git rev-parse HEAD > "$dir/REVISION" 2>/dev/null || true
    echo "saved $n package interfaces to $dir"
    ;;
  diff)
    [[ -d "$dir" ]] || { echo "no baseline at $dir (run: $0 save)" >&2; exit 2; }
    broke="$(mktemp)"; rm -f "$broke"; trap 'rm -f "$broke"' EXIT
    for p in $(pkgs) $(cd "$dir" && ls *.mbti 2>/dev/null | sed 's/\.mbti$//'); do echo "$p"; done | sort -u |
    while read -r p; do
      old="$dir/$p.mbti"; new="$p/pkg.generated.mbti"
      if [[ ! -f "$new" ]]; then echo "REMOVED package $p"; echo 1 > "$broke"; continue; fi
      if [[ ! -f "$old" ]]; then echo "added package $p"; continue; fi
      rm_lines="$(comm -23 <(sort -u "$old") <(sort -u "$new") | grep -v '^\s*$' || true)"
      add_n="$(comm -13 <(sort -u "$old") <(sort -u "$new") | grep -vc '^\s*$' || true)"
      rm_n="$(printf '%s' "$rm_lines" | grep -c . || true)"
      if [[ "$rm_n" != 0 ]]; then
        echo "BREAKING $p: -$rm_n +$add_n"; printf '%s\n' "$rm_lines" | head -20 | sed 's/^/  - /'
        echo 1 > "$broke"
      elif [[ "$add_n" != 0 ]]; then
        echo "additive $p: +$add_n"
      fi
    done
    if [[ -f "$broke" ]]; then exit 1; fi
    echo "no breaking API changes"
    ;;
  *) echo "usage: $0 save|diff [DIR]" >&2; exit 2 ;;
esac