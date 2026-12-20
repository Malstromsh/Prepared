-- The tracker, not preparing: the consumables whose buff is missing with none
-- left in the bags are one line at the bottom, decided out of combat only;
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
	local double, AddDoubleLine = {}, GameTooltip.AddDoubleLine
	GameTooltip.AddDoubleLine = function(_, left, right) double[#double + 1] = left .. "=" .. right end
	row.scripts.OnEnter(row)
	GameTooltip.AddDoubleLine = AddDoubleLine
	eq(#double, 2, "a line for each")
	eq(double[1], ns.Widgets.IconName(RUM) .. "=3 bank, 2 mail, 4 Mule", "where the rum is")
	eq(double[2], ns.Widgets.IconName(DENSE) .. "=none elsewhere", "no weightstone anywhere")
	local many, said, line = {}, nil, GameTooltip.AddLine
	for i = 1, 14 do many[i] = RUM end
	double = {}
	GameTooltip.AddDoubleLine = function(_, left) double[#double + 1] = left end
	GameTooltip.AddLine = function(_, text) said = text end
	ns.TrackerUI.OutTooltip(row, { ids = many })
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

	-- compact: each its icon, paler, a red 0 in its corner
	look.compact = true; T.ApplyLook()
	row = Line(DENSE)
	check(not Out() and row and Line(MONGOOSE), "compact: an icon each")
	check(row.icon.desaturated and row.icon.alpha == 0.35 and row.stock.text == "|cffff40400|r", "paler, a red 0: " .. row.stock.text)
	local lines = {}
	GameTooltip.AddLine = function(_, text) lines[#lines + 1] = text end
	local rum = Line(MONGOOSE) -- used up, some elsewhere
	ns.char.bank[MONGOOSE] = 3
	rum.scripts.OnEnter(rum)
	GameTooltip.AddLine = line
	check(table.concat(lines, "/"):find("In bags: 0 (keep 10), 3 bank", 1, true), "its tooltip: where it is: " .. table.concat(lines, "/"))
	ns.char.bank[MONGOOSE] = nil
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

	-- the preset set to always, in a capital city: each its own line, there
	-- only; an automatic one stays grouped there
	WOW.maps[1453] = { "Stormwind City", 3, 1415 }
	WOW.GoTo(1453)
	check(not Out() and Line(MONGOOSE) and Line(DENSE).right.text:find("x0"), "always, in a capital: every line")
	P.Force(nil); WOW.Advance(1)
	check(P.Active() == p and Out() and not Line(DENSE), "automatic, in a capital: grouped")
	P.Force(p.id); WOW.Advance(1)
	check(not Out(), "always again: every line")
	WOW.GoTo(1427)
	check(Out() and not Line(DENSE), "out of the capital: grouped")

	-- everything in the bags: no such line
	for _, id in ipairs({ MONGOOSE, RUM, DENSE }) do WOW.state.bags[id] = 5 end
	T.Refresh()
	check(not Out() and Line(DENSE), "nothing out of stock: no line")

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
	look.onlyDue = false; T.Refresh()
	check(T.frame:IsShown() and Out(), "every line asked for: shown")
end
