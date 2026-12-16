-- ShConsums - RaidBuffs
-- Class buffs the group can give and the character should have, from the
-- classes present:
--   Fortitude and Divine Spirit (priest), Arcane Intellect (mage), Mark of
--   the Wild (druid), Battle Shout (warrior of the same party), and the
--   paladin blessings: the preset lists them by priority, and as many are
--   expected as there are paladins (one blessing per paladin and class).
-- A healthstone is expected when a warlock is in the group. Forever's
-- paladins have three raid blessings: Kings, Might and Wisdom (no Light,
-- Sanctuary or Salvation). Spell ids: the Forever client's, as EllesmereUI
-- lists them (FOREVER_BUFF_FAMILIES).
-- Read out of combat like the consumables. Whether the game lets addons
-- read the player's own auras in combat (a battle resurrection) is probed
-- in combat and kept in ShConsumsDB.probe; when it does, they are read in
-- combat too.
local _, ns = ...
local L = ns.L -- the client's language (Locales.lua)

local RaidBuffs = { name = "RaidBuffs", snapshot = {} }
ns.RaidBuffs = RaidBuffs

-- key -> { label, class providing it, spell ids (every rank, single and
-- group versions) }
local FAMILIES = {
	fort = { label = L["Fortitude"], class = "PRIEST",
		ids = { 1243, 1244, 1245, 2791, 10937, 10938, 10939, 10940, 13864, 23947, 23948, 21562, 21564, 450086 } },
	spirit = { label = L["Divine Spirit"], class = "PRIEST", ids = { 14752, 14818, 14819, 16875, 27841, 27681 } },
	ai = { label = L["Arcane Intellect"], class = "MAGE", ids = { 1459, 1460, 1461, 10156, 10157, 13326, 16876, 364161, 23028 } },
	mark = { label = L["Mark of the Wild"], class = "DRUID",
		ids = { 1126, 5232, 5234, 5286, 5287, 6756, 8907, 8908, 9884, 9885, 16878, 24752, 364163, 1291335, 1310503, 21849, 21850 } },
	bshout = { label = L["Battle Shout"], class = "WARRIOR", party = true,
		ids = { 6673, 5242, 6192, 11549, 11550, 11551, 25289, 9128, 24438, 25101, 26043, 26099, 27578 } },
	-- paladin blessings, each with its Greater version
	kings = { label = L["Blessing of Kings"], class = "PALADIN", blessing = true, ids = { 20217, 1213408, 25898 } },
	might = { label = L["Blessing of Might"], class = "PALADIN", blessing = true,
		ids = { 19740, 19834, 19835, 19836, 19837, 19838, 25291, 25782, 25916 } },
	wisdom = { label = L["Blessing of Wisdom"], class = "PALADIN", blessing = true,
		ids = { 19742, 19850, 19852, 19853, 19854, 25290, 25894, 25918 } },
}
RaidBuffs.FAMILIES = FAMILIES
RaidBuffs.BUFF_ORDER = { "fort", "mark", "ai", "spirit", "bshout" }
RaidBuffs.BLESSINGS = { "kings", "might", "wisdom" }

local MANA_CLASSES = { PALADIN = true, PRIEST = true, SHAMAN = true, MAGE = true, WARLOCK = true, DRUID = true, HUNTER = true }
local HEALTHSTONE_IDS = { 5512, 19004, 19005, 5511, 19006, 19007, 5509, 19008, 19009, 5510, 19010, 19011, 9421, 19012, 19013 }

function RaidBuffs.Label(key)
	local fam = FAMILIES[key]
	local name = fam and C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(fam.ids[1])
	if not name and GetSpellInfo and fam then name = GetSpellInfo(fam.ids[1]) end
	return ns.Public(name) or (fam and fam.label) or key
end

-------------------------------------------------------------------------------
-- The character's raid buffs settings (the Raid buffs tab): ns.char.raid =
-- { off = { key = true }, blessings = { keys by priority } }; defaults from
-- the class and roles. Older versions kept them in each preset (p.raid):
-- the active preset's, else the first one's, are taken over once.
-------------------------------------------------------------------------------
function RaidBuffs.Defaults(class)
	local roles = ns.Catalog.ActiveRoles()
	local off = { healthstone = true } -- not everyone uses them: ticked by those who do
	if not MANA_CLASSES[class] then off.ai = true; off.spirit = true end
	if roles.C or roles.H then off.bshout = true end
	local blessings
	if roles.T or roles.P then blessings = { "kings", "might", "wisdom" }
	else blessings = { "kings", "wisdom", "might" } end
	return { off = off, blessings = blessings }
end

