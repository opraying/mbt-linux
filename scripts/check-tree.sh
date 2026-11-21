#!/usr/bin/env bash
# Verify repository tree invariants:
#   (a) Every */*.generated.{c,mbt} symlink resolves to an existing file under generated/.
#   (b) Every @Pkg. reference in hand-written *.mbt (excluding *.generated.mbt,
#       *_test.mbt, and *_wbtest.mbt) has a matching moon.pkg import.
#   (c) Every generated/*/link.json is valid JSON with expected fields.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

python3 - <<'PY'
import glob
import json
import os
import re
import sys

root = os.path.abspath(".")
generated_root = os.path.join(root, "generated")
errors = []

symlink_count = 0
for pattern in ("*/*.generated.c", "*/*.generated.mbt"):
    for path in sorted(glob.glob(pattern)):
        if not os.path.islink(path):
            continue
        symlink_count += 1
        real = os.path.realpath(path)
        if not os.path.isfile(real):
            errors.append(f"broken generated symlink: {path} -> {os.readlink(path)}")
            continue
        try:
            rel = os.path.relpath(real, generated_root)
        except ValueError:
            rel = ".."
        if rel.startswith("..") or os.path.isabs(rel):
            errors.append(f"generated symlink escapes generated/: {path} -> {real}")

def parse_moon_pkg_aliases(pkg_file):
    aliases = set()
    with open(pkg_file, "r", encoding="utf-8") as f:
        text = f.read()
    for m in re.finditer(r'import\s*\{(.*?)\}(\s*for\s*"[^"]+")?', text, re.S):
        if m.group(2):
            continue
        body = m.group(1)
        for line in body.splitlines():
            line = re.sub(r'//.*', '', line).strip()
            if not line:
                continue
            am = re.match(r'"([^"]+)"\s+as\s+@?([A-Za-z_][A-Za-z0-9_]*)', line)
            if am:
                aliases.add(am.group(2))
                continue
            pm = re.match(r'"([^"]+)"', line)
            if pm:
                pkg_path = pm.group(1)
                aliases.add(pkg_path.rsplit("/", 1)[-1])
    return aliases

def strip_comments_and_strings(src):
    out = []
    for line in src.splitlines():
        stripped = line.lstrip()
        if stripped.startswith("#|") or stripped.startswith("$|") or stripped.startswith("//"):
            continue
        res = []
        i = 0
        n = len(line)
        interp_stack = []
        in_string = False
        while i < n:
            c = line[i]
            if in_string:
                if c == '\\' and i + 1 < n:
                    if line[i + 1] == '{':
                        interp_stack.append(1)
                        in_string = False
                        res.append(' ')
                        i += 2
                        continue
                    i += 2
                    continue
                if c == '"':
                    in_string = False
                    res.append(' ')
                    i += 1
                    continue
                i += 1
                continue
            if c == '/' and i + 1 < n and line[i + 1] == '/':
                break
            if c == '"':
                in_string = True
                res.append(' ')
                i += 1
                continue
            if c == "'":
                i += 1
                while i < n:
                    if line[i] == '\\':
                        i += 2
                        continue
                    if line[i] == "'":
                        i += 1
                        break
                    i += 1
                res.append(' ')
                continue
            if interp_stack:
                if c == '{':
                    interp_stack[-1] += 1
                elif c == '}':
                    interp_stack[-1] -= 1
                    if interp_stack[-1] == 0:
                        interp_stack.pop()
                        in_string = True
                        res.append(' ')
                        i += 1
                        continue
            res.append(c)
            i += 1
        out.append("".join(res))
    return "\n".join(out)

pkg_files = sorted(glob.glob("*/moon.pkg") + glob.glob("examples/*/moon.pkg"))
checked_mbt = 0
for pkg_file in pkg_files:
    pkg_dir = os.path.dirname(pkg_file)
    aliases = parse_moon_pkg_aliases(pkg_file)
    for mbt in sorted(glob.glob(os.path.join(pkg_dir, "*.mbt"))):
        base = os.path.basename(mbt)
        if base.endswith(".generated.mbt") or base.endswith("_test.mbt") or base.endswith("_wbtest.mbt"):
            continue
        checked_mbt += 1
        with open(mbt, "r", encoding="utf-8") as f:
            cleaned = strip_comments_and_strings(f.read())
        refs = set(re.findall(r'(?<![A-Za-z0-9_])@([A-Za-z_][A-Za-z0-9_]*)\.', cleaned))
        for ref in sorted(refs):
            if ref not in aliases:
                errors.append(f"missing moon.pkg import for @{ref}. in {mbt} (imports: {sorted(aliases)})")

link_count = 0
for link_path in sorted(glob.glob("generated/*/link.json")):
    link_count += 1
    try:
        with open(link_path, "r", encoding="utf-8") as f:
            doc = json.load(f)
        if not isinstance(doc.get("package"), str) or not isinstance(doc.get("pkg_config"), list):
            errors.append(f"invalid link.json schema: {link_path}")
    except Exception as e:
        errors.append(f"bad JSON in {link_path}: {e}")

if errors:
    for e in errors:
        print(f"error: {e}", file=sys.stderr)
    sys.exit(1)

print(f"check-tree: ok ({symlink_count} generated symlinks, {link_count} link.json, {checked_mbt} hand-written .mbt files across {len(pkg_files)} packages)")
PY
