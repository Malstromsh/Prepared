-- ShConsums - Tracker
-- State of the active preset's consumables: which buff or weapon enchant is
-- up and until when. The game hides the player's auras from addons in combat
-- (and in some restricted places), so the auras are read out of combat only:
-- in combat the last reading counts down.
local _, ns = ...
local L = ns.L -- the client's language (Locales.lua)

local Tracker = { name = "Tracker", snapshot = { at = 0, auras = {}, weapons = { mh = {}, oh = {} } } }
ns.Tracker = Tracker

-- Kinds that leave a buff or a weapon enchant to track; the others (potions,
-- explosives, healthstones...) are only carried, so only their count shows.
Tracker.BUFF_KINDS = { flask = true, elixir = true, food = true, scroll = true, other = true, weapon = true, imbue = true }

local WELL_FED_ICON = 136000
local WELL_FED_NAMES = { ["Well Fed"] = true, ["Bien nourri"] = true, ["Bien nourrie"] = true }

local function Now() return GetTime() end

-- Restricted content: aura data may be secret even out of combat.
local function AurasRestricted()
	if C_Secrets and C_Secrets.ShouldAurasBeSecret then
		local ok, secret = pcall(C_Secrets.ShouldAurasBeSecret)
		if not ok or ns.IsSecret(secret) or secret then return true end
	end
	return false
end

-- In restricted content an absent result may be a hidden aura.
local function MayBeHidden(spellID)
	if not (C_Secrets and C_Secrets.ShouldSpellAuraBeSecret) then return true end
	local ok, secret = pcall(C_Secrets.ShouldSpellAuraBeSecret, spellID)
	return not ok or ns.IsSecret(secret) or secret and true or false
end

-- Full duration in seconds of an aura field, or nil when unknown.
local function Duration(v)
	v = tonumber(ns.Public(v))
	return v and v > 0 and v or nil
end

-- { expires = absolute time, 0 = no end, nil = unknown; duration } or nil
-- when absent.
local function ReadAura(spellID)
	if not (C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID) then return nil end
	local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, spellID)
	if not ok or aura == nil then return nil end
	if ns.IsSecret(aura) then return { expires = nil } end
	local exp = ns.Public(aura.expirationTime)
	if type(exp) ~= "number" then return { expires = nil } end
	return { expires = exp > 0 and exp or 0, duration = Duration(aura.duration) }
end

-- Class buffs a scroll cannot go over when they are stronger ("A more
-- powerful spell is already active"): every rank's spell id and its amount.
local COVERS = {
	stamina = { -- Power Word: Fortitude, Prayer of Fortitude
		ids = { 1243, 1244, 1245, 2791, 10937, 10938, 10939, 10940, 13864, 23947, 23948, 21562, 21564, 450086 },
		amounts = { [1243] = 4, [1244] = 10, [1245] = 26, [2791] = 42, [10937] = 56, [10938] = 70, [13864] = 3,
			[23947] = 43, [23948] = 54, [21562] = 56, [21564] = 70, [450086] = 43 } },
	intellect = { -- Arcane Intellect, Arcane Brilliance
		ids = { 1459, 1460, 1461, 10156, 10157, 13326, 16876, 364161, 23028 },
		amounts = { [1459] = 2, [1460] = 7, [1461] = 15, [10156] = 22, [10157] = 31, [23028] = 31 } },
	spirit = { -- Divine Spirit, Prayer of Spirit
		ids = { 14752, 14818, 14819, 16875, 27841, 27681 },
		amounts = { [14752] = 17, [14818] = 23, [14819] = 33, [16875] = 40, [27841] = 40, [27681] = 40 } },
}
Tracker.COVERS = COVERS

-- Amount a scroll gives ("Stamina +16"), or 0.
local function ScrollAmount(c)
	return tonumber((c.s or ""):match("[%+](%d+)")) or 0
end

local function SpellName(id)
	local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)
	if not name and GetSpellInfo then name = GetSpellInfo(id) end
	return ns.Public(name) or L["a stronger buff"]