local function Copy(raid)
	local off, blessings = {}, {}
	for k, v in pairs(raid.off or {}) do off[k] = v end
	for i, k in ipairs(raid.blessings or {}) do blessings[i] = k end
	return { off = off, blessings = blessings }
end

function RaidBuffs.Settings()
	local char = ns.char
	if not char then return nil end
	if not char.raid then
		local from = ns.Presets and ns.Presets.Active and ns.Presets.Active()
		from = from and from.raid
		if not from and ns.Presets and ns.Presets.Mine then
			for _, q in ipairs(ns.Presets.Mine()) do if q.raid then from = q.raid; break end end
		end
		char.raid = from and Copy(from) or RaidBuffs.Defaults(ns.ClassInfo())
	end
	local raid = char.raid
	raid.off = raid.off or {}
	raid.never = nil -- older versions
	raid.blessings = raid.blessings or {}
	for i = #raid.blessings, 1, -1 do
		if not FAMILIES[raid.blessings[i]] then table.remove(raid.blessings, i) end -- not on Forever
	end
	return raid
end

-- Moves a blessing to another place in the priority.
function RaidBuffs.MoveBlessingTo(from, to)
	local list = RaidBuffs.Settings().blessings
	if not list[from] or not list[to] or from == to then return end
	table.insert(list, to, table.remove(list, from))
end

-- Moves a blessing up (-1) or down (+1) in the priority.
function RaidBuffs.MoveBlessing(index, dir)
	local list = RaidBuffs.Settings().blessings
	local to = index + dir
	if not list[index] or not list[to] then return end
	list[index], list[to] = list[to], list[index]
end

-------------------------------------------------------------------------------
-- Group
-------------------------------------------------------------------------------
-- The player knows one of a family's spells (Divine Spirit and Kings are
-- talents): asked of the own class's buffs when solo. Kept until the
-- spells change.
local known = {}
function RaidBuffs.Knows(key)
	if known[key] == nil then
		local fam, found = FAMILIES[key], false
		local fn = IsPlayerSpell or IsSpellKnown
		if fam and fn then
			for _, id in ipairs(fam.ids) do
				local ok, yes = pcall(fn, id)
				if ok and yes then found = true break end
			end
		end
		known[key] = found
	end
	return known[key]
end

-- { classes = { CLASS = count }, party = { CLASS = count } (the player's
-- party, for Battle Shout), size } or nil when solo; solo with the setting
-- (Raid buffs tab), the player alone, solo = true: its own class's buffs.
-- Members offline or dead give nothing: not counted (the player always is).
local function Present(unit, online, dead)
	if UnitIsUnit and UnitIsUnit(unit, "player") then return true end
	if online == nil and UnitIsConnected then online = UnitIsConnected(unit) end
	if dead == nil and UnitIsDeadOrGhost then dead = UnitIsDeadOrGhost(unit) end
	return ns.Public(online) ~= false and not ns.Public(dead)
end
RaidBuffs.Present = Present
function RaidBuffs.Roster()
	local classes, party = {}, {}
	local function add(set, class) if class then set[class] = (set[class] or 0) + 1 end end
	if IsInRaid and IsInRaid() then
		local mine
		local n = GetNumGroupMembers and GetNumGroupMembers() or 0
		local rows = {}
		for i = 1, n do
			local _, _, subgroup, _, _, class, _, online, dead = GetRaidRosterInfo(i)
			class = ns.Public(class)
			local here = Present("raid" .. i, online, dead)
			rows[i] = { subgroup = ns.Public(subgroup), class = class, here = here }
			if here then add(classes, class) end
			if UnitIsUnit and UnitIsUnit("raid" .. i, "player") then mine = ns.Public(subgroup) end
		end
		for _, r in ipairs(rows) do if mine and r.here and r.subgroup == mine then add(party, r.class) end end
		return { classes = classes, party = party, size = n }
	elseif IsInGroup and IsInGroup() then
		for _, unit in ipairs({ "player", "party1", "party2", "party3", "party4" }) do
			if UnitExists(unit) and Present(unit) then
				local _, class = UnitClass(unit)
				add(classes, ns.Public(class))
			end
		end
		return { classes = classes, party = classes }
	end
	if ns.settings.raidSolo then
		local _, class = UnitClass("player")
		class = ns.Public(class)
		if class then
			local me = { [class] = 1 }
			return { classes = me, party = me, size = 1, solo = true }
		end
	end
	return nil
end

-------------------------------------------------------------------------------
-- Reading
-------------------------------------------------------------------------------
local function ReadFamily(fam)
	for _, id in ipairs(fam.ids) do
		local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, id)
		if ok and aura ~= nil then
			if ns.IsSecret(aura) then return { expires = nil, spellID = id } end
			local exp, dur = ns.Public(aura.expirationTime), tonumber(ns.Public(aura.duration))
			return { expires = type(exp) == "number" and (exp > 0 and exp or 0) or nil, spellID = id,
				duration = dur and dur > 0 and dur or nil }
		end
	end
