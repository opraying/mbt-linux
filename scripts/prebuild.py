#!/usr/bin/env python3
"""linux pre-build config script (moon.mod: "--moonbit-unstable-prebuild").

moon runs this before every check/build/test, for this module and for any
module that depends on it. It prints one JSON object on stdout:

  link_configs: one entry per package with the link flags that package needs.
                moon propagates the flags to every executable / test that
                (transitively) imports the package, so moon.pkg files carry no
                link flags.
  vars:         LINUX_HOST, LINUX_TARGET.

Modes:
  1. Silent coexistence no-op: when MBT_TARGET is set (non-empty) and does NOT
     start with "linux" (e.g. macos*, ios*, android-*, windows-*, js), emits
     {"vars": {"LINUX_HOST": "inactive", "LINUX_TARGET": ""}, "link_configs": []}
     with 0 bytes on stderr and exits 0 without invoking pkg-config.
  2. Cross-link mode: when eff_target (LINUX_TARGET or MBT_TARGET, normalizing
     linux-arm64 -> linux-aarch64) is in {"linux-x86_64", "linux-aarch64"} and
     (sys.platform != "linux" or LINUX_CROSS == "1" or cross-arch). Skips
     pkg-config completely, builds/caches thin ELF shared-object stubs via
     `zig cc` under _cache/elf-stubs/<eff_target>/, and emits ELF link flags.
  3. Native host mode: queries pkg-config --libs on Linux or macOS Homebrew.
"""
from concurrent.futures import ThreadPoolExecutor
import glob
import hashlib
import json
import os
import platform
import re
import shutil
import subprocess
import sys

RUNTIME_PC = ["glib-2.0", "gobject-2.0", "gio-2.0"]
RUNTIME_SONAMES = [
    "libglib-2.0.so.0",
    "libgobject-2.0.so.0",
    "libgio-2.0.so.0",
]
HOMEBREW_PC = [
    "/opt/homebrew/lib/pkgconfig",
    "/opt/homebrew/share/pkgconfig",
    "/usr/local/lib/pkgconfig",
    "/usr/local/share/pkgconfig",
]

# Standard C / POSIX / dynamic-linker symbols provided by glibc/libdl/libpthread/libm.
LIBC_SYMS = {
    "malloc", "calloc", "realloc", "free", "abort", "exit", "_exit",
    "memcpy", "memmove", "memset", "memcmp", "strlen", "strcmp", "strncmp",
    "strcpy", "strncpy", "strdup", "strndup", "strchr", "strrchr", "strstr",
    "printf", "fprintf", "sprintf", "snprintf", "vsnprintf", "vfprintf",
    "fopen", "fclose", "fread", "fwrite", "fseek", "ftell", "fflush",
    "open", "close", "read", "write", "lseek", "mkstemp", "unlink",
    "dlopen", "dlsym", "dlclose", "dlerror",
    "pthread_mutex_lock", "pthread_mutex_unlock", "pthread_mutex_init",
    "pthread_mutex_destroy", "pthread_cond_wait", "pthread_cond_timedwait",
    "pthread_cond_signal", "pthread_cond_broadcast", "pthread_cond_init",
    "pthread_create", "pthread_join", "pthread_self",
    "usleep", "sleep", "nanosleep", "clock_gettime", "gettimeofday",
    "getenv", "setenv", "unsetenv", "strerror", "qsort", "bsearch",
}

_GOBJECT_PREFIXES = (
    "g_object_", "g_value_", "g_type_", "g_closure_", "g_signal_",
    "g_param_", "g_cclosure_", "g_boxed_", "g_initially_", "g_enum_",
    "g_flags_", "g_binding_", "g_weak_ref_",
)

