# opraying/linux

MoonBit bindings to the Linux desktop through [GTK 4](https://docs.gtk.org/gtk4/) (`libgtk-4.so.1`), [Libadwaita](https://gnome.pages.gnome.org/libadwaita/doc/1-latest/) (`libadwaita-1.so.0`), GLib, GObject, Gio, and XDG Desktop Portals — generated from GIR snapshots with **no Rust dependency** and integrated with `moonbitlang/core/async`.

## Platform requirements

- **Requires** (run time, the compile-time floor; nothing newer is emitted, enforced by `scripts/check-min-version.sh`): GTK ≥ 4.14, libadwaita ≥ 1.5, GLib/GObject/Gio ≥ 2.80, GStreamer ≥ 1.24, WebKitGTK 6.0 API ≥ 2.52 (each package README states its own floor and soname)
- Linux desktop or server with GTK 4 development packages (`libgtk-4-dev`, `pkg-config`) and MoonBit (`moon`)
- Optional on macOS: Homebrew `glib` (`GLib`, `GObject`, `Gio`, `LinuxRuntime`, `LinuxTools` run natively; full GTK 4 suite runs in Docker via `./scripts/test-linux-docker.sh`)
- Node.js (for `scripts/prebuild.mjs` pkg-config link flags)

## Quick Start

Add `opraying/linux` in your `moon.mod` (or resolve a local checkout / unpacked SDK via `moon.work`):

```
// moon.mod
import {
  "opraying/linux@0.1.0",
}
```

```
// moon.pkg
import {
  "opraying/linux/Gio",
  "opraying/linux/Gtk",
}
pkgtype(kind: "executable")
supported_targets = "native"
```

Run the included examples or scaffold a new GTK 4 app:

```bash
moon run examples/hello --target native
moon run examples/counter --target native
./scripts/new-app.sh my-app
```

## API conventions

- **Distribution-independent**: One `Gtk-4.0` binding (`libgtk-4.so.1`), filtered to baseline ABI versions (`4.14` for GTK/GDK/GSK, `2.80` for GLib/GObject/Gio) so binaries link cleanly across Ubuntu 24.04+, Fedora, Arch, and Debian.
- **Trait-based GObject inheritance (`Is<Class>`)**: Every GObject class and interface defines `pub(open) trait Is<Class>` with default methods promoted via `pub extend`, so subclass values call ancestor and interface methods directly (`btn.set_visible(true)`, `win.set_title("Hi")`) and pass without manual upcasts (`vbox.append(btn)`, `win.set_child(Some(vbox))`).
- **Checked downcasts**: `T::cast(obj) -> T?` on every class and interface (`@Gtk.Button::cast(widget)`), backed by `g_type_check_instance_is_a`; the generic `@LinuxRuntime.cast(obj)` stays.
- **Ownership & floating refs**: `GObjectHandle` and `BoxedHandle` are GC-tracked external objects; floating `GtkWidget` references are automatically sunk once via `g_object_ref_sink` on return from constructors.
- **Errors**: GIR `throws="1"` methods raise `@LinuxRuntime.GError::Failed(domain~, code~, message~, quark~)`; classify with `is_cancelled()` / `is_timeout()` / `is_unavailable()` instead of matching codes; `GError::new(domain, code, message)` builds one.
- **Parameters**: a nullable parameter is positional `T?` (`win.set_child(Some(box))`, `Frame::new(None)`); everyday text setters/constructors are pinned non-null (`[nonnull]`: `set_title("Hi")`, `Label::new("Hi")`); a nullable or flags parameter that trails a positional one is labelled (`SimpleAction::new("ping", parameter_type=t)`, `flags?` defaulting to `::empty()`), and `io_priority?` (defaults to 0) / `cancellable?` are always labelled. Zero-argument getters drop `get_` (`label.label()`, `win.title()`) unless that would collide. `GBytes` parameters and returns are plain `Bytes`.
- **Signals & main loop**: Generated `connect_<signal>` methods pass the concrete sender type (`btn.connect_clicked(fn(b : @Gtk.Button) { ... })`) and return a `SignalHandlerId`; the habit helpers (`Button::on_click`, `Window::on_close_request`, `Entry::on_changed`, `Switch::on_state_set`, `Scale::on_value_changed`, `@LinuxRuntime.on_timeout`, …) return an idempotent `@LinuxRuntime.Subscription`, and `id.to_subscription(obj)` converts any handler. Capturing an object inside its own handler forms a cycle unless cancelled or held via a typed `@LinuxRuntime.WeakRef[T]` / `connect_void_weak`.

## Habits

The same tasks are written the same way on every opraying platform binding (API_CONSISTENCY.md §3). These snippets are compiled by the whole-module check from [examples/habits](examples/habits/main.mbt):

```moonbit
// Window + text
@Gtk.run_app("org.example.Hello", on_activate=fn(app) {
  let win = @Gtk.ApplicationWindow::new(app)
  win.set_title("Hello")
  win.set_child(Some(@Gtk.Label::new("Hello from MoonBit")))
  win.present()
})

// HTTP GET (bytes), with a timeout (raises GError where is_timeout() is true)
async fn fetch(url : String) -> Bytes raise @LinuxRuntime.GError {
  @Soup.Session::new().send_and_read_async(@Soup.Message::new("GET", url).unwrap())
}
let body = @LinuxRuntime.with_timeout(5000, async fn() { fetch(url) })

// Button click -> Subscription (cancel() is idempotent)
let _sub = button.on_click(fn(_b) {
  count.val += 1
  label.set_label("Count: \{count.val}")
})

// Read a file
let bytes = @Gio.File::new_for_path(path).load_contents_async()

// Subclass a platform type
let gtype = @LinuxRuntime.SubclassBuilder::new("AppCounter", @GObject.Object::static_gtype())
  .add_int_property("count", 0, 1_000_000)
  .register()
```

## Typed & Async Highlights

- **Heterogeneous `GVariant` builders (`GLib`)**: `@GLib.Variant::dict_of(entries)` and `@GLib.Variant::tuple_of(items)` accept `&ToVariant` values without manual wrapping.
- **Typed list models & GObject subclassing (`Gio`, `GObject`, `Gtk`, `LinuxRuntime`)**: `@Gio.ListStoreOf[T]` provides `new()`, `append`, `at` (`store[i]`), lazy `iter() -> Iter[T]`, and `as_model()`; `@GObject.Object::subclass` / `@Gtk.Widget::subclass` and `@LinuxRuntime.SubclassBuilder::implement_list_model` + `list_model_items_changed` register custom `GObject` / `GtkWidget` / `Gio.ListModel` types in pure MoonBit.
- **UI builder, actions & list factories (`Gtk`)**: `@Gtk.Builder::from_xml` / `@Gtk.Builder::get` perform checked object lookups, `TypedListItemFactory[Item, Widget]` wires type-safe `ListView` / `GridView` item setup and binding, and `Application::{add_simple_action,set_shortcut}` bind stateless actions and keyboard accelerators concisely.
- **Async desktop, HTTP & media helpers (`Portal`, `Soup`, `Gst`)**: `@Portal.PortalClient::{open_file_async,save_file_async}` (over `@Gio.DBusConnection::signal_subscribe`), `@Soup.Session::{get_bytes_async,get_text_async,post_bytes_async}`, and `@Gst.Bus::messages_stream` / `@Gst.Element::wait_eos_async` integrate directly with `moonbitlang/core/async`.

## Key packages

- [LinuxRuntime](LinuxRuntime) — Hand-written C/MoonBit runtime (Scoped GIL, `GObjectHandle`/`BoxedHandle`/`WeakRef`, UTF-16 ↔ UTF-8, `GError`, signals, idle/timeout sources, properties, `moonbitlang/core/async` `GLibMainLoopDriver`)
- [GLib](GLib/README.md) / [GLibUnix](GLibUnix/README.md) — [GLib documentation](https://docs.gtk.org/glib/)
- [GObject](GObject/README.md) — [GObject documentation](https://docs.gtk.org/gobject/)
- [Gio](Gio/README.md) / [GioUnix](GioUnix/README.md) — [Gio documentation](https://docs.gtk.org/gio/)
- [Gdk](Gdk/README.md) / [GdkWayland](GdkWayland/README.md) / [GdkX11](GdkX11/README.md) — [GDK 4 documentation](https://docs.gtk.org/gdk4/)
- [Gsk](Gsk/README.md) — [GSK 4 documentation](https://docs.gtk.org/gsk4/)
- [Gtk](Gtk/README.md) — [GTK 4 documentation](https://docs.gtk.org/gtk4/)
- [Adw](Adw/README.md) — [Libadwaita documentation](https://gnome.pages.gnome.org/libadwaita/doc/1-latest/)
- [GtkSource](GtkSource/README.md) — [GtkSourceView 5 documentation](https://gnome.pages.gnome.org/gtksourceview/gtksourceview5/)
- [Rsvg](Rsvg/README.md), [Soup](Soup/README.md), [Secret](Secret/README.md), [Notify](Notify/README.md) — SVG rendering, HTTP/3 libsoup, keyring secret storage, desktop notifications
- [Gst](Gst/README.md) / [GstBase](GstBase/README.md) / [GstAudio](GstAudio/README.md) / [GstVideo](GstVideo/README.md) — GStreamer 1.24 multimedia pipelines, audio/video caps & processing
- [JavaScriptCore](JavaScriptCore/README.md) / [WebKit](WebKit/README.md) — WebKitGTK 6.0 embedded browser engine & JavaScriptCore VM
- [Portal](Portal/README.md) — Pure MoonBit async XDG Desktop Portal client over `@Gio` D-Bus
- [Cairo](Cairo/README.md), [Graphene](Graphene/README.md), [Pango](Pango/README.md), [PangoCairo](PangoCairo/README.md), [GdkPixbuf](GdkPixbuf/README.md)

## Examples

- [hello](examples/hello) — headless GLib / GObject / Gio smoke example (timers, `KeyFile` + `GError`, `ListStore`, `SimpleAction`).
- [counter](examples/counter) — GTK 4 desktop counter app in the habit shape (`@Gtk.run_app`, `Button::on_click -> Subscription`, `set_child(Some(...))`, plus `--smoke` mode for Xvfb CI). `./scripts/new-app.sh <name>` scaffolds the same app.
- [habits](examples/habits) — the README "Habits" snippets, kept compiling (`--run` opens the window).
- [showcase](examples/showcase) — GTK 4 + `moonbitlang/core/async` (`Application::run_async`) + Cairo 2D canvas + headless `--screenshot`.
- [adw_showcase](examples/adw_showcase) — GNOME HIG Libadwaita showcase (`Adw.ApplicationWindow`, `ToolbarView`, `ToastOverlay`, `PreferencesGroup`, `SwitchRow` Light/Dark toggle, Cairo chart, `--dark`, `--smoke`, `--screenshot`).
- [code_studio](examples/code_studio) — Wave 3A desktop studio (`GtkSource.View` syntax highlighting, `Rsvg.Handle::render_cairo`, `Soup`, `Secret`, `Notify`, `--dark`, `--smoke`, `--screenshot`).
- [web_studio](examples/web_studio) — Wave 3B web & media studio (`WebKit.WebView`, `JavaScriptCore.Context`, `Gst` pipeline probe, `--dark`, `--smoke`, `--screenshot`).

## Documentation

- [BUILD.md](BUILD.md) — generate, check, test, Linux Docker CI, ASan/TSan, and SDK packaging guide
- [LinuxTools/TRANSLATOR.md](LinuxTools/TRANSLATOR.md) — GIR translator contract, ABI rules, and skip triage
- [AGENTS.md](AGENTS.md) — repository layout, FFI/GIL invariants, and contributor rules
- [.github/workflows/ci.yml](.github/workflows/ci.yml) — macOS host + Ubuntu 24.04 Docker CI (`test-linux-docker.sh` + ASan/TSan via `sanitize-linux-docker.sh`)

## License

[Apache-2.0](LICENSE)