# linux (`mbt-linux`)

MoonBit bindings to the Linux desktop through GTK 4 (`opraying/linux`). **No Rust dependency.** `gtk-rs` (`gir-files`, `gtk-rs-core`, `gtk4-rs`) may be cloned into `reference/` as read-only reference; nothing builds or links Rust.

One binding for all Linux distributions: generate from one `.gir` snapshot (`metadata/gir/`) filtered to baseline `max_version` (`4.14` for GTK 4, `2.80` for GLib/GObject/Gio), and link via `scripts/prebuild.py` (`pkg-config --libs`).

## Layout

| Path | Role |
| --- | --- |
| `LinuxRuntime/` | Hand-written C/MoonBit runtime: Scoped GIL, `GObjectHandle`/`BoxedHandle`/`WeakRef`, `SubclassBuilder` (`on_init`/`on_dispose` get a `GObjectHandle`, `on_finalize` the address, `implement_list_model`), `Subscription` + `on_timeout`, typed `WeakRef[T]`, `exit_process`, 21 shared signal trampolines (`linux_sig_connect_*`), weak/scoped signal helpers (`connect_void_weak`/`bind_lifetime`/`on_dispose_weak`), UTF-16 ↔ UTF-8, `GError` (`is_cancelled`/`is_timeout`/`is_unavailable`), `moonbitlang/core/async` (`GLibMainLoopDriver`, `AsyncScope`, bounded `AsyncQueue`, `run_on_main_async`, `try_run_async`, `with_timeout`, `dispatch_main`) |
| `LinuxTools/` | Pure MoonBit GIR → `.generated.{c,mbt}` generator (`moon run LinuxTools --target native -- generate`) |
| `GLib/` `GObject/` `Gio/` `Cairo/` `Graphene/` `Pango/` `PangoCairo/` `GdkPixbuf/` `Gdk/` `Gsk/` `Gtk/` `GLibUnix/` `GioUnix/` `GdkWayland/` `GdkX11/` `Adw/` `Rsvg/` `Secret/` `Notify/` `Soup/` `GtkSource/` `Gst/` `GstBase/` `GstAudio/` `GstVideo/` `JavaScriptCore/` `WebKit/` | Generated PascalCase packages (`*.generated.{c,mbt}` symlinks into `generated/<Pkg>/`, `translation-config.toml`, `moon.pkg`, optional hand-written `typed.mbt`, `extra_stubs` `.c`, and `*_test.mbt`) |
| `Portal/` | Pure MoonBit async XDG Desktop Portal client over `@Gio` D-Bus (`org.freedesktop.portal.Desktop`) |
| `generated/<Pkg>/` | Translator output (`*.generated.{c,mbt}` + `link.json`). Gitignored except `generated/README.md`; shipped in consumer SDK tarballs via `.moonignore` |
| `metadata/gir/` | `.gir` XML snapshot (fetched by `scripts/fetch-gir.sh`, gitignored; a cold checkout runs `fetch-gir.sh && linux-build.sh generate` first) |
| `reference/` | Cloned `gtk-rs/{gir-files,gtk-rs-core,gtk4-rs}` (gitignored) |
| `scripts/` | `prebuild.py`, `linux-build.sh`, `check-tree.sh`, `ci.sh`, `sanitize.sh`, `sanitize-linux-docker.sh`, `tsan-linux.supp`, `bench.sh`, `pack-sdk.sh`, `test-sdk-consumer.sh`, `new-app.sh`, `api-snapshot.sh` (default baseline `$API_BASELINE_DIR` or `../../mbt-platforms/api-baselines/linux/0.1.0`), `check-min-version.sh` (floor gate), `test-linux-docker.sh`, `fetch-gir.sh` (pinned gir-files + 13 distro GIRs) (plus `.github/workflows/ci.yml` for GitHub Actions) |
| `examples/` | `hello/`, `counter/` (habit-shaped, `--smoke`), `habits/` (README snippets), `showcase/` (GTK 4 async + Cairo), `adw_showcase/` (Libadwaita Light/Dark HIG), `code_studio/` (GtkSource + Rsvg + Wave 3A), and `web_studio/` (WebKit 6 + JSC + Gst) |
| `BUILD.md` | Build, generate, Docker Linux test, sanitizer, and packaging cookbook |
| `LinuxTools/TRANSLATOR.md` | Translator contract and skip triage |

## FFI, Ownership & GIL Invariants

