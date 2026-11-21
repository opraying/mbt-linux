# Build & generate

How to fetch GIR metadata, regenerate bindings, run host and Linux Docker tests, and package consumer SDKs.

## Setup

```bash
direnv allow                  # optional: loads flake.nix toolchain
./scripts/fetch-gir.sh        # clones gtk-rs reference repos & snapshots metadata/gir/*.gir
```

## Generate

```bash
# All configured packages (uses _cache/emit-stamps/ for fast incremental runs)
./scripts/linux-build.sh generate

# Selected package + forward required-crates
./scripts/linux-build.sh generate Gtk --with-deps

# Force full regeneration ignoring emit stamps
./scripts/linux-build.sh generate --force

# Refresh <Pkg>/README.md only
moon run GtkTools --target native -- --readmes
```

## Check & Test

```bash
# Tree invariants (symlinks, imports, link.json)
./scripts/check-tree.sh

# Translator & runtime
moon test GtkTools --target native
moon test GtkRuntime --target native

# 0-warning check across every package and example
./scripts/linux-build.sh check

# Host-linkable native tests (GLib / GLibUnix / GObject / Gio / Cairo / Portal / GtkTools / GtkRuntime on macOS; all on Linux)
./scripts/linux-build.sh test

# ASan & TSan checks (macOS + Linux Docker) and FFI micro-benchmarks
./scripts/sanitize.sh address
./scripts/sanitize.sh thread
./scripts/sanitize-linux-docker.sh address
./scripts/sanitize-linux-docker.sh thread
./scripts/bench.sh

# Run examples
moon run examples/hello --target native
moon run examples/counter --target native      # Linux desktop (or under xvfb-run)
moon run examples/showcase --target native     # GTK 4 + core/async + Cairo
moon run examples/adw_showcase --target native # Libadwaita Light/Dark HIG
moon run examples/code_studio --target native  # GtkSource + Rsvg + Secret + Notify + Soup
moon run examples/web_studio --target native   # WebKitGTK 6.0 + JSC + GStreamer
```

## Real Linux (`libgtk-4.so.1` + `xvfb-run`) Verification in Docker

On macOS (or any host with Docker), build and run the full Ubuntu 24.04 + GTK 4.14.5 + Xvfb verification suite (mirrored in `.github/workflows/ci.yml`):

```bash
./scripts/test-linux-docker.sh
# Or specific packages:
./scripts/test-linux-docker.sh GtkRuntime Gio Gdk Gsk Gtk

# Linux ASan / TSan in Docker (all default packages or explicit subset):
./scripts/sanitize-linux-docker.sh address
./scripts/sanitize-linux-docker.sh address GtkRuntime GLib GObject Gio Portal Soup Gst Gtk Adw
./scripts/sanitize-linux-docker.sh thread
```

Verified Linux `--release` binary sizes (with `-ffunction-sections -fdata-sections`, `-Wl,--gc-sections`, and `-Wl,--export-dynamic` stripping in `scripts/prebuild.py`):

- `showcase`: `2.1M` unstripped (`1.3M` stripped)
- `adw_showcase`: `2.5M` unstripped (`1.6M` stripped)
- `code_studio`: `2.3M` unstripped (`1.5M` stripped, down from `5.4M`)
- `web_studio`: `1.7M` unstripped (`1.1M` stripped, down from `5.2M`)

## Shipping (Consumer Source SDK)

```bash
# Verify tree + 0-warning check
./scripts/linux-build.sh publish-check

# Stage consumer tarball under _release/linux-<ver>.tar.gz (keeps symlinks into generated/)
./scripts/pack-sdk.sh --check

# Unpack tarball into a clean temp workspace and verify a consumer app without GtkTools
./scripts/test-sdk-consumer.sh
```

Note: `.moonignore` excludes `GtkTools/`, `examples/`, `reference/`, `metadata/`, and `**/pkg.generated.mbti` while explicitly preserving `generated/**` and `*.generated.{c,mbt}` symlinks.

## Production Notes & Pitfalls

- **`Gio.Subprocess::wait` vs `moonbitlang/core/async`**: `moonbitlang/core/async` spawns a `sigwait_thread_worker` that blocks `SIGCHLD` process-wide. Avoid synchronous `Gio.Subprocess::wait` or `SIGCHLD`-dependent child reapers when the async runtime is active; use `wait_check_async` / non-`SIGCHLD` async I/O on the GLib main loop instead.
- **Perceus RC eager disposal on unparented GTK 4 containers**: MoonBit's Perceus RC drops a local handle immediately after its last lexical use. An unparented container (`Gtk.Box` / `Gtk.Widget` with `ref_count == 1`) is finalized right after its last lexical mention—unparenting or dropping its children—unless it is parented to a live `Window` (or ancestor widget) or kept alive explicitly (e.g., `@GtkRuntime.keep_alive_gobject`).
- **`WebKit.WebView` initialization order & containers**: Do not instantiate `JavaScriptCore.Context::new()` in the UI process before `WebKit.WebView::new()`; run page JS via `evaluate_javascript_async` on the initialized `WebView`. Inside unprivileged Docker/CI containers, set `WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1` and `WEBKIT_DISABLE_DMABUF_RENDERER=1` (as in `scripts/test-linux-docker.sh` and `scripts/sanitize-linux-docker.sh`).
- **Dead-code stripping vs `pkg-config --libs`**: Some `pkg-config --libs` outputs emit `-Wl,--export-dynamic`, `--export-dynamic`, or `-rdynamic`, which keep all dynamic symbols alive in the final binary. `scripts/prebuild.py` strips those flags so `GtkRuntime`'s `-Wl,--gc-sections` (Linux) and `-Wl,-dead_strip` (macOS) can drop unused generated C stubs.
- **Cold-checkout CI bootstrap & production integration**: `generated/*` (except `generated/README.md`) is gitignored, so fresh CI runners (such as `.github/workflows/ci.yml`) must run `./scripts/fetch-gir.sh && ./scripts/linux-build.sh generate` before `./scripts/ci.sh` or `./scripts/test-linux-docker.sh`. Note also that `scripts/sanitize-linux-docker.sh` currently defaults `ASAN_OPTIONS` to `detect_leaks=0` and `TSAN_OPTIONS` to `detect_deadlocks=0`; production integration should additionally validate `x86_64-linux-gnu`, headless Wayland (`GDK_BACKEND=wayland`), local-registry/tarball consumers, and `detect_leaks=1` with GLib/GTK LSan suppressions.
