#!/usr/bin/env python3
"""Brings the addon's data up to date with WoWSims Forever, the source of its
consumables, presets and stacking rules (a project updated often).

Usage: python3 tools/update_wowsims.py [checkout dir]   (default: ../.wowsims-forever)

1. Clones or updates a sparse checkout of https://github.com/wowsims/forever
   (the database, the UI presets, the consumable rulings and evidence).
2. Reads the required level of the new consumables (Wowhead Forever), then
   regenerates Data.lua and WowSimsPresets.lua.
3. Reports what changed: consumables added, removed or regrouped, presets,
   and the rulings and evidence about consumables changed since the last
   update (tools/WOWSIMS_VERSION keeps its commit).
4. Runs the tests (the WoWSims coverage and the stacking examples among them).
"""
import json, os, re, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REPO = "https://github.com/wowsims/forever.git"
PATHS = ["/assets/database/", "/ui/specs/", "/ui/features/settings/model/", "/docs/rulings/", "/docs/evidence/",
         "/docs/consumables.md"]
VERSION_FILE = os.path.join(ROOT, "tools", "WOWSIMS_VERSION")

def run(args, cwd=None, out=False):
    if out:
        return subprocess.run(args, cwd=cwd, check=True, capture_output=True, text=True).stdout
    subprocess.run(args, cwd=cwd, check=True)

def checkout(path):
    if not os.path.isdir(os.path.join(path, ".git")):
        run(["git", "clone", "--depth", "200", "--filter=blob:none", "--sparse", "-q", REPO, path])
    run(["git", "sparse-checkout", "set", "--no-cone"] + PATHS, cwd=path)
    run(["git", "pull", "-q", "--ff-only"], cwd=path)
    return run(["git", "rev-parse", "HEAD"], cwd=path, out=True).strip()

def items(path):
    out = {}
    for line in open(path, encoding="utf-8"):
        m = re.search(r"id=(\d+), k=\"(\w+)\", n=\"([^\"]*)\"", line)
        if m:
            g = re.search(r"g=\"([^\"]*)\"", line)
            s = re.search(r" s=\"([^\"]*)\"", line)
            out[int(m.group(1))] = (m.group(3), m.group(2), g and g.group(1), s and s.group(1))
    return out

def main():
    cache = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(ROOT), ".wowsims-forever")
    head = checkout(cache)
    before = items(os.path.join(ROOT, "Data.lua"))
    presets_before = open(os.path.join(ROOT, "WowSimsPresets.lua"), encoding="utf-8").read()

    run([sys.executable, os.path.join(ROOT, "tools", "fetch_levels.py"),
         os.path.join(cache, "assets", "database", "db.json")])
    data = run([sys.executable, os.path.join(ROOT, "tools", "gen_data.py"),
                os.path.join(cache, "assets", "database", "db.json")], out=True)
    presets = run([sys.executable, os.path.join(ROOT, "tools", "gen_presets.py"), cache], out=True)
    open(os.path.join(ROOT, "Data.lua"), "w", encoding="utf-8", newline="\n").write(data)
    open(os.path.join(ROOT, "WowSimsPresets.lua"), "w", encoding="utf-8", newline="\n").write(presets)

    after = items(os.path.join(ROOT, "Data.lua"))
    print("WoWSims Forever at", head[:10])
    for i in sorted(set(after) - set(before)): print("  added    %6d %s" % (i, after[i][0]))
    for i in sorted(set(before) - set(after)): print("  removed  %6d %s" % (i, before[i][0]))
    for i in sorted(set(before) & set(after)):
        a, b = before[i], after[i]
        if a[2] != b[2]: print("  group    %6d %s: %s -> %s" % (i, b[0], a[2], b[2]))
        if a[3] != b[3]: print("  stats    %6d %s: %s -> %s" % (i, b[0], a[3], b[3]))
    print("  presets: %s" % ("changed" if presets != presets_before else "unchanged"))

    last = open(VERSION_FILE).read().strip() if os.path.exists(VERSION_FILE) else None
    if last and last != head:
        try:
            changed = run(["git", "diff", "--name-only", last, head, "--", "docs/rulings", "docs/evidence",
                           "docs/consumables.md"], cwd=cache, out=True).split()
        except subprocess.CalledProcessError:
            changed = ["(the last update's commit is too old for this checkout: read docs/rulings)"]
        consumable = [f for f in changed if re.search(r"elixir|scroll|consum|flask|food|potion|stack|juju", f, re.I)]
        print("  rulings and evidence about consumables changed since the last update:")
        for f in consumable or ["  (none)"]: print("    " + f)
    open(VERSION_FILE, "w").write(head + "\n")

    sys.exit(subprocess.run([sys.executable, os.path.join(ROOT, "tests", "run.py")]).returncode)

if __name__ == "__main__":
    main()