end

-- Scrolls the game refused because a stronger buff is on ("A more powerful
-- spell is already active"): [itemID] = time to try again.
Tracker.blocked = {}

-- The eating and drinking auras: the item's own use spell, or one of these
-- names ("Food & Drink": both at once).
local EATING_NAMES = { ["Food"] = true, ["Food & Drink"] = true, ["Nourriture"] = true,
	["Nourriture et boisson"] = true, ["Nourriture & boisson"] = true }
local DRINKING_NAMES = { ["Drink"] = true, ["Food & Drink"] = true, ["Boisson"] = true,
	["Nourriture et boisson"] = true, ["Nourriture & boisson"] = true }

-- The same in the client's language, whatever it is: the names of the
-- game's basic Food and Drink spells.
local function AddClientNames()
	if not (C_Spell and C_Spell.GetSpellName) then return end
	for id, names in pairs({ [433] = EATING_NAMES, [430] = DRINKING_NAMES }) do
		local ok, name = pcall(C_Spell.GetSpellName, id)
		name = ok and ns.Public(name)
		if name then names[name] = true end
	end
end

function Tracker.ItemUseSpell(id)
	local fn = (C_Item and C_Item.GetItemSpell) or GetItemSpell
	if not fn then return nil end
	local ok, _, spellID = pcall(fn, id)
	return ok and tonumber(ns.Public(spellID)) or nil
end

-- True for a drink (Sage's Tea): its aura is a drink's, not a meal's, and it
-- does not remove Dragonbreath Chili. By the name of the item's use spell,
-- else the catalog's list. "Food & Drink" is a meal.
function Tracker.IsDrink(id)
	local fn = (C_Item and C_Item.GetItemSpell) or GetItemSpell
	local ok, name = pcall(fn or function() end, id)
	name = ok and ns.Public(name)
	if name and EATING_NAMES[name] then return false end
	if name and DRINKING_NAMES[name] then return true end
	return ns.Catalog.DRINKS[id] == true
end

-- When an aura began: its end minus its length (nil when unknown).
local function Since(expires, duration)
	expires, duration = tonumber(ns.Public(expires)), tonumber(ns.Public(duration))
	if expires and duration and expires > 0 and duration > 0 then return expires - duration end
	return nil
end

-- The preset's food or drink used last, and when: its aura is often the game's
-- "Food" or "Drink", which does not tell which one it is. Known from its press
-- (Rebuff.LockMeal), or, eaten from the bags or an action bar, from its count there
-- going down.
local USED_NEAR = 3 -- seconds at most between its use and its aura's start
function Tracker.Used(id) Tracker.used = { id = id, at = GetTime() } end
local foodCounts = {}
local function CountFoods()
	if ns.InCombat() then return end
	local used = false
	for _, e in ipairs(ns.Presets.Enabled(ns.Presets.Active())) do
		local c = ns.Catalog.Get(e.id)
		if c and c.k == "food" and not ns.Catalog.Stacks(e.id) then -- not a rum, drunk at once
			local n, before = ns.Stock.Bags(e.id), foodCounts[e.id]
			foodCounts[e.id] = n
			if before and n < before then Tracker.Used(e.id); used = true end
		end
	end
	local snap = Tracker.snapshot
	if used and (snap.eating or snap.drinking) and not snap.mealId then
		Tracker.ReadMeal()
		if snap.mealId then Tracker.Changed() end
	end
end

-- Reads the meal into the snapshot, out of combat only: eating, drinking
-- (any food or drink, the preset's or not), and when the meal began
-- (eatingSince: its buff comes after a few seconds; a plain water too, its aura is
-- the same; with a meal and a drink, the meal's). mealId: the preset's item being
-- eaten or drunk, by its own aura or as the one just used (Tracker.Used), mealSince:
-- when it began. Also called right before a press: the snapshot comes a moment
-- after the auras.
function Tracker.ReadMeal()
	if ns.InCombat() then return end
	local eating, drinking, ateSince, drankSince, mealId, mealSince = false, false, nil, nil, nil, nil
	local api = C_UnitAuras or {}
	if api.GetPlayerAuraBySpellID then
		for _, e in ipairs(ns.Presets.Enabled(ns.Presets.Active())) do
			local c = ns.Catalog.Get(e.id)
			local spellID = c and c.k == "food" and Tracker.ItemUseSpell(e.id)
			if spellID and spellID ~= c.b then
				local ok, aura = pcall(api.GetPlayerAuraBySpellID, spellID)
				if ok and aura ~= nil then
					local known = not ns.IsSecret(aura)
					local name = known and ns.Public(aura.name)
					local since = known and Since(aura.expirationTime, aura.duration) or nil
					if not mealId then mealId, mealSince = e.id, since end
					local food, drink = name and EATING_NAMES[name], name and DRINKING_NAMES[name]
					-- another name, or hidden: what the item is
					if not (food or drink) then
						drink = Tracker.IsDrink(e.id)
						food = not drink
					end
					if food then eating, ateSince = true, ateSince or since end
					if drink then drinking, drankSince = true, drankSince or since end
				end
			end
		end
	end
	if api.GetAuraDataByIndex then
		for i = 1, 40 do
			local ok, aura = pcall(api.GetAuraDataByIndex, "player", i, "HELPFUL")
			if not ok then break end
			if not ns.IsSecret(aura) then
				if not aura then break end
				local name = ns.Public(aura.name)
				if name and EATING_NAMES[name] then
					eating = true
					ateSince = ateSince or Since(aura.expirationTime, aura.duration)
				end
				if name and DRINKING_NAMES[name] then
					drinking = true
					drankSince = drankSince or Since(aura.expirationTime, aura.duration)
				end
			end
		end
	end
	local used = Tracker.used
	if not mealId and used then
		local since = Tracker.IsDrink(used.id) and drankSince or ateSince
		if since and math.abs(used.at - since) <= USED_NEAR then mealId, mealSince = used.id, since end
	end
	local snap = Tracker.snapshot
	snap.eating, snap.drinking, snap.eatingSince, snap.mealId, snap.mealSince = eating, drinking, ateSince or drankSince, mealId, mealSince
end

local function ReadWellFed()
	if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return nil end
	for i = 1, 40 do
		local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
		if not ok or not aura or ns.IsSecret(aura) then return nil end
		local icon, name = ns.Public(aura.icon), ns.Public(aura.name)
		if icon == WELL_FED_ICON or (name and WELL_FED_NAMES[name]) then
			local exp = ns.Public(aura.expirationTime)
			return { expires = type(exp) == "number" and (exp > 0 and exp or 0) or nil, spellID = ns.Public(aura.spellId),
				duration = Duration(aura.duration) }
		end
	end
end

-- { mh = { temp = rec, imbue = rec }, oh = {...} }; rec = { expires, id }
-- temp: stones and oils; imbue: poisons, firestones, spellstones.
function Tracker.ReadWeapons()
	local out, now = { mh = {}, oh = {} }, Now()
	if C_Item and C_Item.GetWeaponEnchantInfo and Enum and Enum.WeaponSlot and Enum.ItemEnchantType then
		for slot, ws in pairs({ mh = "MainHand", oh = "OffHand" }) do
			local ok, list = pcall(C_Item.GetWeaponEnchantInfo, Enum.WeaponSlot[ws])
			if ok and type(list) == "table" and not ns.IsSecret(list) then
				for _, e in ipairs(list) do
					local has, kind, left = ns.Public(e.hasEnchant), ns.Public(e.enchantType), ns.Public(e.timeLeft)
					if has and type(left) == "number" and left > 0 then
						local key = kind == Enum.ItemEnchantType.Imbue and "imbue" or "temp"
						out[slot][key] = { expires = now + left / 1000, id = ns.Public(e.enchantID or e.enchantId) }
					end
				end
			end
		end
		return out
	end
	if GetWeaponEnchantInfo then
		local ok, hasMH, mhLeft, _, mhID, hasOH, ohLeft, _, ohID = pcall(GetWeaponEnchantInfo)
		if ok then
			mhLeft, ohLeft = ns.Public(mhLeft), ns.Public(ohLeft)
			if ns.Public(hasMH) and type(mhLeft) == "number" then out.mh.temp = { expires = now + mhLeft / 1000, id = ns.Public(mhID) } end
			if ns.Public(hasOH) and type(ohLeft) == "number" then out.oh.temp = { expires = now + ohLeft / 1000, id = ns.Public(ohID) } end
		end
	end
	return out
end

-- The weapon in each hand (Presets.WeaponKind, "none" without one), for the
-- stones, oils and poisons. Read out of combat, when the equipment changes; a hand not read is
-- nil: nothing is refused on it.
Tracker.hands = {}
local handListeners = {}
function Tracker.OnHands(fn) table.insert(handListeners, fn) end -- called when they change
function Tracker.ReadHands()
	if ns.InCombat() or not GetInventoryItemID then return end
	local changed = false
	for _, slot in ipairs({ "mh", "oh" }) do
		local kind = ns.Presets.WeaponKind(slot) or "none"
		changed = changed or Tracker.hands[slot] ~= kind
		Tracker.hands[slot] = kind
	end
	if not changed then return end
	for _, fn in ipairs(handListeners) do ns.SafeCall("weapons changed", fn) end
end

-- Why a weapon enchant (a stone, an oil, a poison) cannot go on its hand:
-- "empty" (no weapon in it: a two-handed weapon in the other, a shield),
-- "weapon" (a ranged one, or not the stone's kind); nil when it can.
local function EnchantRefused(e)
	if e.slot == "auto" then -- left as it is by Entries: no hand suits it
		return Tracker.hands.mh == "none" and Tracker.hands.oh == "none" and "empty" or "weapon"
	end
	local hand = Tracker.hands[e.slot or "mh"]
	if hand == nil or hand == "other" then return nil end
	if hand == "none" then return "empty" end
	if hand == "ranged" then return "weapon" end
	local stone = ns.Catalog.StoneKind(e.id)
	if stone and stone ~= "any" and stone ~= hand then return "weapon" end
end

-- The enabled entries of a preset, an "auto" weapon enchant as one entry for
-- each hand it goes on (auto = true), or itself when no hand suits it. The
-- hands not read yet: the main one.
function Tracker.Entries(p)
	local out = {}
	for _, e in ipairs(ns.Presets.Enabled(p)) do
		if e.slot ~= "auto" then
			out[#out + 1] = e
		else
			local c, any = ns.Catalog.Get(e.id), false
			for _, slot in ipairs({ "mh", "oh" }) do
				local one = { id = e.id, want = e.want, slot = slot, auto = true, light = e.light, manual = e.manual }
				local rec = (Tracker.snapshot.weapons[slot] or {}).temp
				local own = rec and rec.id and c and rec.id == c.e -- on it already: it goes on it
				if (slot == "mh" or Tracker.hands.oh) and (own or not EnchantRefused(one)) then
					out[#out + 1], any = one, true
				end
			end
			if not any then out[#out + 1] = e end
		end
	end
	return out
end

-- The preset's other consumable whose enchant is on that hand, and that e
-- does not stack with: its id.
local function EnchantFrom(entries, e, enchantID)
	for _, o in ipairs(entries) do
		local c = ns.Catalog.Get(o.id)
		if c and c.e == enchantID and ns.Presets.Clash(e, o) then return o.id end
	end
end

-- Buff spells worth reading for a preset: each item's and those of the items
-- it does not stack with (Tracker.Row says which of them cover it): its
-- group's, and those of other groups at least as strong (Catalog.Rivals).
local function SpellsOf(p)
	local spells = {}
	for _, e in ipairs(ns.Presets.Enabled(p)) do
		local c = ns.Catalog.Get(e.id)
		if c and c.b then spells[c.b] = true end
		for _, o in ipairs(ns.Catalog.GroupMembers(c)) do
			if o.b then spells[o.b] = true end
		end
		for _, o in ipairs(ns.Catalog.Rivals(c)) do spells[o.b] = true end
	end
	return spells
end

-- The enchants on the weapons, into the snapshot. The game gives an enchant's
-- time left, not its duration: the longest time left seen since it was
-- applied, at least 30 minutes (stones, oils and poisons).
local function SnapshotWeapons()
	local snap = Tracker.snapshot
	local weapons, now = Tracker.ReadWeapons(), GetTime()
	for slot, keys in pairs(weapons) do
		for key, rec in pairs(keys) do
			local old = snap.weapons[slot] and snap.weapons[slot][key]
			local left = rec.expires - now
			local duration = math.max(left, 1800)
			if old and old.id == rec.id and old.duration and old.expires and rec.expires <= old.expires + 1 then
				duration = math.max(duration, old.duration)
			end
			rec.duration = duration
		end
	end
	snap.weapons = weapons
end

-- The weapons in hand and their enchants as they are now: at a press, the
-- events' reading may be a moment late.
function Tracker.ReadGear()
	if ns.InCombat() then return end
	Tracker.ReadHands()
	SnapshotWeapons()
end

-- The enchant last read on a hand, for a kind ("weapon", "imbue"), or nil.
function Tracker.WeaponRec(kind, slot)
	local w = Tracker.snapshot.weapons[slot] or {}
	return kind == "imbue" and (w.imbue or w.temp) or w.temp
end

-- Reads the auras and weapon enchants, out of combat only (in combat they
-- are hidden from addons: the last reading counts down).
function Tracker.Snapshot()
	if ns.InCombat() then return end
	local snap = Tracker.snapshot
	SnapshotWeapons()
	local restricted = AurasRestricted()
	local auras, old = {}, snap.auras
	for spellID in pairs(SpellsOf(ns.Presets.Active())) do
		local rec = ReadAura(spellID)
		if rec and rec.expires == nil and old[spellID] then
			rec.expires = old[spellID].expires -- end time hidden: keep the known one
			rec.duration = old[spellID].duration
		elseif not rec and restricted and MayBeHidden(spellID) then
			rec = old[spellID]
		end
		auras[spellID] = rec
	end
	local covers = {}
	for stat, fam in pairs(COVERS) do
		for _, id in ipairs(fam.ids) do
			local rec = ReadAura(id)
			if rec then rec.spellID = id; covers[stat] = rec; break end
		end
	end
	snap.covers = covers
	Tracker.ReadMeal()
	local wellFed = ReadWellFed()
	if not wellFed and restricted then wellFed = snap.wellFed end
	snap.auras, snap.wellFed, snap.at, snap.restricted = auras, wellFed, GetTime(), restricted
	Tracker.Changed()
end

local listeners = {}
function Tracker.Listen(fn) table.insert(listeners, fn) end
function Tracker.Changed()
	for _, fn in ipairs(listeners) do ns.SafeCall("Tracker listener", fn) end
end

-------------------------------------------------------------------------------
-- Evaluation
-------------------------------------------------------------------------------
local function Alive(rec, now)
	if not rec then return nil end
	if rec.expires and rec.expires > 0 and rec.expires <= now then return nil end
	return rec
end

-- Seconds left under which a buff is due again: a share of its full
-- duration (settings.refreshShare: 12 = 1/12, 5 min of an hour), an hour
-- assumed when the duration is unknown, and never under refreshMin
-- (2 min by default: a 15 min rum is due with 2 min left, not 1:15),
-- capped at half the duration.
function Tracker.RefreshAt(rec)
	local share = tonumber(ns.settings.refreshShare) or 12
	local duration = rec and rec.duration or 3600
	local floor = math.min(tonumber(ns.settings.refreshMin) or 120, duration / 2)
	return math.max(duration / share, floor)
end

-- Row of one preset item:
--   state   : "active", "low" (time to refresh: Tracker.RefreshAt), "missing",
--             "other" (another enchant on that weapon), "unfit" (cannot go
--             on that weapon, or no weapon in that hand), "stock" (no buff, carried only) or
--             "unknown" (no buff known for the item)
--   unfit   : why ("weapon" or "empty": EnchantRefused)
--   expires : absolute end time, 0 = no end, nil = unknown
--   via     : item whose buff covers this one (same exclusive group: any
--             flask, the preset's, or one at least as strong; another group's that
--             does not stack with it, at least as strong: Catalog.Rivals;
--             or the preset's other enchant for that hand)
-- entries: the preset's (Tracker.Entries; the active one's by default).
function Tracker.Row(e, now, entries)
	now = now or Now()
	local snap, c = Tracker.snapshot, ns.Catalog.Get(e.id)
	local row = { entry = e, id = e.id, c = c, bags = ns.Stock.Bags(e.id) }
	local kind = c and c.k or "other"
	if not Tracker.BUFF_KINDS[kind] then row.state = "stock" return row end
	local rec
	if ns.Catalog.WEAPON_KINDS[kind] then
		rec = Alive(Tracker.WeaponRec(kind, e.slot or "mh"), now)
		-- its own enchant on the weapon: it goes on it, whatever its kind
		if not (rec and rec.id and rec.id == c.e) then
			row.unfit = EnchantRefused(e)
			if row.unfit then row.state = "unfit" return row end
			if rec and rec.id and c.e then
				row.via = EnchantFrom(entries or Tracker.Entries(ns.Presets.Active()), e, rec.id)
				if not row.via then
					row.state, row.expires = "other", rec.expires
					return row
				end
			end
		end
	elseif c and c.b then
		rec = Alive(snap.auras[c.b], now)
		if not rec then
			-- another of its group: a flask, the preset's or not (one already
			-- drunk is not wasted); the preset's whatever its strength (one of
			-- an "or" group); else one at least as strong (a weaker one is
			-- replaced by it)
			local inPreset
			for _, o in ipairs(ns.Catalog.GroupMembers(c)) do
				local r = o.b and o ~= c and Alive(snap.auras[o.b], now)
				if r and c.k ~= "flask" and not ns.Stacking.AtLeastAsStrong(o, c) then
					if inPreset == nil then
						inPreset = {}
						for _, x in ipairs(entries or Tracker.Entries(ns.Presets.Active())) do inPreset[x.id] = true end
					end
					if not inPreset[o.id] then r = nil end
				end
				if r then rec, row.via = r, o.id break end
			end
		end
		if not rec then
			-- one of another group that does not stack with it, at least as
			-- strong: Elixir of the Phalanx for Elixir of Greater Defense
			for _, o in ipairs(ns.Catalog.Rivals(c)) do
				local r = Alive(snap.auras[o.b], now)
				if r then rec, row.via = r, o.id break end
			end
		end
		if not rec and kind == "food" and not ns.Catalog.Stacks(e.id) then rec = Alive(snap.wellFed, now) end
		if not rec and kind == "scroll" then
			-- a stronger class buff of the same stat: the scroll cannot go on
			local stat = (c.gn or ""):lower()
			local cover = snap.covers and Alive(snap.covers[stat], now)
			local fam = COVERS[stat]
			if cover and fam and (fam.amounts[cover.spellID] or math.huge) >= ScrollAmount(c) then
				rec, row.coveredBy = cover, SpellName(cover.spellID)
			elseif (Tracker.blocked[e.id] or 0) > now then
				rec, row.coveredBy = { expires = Tracker.blocked[e.id], duration = 600 }, L["a stronger buff"]
			end
		end
	else
		row.state = "unknown"
		return row
	end
	if not rec then row.state = "missing" return row end
	row.expires, row.duration = rec.expires, rec.duration
	local left = rec.expires and rec.expires > 0 and (rec.expires - now) or nil
	row.state = (left and left < Tracker.RefreshAt(rec)) and "low" or "active"
	return row
end

-- True for what leaves a buff the rebuff button can put back: a weapon
-- enchant, or a kind kept up with a known buff. False for what is only
-- carried (potions, explosives, healthstones, bandages...).
function Tracker.GivesBuff(c)
	return c ~= nil and (ns.Catalog.WEAPON_KINDS[c.k] or (Tracker.BUFF_KINDS[c.k] and c.b ~= nil)) and true or false
end

-- True for a stone, an oil or a poison that goes on no weapon in hand.
function Tracker.Unfit(e, entries)
	local c = ns.Catalog.Get(e.id)
	return c ~= nil and ns.Catalog.WEAPON_KINDS[c.k] == true and Tracker.Row(e, nil, entries).state == "unfit"
end

local HAND_DUE = { missing = true, low = true, other = true }
-- row.mark = true on the weapon enchants' lines when there are some for both
-- hands: each line then says its hand. row.short = true when the bags hold
-- fewer of it than the hands it is due on.
function Tracker.Rows(p)
	local now, rows, entries, hands = Now(), {}, Tracker.Entries(p), {}
	local light = ns.Presets.LightMode(p)
	for _, e in ipairs(entries) do
		local row = Tracker.Row(e, now, entries)
		-- light mode: the others keep their state, the button leaves them
		row.notLight = light and not e.light or nil
		rows[#rows + 1] = row
		if row.c and ns.Catalog.WEAPON_KINDS[row.c.k] and e.slot ~= "auto" then hands[e.slot or "mh"] = true end
	end
	if hands.mh and hands.oh then
		local due = {}
		for _, row in ipairs(rows) do
			if row.c and ns.Catalog.WEAPON_KINDS[row.c.k] and row.entry.slot ~= "auto" then
				row.mark = true
				if HAND_DUE[row.state] then due[row.id] = (due[row.id] or 0) + 1 end
			end
		end
		for _, row in ipairs(rows) do
			if row.mark and HAND_DUE[row.state] and row.bags < due[row.id] then row.short = true end
		end
	end
	return rows
end

-- "52:10", "1:04:30", "45s"; "" when unknown, "∞" without end.
function Tracker.FormatLeft(expires, now)
	if expires == nil then return "" end
	if expires == 0 then return "" end
	local left = math.max(0, expires - (now or Now()))
	if left < 60 then return string.format("%ds", left) end
	local h, m, s = math.floor(left / 3600), math.floor(left % 3600 / 60), math.floor(left % 60)
	if h > 0 then return string.format("%d:%02d:%02d", h, m, s) end
	return string.format("%d:%02d", m, s)
end

-- The same on an icon: "1h", "52m", "45s".
function Tracker.FormatShort(expires, now)
	if expires == nil or expires == 0 then return "" end
	local left = math.max(0, expires - (now or Now()))
	if left < 60 then return string.format("%ds", left) end
	if left < 3600 then return string.format("%dm", math.floor(left / 60)) end
	return string.format("%dh", math.floor(left / 3600))
end

function Tracker.OnLogin()
	AddClientNames()
	local snapshot = ns.Debounce(0.2, Tracker.Snapshot, "buffs read")
	ns.OnPlayer("UNIT_AURA", function() if not ns.InCombat() then snapshot() end end)
	ns.OnPlayer("UNIT_INVENTORY_CHANGED", function() if not ns.InCombat() then snapshot() end end)
	-- the weapons in hand: when they change, and after a fight (changed in it)
	local hands = ns.Debounce(0.2, function() Tracker.ReadHands(); Tracker.Snapshot() end, "weapons read")
	ns.On("PLAYER_EQUIPMENT_CHANGED", function(_, slot) if slot == 16 or slot == 17 then hands() end end)
	ns.On("PLAYER_REGEN_ENABLED", hands)
	ns.On("PLAYER_ENTERING_WORLD", hands)
	ns.Presets.Listen(snapshot)
	ns.Presets.Listen(CountFoods)
	ns.Stock.Listen(CountFoods)
	CountFoods()
	Tracker.ReadHands()
	Tracker.Snapshot()
end
ns.RegisterModule(Tracker)
