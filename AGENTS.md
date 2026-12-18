# linux (`mbt-linux`)

MoonBit bindings to the Linux desktop through GTK 4 (`opraying/linux`, `native` target). **No Rust dependency.** Generated from one `.gir` snapshot (`metadata/gir/`) filtered to baseline `max_version` (`4.14` GTK 4, `2.80` GLib/GObject/Gio) and linked via `pkg-config --libs`.

## Layout

| Path | Role |
| --- | --- |
| `LinuxRuntime/` | Hand-written C/MoonBit runtime: Scoped GIL, `GObjectHandle`/`BoxedHandle`/`WeakRef`, `SubclassBuilder`, signal trampolines, `GError`, `GLibMainLoopDriver`/`AsyncScope` |
| `LinuxTools/` | Pure MoonBit GIR → `.generated.{c,mbt}` generator (`LinuxTools/TRANSLATOR.md`) |
| `Portal/`, `Audio/`, `Posix/`, `Sqlite3/` | Hand-written XDG Desktop Portal, PCM audio, POSIX, and SQLite packages |
| `GLib/`, `GObject/`, `Gio/`, `Gtk/`, `Adw/`, `Gst/`, `WebKit/`, ... | 28 generated PascalCase packages (`*.generated.{c,mbt}` symlinks + optional `typed.mbt`) |
| `generated/` | `opraying/mbt-generated` submodule (branch `linux`); holds `*.generated.{c,mbt}` and `link.json` |
| `metadata/gir/`, `reference/` | Local `.gir` snapshot (`scripts/fetch-gir.sh`) and optional read-only `gtk-rs` clones (both gitignored) |
| `scripts/` | `linux-build.sh`, `ci.sh`, `check-tree.sh`, `check-min-version.sh`, `prebuild.mbtx`, `test-linux-docker.sh`, `sanitize-linux-docker.sh`, `pack-sdk.sh`, `test-sdk-consumer.sh`, `new-app.sh` |
| `examples/` | `hello/`, `counter/`, `habits/`, `showcase/`, `adw_showcase/`, `code_studio/`, `web_studio/` |
| `BUILD.md`, `README.md` | Build, Docker test, sanitizer, and packaging cookbook |

## Invariants

- **Generated bindings & package READMEs**: Stubs and `link.json` live in the `generated/` submodule (`opraying/mbt-generated`, branch `linux`) and are linked as tracked `<Pkg>/*.generated.{c,mbt}` symlinks. Never hand-edit `generated/` or `<Pkg>/README.md`; after regenerating, commit inside `generated/` and bump the submodule pointer. `LinuxTools` must never overwrite hand-written `<Pkg>/typed.mbt` or `*_test.mbt`.
- **Headerless C stubs & link flags**: Neither `LinuxRuntime` nor `*.generated.c` includes `<glib.h>` or `<gtk/gtk.h>` (use ABI types: `int`, `size_t`, `void *`). Never put `-l...` flags in `moon.pkg`; `scripts/prebuild.mbtx` emits `pkg-config` flags from `generated/*/link.json`.
- **Ownership & `#external`**: Never use `#external` on `moonbit_make_external_object` types (`GObjectHandle`, `BoxedHandle`, `WeakHandle`); only `NullableHandle` is `#external`. Emit `@LinuxRuntime.keep_alive_*` barriers after raw-pointer C calls, sink floating refs via `g_object_ref_sink`, and bracket closure invocations in C trampolines with `moonbit_incref`/`moonbit_decref`.
- **Scoped MoonBit GIL & main loop**: Foreign C calls run inside `LINUX_GIL_RELEASE_SCOPE`; signal/source callbacks take `LINUX_GIL_HOLD_SCOPE`; finalizers release the GIL around `g_object_unref`/`free_fn`. Use weak/scoped signal helpers (`connect_void_weak`, `bind_lifetime`, `on_dispose_weak`) and `run_on_main_async` for cross-thread UI updates.
- **Single-process checking & loop bans**: Always run `./scripts/linux-build.sh check` (one `moon check` process). Never loop `for p in ...; moon check "$p"` or `generate "$p"`, never wrap in `direnv exec`, never `rm -rf _build` / `_cache`, and never run `ci.sh` per file save.
- **No Rust or per-distro splits & no machine-local paths**: One binding for all Linux distros; resolve tools via `PATH` and env vars.

## Forced Recipes

| # | Situation | Command (from repo root) | Forbidden substitutes |
| --- | --- | --- | --- |
| R1 | Inner loop: one package after translator / `translation-config.toml` edit | `./scripts/linux-build.sh generate <Pkg> --with-deps` then `./scripts/linux-build.sh check` | `for p in ...; generate $p`; `ci.sh` |
| R2 | Emitter schema bump or regenerate everything | `./scripts/linux-build.sh generate -j 8` then `./scripts/linux-build.sh check` | per-package generate; `rm -rf _cache` unless schema changed |
| R3 | Whole-module 0-warning check after `.mbt` edit | `./scripts/linux-build.sh check` | per-package `moon check` loop; `ci.sh` |
| R4 | Host native unit tests | `./scripts/linux-build.sh test` | — |
| R5 | Tree / symlink / import invariants | `./scripts/check-tree.sh` | — |
| R6 | PR / release gate (**once** at end) | `./scripts/ci.sh` (add `--docker` for Ubuntu GTK + Xvfb) | `ci.sh` per save |
| R7 | Consumer SDK tarball | `./scripts/linux-build.sh pack --check` | packing without `--check` |
| R12 | Real GTK on Linux | `./scripts/ci.sh --docker` or `./scripts/test-linux-docker.sh` | macOS `moon test Gtk` as Linux acceptance |
| R14 | Ignore generate stamps | `./scripts/linux-build.sh generate ... --force` | deleting `_cache/` first |
| R15 | README-only refresh | `moon run LinuxTools --target native -- --readmes` | full generate |

