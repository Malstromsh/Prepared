-- The tracker, not preparing: the consumables whose buff is missing with none
-- left in the bags are one line at the bottom (compact: one icon), decided out of combat only;
-- the counts in the bags are hidden during a fight.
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
	local function Out()
		local last
		for i, row in ipairs(T.rows) do
			if row:IsShown() then last = row end
			if row:IsShown() and row.data and row.data.out then return row, i end
		end
		return nil, last
	end
	local function Combat(on)
		WOW.state.combat = on
		WOW.Fire(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
	end

	-- grouped: the rum and the weightstone, not in the bags
	T.Refresh()
	check(Line(MONGOOSE) and Line(STEW) and Line(POTION), "those in the bags keep their line")
	check(not Line(RUM) and not Line(DENSE), "those out of stock have none")
	local row, index = Out()
	check(row and row.name.text:find("2 out of stock") and row.name.text:find("808080"), "one greyed line: " .. tostring(row and row.name.text))
	check(not (T.rows[index + 1] and T.rows[index + 1]:IsShown()), "the last one")
	local rect = ns.Rebuff.ScreenRect
	ns.Rebuff.ScreenRect = function() return 0, 0, 10, 10 end
	ns.RowClicks.Update()
	local over = ns.RowClicks.buttons[index]
	check(ns.RowClicks.buttons[2]:IsShown() and not (over and over:IsShown()), "no use button over it")
	ns.Rebuff.ScreenRect = rect

	-- its tooltip: each one with what is left elsewhere
	ns.char.bank[RUM], ns.char.bankSeen = 3, 1
	ns.char.mail = { [RUM] = 2 }
	ns.db.chars["Mule-" .. GetRealmName()] = { name = "Mule", realm = GetRealmName(), bags = { [RUM] = 4 }, bank = {}, mail = {} }
	local AddDoubleLine = GameTooltip.AddDoubleLine
	local function Double(over)
		local lines = {}
		GameTooltip.AddDoubleLine = function(_, left, right) lines[#lines + 1] = left .. "=" .. right end
		over.scripts.OnEnter(over)
		GameTooltip.AddDoubleLine = AddDoubleLine
		return lines
	end
	local double = Double(row)
	eq(#double, 2, "a line for each")
	eq(double[1], ns.Widgets.IconName(RUM) .. "=3 bank, 2 mail, 4 Mule", "where the rum is")
	eq(double[2], ns.Widgets.IconName(DENSE) .. "=none elsewhere", "no weightstone anywhere")
	-- no count to keep; another enchant on the weapon: both told
	p.items[3].want = 0
	local Rows = ns.Tracker.Rows
	ns.Tracker.Rows = function(...)
		local rows = Rows(...)
		for _, d in ipairs(rows) do if d.id == DENSE then d.state = "other" end end
		return rows
	end
	T.Refresh()
	local told = Double(Out())
	eq(told[1], ns.Widgets.IconName(RUM) .. "=3 bank, 2 mail, 4 Mule", "without a count to keep too")
	eq(told[2], ns.Widgets.IconName(DENSE) .. " |cffff9933(other enchant)|r=none elsewhere", "another enchant on the weapon")
	ns.Tracker.Rows = Rows
	p.items[3].want = 10; T.Refresh()
	local many, said, line = {}, nil, GameTooltip.AddLine
	for i = 1, 14 do many[i] = RUM end
	double = {}
	GameTooltip.AddDoubleLine = function(_, left) double[#double + 1] = left end
	GameTooltip.AddLine = function(_, text) said = text end
	ns.TrackerUI.OutTooltip(row, { ids = many, other = {} })
	GameTooltip.AddDoubleLine, GameTooltip.AddLine = AddDoubleLine, line
	check(#double == 9 and said == "and 5 more (Shift: all)", "many: ten lines")

	-- the rebuff button skips them
	for _, step in ipairs(ns.Rebuff.Plan(p)) do check(step.row.id ~= RUM and step.row.id ~= DENSE, "not offered") end
	check(ns.Rebuff.Next() and ns.Rebuff.Next().id ~= RUM, "the next one is in the bags")

	-- a buff still on with none left: its line and its time
	local aura = ns.Catalog.Get(RUM).b
	WOW.state.auras[aura] = { expirationTime = WOW.now + 800, duration = 900 }
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	check(Line(RUM) and Out().name.text:find("1 out of stock"), "on: its own line")
	WOW.state.auras[aura] = nil
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	check(not Line(RUM), "off again: grouped")

	-- a fight: the counts hidden, once and in the redraws
	check(Line(MONGOOSE).right.text:find("x5") and Line(POTION).right.text:find("5/10"), "counts before the fight")
	Combat(true)
	eq(Line(MONGOOSE).right.text, "", "the count goes")
	eq(Line(POTION).right.text, "", "the carried one's too")
	-- the last one used in the fight: its line stays until the end of it
	WOW.state.bags[MONGOOSE] = 0
	T.Refresh()
	check(Line(MONGOOSE) and Out().name.text:find("2 out of stock"), "used up in the fight: the same lines")
	eq(Line(MONGOOSE).right.text, "", "no count in a redraw either")
	Combat(false)
	check(not Line(MONGOOSE) and Out().name.text:find("3 out of stock"), "after it: grouped")
	check(Line(STEW).right.text:find("x5") and Line(POTION).right.text:find("5/10"), "the counts back")

	-- beside the character sheet, closed when the fight begins: nothing
	-- grouped from before
	ns.settings.placement = "sheet"; T.Place()
	CharacterFrame:Hide()
	WOW.state.bags[RUM] = 1
	Combat(true)
	CharacterFrame:Show(); T.Refresh()
	check(Line(RUM) and not Out(), "the sheet opened in the fight: every line")
	Combat(false)
	check(Line(RUM).right.text:find("x1") and Out().name.text:find("2 out of stock"), "the sheet open at its end: redrawn")
	ns.settings.placement = "float"; T.Place()

	-- compact: one icon for them, a bag with their number, after the others
	look.compact = true; T.ApplyLook()
	row, index = Out()
	check(row and not Line(DENSE) and not Line(MONGOOSE) and Line(STEW), "compact: one icon for those out of stock")
	check(row.time.text:find("2") and row.stock.text == "" and row.icon.desaturated, "their number on it: " .. row.time.text)
	check(not (T.rows[index + 1] and T.rows[index + 1]:IsShown()), "the last icon")
	ns.char.bank[MONGOOSE] = 3
	eq(Double(row)[1], ns.Widgets.IconName(MONGOOSE) .. "=3 bank", "its tooltip: where they are")
	ns.char.bank[MONGOOSE] = nil
	ns.Rebuff.ScreenRect = function() return 0, 0, 10, 10 end
	ns.RowClicks.Update()
	over = ns.RowClicks.buttons[index]
	check(not (over and over:IsShown()), "no use button over it")
	ns.Rebuff.ScreenRect = rect
	-- the last one used in a fight: its icon, paler, until the end of it
	Combat(true)
	WOW.state.bags[STEW] = 0
	T.Refresh()
	check(Line(STEW) and Line(STEW).icon.alpha == 0.35 and Out().time.text:find("2"), "used up in the fight: its icon")
	Combat(false)
	check(not Line(STEW) and Out().time.text:find("3"), "after it: with the others")
	WOW.state.bags[STEW] = 5
	look.compact = false; T.ApplyLook()

	-- preparing: every line, with its count, in a fight too
	P.SetPreparing(p.id); T.Refresh()
	check(Line(MONGOOSE) and Line(DENSE) and Line(RUM) and not Out(), "preparing: the whole list")
	Combat(true)
	T.Refresh()
	check(Line(DENSE).right.text:find("0/10") and not Out(), "preparing: the counts stay")
	Combat(false)
	P.SetPreparing(nil); T.Refresh()
	check(Out(), "stopped: grouped again")

	-- the preset set to always, in a capital city: grouped there too
	WOW.maps[1453] = { "Stormwind City", 3, 1415 }
	WOW.GoTo(1453)
	check(Out() and not Line(DENSE), "always, in a capital: grouped")
	WOW.GoTo(1427)

	-- everything in the bags: no such line
	for _, id in ipairs({ MONGOOSE, RUM, DENSE }) do WOW.state.bags[id] = 5 end
	T.Refresh()
	check(not Out() and Line(DENSE), "nothing out of stock: no line")

	-- Only show missing buffs, a preset in Auto: one with none left does not
	-- keep the tracker
	look.onlyDue = true
	local function Buff(id, on)
		WOW.state.auras[ns.Catalog.Get(id).b] = on and { expirationTime = WOW.now + 3000, duration = 3600 } or nil
		WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	end
	local function Bags(id, n) WOW.state.bags[id] = n; WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Advance(1) end
	P.RemoveItem(p, #p.items); P.RemoveItem(p, #p.items) -- the potion, the weightstone
	p.cond, p.auto = {}, true
	P.Force(nil); WOW.Advance(1)
	eq(select(2, P.Active()), "auto", "in Auto")
	WOW.state.auras = {}
	Bags(RUM, 0)
	Buff(MONGOOSE, true); Buff(STEW, true)
	check(not T.frame:IsShown(), "the rum out of stock, the rest up: hidden")
	Buff(STEW, false)
	check(T.frame:IsShown() and Line(STEW) and Out().name.text:find("1 out of stock"), "the stew missing: shown, the rum still told")
	Buff(STEW, true)
	check(not T.frame:IsShown(), "the stew eaten: hidden again")
	Bags(RUM, 2)
	check(T.frame:IsShown() and Line(RUM) and not Out(), "rum in the bags: shown")
	-- the last one used up in a fight: not hidden before its end
	Combat(true)
	WOW.state.bags[RUM] = 0
	T.Refresh()
	check(T.frame:IsShown() and Line(RUM), "used up in the fight: still there")
	Combat(false); WOW.Advance(1)
	check(not T.frame:IsShown(), "after it: hidden")

	-- forced to Always: the line of those out of stock keeps it, alone
	P.Force(p.id); WOW.Advance(1)
	eq(select(2, P.Active()), "forced", "forced")
	check(T.frame:IsShown() and Out() and Out().name.text:find("1 out of stock"), "always: shown for the rum")
	check(not Line(MONGOOSE) and not Line(STEW), "the active ones still hidden")
	look.compact = true; T.ApplyLook()
	local bag = Out()
	check(T.frame:IsShown() and bag and bag.time.text:find("1") and not Line(MONGOOSE) and not Line(STEW), "compact: the bag alone")
	look.compact = false; T.ApplyLook()
	-- a fight, not hidden in combat: the same
	Combat(true); T.Refresh()
	check(T.frame:IsShown() and Out(), "in a fight: still shown")
	Combat(false); WOW.Advance(1)
	-- hidden in combat: hidden there all the same
	look.hideInCombat = true
	Combat(true)
	check(not T.frame:IsShown(), "hidden in combat")
	Combat(false); WOW.Advance(1)
	look.hideInCombat = false
	check(T.frame:IsShown() and Out(), "after it: back")
	-- nothing out of stock and all up: nothing to show, hidden
	Bags(RUM, 2); Buff(RUM, true)
	check(not T.frame:IsShown(), "always, all up and in the bags: hidden")
	Buff(RUM, false)
	check(T.frame:IsShown() and Line(RUM), "the rum missing: shown")
	Bags(RUM, 0)
	look.onlyDue = false; T.Refresh()
	check(T.frame:IsShown() and Out(), "every line asked for: shown")
end
