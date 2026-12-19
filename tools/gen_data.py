#!/usr/bin/env python3
"""Generates Data.lua from the WoWSims Forever database (MIT licensed).

Usage: python3 tools/gen_data.py <path to wowsims/forever assets/database/db.json> > Data.lua

Only the fields ShConsums needs are kept: item id, kind, English name (a
fallback until the client has the item cached), the buff spell, the weapon
enchant, the exclusive group (consumables of one group do not stack) and the
roles the consumable is useful for, derived from its stats.
"""
import json, os, re, sys

LEVELS_FILE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "levels_wowhead.json")

def load_levels():
    """Item -> level required, from Wowhead Forever (tools/fetch_levels.py)."""
    if not os.path.exists(LEVELS_FILE): return {}
    return {int(k): v for k, v in json.load(open(LEVELS_FILE, encoding="utf-8")).items()}

def level_fields(levels, iid, lvl):
    """lvl: the level required. WoWSims gives the item level instead when none
    is: then kept apart (il), it still ranks the consumables."""
    if iid not in levels:
        print("item %d: level required unknown, run tools/fetch_levels.py" % iid, file=sys.stderr)
        return ["lvl=%d" % lvl] if lvl else []
    required = levels[iid]
    return ["lvl=%d" % required] + (["il=%d" % lvl] if lvl and lvl != required else [])

KINDS = {1: "potion", 2: "flask", 3: "food", 4: "scroll", 5: "explosive", 6: "weapon",
         7: "other", 8: "herb", 9: "bandage", 10: "device", 11: "elixir", 12: "conjured", 13: "imbue"}

# proto Stat enum index -> (label, roles)
STATS = {
    0: ("Strength", "P"), 1: ("Agility", "P"), 2: ("Stamina", "T"), 3: ("Intellect", "CH"),
    4: ("Healing", "H"), 5: ("Spell power", "C"), 6: ("Arcane power", "C"), 7: ("Fire power", "C"),
    8: ("Frost power", "C"), 9: ("Holy power", "C"), 10: ("Nature power", "C"), 11: ("Shadow power", "C"),
    12: ("Spell penetration", "C"), 13: ("Spirit", "H"), 14: ("Attack power", "P"),
    15: ("Ranged attack power", "P"), 16: ("Feral attack power", "P"), 17: ("Hit rating", "PC"),
    18: ("Crit rating", "PC"), 19: ("Haste rating", "PC"), 20: ("Armor penetration", "P"),
    21: ("Expertise", "P"), 22: ("Defense", "T"), 23: ("Block rating", "T"), 24: ("Block value", "T"),
    25: ("Dodge rating", "T"), 26: ("Parry rating", "T"), 27: ("Armor", "T"), 28: ("Armor", "T"),
    29: ("Health", "T"), 30: ("Mana", "CH"), 31: ("Mana per 5 sec", "CH"),
    32: ("Arcane resistance", ""), 33: ("Fire resistance", ""), 34: ("Frost resistance", ""),
    35: ("Nature resistance", ""), 36: ("Shadow resistance", ""),
    37: ("Physical damage", "P"), 38: ("Armor", "T"), 39: ("Health per 5 sec", "T"),
}
# proto PseudoStat enum index -> (label, roles); percentages
PSEUDO = {
    4: ("Dodge", "T"), 5: ("Parry", "T"), 12: ("Hit", "P"), 13: ("Spell hit", "C"),
    14: ("Crit", "P"), 15: ("Spell crit", "CH"), 16: ("Block", "T"), 17: ("Attack speed", "P"),
    19: ("Cast speed", "CH"), 20: ("Haste", "P"), 22: ("Spell haste", "CH"), 27: ("Expertise", "P"),
}

def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'

