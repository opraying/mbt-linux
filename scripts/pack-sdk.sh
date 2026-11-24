#!/usr/bin/env bash
# Build a consumer-facing source SDK tarball that includes generated stubs.
#
# Consumers do NOT need LinuxTools or GIR metadata. They only need pkg-config
# and the target native libraries (glib-2.0 / gtk4).
#
# Usage:
#   ./scripts/pack-sdk.sh              # pack current tree (requires generated/)
#   ./scripts/pack-sdk.sh --generate   # run LinuxTools generate first, then pack
#   ./scripts/pack-sdk.sh --check      # pack then publish-check inside stage
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

DO_GENERATE=0
DO_CHECK=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --generate) DO_GENERATE=1; shift ;;
    --check) DO_CHECK=1; shift ;;
    -j|--jobs) shift 2 ;;
    -j*|--jobs=*) shift ;;
    -h|--help)
      sed -n '2,11p' "$0"
      exit 0
      ;;
    *)
      echo "unknown arg: $1" >&2
      exit 1
      ;;
  esac
done

VERSION="$(python3 - <<'PY'
import re
text = open("moon.mod").read()
m = re.search(r'version\s*=\s*"([^"]+)"', text)
print(m.group(1) if m else "0.0.0")
PY
)"
NAME="linux-${VERSION}"
OUT_ROOT="_release"
TARBALL="${OUT_ROOT}/${NAME}.tar.gz"
mkdir -p "${OUT_ROOT}"
TMP="$(mktemp -d "${OUT_ROOT}/.pack.XXXXXX")"
STAGE="${TMP}/${NAME}"
trap 'rm -rf "${TMP}"' EXIT

if [[ "${DO_GENERATE}" -eq 1 ]]; then
  echo "==> generate"
  ./scripts/linux-build.sh generate
fi

if [[ ! -d generated/GLib || ! -d generated/Gtk ]]; then
  echo "error: generated/ missing; run with --generate or: ./scripts/linux-build.sh generate" >&2
  exit 1
fi

echo "==> staging ${STAGE}"
mkdir -p "${STAGE}"

# Keep symlinks into generated/ intact (matches .moonignore exclusions).
rsync -a \
  --exclude '/LinuxTools/' \
  --exclude '/examples/' \
  --exclude '/reference/' \
  --exclude '/metadata/' \
  --exclude '.git/' \
  --exclude '.direnv/' \
  --exclude '_build/' \
  --exclude '_cache/' \
  --exclude '_release/' \
  --exclude '.worktrees/' \
  --exclude 'scratchpad/' \
  --exclude '**/pkg.generated.mbti' \
  --exclude '**/src/**/*.rs' \
  --exclude '**/tests/**/*.rs' \
  --exclude '**/src/generated/' \
  --exclude '.DS_Store' \
  ./ "${STAGE}/"

broken=0
while IFS= read -r -d '' link; do
  base="$(basename "${link}")"
  case "${base}" in
    *.generated.c|*.generated.mbt) ;;
    *) continue ;;
  esac
  if [[ ! -e "${link}" ]]; then
    echo "error: broken generated symlink in stage: ${link}" >&2
    broken=1
  fi
done < <(find "${STAGE}" -type l -print0)
if [[ "${broken}" -ne 0 ]]; then
  exit 1
fi

ngen="$(find "${STAGE}/generated" -type f \( -name '*.generated.mbt' -o -name '*.generated.c' \) | wc -l | tr -d ' ')"
echo "==> packaged generated stubs: ${ngen}"
if [[ "${ngen}" -lt 10 ]]; then
  echo "error: expected generated stubs under generated/, found ${ngen}" >&2
  exit 1
fi

echo "==> writing ${TARBALL}"
mkdir -p "${OUT_ROOT}"
rm -rf "${OUT_ROOT}/${NAME}"
mv "${STAGE}" "${OUT_ROOT}/${NAME}"
STAGE="${OUT_ROOT}/${NAME}"
trap - EXIT
rm -rf "${TMP}"
if command -v pigz >/dev/null 2>&1; then
  tar -C "${OUT_ROOT}" -cf - "${NAME}" | pigz -1 > "${TARBALL}"
else
  GZIP=-1 tar -C "${OUT_ROOT}" -czf "${TARBALL}" "${NAME}"
fi
ls -lh "${TARBALL}"

cat > "${OUT_ROOT}/INSTALL.md" <<EOF
# Install opraying/linux ${VERSION} (source SDK)

This tarball includes pre-generated GTK 4 / GLib / GObject / Gio facades under \`generated/\`.
You do **not** need \`LinuxTools\` or \`.gir\` files to use it.

## Requirements

- Linux (or macOS with Homebrew \`glib\`/\`gtk4\`): \`pkg-config\` + \`libglib-2.0\` / \`libgtk-4.so.1\`
- MoonBit toolchain (\`moon\`)
- Node.js (for \`scripts/prebuild.mjs\`)

## Use via moon.work

\`\`\`bash
tar -xzf ${NAME}.tar.gz
\`\`\`

\`\`\`
// moon.work
members = [
  "${NAME}",
  "hello-app",
]
\`\`\`

See \`scripts/test-sdk-consumer.sh\` for a complete consumer workspace.
EOF

if [[ "${DO_CHECK}" -eq 1 ]]; then
  echo "==> publish-check inside stage"
  (
    cd "${STAGE}"
    ./scripts/check-tree.sh
    moon check Gtk --target native --deny-warn
  )
fi

echo "==> pack done: ${TARBALL}"
