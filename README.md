# opraying/linux

The Linux desktop for MoonBit. Generated packages cover GTK, libadwaita, GLib, GObject, Gio, and the XDG desktop portals. A hand-written runtime supplies objects, a scoped lock, and integration with `moonbitlang/core/async`.

One GTK soname is linked, so the same binary runs on the distributions that meet the floor. The floor is enforced by `scripts/check-min-version.sh`.

## Scripts

`./scripts/linux-build.sh` is the entry point: `generate`, `check`, and `test`. `./scripts/ci.sh` is the full gate. `./scripts/new-app.sh` scaffolds an example. Commands and invariants are in `AGENTS.md`.

## Design

Bindings are generated from GIR snapshots shipped in the repository. There is no Rust generator. GLib, GObject, and Gio are the base. GTK is the toolkit. libadwaita is optional and used when a window should follow the GNOME guidelines. Portals cover settings that belong to the desktop session rather than to GTK.

## Example

`examples/hello` does not open a window. It parses a date, reads a key file, fires an action, and quits a main loop:

```moonbit
fn main {
  let tz = @GLib.TimeZone::new_utc()
  let dt = @GLib.DateTime::new_from_iso8601(
    "2026-11-21T12:00:00Z",
    default_tz=tz,
  ).unwrap()
  println(dt.format_iso8601().unwrap())

  let loop_ = @GLib.MainLoop::new(None, false)
  let _ = @LinuxRuntime.timeout_add_once(5U, fn() { loop_.quit() })
  loop_.run()
}
```

`examples/counter` and `examples/showcase` open windows. `examples/adw_showcase`, `examples/code_studio`, and `examples/web_studio` add libadwaita, a source view, and WebKit. The full GTK suite runs in Docker on a machine without a Linux desktop.

## What is generated

Each library is one MoonBit package, produced from its GIR file. Typed helpers sit beside the generated code for strings, lists, and errors. Subclassing a widget is a runtime feature, not a generated C type.

## Hand-written sources

Most top-level GTK/GLib/GStreamer directories are generated bindings linked from the [`generated/`](generated/) submodule (`opraying/mbt-generated`, branch `linux`). Focus edits on the hand-written core and generator:

- [LinuxRuntime/](LinuxRuntime/) — GLib/GObject runtime spine, reference counting, properties, errors, and async integration.
- [LinuxTools/](LinuxTools/) — GIR parser and MoonBit/C stub generator.
- [Portal/](Portal/), [Audio/](Audio/), [Posix/](Posix/), and [Sqlite3/](Sqlite3/) — hand-written XDG portal, PCM audio, POSIX, and SQLite packages.
- [scripts/](scripts/) — build/Docker/CI entry points ([`linux-build.sh`](scripts/linux-build.sh), [`prebuild.mbtx`](scripts/prebuild.mbtx), [`fetch-gir.sh`](scripts/fetch-gir.sh)).

## License

Apache-2.0. Copyright the opraying contributors.

GTK and GLib are LGPL, copyright the GNOME authors. This binding calls them as shared libraries.
