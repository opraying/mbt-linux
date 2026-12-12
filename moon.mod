// MoonBit bindings for the Linux desktop. GTK 4 is the toolkit.
// GLib, GObject, and Gio are the base. LinuxTools generates from Gtk-4.0 GIR.
//
// Shipping: BUILD.md ("Shipping"). Packaging filter: .moonignore.

name = "opraying/linux"

version = "0.1.12"

repository = "https://github.com/opraying/mbt-linux"

readme = "README.md"

license = "Apache-2.0"

keywords = [
  "gtk",
  "gtk4",
  "libadwaita",
  "adw",
  "webkit",
  "gstreamer",
  "glib",
  "portal",
  "linux",
  "moonbit",
]

preferred_target = "native"

supported_targets = "native"

description = "Linux desktop native SDK for MoonBit (GTK 4, Libadwaita, WebKit 6, GStreamer, GtkSource, Soup, Rsvg, Portal, GLib/Gio)"

// Per-package pkg-config link flags from generated/*/link.json.
// See scripts/prebuild.mbtx.

options(
  "--moonbit-unstable-prebuild": "scripts/prebuild.mbtx",
)
