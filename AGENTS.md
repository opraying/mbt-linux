# linux (mbt-linux)

MoonBit bindings to the Linux desktop through GTK 4. **No Rust dependency.** Nothing is generated yet.

One binding. Do not add a package per distribution. Ubuntu, Fedora, Arch, and Debian differ in package names; the C API is `Gtk-4.0` and the library soname is `libgtk-4.so.1`. Generate from one `.gir` snapshot.

## Order

1. GLib, GObject, and Gio.
2. GTK 4 only. GTK 3 is a different API.
3. libadwaita later. It is not required for a window.
4. xdg-desktop-portal for files and notifications.

Qt is a later project. Its ABI is C++. deb, rpm, and Flatpak are packaging, not a second binding.

## Layout

| Path | Role |
| --- | --- |
| `README.md` | Human introduction |
| `AGENTS.md` | This file |

There is no generator, runtime, or test command yet. Do not invent a package layout until the first GIR import exists.
