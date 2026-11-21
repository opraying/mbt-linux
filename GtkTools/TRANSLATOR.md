# Translator Contract (`GtkTools`)

`GtkTools` parses GIR XML 1.2 files under `metadata/gir/` and emits headerless C stubs (`generated/<Pkg>/<stem>.generated.c`), idiomatic MoonBit facades (`generated/<Pkg>/<stem>.generated.mbt`), `generated/<Pkg>/link.json`, package symlinks, and `<Pkg>/README.md`.

Source modules in `GtkTools/`:

| File | Role |
| --- | --- |
| `xml.mbt` | Zero-dependency byte-scanning XML 1.0/1.2 parser + XML entity decoding |
| `gir.mbt` | Extracts `GirNamespace`, classes, interfaces, records, enums, bitfields, constants, callables, signals |
| `config.mbt` | Parses `<Pkg>/translation-config.toml` (`max_version`, `pkg_config`, `soname`, `[allowlist]`, `[skiplist]`, `[rename]`, `[nogil]`, `[boxed]`) |
| `resolve.mbt` | Multi-namespace `GirWorld`, version filtering, type mapping, class/interface closures, boxed & fundamental classification |
| `emit.mbt` | Emits headerless `.generated.c` stubs, `Is<Class>` traits + collision-free `pub extend`, `link.json`, `moon.pkg` |
| `cache.mbt` | Emit-stamp cache (`_cache/emit-stamps/<Pkg>.stamp`, `EMIT_SCHEMA`) |
| `readme.mbt` | Generates `<Pkg>/README.md` |
| `main.mbt` | CLI (`generate`, `--with-deps`, `--force`, `--readmes`, `--print-deps`) |

## Can / Cannot / Not-Yet Matrix

| Category | Status | Details |
| --- | --- | --- |
| **Primitives & GType** | Can | `gboolean`, `gint8/16/32/64`, `guint8/16/32/64`, `gfloat`, `gdouble`, `gsize`/`gssize`/`glong`/`gulong`, `gunichar`, `GType` |
| **Strings (`utf8`, `filename`)** | Can | MoonBit UTF-16LE ↔ GLib UTF-8; `nullable="1"` params become `String?` (trailing ones optional labelled); nullable returns become `String?` |
| **GObject classes & interfaces** | Can | `pub(open) trait Is<Class>` + default impls + collision-free `pub extend`; `&Is<Class>` trait-object params; `@GtkRuntime.cast`; constructors specialize to `Self` |
| **Boxed & fundamental records** | Can | `BoxedHandle` via `glib:get-type` (`g_boxed_copy`/`g_boxed_free`), record `copy`/`free`/`ref`/`unref`, or fundamental `glib:ref-func`/`glib:unref-func`; primitive-field records (`Gdk.RGBA`, `Gdk.Rectangle`, `Graphene.Point`/`Size`) also emit `::new` + field getters/setters |
| **Enums & bitfields** | Can | Enums: `pub(all) enum` with `Unknown(Int)`, `to_raw`/`from_raw`, `Eq`/`Hash`/`Show`/`Debug`; Bitfields: `pub(all) struct { raw : UInt }` with `lor`/`land`/`contains`/`is_empty`, constructors, `pub const` |
| **Errors (`throws="1"`)** | Can | C passes `void **gerr`, calls `linux_stash_gerror`, MoonBit raises `@GtkRuntime.GError` |
| **Signals** | Can | Generated per-signature C trampolines for `Unit`/`Bool` return signals with primitive, string (`nullable` supported), GObject, Boxed, Enum, Bitfield params |
| **Version gating (`max_version`)** | Can | Filters declarations newer than `max_version` (`2.80` GLib/Gio, `4.14` GTK 4); skips `moved-to`, `shadowed-by`, `introspectable="0"` |
| **Out/inout params, arrays, varargs, callbacks, disguised structs** | Not yet / Cannot | Emitted as `// skip <Owner>::<name>: <reason>` triage comments; common array APIs (`Application::run`, `StringList::from_array`) have hand-written overlays in `typed.mbt` |

## Ownership, Naming & ABI Rules

- **Floating references**: `transfer-ownership="none"` GObject returns call `linux_wrap_gobject_none` (`g_object_ref_sink`), sinking floating `GtkWidget`s to refcount 1; `transfer-ownership="full"` calls `linux_wrap_gobject_full`.
- **Builtin name safety**: GIR types colliding with MoonBit builtins (`String`, `Bytes`, `Array`, `Error`, `Option`, ...) are prefixed with `G` (`GString`, `GBytes`, ...); reserved keywords (`where`, `move`, `method`, `export`, `use`, `yield`, ...) get a trailing `_`.
- **Method collisions**: Reserved trait/MoonBit methods (`to_string` -> `to_str`, `equal` -> `equals`, `hash` -> `hash_code`, `is_floating` -> `gir_is_floating`) are renamed, and `pub extend` tracks promoted names in priority order (own > nearer ancestors > interfaces).
- **GIL discipline**: Every generated C wrapper wraps the foreign call in `LINUX_GIL_RELEASE_SCOPE` (unless listed in `[nogil]`), and restores the GIL before freeing temporary strings or allocating MoonBit return values.
