#!/usr/bin/env bash
# Scaffold a minimal runnable GTK 4 example app under examples/<name>/.
# Usage: ./scripts/new-app.sh <name>
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

if [[ $# -ne 1 ]]; then
  echo "Usage: ./scripts/new-app.sh <name>" >&2
  exit 1
fi

NAME="$1"
if [[ ! "${NAME}" =~ ^[a-zA-Z0-9_-]+$ ]]; then
  echo "error: app name must match ^[a-zA-Z0-9_-]+$ (got '${NAME}')" >&2
  exit 1
fi

DIR="examples/${NAME}"
if [[ -e "${DIR}" ]]; then
  echo "error: ${DIR} already exists" >&2
  exit 1
fi

mkdir -p "${DIR}"

cat > "${DIR}/moon.pkg" <<'EOF'
import {
  "opraying/linux/Gio",
  "opraying/linux/Gtk",
}

pkgtype(kind: "executable")

supported_targets = "native"
EOF

cat > "${DIR}/main.mbt" <<EOF
///|
fn main {
  let app = @Gtk.Application::new(
    Some("org.opraying.linux.${NAME}"),
    @Gio.ApplicationFlags::default_flags(),
  )
  let _ = app.connect_activate(fn(_app) {
    let win = @Gtk.ApplicationWindow::new(app)
    win.set_title(title="${NAME}")
    win.set_default_size(400, 260)
    let label = @Gtk.Label::new(str="Hello from ${NAME}")
    win.set_child(child=label)
    win.present()
  })
  ignore(app.run())
}
EOF

echo "Created ${DIR}/ (run with: moon run ${DIR} --target native)"
