# linux (`mbt-linux`)

MoonBit bindings to the Linux desktop through GTK 4 (`opraying/linux`). **No Rust dependency.** `gtk-rs` (`gir-files`, `gtk-rs-core`, `gtk4-rs`) may be cloned into `reference/` as read-only reference; nothing builds or links Rust.

One binding for all Linux distributions: generate from one `.gir` snapshot (`metadata/gir/`) filtered to baseline `max_version` (`4.14` for GTK 4, `2.80` for GLib/GObject/Gio), and link via `scripts/prebuild.py` (`pkg-config --libs`).

## Layout

| Path | Role |
| --- | --- |
| `GtkRuntime/` | Hand-written C/MoonBit runtime: Scoped GIL, `GObjectHandle`/`BoxedHandle`/`WeakRef`, `SubclassBuilder` (`on_init`/`on_dispose`/`on_finalize`/`implement_list_model`), 21 shared signal trampolines (`linux_sig_connect_*`), weak/scoped signal helpers (`connect_void_weak`/`bind_lifetime`/`on_dispose_weak`), UTF-16 ↔ UTF-8, `GError`, `moonbitlang/core/async` (`GLibMainLoopDriver`, `AsyncScope`, bounded `AsyncQueue`, `run_on_main_async`, `try_run_async`) |
| `GtkTools/` | Pure MoonBit GIR → `.generated.{c,mbt}` generator (`moon run GtkTools --target native -- generate`) |
| `GLib/` `GObject/` `Gio/` `Cairo/` `Graphene/` `Pango/` `PangoCairo/` `GdkPixbuf/` `Gdk/` `Gsk/` `Gtk/` `GLibUnix/` `GioUnix/` `GdkWayland/` `GdkX11/` `Adw/` `Rsvg/` `Secret/` `Notify/` `Soup/` `GtkSource/` `Gst/` `GstBase/` `GstAudio/` `GstVideo/` `JavaScriptCore/` `WebKit/` | Generated PascalCase packages (`*.generated.{c,mbt}` symlinks into `generated/<Pkg>/`, `translation-config.toml`, `moon.pkg`, optional hand-written `typed.mbt`, `extra_stubs` `.c`, and `*_test.mbt`) |
| `Portal/` | Pure MoonBit async XDG Desktop Portal client over `@Gio` D-Bus (`org.freedesktop.portal.Desktop`) |
| `generated/<Pkg>/` | Translator output (`*.generated.{c,mbt}` + `link.json`). Gitignored except `generated/README.md`; shipped in consumer SDK tarballs via `.moonignore` |
| `metadata/gir/` | `.gir` XML snapshot (fetched by `scripts/fetch-gir.sh`, gitignored) |
| `reference/` | Cloned `gtk-rs/{gir-files,gtk-rs-core,gtk4-rs}` (gitignored) |
| `scripts/` | `prebuild.py`, `linux-build.sh`, `check-tree.sh`, `ci.sh`, `sanitize.sh`, `sanitize-linux-docker.sh`, `tsan-linux.supp`, `bench.sh`, `pack-sdk.sh`, `test-sdk-consumer.sh`, `new-app.sh`, `api-snapshot.sh`, `test-linux-docker.sh`, `fetch-gir.sh` (plus `.github/workflows/ci.yml` for GitHub Actions) |
| `examples/` | `hello/`, `counter/`, `showcase/` (GTK 4 async + Cairo), `adw_showcase/` (Libadwaita Light/Dark HIG), `code_studio/` (GtkSource + Rsvg + Wave 3A), and `web_studio/` (WebKit 6 + JSC + Gst) |
| `BUILD.md` | Build, generate, Docker Linux test, sanitizer, and packaging cookbook |
| `GtkTools/TRANSLATOR.md` | Translator contract and skip triage |

## FFI, Ownership & GIL Invariants

