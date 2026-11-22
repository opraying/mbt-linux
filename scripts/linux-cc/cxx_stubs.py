#!/usr/bin/env python3
"""Link-time GNU C++ ABI stub synthesizer for macOS -> Linux zig cc cross-links.

Scans ELF .o/.a link inputs for unresolved GNU C++ ABI / unwind / __cpu_model
symbols. Pure C binaries (zero C++ ABI undefs) pass through untouched.
When GNU C++ ABI undefs exist, synthesizes and caches:
  - libstdc++.so.6 (with STT_TLS for __once_call*, weak STT_OBJECT for vtables/
    RTTI/typeinfo/VTT/locale::id/globals, and STT_FUNC for methods)
  - libgcc_s.so.1  (for _Unwind_* / __gcc_personality_v0)
  - cpu_model.o    (static shim for x86_64 __cpu_model / __cpu_indicator_init)
into a writable cache directory, replacing `-lstdc++` (unless LLVM libc++
std::__1 symbols are also present) so `ld.lld` records accurate DT_NEEDED
entries against the target Linux system's libstdc++.so.6 and libgcc_s.so.1.
"""
import hashlib
import json
import os
import re
import shlex
import struct
import subprocess
import sys

ELF_MAGIC = b"\x7fELF"
AR_MAGIC = b"!<arch>\n"

SHT_SYMTAB = 2
SHT_RELA = 4
SHT_REL = 9
SHT_DYNSYM = 11

STT_OBJECT = 1
STT_TLS = 6

# ELF relocation types that indicate TLS symbol access when st_type is STT_NOTYPE.
X86_64_TLS_RELOCS = {17, 18, 19, 20, 21, 22, 23, 34, 35}
AARCH64_TLS_RELOCS = set(range(513, 571))

EM_X86_64 = 62
EM_AARCH64 = 183

LIBC_CXX_RUNTIME = {
    "__cxa_atexit",
    "__cxa_finalize",
    "__cxa_thread_atexit_impl",
}

SKIP_SYSLIBS = {
    "c", "m", "dl", "pthread", "rt", "util", "resolv",
    "stdc++", "gcc_s", "gcc", "unwind", "c++", "c++abi",
}

KNOWN_TLS_SYMS = {
    "_ZSt15__once_callable",
    "_ZSt11__once_call",
    "__once_callable",
    "__once_call",
}

KNOWN_OBJECT_PREFIXES = (
    "_ZTV",
    "_ZTI",
    "_ZTS",
    "_ZTT",
    "_ZTC",
    "_ZGV",
)

KNOWN_OBJECT_EXACT = {
    "_ZSt7nothrow",
    "_ZSt4cerr",
    "_ZSt4cout",
    "_ZSt3cin",
    "_ZSt4clog",
    "_ZSt5wcerr",
    "_ZSt5wcout",
    "_ZSt4wcin",
    "_ZSt5wclog",
    "_ZSt8__ioinit",
    "_ZSt19piecewise_construct",
    "_ZSt15allocator_arg",
    "_ZSt7nullopt",
    "_ZSt8in_place",
}

VALID_C_IDENT = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*$")


def is_libcxx_sym(sym):
    return sym.startswith((
        "_ZNSt3__1",
        "_ZNKSt3__1",
        "_ZSt3__1",
        "_ZTINSt3__1",
        "_ZTVNSt3__1",
    ))


def is_cxx_object_sym(sym):
    if sym.startswith(KNOWN_OBJECT_PREFIXES) or sym in KNOWN_OBJECT_EXACT:
        return True
    if sym.endswith(("2idE", "9is_steadyE", "11is_steadyE")):
        return True
    return False


def is_libstdcxx_sym(sym, keep_libcxx):
    if sym in LIBC_CXX_RUNTIME:
        return False
    if keep_libcxx and is_libcxx_sym(sym):
        return False
    if sym.startswith("_Z"):
        return True
    if sym.startswith(("__cxa_", "__gxx_")):
        return True
    if sym in ("__dynamic_cast", "__once_proxy"):
        return True
    return False


def is_libgcc_sym(sym):
    return sym.startswith("_Unwind_") or sym == "__gcc_personality_v0"