_GIO_PREFIXES = (
    "g_application_", "g_cancellable_", "g_dbus_", "g_file_", "g_async_",
    "g_task_", "g_io_stream_", "g_io_module_", "g_io_extension_",
    "g_io_scheduler_", "g_io_error_", "g_input_", "g_output_",
    "g_memory_input_", "g_memory_output_", "g_simple_", "g_app_",
    "g_mount_", "g_volume_", "g_drive_", "g_menu_", "g_action_",
    "g_settings_", "g_subprocess_", "g_socket_", "g_tls_", "g_network_",
    "g_resolver_", "g_icon_", "g_themed_", "g_emblemed_", "g_list_store_",
    "g_list_model_", "g_notification_", "g_permission_", "g_credentials_",
    "g_unix_fd_list_", "g_unix_socket_", "g_desktop_app_", "g_content_type_",
    "g_data_input_", "g_data_output_", "g_buffered_", "g_filter_",
    "g_converter_", "g_zlib_", "g_charset_converter_", "g_inet_",
    "g_proxy_", "g_tls_", "g_seekable_", "g_pollable_", "g_resource_",
    "g_resources_", "g_vfs_", "g_debug_controller_", "g_power_profile_",
    "g_memory_monitor_", "g_network_monitor_", "g_property_action_",
)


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


def find_zig():
    env_zig = os.environ.get("ZIG", "").strip()
    if env_zig and os.path.isfile(env_zig) and os.access(env_zig, os.X_OK):
        return env_zig
    path_zig = shutil.which("zig")
    if path_zig:
        return path_zig
    cands = [
        p for p in sorted(glob.glob("/nix/store/*zig*/bin/zig"))
        if os.path.isfile(p) and os.access(p, os.X_OK)
    ]
    if cands:
        return cands[-1]
    return None


def extract_c_extern_funcs(c_files):
    defined = set()
    externs = set()
    for path in c_files:
        try:
            with open(path, "r", encoding="utf-8") as f:
                txt = f.read()
        except OSError:
            continue
        txt = re.sub(r'/\*.*?\*/', ' ', txt, flags=re.S)
        txt = re.sub(r'//[^\n]*', '', txt)
        for m in re.finditer(
            r'(?m)^[^\n#;{}]*?\b([A-Za-z_][A-Za-z0-9_]*)\s*\([^;{}]*\)\s*\{',
            txt,
        ):
            defined.add(m.group(1))
        for m in re.finditer(
            r'(?m)^([A-Za-z_][A-Za-z0-9_ \t\*]*?)\b([A-Za-z_][A-Za-z0-9_]*)\s*\([^;{}]*\)\s*;',
            txt,
        ):
            prefix = m.group(1).strip()
            sym = m.group(2)
            first_tok = prefix.split()[0] if prefix else ""
            if first_tok in ("static", "typedef", "return", "if", "while", "for", "switch", "else"):
                continue
            if sym in LIBC_SYMS or sym.startswith(("linux_", "mbt_", "moonbit_")):
                continue
            externs.add(sym)
    return externs - defined


def route_symbol_to_soname(sym, pkg_soname):
    if sym.startswith("cairo_gobject_"):
        return "libcairo-gobject.so.2"
    if sym.startswith("cairo_"):
        return "libcairo.so.2"
    if sym.startswith(_GOBJECT_PREFIXES):
        return "libgobject-2.0.so.0"
    if sym.startswith(_GIO_PREFIXES):
        return "libgio-2.0.so.0"
    if sym.startswith("g_") and not sym.startswith(("g_sk_",)):
        return "libglib-2.0.so.0"
    return pkg_soname


def collect_stub_symbols(root, link_docs):
    by_soname = {s: set() for s in RUNTIME_SONAMES}
    by_soname["libcairo-gobject.so.2"] = set()
    by_soname["libstdc++.so.6"] = set()
    by_soname["libgcc_s.so.1"] = set()

    pkg_dirs = [("LinuxRuntime", "libglib-2.0.so.0")]
    for pkg, doc in link_docs:
        soname = doc.get("soname")
        if soname and not doc.get("lazy_soname"):
            by_soname.setdefault(soname, set())
            pkg_dirs.append((pkg, soname))

    for pkg, default_soname in pkg_dirs:
        pdir = os.path.join(root, pkg)
        if not os.path.isdir(pdir):
            continue
        c_files = sorted(glob.glob(os.path.join(pdir, "*.c")))
        for sym in extract_c_extern_funcs(c_files):
            target_so = route_symbol_to_soname(sym, default_soname)
            by_soname.setdefault(target_so, set()).add(sym)

    return by_soname


