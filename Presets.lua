-- ShConsums - Presets
-- A preset is a list of consumables for an activity:
--   { id, name, class, auto, cond, items = { { id = itemID, want = n, slot = "mh"|"oh"|"auto" }, ... } }
-- class    : class file name of the characters it applies to
-- auto     : activates by itself when cond matches (Context.Matches)
-- want     : how many to carry (shopping list)
-- slot     : weapon hand for stones, oils and imbues (none: the main hand);
--            "auto": each melee weapon in hand it goes on (Tracker.Entries),
--            want still the total to carry
-- light    : part of the light mode (below), where the rebuff button uses
--            only these
-- manual   : never used by the rebuff button (tracked, used by a click on
--            its line); the flasks and the Blasted Lands' are added so
-- The active preset is the one the character forced, else the first
-- automatic preset of its class (list order = priority) whose condition
-- matches.
local _, ns = ...
local L = ns.L -- the client's language (Locales.lua)

local Presets = { name = "Presets" }
ns.Presets = Presets

local listeners = {}
function Presets.Listen(fn) table.insert(listeners, fn) end
function Presets.Changed()
	Presets.DropLightModes()
	Presets.Resolve()
	for _, fn in ipairs(listeners) do ns.SafeCall("Presets listener", fn) end
end

function Presets.All() return ns.db.presets end

function Presets.Get(id)
	for _, p in ipairs(ns.db.presets) do if p.id == id then return p end end
end

-- Presets of the character's class, in priority order.
-- Who sees a preset (p.scope): its class (nil, the default), only the
-- character who made it ("char", p.owner = "Name-Realm"), or every
-- character ("all").
function Presets.Visible(p)
	if not p then return false end
	if p.scope == "all" then return true end
	if p.scope == "char" then return p.owner == ns.CharKey() end
	return p.class == (ns.ClassInfo())
end

