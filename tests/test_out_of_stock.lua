-- The tracker, not preparing: a consumable whose buff is missing with none left
-- in the bags keeps its line at its place, paler, a red x0; the counts in the
-- bags are hidden during a fight.
local MONGOOSE, STEW, RUM, DENSE, POTION = 13452, 250068, 21151, 12643, 13444

function SETUP()
	for _, id in ipairs({ MONGOOSE, STEW, POTION }) do WOW.state.bags[id] = 5 end
end

function RUN()
	login()
	ShConsums.Look().hideInCombat = false -- the tracker kept in fights
	local ns = ShConsums
	local T, P = ns.TrackerUI, ns.Presets
	local look = ns.Look()
	look.onlyDue = false
	ns.settings.placement = "float"; T.Place()
	local p = P.New("Raid")
	for _, id in ipairs({ MONGOOSE, STEW, RUM, DENSE, POTION }) do P.AddItem(p, id).want = 10 end
	P.Force(p.id)
	WOW.Advance(1)
	local function Line(id)
		for _, row in ipairs(T.rows) do if row:IsShown() and row.data and row.data.id == id then return row end end
	end
	-- the ids drawn, in order
	local function Ids()
		local ids = {}
		for _, row in ipairs(T.rows) do if row:IsShown() and row.data then ids[#ids + 1] = row.data.id end end
		return table.concat(ids, " ")
	end
	local ALL = table.concat({ MONGOOSE, STEW, RUM, DENSE, POTION }, " ")
	local RED0 = "|cffff4040x0|r"
	local function Tip(row)
		local lines, AddLine = {}, GameTooltip.AddLine
		GameTooltip.AddLine = function(_, text) lines[#lines + 1] = text end
		row.scripts.OnEnter(row)
		GameTooltip.AddLine = AddLine
		return table.concat(lines, "/")
	end
	local function Combat(on)
		WOW.state.combat = on
		WOW.Fire(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
	end

	-- the rum and the weightstone, not in the bags: their lines at their place
	T.Refresh()
	eq(Ids(), ALL, "the preset's order, nothing grouped")
	local row = Line(RUM)
	check(row.icon.desaturated and row.icon.alpha == 0.35 and row.name.text:find("808080"), "greyed, paler: " .. row.name.text)
	eq(row.right.text, RED0, "a red x0")
	eq(Line(MONGOOSE).icon.alpha, 0.6, "missing with some left: less pale")

	-- its tooltip: what is left elsewhere
	ns.char.bank[RUM], ns.char.bankSeen = 3, 1
	ns.char.mail = { [RUM] = 2 }
	ns.db.chars["Mule-" .. GetRealmName()] = { name = "Mule", realm = GetRealmName(), bags = { [RUM] = 4 }, bank = {}, mail = {} }
	check(Tip(row):find("In bags: 0 (keep 10), 3 bank, 2 mail, 4 Mule", 1, true), "where the rum is: " .. Tip(row))
	p.items[3].want = 0; T.Refresh()
	check(Tip(Line(RUM)):find("3 bank, 2 mail, 4 Mule", 1, true), "without a count to keep too: " .. Tip(Line(RUM)))
	p.items[3].want = 10; T.Refresh()

	-- another enchant on the weapon, no stone left: x0 too, its reason in a fight
	local Rows = ns.Tracker.Rows
	ns.Tracker.Rows = function(...)
		local rows = Rows(...)
		for _, d in ipairs(rows) do if d.id == DENSE then d.state = "other" end end
		return rows
	end
	T.Refresh()
	eq(Line(DENSE).right.text, RED0, "another enchant on, none left: x0")
	Combat(true)
	check(Line(DENSE).right.text:find("other"), "in a fight: no count, the reason")
	ns.Tracker.Rows = Rows
	Combat(false)

	-- the rebuff button skips them
	for _, step in ipairs(ns.Rebuff.Plan(p)) do check(step.row.id ~= RUM and step.row.id ~= DENSE, "not offered") end
	check(ns.Rebuff.Next() and ns.Rebuff.Next().id ~= RUM, "the next one is in the bags")

	-- a buff still on with none left: its line and its time
	local aura = ns.Catalog.Get(RUM).b
	WOW.state.auras[aura] = { expirationTime = WOW.now + 800, duration = 900 }
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	check(Line(RUM).right.text:find("13") and Line(RUM).icon.alpha == 1, "on: its time, in color: " .. Line(RUM).right.text)
	WOW.state.auras[aura] = nil
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	eq(Line(RUM).right.text, RED0, "off again: x0")

	-- a fight: the counts hidden, once and in the redraws
	check(Line(MONGOOSE).right.text:find("x5") and Line(POTION).right.text:find("5/10"), "counts before the fight")
	Combat(true)
	eq(Line(MONGOOSE).right.text, "", "the count goes")
	eq(Line(POTION).right.text, "", "the carried one's too")
	eq(Line(RUM).right.text, "", "the x0 too")
	-- the last one used in the fight
	WOW.state.bags[MONGOOSE] = 0
	T.Refresh()
	eq(Ids(), ALL, "used up in the fight: the same lines")
	eq(Line(MONGOOSE).right.text, "", "no count in a redraw either")
	Combat(false)
	check(Ids() == ALL and Line(MONGOOSE).right.text == RED0, "after it: the same lines, x0")
	check(Line(STEW).right.text:find("x5") and Line(POTION).right.text:find("5/10"), "the counts back")

	-- beside the character sheet, opened during the fight
	ns.settings.placement = "sheet"; T.Place()
	CharacterFrame:Hide()
	WOW.state.bags[RUM] = 1
	Combat(true)
	CharacterFrame:Show(); T.Refresh()
	check(Ids() == ALL and Line(DENSE).right.text == "", "the sheet opened in the fight: every line, no count")
	Combat(false)
	check(Line(RUM).right.text:find("x1") and Line(DENSE).right.text == RED0, "the sheet open at its end: redrawn")
	ns.settings.placement = "float"; T.Place()

	-- compact: each its icon, paler, a red 0 in its corner
	look.compact = true; T.ApplyLook()
	row = Line(DENSE)
	check(row and Line(MONGOOSE), "compact: an icon each")
	check(row.icon.desaturated and row.icon.alpha == 0.35 and row.stock.text == "|cffff40400|r", "paler, a red 0: " .. row.stock.text)
	ns.char.bank[MONGOOSE] = 3
	local tip = Tip(Line(MONGOOSE)) -- used up, some elsewhere
	check(tip:find("In bags: 0 (keep 10), 3 bank", 1, true), "its tooltip: where it is: " .. tip)
	ns.char.bank[MONGOOSE] = nil
	look.compact = false; T.ApplyLook()

	-- preparing: every line, with its count, in a fight too
	P.SetPreparing(p.id); T.Refresh()
	eq(Ids(), ALL, "preparing: the whole list")
	check(Line(DENSE).icon.alpha == 1 and Line(DENSE).right.text:find("0/10"), "in color, with its count")
	Combat(true)
	T.Refresh()
	check(Line(DENSE).right.text:find("0/10"), "preparing: the counts stay")
	Combat(false)
	P.SetPreparing(nil); T.Refresh()
	check(Ids() == ALL and Line(DENSE).right.text == RED0, "stopped: x0 again")

	for _, id in ipairs({ MONGOOSE, RUM, DENSE }) do WOW.state.bags[id] = 5 end
	T.Refresh()
	check(Ids() == ALL and Line(DENSE).icon.alpha == 0.6 and Line(DENSE).right.text:find("x5"), "back in the bags: as the others")

	-- Only show missing buffs: one with none left does not keep the tracker
	look.onlyDue = true
	local function Buff(id, on)
		WOW.state.auras[ns.Catalog.Get(id).b] = on and { expirationTime = WOW.now + 3000, duration = 3600 } or nil
		WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	end
	local function Bags(id, n) WOW.state.bags[id] = n; WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Advance(1) end
	P.RemoveItem(p, #p.items); P.RemoveItem(p, #p.items) -- the potion, the weightstone
	P.Changed(); WOW.Advance(1)
	WOW.state.auras = {}
	Bags(RUM, 0)
	Buff(MONGOOSE, true); Buff(STEW, true)
	check(not T.frame:IsShown(), "the rum out of stock, the rest up: hidden")
	Buff(STEW, false)
	check(T.frame:IsShown() and Line(STEW) and Line(RUM).right.text == RED0, "the stew missing: shown, the rum still told")
	Buff(STEW, true)
	check(not T.frame:IsShown(), "the stew eaten: hidden again")
	Bags(RUM, 2)
	check(T.frame:IsShown() and Line(RUM).right.text:find("x2"), "rum in the bags: shown")
	-- the last one used up in a fight: not hidden before its end
	Combat(true)
	WOW.state.bags[RUM] = 0
	T.Refresh()
	check(T.frame:IsShown() and Line(RUM), "used up in the fight: still there")
	Combat(false); WOW.Advance(1)
	check(not T.frame:IsShown(), "after it: hidden")
	look.onlyDue = false; T.Refresh()
	check(T.frame:IsShown() and Line(RUM), "every line asked for: shown")
end