def ensure_stub(zig, zig_triple, stub_dir, soname, syms):
    stub_path = os.path.join(stub_dir, soname)
    sig_path = stub_path + ".sig"
    sorted_syms = sorted(syms)
    sig_hash = hashlib.sha256(
        (zig_triple + "\n" + soname + "\n" + "\n".join(sorted_syms)).encode("utf-8")
    ).hexdigest()

    if os.path.isfile(stub_path):
        try:
            with open(sig_path, "r", encoding="utf-8") as f:
                if f.read().strip() == sig_hash:
                    return
        except OSError:
            pass

    if sorted_syms:
        c_src = "".join("void %s(void) {}\n" % s for s in sorted_syms)
        stdin_bytes = c_src.encode("utf-8")
        src_args = ["-x", "c", "-"]
    else:
        stdin_bytes = None
        src_args = ["-x", "c", "/dev/null"]

    tmp_path = os.path.join(stub_dir, ".tmp.%s.%d" % (soname, os.getpid()))
    cmd = [
        zig, "cc", "-shared",
        "-target", zig_triple,
        "-Wl,-soname," + soname,
    ] + src_args + ["-o", tmp_path]
    try:
        subprocess.run(
            cmd,
            input=stdin_bytes,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.PIPE,
            check=True,
        )
        os.replace(tmp_path, stub_path)
        with open(sig_path, "w", encoding="utf-8") as f:
            f.write(sig_hash + "\n")
    except Exception:
        try:
            if os.path.exists(tmp_path):
                os.unlink(tmp_path)
        except OSError:
            pass
        raise


def ensure_symlink(link_dir, link_name, target_name):
    link_path = os.path.join(link_dir, link_name)
    if os.path.lexists(link_path):
        return
    try:
        os.symlink(target_name, link_path)
    except FileExistsError:
        pass


def load_link_docs(root):
    docs = []
    gen = os.path.join(root, "generated")
    if not os.path.isdir(gen):
        return docs
    for entry in sorted(os.listdir(gen)):
        link = os.path.join(gen, entry, "link.json")
        if not os.path.isfile(link):
            continue
        try:
            with open(link) as f:
                doc = json.load(f)
        except (OSError, ValueError):
            continue
        docs.append((doc.get("package") or entry, doc))
    return docs