def parse_elf64_le(body, defined, undef, shared=False):
    if len(body) < 64 or body[:4] != ELF_MAGIC:
        return
    if body[4] != 2 or body[5] != 1:  # ELFCLASS64, ELFDATA2LSB
        return
    e_machine = struct.unpack_from("<H", body, 18)[0]
    e_shoff = struct.unpack_from("<Q", body, 40)[0]
    e_shentsize, e_shnum, _ = struct.unpack_from("<HHH", body, 58)
    if e_shoff == 0 or e_shnum == 0 or e_shentsize < 64:
        return
    if e_shoff + e_shnum * e_shentsize > len(body):
        return

    shdrs = [
        struct.unpack_from("<IIQQQQIIQQ", body, e_shoff + i * e_shentsize)
        for i in range(e_shnum)
    ]

    target_sym_types = (SHT_DYNSYM,) if shared else (SHT_SYMTAB,)
    tls_relocs = (
        X86_64_TLS_RELOCS if e_machine == EM_X86_64
        else AARCH64_TLS_RELOCS if e_machine == EM_AARCH64
        else ()
    )

    symtab_cache = {}
    for idx, sh in enumerate(shdrs):
        _, sh_type, _, _, sh_offset, sh_size, sh_link, _, _, sh_entsize = sh
        if sh_type not in target_sym_types or sh_entsize < 24:
            continue
        if sh_link >= len(shdrs):
            continue
        str_sh = shdrs[sh_link]
        strtab = body[str_sh[4]:str_sh[4] + str_sh[5]]
        sym_names = []
        for off in range(0, sh_size, sh_entsize):
            if sh_offset + off + 24 > len(body):
                break
            st_name, st_info, _, st_shndx, _, _ = struct.unpack_from(
                "<IBBHQQ", body, sh_offset + off
            )
            if st_name == 0 or st_name >= len(strtab):
                sym_names.append("")
                continue
            end = strtab.find(b"\x00", st_name)
            if end < 0:
                end = len(strtab)
            sname = strtab[st_name:end].decode("utf-8", "replace")
            sym_names.append(sname)
            bind = st_info >> 4
            stype = st_info & 0xF
            if st_shndx != 0:
                if bind != 0:
                    defined.add(sname)
            elif not shared and sname:
                prev = undef.get(sname, 0)
                if stype == STT_TLS or prev == STT_TLS:
                    undef[sname] = STT_TLS
                elif stype == STT_OBJECT or prev == STT_OBJECT:
                    undef[sname] = STT_OBJECT
                elif sname not in undef:
                    undef[sname] = stype
        symtab_cache[idx] = sym_names

    if shared or not tls_relocs:
        return

    for sh in shdrs:
        _, sh_type, _, _, sh_offset, sh_size, sh_link, _, _, sh_entsize = sh
        if sh_type not in (SHT_RELA, SHT_REL):
            continue
        sym_names = symtab_cache.get(sh_link)
        if not sym_names:
            continue
        step = 24 if sh_type == SHT_RELA else 16
        if sh_entsize >= step:
            step = sh_entsize
        for off in range(0, sh_size, step):
            if sh_offset + off + 16 > len(body):
                break
            _, r_info = struct.unpack_from("<QQ", body, sh_offset + off)
            r_type = r_info & 0xFFFFFFFF
            if r_type not in tls_relocs:
                continue
            sym_idx = r_info >> 32
            if 0 < sym_idx < len(sym_names):
                sname = sym_names[sym_idx]
                if sname and sname in undef:
                    undef[sname] = STT_TLS


def scan_archive_uncached(path):
    defined = set()
    undef = {}
    with open(path, "rb") as f:
        data = f.read()
    if not data.startswith(AR_MAGIC):
        return defined, undef
    pos = len(AR_MAGIC)
    n = len(data)
    while pos + 60 <= n:
        if pos % 2:
            pos += 1
        if pos + 60 > n:
            break
        hdr = data[pos:pos + 60]
        pos += 60
        name_raw = hdr[:16].decode("latin1").rstrip()
        try:
            size = int(hdr[48:58].decode("latin1").strip())
        except ValueError:
            break
        body = data[pos:pos + size]
        pos += size
        if name_raw in ("/", "//", "/SYM64/"):
            continue
        if body[:4] == ELF_MAGIC:
            parse_elf64_le(body, defined, undef, shared=False)
    return defined, undef


