#!/usr/bin/env bash
# Unpack a packed SDK tarball into a temporary workspace and run a minimal
# consumer app via moon.work (without LinuxTools or GIR metadata).
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

ROOT="$(pwd)"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/linux-sdk-consumer.XXXXXX")"
trap 'rm -rf "${WORK}"' EXIT

mkdir -p _release
TARBALL="$(ls -1 "${ROOT}"/_release/linux-*.tar.gz 2>/dev/null | tail -1 || true)"

if [[ "${LINUX_SDK_REUSE:-0}" != 1 || -z "${TARBALL}" || ! -f "${TARBALL}" ]]; then
  echo "==> packing SDK"
  ./scripts/pack-sdk.sh
  TARBALL="$(ls -1 "${ROOT}"/_release/linux-*.tar.gz | tail -1)"
fi

SDK="$(basename "${TARBALL}" .tar.gz)"
tar -xzf "${TARBALL}" -C "${WORK}"
for d in LinuxTools examples reference metadata; do
  if [[ -e "${WORK}/${SDK}/${d}" ]]; then
    echo "error: packed SDK contains ${d}/ (see .moonignore / pack-sdk.sh)" >&2
    exit 1
  fi
done

DEMO="${WORK}/hello-app"
mkdir -p "${DEMO}"

cat > "${WORK}/moon.work" <<EOF
members = [
  "${SDK}",
  "hello-app",
]
EOF

cat > "${DEMO}/moon.mod" <<EOF
name = "demo/hello-app"
version = "0.1.0"
import {
  "opraying/linux@0.1.0",
}
preferred_target = "native"
supported_targets = "native"
EOF

cat > "${DEMO}/moon.pkg" <<'EOF'
import {
  "opraying/linux/LinuxRuntime",
  "opraying/linux/GLib",
  "opraying/linux/GObject",
  "opraying/linux/Gio",
}
pkgtype(kind: "executable")
supported_targets = "native"
EOF

cat > "${DEMO}/main.mbt" <<'EOF'
fn main {
  let tz = @GLib.TimeZone::new_utc()
  let dt = @GLib.DateTime::new_from_iso8601("2026-11-21T12:00:00Z", default_tz=tz).unwrap()
  let store = @Gio.ListStore::new(@GObject.Object::static_gtype())
  let act = @Gio.SimpleAction::new("demo")
  store.append(act)
  let loop_ = @GLib.MainLoop::new(None, false)
  let _ = @LinuxRuntime.timeout_add_once(5U, fn() { loop_.quit() })
  loop_.run()
  println("consumer ok: dt=\{dt.format_iso8601().unwrap()} items=\{store.get_n_items()}")
}
EOF

echo "==> tarball $(ls -lh "${TARBALL}" | awk '{print $5,$9}')"
du -sh "${WORK}/${SDK}" "${WORK}/${SDK}/generated"

echo "==> moon run consumer via workspace"
(
  cd "${DEMO}"
  moon check . --target native --deny-warn
  moon run . --target native
)