def run_cross_mode(root, mod, eff_target, link_docs):
    zig = find_zig()
    if not zig:
        log("zig not found (set ZIG or install zig); cannot build ELF stubs for %s" % eff_target)
        sys.exit(1)

    zig_arch = "aarch64" if eff_target == "linux-aarch64" else "x86_64"
    zig_triple = "%s-linux-gnu.2.28" % zig_arch
    stub_dir = os.path.join(root, "_cache", "elf-stubs", eff_target)
    os.makedirs(stub_dir, exist_ok=True)

    by_soname = collect_stub_symbols(root, link_docs)
    # Build any missing/stale ELF stubs concurrently.
    with ThreadPoolExecutor(max_workers=4) as pool:
        futs = [
            pool.submit(ensure_stub, zig, zig_triple, stub_dir, soname, syms)
            for soname, syms in sorted(by_soname.items())
        ]
        for fut in futs:
            fut.result()

    ensure_symlink(stub_dir, "libstdc++.so", "libstdc++.so.6")
    ensure_symlink(stub_dir, "libgcc_s.so", "libgcc_s.so.1")

    # Under --as-needed (default), ld.lld only emits DT_NEEDED for stub .so
    # libraries whose symbols are actually referenced by surviving sections
    # after --gc-sections, preventing headless binaries with dead-stripped UI
    # imports from requiring libgtk-4.so.1 / libcairo.so.2 at runtime.
    # Set LINUX_FORCE_NEEDED=1 to restore --no-as-needed for all stubs.
    force_needed = os.environ.get("LINUX_FORCE_NEEDED", "").strip() == "1"

    def wrap_needed(lib_args):
        if force_needed:
            return "-Wl,--no-as-needed %s -Wl,--as-needed" % lib_args
        return "-Wl,--as-needed %s" % lib_args

    configs = []
    if os.path.isdir(os.path.join(root, "LinuxRuntime")):
        rt_libs = " ".join("-l:%s" % s for s in RUNTIME_SONAMES)
        configs.append({
            "package": "%s/LinuxRuntime" % mod,
            "link_flags": (
                "-Wl,--gc-sections -Wl,--allow-shlib-undefined -L%s "
                "%s -ldl -lpthread -lm"
                % (stub_dir, wrap_needed(rt_libs))
            ),
        })

    for pkg, doc in link_docs:
        soname = doc.get("soname")
        if not soname or doc.get("lazy_soname"):
            continue
        libs = ["-l:%s" % soname]
        if pkg == "Cairo":
            libs.append("-l:libcairo-gobject.so.2")
        configs.append({
            "package": "%s/%s" % (mod, pkg),
            "link_flags": (
                "-L%s -Wl,--allow-shlib-undefined %s"
                % (stub_dir, wrap_needed(" ".join(libs)))
            ),
        })

    emit({
        "vars": {"LINUX_HOST": "linux", "LINUX_TARGET": eff_target},
        "link_configs": configs,
    })


def main():
    mbt_target = os.environ.get("MBT_TARGET", "").strip().lower()
    if mbt_target and not mbt_target.startswith("linux"):
        emit({"vars": {"LINUX_HOST": "inactive", "LINUX_TARGET": ""}, "link_configs": []})
        return

    if os.environ.get("MOON_BACKEND", "native") not in ("native", "llvm"):
        emit({"vars": {"LINUX_HOST": sys.platform, "LINUX_TARGET": ""}, "link_configs": []})
        return

    raw_target = (os.environ.get("LINUX_TARGET") or mbt_target or "").strip().lower()
    if raw_target == "linux-arm64":
        eff_target = "linux-aarch64"
    elif raw_target in ("linux-x86_64", "linux-aarch64"):
        eff_target = raw_target
    else:
        eff_target = ""

    if sys.platform == "win32" and not eff_target:
        emit({"vars": {"LINUX_HOST": "inactive", "LINUX_TARGET": ""}, "link_configs": []})
        return

    host_arch = platform.machine().lower()
    host_target = (
        "linux-aarch64" if host_arch in ("arm64", "aarch64")
        else "linux-x86_64" if host_arch in ("x86_64", "amd64")
        else ""
    )
    is_cross = bool(
        eff_target
        and (
            sys.platform != "linux"
            or os.environ.get("LINUX_CROSS", "") == "1"
            or (host_target and eff_target != host_target)
        )
    )

    # Resolve the module root from this script, not the cwd, so a consumer
    # that depends on opraying/linux through moon.work still finds generated/.
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    mod = module_name(os.path.join(root, "moon.mod"))
    link_docs = load_link_docs(root)

    if is_cross:
        run_cross_mode(root, mod, eff_target, link_docs)
        return

    env = pkg_config_env()
    configs = []

    def add(pkg, modules, extra_flags=None):
        flags = pkg_config_libs(modules, env)
        if flags is None:
            if sys.platform.startswith("linux") or os.environ.get("LINUX_PREBUILD_VERBOSE") == "1":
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

    for pkg, doc in link_docs:
        modules = doc.get("pkg_config") or []
        if modules:
            add(pkg, modules)
        elif doc.get("lazy_soname") and sys.platform.startswith("linux"):
            configs.append({"package": "%s/%s" % (mod, pkg), "link_flags": "-ldl -lpthread"})

    emit({
        "vars": {"LINUX_HOST": sys.platform, "LINUX_TARGET": eff_target},
        "link_configs": configs,
    })


if __name__ == "__main__":
    main()