def scan_archive(path, scans_dir):
    try:
        st = os.stat(path)
    except OSError:
        return set(), {}
    real = os.path.realpath(path)
    key = "%s\n%d\n%d" % (real, st.st_size, st.st_mtime_ns)
    digest = hashlib.sha256(key.encode("utf-8")).hexdigest()
    cache_path = os.path.join(scans_dir, digest + ".json")
    try:
        with open(cache_path, "r", encoding="utf-8") as f:
            doc = json.load(f)
        return set(doc["defined"]), doc["undef"]
    except (OSError, ValueError, KeyError, TypeError):
        pass

    defined, undef = scan_archive_uncached(real)
    # Only cache non-trivial archives (e.g. > 64 KiB) to avoid cache clutter for tiny files.
    if st.st_size >= 65536:
        try:
            os.makedirs(scans_dir, exist_ok=True)
            tmp = "%s.tmp.%d" % (cache_path, os.getpid())
            with open(tmp, "w", encoding="utf-8") as f:
                json.dump({"defined": sorted(defined), "undef": undef}, f)
            os.replace(tmp, cache_path)
        except OSError:
            pass
    return defined, undef


def scan_file(path, scans_dir, defined, undef):
    if not os.path.isfile(path):
        return
    try:
        with open(path, "rb") as f:
            head = f.read(8)
    except OSError:
        return
    if head == AR_MAGIC:
        d, u = scan_archive(path, scans_dir)
        defined.update(d)
        for s, stype in u.items():
            prev = undef.get(s, 0)
            if stype == STT_TLS or prev == STT_TLS:
                undef[s] = STT_TLS
            elif stype == STT_OBJECT or prev == STT_OBJECT:
                undef[s] = STT_OBJECT
            elif s not in undef:
                undef[s] = stype
    elif head[:4] == ELF_MAGIC:
        try:
            with open(path, "rb") as f:
                body = f.read()
        except OSError:
            return
        e_type = struct.unpack_from("<H", body, 16)[0] if len(body) >= 18 else 0
        parse_elf64_le(body, defined, undef, shared=(e_type == 3))


def expand_rsp_tokens(args, depth=0):
    out = []
    for arg in args:
        if arg.startswith("@") and len(arg) > 1 and depth < 8:
            rpath = arg[1:]
            if os.path.isfile(rpath):
                try:
                    with open(rpath, "r", encoding="utf-8") as f:
                        tokens = shlex.split(f.read(), posix=True)
                    out.extend(expand_rsp_tokens(tokens, depth + 1))
                    continue
                except (OSError, ValueError):
                    pass
        out.append(arg)
    return out


def is_empty_cxx_stub_path(path):
    base = os.path.basename(path)
    if base in ("libstdc++.so", "libstdc++.so.6", "libgcc_s.so", "libgcc_s.so.1"):
        norm = path.replace("\\", "/")
        if "/_cache/elf-stubs/" in norm:
            return True
    return False