def summary(stats, pseudo, extra, amounts=None):
    """Text of the stats ("Agility +25, Crit +2%"), the roles they serve, and
    into amounts (a dict, label -> value) the plain stats and percents."""
    parts, roles = {}, set()
    order = []
    def add(label, v, pct=False):
        if label not in parts:
            order.append(label); parts[label] = [0, pct]
        parts[label][0] += v
    for i, v in enumerate(stats or []):
        if v and i in STATS:
            label, r = STATS[i]
            add(label, v); roles.update(r)
    pseudo = list(pseudo or [])
    both_crit = False
    if len(pseudo) > 15 and pseudo[14] and pseudo[14] == pseudo[15]:
        # melee and spell crit together: useful to whoever the other stats serve
        add("Crit", pseudo[14], True); both_crit = True; pseudo[14] = pseudo[15] = 0
        if len(pseudo) > 25: pseudo[25] = 0  # its ranged share
    for i, v in enumerate(pseudo):
        if v and i in PSEUDO:
            label, r = PSEUDO[i]
            if i in (17, 19):
                if v != 1: add(label, round((v - 1) * 100, 1), True)
            else:
                add(label, v, True)
            roles.update(r)
    if both_crit and not roles:
        roles.update("PCH")
    text = []
    for label in order:
        v, pct = parts[label]
        text.append("%s %+g%s" % (label, v, "%" if pct else ""))
        if amounts is not None: amounts[label] = amounts.get(label, 0) + v
    if extra:
        text.extend(extra[0]); roles.update(extra[1])
    return ", ".join(text), roles

def main():
    db = json.load(open(sys.argv[1], encoding="utf-8"))
    levels = load_levels()
    out = []
    for c in sorted(db["consumables"], key=lambda x: x["id"]):
        if c["id"] in OURS: continue
        kind = KINDS.get(c.get("type"), "other")
        if c.get("countsWithElixirs") and kind == "other":
            kind = "elixir"
        extra = None
        te = c.get("temporaryEnchant")
        if te:
            extra_parts, extra_roles = [], set()
            s, r = summary(te.get("stats"), te.get("pseudoStats"), None)
            if s: extra_parts.append(s); extra_roles.update(r)
            if te.get("weaponDamage"):
                extra_parts.append("Weapon damage %+g" % te["weaponDamage"]); extra_roles.add("P")
            extra = (extra_parts, extra_roles)
        amounts = {}
        text, roles = summary(c.get("stats"), c.get("pseudoStats"), extra, amounts)
        for z in c.get("zoneStats") or []:
            for k, v in z["stats"].items():
                if int(k) in STATS:
                    text += (", " if text else "") + "%s %+g (Hyjal)" % (STATS[int(k)][0], v)
                    roles.update(STATS[int(k)][1])
        for m in c.get("mobTypeStats") or []:
            for k, v in m["stats"].items():
                if int(k) in STATS:
                    text += (", " if text else "") + "%s %+g (vs some types)" % (STATS[int(k)][0], v)
                    roles.update(STATS[int(k)][1])
        effects = c.get("itemEffects") or [{}]
        buff = effects[0].get("buffId")
        fields = ["id=%d" % c["id"], "k=%s" % lua_str(kind), "n=%s" % lua_str(c["name"])]
        if buff: fields.append("b=%d" % buff)
        if te and te.get("effectId"): fields.append("e=%d" % te["effectId"])
        if c.get("groupKey"):
            fields.append("g=%s" % lua_str(c["groupKey"]))
            fields.append("gn=%s" % lua_str(c.get("groupName") or c["groupKey"]))
        if c.get("classAllowlist"):
            fields.append("cls={%s}" % ",".join(str(x) for x in c["classAllowlist"]))
        if c.get("requiredProfession"): fields.append("prof=%d" % c["requiredProfession"])
        if c.get("holiday"): fields.append("hol=%s" % lua_str(c["holiday"]))
        fields += level_fields(levels, c["id"], c.get("lvl"))
        if text: fields.append("s=%s" % lua_str(text))
        # amounts by stat, for the stacking (temporary enchants: on the weapon, apart)
        if amounts and not te:
            fields.append("st={%s}" % ",".join("[%s]=%g" % (lua_str(k), v) for k, v in amounts.items()))
        if c.get("countsWithElixirs"): fields.append("cwe=true")
        fields.append("r=%s" % lua_str("".join(sorted(roles))))
        out.append("\t{ " + ", ".join(fields) + " },")
    # Utility potions WoWSims does not simulate (no damage to gain), but that
    # players carry for some bosses: added here (id, buff spell or None,
    # level, what it does)
    known = {int(re.search(r"id=(\d+)", line).group(1)) for line in out}
    for iid, name, buff, lvl, text in EXTRA:
        if iid in known: continue
        fields = ["id=%d" % iid, 'k="potion"', "n=%s" % lua_str(name)]
        if buff: fields.append("b=%d" % buff)
        fields += level_fields(levels, iid, lvl) + ["s=%s" % lua_str(text), 'r=""', "extra=true"]
        out.append("\t{ " + ", ".join(fields) + " },")
    # Buffs kept up that WoWSims does not list either (the Jujus): with their
    # stats, for the editor's sections and the stacking
    for iid, name, buff, lvl, kind, stats, roles in EXTRA_BUFFS:
        if iid in known: continue
        text = ", ".join("%s %+g" % (k, v) for k, v in stats)
        amounts = ",".join("[%s]=%g" % (lua_str(k), v) for k, v in stats)
        fields = ["id=%d" % iid, "k=%s" % lua_str(kind), "n=%s" % lua_str(name), "b=%d" % buff]
        fields += level_fields(levels, iid, lvl) + [
                  "s=%s" % lua_str(text), "st={%s}" % amounts, "r=%s" % lua_str(roles), "extra=true"]
        out.append("\t{ " + ", ".join(fields) + " },")
    print("-- ShConsums - Data (generated by tools/gen_data.py, do not edit)")
    print("-- Source: WoWSims Forever database, https://github.com/wowsims/forever,")
    print("-- Copyright (c) 2022 wowsims team, MIT license (see LICENSE).")
    print("-- k: kind, n: English name, b: buff spell, e: weapon enchant, g/gn: exclusive group")
    print("-- (consumables of one group do not stack), cls: class IDs, prof: required profession,")
    print("-- lvl: level required (Wowhead Forever), il: item level when it differs (the rank),")
    print("-- hol: holiday, s: stats, st: amounts by stat, cwe: counts with the elixirs (its stats are")
    print("-- not added beside a stronger elixir's), r: roles (P physical, C caster, H healer, T tank).")
    print("local _, ns = ...")
    print("ns.CONSUMABLES = {")
    print("\n".join(out))
    print("}")

