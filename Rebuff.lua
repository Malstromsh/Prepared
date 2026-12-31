-- ShConsums - Rebuff
-- One button (and key binding) that uses the active preset's next missing
-- consumable, one per press, out of combat only. Order (in each step, the
-- preset's; the editor's Order drawer shows it, OrderUI.lua):
--   1. the instant buffs that would cancel a meal: scrolls, rums, Jujus
--      and the like;
--   2. weapon stones, oils and poisons (a cast, standing);
--   3. the Well Fed food, or the drink (Sage's Tea);
--   4. while eating: elixirs (and flasks, if so set);
--   5. after the meal: Dragonbreath Chili (any food eaten removes its
--      buff), then the flask.
-- A food has a meal's aura and removes the chili; a drink has a drink's aura
-- and does not. The chili waits as long as a food of the preset is due, on
-- the move too; with only a drink due, it does not wait for it.
-- While eating or drinking, only flasks and elixirs are offered, until the
-- end of both, Well Fed already there or not: the rest would cut the meal or
-- the drink short (the chili cancels a drink too). The same from the press of
-- a food until its aura comes (the meal lock).
-- A consumable is due when it is missing, has less than a share of its
-- duration left (Tracker.RefreshAt: 5 min of an hour by default), or
-- (weapons) another enchant is on the hand. Consumables that do not stack
-- (two flasks, two stones for one hand) are one or the other: the first of
-- the preset in the bags, the others covered once it is on. A stone that does
-- not go on the weapon in hand, or an enchant for a hand without a weapon,
-- is never offered. Items not in the bags are
-- skipped, the Jujus too without the Cache of Mau'ari they need. So are those
-- marked "Manual" and, in light mode, those not marked Light
-- (Presets.LightMode). A stone or an oil used on a hand: that hand is done
-- from the press on (the hand locks), nothing is offered while it is being
-- applied. When the game asks to replace another enchant, the next press
-- confirms it, if that hand is still due.
--
-- Addons may use items only from a click or a key press of the player, and
-- never in combat: the button is a secure action button whose macro is set
-- right before each press (PreClick). It sits in a small frame hidden in
-- combat by a secure state handler and out of combat when there is nothing to
-- do. Docked next to the tracker (one of 12 places), or floating; unlocked, a
-- drag of it docks it (dropped near a place) or places it. A right-click opens
-- its menu. By the mouse, it uses an item only when released over it, never
-- after a drag nor unlocked; by its key, as the game's "on key down" says.
local _, ns = ...
local L = ns.L -- the client's language (Locales.lua)
local W = ns.Widgets

local Rebuff = { name = "Rebuff" }
ns.Rebuff = Rebuff

local MEAL_LOCK = 8 -- seconds a food just pressed is waited for, at most (latency)
-- seconds: a stone used is waited for (its cast to begin), and its hand left
-- alone until its enchant is read, at most
local CAST_WAIT, HAND_LOCK = 1.5, 8
local SLOT_ID = { mh = 16, oh = 17 }
local DUE = { missing = true, low = true, other = true }

-- the flask last: the most precious, drunk once the rest went well
local PHASE_INSTANT, PHASE_WEAPON, PHASE_FOOD, PHASE_DRINK, PHASE_AFTER_MEAL, PHASE_FLASK = 1, 2, 3, 4, 5, 6
Rebuff.PHASE_TEXT = { L["instant buff, before eating"], L["weapon (stand still)"], L["food (sit and eat)"],
	L["elixir (fine while eating)"], L["after the meal (eating removes it)"], L["flask, last (fine while eating)"] }
-- Food buffs that any food eaten afterwards removes (the game counts them as
-- food): after the meal, never before it. Dragonbreath Chili.
local AFTER_MEAL = { [12217] = true }
Rebuff.AFTER_MEAL = AFTER_MEAL
-- Elixirs whose use stands the character up (a meal would stop): before
-- eating, with the instant buffs. Gift of Arthas, the Jujus.
local STANDS_UP = { [9088] = true, [12450] = true, [12451] = true, [12455] = true, [12457] = true,
	[12458] = true, [12459] = true, [12460] = true }

-- The consumable among those whose buff is on and that a meal would remove
-- (its id), else nil: the meal is then the player's to choose (eaten by
-- hand), the button and the tracker's lines do not eat.
function Rebuff.MealWouldRemove()
	if not (C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID) then return nil end
	for id in pairs(AFTER_MEAL) do
		local c = ns.Catalog.Get(id)
		local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, c and c.b or 0)
		if ok and aura ~= nil then return id end
	end
end

function Rebuff.PhaseText(phase)
	if phase == PHASE_FLASK then return L["flask, last (after the meal)"] end
	return Rebuff.PHASE_TEXT[phase]
end

-- The flask waits for the end of the meal, as what eating would remove.
local function WaitsForMeal(phase)
	return phase < PHASE_DRINK or phase == PHASE_AFTER_MEAL or phase == PHASE_FLASK
end

local function Phase(row)
	local c = row.c
	if ns.Catalog.WEAPON_KINDS[c.k] then return PHASE_WEAPON end
	if AFTER_MEAL[row.id] then return PHASE_AFTER_MEAL end
	if STANDS_UP[row.id] then return PHASE_INSTANT end
	if c.k == "food" then return ns.Catalog.Stacks(row.id) and PHASE_INSTANT or PHASE_FOOD end
	if c.k == "flask" then return PHASE_FLASK end
	if c.k == "elixir" then return PHASE_DRINK end
	return PHASE_INSTANT -- scrolls and the other buffs interrupt eating
end
-- A line whose use is a drink (Sage's Tea), or a meal (the Well Fed food):
-- only the meal removes Dragonbreath Chili.
function Rebuff.IsDrink(row) return row.c ~= nil and Phase(row) == PHASE_FOOD and ns.Tracker.IsDrink(row.id) end
function Rebuff.IsMeal(row) return row.c ~= nil and Phase(row) == PHASE_FOOD and not ns.Tracker.IsDrink(row.id) end

-- Macro that uses a tracker row's item: on the weapon of its hand for
-- stones, oils and poisons, else on the player.
function Rebuff.Macro(row)
	local c = row.c
	if c and ns.Catalog.WEAPON_KINDS[c.k] then
		return "/use item:" .. row.id .. "\n/use " .. SLOT_ID[row.entry.slot or "mh"]
	end
	return "/use [@player] item:" .. row.id
end

-- Where a frame is, in UIParent's coordinates (the tracker has its own
-- scale): left, top, width, height.
function Rebuff.ScreenRect(frame)
	local left, top = tonumber(frame:GetLeft()), tonumber(frame:GetTop())
	if not (left and top) then return nil end
	local scale = (tonumber(frame:GetEffectiveScale()) or 1) / (tonumber(UIParent:GetEffectiveScale()) or 1)
	return left * scale, top * scale, (tonumber(frame:GetWidth()) or 0) * scale, (tonumber(frame:GetHeight()) or 0) * scale
end

-- The game's "replace the enchant?" dialog, when shown: its index.
function Rebuff.ReplacePopup()
	for i = 1, (STATICPOPUP_NUMDIALOGS or 4) do
		local popup = _G["StaticPopup" .. i]
		local which = popup and popup:IsShown() and popup.which
		if type(which) == "string" and which:find("REPLACE") and which:find("ENCHANT") and not which:find("TRADE") then
			return i
		end
	end
end

-- The meal lock: a food or a drink was pressed and the game has not shown
-- its effect yet. Until then no other one is offered, or a second press
-- would use a second one. Rebuff.mealLock = { id, entry, at, bags, due,
-- sits, drink }; due: its buff was due at the press; sits: a meal, that
-- another use would cancel (not a rum, drunk at once); drink: a drink.
function Rebuff.LockMeal(row)
	if ns.InCombat() or not (row.c and row.c.k == "food") then return end
	ns.Tracker.Used(row.id)
	Rebuff.mealLock = { id = row.id, entry = row.entry, at = GetTime(), bags = ns.Stock.Bags(row.id),
		due = DUE[row.state] or false, sits = Phase(row) ~= PHASE_INSTANT, drink = Rebuff.IsDrink(row) }
	C_Timer.After(MEAL_LOCK + 0.1, Rebuff.Refresh)
end

-- The lock still holding, else nil. It ends once the meal's aura is read
-- (which then blocks by itself), the item's buff is on, or after MEAL_LOCK;
-- sooner when the use failed, the character moved or a fight ended (OnLogin).
function Rebuff.MealLocked()
	local lock, snap = Rebuff.mealLock, ns.Tracker.snapshot
	if not lock then return nil end
	if GetTime() >= lock.at + MEAL_LOCK or snap.eating or snap.drinking
		or (lock.due and not DUE[ns.Tracker.Row(lock.entry).state]) then
		Rebuff.mealLock = nil
	end
	return Rebuff.mealLock
end

-- Eating or drinking: the aura is on (read out of combat by the tracker), or
-- the meal was pressed a moment ago and its aura is on its way.
function Rebuff.Eating()
	local lock, snap = Rebuff.MealLocked(), ns.Tracker.snapshot
	return snap.eating == true or snap.drinking == true or (lock ~= nil and lock.sits)
end

-- A drink and no food, on or just pressed: what the button says it waits for.
function Rebuff.OnlyDrinking()
	local lock, snap = Rebuff.MealLocked(), ns.Tracker.snapshot
	if lock then return lock.drink end
	return snap.drinking == true and not snap.eating
end

-- The preset's item being eaten or drunk, or just pressed: its id, else nil.
function Rebuff.MealId()
	local lock = Rebuff.MealLocked()
	if lock then return lock.id end
	return ns.Tracker.snapshot.mealId
end

-- Why something waits while eating or drinking (tooltips).
function Rebuff.WaitText()
	return Rebuff.OnlyDrinking() and L["Waits for the end of the current drink."] or L["Waits for the end of the current meal."]
end

-- True for a food or a drink (rums too) that must not be used now: another
-- one is on, or on its way.
function Rebuff.FoodBlocked(row)
	if not (row.c and row.c.k == "food") then return false end
	return Rebuff.Eating() or Rebuff.MealLocked() ~= nil
end

-- The hand locks: a stone, an oil or a poison was used on a hand. The game puts
-- the same enchant on again without asking, so a press before the new enchant
-- is read would waste one: from the press on that hand is done, until its
-- enchant is read (or its weapon changed, or HAND_LOCK). Rebuff.handLocks =
-- { ["weapon:mh"] = lock }; lock = { key, id, entry, kind, slot, at, weapon,
-- enchant, expires (the enchant there at the press), started (its cast has
-- begun), asked (the game asks to replace the enchant) }. Rebuff.applying: the
-- last one, until its cast succeeds or fails.
Rebuff.handLocks = {}

local function WornItem(slot) return GetInventoryItemID and GetInventoryItemID("player", SLOT_ID[slot]) or nil end

-- Held from now on (again).
local function HoldHand(lock)
	lock.at = GetTime()
	Rebuff.handLocks[lock.key], Rebuff.applying = lock, lock
	C_Timer.After(CAST_WAIT + 0.1, Rebuff.Refresh)
	C_Timer.After(HAND_LOCK + 0.1, Rebuff.Refresh)
end

-- At the press, before the game acts (a refusal may come at once).
function Rebuff.LockHand(row)
	local c = row.c
	if ns.InCombat() or not (c and ns.Catalog.WEAPON_KINDS[c.k]) then return end
	local slot = row.entry.slot or "mh"
	local rec = ns.Tracker.WeaponRec(c.k, slot)
	HoldHand({ key = c.k .. ":" .. slot, id = row.id, entry = row.entry, kind = c.k, slot = slot,
		weapon = WornItem(slot), enchant = rec and rec.id, expires = rec and rec.expires })
end

local function ReleaseHand(lock)
	if Rebuff.handLocks[lock.key] == lock then Rebuff.handLocks[lock.key] = nil end
	if Rebuff.applying == lock then Rebuff.applying = nil end
end