def collect_inputs(tokens):
    lib_dirs = []
    inputs = []
    i = 0
    while i < len(tokens):
        arg = tokens[i]
        if arg == "-L" and i + 1 < len(tokens):
            lib_dirs.append(tokens[i + 1])
            i += 2
            continue
        if arg.startswith("-L") and len(arg) > 2:
            lib_dirs.append(arg[2:])
            i += 1
            continue
        if arg in ("-o", "-soname", "-rpath", "-dynamic-linker", "-m", "-z", "-u"):
            i += 2
            continue
        if arg.startswith("-Wl,"):
            for part in arg[4:].split(","):
                if part.startswith("-L") and len(part) > 2:
                    lib_dirs.append(part[2:])
                elif part.startswith("/") or part.endswith((".o", ".lo", ".a", ".so")):
                    inputs.append(("path", part))
                elif part.startswith("-l:"):
                    inputs.append(("lcolon", part[3:]))
                elif part.startswith("-l") and len(part) > 2:
                    inputs.append(("lname", part[2:]))
            i += 1
            continue
        if arg == "-l" and i + 1 < len(tokens):
            inputs.append(("lname", tokens[i + 1]))
            i += 2
            continue
        if arg.startswith("-l:"):
            inputs.append(("lcolon", arg[3:]))
            i += 1
            continue
        if arg.startswith("-l") and len(arg) > 2:
            inputs.append(("lname", arg[2:]))
            i += 1
            continue
        if not arg.startswith("-"):
            inputs.append(("path", arg))
        i += 1

    resolved = []
    seen = set()

    def add_path(p):
        if is_empty_cxx_stub_path(p):
            return
        rp = os.path.realpath(p)
        if rp not in seen and os.path.isfile(rp):
            seen.add(rp)
            resolved.append(rp)

    for kind, val in inputs:
        if kind == "path":
            add_path(val)
        elif kind == "lcolon":
            for d in lib_dirs:
                cand = os.path.join(d, val)
                if os.path.isfile(cand):
                    add_path(cand)
                    break
        elif kind == "lname":
            if val in SKIP_SYSLIBS:
                continue
            for d in lib_dirs:
                cand_so = os.path.join(d, "lib%s.so" % val)
                cand_a = os.path.join(d, "lib%s.a" % val)
                if os.path.isfile(cand_so):
                    add_path(cand_so)
                    break
                if os.path.isfile(cand_a):
                    add_path(cand_a)
                    break
    return resolved


def compile_cached(zig, cmd_prefix, c_src, out_path, sig_key):
    sig_path = out_path + ".sig"
    sig_hash = hashlib.sha256((sig_key + "\n" + c_src).encode("utf-8")).hexdigest()
    if os.path.isfile(out_path):
        try:
            with open(sig_path, "r", encoding="utf-8") as f:
                if f.read().strip() == sig_hash:
                    return
        except OSError:
            pass
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    tmp_path = "%s.tmp.%d" % (out_path, os.getpid())
    cmd = [zig] + cmd_prefix + ["-x", "c", "-", "-o", tmp_path]
    try:
        subprocess.run(
            cmd,
            input=c_src.encode("utf-8"),
            stdout=subprocess.DEVNULL,
            stderr=subprocess.PIPE,
            check=True,
        )
        os.replace(tmp_path, out_path)
        with open(sig_path, "w", encoding="utf-8") as f:
            f.write(sig_hash + "\n")
    except subprocess.CalledProcessError as e:
        sys.stderr.write(e.stderr.decode("utf-8", "replace"))
        raise
    finally:
        if os.path.exists(tmp_path):
            try:
                os.unlink(tmp_path)
            except OSError:
                pass


def build_libstdcxx_src(syms):
    lines = []
    for sym, stype in sorted(syms.items()):
        if not VALID_C_IDENT.match(sym):
            continue
        if stype == STT_TLS or sym in KNOWN_TLS_SYMS:
            lines.append("__thread void *%s = 0;" % sym)
        elif stype == STT_OBJECT or is_cxx_object_sym(sym):
            lines.append("__attribute__((weak)) void *%s[64] = {0};" % sym)
        else:
            lines.append("void %s(void) {}" % sym)
    return "\n".join(lines) + ("\n" if lines else "")


def build_libgcc_src(syms):
    lines = []
    for sym in sorted(syms):
        if VALID_C_IDENT.match(sym):
            lines.append("void %s(void) {}" % sym)
    return "\n".join(lines) + ("\n" if lines else "")