end

-- Reads every family; in combat only when the probe found it readable.
-- Returns whether a raid buff came, went or was renewed (an aura event
-- that touched none, a proc in combat, redraws nothing).
local function Same(a, b)
	if not a or not b then return a == b end
	return a.spellID == b.spellID and math.floor((a.expires or 0) + 0.5) == math.floor((b.expires or 0) + 0.5)
end
function RaidBuffs.Snapshot()
	if not (C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID) then return false end
	if ns.InCombat() and not (ns.db.probe and ns.db.probe.combat == "readable") then return false end
	local snap, old, changed = {}, RaidBuffs.snapshot or {}, false
	for key, fam in pairs(FAMILIES) do
		snap[key] = ReadFamily(fam)
		if not Same(snap[key], old[key]) then changed = true end
	end
	RaidBuffs.snapshot = snap
	RaidBuffs.at = GetTime()
	return changed
end

-- In combat, once per fight: can the player's own auras be read? Asks for a
-- buff the last reading found and records "readable", "secret" (present,
-- fields hidden), "hidden" (reads as absent) or "error".
function RaidBuffs.Probe()
	if not ns.InCombat() or RaidBuffs.probedThisFight then return end
	local spellID
	for _, rec in pairs(RaidBuffs.snapshot) do
		if rec and rec.spellID and (not rec.expires or rec.expires == 0 or rec.expires > GetTime() + 5) then spellID = rec.spellID break end
	end
	if not spellID then return end
	RaidBuffs.probedThisFight = true
	local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, spellID)
	local result
	if not ok then result = "error"
	elseif aura == nil then result = "hidden"
	elseif ns.IsSecret(aura) or ns.IsSecret(aura.expirationTime) then result = "secret"
	else result = "readable" end
	ns.db.probe = { combat = result, spellID = spellID, at = time and time() or nil }
end

-------------------------------------------------------------------------------
-- Rows: { raid = true, key, label, state, expires, duration, spellID }
--   state: "active", "low", "missing", "surplus" (more blessings listed
--   than paladins), "notwanted" (a blessing not in the list),
--   "healthstone" (none in the bags)
-------------------------------------------------------------------------------
local function Alive(rec, now)
	if not rec then return nil end
	if rec.expires and rec.expires > 0 and rec.expires <= now then return nil end
	return rec
end

local function StateOf(rec, now)
	if not rec then return "missing" end
	local left = rec.expires and rec.expires > 0 and (rec.expires - now) or nil
	return (left and left < ns.Tracker.RefreshAt(rec)) and "low" or "active"
end