-- Its enchant is read on the weapon: another one, or with more time left.
local function Applied(lock)
	local rec = ns.Tracker.WeaponRec(lock.kind, lock.slot)
	return rec and (rec.id ~= lock.enchant or not lock.expires or rec.expires > lock.expires + 1) or false
end

-- True for a hand just done, for that kind of enchant.
function Rebuff.HandLocked(kind, slot)
	if not next(Rebuff.handLocks) then return false end
	local lock = Rebuff.handLocks[kind .. ":" .. (slot or "mh")]
	if not lock then return false end
	if Applied(lock) or GetTime() >= lock.at + HAND_LOCK or WornItem(lock.slot) ~= lock.weapon then
		Rebuff.handLocks[lock.key] = nil
		return false
	end
	return true
end

local function IsUseOf(id, spellID)
	local c = ns.Catalog.Get(id)
	return spellID ~= nil and (spellID == ns.Tracker.ItemUseSpell(id) or (c ~= nil and spellID == c.b))
end

-- The preset's stone, oil or poison that a spell is the use of, or nil.
local function PresetEnchant(spellID)
	spellID = tonumber(ns.Public(spellID))
	if not spellID then return nil end
	for _, e in ipairs(ns.Presets.Enabled(ns.Presets.Active())) do
		local c = ns.Catalog.Get(e.id)
		if c and ns.Catalog.WEAPON_KINDS[c.k] and IsUseOf(e.id, spellID) then return e end
	end
end

-- A stone, an oil or a poison being applied, its cast not over or not begun
-- yet: its row, else nil. One of the preset used by hand counts too.
function Rebuff.Applying()
	local lock = Rebuff.applying
	local ok, name, _, _, _, _, _, _, _, spellID = pcall(UnitCastingInfo or function() end, "player")
	if ok and name ~= nil then
		spellID = tonumber(ns.Public(spellID))
		if lock and (spellID == nil or IsUseOf(lock.id, spellID)) then return ns.Tracker.Row(lock.entry) end
		local e = PresetEnchant(spellID)
		if e then return ns.Tracker.Row(e) end
	end
	if lock and not lock.started and GetTime() < lock.at + CAST_WAIT and not Applied(lock) then return ns.Tracker.Row(lock.entry) end
end

-- A line's use that must wait: an enchant being applied, or its hand just done.
function Rebuff.HandBusy(row)
	local c = row.c
	if not (c and ns.Catalog.WEAPON_KINDS[c.k]) then return false end
	return Rebuff.HandLocked(c.k, row.entry.slot) or Rebuff.Applying() ~= nil
end

-- The game's question is the last press's, and its hand is still due: its lock.
local function AskedFor(popup)
	local lock = Rebuff.applying
	if not lock then return nil end
	if not popup then
		lock.asked = nil
		if GetTime() >= lock.at + HAND_LOCK then Rebuff.applying = nil end -- nothing came of it
		return nil
	end
	if not lock.started and GetTime() < lock.at + CAST_WAIT then lock.asked = true end
	return lock.asked and not lock.started and WornItem(lock.slot) == lock.weapon
		and DUE[ns.Tracker.Row(lock.entry).state] and lock or nil
end

-- What became of it, by the game's casting events.
local function OnHandCast(event, spellID)
	local lock = Rebuff.applying
	if not lock or not IsUseOf(lock.id, tonumber(ns.Public(spellID))) then return end
	if event == "UNIT_SPELLCAST_START" then
		HoldHand(lock)
		lock.started, lock.asked = true, nil
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		HoldHand(lock) -- the hand waits for its enchant
		Rebuff.applying = nil
	elseif event == "UNIT_SPELLCAST_INTERRUPTED" or not lock.started then
		ReleaseHand(lock) -- refused, or cut short: the hand is due again
	end -- (a failure during the cast: another press, not this one)
end

-- Moving (running back to the boss after a wipe): the weapon stones and
-- the food wait, they need the character still (the stone's cast, sitting
-- to eat); what works on the move comes first.
function Rebuff.Moving()
	local ok, speed = pcall(GetUnitSpeed or function() return 0 end, "player")
	speed = ok and tonumber(ns.Public(speed)) or 0
	if speed > 0 then return true end
	return IsFalling and ns.Public(IsFalling()) == true or false
end
local STILL = { [PHASE_WEAPON] = true, [PHASE_FOOD] = true }

-- A meal of the preset is due and in the bags, what its plan would say
-- (Rebuff.Plan), only its meals looked at. Any preset: Well Fed is always read.
local function MealDue(p)
	local light = ns.Presets.LightMode(p)
	for _, e in ipairs(ns.Presets.Enabled(p)) do
		if (e.light or not light) and Rebuff.IsMeal({ id = e.id, c = ns.Catalog.Get(e.id) }) then
			local row = ns.Tracker.Row(e)
			if DUE[row.state] and row.bags > 0 then return true end
		end
	end
	return false
end

-- On the move: the steps the button skips ([phase] = true), the chili too
-- while it waits for a meal; nil when the character is still. For any preset,
-- the active one or not.
-- plan, mealDue: p's as just worked out (Rebuff.Next), if it was.
function Rebuff.HeldPhases(p, plan, mealDue)
	if Rebuff.Eating() or not Rebuff.Moving() then return nil end
	if plan then
		for _, step in ipairs(plan) do mealDue = mealDue or Rebuff.IsMeal(step.row) end
	else mealDue = MealDue(p) end
	return { [PHASE_WEAPON] = true, [PHASE_FOOD] = true, [PHASE_AFTER_MEAL] = mealDue or nil }
end