def build_cpu_model_src(syms):
    if not syms:
        return ""
    return """\
/* GCC/libgcc x86_64 __processor_model ABI + runtime CPUID/XGETBV initializer.
 * Note: callers using __builtin_cpu_supports(...) only reference __cpu_model
 * and rely on __cpu_indicator_init running via .init_array.101 before main().
 */
struct __processor_model {
  unsigned int __cpu_vendor;
  unsigned int __cpu_type;
  unsigned int __cpu_subtype;
  unsigned int __cpu_features[1];
  unsigned int __cpu_pad[12];
};

__attribute__((weak, aligned(64)))
struct __processor_model __cpu_model = {0, 0, 0, {0}, {0}};

__attribute__((weak, aligned(64)))
unsigned int __cpu_features2[4] = {0, 0, 0, 0};

static int __cpu_indicator_inited = 0;

static inline void __mbt_cpuid(unsigned int leaf, unsigned int subleaf,
                               unsigned int *eax, unsigned int *ebx,
                               unsigned int *ecx, unsigned int *edx) {
  __asm__ volatile("cpuid"
                   : "=a"(*eax), "=b"(*ebx), "=c"(*ecx), "=d"(*edx)
                   : "a"(leaf), "c"(subleaf));
}

static inline unsigned long long __mbt_xgetbv0(void) {
  unsigned int eax, edx;
  __asm__ volatile("xgetbv" : "=a"(eax), "=d"(edx) : "c"(0));
  return ((unsigned long long)edx << 32) | eax;
}

__attribute__((weak, constructor(101), used))
int __cpu_indicator_init(void) {
  if (__atomic_load_n(&__cpu_indicator_inited, __ATOMIC_ACQUIRE) != 0) {
    return 0;
  }

  unsigned int max_leaf = 0, ebx0 = 0, ecx0 = 0, edx0 = 0;
  __mbt_cpuid(0, 0, &max_leaf, &ebx0, &ecx0, &edx0);

  unsigned int vendor = 3u; /* VENDOR_OTHER */
  if (ebx0 == 0x756e6547u && edx0 == 0x49656e69u && ecx0 == 0x6c65746eu) {
    vendor = 1u; /* VENDOR_INTEL: GenuineIntel */
  } else if (ebx0 == 0x68747541u && edx0 == 0x69746e65u && ecx0 == 0x444d4163u) {
    vendor = 2u; /* VENDOR_AMD: AuthenticAMD */
  }

  unsigned int features = 0u;
  unsigned int features2_0 = 0u;
  int has_osxsave_avx = 0;
  int has_osxsave_avx512 = 0;

  if (max_leaf >= 1u) {
    unsigned int eax1 = 0, ebx1 = 0, ecx1 = 0, edx1 = 0;
    __mbt_cpuid(1u, 0u, &eax1, &ebx1, &ecx1, &edx1);

    /* GCC/Clang enum processor_features bits in __cpu_features[0] */
    if (edx1 & (1u << 15)) features |= (1u << 0);   /* FEATURE_CMOV */
    if (edx1 & (1u << 23)) features |= (1u << 1);   /* FEATURE_MMX */
    if (ecx1 & (1u << 23)) features |= (1u << 2);   /* FEATURE_POPCNT */
    if (edx1 & (1u << 25)) features |= (1u << 3);   /* FEATURE_SSE */
    if (edx1 & (1u << 26)) features |= (1u << 4);   /* FEATURE_SSE2 */
    if (ecx1 & (1u << 0))  features |= (1u << 5);   /* FEATURE_SSE3 */
    if (ecx1 & (1u << 9))  features |= (1u << 6);   /* FEATURE_SSSE3 */
    if (ecx1 & (1u << 19)) features |= (1u << 7);   /* FEATURE_SSE4_1 */
    if (ecx1 & (1u << 20)) features |= (1u << 8);   /* FEATURE_SSE4_2 */
    if (ecx1 & (1u << 25)) features |= (1u << 18);  /* FEATURE_AES */
    if (ecx1 & (1u << 1))  features |= (1u << 19);  /* FEATURE_PCLMUL */
    if (ecx1 & (1u << 22)) features2_0 |= (1u << 26); /* FEATURE_MOVBE */

    /* Check OSXSAVE (CPUID.1:ECX[27]) + AVX (CPUID.1:ECX[28]) + XCR0[2:1] */
    if ((ecx1 & (1u << 27)) && (ecx1 & (1u << 28))) {
      unsigned long long xcr0 = __mbt_xgetbv0();
      if ((xcr0 & 0x6ull) == 0x6ull) {
        has_osxsave_avx = 1;
        features |= (1u << 9); /* FEATURE_AVX */
        if (ecx1 & (1u << 12)) features |= (1u << 14); /* FEATURE_FMA */
        if (ecx1 & (1u << 29)) features2_0 |= (1u << 17); /* FEATURE_F16C */
        if ((xcr0 & 0xe6ull) == 0xe6ull) {
          has_osxsave_avx512 = 1;
        }
      }
    }
  }

  if (max_leaf >= 7u) {
    unsigned int eax7 = 0, ebx7 = 0, ecx7 = 0, edx7 = 0;
    __mbt_cpuid(7u, 0u, &eax7, &ebx7, &ecx7, &edx7);
    if (ebx7 & (1u << 3)) features |= (1u << 16); /* FEATURE_BMI */
    if (ebx7 & (1u << 8)) features |= (1u << 17); /* FEATURE_BMI2 */
    if (has_osxsave_avx) {
      if (ebx7 & (1u << 5)) features |= (1u << 10); /* FEATURE_AVX2 */
    }
    if (has_osxsave_avx512) {
      if (ebx7 & (1u << 16)) features |= (1u << 15); /* FEATURE_AVX512F */
      if (ebx7 & (1u << 31)) features |= (1u << 20); /* FEATURE_AVX512VL */
      if (ebx7 & (1u << 30)) features |= (1u << 21); /* FEATURE_AVX512BW */
      if (ebx7 & (1u << 17)) features |= (1u << 22); /* FEATURE_AVX512DQ */
      if (ebx7 & (1u << 28)) features |= (1u << 23); /* FEATURE_AVX512CD */
    }
  }

  unsigned int max_ext = 0, ebx_e = 0, ecx_e = 0, edx_e = 0;
  __mbt_cpuid(0x80000000u, 0u, &max_ext, &ebx_e, &ecx_e, &edx_e);
  if (max_ext >= 0x80000001u) {
    unsigned int eax_e1 = 0, ebx_e1 = 0, ecx_e1 = 0, edx_e1 = 0;
    __mbt_cpuid(0x80000001u, 0u, &eax_e1, &ebx_e1, &ecx_e1, &edx_e1);
    if (ecx_e1 & (1u << 5))  features2_0 |= (1u << 25); /* FEATURE_LZCNT */
    if (ecx_e1 & (1u << 6))  features |= (1u << 11);    /* FEATURE_SSE4_A */
    if (has_osxsave_avx) {
      if (ecx_e1 & (1u << 16)) features |= (1u << 12);  /* FEATURE_FMA4 */
      if (ecx_e1 & (1u << 11)) features |= (1u << 13);  /* FEATURE_XOP */
    }
  }

  __cpu_model.__cpu_vendor = vendor;
  __cpu_model.__cpu_type = 0u;
  __cpu_model.__cpu_subtype = 0u;
  __atomic_store_n(&__cpu_model.__cpu_features[0], features, __ATOMIC_RELEASE);
  __atomic_store_n(&__cpu_features2[0], features2_0, __ATOMIC_RELEASE);
  __atomic_store_n(&__cpu_indicator_inited, 1, __ATOMIC_RELEASE);
  return 0;
}
"""