- **Headerless C stubs**: Neither `LinuxRuntime` nor `*.generated.c` includes `<glib.h>` or `<gtk/gtk.h>`. C prototypes use stable ABI types (`int` for `gboolean`, `size_t` for `GType`, `void *` for objects/records).
- **Never use `#external` on `moonbit_make_external_object` types**: `GObjectHandle`, `BoxedHandle`, and `WeakHandle` are managed external objects; `#external` would suppress `moonbit_decref` and leak finalizers. Only `NullableHandle` (raw C return stand-in) is `#external`.
- **Keep-alive barriers**: Every generated and hand-written call site that extracts a raw address or `#borrow`s a handle emits `@LinuxRuntime.keep_alive_{gobject,boxed,string,fixed_bytes}` after the C call returns so `--release` DCE cannot drop it prematurely.
- **Floating references**: `linux_wrap_gobject_none` calls `g_object_ref_sink` (sinking floating `GtkWidget` constructors exactly once); `linux_wrap_gobject_full` also sinks if `g_object_is_floating`.
- **Scoped MoonBit GIL**: Single-threaded MoonBit RC is protected by `linux_gil`. When `linux_gil_sources == 0`, the home thread runs lock-free. Every foreign C call runs inside `LINUX_GIL_RELEASE_SCOPE`; every signal/source callback runs under `LINUX_GIL_HOLD_SCOPE`; finalizers release the GIL around `g_object_unref`/`free_fn`; `linux_gil_restore` always acquires `linux_gil` before `linux_gil_maybe_drop()`.
- **Closure refcounting**: MoonBit borrows closures passed to `FuncRef`s, so C signal/source trampolines bracket invocation with `moonbit_incref(closure); invoke(...); moonbit_decref(closure);`.
- **Signals & main loop**: Generated `connect_<signal>` connects with a strong closure; use `SignalHandlerId::bind_lifetime(source, target)`, `@LinuxRuntime.connect_void_weak`, `connect_notify_weak`, `connect_object_weak`, `with_signal`, `with_signal_blocked`, or `on_dispose_weak` whenever a callback references a target object or needs scoped lifetime, and use `assert_main_thread` / `run_on_main_async` to marshal worker-thread results onto the GTK main context safely.

## Forced recipes (pick the closest row; do not invent moon loops)

| # | Situation | Command (run from repo root) | Forbidden substitutes |
| --- | --- | --- | --- |
| R1 | Inner loop: one package after a translator / `translation-config.toml` edit | `./scripts/linux-build.sh generate <Pkg> --with-deps` then `./scripts/linux-build.sh check` | `for p in …; generate $p`; `ci.sh` |
| R2 | Emitter schema bump or regenerate everything | `./scripts/linux-build.sh generate -j 8` then `./scripts/linux-build.sh check` | per-package generate; `rm -rf _cache` unless schema changed |
| R3 | “Did I break types?” after a small MoonBit edit, no generate | `./scripts/linux-build.sh check` | per-package `moon check` loop; whole `ci.sh` |
| R4 | Host native unit tests | `./scripts/linux-build.sh test` | — |
| R5 | Tree / symlink / import invariants | `./scripts/check-tree.sh` | — |
| R6 | PR / release gate (**once**, at the end) | `./scripts/ci.sh` (add `--docker` for Ubuntu GTK + Xvfb) | `ci.sh` after every file save |
| R7 | Consumer SDK tarball | `./scripts/linux-build.sh pack --check` | packing without `--check` when preparing a release |
| R12 | Real GTK on Linux | `./scripts/ci.sh --docker` or `./scripts/test-linux-docker.sh` | using macOS `moon test Gtk` as Linux ABI acceptance |
| R14 | Ignore generate stamps | `./scripts/linux-build.sh generate … --force` | deleting `_cache/` as the first move |
| R15 | README-only refresh | `moon run LinuxTools --target native -- --readmes` | a full generate |

Platform extras: `./scripts/sanitize-linux-docker.sh address|thread`, `./scripts/bench.sh`, `./scripts/test-sdk-consumer.sh`.

## Rules ("Do not", including loop bans)

- Do **not** loop `for p in …; moon check "$p"` or `for p in …; generate "$p"`. `linux-build.sh check` is ONE `moon check` process.
- Do **not** wrap commands in `direnv exec <repo>` when `.envrc` is already allowed, or `rm -rf _build` / `_cache` to “make sure”.
- Do **not** run `ci.sh` in a watch/save loop (run once at the end of a change).
- Do **not** put `-l...` link flags in `moon.pkg` files; `scripts/prebuild.py` emits per-package `pkg-config` flags from `generated/*/link.json`.
- Do **not** hand-edit `generated/` files or `<Pkg>/README.md` (always generated by `LinuxTools`).
- Do **not** overwrite hand-written `<Pkg>/typed.mbt` or `*_test.mbt`; `LinuxTools` only writes `generated/`, symlinks, `moon.pkg` (preserving `for "test"` blocks), and `<Pkg>/README.md`.
- Do **not** commit generated files (`generated/*` except `generated/README.md`, `**/*.generated.{c,mbt}` symlinks, `**/pkg.generated.mbti`), `_build/`, `_cache/`, `_release/`, `metadata/gir/`, or `reference/`.
- Do **not** add Rust build dependencies or per-Linux-distro packages.

## Emitter & performance guardrails (ongoing development)

- **Write-if-changed & symlink preservation**: `LinuxTools` must only write `generated/<Pkg>/*`, `moon.pkg`, or `<Pkg>/README.md` when content differs, and must check `readlink` before touching `<Pkg>/*.generated.*` symlinks so warm `moon check` (~0.11s) stays incremental.
- **`--release` Tools & stamps**: `scripts/linux-build.sh generate` runs `LinuxTools` with `moon run --target native --release`; keep `_cache/emit-stamps/` intact.
- **Regression check**: After editing `scripts/{linux-build,ci,pack-sdk}.sh` or `LinuxTools/` emitters/caches, run `../../mbt-platforms/verify-script-ux.sh` and `../../mbt-platforms/bench-platforms.py --only linux --compare ../../mbt-platforms/.bench/after-opt.json`.
- **Integration sessions**: Follow R1–R15 strictly; keep machine-local paths/credentials out of this repo.