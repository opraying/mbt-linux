# Translator Contract (`LinuxTools`)

`LinuxTools` parses GIR XML 1.2 files under `metadata/gir/` and emits headerless C stubs (`generated/<Pkg>/<stem>.generated.c`), idiomatic MoonBit facades (`generated/<Pkg>/<stem>.generated.mbt`), `generated/<Pkg>/link.json`, package symlinks, and `<Pkg>/README.md`.

Source modules in `LinuxTools/`:

| File | Role |
| --- | --- |
| `xml.mbt` | Zero-dependency byte-scanning XML 1.0/1.2 parser + XML entity decoding |
| `gir.mbt` | Extracts `GirNamespace`, classes, interfaces, records, enums, bitfields, constants, callables, signals |
| `config.mbt` | Parses `<Pkg>/translation-config.toml` (`max_version`, `pkg_config`, `soname`, `docs_base`, `docs_style`, `[allowlist]`, `[skiplist]`, `[rename]`, `[nogil]`, `[boxed]`, `[nonnull]`) |
| `resolve.mbt` | Multi-namespace `GirWorld`, version filtering, type mapping, class/interface closures, boxed & fundamental classification |
| `emit.mbt` | Emits headerless `.generated.c` stubs, `Is<Class>` traits + collision-free `pub extend`, shared signal trampolines (`LinuxRuntime`), `*_async`/`*_finish`, callbacks, `out` params, optional trailing bitfields, `link.json` (`stub-cc-flags: "-ffunction-sections -fdata-sections"`), `moon.pkg` |
| `cache.mbt` | Emit-stamp cache (`_cache/emit-stamps/<Pkg>.stamp`, `EMIT_SCHEMA = "26"`) |
| `readme.mbt` | Generates `<Pkg>/README.md` |
| `main.mbt` | CLI (`generate`, `--with-deps`, `--force`, `--readmes`, `--print-deps`) |

## Can / Cannot / Not-Yet Matrix

| Category | Status | Details |
| --- | --- | --- |
| **Primitives & GType** | Can | `gboolean`, `gint8/16/32/64`, `guint8/16/32/64`, `gfloat`, `gdouble`, `gsize`/`gssize`/`glong`/`gulong`, `gunichar`, `GType` |
| **Strings, bytes & lists (`utf8`, `filename`, `Bytes`, `GStrv`, `GList`/`GSList`)** | Can | MoonBit UTF-16LE ↔ GLib UTF-8 (`nullable="1"` params become `String?`, trailing ones optional labelled); `(ptr, len)` buffers map to `Bytes`; `GStrv` maps to `Array[String]`; `GList`/`GSList` convert to `Array[T]` (`clone_gobject` ref-safe) |
| **GObject classes & interfaces** | Can | Zero-box `pub struct T(@LinuxRuntime.GObjectHandle)` wrappers + `pub(open) trait Is<Class>` + default impls + collision-free `pub extend` (plus `T::tap` with `raise?` unless `tap` collides); `&Is<Class>` trait-object params; `@LinuxRuntime.cast`; constructors specialize to `Self`; `transfer-ownership="full"` wraps via `linux_wrap_gobject_full` |
| **Boxed & fundamental records** | Can | Zero-box `pub struct T(@LinuxRuntime.BoxedHandle)` wrappers via `glib:get-type` (`g_boxed_copy`/`g_boxed_free`), record `copy`/`free`/`ref`/`unref`, or fundamental `glib:ref-func`/`glib:unref-func`; `transfer-ownership="full"` copyable boxed; primitive-field records (`Gdk.RGBA`, `Gdk.Rectangle`, `Graphene.Point`/`Size`) emit `::new` + field getters/setters; caller-allocated `OutStruct` (`Rectangle::intersect`, `Widget::compute_bounds`) |
| **Enums & bitfields** | Can | Enums: `pub(all) enum` with `Unknown(Int)`, `to_raw`/`from_raw`, `Eq`/`Hash`/`Show`/`Debug`; Bitfields: `pub(all) struct { raw : UInt }` with `lor`/`land`/`contains`/`is_empty`/`empty()`, constructors, `pub const`; trailing `TBitfield` params are optional labelled defaulting to `empty()` |
| **Errors (`throws="1"`)** | Can | C passes `void **gerr`, calls `linux_stash_gerror`, MoonBit raises `@LinuxRuntime.GError` |
| **Signals** | Can | 21 common signal shapes route to shared `@LinuxRuntime.linux_sig_connect_*` trampolines; uncommon shapes generate per-signature C trampolines for `Unit`/`Bool` returns with primitive, string (`nullable` supported), GObject, Boxed, Enum, Bitfield params |
| **Async pairs (`*_async`/`*_finish`)** | Can | Pairs `*_async`/`*_finish` via `@LinuxRuntime.GioAsyncBox` with implicit `new_cancellable()` auto-cancel, supports trailing nullable `out` params on `*_finish` (`finish_extra_nulls`), deduplicates shared `extern "C"` finish bindings (`Gtk.FileDialog::open_async`, `Gio.SocketListener::accept_async`) |
| **Callbacks (`scope="notified"` / `"call"`, up to 8 params)** | Can | `linux_cb_new` / `linux_cb_destroy_notify` supporting nullable/non-nullable closures up to 8 params (`Gio.DBusConnection::signal_subscribe`, `GLib.Regex::replace_eval`, `Gtk.CustomFilter::new`) |
| **Scalar `out` params (1–4) & `OutStruct`** | Can | Multiple scalar `out` params return MoonBit tuples; caller-allocated `OutStruct` returns boxed copies (`Widget::measure`, `MatchInfo::fetch_pos`) |
| **Version gating (`max_version`)** | Can | Filters declarations newer than `max_version` (`2.80` GLib/Gio, `4.14` GTK 4); skips `moved-to`, `shadowed-by`, `introspectable="0"` |
| **Varargs, complex `inout`/struct-array params, disguised structs** | Not yet / Cannot | Emitted as `// skip <Owner>::<name>: <reason>` triage comments; specialized helpers (`Application::run`, `StringList::from_array`, `Builder::from_xml`) live in `<Pkg>/typed.mbt` |

