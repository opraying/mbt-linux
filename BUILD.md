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
```

## Real Linux (`libgtk-4.so.1` + `xvfb-run`) Verification in Docker

On macOS (or any host with Docker), build and run the full Ubuntu 24.04 + GTK 4.14.5 + Xvfb verification suite:

```bash
./scripts/test-linux-docker.sh
# Or specific packages:
./scripts/test-linux-docker.sh GtkRuntime Gio Gdk Gsk Gtk
```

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