## Guardrails

- **Write-if-changed**: `LinuxTools` only writes `generated/<Pkg>/*`, `moon.pkg`, or `<Pkg>/README.md` when content differs, and checks `readlink` before touching `<Pkg>/*.generated.*` symlinks so warm `moon check` (~0.11s) stays incremental.
- **`--release` Tools & stamps**: `scripts/linux-build.sh generate` runs `LinuxTools` with `--release`; keep `_cache/emit-stamps/` intact.
- **Regression check**: After editing `scripts/{linux-build,ci,pack-sdk}.sh` or `LinuxTools/`, run `../../mbt-platforms/verify-script-ux.sh` and `../../mbt-platforms/bench-platforms.py --only linux --compare ../../mbt-platforms/.bench/after-opt.json`.
## Workspace & Temporary Files

- **Shared workspace**: Build/test via `source "$HOME/.cache/mbt/workspaces/core/env.sh"` (one shared `_build/` + `ccache`). Never leave in-repo `_build/`, `.mooncakes/`, or `moon.work` (`mbt-workspace ws hygiene --clean`), and keep registry pins only in `moon.mod`.
- **Temp files (`scratchpad/`)**: Put all agent temp files, logs, screenshots, and probes in `scratchpad/` (gitignored & `.moonignore`d) — never `/tmp`, `$TMPDIR`, or `$HOME`. Never commit or import it.
- **Ephemeral workspaces (exception, must expire)**: A non-core workspace is allowed ONLY for an isolated branch override, a custom member subset absent from core, or parallel-session isolation. It MUST be named with task + date (`$HOME/.cache/mbt/workspaces/<task>-<MMDD>` or `scratchpad/<task>-ws-<MMDD>`) and MUST be deleted at task end. Backstop collector: `mbt-workspace ws gc --clean` (default expiry 48h; `core` and `proofs/` are never collected). Unnamed or undated workspaces are garbage by definition.
- **Task-end cleanup contract (proof-only retention)**: A task is NOT done until cleanup runs. Delete every build workspace/directory you created (cache workspaces, trial `*-ws` dirs, in-repo `_build/`, introduced `node_modules/`/`target/`), then run `mbt-workspace ws hygiene --clean`. Retain ONLY acceptance/handoff proof under `scratchpad/proofs/<MMDD>-<task>/`: screenshots of finished pages, trimmed logs for failures/blockers, and a short report — enough for a human to verify the result and continue the work. Limits per proof dir: at most 20 files and 100 MB total (one representative screenshot per page; tail logs and redact secrets). Everything else left in `scratchpad/` becomes garbage. The final reply MUST carry a cleanup line — `Cleanup: deleted <dirs>; proofs retained at <path> (<n> files, <size>)` — no cleanup line means the task is incomplete.
- **Recovery**: Missing/moved repo → re-run `mbt-workspace ws init ...`; isolated branch build → `mbt-workspace ws init --workspace-dir "$HOME/.cache/mbt/workspaces/<branch>" --override <mod>=<dir>`.

## Development & Release Workflow

- **Daily loop**: Load workspace env → edit across repos → run checks/tests → sync `pkg.generated.mbti` (`moon info`) → commit with Conventional Commits (`feat:`, `fix:`, `feat!:`/`BREAKING CHANGE:` for public API changes, `docs:`/`test:`/`chore:` for non-release changes).
- **No manual versioning**: Never bump `moon.mod` `version`, tag `v*`, or run `moon publish` manually; keep `.moonignore` / `.mbtx` prebuilds clean (`mbt-workspace ci package-audit`).
- **Milestones**: Versioning, `CHANGELOG.md`, `moon work sync` pins, `MOON_WORK=off` gating, consumer acceptance, and publishing are automated in `mbt-workspace` (`milestone plan` → `run` → `remote`; see `mbt-workspace/RELEASE_FLOW.md`).

## Platform Notes

- **Docker Linux GTK testing**: On macOS hosts without Linux GTK, run `./scripts/test-linux-docker.sh` or `./scripts/sanitize-linux-docker.sh address|thread` for repo-internal GTK tests. Extras: `./scripts/bench.sh`, `./scripts/test-sdk-consumer.sh`.
- **Zero-Docker app cross-build & packaging (`mx`)**: End-user Linux apps cross-compile and package without Docker via **`mx`** (`opraying/xtool`: `mx sdk install linux-stubs`, `mx sdk install appimage-runtime`, `mx pack -t linux-x86_64|linux-arm64 [-f deb|rpm|appimage|tar.gz]`, `mx sign --gpg`, `mx dev`, `mx check`).
