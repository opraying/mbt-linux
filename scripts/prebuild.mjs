#!/usr/bin/env node
// linux pre-build config script (moon.mod: "--moonbit-unstable-prebuild").
//
// moon runs this before every check/build/test, for this module and for any
// module that depends on it. It prints one JSON object on stdout:
//
//   link_configs: one entry per package with the link flags that package needs.
//                 moon propagates the flags to every executable / test that
//                 (transitively) imports the package, so moon.pkg files carry no
//                 link flags.
//   vars:         LINUX_HOST, LINUX_TARGET.
//
// Modes:
//   1. Silent coexistence no-op:
//      - when MBT_TARGET is set (non-empty) and does NOT start with "linux"
//        (e.g. macos*, ios*, android-*, windows-*, js), OR
//      - when running on Win32 without a Linux target (LINUX_TARGET/MBT_TARGET),
//      emits {"vars":{"LINUX_HOST":"inactive","LINUX_TARGET":""},"link_configs":[]}
//      with 0 bytes on stderr, 0 subprocess spawns, and exits 0.
//   2. Cross-link mode: when eff_target (LINUX_TARGET or MBT_TARGET, normalizing
//      linux-arm64 -> linux-aarch64) is in {"linux-x86_64", "linux-aarch64"} and
//      (process.platform !== "linux" || LINUX_CROSS === "1" || cross-arch).
//      Skips pkg-config, builds/caches thin ELF shared-object stubs via `zig cc`
//      under _cache/elf-stubs/<eff_target>/, and emits ELF link flags.
//   3. Native host mode: queries pkg-config --libs on Linux or macOS Homebrew.

import crypto from "node:crypto";
import { execFile, execFileSync } from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { fileURLToPath } from "node:url";

const RUNTIME_PC = ["glib-2.0", "gobject-2.0", "gio-2.0"];
const RUNTIME_SONAMES = [
  "libglib-2.0.so.0",
  "libgobject-2.0.so.0",
  "libgio-2.0.so.0",
];
const HOMEBREW_PC = [
  "/opt/homebrew/lib/pkgconfig",
  "/opt/homebrew/share/pkgconfig",
  "/usr/local/lib/pkgconfig",
  "/usr/local/share/pkgconfig",
];

// Standard C / POSIX / dynamic-linker symbols provided by glibc/libdl/libpthread/libm.
const LIBC_SYMS = new Set([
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
]);

const GOBJECT_PREFIXES = [
  "g_object_", "g_value_", "g_type_", "g_closure_", "g_signal_",
  "g_param_", "g_cclosure_", "g_boxed_", "g_initially_", "g_enum_",
  "g_flags_", "g_binding_", "g_weak_ref_",
];

const GIO_PREFIXES = [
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
  "g_proxy_", "g_seekable_", "g_pollable_", "g_resource_",
  "g_resources_", "g_vfs_", "g_debug_controller_", "g_power_profile_",
  "g_memory_monitor_", "g_network_monitor_", "g_property_action_",
];

const C_DECL_SKIP_TOKS = new Set([
  "static", "typedef", "return", "if", "while", "for", "switch", "else",
]);

function log(msg) {
  process.stderr.write(`linux-prebuild: ${msg}\n`);
}

function logPkgConfigMiss(msg) {
  if (process.platform === "linux" || process.env.LINUX_PREBUILD_VERBOSE === "1") {
    log(msg);
  }
}

function emit(obj) {
  process.stdout.write(`${JSON.stringify(obj)}\n`);
}

function isExecutableFile(p) {
  try {
    const st = fs.statSync(p);
    if (!st.isFile()) return false;
    if (process.platform === "win32") return true;
    fs.accessSync(p, fs.constants.X_OK);
    return true;
  } catch {
    return false;
  }
}

