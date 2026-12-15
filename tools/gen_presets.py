#!/usr/bin/env python3
"""Generates WowSimsPresets.lua: the consumables WoWSims Forever sets up for each
spec and build, offered as starting points when creating a preset.

Usage: python3 tools/gen_presets.py <wowsims/forever checkout> > WowSimsPresets.lua

Reads the three formats the simulator keeps them in:
  ui/specs/<class>/<spec>/presets.ts      ConsumesSpec.create({ ... })
  ui/specs/<class>/<spec>/**/*.siml       "consumables:" block, snake_case names
  ui/specs/<class>/<spec>/builds/*.json   player.consumables
The item ids come from ui/features/settings/model/consumables_auto_gen.ts and
assets/database/db.json. Lists of every available potion or conjured item
(potions, conjured_items) are not picks and are skipped.
"""
import glob, json, os, re, sys

CLASSES = {"warrior": 1, "paladin": 2, "hunter": 3, "rogue": 4, "priest": 5, "shaman": 7,
           "mage": 8, "warlock": 9, "druid": 11}
SPEC_LABELS = {"feralbear": "Feral bear", "feralcat": "Feral cat", "dps": "DPS", "healer": "Healer",
               "restoration": "Restoration", "protection": "Protection", "retribution": "Retribution",
               "holy": "Holy", "balance": "Balance", "elemental": "Elemental", "enhancement": "Enhancement"}
BUILD_LABELS = {"bm": "Beast Mastery", "mm": "Marksmanship", "sv": "Survival", "sv_melee": "Survival melee",
                "sv_weave": "Survival weave", "aff_wrack": "Affliction", "demo_fire_brand": "Demonology fire",
                "demo_shadow_brand": "Demonology shadow", "destro": "Destruction", "sm_ruin": "SM/Ruin",
                "holy_shock": "Holy Shock", "unsealed_wrath": "Unsealed Wrath", "disc_testing": "Discipline",
                "holy_testing": "Holy", "default": "Default"}
# field -> weapon slot (None: not a weapon)
FIELDS = {"flask": None, "food": None, "conjured": None, "explosive": None, "mh_imbue": "mh", "oh_imbue": "oh",
          "mh_weapon_imbue": "mh", "oh_weapon_imbue": "oh", "extra": None, "elixir": None,
          "resource_pot": None, "defensive_pot": None, "offensive_pot": None}
SKIP = {"potions", "conjured_items", "swap_mh_imbue", "swap_oh_imbue", "swap_mh_weapon_imbue", "swap_oh_weapon_imbue"}

def snake(camel):
    s = re.sub(r"Ids?$", "", camel)
    return re.sub(r"(?<!^)(?=[A-Z])", "_", s).lower()

def slug(name):
    return re.sub(r"_+", "_", re.sub(r"[^a-z0-9]+", "_", name.lower())).strip("_")

def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'

class Ids:
    def __init__(self, root):
        self.ts = {}
        for m in re.finditer(r"export const (\w+) = \{ id: (\d+) \}", open(os.path.join(root,
                "ui/features/settings/model/consumables_auto_gen.ts"), encoding="utf-8").read()):
            self.ts[m.group(1)] = int(m.group(2))
        self.snake, self.known = {}, set()
        db = json.load(open(os.path.join(root, "assets/database/db.json"), encoding="utf-8"))
        for c in db["consumables"]:
            self.known.add(c["id"])
            s = slug(c["name"])
            self.snake.setdefault(s, c["id"])
            self.snake[s + "_" + str(c["id"])] = c["id"]

EXTRAS = set()  # ids picked as extras: they stack with the one-per-kind picks

def add(picks, field, ids, missing):
    field = field.lower()
    if field == "extra":
        EXTRAS.update(i for i in ids if i)
    if field in SKIP: return
    if field not in FIELDS:
        missing.add("field " + field); return
    for i in ids:
        if i: picks.append((i, FIELDS[field]))