function Presets.Mine()
	local out = {}
	for _, p in ipairs(ns.db.presets) do
		if Presets.Visible(p) then out[#out + 1] = p end
	end
	return out
end

-- Who may change who sees a preset: the character who made it (older
-- presets: any character who sees it, who then counts as its maker).
function Presets.CanShare(p)
	return p ~= nil and (p.creator == nil or p.creator == ns.CharKey())
end

-- "Jaina" from "Jaina-Forever".
function Presets.CreatorName(p)
	return p and p.creator and (p.creator:match("^(.-)%-") or p.creator) or nil
end

-- scope: "char", "class" or "all". Taken from this character: its name for
-- "char", its class for "class". Only its maker changes it (CanShare).
function Presets.SetScope(p, scope)
	if not Presets.CanShare(p) then return false end
	p.creator = p.creator or ns.CharKey()
	p.scope = (scope == "char" or scope == "all") and scope or nil
	p.owner = scope == "char" and ns.CharKey() or nil
	if scope == "class" or scope == "char" then p.class = (ns.ClassInfo()) end
	Presets.Changed()
	return true
end

-- False for an item another class only can use (a preset for every
-- character): kept in the list, left out of the tracker and the shopping.
function Presets.ForMyClass(id)
	local c = ns.Catalog.Get(id)
	return not c or ns.Catalog.UsableByClass(c)
end

function Presets.New(name, copyFrom)
	local db = ns.db
	local p = { id = db.nextId, name = name or L["New preset"], class = (ns.ClassInfo()), auto = true, cond = {}, items = {},
		creator = ns.CharKey() }
	db.nextId = db.nextId + 1
	if copyFrom then
		p.auto, p.unset = copyFrom.auto, copyFrom.unset
		p.scope, p.owner = copyFrom.scope, copyFrom.owner
		-- a copy of another character's preset: this character's own
		if copyFrom.creator and copyFrom.creator ~= ns.CharKey() and p.scope ~= nil then
			p.scope, p.owner = "char", ns.CharKey()
		end
		for k, set in pairs(copyFrom.cond or {}) do
			p.cond[k] = {}
			for v in pairs(set) do p.cond[k][v] = true end
		end
		for _, e in ipairs(copyFrom.items) do p.items[#p.items + 1] = { id = e.id, want = e.want, slot = e.slot, light = e.light, manual = e.manual } end
	end
	table.insert(db.presets, 1, p) -- a new preset is the most specific: first
	Presets.Changed()
	return p
end

function Presets.Delete(id)
	for i, p in ipairs(ns.db.presets) do
		if p.id == id then table.remove(ns.db.presets, i) break end
	end
	for _, char in pairs(ns.db.chars) do
		if char.forced == id then char.forced = nil end
	end
	Presets.Changed()
end

-- Moves a preset up (-1) or down (+1) among the presets this character sees.
function Presets.Move(id, dir)
	local list = ns.db.presets
	local index
	for i, p in ipairs(list) do if p.id == id then index = i break end end
	if not index then return end
	local j = index + dir
	while list[j] and not Presets.Visible(list[j]) do j = j + dir end
	if not list[j] then return end
	list[index], list[j] = list[j], list[index]
	Presets.Changed()
end

-- Moves a preset to the place of another one (drag and drop in the list).
function Presets.MoveTo(id, targetId)
	local list, from, to = ns.db.presets
	for i, p in ipairs(list) do
		if p.id == id then from = i end
		if p.id == targetId then to = i end
	end
	if not from or not to or from == to then return end
	local p = table.remove(list, from)
	table.insert(list, to, p)
	Presets.Changed()
end

-------------------------------------------------------------------------------
-- Items
-------------------------------------------------------------------------------
-- at: its place in the list (the end by default).
function Presets.AddItem(p, itemID, at)
	if ns.Catalog.IsHealthstone(itemID) then
		ns.Print(L["healthstones are not in presets: the Raid buffs tab expects one when a warlock is in the group."])
		return nil
	end
	for _, e in ipairs(p.items) do if e.id == itemID then return e end end
	local c = ns.Catalog.Get(itemID)
	local e = { id = itemID }
	Presets.SetDefaultWant(e)
	if c and ns.Catalog.WEAPON_KINDS[c.k] then
		-- a stone or an oil: the weapons in hand decide. The others (poisons):
		-- a hand each, the second on the off hand (the first would take both).
		e.slot = c.k == "weapon" and "auto" or "mh"
		for _, o in ipairs(c.k ~= "weapon" and p.items or {}) do
			local oc = ns.Catalog.Get(o.id)
			if oc and oc.k == c.k and o.slot == "mh" then e.slot = "oh" end
		end
	end
	if Presets.SetDefaultManual(e) then ns.ConfigUI.ManualTip(p, itemID) end
	table.insert(p.items, math.min(at or math.huge, #p.items + 1), e)
	Presets.Changed()
	return e
end

-- The mark a new entry starts with; only as it is made: taken off by the
-- player, nothing puts it back. True when marked.
function Presets.SetDefaultManual(e)
	e.manual = ns.Catalog.ManualByDefault(e.id) or nil
	return e.manual == true
end

-- Stack size of an item, or nil while the client has not loaded it.
function Presets.StackSize(id)
	local n
	if C_Item and C_Item.GetItemMaxStackSizeByID then
		local ok, v = pcall(C_Item.GetItemMaxStackSizeByID, id)
		if ok then n = v end
	end
	if not n and C_Item and C_Item.GetItemInfo then n = select(8, C_Item.GetItemInfo(id)) end
	if not n and GetItemInfo then n = select(8, GetItemInfo(id)) end
	n = tonumber(ns.Public(n))
	if n and n > 0 then return n end
	if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
	return nil
end

-- Kinds carried by a set count rather than a stack: two flasks, 4 hours,
-- a raid night (a stack would make the shopping cost far more for nothing).
Presets.FIXED_WANT = { flask = 2 }

-- A new item carries one stack (a set count for some kinds). Until the
-- client knows the stack size, a count by kind stands in and stackPending
-- asks for the stack once loaded (Presets.OnItemInfo); editing the count
-- clears it.
function Presets.SetDefaultWant(e)
	local unique = ns.Catalog.UniqueCount(e.id)
	if unique then e.want, e.stackPending = unique, nil; return end
	local c = ns.Catalog.Get(e.id)
	local fixed = c and Presets.FIXED_WANT[c.k]
	if fixed then e.want, e.stackPending = fixed, nil; return end
	local stack = Presets.StackSize(e.id)
	if stack then
		e.want, e.stackPending = stack, nil
	else
		e.want, e.stackPending = Presets.DEFAULT_WANT[c and c.k or "other"] or 1, true
	end
end

function Presets.OnItemInfo(_, itemID)
	itemID = tonumber(itemID)
	if not itemID then return end
	local stack, changed = nil, false
	for _, p in ipairs(ns.db.presets) do
		for _, e in ipairs(p.items) do
			if e.stackPending and e.id == itemID then
				stack = stack or Presets.StackSize(itemID)
				if stack then e.want, e.stackPending, changed = stack, nil, true end
			end
			if e.id == itemID and Presets.CapUnique(e) then changed = true end
		end
	end
	if changed then Presets.Changed() end
end

-- A unique item (R.O.I.D.S.): never more to carry than one may have.
-- True when the count changed.
function Presets.CapUnique(e)
	local unique = ns.Catalog.UniqueCount(e.id)
	if unique and (e.want or 0) > unique then
		e.want, e.stackPending = unique, nil
		return true
	end
	return false
end

-- Count to carry while the stack size is unknown, by kind.
Presets.DEFAULT_WANT = { flask = 2, elixir = 4, food = 4, weapon = 4, imbue = 4, scroll = 2, potion = 5,
	explosive = 10, conjured = 1, other = 2, device = 1, herb = 5, bandage = 10 }

-- Adds the consumables WoWSims sets up for a spec (WowSimsPresets.lua);
-- items already in the preset are kept as they are. Returns how many were added.
-------------------------------------------------------------------------------
-- WoWSims setups merged: the setups of one sim that differ only by the weapon
-- stones (the equipped weapons decide: one or two hands, a blade or a blunt
-- weapon) or by a potion are one, its stones chosen for the weapons.
-------------------------------------------------------------------------------
local BLADE = { [0] = true, [1] = true, [6] = true, [7] = true, [8] = true, [15] = true } -- axes, polearms, swords, daggers
-- maces, staves, fist weapons (13: assumed blunt, to be checked in game)
local BLUNT = { [4] = true, [5] = true, [10] = true, [13] = true }
local RANGED = { [2] = true, [3] = true, [16] = true, [18] = true, [19] = true } -- bows, guns, thrown, crossbows, wands

local function IsPotion(id) local c = ns.Catalog.Get(id); return c ~= nil and c.k == "potion" end

-- "blade", "blunt", "ranged", "other" (a weapon of another kind, or not
-- known yet) or nil (no weapon in that hand: a shield, an off-hand item, empty).
function Presets.WeaponKind(slot)
	local itemID = GetInventoryItemID and GetInventoryItemID("player", slot == "oh" and 17 or 16)
	if not itemID then return nil end
	local fn = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
	if not fn then return "other" end
	local _, _, _, _, _, classID, subclassID = fn(itemID)
	if classID == nil then return "other" end
	if classID ~= 2 then return nil end
	if BLADE[subclassID] then return "blade" elseif BLUNT[subclassID] then return "blunt" end
	return RANGED[subclassID] and "ranged" or "other"
end

-- The stone of the other family and the same tier (Dense Sharpening Stone /
-- Dense Weightstone), by its English name.
local byName
local function Sibling(id)
	local c = ns.Catalog.Get(id)
	if not c then return nil end
	if not byName then
		byName = {}
		for cid, cc in pairs(ns.Catalog.byId or {}) do if cc.n then byName[cc.n] = cid end end
	end
	local other = c.n:find("Sharpening Stone") and c.n:gsub("Sharpening Stone", "Weightstone")
		or c.n:gsub("Weightstone", "Sharpening Stone")
	return byName[other]
end

-- The stone of a hand for its weapon, among a merged setup's candidates.
function Presets.FitStone(slot, candidates)
	if not candidates or #candidates == 0 then return nil end
	local kind = Presets.WeaponKind(slot)
	if kind == nil or kind == "ranged" then return nil end -- no melee weapon in that hand
	if kind == "other" then return candidates[1] end
	for _, id in ipairs(candidates) do
		local k = ns.Catalog.StoneKind(id)
		if k == "any" or k == kind then return id end
	end
	for _, id in ipairs(candidates) do
		local s = Sibling(id)
		if s and ns.Catalog.StoneKind(s) == kind then return s end
	end
end

local function Merge(members)
	local first = members[1]
	local sim = { cls = first.cls, spec = first.spec, members = members, items = {}, stones = { mh = {}, oh = {} } }
	local seen, stoneSeen = {}, {}
	for _, m in ipairs(members) do
		for _, pick in ipairs(m.items) do
			local id, slot = pick[1], pick[2]
			if slot and ns.Catalog.StoneKind(id) then
				local key = slot .. id
				if not stoneSeen[key] then stoneSeen[key] = true; table.insert(sim.stones[slot], id) end
			else
				local key = id .. ":" .. (slot or "")
				if not seen[key] then seen[key] = true; sim.items[#sim.items + 1] = pick end
			end
		end
	end
	return sim
end

-- The hands of a setup's picks ({ id, slot }): a stone or an oil set up for
-- one hand only, or the same one for both, is one pick on "auto" (the weapons
-- in hand decide). So are a stone for blades and one for blunt weapons, a hand
-- each: never both on one weapon, they follow the weapons when they change.
-- With another enchant on the other hand, and for the poisons and imbues, the
-- hands are kept.
local OPPOSITE = { blade = "blunt", blunt = "blade" }
local function PairedWith(id, other)
	local opposite, found = OPPOSITE[ns.Catalog.StoneKind(id)], false
	for o in pairs(opposite and other or {}) do
		local c = ns.Catalog.Get(o)
		if not c then return false end -- unknown: its hand kept, this one's too
		if c.k == "weapon" then -- (a poison goes beside a stone)
			if ns.Catalog.StoneKind(o) ~= opposite then return false end
			found = true
		end
	end
	return found
end
function Presets.AutoHands(picks)
	local hands = { mh = {}, oh = {} }
	for _, pick in ipairs(picks) do
		if hands[pick[2]] then hands[pick[2]][pick[1]] = true end
	end
	local out, done = {}, {}
	for _, pick in ipairs(picks) do
		local id, slot = pick[1], pick[2]
		local c = ns.Catalog.Get(id)
		local other = hands[slot] and hands[slot == "mh" and "oh" or "mh"]
		if other and c and c.k == "weapon" and (other[id] or next(other) == nil or PairedWith(id, other)) then
			if not done[id] then done[id] = true; out[#out + 1] = { id, "auto" } end
		else
			out[#out + 1] = pick
		end
	end
	return out
end

-- The same stone or oil in two entries (a hand each: imports, older presets):
-- one, on "auto", at the first one's place, carrying both counts. Entries set
-- apart (Light, Manual, disabled) stay so. True when some were merged.
function Presets.MergeHands(p)
	local merged = false
	for i = #p.items, 2, -1 do
		local e = p.items[i]
		local c = ns.Catalog.Get(e.id)
		for j = 1, (c and c.k == "weapon") and i - 1 or 0 do
			local o = p.items[j]
			if o.id == e.id and not o.off == not e.off and not o.light == not e.light and not o.manual == not e.manual then
				if (o.slot or "mh") ~= (e.slot or "mh") then o.slot = "auto" end
				o.want = (o.want or 0) + (e.want or 0)
				-- a count still to become a stack: only when both are
				o.stackPending = o.stackPending and e.stackPending or nil
				table.remove(p.items, i)
				merged = true
				break
			end
		end
	end
	return merged
end

-- Whether a preset has a stone or an oil on a set hand (none: the main one).
local function HasFixedHand(p)
	for _, e in ipairs(p.items) do
		local c = ns.Catalog.Get(e.id)
		if c and c.k == "weapon" and e.slot ~= "auto" then return true end
	end
	return false
end

function Presets.ImportWowSims(p, sim)
	local added, marked = 0, nil
	local picks = {}
	for _, pick in ipairs(sim.items) do picks[#picks + 1] = pick end
	-- a merged setup: the stones for the weapons in hand
	for _, slot in ipairs({ "mh", "oh" }) do
		local id = sim.stones and Presets.FitStone(slot, sim.stones[slot])
		if id then picks[#picks + 1] = { id, slot } end
	end
	-- a preset that already sets its hands: "auto" would meet them
	if not HasFixedHand(p) then picks = Presets.AutoHands(picks) end
	for _, pick in ipairs(picks) do
		local id, slot = pick[1], pick[2]
		local exists = ns.Catalog.IsHealthstone(id) -- the Raid buffs tab's
		for _, e in ipairs(p.items) do
			if e.id == id and (e.slot == "auto" or (e.slot or "mh") == (slot or e.slot or "mh")) then exists = true end
		end
		if not exists then
			local e = { id = id, slot = slot }
			Presets.SetDefaultWant(e)
			if Presets.SetDefaultManual(e) then marked = marked or id end
			table.insert(p.items, e)
			added = added + 1
		end
	end
	Presets.MergeHands(p)
	if marked then ns.ConfigUI.ManualTip(p, marked) end
	Presets.Changed()
	return added
end

-- WoWSims setups for the character's class (or classID), merged where
-- only the weapon stones or a potion set them apart.
function Presets.WowSimsForClass(classID)
	if not classID then classID = select(2, ns.ClassInfo()) end
	local groups, out = {}, {}
	for _, sim in ipairs(ns.WOWSIMS_PRESETS or {}) do
		if sim.cls == classID then
			local core = {}
			for _, pick in ipairs(sim.items) do
				if not (pick[2] and ns.Catalog.StoneKind(pick[1])) and not IsPotion(pick[1]) then
					core[#core + 1] = pick[1] .. ":" .. (pick[2] or "")
				end
			end
			table.sort(core)
			local key = sim.spec .. "|" .. table.concat(core, ",")
			if not groups[key] then
				groups[key] = {}
				out[#out + 1] = groups[key]
			end
			table.insert(groups[key], sim)
		end
	end
	for i, members in ipairs(out) do out[i] = #members == 1 and members[1] or Merge(members) end
	return out
end

-- Every preset of the class merged: the largest count of each item.
function Presets.Combined()
	local merged, order = {}, {}
	for _, p in ipairs(Presets.Mine()) do
		for _, e in ipairs(Presets.Enabled(p)) do
			local key = e.id .. ":" .. (e.slot or "")
			if not merged[key] then
				merged[key] = { id = e.id, slot = e.slot, want = e.want or 0 }
				order[#order + 1] = merged[key]
			elseif (e.want or 0) > merged[key].want then
				merged[key].want = e.want
			end
		end
	end
	-- the same stone on both hands is carried once per hand: sum per item
	local byItem, items = {}, {}
	for _, e in ipairs(order) do
		if byItem[e.id] then byItem[e.id].want = byItem[e.id].want + e.want
		else byItem[e.id] = { id = e.id, want = e.want }; items[#items + 1] = byItem[e.id] end
	end
	return { id = 0, name = L["All my presets"], items = items, cond = {} }
end

-- Items of a preset that are not turned off (e.off: kept in the list for
-- later, ignored everywhere else).
-- classID: another character's (its preset prepared by this one).
function Presets.Enabled(p, classID)
	local out = {}
	for _, e in ipairs(p and p.items or {}) do
		local c = classID and ns.Catalog.Get(e.id)
		local usable = classID and (not c or ns.Catalog.UsableByClass(c, classID)) or (not classID and Presets.ForMyClass(e.id))
		if not e.off and usable then out[#out + 1] = e end
	end
	return out
end

-------------------------------------------------------------------------------
-- Light mode: a preset with consumables marked Light (e.light) can be
-- switched to them alone, for the trash or the first tries. It limits the
-- rebuff button and the costs: the shopping and the bag room count every
-- consumable.
-- Kept for each preset, by character (char.lightMode = { [preset id] = true }).
-------------------------------------------------------------------------------
Presets.LIGHT_COLOR, Presets.LIGHT_RGB = "4dd9c7", { 0.3, 0.85, 0.78 }
Presets.LIGHT_ICON = "Interface\\Icons\\INV_Feather_01"
-- "Manual" (e.manual): the rebuff button skips it, in both modes
Presets.MANUAL_COLOR, Presets.MANUAL_RGB = "f5bd70", { 0.96, 0.74, 0.44 }
Presets.MANUAL_TEXT = L["The rebuff button skips it. Use it yourself, or click its line in the tracker."]

function Presets.HasLight(p)
	-- one of Presets.Enabled, without its list: asked at each redraw
	for _, e in ipairs(p and p.items or {}) do
		if e.light and not e.off and Presets.ForMyClass(e.id) then return true end
	end
	return false
end

function Presets.LightMode(p)
	local modes = ns.char.lightMode
	return p ~= nil and modes ~= nil and modes[p.id] == true and Presets.HasLight(p)
end

-- A preset deleted, or without any consumable marked Light left: back to
-- normal for good (one marked later starts in normal mode).
function Presets.DropLightModes()
	local modes = ns.char.lightMode
	if not modes then return end
	for id in pairs(modes) do
		if not Presets.HasLight(Presets.Get(id)) then modes[id] = nil end
	end
	if not next(modes) then ns.char.lightMode = nil end
end

-- A preset from one mode to the other: the active one (the tracker's header,
-- the key, /prep light), or p (the editor's Order drawer). Never in combat: the tracker's lines would change there
-- without the rebuff button.
function Presets.ToggleLight(p)
	if ns.InCombat() then return ns.Print(L["Not during a fight"]) end
	p = p or Presets.Active()
	if not p then return ns.Print(L["no active preset"]) end
	if not Presets.HasLight(p) then
		return ns.Print(L["no consumable of %s is marked Light: click Light on its line in the preset (/prep)."], p.name)
	end
	local on = not Presets.LightMode(p)
	ns.char.lightMode = ns.char.lightMode or {}
	ns.char.lightMode[p.id] = on or nil
	Presets.Changed()
end

function Presets.RemoveItem(p, index)
	table.remove(p.items, index)
	Presets.Changed()
end

-- Moves an item to another place in the list (the tracker shows them in
-- this order).
function Presets.MoveItem(p, from, to)
	local n = #p.items
	if not (p.items[from] and to >= 1 and to <= n) or from == to then return end
	table.insert(p.items, to, table.remove(p.items, from))
	Presets.Changed()
end

-- Two enchants of one kind that can meet on a hand: "auto" is on both, but a
-- stone for blades and one for blunt weapons never go on the same weapon.
local function SameHand(a, b)
	if a.slot ~= "auto" and b.slot ~= "auto" then return (a.slot or "mh") == (b.slot or "mh") end
	local ka, kb = ns.Catalog.StoneKind(a.id), ns.Catalog.StoneKind(b.id)
	return not ((ka == "blade" and kb == "blunt") or (ka == "blunt" and kb == "blade"))
end

-- Two entries of a preset that do not stack, one or the other: the same
-- exclusive group, two flasks, two Well Fed foods, two enchants of one kind
-- on the same hand.
function Presets.Clash(a, b)
	local ca, cb = ns.Catalog.Get(a.id), ns.Catalog.Get(b.id)
	if a == b or not (ca and cb) then return false end
	return ns.Catalog.SameGroup(ca, cb)
		or (ca.k == "food" and cb.k == "food" and not (ns.Catalog.Stacks(a.id) or ns.Catalog.Stacks(b.id)))
		or (ns.Catalog.WEAPON_KINDS[ca.k] and ca.k == cb.k and SameHand(a, b)) or false
end

-- [index] = { names of the other items of the preset it does not stack with }
function Presets.Conflicts(p)
	local out = {}
	for i, a in ipairs(p.items) do
		for _, b in ipairs(p.items) do
			if not a.off and not b.off and Presets.Clash(a, b) then
				out[i] = out[i] or {}
				table.insert(out[i], ns.Catalog.Name(b.id))
			end
		end
	end
	return out
end

-------------------------------------------------------------------------------
-- Active preset
-------------------------------------------------------------------------------
function Presets.Match(ctx)
	for _, p in ipairs(Presets.Mine()) do
		if p.auto and ns.Context.Matches(p.cond, ctx) then return p end
	end
end

-- Returns the active preset and how it was chosen ("forced" / "auto").
function Presets.Resolve()
	local forced = ns.char.forced and Presets.Get(ns.char.forced)
	if not Presets.Visible(forced) then forced = nil end
	local active, how
	if forced then active, how = forced, "forced"
	else
		ns.char.forced = nil
		active = Presets.Match()
		how = active and "auto" or nil
	end
	Presets.active, Presets.how = active, how
	return active, how
end

function Presets.Active() return Presets.active, Presets.how end

-- id: a preset to force, or nil to go back to automatic.
function Presets.Force(id)
	ns.char.forced = id
	Presets.Changed()
end

-- This character's bank, then its mailbox; the mailbox first when it is the one
-- open: what is in reach is what is taken.
local function BankAndMail(need, bank, mail)
	if ns.Stock.mailOpen then
		local fromMail = math.min(need, mail)
		return math.min(need - fromMail, bank), fromMail
	end
	local fromBank = math.min(need, bank)
	return fromBank, math.min(need - fromBank, mail)
end

-------------------------------------------------------------------------------
-- Shopping list: what is missing in the bags, and what the bank can cover.
-------------------------------------------------------------------------------
-- forKey: another character of the account ("Name-Realm") this one prepares
-- for: its bags and counts, its bank and mail first, then what this one has
-- ("here"), then the others.
function Presets.Shopping(p, forKey)
	if forKey and forKey ~= ns.CharKey() then return Presets.ShoppingFor(p, forKey) end
	local rows, wants, order = {}, {}, {}
	local others -- the other characters, once for the whole list
	for _, e in ipairs(Presets.Enabled(p)) do
		if not wants[e.id] then order[#order + 1] = e.id end
		wants[e.id] = (wants[e.id] or 0) + (e.want or 0)
	end
	for _, id in ipairs(order) do
		local e = { id = id }
		local want = wants[id]
		local bags, bank = ns.Stock.Bags(e.id), ns.Stock.Bank(e.id)
		local need = math.max(0, want - bags)
		local source = ns.Catalog.Source(e.id)
		if source then
			-- traded in the raid (healthstones): neither the bank nor a shop
			rows[#rows + 1] = { id = e.id, want = want, bags = bags, bank = 0, need = need,
				fromBank = 0, fromMail = 0, fromAlts = 0, alts = {}, toGet = 0, ask = need, source = source }
		else
			-- the bank, then the mailbox, then the other characters, then buy
			local fromBank, fromMail = BankAndMail(need, bank, ns.Stock.Mail(e.id))
			local left = need - fromBank - fromMail
			-- bound or conjured: no other character can send it, no shop sells it
			local canMove, why = ns.Catalog.Tradable(e.id)
			local alts, fromAlts = {}, 0
			local ask = left > 0 and canMove ~= false
			others = others or ask and ns.Stock.OtherChars() or nil
			for _, a in ipairs(ask and ns.Stock.Alts(e.id, nil, others) or {}) do
				local take = math.min(left - fromAlts, a.n)
				if take > 0 then
					alts[#alts + 1] = { name = a.name, n = take, where = a.mail > 0 and "mail" or (a.bags > 0 and "bags" or "bank") }
					fromAlts = fromAlts + take
				end
			end
			rows[#rows + 1] = { id = e.id, want = want, bags = bags, bank = bank, need = need,
				fromBank = fromBank, fromMail = fromMail, fromAlts = fromAlts, alts = alts,
				toGet = left - fromAlts, ask = 0, untradable = canMove == false and why or nil }
		end
	end
	return rows
end

function Presets.ShoppingFor(p, forKey)
	local target = ns.db.chars[forKey] or {}
	local rows, wants, order = {}, {}, {}
	local others
	for _, e in ipairs(Presets.Enabled(p, target.classID)) do
		if not wants[e.id] then order[#order + 1] = e.id end
		wants[e.id] = (wants[e.id] or 0) + (e.want or 0)
	end
	for _, id in ipairs(order) do
		local want = wants[id]
		local bags, bank, mail = ns.Stock.Of(forKey, id)
		local need = math.max(0, want - bags)
		local source = ns.Catalog.Source(id)
		if source then
			rows[#rows + 1] = { id = id, want = want, bags = bags, bank = 0, need = need, fromBank = 0, fromMail = 0,
				fromHere = 0, fromAlts = 0, alts = {}, toGet = 0, ask = need, source = source == "self" and "other" or source }
		else
			local fromBank = math.min(need, bank)
			local left = need - fromBank
			local fromMail = math.min(left, mail)
			left = left - fromMail
			-- bound or conjured: only what it has itself counts (no mail from
			-- here or the others, no shop)
			local canMove, why = ns.Catalog.Tradable(id)
			local moves = canMove ~= false
			-- this character: its bags (and the mail being written), its bank,
			-- then its mailbox (bought at the auction house for the other one)
			local fromHereBags = moves and math.min(left, ns.Stock.Bags(id) + ns.Stock.Attached(id)) or 0
			left = left - fromHereBags
			local fromHereBank, fromHereMail = 0, 0
			if moves then fromHereBank, fromHereMail = BankAndMail(left, ns.Stock.Bank(id), ns.Stock.Mail(id)) end
			left = left - fromHereBank - fromHereMail
			local fromHere = fromHereBags + fromHereBank
			local alts, fromAlts = {}, 0
			local ask = left > 0 and moves
			others = others or ask and ns.Stock.OtherChars() or nil
			for _, a in ipairs(ask and ns.Stock.Alts(id, forKey, others) or {}) do
				local take = math.min(left - fromAlts, a.n)
				if take > 0 then
					alts[#alts + 1] = { name = a.name, n = take, where = a.mail > 0 and "mail" or (a.bags > 0 and "bags" or "bank") }
					fromAlts = fromAlts + take
				end
			end
			rows[#rows + 1] = { id = id, want = want, bags = bags, bank = bank, need = need, fromBank = fromBank,
				fromMail = fromMail, fromHere = fromHere, fromHereBags = fromHereBags, fromHereBank = fromHereBank,
				fromHereMail = fromHereMail, fromAlts = fromAlts, alts = alts, toGet = left - fromAlts, ask = 0,
				forName = target.name or forKey, untradable = not moves and why or nil }
		end
	end
	return rows
end

-- What is left: to buy, or to farm (bound: no shop sells it) or conjure.
local UNTRADABLE = {
	bop = L["%d to farm (binds when picked up: no mail, no auction house)"],
	quest = L["%d to farm (a quest item: no mail, no auction house)"],
}
function Presets.ToGetText(r)
	local n = r.toGet
	if r.untradable == "conjured" then
		return { L["%d to conjure (conjured: no mail, no auction house)"]:format(n), "farm", L["%d conjure"]:format(n) }
	elseif r.untradable then
		return { (UNTRADABLE[r.untradable] or UNTRADABLE.bop):format(n), "farm", L["%d farm"]:format(n) }
	end
	return { L["%d to buy"]:format(n), "get", L["%d buy"]:format(n) }
end

local function AskText(r)
	local full = r.source == "self" and L["to conjure"] or (r.source == "other" and L["to conjure (its own)"] or L["ask a warlock"])
	return { full, "ask", r.source == "warlock" and L["warlock"] or L["conjure"] }
end

-- Where a shopping row's missing ones come from: { { text, kind } }, kind
-- bank / mail / alt / get / ask ("1 from the bank", "3 from Mule (mail)").
function Presets.HowToGet(r)
	-- { full text, kind, short text (the tracker's column) }
	local out = {}
	local function add(n, kind, short, full, whose)
		if (n or 0) > 0 then out[#out + 1] = { full:format(n, whose), kind, short:format(n, whose) } end
	end
	-- the open mailbox's attachments come whole: "20 mail, +15 extra"
	local function Extra()
		if (r.mailExtra or 0) == 0 then return end
		local h, more = out[#out], L[", +%d extra"]:format(r.mailExtra)
		h[1], h[3] = h[1] .. more, h[3] .. more
	end
	-- preparing for another character: every place named by whose it is
	-- ("2 Chat bank", "4 Mule bags"), the two characters being in play
	if r.forName then
		local them, me = r.forName, (ns.char.name or UnitName("player") or L["this character"])
		add(r.fromBank, "bank", L["%d %s bank"], L["%d in %s's bank"], them)
		add(r.fromMail, "mail", L["%d %s mail"], L["%d in %s's mailbox"], them)
		add(r.fromHereBags, "here", L["%d %s bags"], L["%d in %s's bags (this character)"], me)
		add(r.fromHereBank, "here", L["%d %s bank"], L["%d in %s's bank (this character)"], me)
		add(r.mailTotal or r.fromHereMail, "here", L["%d %s mail"], L["%d in %s's mailbox (this character)"], me)
		Extra()
		for _, a in ipairs(r.alts or {}) do
			if a.where == "mail" then add(a.n, "alt", L["%d %s mail"], L["%d in %s's mailbox"], a.name)
			elseif a.where == "bank" then add(a.n, "alt", L["%d %s bank"], L["%d in %s's bank"], a.name)
			else add(a.n, "alt", L["%d %s bags"], L["%d in %s's bags"], a.name) end
		end
		if r.toGet > 0 then out[#out + 1] = Presets.ToGetText(r) end
		if r.ask > 0 then out[#out + 1] = AskText(r) end
		return out
	end
	add(r.fromBank, "bank", L["%d bank"], L["%d from the bank"])
	add(r.mailTotal or r.fromMail, "mail", L["%d mail"], L["%d in the mail"])
	Extra()
	add(r.fromHere, "here", L["%d here"], L["%d here (this character)"])
	add(r.fromHereMail, "here", L["%d mail here"], L["%d in this character's mail"])
	for _, a in ipairs(r.alts or {}) do
		local full = a.where == "bags" and L["%d from %s"] or (a.where == "bank" and L["%d from %s (bank)"] or L["%d from %s (mail)"])
		add(a.n, "alt", "%d %s", full, a.name)
	end
	if r.toGet > 0 then out[#out + 1] = Presets.ToGetText(r) end
	if r.ask > 0 then out[#out + 1] = AskText(r) end
	return out
end

-- Counts of rows by where their missing ones come from.
function Presets.ShoppingCounts(p, forKey)
	local c = { total = 0, ready = 0, bank = 0, mail = 0, alt = 0, get = 0, farm = 0 }
	for _, r in ipairs(Presets.Shopping(p, forKey)) do
		if (r.want or 0) > 0 then
			c.total = c.total + 1
			if r.need == 0 then c.ready = c.ready + 1 end
			if r.fromBank > 0 then c.bank = c.bank + 1 end
			if (r.fromMail or 0) > 0 then c.mail = c.mail + 1 end
			if (r.fromAlts or 0) > 0 or (r.fromHere or 0) > 0 or (r.fromHereMail or 0) > 0 then c.alt = c.alt + 1 end
			if r.untradable and r.toGet > 0 then c.farm = c.farm + 1
			elseif r.toGet > 0 or r.ask > 0 then c.get = c.get + 1 end
		end
	end
	return c
end

-- The preset being prepared (the Prepare button): the tracker lists what to
-- get for it, wherever the character is, until stopped or an instance.
-- A preset another character sees (prepared for it from this one).
function Presets.VisibleFor(p, key)
	if not p then return false end
	if key == ns.CharKey() then return Presets.Visible(p) end
	if p.scope == "all" then return true end
	if p.scope == "char" then return p.owner == key end
	local char = ns.db.chars[key]
	return char ~= nil and p.class == char.class
end

function Presets.Preparing()
	local p = ns.char.preparing and Presets.Get(ns.char.preparing)
	return p and Presets.VisibleFor(p, Presets.PreparingFor() or ns.CharKey()) and p or nil
end

-- The character prepared for (another of the account), or nil (this one).
function Presets.PreparingFor()
	local key = ns.char.preparingFor
	return key and key ~= ns.CharKey() and ns.db.chars[key] and key or nil
end

function Presets.SetPreparing(id, forKey)
	-- another preparation, or none: its Auctionator list goes
	if ns.Auction and (id ~= ns.char.preparing or forKey ~= ns.char.preparingFor) then ns.Auction.DropList() end
	ns.char.preparing = id
	ns.char.preparingFor = id and forKey or nil
	if id then ns.char.puttingAway = nil end
	Presets.Changed()
end

-------------------------------------------------------------------------------
-- Putting away: the contrary of preparing, after a raid. The tracker lists
-- what the bags still hold of one preset's list, to store or to mail, until
-- nothing is left of it, stopped or an instance entered. One mode at a time:
-- starting one stops the other.
-------------------------------------------------------------------------------
function Presets.PuttingAway()
	local p = ns.char.puttingAway and Presets.Get(ns.char.puttingAway)
	return p and Presets.Visible(p) and p or nil
end

function Presets.SetPuttingAway(id)
	if id and ns.char.preparing then
		ns.Auction.DropList()
		ns.char.preparing, ns.char.preparingFor = nil, nil
	end
	ns.char.puttingAway = id
	Presets.Changed()
end

-- The preset of the mode running, and which: "prepare", "away", or nil.
function Presets.Mode()
	local p = Presets.Preparing()
	if p then return p, "prepare" end
	p = Presets.PuttingAway()
	if p then return p, "away" end
end

-- This character's presets with something in the bags: { { p, n } }, n the
-- consumables of its list there (Put away's choices).
function Presets.WithInBags()
	local out = {}
	for _, p in ipairs(Presets.Mine()) do
		local n = #Presets.InBags(p)
		if n > 0 then out[#out + 1] = { p = p, n = n } end
	end
	return out
end

-- What the bags hold of a preset's list: { { id, n } }, whatever the count to
-- keep. Nothing conjured: neither the bank nor another day is for it.
function Presets.InBags(p)
	local out, seen = {}, {}
	for _, e in ipairs(Presets.Enabled(p)) do
		if not seen[e.id] and not ns.Catalog.Source(e.id) then
			seen[e.id] = true
			-- attached to the mail being written: still here until it is sent
			local n = math.max(ns.Stock.Bags(e.id), ns.Stock.Attached(e.id))
			if n > 0 and select(2, ns.Catalog.Tradable(e.id)) ~= "conjured" then out[#out + 1] = { id = e.id, n = n } end
		end
	end
	return out
end

-- The presets another character sees, for "Prepare for".
function Presets.For(key)
	local out = {}
	for _, p in ipairs(ns.db.presets) do
		if Presets.VisibleFor(p, key) then out[#out + 1] = p end
	end
	return out
end

-- Healthstones out of every preset (older versions and WoWSims setups put
-- them in): the Raid buffs tab has them.
function Presets.DropHealthstones()
	local removed = 0
	for _, p in ipairs(ns.db.presets or {}) do
		for i = #(p.items or {}), 1, -1 do
			if ns.Catalog.IsHealthstone(p.items[i].id) then table.remove(p.items, i); removed = removed + 1 end
		end
	end
	return removed
end

-- Once per account (the presets are the account's): a flask or a Blasted
-- Lands consumable turned off, to keep the button from using it, is on again
-- and Manual. One in use is left to the button, as the player chose. Several
-- in a preset all move: they share an exclusive group (Catalog.SameGroup),
-- one or the other for the tracker and the button.
-- db.manualMoved: what moved, until the help bubble has told it.
function Presets.MigrateManual()
	local db = ns.db
	if db.manualMigrated then return end
	db.manualMigrated = true
	local moved = {}
	for _, p in ipairs(db.presets) do
		for _, e in ipairs(p.items or {}) do
			if e.off and ns.Catalog.ManualByDefault(e.id) then
				e.off, e.manual = nil, true
				moved[#moved + 1] = { preset = p.id, item = e.id }
			end
		end
	end
	db.manualMoved = #moved > 0 and moved or nil
end

function Presets.OnLogin()
	Presets.DropHealthstones()
	Presets.MigrateManual()
	Presets.DropLightModes()
	-- unique items carried by the stack in older presets: one (the others
	-- once the game has their tooltip, in OnItemInfo)
	for _, p in ipairs(ns.db.presets or {}) do
		for _, e in ipairs(p.items or {}) do Presets.CapUnique(e) end
		if p.items then Presets.MergeHands(p) end
	end
	-- entering an instance ends putting away (started inside: it stays)
	local function Inside()
		local at = ns.Context.instance
		return at ~= nil and at ~= "world"
	end
	local inside = Inside()
	ns.Context.Listen(function()
		local was = inside
		inside = Inside()
		if inside and not was and ns.char.puttingAway then Presets.SetPuttingAway(nil) end
	end)
	-- entering an instance ends a preparation
	ns.Context.Listen(function()
		if ns.char.preparing and ns.Context.instance and ns.Context.instance ~= "world" then
			Presets.SetPreparing(nil)
		end
	end)
	Presets.Resolve()
	ns.Context.Listen(Presets.Changed)
	ns.On("GET_ITEM_INFO_RECEIVED", Presets.OnItemInfo)
end
ns.RegisterModule(Presets)
