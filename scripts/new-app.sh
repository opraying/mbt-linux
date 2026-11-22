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
  "moonbitlang/core/env",
  "opraying/linux/LinuxRuntime",
  "opraying/linux/Gtk",
}

pkgtype(kind: "executable")

supported_targets = "native"
EOF

cat > "${DIR}/main.mbt" <<EOF
///|
/// ${NAME}: GTK 4 counter (window + label + button). \`--smoke\` clicks the
/// button twice programmatically and exits 0 (CI / Xvfb).
fn main {
  let smoke = @env.args().contains("--smoke")
  let count : Ref[Int] = { val: 0 }
  @Gtk.run_app("org.opraying.linux.${NAME//-/_}", on_activate=fn(app) {
    let win = @Gtk.ApplicationWindow::new(app)
    win.set_title("${NAME}")
    win.set_default_size(360, 220)
    let vbox = @Gtk.Box::new(@Gtk.Orientation::Vertical, 12)
    let label = @Gtk.Label::new("Count: 0")
    let button = @Gtk.Button::new_with_label("Increment")
    let _sub = button.on_click(fn(_b) {
      count.val += 1
      label.set_label("Count: \\{count.val}")
    })
    vbox.append(label)
    vbox.append(button)
    win.set_child(Some(vbox))
    win.present()
    if smoke {
      @LinuxRuntime.emit_void(button, "clicked")
      @LinuxRuntime.emit_void(button, "clicked")
      let _ = @LinuxRuntime.on_timeout(1, fn() { win.close(); app.quit() }, once=true)
    }
  })
  if smoke {
    if count.val != 2 {
      abort("${NAME} smoke failed: count=\\{count.val}")
    }
    println("${NAME} smoke: ok (count=\\{count.val})")
  }
}
EOF

echo "Created ${DIR}/ (run with: moon run ${DIR} --target native)"