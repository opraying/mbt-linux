# linux

MoonBit bindings to the Linux desktop.

The toolkit is [GTK 4](https://docs.gtk.org/gtk4/). Distributions package it under different names and still provide the same library, `libgtk-4.so.1`. The bindings will be generated from the Gtk-4.0 introspection data.

GLib, GObject, and Gio are the base. GTK 3 is a separate API and is not a target. This repository is the starting point: the runtime and the generator are not written yet.