- **Headerless C stubs**: Neither `GtkRuntime` nor `*.generated.c` includes `<glib.h>` or `<gtk/gtk.h>`. C prototypes use stable ABI types (`int` for `gboolean`, `size_t` for `GType`, `void *` for objects/records).
- **Never use `#external` on `moonbit_make_external_object` types**: `GObjectHandle`, `BoxedHandle`, and `WeakHandle` are managed external objects; `#external` would suppress `moonbit_decref` and leak finalizers. Only `NullableHandle` (raw C return stand-in) is `#external`.
- **Keep-alive barriers**: Every generated and hand-written call site that extracts a raw address or `#borrow`s a handle emits `@GtkRuntime.keep_alive_{gobject,boxed,string,fixed_bytes}` after the C call returns so `--release` DCE cannot drop it prematurely.
- **Floating references**: `linux_wrap_gobject_none` calls `g_object_ref_sink` (sinking floating `GtkWidget` constructors exactly once); `linux_wrap_gobject_full` also sinks if `g_object_is_floating`.
- **Scoped MoonBit GIL**: Single-threaded MoonBit RC is protected by `linux_gil`. When `linux_gil_sources == 0`, the home thread runs lock-free. Every foreign C call runs inside `LINUX_GIL_RELEASE_SCOPE`; every signal/source callback runs under `LINUX_GIL_HOLD_SCOPE`; finalizers release the GIL around `g_object_unref`/`free_fn`; `linux_gil_restore` always acquires `linux_gil` before `linux_gil_maybe_drop()`.
- **Closure refcounting**: MoonBit borrows closures passed to `FuncRef`s, so C signal/source trampolines bracket invocation with `moonbit_incref(closure); invoke(...); moonbit_decref(closure);`.
- **Signals & main loop**: Generated `connect_<signal>` connects with a strong closure; use `SignalHandlerId::bind_lifetime(source, target)`, `@GtkRuntime.connect_void_weak`, `connect_notify_weak`, `connect_object_weak`, `with_signal`, `with_signal_blocked`, or `on_dispose_weak` whenever a callback references a target object or needs scoped lifetime, and use `assert_main_thread` / `run_on_main_async` to marshal worker-thread results onto the GTK main context safely.

## Commands

```bash
./scripts/check-tree.sh
moon test GtkTools --target native
moon test GtkRuntime --target native
./scripts/linux-build.sh generate               # regenerate all packages (uses _cache/emit-stamps)
./scripts/linux-build.sh generate Gtk --with-deps
./scripts/linux-build.sh check                  # 0-warning check across all packages & examples
./scripts/linux-build.sh test                   # host native tests
./scripts/test-linux-docker.sh                  # real Ubuntu 24.04 + libgtk-4.so.1 + Xvfb suite
./scripts/sanitize-linux-docker.sh address      # Linux ASan across runtime/UI/async packages
./scripts/sanitize-linux-docker.sh thread       # Linux TSan (with tsan-linux.supp)
moon run GtkTools --target native -- --readmes  # refresh <Pkg>/README.md only
```

## Rules ("Do not")

- Do **not** put `-l...` link flags in `moon.pkg` files; `scripts/prebuild.py` emits per-package `pkg-config` flags from `generated/*/link.json`.
- Do **not** hand-edit `generated/` files or `<Pkg>/README.md` (always generated by `GtkTools`).
- Do **not** overwrite hand-written `<Pkg>/typed.mbt` or `*_test.mbt`; `GtkTools` only writes `generated/`, symlinks, `moon.pkg` (preserving `for "test"` blocks), and `<Pkg>/README.md`.
- Do **not** commit generated files (`generated/*` except `generated/README.md`, `**/*.generated.{c,mbt}` symlinks, `**/pkg.generated.mbti`), `_build/`, `_cache/`, `_release/`, `metadata/gir/`, or `reference/`.
- Do **not** add Rust build dependencies or per-Linux-distro packages.