def strip_lstdcxx_from_args(args, triple_cache):
    out = []
    for arg in args:
        if arg in ("-lstdc++", "-l:libstdc++.so.6", "-l:libstdc++.so", "-l:libgcc_s.so.1", "-l:libgcc_s.so"):
            continue
        if is_empty_cxx_stub_path(arg):
            continue
        if arg.startswith("@") and len(arg) > 1 and os.path.isfile(arg[1:]):
            try:
                with open(arg[1:], "r", encoding="utf-8") as f:
                    raw = f.read()
                toks = shlex.split(raw, posix=True)
                if any(t in ("-lstdc++", "-l:libstdc++.so.6", "-l:libstdc++.so") or is_empty_cxx_stub_path(t) for t in toks):
                    filtered = strip_lstdcxx_from_args(toks, triple_cache)
                    digest = hashlib.sha256("\0".join(filtered).encode("utf-8")).hexdigest()[:16]
                    rsp_out = os.path.join(triple_cache, "rsp-%s.txt" % digest)
                    os.makedirs(triple_cache, exist_ok=True)
                    with open(rsp_out, "w", encoding="utf-8") as wf:
                        wf.write("\n".join(shlex.quote(t) for t in filtered) + "\n")
                    out.append("@" + rsp_out)
                    continue
            except (OSError, ValueError):
                pass
        out.append(arg)
    return out