function RaidBuffs.Rows(p)
	local roster = RaidBuffs.Roster()
	if not roster then return {} end
	-- without a preset: only with the setting
	if not p and not ns.settings.raidNoPreset then return {} end
	local cfg = RaidBuffs.Settings()
	local snap, now, rows = RaidBuffs.snapshot, GetTime(), {}
	local function add(key, rec, state)
		rec = rec or {}
		rows[#rows + 1] = { raid = true, key = key, label = RaidBuffs.Label(key), state = state,
			expires = rec.expires, duration = rec.duration, spellID = rec.spellID }
	end
	for _, key in ipairs(RaidBuffs.BUFF_ORDER) do
		local fam = FAMILIES[key]
		local present = (fam.party and roster.party or roster.classes)[fam.class]
		if roster.solo and present then present = RaidBuffs.Knows(key) end
		if present and not cfg.off[key] then
			local rec = Alive(snap[key], now)
			add(key, rec, StateOf(rec, now))
		end
	end
	-- blessings: the first ones of the list, one per paladin
	local paladins = roster.classes.PALADIN or 0
	local listed = {}
	local order = cfg.blessings
	if roster.solo and paladins > 0 then
		-- alone: the first blessing of the list the paladin knows
		order = {}
		for _, key in ipairs(cfg.blessings) do if RaidBuffs.Knows(key) then order[#order + 1] = key end end
	end
	if paladins > 0 then
		for i, key in ipairs(order) do
			listed[key] = true
			local rec = Alive(snap[key], now)
			if i <= paladins then add(key, rec, StateOf(rec, now))
			elseif rec then add(key, rec, "active")
			else add(key, nil, "surplus") end
		end
	end
	-- a blessing not in the list is worth a word only when the group's
	-- paladins could give the right one: without one, any blessing (from
	-- before, from outside the group) is a bonus
	if paladins > 0 then
		for _, key in ipairs(RaidBuffs.BLESSINGS) do
			local rec = Alive(snap[key], now)
			if rec and not listed[key] then add(key, rec, "notwanted") end
		end
	end
	-- a healthstone when a warlock can make one
	if (roster.classes.WARLOCK or 0) > 0 and ns.ClassInfo() ~= "WARLOCK" and not cfg.off.healthstone then
		local n = 0
		for _, id in ipairs(HEALTHSTONE_IDS) do n = n + ns.Stock.Bags(id) end
		if n == 0 then rows[#rows + 1] = { raid = true, key = "healthstone", label = L["Healthstone"], state = "healthstone" } end
	end
	return rows
end

-- Where one buff stands now, for the Raid buffs tab: { group (in one),
-- count (of its class in the group, its party for Battle Shout), rec (on
-- the character), left (seconds), stones (healthstones in the bags) }.
function RaidBuffs.Status(key)
	local roster = RaidBuffs.Roster()
	local out = { group = roster ~= nil, count = 0, stones = 0 }
	if key == "healthstone" then
		out.count = roster and roster.classes.WARLOCK or 0
		for _, id in ipairs(HEALTHSTONE_IDS) do out.stones = out.stones + ns.Stock.Bags(id) end
		return out
	end
	local fam = FAMILIES[key]
	if roster and fam then out.count = (fam.party and roster.party or roster.classes)[fam.class] or 0 end
	-- alone: a group only for the own class's buffs it knows
	if roster and roster.solo then
		if out.count > 0 and not RaidBuffs.Knows(key) then out.count = 0 end
		out.group = out.count > 0
	end
	local now = GetTime()
	out.rec = Alive(RaidBuffs.snapshot[key], now)
	if out.rec and out.rec.expires and out.rec.expires > 0 then out.left = out.rec.expires - now end
	return out
end

-- Who can give a buff (connected, alive) among the group's other members, as
-- last looked at: true when one changed since.
local here = {}
local RAID_UNITS, PARTY_UNITS = {}, { "party1", "party2", "party3", "party4" }
for i = 1, 40 do RAID_UNITS[i] = "raid" .. i end
local function MembersChanged()
	local raid = IsInRaid and IsInRaid()
	local changed = false
	for i, unit in ipairs(raid and RAID_UNITS or PARTY_UNITS) do
		local present = false
		if raid then
			if i <= (GetNumGroupMembers and GetNumGroupMembers() or 0) then
				local _, _, _, _, _, _, _, online, dead = GetRaidRosterInfo(i)
				present = Present(unit, online, dead)
			end
		elseif UnitExists and UnitExists(unit) then
			present = Present(unit)
		end
		if here[i] ~= present then here[i], changed = present, true end
	end
	return changed
end

function RaidBuffs.OnLogin()
	-- an aura event: redrawn only when a raid buff changed
	local onAura = ns.Debounce(0.2, function()
		if RaidBuffs.Snapshot() then ns.Tracker.Changed() end
	end, "raid buffs read")
	-- the group or the place changed (who gives which blessing): redrawn. Not
	-- in combat: the end of the fight does it
	local snapshot = ns.Debounce(0.2, function()
		if ns.InCombat() then return end
		MembersChanged()
		RaidBuffs.Snapshot()
		ns.Tracker.Changed()
	end, "raid buffs read")
	-- a member's state: its event comes for much else (a stun, a fight begun),
	-- often while the raid fights and this character is dead, thus out of
	-- combat: looked at once a second at most, redrawn only for a real change
	local members = ns.Debounce(1, function()
		if not ns.InCombat() and MembersChanged() then ns.Tracker.Changed() end
	end, "group members read")
	-- the buffs on the player only: what the others have is never read
	ns.OnPlayer("UNIT_AURA", function()
		if ns.InCombat() then RaidBuffs.Probe() end
		onAura()
	end)
	ns.On("PLAYER_REGEN_ENABLED", function() RaidBuffs.probedThisFight = false; snapshot() end)
	ns.On("PLAYER_REGEN_DISABLED", function() RaidBuffs.probedThisFight = false end)
	ns.On("GROUP_ROSTER_UPDATE", function() if not ns.InCombat() then snapshot() end end)
	-- a member logged off or back, died or came back: who gives what changed
	local function member(_, unit)
		if ns.InCombat() then return end
		if unit and (unit:find("^party") or unit:find("^raid")) then members() end
	end
	ns.On("UNIT_CONNECTION", member)
	ns.On("UNIT_FLAGS", member)
	ns.On("SPELLS_CHANGED", function() known = {} end)
	ns.On("PLAYER_ENTERING_WORLD", snapshot)
	RaidBuffs.Snapshot()
end
ns.RegisterModule(RaidBuffs)
