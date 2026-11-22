# generated

Automatically generated MoonBit facades and headerless C stubs emitted from GIR
snapshots by `LinuxTools`. Keep the hand-written package directories clean of raw
generator output; each package links its generated files via relative symlinks:

```
Gtk/gtk.generated.mbt -> ../generated/Gtk/gtk.generated.mbt
Gtk/gtk.generated.c   -> ../generated/Gtk/gtk.generated.c
```

Do not edit files in this directory directly. Edit `<Pkg>/translation-config.toml`
and regenerate with:

```bash
./scripts/linux-build.sh generate
```

Hand-written ergonomics (`typed.mbt`, `async_app.mbt`, `gio_async.c`,
`adw_extras.c`, etc.) and tests (`*_test.mbt`) live alongside the symlinks in
`<Pkg>/`. `generated/` is not a MoonBit package.

## Git & SDK Packaging

- `.gitignore` excludes `generated/*` (except this `README.md`), `**/*.generated.{c,mbt}`,
  and `**/pkg.generated.mbti` so source commits stay compact and reviewable.
- `.moonignore` explicitly includes `generated/**` and `**/*.generated.{c,mbt}`
  so `moon package`, `moon publish`, and `./scripts/pack-sdk.sh` ship a
  self-contained consumer SDK that builds without `LinuxTools` or GIR metadata.