function which(cmd) {
  const pathEnv = process.env.PATH || "";
  const sep = process.platform === "win32" ? ";" : ":";
  const exts = process.platform === "win32"
    ? (process.env.PATHEXT || ".EXE;.CMD;.BAT;.COM").split(";")
    : [""];
  for (const dir of pathEnv.split(sep)) {
    if (!dir) continue;
    for (const ext of exts) {
      const cand = path.join(dir, cmd + ext);
      if (isExecutableFile(cand)) return cand;
    }
  }
  return null;
}

function moduleName(modPath) {
  try {
    const txt = fs.readFileSync(modPath, "utf8");
    const m = txt.match(/^\s*name\s*=\s*"([^"]+)"/m);
    if (m) return m[1];
  } catch {
    // fallback below
  }
  return "opraying/linux";
}

function pkgConfigEnv() {
  const env = { ...process.env };
  if (process.platform === "darwin") {
    const extra = HOMEBREW_PC.filter((p) => {
      try {
        return fs.statSync(p).isDirectory();
      } catch {
        return false;
      }
    });
    const cur = env.PKG_CONFIG_PATH || "";
    const parts = [...extra];
    if (cur) parts.push(cur);
    env.PKG_CONFIG_PATH = parts.join(":");
  }
  return env;
}

const pkgCache = new Map();

function pkgConfigLibs(modules, env, hasPkgConfig) {
  const key = modules.join("\0");
  if (pkgCache.has(key)) return pkgCache.get(key);
  let flags = null;
  if (hasPkgConfig) {
    try {
      const out = execFileSync("pkg-config", ["--libs", ...modules], {
        env,
        stdio: ["ignore", "pipe", "ignore"],
        encoding: "utf8",
      });
      flags = out
        .trim()
        .split(/\s+/)
        .filter((t) => t && t !== "-Wl,--export-dynamic" && t !== "--export-dynamic" && t !== "-rdynamic")
        .join(" ");
    } catch {
      flags = null;
    }
  }
  pkgCache.set(key, flags);
  return flags;
}

function findZig() {
  const envZig = (process.env.ZIG || "").trim();
  if (envZig && isExecutableFile(envZig)) return envZig;
  const pathZig = which("zig");
  if (pathZig) return pathZig;
  try {
    const storeDirs = fs.readdirSync("/nix/store")
      .filter((name) => name.includes("zig"))
      .sort()
      .map((name) => path.join("/nix/store", name, "bin", "zig"))
      .filter(isExecutableFile);
    if (storeDirs.length > 0) return storeDirs[storeDirs.length - 1];
  } catch {
    // /nix/store absent
  }
  return null;
}

