#!/usr/bin/env python3
"""tools/levels_wowhead.json: the level each consumable requires, from the
tooltips of Wowhead's WoW Forever database ("Requires Level 45"; 1 when the
tooltip names none).

WoWSims' "lvl" cannot say it: for an item that requires no level, it is the
item level (Rough Sharpening Stone: 5, Juju Power: 60).

Usage: python3 tools/fetch_levels.py <path to WoWSims' db.json> [--all]
Reads the consumables not in the file yet; --all reads every one again.
"""
import json, re, sys, time, urllib.request
from concurrent.futures import ThreadPoolExecutor

from gen_data import EXTRA, EXTRA_BUFFS, LEVELS_FILE, load_levels

URL = "https://nether.wowhead.com/forever/tooltip/item/%d"

def required(iid):
    for attempt in range(4):
        try:
            request = urllib.request.Request(URL % iid, headers={"User-Agent": "Mozilla/5.0"})
            with urllib.request.urlopen(request, timeout=30) as answer:
                tooltip = json.load(answer)["tooltip"]
            m = re.search(r"Requires Level (?:<!--\w+-->)?(\d+)", tooltip)
            return iid, int(m.group(1)) if m else 1
        except (OSError, ValueError, KeyError):
            time.sleep(1 + attempt)
    return iid, None

def main():
    db = json.load(open(sys.argv[1], encoding="utf-8"))
    ids = {c["id"] for c in db["consumables"]} | {e[0] for e in EXTRA + EXTRA_BUFFS}
    levels = {} if "--all" in sys.argv else load_levels()
    with ThreadPoolExecutor(6) as pool:
        for iid, level in pool.map(required, sorted(ids - set(levels))):
            if level: levels[iid] = level
            else: print("no tooltip read for item %d" % iid, file=sys.stderr)
    with open(LEVELS_FILE, "w", encoding="utf-8", newline="\n") as f:
        f.write("{\n" + ",\n".join('"%d": %d' % (i, levels[i]) for i in sorted(ids & set(levels))) + "\n}\n")

if __name__ == "__main__":
    main()