def parse_ts(path, ids, missing):
    text = open(path, encoding="utf-8").read()
    blocks = {}
    for m in re.finditer(r"(?:export )?const (\w+) = ConsumesSpec\.create\(\{(.*?)\}\);", text, re.S):
        blocks[m.group(1)] = m.group(2)
    def picks_of(name, seen=()):
        body, picks = blocks[name], []
        overridden = set(re.findall(r"^\s*(\w+):", body, re.M))
        for spread in re.findall(r"\.\.\.(\w+)", body):
            if spread in blocks and spread not in seen:
                for field, plist in picks_of(spread, seen + (name,)):
                    if field not in overridden: picks.append((field, plist))
        for m in re.finditer(r"(\w+):\s*(\[.*?\]|[^,\n]+)", body, re.S):
            field, value = m.group(1), m.group(2)
            found = []
            for ref in re.findall(r"Consumables\.(\w+)\.id", value):
                if ref in ids.ts: found.append(ids.ts[ref])
                else: missing.add("ts " + ref)
            picks.append((field, found))
        return picks
    out = []
    for name in blocks:
        if not text.count("export const " + name): continue
        picks = []
        for field, found in picks_of(name):
            add(picks, snake(field), found, missing)
        out.append((name, picks))
    return out

def parse_siml(path, ids, missing):
    text = open(path, encoding="utf-8").read()
    m = re.search(r"^consumables:\n((?:[ \t]+.*\n?)+)", text, re.M)
    if not m: return []
    picks, field, values = [], None, []
    def flush():
        if field:
            found = []
            for v in values:
                if v in ids.snake: found.append(ids.snake[v])
                else: missing.add("siml " + v)
            add(picks, field, found, missing)
    for line in m.group(1).splitlines():
        if re.match(r"^  \S", line):
            flush()
            parts = line.strip().split(None, 1)
            field, values = parts[0], []
            rest = parts[1] if len(parts) > 1 else ""
        else:
            rest = line.strip()
        values += [v.strip() for v in rest.split(",") if v.strip()]
    flush()
    return [("defaults", picks)]

def parse_json(path, ids, missing):
    d = json.load(open(path, encoding="utf-8"))
    c = (d.get("player") or {}).get("consumables") or {}
    picks = []
    for field, value in c.items():
        found = []
        for i in value if isinstance(value, list) else [value]:
            # a build may still name a consumable the database dropped
            if i and i not in ids.known: missing.add("json %s %s" % (field, i))
            else: found.append(i)
        add(picks, snake(field), found, missing)
    return [("build", picks)]

def default_tree(spec_dir):
    """The talent tree (1-3) with the most points in the spec's default
    talents: what its "Default" setup is built for (Fury for the warriors'
    DPS sim). Read from defaults.siml, else spec.ts's defaults through
    presets.ts (a talents string, or a build json it imports). None if not
    found."""
    talents = None
    siml = os.path.join(spec_dir, "defaults.siml")
    if os.path.exists(siml):
        m = re.search(r'^talents\s+"([^"]*)"', open(siml, encoding="utf-8").read(), re.M)
        if m and m.group(1): talents = m.group(1)
    spec, pres = os.path.join(spec_dir, "spec.ts"), os.path.join(spec_dir, "presets.ts")
    if not talents and os.path.exists(spec) and os.path.exists(pres):
        m = re.search(r"defaults\s*:\s*\{.*?talents:\s*Presets\.(\w+)\.data", open(spec, encoding="utf-8").read(), re.S)
        if m:
            p = open(pres, encoding="utf-8").read()
            m2 = re.search(r"export const " + m.group(1) + r"\b[^;]*?talentsString:\s*['\"]([^'\"]*)['\"]", p, re.S)
            if m2: talents = m2.group(1)
            else:
                m3 = re.search(r"export const " + m.group(1) + r"\s*=\s*\w+\([^,]*,\s*(\w+)\)", p)
                imp = m3 and re.search(r"import " + m3.group(1) + r" from '([^']+)'", p)
                if imp:
                    d = json.load(open(os.path.join(spec_dir, imp.group(1)), encoding="utf-8"))
                    talents = (d.get("player") or {}).get("talentsString")
    if not talents: return None
    points = [sum(int(c) for c in tree if c.isdigit()) for tree in talents.split("-")]
    return points.index(max(points)) + 1 if max(points) > 0 else None

