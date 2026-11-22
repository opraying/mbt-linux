#!/usr/bin/env bash
# Floor gate (API_CONSISTENCY.md L12): every C symbol a package's generated C
# calls must exist at that package's `max_version` floor (translation-config).
# Pure text scan of metadata/gir/*.gir + */*.generated.c. The effective
# version of a symbol is the max of its own `version=` and its enclosing
# class / record / interface `version=`.
#   ./scripts/check-min-version.sh          # all packages with max_version
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

python3 - <<'PY'
import glob, os, re, sys
import xml.etree.ElementTree as ET

CORE = "{http://www.gtk.org/introspection/core/1.0}"
C = "{http://www.gtk.org/introspection/c/1.0}"
GLIB = "{http://www.gtk.org/introspection/glib/1.0}"

def ver(s):
    try:
        return tuple(int(x) for x in s.split("."))
    except Exception:
        return None

def cfg_value(text, key):
    m = re.search(r'^' + key + r'\s*=\s*"([^"]*)"', text, re.M)
    return m.group(1) if m else None

def symbols(gir):
    out = {}
    def walk(el, inherited):
        v = ver(el.get("version", "")) or ()
        eff = max(inherited, v)
        cid = el.get(C + "identifier")
        tag = el.tag.replace(CORE, "")
        if cid and tag in ("function", "method", "constructor"):
            out[cid] = eff
        gt = el.get(GLIB + "get-type")
        if gt and gt != "intern":
            out[gt] = eff
        for ch in el:
            walk(ch, eff)
    ns = ET.parse(gir).getroot().find(CORE + "namespace")
    # <namespace version="…"> is the API version (4.0, 6.0), not a symbol
    # version: start below it.
    if ns is not None:
        for ch in ns:
            walk(ch, ())
    return out

call = re.compile(r"\b([a-z][a-z0-9_]*)\s*\(")
bad, checked, pkgs = [], 0, 0
for cfgp in sorted(glob.glob("*/translation-config.toml")):
    pkg = os.path.dirname(cfgp)
    text = open(cfgp).read()
    gir, floor = cfg_value(text, "gir"), cfg_value(text, "max_version")
    srcs = glob.glob(os.path.join(pkg, "*.generated.c"))
    if not gir or not floor or not srcs or not os.path.exists(gir):
        continue
    fv = ver(floor)
    syms = symbols(gir)
    used = set()
    for s in srcs:
        used.update(call.findall(open(s).read()))
    pkgs += 1
    for name in sorted(used & syms.keys()):
        checked += 1
        if syms[name] > fv:
            bad.append("%s: %s needs %s > floor %s" % (pkg, name, ".".join(map(str, syms[name])), floor))
for b in bad:
    print("FLOOR " + b)
print("check-min-version: %d packages, %d symbols, %d above floor" % (pkgs, checked, len(bad)))
sys.exit(1 if bad else 0)
PY