EXTRA = [
    # (no comma in the text: the parts of a line are cut at commas, then translated)
    (2459, "Swiftness Potion", 2379, 5, "Run speed +50% for 15 sec"),
    (5634, "Free Action Potion", 6615, 20, "Immune to stuns and snares for 30 sec"),
    (9030, "Restorative Potion", 11359, 32, "Cures one harmful effect every 5 sec for 30 sec"),
    (3387, "Limited Invulnerability Potion", 3169, 45, "Immune to physical attacks for 6 sec"),
    (13462, "Purification Potion", None, 47, "Cures one curse and one disease and one poison"),
    (20008, "Living Action Potion", 24364, 47, "Immune to stuns and snares for 5 sec and removes them"),
    # the short Jujus (Witch Doctor Mau'ari's, Wowhead Forever): used on a pull, not kept up
    (12450, "Juju Flurry", 16322, 60, "Attack speed +3% for 20 sec"),
    (12459, "Juju Escape", 16321, 60, "Dodge +5% for 10 sec"),
]

# Of those, the ones whose entry here wins over WoWSims': it lists Juju Flurry
# as a buff (kind "other", Haste +3%), which the tracker and the rebuff button
# would keep up, when it lasts 20 sec.
OURS = {12450, 12459}

# The other Jujus (Wowhead Forever: 30 min for Guile, 10 min for the
# resistances), Power and Might coming from WoWSims:
# (id, name, buff spell, level, kind, [(stat, amount)], roles)
EXTRA_BUFFS = [
    (12458, "Juju Guile", 16327, 60, "elixir", [("Intellect", 30)], "CH"),
    (12455, "Juju Ember", 16326, 60, "elixir", [("Fire resistance", 15)], ""),
    (12457, "Juju Chill", 16325, 60, "elixir", [("Frost resistance", 15)], ""),
]

if __name__ == "__main__":
    main()
