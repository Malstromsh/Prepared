-- ShConsums - Stacking
-- What each consumable of a preset really adds, by the rules WoWSims
-- Forever simulates (its ruling R-0054, docs/rulings in its repository,
-- from in-game checks on Forever in November 2026):
--   1. Exclusive groups: of the consumables of one group (an elixir's first
--      aura; the five 25 stat + 2% crit elixirs share a Critical Strike
--      group; a scroll's ranks), one applies: as in the sim, the first in
--      the list.
--   2. Across groups, each stat the elixirs, scrolls and the consumables
--      that count with them (Juju Power, Juju Might, Bogling Root) grant
--      counts only the strongest one's amount, and one 2% crit only.
--   3. Arcane Intellect, Divine Spirit and Power Word: Fortitude overwrite
--      the Intellect, Spirit and Stamina of those (every elixir and scroll
--      grants less than the raid buff).
--   4. Flasks, food and the other consumables stack with the elixirs and
--      scrolls (one Well Fed food at a time and the flasks are handled by
--      Presets.Conflicts).
local _, ns = ...
local L = ns.L -- the client's language (Locales.lua)

local Stacking = { name = "Stacking" }
ns.Stacking = Stacking

-- Raid buffs that overwrite a stat of the elixirs and scrolls.
Stacking.RAID_OVERWRITES = { Intellect = "ai", Spirit = "spirit", Stamina = "fort" }

-- True for a consumable whose stats count with the elixirs (rule 2).
function Stacking.CountsWithElixirs(c)
	return c ~= nil and c.st ~= nil and (c.k == "elixir" or c.k == "scroll" or c.cwe == true)
end

-- True when o gives at least as much as c of each stat c gives (percents
-- alike): an active o leaves c nothing to add, the game refuses c over it
-- ("A more powerful spell is already active"). True when c has no stats.
function Stacking.AtLeastAsStrong(o, c)
	if not (c and c.st) then return true end
	local ost = o and o.st or {}
	for label, v in pairs(c.st) do
		if v > 0 and (ost[label] or -math.huge) < v then return false end
	end
	return true
end

-- Its stats in its own order (the stats text's), with their amounts and
-- whether they are percents.
function Stacking.Parts(c)
	local out = {}
	if not (c and c.st) then return out end
	for part in (c.s or ""):gmatch("[^,]+") do
		local label, sign = part:match("^%s*(.-)%s+([%+%-])%d")
		if label and c.st[label] then
			out[#out + 1] = { label = label, amount = c.st[label], pct = part:find("%%") ~= nil }
		end
	end
	return out
end

-- Evaluates a preset's consumables (item ids, in the list's order).
-- raid: set of raid buff keys the group gives (ai, spirit, fort), or nil.
-- Returns res[id] = { blockedBy = id (its group's stronger one), parts = {
-- { label, amount, pct, by = id or "raid:<key>" } } } and totals[label] =
-- the amount counted (stats of the elixirs, scrolls and the rest alike).
function Stacking.Evaluate(ids, raid)
	local res, items, totals = {}, {}, {}
	for _, id in ipairs(ids) do
		local c = ns.Catalog.Get(id)
		if c and not res[id] then
			items[#items + 1] = { id = id, c = c }
			res[id] = { parts = {} }
		end
	end
	-- 1. the first of each exclusive group in the list
	local winner = {}
	for _, it in ipairs(items) do
		local g = it.c.g
		if g and not winner[g] then winner[g] = it end
	end
	for _, it in ipairs(items) do
		local g = it.c.g
		if g and winner[g] ~= it then res[it.id].blockedBy = winner[g].id end
	end
	-- 2. the strongest amount of each stat among what counts with the
	-- elixirs; on a tie an elixir or a scroll before a Juju or the Bogling
	-- Root (the sim applies the elixirs first), else the first in the list
	local best = {}
	for _, it in ipairs(items) do
		if Stacking.CountsWithElixirs(it.c) and not res[it.id].blockedBy then
			for label, v in pairs(it.c.st) do
				local b = best[label]
				local bv = b and b.c.st[label]
				if not b or v > bv or (v == bv and b.c.cwe and not it.c.cwe) then best[label] = it end
			end
		end
	end
	for _, it in ipairs(items) do
		local r = res[it.id]
		for _, part in ipairs(Stacking.Parts(it.c)) do
			if r.blockedBy then
				part.by = r.blockedBy
			elseif Stacking.CountsWithElixirs(it.c) then
				local key = Stacking.RAID_OVERWRITES[part.label]
				if key and raid and raid[key] then
					part.by = "raid:" .. key -- 3.
				elseif best[part.label] ~= it then
					part.by = best[part.label].id
				end
			end
			if not part.by then totals[part.label] = (totals[part.label] or 0) + part.amount end
			r.parts[#r.parts + 1] = part
		end
	end
	return res, totals
end

-- The enabled consumables of a preset, in its order.
function Stacking.PresetIds(p)
	local ids = {}
	for _, e in ipairs(p and p.items or {}) do
		if not e.off and ns.Presets.ForMyClass(e.id) then ids[#ids + 1] = e.id end
	end
	return ids
end

-- Raid buffs the group gives that overwrite stats: from the classes in the
-- group, and the ones on the character now.
function Stacking.GroupRaid()
	local raid = {}
	local roster = ns.RaidBuffs and ns.RaidBuffs.Roster()
	for _, key in pairs(Stacking.RAID_OVERWRITES) do
		local fam = ns.RaidBuffs.FAMILIES[key]
		if roster and fam and (roster.classes[fam.class] or 0) > 0 then raid[key] = true end
		local rec = ns.RaidBuffs.snapshot and ns.RaidBuffs.snapshot[key]
		if rec and (not rec.expires or rec.expires == 0 or rec.expires > GetTime()) then raid[key] = true end
	end
	return raid
end

-- A short name for the lines: "Mongoose" for Elixir of the Mongoose.
function Stacking.ShortName(id)
	if type(id) == "string" then
		local key = id:match("^raid:(.+)$")
		return key and ns.RaidBuffs.Label(key) or id
	end
	local name = ns.Catalog.Name(id) or tostring(id)
	name = name:gsub("^Elixir of the ", ""):gsub("^Elixir of ", "")
		:gsub("^Élixir de la ", ""):gsub("^Élixir de l'", ""):gsub("^Élixir d'", ""):gsub("^Élixir de ", "")
	return name
end

-- What a consumable adds to a set of consumables (item ids, it left out):
-- the stats counted with it minus without it, so a stronger one replacing
-- a weaker one of its group adds only the difference. { { label, amount,
-- pct } }, and what covers it when it adds nothing.
function Stacking.Gain(ids, id, raid)
	local without = {}
	for _, i in ipairs(ids) do if i ~= id then without[#without + 1] = i end end
	local with = { unpack(without) }
	with[#with + 1] = id
	local _, before = Stacking.Evaluate(without, raid)
	local res, after = Stacking.Evaluate(with, raid)
	local out = {}
	for _, part in ipairs(Stacking.Parts(ns.Catalog.Get(id))) do
		local d = (after[part.label] or 0) - (before[part.label] or 0)
		if d > 0 then out[#out + 1] = { label = part.label, amount = d, pct = part.pct } end
	end
	local r = res[id]
	local cover = r and (r.blockedBy or (r.parts[1] and r.parts[1].by))
	return out, cover
end

-- The preset's ids with its item at index replaced by newId (what "Replace
-- with" makes of it: the new one takes the old one's place in the order).
function Stacking.SwapIds(p, index, newId)
	local ids = {}
	for i, e in ipairs(p and p.items or {}) do
		if not e.off and (i == index or ns.Presets.ForMyClass(e.id)) then ids[#ids + 1] = (i == index) and newId or e.id end
	end
	return ids
end

-- What changes from one set of consumables to another: the counted stats
-- after minus before, { { label, amount (+/-), pct } } (the new one's stats
-- first), and the evaluation after.
function Stacking.Delta(before, after, raid, first)
	local _, a = Stacking.Evaluate(before, raid)
	local res, b = Stacking.Evaluate(after, raid)
	local out, seen = {}, {}
	local function add(id)
		for _, part in ipairs(Stacking.Parts(ns.Catalog.Get(id))) do
			if not seen[part.label] then
				seen[part.label] = true
				local d = (b[part.label] or 0) - (a[part.label] or 0)
				if d ~= 0 then out[#out + 1] = { label = part.label, amount = d, pct = part.pct } end
			end
		end
	end
	if first then add(first) end
	for _, id in ipairs(before) do add(id) end
	for _, id in ipairs(after) do add(id) end
	return out, res
end

-- "Agility +25" (and "Crit +2%").
function Stacking.PartText(part)
	return string.format("%s %+g%s", ns.L[part.label], part.amount, part.pct and "%" or "")
end
