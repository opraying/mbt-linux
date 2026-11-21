// MoonBit bindings for the Linux desktop. GTK 4 is the toolkit.
// GLib, GObject, and Gio are the base. GtkTools generates from Gtk-4.0 GIR.
//
// Shipping: BUILD.md ("Shipping"). Packaging filter: .moonignore.

name = "opraying/linux"

version = "0.1.0"

repository = "https://github.com/opraying/mbt-linux"

readme = "README.md"

license = "Apache-2.0"

keywords = [ "gtk", "gtk4", "libadwaita", "adw", "glib", "portal", "linux", "moonbit" ]

preferred_target = "native"

supported_targets = "native"

description = "GTK 4 / Libadwaita / XDG Portal / GLib / GObject / Gio bindings for MoonBit"

// Per-package pkg-config link flags from generated/*/link.json.
// See scripts/prebuild.py.

options(
  "--moonbit-unstable-prebuild": "scripts/prebuild.py",
)
