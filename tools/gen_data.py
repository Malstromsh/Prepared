#!/usr/bin/env python3
"""Generates Data.lua from the WoWSims Forever database (MIT licensed).

Usage: python3 tools/gen_data.py <path to wowsims/forever assets/database/db.json> > Data.lua

Only the fields ShConsums needs are kept: item id, kind, English name (a
fallback until the client has the item cached), the buff spell, the weapon
enchant, the exclusive group (consumables of one group do not stack) and the
roles the consumable is useful for, derived from its stats.
"""
import json, sys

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
}
# proto PseudoStat enum index -> (label, roles); percentages
PSEUDO = {
    4: ("Dodge", "T"), 5: ("Parry", "T"), 12: ("Hit", "P"), 13: ("Spell hit", "C"),
    14: ("Crit", "P"), 15: ("Spell crit", "CH"), 16: ("Block", "T"), 17: ("Attack speed", "P"),
    19: ("Cast speed", "CH"), 20: ("Haste", "P"), 22: ("Spell haste", "CH"), 27: ("Expertise", "P"),
}

def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'

def summary(stats, pseudo, extra):
    parts, roles = [], set()
    for i, v in enumerate(stats or []):
        if v and i in STATS:
            label, r = STATS[i]
            parts.append("%s %+g" % (label, v)); roles.update(r)
    pseudo = list(pseudo or [])
    if len(pseudo) > 15 and pseudo[14] and pseudo[14] == pseudo[15]:
        # melee and spell crit together: useful to whoever the other stats serve
        parts.append("Crit %+g%%" % pseudo[14]); both_crit = True; pseudo[14] = pseudo[15] = 0
    else:
        both_crit = False
    for i, v in enumerate(pseudo):
        if v and i in PSEUDO:
            label, r = PSEUDO[i]
            if i in (17, 19):
                parts.append("%s %+g%%" % (label, round((v - 1) * 100, 1)) if v != 1 else None)
            else:
                parts.append("%s %+g%%" % (label, v))
            roles.update(r)
    parts = [p for p in parts if p]
    if both_crit and not roles:
        roles.update("PCH")
    if extra:
        parts.extend(extra[0]); roles.update(extra[1])
    return ", ".join(parts), roles

def main():
    db = json.load(open(sys.argv[1], encoding="utf-8"))
    out = []
    for c in sorted(db["consumables"], key=lambda x: x["id"]):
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
        text, roles = summary(c.get("stats"), c.get("pseudoStats"), extra)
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
        if c.get("lvl"): fields.append("lvl=%d" % c["lvl"])
        if text: fields.append("s=%s" % lua_str(text))
        fields.append("r=%s" % lua_str("".join(sorted(roles))))
        out.append("\t{ " + ", ".join(fields) + " },")
    print("-- ShConsums - Data (generated by tools/gen_data.py, do not edit)")
    print("-- Source: WoWSims Forever database, https://github.com/wowsims/forever (MIT license).")
    print("-- k: kind, n: English name, b: buff spell, e: weapon enchant, g/gn: exclusive group")
    print("-- (consumables of one group do not stack), cls: class IDs, prof: required profession,")
    print("-- hol: holiday, s: stats, r: roles (P physical, C caster, H healer, T tank; empty = any).")
    print("local _, ns = ...")
    print("ns.CONSUMABLES = {")
    print("\n".join(out))
    print("}")

if __name__ == "__main__":
    main()
