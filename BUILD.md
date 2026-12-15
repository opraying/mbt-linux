# Build & generate

How to fetch GIR metadata, regenerate bindings, run host and Linux Docker tests, and package consumer SDKs. For end-user Linux GTK 4 applications, prefer zero-Docker cross-compilation and packaging via **`mx`** (`opraying/xtool`: `mx sdk install linux-stubs`, `mx pack -t linux-x86_64|linux-arm64 [-f deb|rpm|appimage|tar.gz]`, `mx sign --gpg`).

## Setup

```bash
direnv allow                  # optional: loads flake.nix toolchain
./scripts/fetch-gir.sh        # pinned gtk-rs/gir-files + 13 distro GIRs (/usr/share/gir-1.0 or the mbt-linux-ci image) -> metadata/gir/*.gir
./scripts/linux-build.sh generate   # required on a cold checkout: generated/* is gitignored
```

## Forced recipes & measured timings

| # | Situation | Command | Measured wall (this machine) |
| --- | --- | --- | --- |
| R1 | Inner loop (one package) | `./scripts/linux-build.sh generate <Pkg> --with-deps` then `./scripts/linux-build.sh check` | **~0.72s** (release) |
| R2 | Regenerate all 27 packages | `./scripts/linux-build.sh generate -j 8` then `./scripts/linux-build.sh check` | **~0.70s** stamp-hit / **~0.84s** full `--force` |
| R3 | Whole-module 0-warning check (1 moon process) | `./scripts/linux-build.sh check` | **~0.09s** warm (named subset: **~0.08s**) |
| R4 | Host native unit tests | `./scripts/linux-build.sh test` | **~1.15s** (77 tests) |
| R5 | Tree invariants | `./scripts/check-tree.sh` | ~0.1s |
| R5b | Library floor gate (no symbol newer than `max_version`) | `./scripts/check-min-version.sh` | **~1.2s** |
| R6 | PR gate (once; add `--docker` for Ubuntu GTK + Xvfb) | `./scripts/ci.sh` | **~1.9s** host |
| R7 | Consumer SDK tarball | `./scripts/linux-build.sh pack --check` | **~3.35s** |
| R12 | Real GTK on Linux | `./scripts/ci.sh --docker` or `./scripts/test-linux-docker.sh` | — |
| R14 | Ignore emit stamps (`_cache/emit-stamps/`) | `./scripts/linux-build.sh generate … --force` | **~0.79s** (1 pkg) / **~0.82s** (full) |
| R15 | Refresh package READMEs only | `moon run LinuxTools --target native -- --readmes` | — |

### Caches (`_cache/`, gitignored)

| Cache | Role | Bust when |
| --- | --- | --- |
| `_cache/emit-stamps/` | Skip unchanged packages during `generate` | Pass `--force` (R14) or bump emitter schema |

### Platform extras & examples

```bash
# ASan & TSan checks (macOS + Linux Docker) and FFI micro-benchmarks
./scripts/sanitize.sh address
./scripts/sanitize.sh thread
./scripts/sanitize-linux-docker.sh address
./scripts/sanitize-linux-docker.sh thread
./scripts/bench.sh

# Run examples
./scripts/linux-build.sh run examples/hello
./scripts/linux-build.sh run examples/counter      # Linux desktop (or under xvfb-run)
./scripts/linux-build.sh run examples/showcase     # GTK 4 + core/async + Cairo
./scripts/linux-build.sh run examples/adw_showcase # Libadwaita Light/Dark HIG
./scripts/linux-build.sh run examples/code_studio  # GtkSource + Rsvg + Secret + Notify + Soup
./scripts/linux-build.sh run examples/web_studio   # WebKitGTK 6.0 + JSC + GStreamer
```

## Real Linux (`libgtk-4.so.1` + `xvfb-run`) Verification in Docker

On macOS (or any host with Docker), build and run the full Ubuntu 24.04 + GTK 4.14.5 + Xvfb verification suite (mirrored in `.github/workflows/ci.yml`):

```bash
./scripts/test-linux-docker.sh
# Or specific packages:
./scripts/test-linux-docker.sh LinuxRuntime Gio Gdk Gsk Gtk

# Linux ASan / TSan in Docker (all default packages or explicit subset):
./scripts/sanitize-linux-docker.sh address
./scripts/sanitize-linux-docker.sh address LinuxRuntime GLib GObject Gio Portal Soup Gst Gtk Adw
./scripts/sanitize-linux-docker.sh thread
```

Verified Linux `--release` binary sizes (with `-ffunction-sections -fdata-sections`, `-Wl,--gc-sections`, and `-Wl,--export-dynamic` stripping in `scripts/prebuild.mbtx`):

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

# Unpack tarball into a clean temp workspace and verify a consumer app without LinuxTools
./scripts/test-sdk-consumer.sh
```

Note: `.moonignore` excludes `LinuxTools/`, `examples/`, `reference/`, `metadata/`, and `**/pkg.generated.mbti` while explicitly preserving `generated/**` and `*.generated.{c,mbt}` symlinks.

## Production Notes & Pitfalls

- **`Gio.Subprocess::wait` vs `moonbitlang/core/async`**: `moonbitlang/core/async` spawns a `sigwait_thread_worker` that blocks `SIGCHLD` process-wide. Avoid synchronous `Gio.Subprocess::wait` or `SIGCHLD`-dependent child reapers when the async runtime is active; use `wait_check_async` / non-`SIGCHLD` async I/O on the GLib main loop instead.
- **Perceus RC eager disposal on unparented GTK 4 containers**: MoonBit's Perceus RC drops a local handle immediately after its last lexical use. An unparented container (`Gtk.Box` / `Gtk.Widget` with `ref_count == 1`) is finalized right after its last lexical mention—unparenting or dropping its children—unless it is parented to a live `Window` (or ancestor widget) or kept alive explicitly (e.g., `@LinuxRuntime.keep_alive_gobject`).
- **`WebKit.WebView` initialization order & containers**: Do not instantiate `JavaScriptCore.Context::new()` in the UI process before `WebKit.WebView::new()`; run page JS via `evaluate_javascript_async` on the initialized `WebView`. Inside unprivileged Docker/CI containers, set `WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1` and `WEBKIT_DISABLE_DMABUF_RENDERER=1` (as in `scripts/test-linux-docker.sh` and `scripts/sanitize-linux-docker.sh`).
- **Dead-code stripping vs `pkg-config --libs`**: Some `pkg-config --libs` outputs emit `-Wl,--export-dynamic`, `--export-dynamic`, or `-rdynamic`, which keep all dynamic symbols alive in the final binary. `scripts/prebuild.mbtx` strips those flags so `LinuxRuntime`'s `-Wl,--gc-sections` (Linux) and `-Wl,-dead_strip` (macOS) can drop unused generated C stubs.
- **Cold-checkout CI bootstrap & production integration**: `generated/*` (except `generated/README.md`) is gitignored, so fresh CI runners (such as `.github/workflows/ci.yml`) must run `./scripts/fetch-gir.sh && ./scripts/linux-build.sh generate` before `./scripts/ci.sh` or `./scripts/test-linux-docker.sh`. Note also that `scripts/sanitize-linux-docker.sh` currently defaults `ASAN_OPTIONS` to `detect_leaks=0` and `TSAN_OPTIONS` to `detect_deadlocks=0`; production integration should additionally validate `x86_64-linux-gnu`, headless Wayland (`GDK_BACKEND=wayland`), local-registry/tarball consumers, and `detect_leaks=1` with GLib/GTK LSan suppressions.