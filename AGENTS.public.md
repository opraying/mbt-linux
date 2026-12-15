# opraying/linux — Consumer Guide

## Architecture

`opraying/linux` provides GTK 4, Libadwaita, GLib/GObject/Gio, WebKit 6, GStreamer, and XDG Desktop Portal bindings for `native` Linux targets. `LinuxRuntime` owns the C/MoonBit runtime spine: GObject/boxed lifetime management (`GObjectHandle`, `BoxedHandle`, `WeakRef`), `GError` conversion, `SubclassBuilder`, weak signal trampolines, `GLibMainLoopDriver`, and a scoped GIL. Module prebuild emits per-package `pkg-config --libs` flags on Linux or cached ELF stubs via `zig cc` when cross-linking.

## Packages

- Core runtime & hand-written: `LinuxRuntime`, `Portal`, `Audio`, `Posix`, `Sqlite3`
- GLib/Gio foundation: `GLib`, `GLibUnix`, `GObject`, `Gio`, `GioUnix`
- GTK 4 & rendering: `Gtk`, `Adw`, `Gdk`, `GdkPixbuf`, `GdkWayland`, `GdkX11`, `Gsk`, `Graphene`, `Cairo`, `Pango`, `PangoCairo`, `GtkSource`, `Rsvg`, `Notify`
- Web, media & services: `WebKit`, `JavaScriptCore`, `Soup`, `Secret`, `Gst`, `GstApp`, `GstAudio`, `GstBase`, `GstVideo`

## Common Usage Patterns

```moonbit
fn linux_demo() -> Unit {
  let kf = @GLib.KeyFile::new()
  let ini = "[app]\ntoolkit=gtk4\n"
  try {
    ignore(kf.load_from_data(ini, ini.length().to_uint64()))
    println(kf.get_string("app", "toolkit"))
  } catch {
    e => println("GLib error: \{e}")
  }

  let loop_ = @GLib.MainLoop::new(None, false)
  let _ = @LinuxRuntime.timeout_add_once(10U, fn() { loop_.quit() })
  loop_.run()
}
```

- Downcast GObjects safely with `@LinuxRuntime.cast(obj)` (returns `U?`).
- Bind signal lifetimes to target objects with `@LinuxRuntime.connect_void_weak(src, "clicked", target, fn(t) { ... })` or `handler_id.bind_lifetime(src, target)`.

## Consumer Invariants & Pitfalls

- **Signal reference cycles**: Strong closures capturing widgets/controllers leak GObjects. Use `connect_void_weak`, `connect_object_weak`, `connect_notify_weak`, `WeakRef::new`, or `SignalHandlerId::bind_lifetime`.
- **Main-thread UI rule**: GTK and Adwaita widgets are main-thread-only. Marshal cross-thread updates with `@LinuxRuntime.dispatch_main`, `MainThreadMarker`, or `@LinuxRuntime.run_on_main_async`.
- **Keep owners alive across raw calls**: Retain `GObjectHandle`/`BoxedHandle`/`Bytes` across raw pointer interop with `@LinuxRuntime.keep_alive_gobject` / `keep_alive_boxed` / `keep_alive_bytes`.
- **Real-time thread GIL ban**: Never acquire the MoonBit GIL on real-time audio callbacks (`@LinuxRuntime.is_realtime_thread()`).
- **Library baseline**: Binaries link standard GTK 4.14 / GLib 2.80 sonames for cross-distro portability.
- **Zero-Docker app packaging (`mx`)**: Use **`mx`** (`opraying/xtool`) with `mbt-app.toml` to cross-compile and package `.deb`, `.rpm`, `.AppImage`, and `.tar.gz` bundles (`mx sdk install linux-stubs`, `mx pack -t linux-x86_64|linux-arm64`, `mx sign --gpg`, `mx check`).