-- Every due consumable in the bags, in the order of the presses: { { row,
-- phase }, ... }; what is missing first, then what is about to fade (each
-- by phase, then preset order); second value: something due is missing
-- from the bags (or the Cache of Mau'ari, for a Juju); third: a meal never
-- eaten by the button is due (the chili waits for it all the same).
-- rows: others than the preset's as they are now (Rebuff.Order), the bags
-- then not looked at.
local function ByPhase(a, b)
	if a.phase ~= b.phase then return a.phase < b.phase end
	return a.index < b.index
end
function Rebuff.Plan(p, rows)
	local missing, low, missingInBags, ownMeal = {}, {}, false, false
	for index, row in ipairs(rows or ns.Tracker.Rows(p)) do
		if row.notLight then -- light mode: not one of its consumables
		elseif row.entry.manual then
			if DUE[row.state] and row.bags > 0 and Rebuff.IsMeal(row) then ownMeal = true end
		elseif row.c and DUE[row.state] and (rows or not (ns.Catalog.WEAPON_KINDS[row.c.k] and Rebuff.HandLocked(row.c.k, row.entry.slot))) then
			if not rows and (row.bags <= 0 or ns.Stock.JujuBlocked(row.id)) then missingInBags = true
			else table.insert(row.state == "low" and low or missing, { row = row, phase = Phase(row), index = index }) end
		end
	end
	-- the Dragonbreath Chili missing and the meal about to fade: the meal
	-- first all the same (eaten after the chili, it would remove it)
	local afterMeal = false
	for _, step in ipairs(missing) do if step.phase == PHASE_AFTER_MEAL then afterMeal = true end end
	if afterMeal then
		for i = #low, 1, -1 do
			if Rebuff.IsMeal(low[i].row) then missing[#missing + 1] = table.remove(low, i) end
		end
	end
	table.sort(missing, ByPhase)
	table.sort(low, ByPhase)
	for _, step in ipairs(low) do missing[#missing + 1] = step end
	return missing, missingInBags, ownMeal
end

-- The steps of a plan, those that do not stack (two flasks) as one: the
-- first of them is used, the others (step.others, rows) are covered by it.
-- light: those marked Light are used, the others keep their place
-- (step.notLight) or stand behind the one of them used.
local function Grouped(plan, light)
	local out = {}
	local function Add(index, step, notLight)
		for _, s in ipairs(out) do
			if ns.Presets.Clash(step.row.entry, s.row.entry) then table.insert(s.others, step.row) return end
		end
		out[#out + 1] = { row = step.row, phase = step.phase, others = {}, index = index, notLight = notLight }
	end
	for i, step in ipairs(plan) do if not light or step.row.entry.light then Add(i, step) end end
	if light then
		for i, step in ipairs(plan) do if not step.row.entry.light then Add(i, step, true) end end
		table.sort(out, function(a, b) return a.index < b.index end)
	end
	return out
end

-- How many of a row's item are left for the presses to come, taken from the
-- bags one by one: left(row) takes one, false when none is left. The one being
-- applied is still in the bags: gone already.
local function Supply()
	local lock, taken = Rebuff.applying, {}
	if lock then taken[lock.id] = 1 end
	return function(row)
		local n = (taken[row.id] or 0) + 1
		if n > (row.bags or 0) then return false end
		taken[row.id] = n
		return true
	end
end

-- What the button will use from now on, in order (its tooltip): the plan
-- without what another one of it will cover (the second flask), what the bags
-- run out of (one stone for two hands: the next stone takes the other), what is
-- being eaten, and the meal the chili on keeps it from eating. Rows.
function Rebuff.Upcoming(p)
	local used, out, left = {}, {}, Supply()
	local chili, mealId = Rebuff.MealWouldRemove(), Rebuff.Eating() and Rebuff.MealId()
	for _, step in ipairs((Rebuff.Plan(p))) do
		local row = step.row
		local covered = chili and Rebuff.IsMeal(row)
		for _, o in ipairs(used) do covered = covered or ns.Presets.Clash(row.entry, o.entry) end
		if not covered and left(row) then
			used[#used + 1] = row
			if not (mealId and row.id == mealId) then out[#out + 1] = row end
		end
	end
	return out
end

-- The order of a full rebuff, no buff on and everything in the bags (the
-- editor's drawer, OrderUI.lua): { { row, phase, others, notLight }, ... };
-- second value: the rows "Manual", in the preset's order. In light mode,
-- those it skips are there too (notLight). What leaves no buff (potions...)
-- is in neither, nor a stone for no weapon in hand: the button never uses it.
function Rebuff.Order(p)
	local rows, manual, seen, entries = {}, {}, {}, ns.Tracker.Entries(p)
	for _, e in ipairs(entries) do
		local c = ns.Catalog.Get(e.id)
		if ns.Tracker.GivesBuff(c) and not ns.Tracker.Unfit(e, entries) then
			local row = { entry = e, id = e.id, c = c, state = "missing" }
			if not e.manual then rows[#rows + 1] = row
			elseif not seen[e.id] then
				seen[e.id] = true
				manual[#manual + 1] = row
			end
		end
	end
	return Grouped((Rebuff.Plan(p, rows)), ns.Presets.LightMode(p)), manual
end

-- Them for the tooltip: { { name, price }, ... } as written, the total, and
-- whether some have no known price.
function Rebuff.UpcomingPrices(p)
	local rows, total, unknown = {}, 0, false
	for i, row in ipairs(Rebuff.Upcoming(p)) do
		local price, source = ns.Auction.BuyPrice(row.id)
		total = total + (price or 0)
		unknown = unknown or (not price and source ~= "untradable")
		rows[i] = { W.IconName(row.id), price and ns.Auction.ShortMoney(price) or "" }
	end
	return rows, total, unknown
end

local UPCOMING_LINES = 7 -- with what is next, why and the total: ten or so

-- Each with its buying price, then how many and the total ("+": some without
-- a known price). most: lines for them.
local function UpcomingLines(p, most)
	local rows, total, unknown = Rebuff.UpcomingPrices(p)
	if #rows == 0 then return end
	GameTooltip:AddLine(" ")
	W.TipList(GameTooltip, rows, function(row) GameTooltip:AddDoubleLine(row[1], row[2], 1, 1, 1, 1, 1, 1) end, most or UPCOMING_LINES)
	local text = #rows == 1 and L["1 consumable"] or L["%d consumables"]:format(#rows)
	if total > 0 then text = L["%s, about %s"]:format(text, ns.Auction.ShortMoney(total) .. (unknown and "+" or "")) end
	GameTooltip:AddLine(text, 1, 0.82, 0)
end

-- The consumable after the next one, for the small preview icon: not one
-- that does not stack with it (the second flask of the preset), nor one the
-- bags will have run out of. plan,
-- ownMeal: those the action comes from (Rebuff.Next).
function Rebuff.AfterNext(action, plan, ownMeal)
	local p = ns.Presets.Active()
	if not p or not action or action.kind ~= "use" then return nil end
	if not plan then
		local _
		plan, _, ownMeal = Rebuff.Plan(p)
	end
	local left = Supply()
	left(action.row)
	for _, step in ipairs(plan) do
		local e, next = step.row.entry, action.row.entry
		if not (ownMeal and step.phase == PHASE_AFTER_MEAL) and (e.id ~= next.id or e.slot ~= next.slot) and not ns.Presets.Clash(e, next) and left(step.row) then return e.id end
	end
end

-- Next action: { kind = "use", row = row, macro = ... }, { kind = "confirm",
-- macro = ... } or nil when nothing is due; second value: why nothing
-- ("combat", "preparing", "casting", "no preset", "done", "missing in bags", "eating",
-- "moving", "chili"); third: the row that waits (for the end of the meal or
-- the drink, for the character to stop, for the chili to fade), if any;
-- fourth: the chili's row, when it waits for a meal still to eat; fifth and
-- sixth: the active preset's plan and its ownMeal (Rebuff.Plan), when it came to
-- it: not worked out again by what follows at once (never kept for later).
function Rebuff.Next()
	if ns.InCombat() then return nil, "combat" end
	-- shopping: nothing is drunk by mistake (the 40g flask before the raid)
	if ns.Presets.Preparing() then return nil, "preparing" end
	local popup = Rebuff.ReplacePopup()
	local asked = AskedFor(popup)
	if asked then
		return { kind = "confirm", macro = "/click StaticPopup" .. popup .. "Button1", id = asked.id, lock = asked }
	end
	local applying = Rebuff.Applying()
	if applying then return nil, "casting", applying end
	local p = ns.Presets.Active()
	if not p then return nil, "no preset" end
	local plan, missingInBags, ownMeal = Rebuff.Plan(p)
	local eating = Rebuff.Eating()
	local moving = not eating and Rebuff.Moving()
	local chili = Rebuff.MealWouldRemove()
	-- a food still to eat would remove the chili: not before it, even when
	-- the food itself has to wait (on the move)
	local mealDue = ownMeal
	for _, step in ipairs(plan) do if Rebuff.IsMeal(step.row) then mealDue = true end end
	local mealId = eating and Rebuff.MealId()
	local best, bestPhase, waiting, waitingRow, held, kept, late
	for _, step in ipairs(plan) do
		if mealDue and step.phase == PHASE_AFTER_MEAL then late = step.row end
		if chili and Rebuff.IsMeal(step.row) then
			kept = kept or step.row -- a meal would remove the chili: the player's choice
		elseif (eating and WaitsForMeal(step.phase)) or Rebuff.FoodBlocked(step.row) then
			-- would cancel the meal or the drink (or is it, or the flask): after
			-- it; shown: what comes next, rather than what is being eaten
			waiting = true
			if not waitingRow or (waitingRow.id == mealId and step.row.id ~= mealId) then waitingRow = step.row end
		elseif late == step.row then -- after the meal, still to eat: a later press
		elseif moving and STILL[step.phase] then
			held = held or step.row -- once the character stops
		else
			best, bestPhase = step.row, step.phase
			break
		end
	end
	if not best then
		if waiting then return nil, "eating", waitingRow, late, plan, ownMeal end
		if held then return nil, "moving", held, late, plan, ownMeal end
		if kept then return nil, "chili", kept, nil, plan, ownMeal end
		return nil, missingInBags and "missing in bags" or "done", nil, late, plan, ownMeal
	end
	return { kind = "use", row = best, macro = Rebuff.Macro(best), id = best.id, phase = bestPhase }, nil, nil, nil, plan, ownMeal
end

-------------------------------------------------------------------------------
-- Button
-------------------------------------------------------------------------------
-- MARGIN: around the button, in its frame.
local SIZE, MARGIN = 40, 4
-- seconds of eating or drinking before its buff comes (the 30 s meal at 20 s left)
local WELL_FED_DELAY = 10
-- Whether the buff of a meal or a drink begun then is still to come. Well Fed already
-- given by it: nothing more to wait for (an older one does not count).
local function Unfed(since)
	local wf = ns.Tracker.snapshot.wellFed
	return since ~= nil and not (wf and wf.expires and wf.duration and wf.expires - wf.duration >= since - 1)
end
local WAIT_ICON = "Interface\\Icons\\INV_Misc_PocketWatch_01"
local PLACEHOLDER_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"

-- The weapon stone or oil being applied (a cast): its start and length.
local function CastTimes()
	if not UnitCastingInfo then return nil end
	local ok, _, _, _, startMS, endMS = pcall(UnitCastingInfo, "player")
	startMS, endMS = ok and tonumber(ns.Public(startMS)), ok and tonumber(ns.Public(endMS))
	if startMS and endMS and endMS > startMS then return startMS / 1000, (endMS - startMS) / 1000 end
	return nil
end

local function ItemCooldown(id)
	local fn = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
	if not (fn and id) then return 0, 0 end
	local ok, start, duration = pcall(fn, id)
	start, duration = ok and ns.Public(start), ok and ns.Public(duration)
	return tonumber(start) or 0, tonumber(duration) or 0
end

-- Outside an instance a press asks first (a flask drunk by mistake in
-- town): the first press uses nothing, lights the button and opens a small
-- note beside it (no popup in the middle of the screen); the next press
-- while it is open uses the consumable, and the presses of the next minute
-- go through.
-- A setting turns it off.
-- A click on a line of the tracker asks the same way, with its item: the
-- question is the line's (askLine, its TrackerUI.LineKey; nil: the button's),
-- and only a press of what asked it answers. The minute is for both.
-- Against a key spammed: the answer counts only after a pause. A press
-- while the button waits (WAIT seconds after the question, or after the
-- last press) starts the wait again; the question goes ASK_TIME seconds
-- after the last press.
local ASK_TIME, TRUST_TIME, WAIT = 10, 60, 1.5
function Rebuff.MustAsk(action)
	if not (action and action.kind == "use") or ns.settings.rebuffConfirmWorld == false then return false end
	local where = ns.Context.instance
	if where and where ~= "world" then return false end
	return not (Rebuff.trustedUntil and GetTime() < Rebuff.trustedUntil)
end

-- line: a line's key, nil for the button
function Rebuff.Asking(line)
	return Rebuff.askUntil ~= nil and GetTime() < Rebuff.askUntil and Rebuff.askLine == line
end
-- asking, and a press now would be too soon
function Rebuff.Waiting(line) return Rebuff.Asking(line) and Rebuff.readyAt ~= nil and GetTime() < Rebuff.readyAt end

function Rebuff.StopAsking()
	if not Rebuff.askUntil then return end
	Rebuff.askUntil, Rebuff.readyAt, Rebuff.askLine = nil, nil, nil
	Rebuff.Refresh()
end

-- The note beside the button while it asks: why it used nothing, and to
-- press again. One sentence that never changes: the moment to wait (after a
-- press, a key spammed) is a thin bar under it that fills, then stays full in
-- green (ready). Not a child of the button's frame: with the button hidden,
-- its key asks all the same. Its parent hides it in combat. Above the
-- tooltips (a line's, open as it is clicked, would cover it), and a window of
-- the addon for them: they take the other side when there is room.
local CALLOUT_W, BAR_H = 240, 3
local function Callout()
	if Rebuff.callout then return Rebuff.callout end
	local b = Rebuff.button
	local c = CreateFrame("Frame", "ShConsumsRebuffNote", Rebuff.frame:GetParent(), "BackdropTemplate")
	Rebuff.callout = c
	W.TipWindow(c)
	c:SetFrameStrata("TOOLTIP")
	c:SetWidth(CALLOUT_W)
	if c.SetBackdrop then
		c:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
		c:SetBackdropColor(0.05, 0.05, 0.05, 0.92)
		c:SetBackdropBorderColor(1, 0.6, 0.2, 1)
	end
	c.title = W.Text(c, "GameFontNormal", L["Not in an instance"])
	c.title:SetPoint("TOPLEFT", 10, -9)
	c.title:SetTextColor(1, 0.6, 0.2)
	c.text = W.Text(c, "GameFontHighlight", "")
	c.text:SetPoint("TOPLEFT", c.title, "BOTTOMLEFT", 0, -5)
	c.text:SetWidth(CALLOUT_W - 20)
	c.text:SetJustifyH("LEFT")
	-- the wait: its room kept, so the note never changes height
	c.bar = c:CreateTexture(nil, "ARTWORK")
	c.bar:SetPoint("TOPLEFT", c.text, "BOTTOMLEFT", 0, -4)
	c.bar:SetHeight(BAR_H)
	c.bar:SetColorTexture(1, 0.6, 0.2, 0.9)
	c.bar:Hide()
	c.hint = W.Text(c, "GameFontDisableSmall", L["So that a click in town does not waste a consumable."])
	c.hint:SetPoint("TOPLEFT", c.text, "BOTTOMLEFT", 0, -8 - BAR_H)
	c.hint:SetWidth(CALLOUT_W - 20)
	c.hint:SetJustifyH("LEFT")
	-- a link to the setting that turns it off, lit there
	c.off = CreateFrame("Button", nil, c)
	c.off.label = W.Text(c.off, "GameFontNormalSmall", L["Turn off in Settings"])
	c.off.label:SetPoint("LEFT")
	c.off.label:SetTextColor(unpack(W.LINK_RGB))
	c.off:SetSize(W.TextWidth(c.off.label), 14)
	c.off:SetPoint("TOPLEFT", c.hint, "BOTTOMLEFT", 0, -4)
	c.off:SetScript("OnEnter", function() c.off.label:SetTextColor(1, 1, 1) end)
	c.off:SetScript("OnLeave", function() c.off.label:SetTextColor(unpack(W.LINK_RGB)) end)
	c.off:SetScript("OnClick", function()
		Rebuff.StopAsking()
		ns.ConfigUI.OpenSettings("rebuff", "rebuffConfirm")
	end)
	c.close = CreateFrame("Button", nil, c, "UIPanelCloseButton")
	c.close:SetSize(20, 20)
	c.close:SetPoint("TOPRIGHT", -2, -2)
	c.close:SetScript("OnClick", function() Rebuff.StopAsking() end)
	c:Hide()
	-- the light around the button
	b.askGlow = b:CreateTexture(nil, "OVERLAY")
	b.askGlow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
	b.askGlow:SetBlendMode("ADD")
	b.askGlow:SetVertexColor(1, 0.55, 0.1)
	b.askGlow:SetPoint("CENTER")
	b.askGlow:SetSize(b:GetWidth() * 1.9, b:GetHeight() * 1.9)
	b.askGlow:Hide()
	return c
end

-- The button's light: grey while it waits, orange when a press would answer.
local function PaintGlow(waiting)
	local g = Rebuff.button and Rebuff.button.askGlow
	if not g then return end
	if waiting then g:SetVertexColor(0.5, 0.5, 0.5) else g:SetVertexColor(1, 0.55, 0.1) end
end

-- The bar of the wait: orange, filled as far as the wait has gone, from
-- Rebuff.readyAt (a press too soon puts it back to the start); the wait over,
-- it stays full and turns green: ready. Its OnUpdate only while it fills: an
-- animation of WAIT seconds. Colours set only when the state changes.
local function FillBar(c)
	local waiting = Rebuff.Waiting(Rebuff.askLine)
	if c.ready ~= not waiting then
		c.ready = not waiting
		if waiting then c.bar:SetColorTexture(1, 0.6, 0.2, 0.9) else c.bar:SetColorTexture(0.2, 0.85, 0.2, 0.9) end
		PaintGlow(waiting)
	end
	if not waiting then
		c.bar:SetWidth(CALLOUT_W - 20)
		c.bar:Show()
		c:SetScript("OnUpdate", nil)
		return
	end
	local done = 1 - (Rebuff.readyAt - GetTime()) / WAIT
	c.bar:SetWidth(math.max(1, (CALLOUT_W - 20) * math.min(1, math.max(0, done))))
	c.bar:Show()
end

-- Shown while asking, on the side of the button with room (the right one
-- on the left half of the screen). The button hidden: beside the tracker, or
-- where the button would be. Asked by a line: beside the tracker, the button
-- not lit.
function Rebuff.UpdateCallout(action)
	local b = Rebuff.button
	if not b then return end
	local line = Rebuff.askLine
	local asking = Rebuff.Asking(line) and (line or action and action.kind == "use")
	if not asking then
		if Rebuff.callout then Rebuff.callout:Hide(); Rebuff.callout:SetScript("OnUpdate", nil) end
		if b.askGlow then b.askGlow:Hide() end
		return
	end
	local c = Callout()
	local name = W.Color("ffd100", ns.Catalog.Name(line and Rebuff.askId or action.id))
	c.text:SetText(L["Press again to use %s."]:format(name))
	FillBar(c)
	if Rebuff.Waiting(line) then c:SetScript("OnUpdate", FillBar) end
	local h = 9 + (tonumber(c.title:GetStringHeight()) or 12) + 5 + (tonumber(c.text:GetStringHeight()) or 12)
		+ 8 + BAR_H + (tonumber(c.hint:GetStringHeight()) or 10) + 4 + 14 + 8
	c:SetHeight(h)
	c:ClearAllPoints()
	local tracker = ns.TrackerUI and ns.TrackerUI.frame
	local beside = (line or not b:IsVisible()) and tracker and tracker:IsVisible() and tracker or b
	local left, _, w = Rebuff.ScreenRect(beside)
	local width = tonumber(UIParent:GetWidth())
	if left and width and left + w / 2 > width / 2 then
		c:SetPoint("RIGHT", beside, "LEFT", -10, 0)
	else
		c:SetPoint("LEFT", beside, "RIGHT", 10, 0)
	end
	c:SetFrameLevel((tonumber(GameTooltip:GetFrameLevel()) or 1) + 10)
	c:Show()
	W.TipPlace()
	b.askGlow:SetShown(not line)
end

-- the question's end, checked when it should come (presses push it back)
local function Expire()
	if not Rebuff.askUntil then return end
	local left = Rebuff.askUntil - GetTime()
	if left <= 0 then return Rebuff.StopAsking() end
	C_Timer.After(left + 0.05, Expire)
end

-- a press: the wait starts (again)
local function Hold()
	local now = GetTime()
	Rebuff.readyAt = now + WAIT
	Rebuff.askUntil = math.max(Rebuff.askUntil or 0, now + ASK_TIME)
	C_Timer.After(WAIT + 0.05, Rebuff.Refresh) -- the bar full: stopped
	Rebuff.Refresh()
end

-- Whether a press may use its action now; else it asks, or waits.
function Rebuff.Allowed(action, line)
	if not Rebuff.MustAsk(action) then return true end
	if not Rebuff.Asking(line) then
		-- this press only asks
		Rebuff.askLine, Rebuff.askId = line, action.id
		Hold() -- refreshes the button, its note too
		Expire()
		return false
	end
	if Rebuff.Waiting(line) then
		-- too soon (a key spammed): nothing, and the wait starts again
		Hold()
		return false
	end
	-- the second press: used, and the next minute without asking
	Rebuff.trustedUntil = GetTime() + TRUST_TIME
	Rebuff.askUntil, Rebuff.readyAt, Rebuff.askLine = nil, nil, nil
	Rebuff.UpdateCallout(nil) -- the note and the light gone
	return true
end

-- A press comes as two clicks (down, then up: the button takes both, for
-- the "on key down" option); the game acts on one of them only. The other
-- does nothing here: it would answer the question the first one asked.
function Rebuff.ActingClick(down)
	if down == nil then return true end
	local onDown = GetCVarBool and GetCVarBool("ActionButtonUseKeyDown") or false
	return (down and true or false) == (onDown and true or false)
end

-- A press of the mouse (OnMouseDown: never a key's), or its first click when the
-- game sends it before that script: the left button held over the button.
-- Told to the game too (useOnKeyDown): it acts on the release, whatever its
-- option, as on the tracker's lines (RowClicks).
local function MousePress(self, down)
	if self.mouse then return true end
	if not (down and IsMouseButtonDown and IsMouseButtonDown("LeftButton") and self:IsMouseOver()) then return false end
	self.mouse = true
	if not ns.InCombat() then self:SetAttribute("useOnKeyDown", false) end
	return true
end
-- The click a press acts on: the mouse's release over the button (the game sends
-- no up click released elsewhere), not after a drag; a key's, by the game's option.
function Rebuff.Acting(self, down)
	if MousePress(self, down) then return down == false and not self.dragged end
	return Rebuff.ActingClick(down)
end

local DoPreClick
-- a press, timed like everything else (/cons perf: the slow moments)
local function PreClick(self, button, down)
	local start = debugprofilestop and debugprofilestop()
	DoPreClick(self, button, down)
	if start then
		local ms = debugprofilestop() - start
		if ms > ns.SPIKE then ns.NoteSpike("rebuff button press", ms) end
	end
end

DoPreClick = function(self, button, down)
	if ns.InCombat() then return end
	-- the right button opens its menu (PostClick): it never uses nor asks.
	-- Unlocked, the mouse moves it and uses nothing (its key still uses).
	if not Rebuff.Acting(self, down) or (button and button ~= "LeftButton")
		or (self.mouse and not Rebuff.Locked()) then
		self.action = nil
		self:SetAttribute("type1", nil)
		return
	end
	ns.Tracker.ReadMeal() -- a drink just begun: not in the last reading yet
	ns.Tracker.ReadGear() -- nor an enchant just applied
	local action = Rebuff.Next()
	if not Rebuff.Allowed(action) then action = nil end
	if action and action.kind == "use" then Rebuff.LockHand(action.row)
	elseif action then
		action.lock.asked = nil
		HoldHand(action.lock)
	end
	self.action = action
	self:SetAttribute("type1", action and "macro" or nil)
	self:SetAttribute("macrotext1", action and action.macro or nil)
end

-- Measuring (/prep measure): after each press, what it set off: the global
-- cooldown, a cast, the item's own cooldown, and the preset's other items
-- whose cooldown started with it (a shared cooldown). To learn which
-- consumables can follow each other without waiting.
local function SpellCooldown(spellID)
	if C_Spell and C_Spell.GetSpellCooldown then
		local ok, info = pcall(C_Spell.GetSpellCooldown, spellID)
		if ok and type(info) == "table" then
			return tonumber(ns.Public(info.startTime)) or 0, tonumber(ns.Public(info.duration)) or 0
		end
	end
	if GetSpellCooldown then
		local ok, start, duration = pcall(GetSpellCooldown, spellID)
		if ok then return tonumber(ns.Public(start)) or 0, tonumber(ns.Public(duration)) or 0 end
	end
	return 0, 0
end

function Rebuff.Measure(id, pressedAt)
	local c = ns.Catalog.Get(id)
	local parts = {}
	local gs, gd = SpellCooldown(61304)
	parts[#parts + 1] = gd > 0 and gs >= pressedAt - 0.1 and ("GCD %.1fs"):format(gd) or "no GCD"
	local cs, cd = CastTimes()
	if not cs and UnitChannelInfo then
		local ok, _, _, _, s, e = pcall(UnitChannelInfo, "player")
		s, e = ok and tonumber(ns.Public(s)), ok and tonumber(ns.Public(e))
		if s and e and e > s then cs, cd = s / 1000, (e - s) / 1000 end
	end
	parts[#parts + 1] = cs and ("cast %.1fs"):format(cd) or "no cast"
	local is, idur = ItemCooldown(id)
	parts[#parts + 1] = idur > 1.6 and is >= pressedAt - 0.1 and ("own cd %ds"):format(math.floor(idur + 0.5)) or "no own cd"
	local shared = {}
	for _, e in ipairs(ns.Presets.Enabled(ns.Presets.Active())) do
		if e.id ~= id then
			local s, d = ItemCooldown(e.id)
			if d > 1.6 and s >= pressedAt - 0.1 then
				shared[#shared + 1] = ("%s %ds"):format(ns.Catalog.Name(e.id), math.floor(d + 0.5))
			end
		end
	end
	ns.Print("|cff66ccffmeasure|r %s (%s): %s%s", ns.Catalog.Name(id), c and c.k or "?",
		table.concat(parts, ", "), #shared > 0 and ("; shared: " .. table.concat(shared, ", ")) or "")
end

local function PostClick(self, button, down)
	if button == "RightButton" then
		if down == false and not self.dragged and not ns.InCombat() then Rebuff.OpenMenu(self) end
		return
	end
	if not Rebuff.Acting(self, down) then return end -- a press is two clicks: once
	-- the game has acted: no macro left for a press of the key in combat,
	-- where PreClick can no longer change it
	if not ns.InCombat() then
		self:SetAttribute("type1", nil)
		self:SetAttribute("macrotext1", nil)
	end
	local action = self.action
	if action and action.kind == "use" then
		Rebuff.lastId, Rebuff.lastAt = action.id, GetTime()
		if Rebuff.measuring then
			local id, at = action.id, GetTime()
			C_Timer.After(0.3, function() Rebuff.Measure(id, at) end)
		end
		Rebuff.LockMeal(action.row)
	end
	C_Timer.After(0.5, Rebuff.Refresh)
end

-- Why what is next cannot be used at once (Rebuff.Next's returns): the text and
-- its color, or nil.
local function WaitReason(action, why, held)
	if action and action.kind == "use" then
		local start, duration = ItemCooldown(action.id)
		if start > 0 and duration > 1.5 then
			return string.format(L["Cooldown: %ds"], math.ceil(start + duration - GetTime())), 1, 0.6, 0.2
		end
	elseif why == "casting" then return L["Waits for the end of the cast."], 1, 1, 1
	elseif why == "eating" then
		return held and held.id == Rebuff.MealId() and L["In progress: its buff comes in a moment."] or Rebuff.WaitText(), 1, 1, 1
	elseif why == "moving" then
		return L["Stop to use it: the food and the weapon stones and oils wait while you move."], 1, 1, 1
	elseif why == "chili" then
		return L["Eating would remove %s: eat it yourself if you want the food buff."]:format(ns.Catalog.Name(12217)), 1, 0.6, 0.2
	end
end
-- The same of a tracker's line outlined (Rebuff.MarkOf).
function Rebuff.MarkReason(mark)
	if mark.action and mark.action.kind == "confirm" then return L["Confirm the weapon enchant"], 1, 1, 1 end
	return WaitReason(mark.action, mark.why, mark.held)
end

-- The same in a word, colored: under the button, on the tracker's line outlined;
-- nil: nothing to say. icon: on an icon, the shortest; not the game's question,
-- already on the screen.
function Rebuff.StateWord(action, why, icon)
	if action then return not icon and action.kind == "confirm" and W.Color("ff9933", L["confirm"]) or nil end
	if why == "moving" then return W.Color("999999", icon and L["stop (on an icon)"] or L["stop"]) end
	if why == "chili" then return W.Color("ff9933", L["chili"]) end
	if why == "eating" then return W.Color("999999", Rebuff.OnlyDrinking() and L["drinking"] or L["eating"]) end
end

-- Under the name of what is next or waits, in a tooltip: its step, or why it
-- waits, then the chili that waits for the meal.
local function ReasonLines(action, why, held, late)
	if action and action.kind == "use" then
		GameTooltip:AddLine(Rebuff.IsDrink(action.row) and L["drink (sit and drink)"] or Rebuff.PhaseText(action.phase), 0.7, 0.7, 0.7)
	end
	local text, r, g, b = WaitReason(action, why, held)
	if text then GameTooltip:AddLine(text, r, g, b, true) end
	if late then
		GameTooltip:AddLine(L["%s: after the meal (eating removes it)"]:format(ns.Catalog.Name(late.id)), 0.7, 0.7, 0.7, true)
	end
end

-- The tracker's line to highlight (option): what the next press uses, or what
-- waits. Rebuff.marked = { key, tone = "next" or "wait", action, why, held,
-- late }, as Rebuff.Next gave them to the button's refresh; nil: none.
-- Rebuff.meal = { id, since, ends }: the preset's food or drink in progress, until its
-- buff should come: counted down on its own line, the one highlighted or not.
local function Mark(action, why, held, late)
	local entry
	Rebuff.meal = nil
	if ns.Highlighted() then
		local id, since = ns.Tracker.snapshot.mealId, ns.Tracker.snapshot.mealSince
		if id and why ~= "preparing" and Unfed(since) then Rebuff.meal = { id = id, since = since, ends = since + WELL_FED_DELAY } end
		if action then entry = (action.row or action.lock).entry
		elseif held then entry = held.entry end
	end
	Rebuff.marked = entry and { key = ns.TrackerUI.LineKey(entry), tone = action and "next" or "wait",
		action = action, why = why, held = held, late = late } or nil
	ns.TrackerUI.Highlight()
end

-- The mark of a line of the tracker, or nil (the previews' sample lines, of
-- no preset: their entries have no id).
function Rebuff.MarkOf(d)
	local mark = Rebuff.marked
	if not mark or not (d.entry and d.entry.id) or d.prep then return nil end
	return mark.key == ns.TrackerUI.LineKey(d.entry) and mark or nil
end

-- What follows that line, in one: "Next: A, B, C and 4 more", an enchant
-- with its hand; nil: nothing.
local NEXT_NAMES = 3
function Rebuff.FollowingText(mark)
	local p = ns.Presets.Active()
	local names = {}
	for _, row in ipairs(p and Rebuff.Upcoming(p) or {}) do
		if ns.TrackerUI.LineKey(row.entry) ~= mark.key then
			local slot = row.entry.slot
			names[#names + 1] = ns.Catalog.Name(row.id) .. (slot == "oh" and " " .. L["OH"] or slot == "mh" and " " .. L["MH"] or "")
		end
	end
	local n = #names
	if n == 0 then return nil end
	local shown = n <= NEXT_NAMES and n or math.min(NEXT_NAMES, n - 2) -- never "1 more"
	local text = table.concat(names, ", ", 1, shown)
	return L["Next: %s"]:format(shown < n and L["%s and %d more"]:format(text, n - shown) or text)
end

-- In that line's full tooltip: what the button's says, a shorter list (the item's
-- own lines are there too).
local MARK_LINES = 4
function Rebuff.MarkLines(mark)
	if mark.action and mark.action.kind == "confirm" then
		GameTooltip:AddLine(L["Confirm the weapon enchant"], 1, 1, 1, true)
	end
	ReasonLines(mark.action, mark.why, mark.held, mark.late)
	local p = ns.Presets.Active()
	if p then UpcomingLines(p, MARK_LINES) end
end

function Rebuff.Create()
	if Rebuff.frame then return Rebuff.frame end
	-- container: the button, the next one's icon.
	-- Hidden in combat by the game, docked or floating, whatever Hide in combat
	-- says (its parent's visibility driver: a state snippet hiding it did not
	-- on Forever): it would use nothing there (DoPreClick). Shown or hidden by
	-- the addon out of combat only.
	local f = W.TipWindow(CreateFrame("Frame", "ShConsumsRebuff", W.CombatHider("ShConsumsRebuffHolder")))
	Rebuff.frame = f
	f:SetSize(SIZE + 2 * MARGIN, SIZE + 2 * MARGIN)
	f:SetFrameStrata("MEDIUM")
	f:SetClampedToScreen(true)
	f:SetMovable(true)

	local b = CreateFrame("Button", "ShConsumsRebuffButton", f, "SecureActionButtonTemplate")
	Rebuff.button = b
	b:SetSize(SIZE, SIZE)
	b:SetPoint("TOPLEFT", f, "TOPLEFT", MARGIN, -MARGIN)
	b:RegisterForClicks("AnyUp", "AnyDown")
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetAllPoints()
	b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	local okCd, cd = pcall(CreateFrame, "Cooldown", nil, b, "CooldownFrameTemplate")
	if okCd and cd then
		cd:SetAllPoints()
		b.cooldown = cd
	end
	b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	b:SetPushedTexture("Interface\\Buttons\\UI-Quickslot-Depress")
	b.count = W.Text(b, "NumberFontNormal")
	b.count:SetPoint("BOTTOMRIGHT", -2, 2)
	b.label = W.Text(b, "GameFontNormalSmall")
	b.label:SetPoint("TOP", b, "BOTTOM", 0, -2)
	ns.Skin.Track("icon", b)
	b:SetScript("PreClick", PreClick)
	b:SetScript("PostClick", PostClick)
	-- a press of the mouse: used on its release (Rebuff.Acting); once the
	-- release's clicks are done, a press of the key again
	b:SetScript("OnMouseDown", function(self)
		self.dragged = nil
		if not ns.InCombat() then MousePress(self, true) end
	end)
	b:SetScript("OnMouseUp", function(self)
		C_Timer.After(0, function()
			self.mouse, self.dragged = nil, nil
			if not ns.InCombat() then self:SetAttribute("useOnKeyDown", nil) end
		end)
	end)
	-- a drag uses nothing; unlocked, it moves the button: docked next to the
	-- tracker, or placed (Rebuff.StartDrag)
	b:RegisterForDrag("LeftButton")
	b:SetScript("OnDragStart", function(self)
		self.dragged = true
		if ns.InCombat() or Rebuff.Locked() then return end
		GameTooltip:Hide()
		Rebuff.StartDrag()
	end)
	b:SetScript("OnDragStop", function() Rebuff.StopDrag() end)
	-- the consumable after this one, smaller, beside it
	f.preview = f:CreateTexture(nil, "ARTWORK")
	f.preview:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	f.previewBorder = f:CreateTexture(nil, "BORDER")
	f.previewBorder:SetColorTexture(0, 0, 0, 0.8)
	f.previewBorder:SetPoint("TOPLEFT", f.preview, "TOPLEFT", -1, 1)
	f.previewBorder:SetPoint("BOTTOMRIGHT", f.preview, "BOTTOMRIGHT", 1, -1)
	b:SetScript("OnEnter", function(self)
		W.TipOpen(self)
		local action, why, held, late = Rebuff.Next()
		if action and action.kind == "confirm" then
			GameTooltip:SetText(L["Confirm the weapon enchant"])
			GameTooltip:AddLine(L["Click to accept the replacement."], 1, 1, 1, true)
		elseif action then
			GameTooltip:SetText(L["Next: %s"]:format(ns.Catalog.Name(action.id)))
		elseif why == "eating" then
			GameTooltip:SetText(held and ns.Catalog.Name(held.id) or Rebuff.OnlyDrinking() and L["Drinking"] or L["Eating"])
		elseif why == "moving" then
			GameTooltip:SetText(L["Next: %s"]:format(ns.Catalog.Name(held.id)))
		elseif held then -- "casting", "chili"
			GameTooltip:SetText(ns.Catalog.Name(held.id))
		end
		ReasonLines(action, why, held, late)
		local p = not ns.Presets.Preparing() and ns.Presets.Active()
		if p then
			if ns.Presets.LightMode(p) then GameTooltip:AddLine(W.Color(ns.Presets.LIGHT_COLOR, L["Light mode"])) end
			UpcomingLines(p)
		end
		-- unlocked: what a drag does, and why a click uses nothing (nothing shows it)
		if not Rebuff.Locked() then
			if GameTooltip:NumLines() == 0 then GameTooltip:SetText(L["Rebuff button"]) end
			GameTooltip:AddLine(L["Unlocked: drag it to dock or place it. Lock it to use it."], 1, 0.82, 0, true)
		end
		if GameTooltip:NumLines() == 0 then return GameTooltip:Hide() end -- nothing due: its label says it
		GameTooltip:AddLine(L["Right-click: menu"], 0.5, 0.5, 0.5) -- nothing shows it
		W.TipShow()
		Rebuff.DockTip()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	-- unlocked: the green veil and edge of what moves, an open padlock in its
	-- corner (Rebuff.SyncLockMark); the mouse left to the button (its drag)
	local mark = W.MoveVeil(b)
	b.lockMark = mark
	mark:SetFrameLevel((tonumber(b:GetFrameLevel()) or 1) + 5)
	mark.padlock = mark:CreateTexture(nil, "OVERLAY")
	mark.padlock:SetSize(14, 14)
	mark.padlock:SetPoint("TOPRIGHT", mark, "TOPRIGHT", -1, -1)
	mark.padlock:SetTexture(W.Padlock(false))

	Rebuff.ApplyLook()
	return f
end

-- Unlocked: its mark shown, its icon greyed (Refresh keeps it so). From its
-- lock's changes and its look's only (SetLocked, ApplyLook), never each frame.
function Rebuff.SyncLockMark()
	local b = Rebuff.button
	if not (b and b.lockMark) then return end
	local unlocked = not Rebuff.Locked()
	b.lockMark:SetShown(unlocked)
	if unlocked and b.icon.SetDesaturated then b.icon:SetDesaturated(true) end
end

-- Unlocked to be moved: shown even with nothing to press, from the moment it
-- is unlocked (Rebuff.unlocked) to the next lock or reload, as the tracker's
-- list; with the compact tracker, as long as both are unlocked (its icons'
-- overlay shows too). Never while preparing (nothing to use then) nor in
-- combat. Docked, with the tracker only (UpdateVisibility).
function Rebuff.ShownToMove()
	return not Rebuff.Locked() and (Rebuff.unlocked or Rebuff.FormKey() == "Compact") and not ns.ButtonHidden()
		and not ns.Presets.Preparing() and not ns.InCombat() and true or false
end

-- The upcoming icon: how far it reaches past the frame's edge on its side
-- (0 when not shown), half the button's size, 4 px from it.
function Rebuff.PreviewExtra(look)
	look = look or ns.Look()
	if not look.rebuffPreview then return 0 end
	return math.floor((tonumber(look.rebuffSize) or SIZE) * 0.5) + 4 - MARGIN
end

-- The upcoming icon beside the button, on side ("left" or "right"): outside
-- the frame, which stays the button's alone, so that the button is placed as
-- if there were none (Rebuff.Place picks the side).
function Rebuff.PlacePreview(f, b, side)
	f.previewSide = side == "left" and "left" or "right"
	f.preview:ClearAllPoints()
	if f.previewSide == "left" then f.preview:SetPoint("BOTTOMRIGHT", b, "BOTTOMLEFT", -4, 0)
	else f.preview:SetPoint("BOTTOMLEFT", b, "BOTTOMRIGHT", 4, 0) end
end

-- Size and preview from the Settings tab (out of combat: the frame is
-- protected).
-- Sizes and places the parts of a rebuff frame (the real one or the
-- preview): button, the next one's icon.
local function Arrange(f, b, look)
	local size = tonumber(look.rebuffSize) or SIZE
	local small = math.floor(size * 0.5)
	f:SetSize(size + 2 * MARGIN, size + 2 * MARGIN)
	b:SetSize(size, size)
	b:ClearAllPoints()
	b:SetPoint("TOPLEFT", f, "TOPLEFT", MARGIN, -MARGIN)
	f.preview:SetSize(small, small)
	Rebuff.PlacePreview(f, b, f.previewSide)
end

function Rebuff.ApplyLook()
	local f, b = Rebuff.frame, Rebuff.button
	if not f or ns.InCombat() then return end
	Arrange(f, b, ns.Look())
	Rebuff.Place()
	Rebuff.Refresh()
	Rebuff.SyncLockMark()
end

-- Its lock. With the compact tracker, the tracker's: both moved or both used,
-- one lock (TrackerUI.SetLocked tells it, LockChanged). The list's, its own.
function Rebuff.Locked()
	if Rebuff.FormKey() == "Compact" then return ns.TrackerUI.Locked() end
	return ns.settings.rebuffLocked and true or false
end

-- The tracker changed form (compact or list): the lock read changes with it.
function Rebuff.SyncLock()
	if ns.InCombat() then return end
	Rebuff.Refresh()
	Rebuff.SyncLockMark()
end

-- Its lock just changed (its own, or the tracker's with the compact tracker).
function Rebuff.LockChanged()
	local locked = Rebuff.Locked()
	Rebuff.unlocked = not locked or nil
	Rebuff.Refresh() -- shown or not to be moved
	Rebuff.SyncLockMark()
	if not locked then C_Timer.After(0, Rebuff.DockTip) end -- once its menu is closed
end

-- Locked or not: its menu and the Settings tab. Unlocked, a drag moves it and
-- a click uses nothing (its key still does); locked by default. With the
-- compact tracker: the tracker's lock, which locks both.
function Rebuff.SetLocked(locked)
	if Rebuff.FormKey() == "Compact" then return ns.TrackerUI.SetLocked(locked and true or false) end
	ns.settings.rebuffLocked = locked and true or false
	Rebuff.LockChanged()
	ns.ConfigUI.RefreshSettings()
end

-- The first time it is unlocked, or hovered unlocked: how to move it. Once per
-- account, out of combat.
function Rebuff.DockTip()
	local b, s = Rebuff.button, ns.settings
	if s.dockTipSeen or Rebuff.Locked() or ns.InCombat() or not (b and b:IsVisible()) or not ns.Tips then return end
	ns.Tips.Show(UIParent, { { target = b, side = "above",
		text = L["Drag it next to the tracker to dock it, or anywhere to place it."] } },
		function() s.dockTipSeen = true end)
	Rebuff.tipShown = true
end

-- Its menu (a right-click on it), as the tracker's: the Settings tab's
-- words and values. What shows the next consumable is in Settings only: a
-- curious click here would take the button away.
local SIZES = { 32, 40, 48, 56, 64 }
local cogMenu
function Rebuff.Menu(cog, root)
	local C, s = ns.ConfigUI, ns.settings
	W.SettingsEntry(root, "rebuff")
	W.LockEntry(root, L["Lock rebuff button"], Rebuff.Locked, function()
		Rebuff.SetLocked(not Rebuff.Locked())
	end)
	-- floating: the way back to the tracker; the button moves from under the menu: closed
	if not Rebuff.Docked() then
		root:CreateButton(L["Dock to tracker"], function()
			Rebuff.DockBack()
			return MenuResponse and MenuResponse.CloseAll or nil
		end)
	end
	root:CreateTitle(L["Appearance"])
	W.ExplainEntry(root:CreateCheckbox(L["Show upcoming"], function() return ns.Look().rebuffPreview and true or false end,
		function()
			ns.Look().rebuffPreview = not ns.Look().rebuffPreview
			C.LookChanged()
		end), L["Show upcoming"], C.UPCOMING_TEXT)
	W.ValueEntry(root, L["Size"], function(menu)
		W.SizeRadios(menu, function() return tonumber(ns.Look().rebuffSize) end, function(v)
			ns.Look().rebuffSize = v
			C.LookChanged()
		end, SIZES, function(v) return ("%d px"):format(v) end, SIZE)
	end)
end

-- Its menu beside the button, never over what it changes: past the tracker
-- too when docked to it.
function Rebuff.MenuBeside()
	local tracker = Rebuff.Docked() and ns.TrackerUI and ns.TrackerUI.frame
	return Rebuff.frame, tracker or nil
end
cogMenu = W.StaysOpen(Rebuff.Menu, function() return tostring(Rebuff.Locked()) .. tostring(Rebuff.Docked()) end, true, Rebuff.MenuBeside)
function Rebuff.OpenMenu(cog) W.OpenMenu(cog, cogMenu, nil, true, Rebuff.MenuBeside) end

-------------------------------------------------------------------------------
-- Preview in the Settings tab: a look-alike (not the secure button), with a
-- stand-in tracker when it follows the tracker, on the chosen side.
-------------------------------------------------------------------------------
function Rebuff.CreatePreview(parent)
	local pv = CreateFrame("Frame", nil, parent)
	pv.tracker = CreateFrame("Frame", nil, pv, "BackdropTemplate")
	pv.tracker:SetSize(96, 64)
	if pv.tracker.SetBackdrop then
		pv.tracker:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			edgeSize = 10, insets = { left = 2, right = 2, top = 2, bottom = 2 } })
		pv.tracker:SetBackdropColor(0, 0, 0, 0.5)
		pv.tracker:SetBackdropBorderColor(0.4, 0.4, 0.4, 0.8)
	end
	pv.tracker.text = W.Text(pv.tracker, "GameFontDisableSmall", L["Tracker"])
	pv.tracker.text:SetPoint("CENTER")

	local f = CreateFrame("Frame", nil, pv)
	pv.box = f
	local b = CreateFrame("Frame", nil, f)
	pv.button = b
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetAllPoints()
	b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	b.icon:SetTexture(ns.Catalog.Icon(21151)) -- a rum: an instant buff, first
	b.count = W.Text(b, "NumberFontNormal", "4")
	b.count:SetPoint("BOTTOMRIGHT", -2, 2)
	ns.Skin.Track("icon", b)
	f.preview = f:CreateTexture(nil, "ARTWORK")
	f.preview:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	f.preview:SetTexture(ns.Catalog.Icon(12404)) -- then a weapon stone
	f.previewBorder = f:CreateTexture(nil, "BORDER")
	f.previewBorder:SetColorTexture(0, 0, 0, 0.8)
	f.previewBorder:SetPoint("TOPLEFT", f.preview, "TOPLEFT", -1, 1)
	f.previewBorder:SetPoint("BOTTOMRIGHT", f.preview, "BOTTOMRIGHT", 1, -1)
	return pv
end

-- Lays the preview out in room x room pixels or less; returns its height.
function Rebuff.DrawPreview(pv, room)
	local look = ns.Look()
	local f, t = pv.box, pv.tracker
	Arrange(f, pv.button, look)
	f.preview:SetShown(look.rebuffPreview and true or false)
	f.previewBorder:SetShown(look.rebuffPreview and true or false)
	local side, at = Rebuff.Dock()
	local docked = side ~= nil
	f:SetAlpha((ns.ButtonHidden() or docked and ns.TrackerHidden()) and 0.35 or 1)
	f:ClearAllPoints()
	t:ClearAllPoints()
	-- the upcoming icon on its side for that place (Rebuff.Place), past the box
	local pside = docked and Rebuff.PreviewSide(side, at) or "right"
	Rebuff.PlacePreview(f, pv.button, pside)
	local extra = Rebuff.PreviewExtra(look)
	local exl, exr = pside == "left" and extra or 0, pside == "right" and extra or 0
	local w, h = f:GetWidth(), f:GetHeight()
	if not docked then
		t:Hide()
		f:SetPoint("TOPLEFT", pv, "TOPLEFT", exl, 0)
		w = w + extra
	else
		t:Show()
		local fw, fh, tw, th = w, h, t:GetWidth(), t:GetHeight()
		-- the button's top left corner from the stand-in's, y downwards
		local edge = Rebuff.EdgeOf(side, at)
		local x, y
		if side == "left" or side == "right" then
			x = side == "left" and -fw - 4 or tw + 4
			y = edge == "TOP" and 0 or edge == "BOTTOM" and th - fh or (th - fh) / 2
		else
			x = edge == "LEFT" and 0 or edge == "RIGHT" and tw - fw or (tw - fw) / 2
			y = side == "above" and -fh - 4 or th + 4
		end
		-- both inside the preview, whichever is the further left or up
		local left, top = math.min(0, x - exl), math.min(0, y)
		t:SetPoint("TOPLEFT", pv, "TOPLEFT", -left, top)
		f:SetPoint("TOPLEFT", pv, "TOPLEFT", x - left, top - y)
		w, h = math.max(tw, x + fw + exr) - left, math.max(th, y + fh) - top
	end
	local scale = math.min(1, room / math.max(w, h))
	pv:SetScale(scale)
	pv:SetSize(w, h)
	return h * scale
end

-------------------------------------------------------------------------------
-- Where it sits: docked next to the tracker, at one of 12 places (4 sides, 3
-- along each: its start, middle, end), or floating where it was dropped. One
-- choice for each form of the tracker (its list, its compact icons), as their
-- places: settings.rebuffDockList / rebuffDockCompact, "<side>:<at>" or
-- "free"; rebuffPosList / rebuffPosCompact, the floating places.
-------------------------------------------------------------------------------
local SIDES = { below = true, above = true, left = true, right = true }
local ATS = { start = true, middle = true, ["end"] = true }
local OPPOSITE = { below = "above", above = "below", left = "right", right = "left" }
Rebuff.SLOT_ORDER = { "below", "above", "left", "right" }
Rebuff.AT_ORDER = { "start", "middle", "end" }
-- along a side, the edge it shares with the tracker: the tracker's left, its
-- middle or its right above or below it; its top, middle or bottom beside it
local EDGE = { across = { start = "LEFT", middle = "", ["end"] = "RIGHT" },
	beside = { start = "TOP", middle = "", ["end"] = "BOTTOM" } }

local function FormKey() return ns.TrackerUI and ns.TrackerUI.Form and ns.TrackerUI.Form() == "compact" and "Compact" or "List" end
Rebuff.FormKey = FormKey
-- The side and the place along it for the form shown, or nil: floating.
function Rebuff.Dock()
	local side, at = tostring(ns.settings["rebuffDock" .. FormKey()] or ""):match("^(%a+):(%a+)$")
	if side and SIDES[side] and ATS[at] then return side, at end
end
-- Docked (its old docked place still to turn into a floating one: docked).
function Rebuff.Docked() return ns.settings.rebuffDockPending ~= nil or Rebuff.Dock() ~= nil end

-- With a tracker hidden for a fight: the button is left as it is, where it
-- is, from the very start of the fight (combat not yet locked) until the
-- tracker is back.
local function HeldForFight()
	return Rebuff.Docked() and ns.TrackerUI and ns.TrackerUI.HiddenForFight() or false
end

-- The button's frame (fw x fh) next to the tracker's rect (screen, y upwards):
-- on side, by edge (EDGE), moved by ox, oy; compact, the button itself in line
-- with the icons, its frame's margin past them. Returns its left and top.
local function DockedRect(side, edge, left, top, width, height, fw, fh, compact, ox, oy)
	local x, y
	if side == "left" or side == "right" then
		x = side == "left" and left - 4 - fw or left + width + 4
		y = edge == "TOP" and top or edge == "BOTTOM" and top - height + fh or top - height / 2 + fh / 2
		if compact and edge == "TOP" then y = y + MARGIN elseif compact and edge == "BOTTOM" then y = y - MARGIN end
	else
		x = edge == "LEFT" and left or edge == "RIGHT" and left + width - fw or left + width / 2 - fw / 2
		y = side == "above" and top + 4 + fh or top - height - 4
		if compact and edge == "LEFT" then x = x - MARGIN elseif compact and edge == "RIGHT" then x = x + MARGIN end
	end
	return x + (ox or 0), y + (oy or 0)
end
local function EdgeOf(side, at) return EDGE[(side == "left" or side == "right") and "beside" or "across"][at] end
Rebuff.EdgeOf = EdgeOf
-- One of the 12 places: the frame's left and top on the screen.
function Rebuff.SlotRect(side, at, left, top, width, height, fw, fh, compact)
	return DockedRect(side, EdgeOf(side, at), left, top, width, height, fw, fh, compact)
end
-- What is seen of the frame (fw x fh at x, y) inside the screen (its size
-- unknown: yes): the button and the upcoming icon, not its margin around them
-- (compact, in line with icons against the edge, the margin is past it).
-- With the upcoming icon on pside, past the frame on that side.
function Rebuff.OnScreen(x, y, fw, fh, pside)
	local w, h = tonumber(UIParent:GetWidth()), tonumber(UIParent:GetHeight())
	if not (w and h) then return true end
	local extra = Rebuff.PreviewExtra()
	local low = pside == "left" and extra > 0 and x - extra or x + MARGIN
	local high = pside == "right" and extra > 0 and x + fw + extra or x + fw - MARGIN
	return low >= 0 and y - fh + MARGIN >= 0 and high <= w and y - MARGIN <= h
end
-- The upcoming icon's side for a place: above or below the tracker, toward its
-- middle at its right end, else on the right; beside it, outward, never
-- between the button and the tracker.
function Rebuff.PreviewSide(side, at)
	if side == "left" then return "left" elseif side == "right" then return "right" end
	return at == "end" and "left" or "right"
end
-- Kept on the screen by what is seen: the button, the icon on its side.
local function Clamp(f, pside)
	local extra = Rebuff.PreviewExtra()
	local l = pside == "left" and extra > 0 and -extra or MARGIN
	local r = pside == "right" and extra > 0 and extra or -MARGIN
	f:SetClampRectInsets(l, r, -MARGIN, MARGIN)
end

-- Before 0.6.0-beta.15: a docked button moved along its side or by an offset
-- becomes floating at the same place, from the first time the tracker shows
-- (settings.rebuffDockPending: its side, alignment, offsets; Core.InitDB).
local function PlacePending(f, left, top, width, height, compact)
	local s = ns.settings
	local side, align, ox, oy = unpack(s.rebuffDockPending)
	if not SIDES[side] then side = "below" end
	local edge
	if side == "left" or side == "right" then
		edge = align == "center" and "" or align == "end" and "BOTTOM" or "TOP"
	elseif align == "start" then edge = "LEFT" elseif align == "center" then edge = "" elseif align == "end" then edge = "RIGHT"
	else edge = (select(2, ns.TrackerUI.Held())) end
	local x, y = DockedRect(side, edge, left, top, width, height, tonumber(f:GetWidth()) or 0, tonumber(f:GetHeight()) or 0,
		compact, tonumber(ox) or 0, tonumber(oy) or 0)
	s.rebuffPosList, s.rebuffPosCompact = { "TOPLEFT", "BOTTOMLEFT", x, y }, { "TOPLEFT", "BOTTOMLEFT", x, y }
	s.rebuffDockList, s.rebuffDockCompact, s.rebuffDockPending = "free", "free", nil
	f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
end

-- Docked: next to the tracker, placed (not anchored: anchoring a protected
-- frame to the tracker would make it protected in combat) each time the
-- tracker shows, moves or changes size. The side chosen without room for it:
-- the opposite one, at the same place along it, the choice kept; neither: the
-- chosen one, kept on the screen. Floating: where it was dropped.
function Rebuff.Place()
	local f = Rebuff.frame
	if not f or ns.InCombat() or HeldForFight() or f.moving then return end
	f:ClearAllPoints()
	Rebuff.shownSide = nil
	local tracker = ns.TrackerUI and ns.TrackerUI.frame
	if Rebuff.Docked() and tracker then
		-- the tracker hidden: so is the button (UpdateVisibility), placed
		-- again as the tracker shows
		local left, top, width, height
		if tracker:IsVisible() then left, top, width, height = Rebuff.ScreenRect(tracker) end
		if left then
			Rebuff.SyncLayer()
			local compact = tracker.lookCompact
			if ns.settings.rebuffDockPending then return PlacePending(f, left, top, width, height, compact) end
			local side, at = Rebuff.Dock()
			local fw, fh = tonumber(f:GetWidth()) or 0, tonumber(f:GetHeight()) or 0
			local x, y = Rebuff.SlotRect(side, at, left, top, width, height, fw, fh, compact)
			local pside = Rebuff.PreviewSide(side, at)
			if not Rebuff.OnScreen(x, y, fw, fh, pside) then
				local other = OPPOSITE[side]
				local ox, oy = Rebuff.SlotRect(other, at, left, top, width, height, fw, fh, compact)
				local oside = Rebuff.PreviewSide(other, at)
				if Rebuff.OnScreen(ox, oy, fw, fh, oside) then side, x, y, pside = other, ox, oy, oside end
			end
			Rebuff.shownSide = side
			Rebuff.PlacePreview(f, Rebuff.button, pside)
			Clamp(f, pside)
			f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
			return
		end
	end
	-- free: the tracker's layer (Rebuff.SyncLayer), under the game's windows
	Rebuff.SyncLayer()
	local pos = ns.settings["rebuffPos" .. FormKey()]
	if pos and pos[1] then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else f:SetPoint("CENTER", UIParent, "CENTER", 0, 120) end
	-- floating: the icon on the right, on the left when the right has no room
	local right, w = tonumber(f:GetRight()), tonumber(UIParent:GetWidth())
	local pside = right and w and right + Rebuff.PreviewExtra() > w and "left" or "right"
	Rebuff.PlacePreview(f, Rebuff.button, pside)
	Clamp(f, pside)
end

-- The tracker's layer (TrackerUI.SyncStrata): MEDIUM, under the game's
-- windows, raised with it while preparing at the auction house. Docked, just
-- above it too (a window over the tracker is over the button too). Checked
-- every frame while the tracker shows, out of combat.
function Rebuff.SyncLayer()
	local f, tracker = Rebuff.frame, ns.TrackerUI and ns.TrackerUI.frame
	if not f or ns.InCombat() then return end
	local strata = tracker and tracker:GetFrameStrata() or "MEDIUM"
	if f:GetFrameStrata() ~= strata then f:SetFrameStrata(strata) end
	if not tracker or not Rebuff.Docked() then return end
	local level = (tonumber(tracker:GetFrameLevel()) or 1) + 10
	if f:GetFrameLevel() ~= level then f:SetFrameLevel(level) end
end

-- Docked again, the form shown, at its default place (Dock to tracker).
function Rebuff.DockBack()
	ns.settings["rebuffDock" .. FormKey()] = nil
	Rebuff.Place(); Rebuff.Refresh()
	if ns.ConfigUI.RefreshSettings then ns.ConfigUI.RefreshSettings() end
end
-- Both forms docked at their default place (/prep reset, the section's Reset).
function Rebuff.ResetPosition()
	local s = ns.settings
	s.rebuffDockList, s.rebuffDockCompact, s.rebuffPosList, s.rebuffPosCompact, s.rebuffDockPending = nil, nil, nil, nil, nil
	Rebuff.Place()
end

-------------------------------------------------------------------------------
-- The drag (unlocked, out of combat): the 12 places shown pale around the
-- tracker, those that keep it on the screen; the nearest to the cursor lit,
-- within reach; dropped there, docked; elsewhere, floating where it is. Its
-- work each frame only while dragged.
-------------------------------------------------------------------------------
local ghosts
local function Ghosts()
	if ghosts then return ghosts end
	ghosts = CreateFrame("Frame", nil, UIParent)
	Rebuff.ghosts = ghosts
	ghosts:SetAllPoints(UIParent)
	ghosts:EnableMouse(false)
	ghosts.list = {}
	for i = 1, 12 do ghosts.list[i] = W.MoveVeil(ghosts) end
	ghosts:Hide()
	return ghosts
end
-- the green of what moves (W.MoveVeil): pale, lit at full
local function Light(t, on) t:SetAlpha(on and 1 or 0.35) end

-- The places offered: those of the form shown that fit the screen, one where
-- they would overlap (a tracker with few icons): along a side, its start and
-- end overlapping, the middle alone (else the first of them); the middle
-- overlapping one of them, the start and the end.
function Rebuff.Slots()
	local f, tracker = Rebuff.frame, ns.TrackerUI and ns.TrackerUI.frame
	local out = {}
	if not (f and tracker and tracker:IsVisible()) then return out end
	local left, top, width, height = Rebuff.ScreenRect(tracker)
	if not left then return out end
	local fw, fh = tonumber(f:GetWidth()) or 0, tonumber(f:GetHeight()) or 0
	local size = tonumber(Rebuff.button and Rebuff.button:GetWidth()) or SIZE
	for _, side in ipairs(Rebuff.SLOT_ORDER) do
		local along, fit = side == "left" or side == "right", {}
		for _, at in ipairs(Rebuff.AT_ORDER) do
			local x, y = Rebuff.SlotRect(side, at, left, top, width, height, fw, fh, tracker.lookCompact)
			if Rebuff.OnScreen(x, y, fw, fh, Rebuff.PreviewSide(side, at)) then
				fit[at] = { side = side, at = at, x = x, y = y, pos = along and y or x }
			end
		end
		local function Near(a, b) return a and b and math.abs(a.pos - b.pos) < size end
		local first, mid, last = fit.start, fit.middle, fit["end"]
		if Near(first, last) then
			if mid then first = nil end
			last = nil
		elseif Near(mid, first) or Near(mid, last) then mid = nil end
		if first then out[#out + 1] = first end
		if mid then out[#out + 1] = mid end
		if last then out[#out + 1] = last end
	end
	return out
end

-- The place nearest to (cx, cy), screen coordinates, within reach, or nil.
function Rebuff.Nearest(slots, cx, cy)
	local b = Rebuff.button
	local size = tonumber(b and b:GetWidth()) or SIZE
	local reach, best, bestD = math.max(48, 1.5 * size), nil, nil
	for _, slot in ipairs(slots) do
		-- the button's middle at that place
		local mx, my = slot.x + MARGIN + size / 2, slot.y - MARGIN - size / 2
		local d = math.sqrt((mx - cx) ^ 2 + (my - cy) ^ 2)
		if d <= reach and (not bestD or d < bestD) then best, bestD = slot, d end
	end
	return best
end

local function Cursor()
	local x, y = GetCursorPosition()
	local scale = tonumber(UIParent:GetEffectiveScale()) or 1
	return (tonumber(x) or 0) / scale, (tonumber(y) or 0) / scale
end

function Rebuff.StartDrag()
	local f, b = Rebuff.frame, Rebuff.button
	if not f or f.moving or ns.InCombat() or Rebuff.Locked() then return end
	if ns.Tips and Rebuff.tipShown then ns.Tips.Hide() end
	local g = Ghosts()
	local slots = Rebuff.Slots()
	Rebuff.slots, Rebuff.lit = slots, nil
	local size = tonumber(b:GetWidth()) or SIZE
	for i, t in ipairs(g.list) do
		local slot = slots[i]
		t:SetShown(slot ~= nil)
		if slot then
			t:ClearAllPoints()
			t:SetSize(size, size)
			t:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", slot.x + MARGIN, slot.y - MARGIN)
			Light(t, false)
			slot.ghost = t
		end
	end
	g:SetFrameStrata(f:GetFrameStrata() or "MEDIUM")
	g:Show()
	f.moving = true
	f:StartMoving()
	g:SetScript("OnUpdate", function()
		local lit = Rebuff.Nearest(slots, Cursor())
		if lit == Rebuff.lit then return end
		if Rebuff.lit then Light(Rebuff.lit.ghost, false) end
		if lit then Light(lit.ghost, true) end
		Rebuff.lit = lit
	end)
end

local function EndDrag()
	local f = Rebuff.frame
	f.moving = nil
	f:StopMovingOrSizing()
	if ghosts then
		ghosts:SetScript("OnUpdate", nil)
		for _, t in ipairs(ghosts.list) do t:Hide() end
		ghosts:Hide()
	end
	local lit = Rebuff.lit
	Rebuff.slots, Rebuff.lit = nil, nil
	return lit
end

-- Dropped: docked at the place lit, else floating where it is.
function Rebuff.StopDrag()
	local f = Rebuff.frame
	if not (f and f.moving) then return end
	local lit = EndDrag()
	local key, s = FormKey(), ns.settings
	if lit then
		s["rebuffDock" .. key] = lit.side .. ":" .. lit.at
	else
		s["rebuffDock" .. key] = "free"
		local left, top = tonumber(f:GetLeft()), tonumber(f:GetTop())
		if left and top then s["rebuffPos" .. key] = { "TOPLEFT", "BOTTOMLEFT", left, top } end
	end
	s.rebuffDockPending = nil
	Rebuff.Place()
	Rebuff.Refresh()
	if ns.ConfigUI.RefreshSettings then ns.ConfigUI.RefreshSettings() end
end

-- A fight begins while it is dragged: nothing kept, back at its place after it.
function Rebuff.CancelDrag()
	local f = Rebuff.frame
	if not (f and f.moving) then return end
	EndDrag()
end

-- Shown out of combat when enabled, when there is something to press (or
-- a meal to wait for) and, docked, while the tracker shows: the tracker
-- hidden on this character, docked to nothing, hidden with it (its key still
-- works, as with Key only).
function Rebuff.UpdateVisibility(action, why)
	local f = Rebuff.frame
	if not f or ns.InCombat() or HeldForFight() then return end
	if action == nil and why == nil then action, why = Rebuff.Next() end
	-- with the Settings tab open: shown anyway (a placeholder), to see it
	-- unlocked to be moved: shown anyway (Rebuff.ShownToMove)
	local show = not ns.ButtonHidden() and (action ~= nil or why == "casting" or why == "eating" or why == "moving" or why == "chili"
		or ns.ConfigUI.SettingsOpen() or Rebuff.ShownToMove())
	-- with the tracker: shown with it, hidden with it
	if show and Rebuff.Docked() then
		local tracker = ns.TrackerUI and ns.TrackerUI.frame
		show = not ns.TrackerHidden() and tracker and tracker:IsVisible() or false
	end
	f:SetShown(show and true or false)
end

function Rebuff.Refresh()
	local b = Rebuff.button
	if not b or ns.InCombat() then return end
	-- worked out once for both
	local action, why, held, late, plan, ownMeal = Rebuff.Next()
	Rebuff.UpdateVisibility(action, why)
	Mark(action, why, held, late)
	-- the editor's Order drawer: what the button skips on the move
	ns.OrderUI.Mark(nil, plan, ownMeal)
	local id
	if action then
		id = action.id or Rebuff.lastId
		b.icon:SetTexture(ns.Catalog.Icon(id or 0))
		if b.icon.SetDesaturated then b.icon:SetDesaturated(false) end
		b.count:SetText(action.row and action.row.bags or "")
		local label = Rebuff.StateWord(action)
			or (Rebuff.Asking() and W.Color(Rebuff.Waiting() and "999999" or "ff9933", L["again?"])) or ""
		b.label:SetText(label)
	elseif why == "casting" then
		-- the stone being applied, greyed under its cast's swipe
		id = held.id
		b.icon:SetTexture(ns.Catalog.Icon(id))
		if b.icon.SetDesaturated then b.icon:SetDesaturated(true) end
		b.count:SetText(held.bags or "")
		b.label:SetText("")
	elseif why == "eating" then
		-- what waits for the end of the meal or the drink, greyed (no id: the
		-- swipe is the meal's, not the item's cooldown)
		b.icon:SetTexture(held and ns.Catalog.Icon(held.id) or WAIT_ICON)
		if b.icon.SetDesaturated then b.icon:SetDesaturated(true) end
		b.count:SetText(held and held.bags or "")
		b.label:SetText(Rebuff.StateWord(nil, why))
	elseif why == "moving" then
		-- the food or the stone, greyed until the character stops
		id = held.id
		b.icon:SetTexture(ns.Catalog.Icon(id))
		if b.icon.SetDesaturated then b.icon:SetDesaturated(true) end
		b.count:SetText(held.bags or "")
		b.label:SetText(Rebuff.StateWord(nil, why))
	elseif why == "chili" then
		-- the food, greyed: eating would remove the chili
		id = held.id
		b.icon:SetTexture(ns.Catalog.Icon(id))
		if b.icon.SetDesaturated then b.icon:SetDesaturated(true) end
		b.count:SetText(held.bags or "")
		b.label:SetText(Rebuff.StateWord(nil, why))
	else
		-- nothing to press, shown for the Settings tab: a placeholder
		b.icon:SetTexture(PLACEHOLDER_ICON)
		if b.icon.SetDesaturated then b.icon:SetDesaturated(true) end
		b.count:SetText("")
		b.label:SetText(W.Color("999999", why == "preparing" and L["preparing"] or L["nothing to rebuff"]))
	end
	-- unlocked: greyed whatever it shows (its mark, Rebuff.SyncLockMark)
	if not Rebuff.Locked() and b.icon.SetDesaturated then b.icon:SetDesaturated(true) end
	-- the one after; the chili greyed while it waits for a meal
	local greyed = not action and late and late ~= held
	local afterId = ns.Look().rebuffPreview and (greyed and late.id or Rebuff.AfterNext(action, plan, ownMeal))
	local f = Rebuff.frame
	f.preview:SetShown(afterId and true or false)
	f.previewBorder:SetShown(afterId and true or false)
	if afterId then
		f.preview:SetTexture(ns.Catalog.Icon(afterId))
		if f.preview.SetDesaturated then f.preview:SetDesaturated(greyed and true or false) end
	end
	b.shownId, b.shownEating = id, why == "eating"
	b.shownCasting = why == "casting"
	Rebuff.UpdateCallout(action)
	Rebuff.UpdateCooldown()
end

-- The swipe over the icon, the first of:
--   1. a stone or an oil being applied (its cast);
--   2. waiting for the meal or the drink, whichever it is: from its start until
--      Well Fed comes;
--   3. the item's cooldown (elixirs share one), the global one too (a
--      scroll right after another).
-- Pressing does nothing useful until it ends. At once on the game's events,
-- the rest of the button a moment later.
function Rebuff.UpdateCooldown()
	local b = Rebuff.button
	if not (b and b.cooldown) or ns.InCombat() then return end -- hidden in a fight, drawn again after it
	local start, duration = CastTimes()
	local casting = start ~= nil
	if not start and b.shownEating then
		local since = ns.Tracker.snapshot.eatingSince
		if Unfed(since) and GetTime() < since + WELL_FED_DELAY then start, duration = since, WELL_FED_DELAY end
	end
	if not start then start, duration = ItemCooldown(b.shownId) end
	-- the tracker's outlined icon: the same, of the casts only the stone's being
	-- applied
	ns.TrackerUI.SetRecharge((not casting or b.shownCasting) and start or 0, duration)
	if start > 0 and duration > 0 then b.cooldown:SetCooldown(start, duration)
	elseif b.cooldown.Clear then b.cooldown:Clear() end
end


-- Its key: the command bound (Settings, the game's Key Bindings window), the
-- key's name as the game writes it, or nil.
Rebuff.COMMAND = "CLICK ShConsumsRebuffButton:LeftButton"
function Rebuff.KeyText(key)
	if not key then return nil end
	return (GetBindingText and GetBindingText(key, "KEY_")) or key
end
function Rebuff.Key()
	return Rebuff.KeyText(GetBindingKey and GetBindingKey(Rebuff.COMMAND))
end
-- A failure in the chat, with a link to the key's line in Settings.
function Rebuff.NoKey(text)
	ns.Print(text .. " " .. ns.Link.Settings(L["Bind a key"], "rebuff", "bindKey"))
end
-- Key only (ns.ShowNext "tracker") without a key: the button back, said in
-- the chat. Not while /prep hide holds it (showNextBefore): that hides all.
function Rebuff.CheckKey()
	if ns.ShowNext() ~= "tracker" or ns.char.showNextBefore or Rebuff.Key() then return end
	ns.SetShowNext("both")
	Rebuff.NoKey(L["no rebuff key on this character: the rebuff button is shown again."])
end

function Rebuff.OnLogin()
	_G.BINDING_HEADER_SHCONSUMS = ns.DISPLAY_NAME
	_G["BINDING_NAME_" .. Rebuff.COMMAND] = L["Rebuff (next consumable)"]
	_G.BINDING_NAME_SHCONSUMS_LIGHT = L["Toggle light mode"]
	Rebuff.Create()
	Rebuff.CheckKey() -- never bound on this character, or unbound since
	ns.On("UPDATE_BINDINGS", Rebuff.CheckKey)
	Rebuff.Refresh()
	local soon = ns.Debounce(0.2, Rebuff.Refresh, "rebuff button")
	local function refresh() if not ns.InCombat() then soon() end end
	-- the lock first, at once: a short meal's aura must not be missed
	ns.Tracker.Listen(function() Rebuff.MealLocked() end)
	ns.Tracker.Listen(refresh)
	ns.Presets.Listen(refresh)
	ns.Stock.Listen(refresh)
	ns.On("PLAYER_REGEN_ENABLED", soon)
	-- told just before it counts as one: the drag stopped, the bubble closed
	ns.On("PLAYER_REGEN_DISABLED", function()
		Rebuff.CancelDrag()
		if Rebuff.tipShown and ns.Tips then ns.Tips.Hide(); Rebuff.tipShown = nil end
	end)
	-- the tracker may have grown in combat (a buff due): its place again;
	-- first hidden if nothing is due anymore, never seen elsewhere
	ns.On("PLAYER_REGEN_ENABLED", function()
		Rebuff.mealLock, Rebuff.handLocks, Rebuff.applying = nil, {}, nil
		Rebuff.UpdateVisibility()
		Rebuff.Place()
	end)
	ns.On("BAG_UPDATE_COOLDOWN", function() Rebuff.UpdateCooldown(); refresh() end)
	for _, event in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED",
		"UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_DELAYED" }) do
		ns.OnPlayer(event, Rebuff.UpdateCooldown)
	end
	-- a stone being applied: its hand, and the button during its cast
	for _, event in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_SUCCEEDED",
		"UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED" }) do
		ns.OnPlayer(event, function(_, _, _, spellID)
			local mine = Rebuff.applying ~= nil
			if mine then OnHandCast(event, spellID) end
			if mine or Rebuff.button.shownCasting or (event == "UNIT_SPELLCAST_START" and not ns.InCombat() and PresetEnchant(spellID)) then refresh() end
		end)
	end
	-- the meal pressed did not happen: the game refused its use (nothing left
	-- the bags), the character moved, or a fight came in between
	ns.OnPlayer("UNIT_SPELLCAST_FAILED", function(_, _, _, spellID)
		local lock = Rebuff.mealLock
		if not lock or ns.InCombat() then return end
		spellID = tonumber(ns.Public(spellID))
		if spellID and spellID == ns.Tracker.ItemUseSpell(lock.id) and ns.Stock.Bags(lock.id) >= lock.bags then
			Rebuff.mealLock = nil
			refresh()
		end
	end)
	ns.On("PLAYER_STARTED_MOVING", function() if not ns.InCombat() then Rebuff.mealLock = nil end end)
	ns.On("PLAYER_STARTED_MOVING", refresh)
	ns.On("PLAYER_STOPPED_MOVING", refresh)
	-- the game refused the scroll just pressed: a stronger buff is on; skip
	-- it for 10 minutes
	ns.On("UI_ERROR_MESSAGE", function(_, _, message)
		local bounced = SPELL_FAILED_AURA_BOUNCED or "A more powerful spell is already active"
		if message == bounced and Rebuff.lastId and GetTime() - (Rebuff.lastAt or 0) < 2 then
			ns.Tracker.blocked[Rebuff.lastId] = GetTime() + 600
			ns.Tracker.Changed()
		end
	end)
	local tracker = ns.TrackerUI and ns.TrackerUI.frame
	if tracker then
		-- under the tracker: follow it (placed once it is laid out)
		tracker:HookScript("OnShow", function() C_Timer.After(0.05, function() Rebuff.Place(); Rebuff.Refresh() end) end)
		tracker:HookScript("OnHide", function() Rebuff.UpdateVisibility() end)
	end
	if hooksecurefunc and StaticPopup_Show then
		hooksecurefunc("StaticPopup_Show", function() refresh() end)
	end
end
ns.RegisterModule(Rebuff)