function extractCExternFuncs(cFiles) {
  const defined = new Set();
  const externs = new Set();
  const defRe = /^[^\n#;{}]*?\b([A-Za-z_][A-Za-z0-9_]*)\s*\([^;{}]*\)\s*\{/gm;
  const declRe = /^([A-Za-z_][A-Za-z0-9_ \t*]*?)\b([A-Za-z_][A-Za-z0-9_]*)\s*\([^;{}]*\)\s*;/gm;

  for (const filePath of cFiles) {
    let txt;
    try {
      txt = fs.readFileSync(filePath, "utf8");
    } catch {
      continue;
    }
    txt = txt.replace(/\/\*[\s\S]*?\*\//g, " ").replace(/\/\/[^\n]*/g, "");
    defRe.lastIndex = 0;
    let m;
    while ((m = defRe.exec(txt)) !== null) {
      defined.add(m[1]);
    }
    declRe.lastIndex = 0;
    while ((m = declRe.exec(txt)) !== null) {
      const prefix = m[1].trim();
      const sym = m[2];
      const firstTok = prefix ? prefix.split(/\s+/)[0] : "";
      if (C_DECL_SKIP_TOKS.has(firstTok)) continue;
      if (
        LIBC_SYMS.has(sym) ||
        sym.startsWith("linux_") ||
        sym.startsWith("mbt_") ||
        sym.startsWith("moonbit_")
      ) {
        continue;
      }
      externs.add(sym);
    }
  }
  for (const d of defined) {
    externs.delete(d);
  }
  return externs;
}

function routeSymbolToSoname(sym, pkgSoname) {
  if (sym.startsWith("cairo_gobject_")) return "libcairo-gobject.so.2";
  if (sym.startsWith("cairo_")) return "libcairo.so.2";
  if (GOBJECT_PREFIXES.some((p) => sym.startsWith(p))) return "libgobject-2.0.so.0";
  if (GIO_PREFIXES.some((p) => sym.startsWith(p))) return "libgio-2.0.so.0";
  if (sym.startsWith("g_") && !sym.startsWith("g_sk_")) return "libglib-2.0.so.0";
  return pkgSoname;
}

function collectStubSymbols(root, linkDocs) {
  const bySoname = new Map();
  for (const s of [...RUNTIME_SONAMES, "libcairo-gobject.so.2", "libstdc++.so.6", "libgcc_s.so.1"]) {
    bySoname.set(s, new Set());
  }

  const pkgDirs = [["LinuxRuntime", "libglib-2.0.so.0"]];
  for (const [pkg, doc] of linkDocs) {
    if (doc.soname && !doc.lazy_soname) {
      if (!bySoname.has(doc.soname)) bySoname.set(doc.soname, new Set());
      pkgDirs.push([pkg, doc.soname]);
    }
  }

  for (const [pkg, defaultSoname] of pkgDirs) {
    const pdir = path.join(root, pkg);
    let entries;
    try {
      entries = fs.readdirSync(pdir);
    } catch {
      continue;
    }
    const cFiles = entries
      .filter((name) => name.endsWith(".c"))
      .sort()
      .map((name) => path.join(pdir, name));
    for (const sym of extractCExternFuncs(cFiles)) {
      const targetSo = routeSymbolToSoname(sym, defaultSoname);
      if (!bySoname.has(targetSo)) bySoname.set(targetSo, new Set());
      bySoname.get(targetSo).add(sym);
    }
  }

  return bySoname;
}

function runExecFileWithInput(cmd, args, input) {
  return new Promise((resolve, reject) => {
    const child = execFile(cmd, args, { encoding: "buffer" }, (err, _stdout, stderr) => {
      if (err) {
        const msg = stderr ? stderr.toString("utf8").trim() : err.message;
        reject(new Error(`${cmd} failed: ${msg}`));
      } else {
        resolve();
      }
    });
    if (input !== null && child.stdin) {
      child.stdin.end(input);
    } else if (child.stdin) {
      child.stdin.end();
    }
  });
}

async function ensureStub(zig, zigTriple, stubDir, soname, syms) {
  const stubPath = path.join(stubDir, soname);
  const sigPath = `${stubPath}.sig`;
  const sortedSyms = [...syms].sort();
  const sigHash = crypto
    .createHash("sha256")
    .update(`${zigTriple}\n${soname}\n${sortedSyms.join("\n")}`, "utf8")
    .digest("hex");

  try {
    if (fs.statSync(stubPath).isFile() && fs.readFileSync(sigPath, "utf8").trim() === sigHash) {
      return;
    }
  } catch {
    // rebuild needed
  }

  let input = null;
  let srcArgs;
  if (sortedSyms.length > 0) {
    input = Buffer.from(sortedSyms.map((s) => `void ${s}(void) {}\n`).join(""), "utf8");
    srcArgs = ["-x", "c", "-"];
  } else {
    srcArgs = ["-x", "c", os.devNull];
  }

  const tmpPath = path.join(stubDir, `.tmp.${soname}.${process.pid}`);
  const cmdArgs = ["cc", "-shared", "-target", zigTriple, `-Wl,-soname,${soname}`, ...srcArgs, "-o", tmpPath];
  try {
    await runExecFileWithInput(zig, cmdArgs, input);
    fs.renameSync(tmpPath, stubPath);
    fs.writeFileSync(sigPath, `${sigHash}\n`, "utf8");
  } catch (err) {
    try {
      if (fs.existsSync(tmpPath)) fs.unlinkSync(tmpPath);
    } catch {
      // ignore cleanup error
    }
    throw err;
  }
}

function ensureSymlink(linkDir, linkName, targetName) {
  const linkPath = path.join(linkDir, linkName);
  try {
    fs.lstatSync(linkPath);
    return;
  } catch {
    // create below
  }
  try {
    fs.symlinkSync(targetName, linkPath);
  } catch (err) {
    if (err?.code !== "EEXIST") throw err;
  }
}

function loadLinkDocs(root) {
  const docs = [];
  const gen = path.join(root, "generated");
  let entries;
  try {
    entries = fs.readdirSync(gen).sort();
  } catch {
    return docs;
  }
  for (const entry of entries) {
    const linkPath = path.join(gen, entry, "link.json");
    try {
      if (!fs.statSync(linkPath).isFile()) continue;
      const doc = JSON.parse(fs.readFileSync(linkPath, "utf8"));
      docs.push([doc.package || entry, doc]);
    } catch {
      // skip missing/invalid link.json
    }
  }
  return docs;
}

async function runPool(items, limit, worker) {
  let nextIdx = 0;
  async function loop() {
    while (true) {
      const i = nextIdx++;
      if (i >= items.length) return;
      await worker(items[i]);
    }
  }
  const n = Math.min(limit, items.length);
  await Promise.all(Array.from({ length: n }, () => loop()));
}

async function runCrossMode(root, mod, effTarget, linkDocs) {
  const zig = findZig();
  if (!zig) {
    log(`zig not found (set ZIG or install zig); cannot build ELF stubs for ${effTarget}`);
    process.exit(1);
  }

  const zigArch = effTarget === "linux-aarch64" ? "aarch64" : "x86_64";
  const zigTriple = `${zigArch}-linux-gnu.2.28`;
  const stubDir = path.join(root, "_cache", "elf-stubs", effTarget);
  fs.mkdirSync(stubDir, { recursive: true });

  const bySoname = collectStubSymbols(root, linkDocs);
  const tasks = [...bySoname.entries()].sort((a, b) => a[0].localeCompare(b[0]));
  await runPool(tasks, 4, ([soname, syms]) => ensureStub(zig, zigTriple, stubDir, soname, syms));

  ensureSymlink(stubDir, "libstdc++.so", "libstdc++.so.6");
  ensureSymlink(stubDir, "libgcc_s.so", "libgcc_s.so.1");

  const forceNeeded = (process.env.LINUX_FORCE_NEEDED || "").trim() === "1";
  const wrapNeeded = (libArgs) =>
    forceNeeded ? `-Wl,--no-as-needed ${libArgs} -Wl,--as-needed` : `-Wl,--as-needed ${libArgs}`;

  const configs = [];
  if (fs.existsSync(path.join(root, "LinuxRuntime")) && fs.statSync(path.join(root, "LinuxRuntime")).isDirectory()) {
    const rtLibs = RUNTIME_SONAMES.map((s) => `-l:${s}`).join(" ");
    configs.push({
      package: `${mod}/LinuxRuntime`,
      link_flags: `-Wl,--gc-sections -Wl,--allow-shlib-undefined -L${stubDir} ${wrapNeeded(rtLibs)} -ldl -lpthread -lm`,
    });
  }

  for (const [pkg, doc] of linkDocs) {
    const soname = doc.soname;
    if (!soname || doc.lazy_soname) continue;
    const libs = [`-l:${soname}`];
    if (pkg === "Cairo") libs.push("-l:libcairo-gobject.so.2");
    configs.push({
      package: `${mod}/${pkg}`,
      link_flags: `-L${stubDir} -Wl,--allow-shlib-undefined ${wrapNeeded(libs.join(" "))}`,
    });
  }

  emit({
    vars: { LINUX_HOST: "linux", LINUX_TARGET: effTarget },
    link_configs: configs,
  });
}

async function main() {
  const mbtTarget = (process.env.MBT_TARGET || "").trim().toLowerCase();
  if (mbtTarget && !mbtTarget.startsWith("linux")) {
    emit({ vars: { LINUX_HOST: "inactive", LINUX_TARGET: "" }, link_configs: [] });
    return;
  }

  const backend = process.env.MOON_BACKEND || "native";
  if (backend !== "native" && backend !== "llvm") {
    emit({ vars: { LINUX_HOST: process.platform, LINUX_TARGET: "" }, link_configs: [] });
    return;
  }

  const rawTarget = (process.env.LINUX_TARGET || mbtTarget || "").trim().toLowerCase();
  let effTarget = "";
  if (rawTarget === "linux-arm64") {
    effTarget = "linux-aarch64";
  } else if (rawTarget === "linux-x86_64" || rawTarget === "linux-aarch64") {
    effTarget = rawTarget;
  }

  if (process.platform === "win32" && !effTarget) {
    emit({ vars: { LINUX_HOST: "inactive", LINUX_TARGET: "" }, link_configs: [] });
    return;
  }

  const arch = os.arch().toLowerCase();
  const hostTarget =
    arch === "arm64" || arch === "aarch64"
      ? "linux-aarch64"
      : arch === "x64" || arch === "x86_64" || arch === "amd64"
        ? "linux-x86_64"
        : "";

  const isCross = Boolean(
    effTarget &&
      (process.platform !== "linux" ||
        process.env.LINUX_CROSS === "1" ||
        (hostTarget && effTarget !== hostTarget)),
  );

  // Resolve module root from this script path so moon.work / path consumers
  // always locate generated/ and moon.mod accurately.
  const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
  const mod = moduleName(path.join(root, "moon.mod"));
  const linkDocs = loadLinkDocs(root);

  if (isCross) {
    await runCrossMode(root, mod, effTarget, linkDocs);
    return;
  }

  const env = pkgConfigEnv();
  const hasPkgConfig = Boolean(which("pkg-config"));
  const configs = [];

  function add(pkg, modules, extraFlags = null) {
    let flags = pkgConfigLibs(modules, env, hasPkgConfig);
    if (flags === null) {
      logPkgConfigMiss(`no pkg-config data for ${modules.join(", ")} (${process.platform}); emitting no link flags for ${pkg}`);
      return;
    }
    if (extraFlags) {
      flags = `${flags} ${extraFlags}`.trim();
    }
    if (flags) {
      configs.push({ package: `${mod}/${pkg}`, link_flags: flags });
    }
  }

  if (fs.existsSync(path.join(root, "LinuxRuntime")) && fs.statSync(path.join(root, "LinuxRuntime")).isDirectory()) {
    let gcFlag = null;
    if (process.platform.startsWith("linux")) {
      gcFlag = "-Wl,--gc-sections -Wl,--as-needed";
    } else if (process.platform === "darwin") {
      gcFlag = "-Wl,-dead_strip";
    }
    add("LinuxRuntime", RUNTIME_PC, gcFlag);
  }

  for (const [pkg, doc] of linkDocs) {
    const modules = doc.pkg_config || [];
    if (modules.length > 0) {
      add(pkg, modules);
    } else if (doc.lazy_soname && process.platform.startsWith("linux")) {
      configs.push({ package: `${mod}/${pkg}`, link_flags: "-ldl -lpthread" });
    }
  }

  emit({
    vars: { LINUX_HOST: process.platform, LINUX_TARGET: effTarget },
    link_configs: configs,
  });
}

main().catch((err) => {
  log(err?.stack || String(err));
  process.exit(1);
});