def emit_nul(args):
    sys.stdout.buffer.write(b"\0".join(a.encode("utf-8") for a in args) + b"\0")


def main():
    argv = sys.argv[1:]
    if "--" not in argv:
        sys.exit(2)
    sep = argv.index("--")
    meta = argv[:sep]
    orig_args = argv[sep + 1:]

    zig = None
    triple = None
    i = 0
    while i < len(meta):
        if meta[i] == "--zig" and i + 1 < len(meta):
            zig = meta[i + 1]
            i += 2
        elif meta[i] == "--triple" and i + 1 < len(meta):
            triple = meta[i + 1]
            i += 2
        else:
            sys.exit(2)
    if not zig or not triple:
        sys.exit(2)

    cache_root = os.environ.get("LINUX_CC_CACHE_DIR", "").strip()
    if not cache_root:
        xdg = os.environ.get("XDG_CACHE_HOME", "").strip()
        base = xdg if xdg else os.path.join(os.path.expanduser("~"), ".cache")
        cache_root = os.path.join(base, "mbt-linux", "cxx-stubs")
    triple_cache = os.path.join(cache_root, triple)
    scans_dir = os.path.join(cache_root, "scans")

    tokens = expand_rsp_tokens(orig_args)
    input_files = collect_inputs(tokens)
    if not input_files:
        emit_nul(orig_args)
        return

    defined = set()
    undef = {}
    for p in input_files:
        scan_file(p, scans_dir, defined, undef)

    external = {s: t for s, t in undef.items() if s not in defined}
    has_libcxx = any(is_libcxx_sym(s) for s in external)

    cpu_syms = set()
    if triple.startswith("x86_64-"):
        cpu_syms = {
            s for s in ("__cpu_model", "__cpu_indicator_init", "__cpu_features2")
            if s in external
        }

    libgcc_syms = set()
    if not has_libcxx:
        libgcc_syms = {s for s in external if is_libgcc_sym(s)}

    libstdcxx_syms = {
        s: t for s, t in external.items() if is_libstdcxx_sym(s, has_libcxx)
    }

    if not cpu_syms and not libgcc_syms and not libstdcxx_syms:
        emit_nul(orig_args)
        return

    extra_inputs = []

    if cpu_syms:
        cpu_o = os.path.join(triple_cache, "cpu_model.o")
        cpu_src = build_cpu_model_src(cpu_syms)
        compile_cached(zig, ["cc", "-c", "-O2", "-target", triple], cpu_src, cpu_o, triple + "\ncpu")
        extra_inputs.append(cpu_o)

    if libstdcxx_syms:
        stdcxx_so = os.path.join(triple_cache, "libstdc++.so.6")
        stdcxx_src = build_libstdcxx_src(libstdcxx_syms)
        compile_cached(
            zig,
            ["cc", "-shared", "-target", triple, "-Wl,-soname,libstdc++.so.6"],
            stdcxx_src,
            stdcxx_so,
            triple + "\nlibstdc++.so.6",
        )
        extra_inputs.append(stdcxx_so)

    if libgcc_syms:
        gcc_so = os.path.join(triple_cache, "libgcc_s.so.1")
        gcc_src = build_libgcc_src(libgcc_syms)
        compile_cached(
            zig,
            ["cc", "-shared", "-target", triple, "-Wl,-soname,libgcc_s.so.1"],
            gcc_src,
            gcc_so,
            triple + "\nlibgcc_s.so.1",
        )
        extra_inputs.append(gcc_so)

    if not has_libcxx:
        rewritten = strip_lstdcxx_from_args(orig_args, triple_cache)
    else:
        rewritten = list(orig_args)

    rewritten.extend(extra_inputs)
    emit_nul(rewritten)


if __name__ == "__main__":
    main()