def label(kind, name, path):
    base = os.path.splitext(os.path.basename(path))[0].replace(".build", "")
    if kind == "ts":
        n = re.sub(r"Consumables$", "", name)
        n = re.sub(r"(?<!^)(?=[A-Z])", " ", n).strip()
        return n or "Default"
    if "builds" in path: return BUILD_LABELS.get(base, base.replace("_", " ").title())
    return "Default"

def main():
    root = sys.argv[1]
    ids, missing, presets = Ids(root), set(), []
    for spec_dir in sorted(glob.glob(os.path.join(root, "ui/specs/*/*/"))):
        spec_dir = spec_dir.replace(os.sep, "/")  # Windows: glob answers with backslashes
        cls_name, spec = spec_dir.rstrip("/").split("/")[-2:]
        if cls_name not in CLASSES or spec == "shared": continue
        found = []
        p = os.path.join(spec_dir, "presets.ts")
        # the build files, when there are some, are the current setups: the
        # presets.ts ones are older (the warlocks')
        if os.path.exists(p) and not glob.glob(os.path.join(spec_dir, "builds/*.json")):
            for name, picks in parse_ts(p, ids, missing): found.append((label("ts", name, p), picks))
        for p in sorted(glob.glob(os.path.join(spec_dir, "**/*.siml"), recursive=True)):
            for _, picks in parse_siml(p, ids, missing): found.append((label("siml", None, p), picks))
        for p in sorted(glob.glob(os.path.join(spec_dir, "builds/*.json"))):
            for _, picks in parse_json(p, ids, missing): found.append((label("json", None, p), picks))
        # the same consumables in several setups: one, named after all of them
        # (the hunters' MM, SV and SV weave), "Default" left out of the names
        seen, tree, merged = {}, default_tree(spec_dir), []
        for name, picks in found:
            uniq, items = set(), []
            for i, slot in picks:
                if (i, slot) not in uniq:
                    uniq.add((i, slot)); items.append((i, slot))
            key = tuple(sorted(uniq, key=str))
            if not items: continue
            if key in seen:
                if name not in seen[key][0]: seen[key][0].append(name)
                continue
            seen[key] = ([name], items)
            merged.append(seen[key])
        for names, items in merged:
            named = [n for n in names if n != "Default"]
            name = " / ".join(named) if named else "Default"
            presets.append((CLASSES[cls_name], SPEC_LABELS.get(spec, spec.title()), name, items,
                tree if name == "Default" else None))
    for m in sorted(missing): print("-- unresolved: " + m, file=sys.stderr)
    print("-- ShConsums - WoWSims presets (generated by tools/gen_presets.py, do not edit)")
    print("-- Source: WoWSims Forever, https://github.com/wowsims/forever (Copyright (c) 2022 wowsims team,")
    print("-- MIT license, see LICENSE): the consumables")
    print("-- the simulator sets up for each spec and build. cls: class ID; items: { itemID, weapon slot };")
    print("-- tree: for a Default setup, the talent tree it is built for (its name comes from the game).")
    print("local _, ns = ...")
    print("ns.WOWSIMS_PRESETS = {")
    for cls, spec, name, items, tree in presets:
        parts = ", ".join("{ %d%s }" % (i, ', "%s"' % slot if slot else "") for i, slot in items)
        print("\t{ cls = %d, spec = %s, name = %s,%s items = { %s } }," % (cls, lua_str(spec), lua_str(name),
            " tree = %d," % tree if tree else "", parts))
    print("}")
    print("-- Consumables the simulator picks as extras, beside the one flask, food, etc. of each kind:")
    print("-- they stack with them (Dragonbreath Chili or Rumsey Rum beside a Well Fed food).")
    print("ns.WOWSIMS_STACKING = { " + ", ".join("[%d] = true" % i for i in sorted(EXTRAS)) + " }")

if __name__ == "__main__":
    main()
