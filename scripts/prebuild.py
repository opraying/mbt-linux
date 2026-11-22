#!/usr/bin/env python3
"""linux pre-build config script (moon.mod: "--moonbit-unstable-prebuild").

moon runs this before every check/build/test, for this module and for any
module that depends on it. It prints one JSON object on stdout:

  link_configs: one entry per package with the `pkg-config --libs` flags that
                package needs on this host. moon propagates the flags to every
                executable / test that (transitively) imports the package, so
                moon.pkg files carry no link flags.
  vars:         LINUX_HOST (usable as undefined).

Inputs: `generated/<Pkg>/link.json` written by LinuxTools
({"package": "<Pkg>", "pkg_config": ["gtk4"], "soname": "libgtk-4.so.1"}),
plus the hand-written LinuxRuntime (glib + gobject + gio).

A package whose `.pc` file is missing on this host (gtk4 on a Mac without
Homebrew gtk4) gets no flags and a note on stderr: `moon check` and the
packages below it still work, and linking a binary that needs it fails with an
ordinary linker error. Diagnostics go to stderr; stdout is JSON only.
"""
import json
import os
import re
import shutil
import subprocess
import sys

RUNTIME_PC = ["glib-2.0", "gobject-2.0", "gio-2.0"]
HOMEBREW_PC = [
    "/opt/homebrew/lib/pkgconfig",
    "/opt/homebrew/share/pkgconfig",
    "/usr/local/lib/pkgconfig",
    "/usr/local/share/pkgconfig",
]


def log(msg):
    sys.stderr.write("linux-prebuild: %s\n" % msg)


def emit(obj):
    sys.stdout.write(json.dumps(obj))
    sys.stdout.write("\n")


def module_name(mod_path):
    try:
        with open(mod_path) as f:
            for line in f:
                m = re.match(r'\s*name\s*=\s*"([^"]+)"', line)
                if m:
                    return m.group(1)
    except OSError:
        pass
    return "opraying/linux"


def pkg_config_env():
    env = dict(os.environ)
    if sys.platform == "darwin":
        extra = [p for p in HOMEBREW_PC if os.path.isdir(p)]
        cur = env.get("PKG_CONFIG_PATH", "")
        env["PKG_CONFIG_PATH"] = ":".join(extra + ([cur] if cur else []))
    return env


_cache = {}


def pkg_config_libs(modules, env):
    key = tuple(modules)
    if key in _cache:
        return _cache[key]
    flags = None
    if shutil.which("pkg-config"):
        try:
            out = subprocess.check_output(
                ["pkg-config", "--libs"] + list(modules),
                env=env,
                stderr=subprocess.DEVNULL,
            )
            flags = " ".join(
                t for t in out.decode().split()
                if t not in ("-Wl,--export-dynamic", "--export-dynamic", "-rdynamic")
            )
        except (OSError, subprocess.CalledProcessError):
            flags = None
    _cache[key] = flags
    return flags


def main():
    if os.environ.get("MOON_BACKEND", "native") not in ("native", "llvm"):
        emit({"vars": {"LINUX_HOST": sys.platform}})
        return
    # Resolve the module root from this script, not the cwd, so a consumer
    # that depends on opraying/linux through moon.work still finds generated/.
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    mod = module_name(os.path.join(root, "moon.mod"))
    env = pkg_config_env()
    configs = []

    def add(pkg, modules, extra_flags=None):
        flags = pkg_config_libs(modules, env)
        if flags is None:
            log("no pkg-config data for %s (%s); emitting no link flags for %s"
                % (", ".join(modules), sys.platform, pkg))
            return
        if extra_flags:
            flags = ("%s %s" % (flags, extra_flags)).strip()
        if flags:
            configs.append({"package": "%s/%s" % (mod, pkg), "link_flags": flags})

    if os.path.isdir(os.path.join(root, "LinuxRuntime")):
        if sys.platform.startswith("linux"):
            gc_flag = "-Wl,--gc-sections"
        elif sys.platform == "darwin":
            gc_flag = "-Wl,-dead_strip"
        else:
            gc_flag = None
        add("LinuxRuntime", RUNTIME_PC, extra_flags=gc_flag)

    gen = os.path.join(root, "generated")
    if os.path.isdir(gen):
        for entry in sorted(os.listdir(gen)):
            link = os.path.join(gen, entry, "link.json")
            if not os.path.isfile(link):
                continue
            try:
                with open(link) as f:
                    doc = json.load(f)
            except (OSError, ValueError):
                continue
            modules = doc.get("pkg_config") or []
            if modules:
                add(doc.get("package") or entry, modules)
    emit({"vars": {"LINUX_HOST": sys.platform}, "link_configs": configs})


if __name__ == "__main__":
    main()
