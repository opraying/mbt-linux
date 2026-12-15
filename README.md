# opraying/linux

MoonBit native bindings for the Linux desktop stack built on GLib, GObject, Gio, GTK 4, and Libadwaita, plus XDG Desktop Portals, PCM audio, POSIX, and SQLite helpers. A hand-written C/MoonBit runtime provides GObject/boxed handle ownership, weak signal helpers, `GError` bridging, `SubclassBuilder`, and `GLibMainLoopDriver` integration with `moonbitlang/core/async`.

## Supported Targets & Environment

- **Target**: `native` (Linux `x86_64` and `aarch64`, built against baseline GTK 4.14 / GLib 2.80 so binaries remain portable across distributions meeting that floor).
- **Target selection & linking**: Native Linux builds resolve `pkg-config --libs` automatically per imported package. For cross-linking from non-Linux hosts, set `MBT_TARGET` or `LINUX_TARGET` (`linux-x86_64`, `linux-aarch64`, `linux-arm64`), or `LINUX_CROSS=1` with `zig cc` available on `PATH`.

## Packages

`opraying/linux` ships 33 consumer packages:

- **Core Runtime & Hand-Written Packages**: `LinuxRuntime` (`GObjectHandle`, `BoxedHandle`, `WeakRef`, `GError`, `SubclassBuilder`, `SignalHandlerId`, `GLibMainLoopDriver`, `AsyncScope`, `MainThreadMarker`), `Portal` (XDG Desktop Portal D-Bus helpers), `Audio` (`AudioOutputStream`, `AudioInputStream` over PulseAudio/ALSA), `Posix`, `Sqlite3`
- **GLib / GObject / Gio Foundation**: `GLib`, `GLibUnix`, `GObject`, `Gio`, `GioUnix`
- **GTK 4 & Desktop UI**: `Gtk`, `Adw` (Libadwaita), `Gdk`, `GdkPixbuf`, `GdkWayland`, `GdkX11`, `Gsk`, `Graphene`, `Cairo`, `Pango`, `PangoCairo`, `GtkSource`, `Rsvg`, `Notify`
- **Web, Media & Platform Services**: `WebKit`, `JavaScriptCore`, `Soup`, `Secret`, `Gst`, `GstApp`, `GstAudio`, `GstBase`, `GstVideo`

## Usage

Add `opraying/linux` to `moon.mod`:

```json
{
  "deps": {
    "opraying/linux": "0.1.14"
  }
}
```

Example using `GLib`, `Gio`, and `LinuxRuntime`:

```moonbit
fn main {
  let tz = @GLib.TimeZone::new_utc()
  let dt = @GLib.DateTime::new_from_iso8601(
    "2026-11-21T12:00:00Z",
    default_tz=tz,
  ).unwrap()
  println("DateTime=\{dt.format_iso8601().unwrap()}")

  let store = @Gio.ListStore::new(@GObject.Object::static_gtype())
  let action = @Gio.SimpleAction::new("ping")
  let _ = action.connect_activate(fn(_a, _v) { println("ping") })
  store.append(action)
  action.activate(None)

  let loop_ = @GLib.MainLoop::new(None, false)
  let _ = @LinuxRuntime.timeout_add_once(5U, fn() { loop_.quit() })
  loop_.run()
}
```

## Runtime & Platform Notes

- **Ownership & Weak Signals**: GObjects implement `@LinuxRuntime.IsGObject` / `@LinuxRuntime.GObjectClass` (with floating references sunk automatically); boxed values implement `IsBoxed` / `BoxedClass`. To avoid reference cycles between widgets and signal closures, prefer `@LinuxRuntime.connect_void_weak`, `connect_object_weak`, `SignalHandlerId::bind_lifetime`, or `WeakRef`.
- **Errors & Main Loop**: GLib `GError **` outputs raise `@LinuxRuntime.GError`. Keep GTK/Adwaita calls on the main thread (`MainThreadMarker::run_on_main`, `@LinuxRuntime.run_on_main_async`), and use `GLibMainLoopDriver` or `run_async_with_glib` when mixing async tasks with GLib/GTK.
- **Real-Time Threads**: Never enter the MoonBit runtime or acquire the scoped GIL from real-time audio threads (`@LinuxRuntime.is_realtime_thread()`).
- **Zero-Docker App Cross-Build & Packaging (`mx`)**: For end-user Linux GTK 4 applications (`.deb`, `.rpm`, `.AppImage`, `.tar.gz`, ELF `DT_NEEDED`/`GLIBC_*` checks, and GPG signing without Docker), declare `mbt-app.toml` and use **`mx`** (`opraying/xtool`: `mx sdk install linux-stubs`, `mx sdk install appimage-runtime`, `mx pack -t linux-x86_64|linux-arm64 [-f deb|rpm|appimage|tar.gz]`, `mx sign --gpg`, `mx check`).

## Changelog & License

See [CHANGELOG.md](CHANGELOG.md) for release notes and [LICENSE](LICENSE) for license details (Apache-2.0; GTK and GLib are LGPL and linked as shared libraries).