## Ownership, Naming & ABI Rules

- **Floating & transfer-full references**: `transfer-ownership="none"` GObject returns call `linux_wrap_gobject_none` (`g_object_ref_sink`), sinking floating `GtkWidget`s to refcount 1; `transfer-ownership="full"` calls `linux_wrap_gobject_full` (and copies/takes ownership of `TBoxed`).
- **Builtin name safety**: GIR types colliding with MoonBit builtins (`String`, `Bytes`, `Array`, `Error`, `Option`, ...) are prefixed with `G` (`GString`, `GBytes`, ...); reserved keywords (`where`, `move`, `method`, `export`, `use`, `yield`, `alias`, `local`, `member`, ...) get a trailing `_`.
- **Method collisions**: Reserved trait/MoonBit methods (`to_string` -> `to_str`, `equal` -> `equals`, `hash` -> `hash_code`, `is_floating` -> `gir_is_floating`) are renamed, and `pub extend` tracks promoted names in priority order (own > nearer ancestors > interfaces).
- **Dead-strip & GIL discipline**: Every generated C wrapper wraps the foreign call in `LINUX_GIL_RELEASE_SCOPE` (unless listed in `[nogil]`), restores the GIL before freeing temporary strings or allocating MoonBit return values, compiles with `-ffunction-sections -fdata-sections`, and `scripts/prebuild.mbtx` strips `-Wl,--export-dynamic`/`-rdynamic` so `--gc-sections`/`-dead_strip` drops unused stubs.

## Cross-platform naming & signature rules (API_CONSISTENCY.md §5.1)

| Rule | What the emitter does | Exceptions (kept as GIR names) |
| --- | --- | --- |
| **L2 getters** | Zero-argument instance `get_x` becomes `x()` (`label.label()`, `win.title()`) in `finalize_methods` (classes, interfaces, fundamentals, records) | Names that would collide with another member of the owner or its promoted ancestors, keywords, `v_*`/`as_*`/`set_*`/`connect_*` results, explicit `[rename]`, `method_mbt_name` remaps, and the reserved `cast` (52 `get_` remain) |
| **L3 nullable params** | `param_styles`: a sole or leading nullable parameter is positional `T?` (`set_child(Some(w))`, `Frame::new(None)`); nullable / flags parameters trailing a positional one are labelled `name? : T`; a sole nullable callback is positional `(cb)?` | `[nonnull]` pins (`"Owner::method"` = all params, `"Owner::method:param"` = one) make everyday text args non-optional (`Label::new("Hi")`, `set_title("Hi")`) |
| **L4 async extras** | `cancellable? : &Cancellable` and `io_priority? : Int = 0` are always labelled; `*_finish` is dropped when its `*_async` twin is emitted | `set_*` methods keep them positional; 48 `_finish` without an async twin remain. Trait default methods cannot carry defaults, so traits show `io_priority? : Int` (forwarded as `unwrap_or(0)`) |
| **L6 GBytes** | `GBytes` params/returns of methods and functions are plain `Bytes` (`@LinuxRuntime.gbytes_from_bytes` / `gbytes_to_bytes`) | `GLib.GBytes`'s own methods, signal and callback params keep `GBytes` |
| **L7 casts** | `pub fn[S : IsGObject] T::cast(obj : S) -> T?` per class/interface | — |
| **L8 snake_case** | `to_snake_case` collapses acronym runs (`IOStream` → `io_stream`, `GLContext` → `gl_context`, `UTF8` → `utf8`) | `DBus` stays `d_bus` (GIR c-identifier spelling) |
| **L11 docs** | GIR `<doc>` first paragraph becomes `///` (inside trait bodies too) plus a `Docs: <url>` line per member. `docs_style`: default gi-docgen (`class.`/`iface.`/`ctor.`/`method.`/`type_func.`/`func.`/`signal.` URLs), `hotdoc` (GStreamer), `gtk-doc` (Graphene), `none` (Cairo) | — |
| **Signals** | `connect_<signal>` passes the concrete sender type; inherited signals get typed per-class connectors | Skipped when a signal param's package is not in `required-crates` |
