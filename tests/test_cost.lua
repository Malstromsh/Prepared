-- What a preset costs: a full buff, a death (the flask and the weapon stay),
-- an hour (each buff as often as it runs out).
local TITANS, MONGOOSE, STEW, SCROLL, STONE = 13510, 13452, 250068, 10310, 12404
local SUPREME = 13512

function SETUP()
	for _, id in ipairs({ TITANS, MONGOOSE, STEW, SCROLL, STONE }) do WOW.state.bags[id] = 5 end
end

function RUN()
	login()
	local ns = ShConsums
	local p = ns.Presets.New("Raid")
	for _, id in ipairs({ TITANS, MONGOOSE, STEW, SCROLL, STONE }) do ns.Presets.AddItem(p, id) end
	ns.Presets.Changed()
	WOW.Advance(1)
	check(ns.Catalog.Get(STONE) and ns.Auction.COST_KINDS[ns.Catalog.Get(STONE).k], "the stone is a weapon buff")
	-- a flask added: two (4 hours, a raid night), not a stack
	eq(p.items[1].want, 2, "two flasks by default")
	check(not p.items[1].stackPending, "a set count: no stack to wait for")

	-- no price known
	local cost = ns.Auction.PresetCost(p)
	eq(#cost.lines, 0, "no price: no line")
	eq(#cost.unknown, 5, "five without a price")
	check(ns.ConfigUI.CostText(p):find("unknown"), "text: prices unknown")

	-- prices noted (vendor): flask 10g, elixir 1g, food 50s, scroll 30s, stone 20s
	ns.db.vendorPrices = { [TITANS] = 100000, [MONGOOSE] = 10000, [STEW] = 5000, [SCROLL] = 3000, [STONE] = 2000 }
	cost = ns.Auction.PresetCost(p)
	eq(cost.buff, 120000, "full buff 12g")
	eq(cost.death, 18000, "a death: elixir, food, scroll (1g 80s)")
	-- an hour: flask 10g / 2h, elixir 1g / 1h, food 50s / 15 min, scroll 30s / 30 min, stone 20s / 30 min
	eq(math.floor(cost.hour + 0.5), 50000 + 10000 + 20000 + 6000 + 4000, "an hour: 9g")
	local text = ns.ConfigUI.CostText(p)
	check(text:find("Buff") and text:find("Death") and text:find("Hour"), "text: " .. text)
	check(not text:find("%+"), "every price known: no +")
	-- rounded without hiding what matters
	local short = ns.Auction.ShortMoney(16000)
	check(short:find("^1|T") and short:find("60|T"), "1g 60s stays 1g 60s: " .. short)
	check(not ns.Auction.ShortMoney(16049):find("Copper"), "no copper")
	check(not ns.Auction.ShortMoney(1234567):find("Silver"), "whole gold from 100 gold")

	-- the buff's real length when it is up (a 30-minute elixir)
	WOW.state.auras[ns.Catalog.Get(MONGOOSE).b] = { expirationTime = WOW.now + 1800, duration = 1800 }
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	cost = ns.Auction.PresetCost(p)
	eq(math.floor(cost.hour + 0.5), 100000, "the elixir up for 30 min: twice an hour")

	-- one price missing: counted apart, a + on the text
	ns.db.vendorPrices[SCROLL] = nil
	cost = ns.Auction.PresetCost(p)
	eq(#cost.unknown, 1, "the scroll without a price")
	check(not ns.ConfigUI.CostText(p):find("%+"), "no + when a price is missing (its tooltip lists them)")
	-- its tooltip: the dearest first, whatever the preset's order
	local names = {}
	local add = GameTooltip.AddDoubleLine
	GameTooltip.AddDoubleLine = function(_, l) names[#names + 1] = l end
	ns.ConfigUI.selected = p.id
	ns.ConfigUI.CostTooltip(WOW.Stub)
	GameTooltip.AddDoubleLine = add
	local order = table.concat(names, "|")
	local flask, stew = order:find(ns.Catalog.Name(TITANS), 1, true), order:find(ns.Catalog.Name(STEW), 1, true)
	check(flask and stew and flask < stew, "the flask (10g) before the stew (50s): " .. order)
	check(order:find(ns.Widgets.IconName(TITANS), 1, true) and ns.Widgets.IconName(TITANS):find("^|T.+|t "), "each with its icon")
	check(not order:find(" min)", 1, true), "no source nor length after the name")

	-- a disabled item is not counted
	p.items[1].off = true
	cost = ns.Auction.PresetCost(p)
	eq(cost.buff, 17000, "the flask off: elixir, food and stone (1g 70s)")
	-- a quest's hand-in (R.O.I.D.S., not sold): what its parts cost, an hour
	local bl = ns.Presets.New("Blasted Lands")
	ns.Presets.AddItem(bl, 8410)
	ns.db.vendorPrices[8391], ns.db.vendorPrices[8392], ns.db.vendorPrices[8393] = 100, 200, 300
	local blCost = ns.Auction.PresetCost(bl)
	eq(#blCost.lines, 1, "R.O.I.D.S. counted")
	eq(blCost.lines[1].price, 3 * 100 + 2 * 200 + 300, "3 jowls, 2 lungs, a pincer")
	eq(blCost.lines[1].source, "handin", "from its parts")
	eq(blCost.lines[1].length, 3600, "an hour")

	-- light mode: those marked Light alone, as the rebuff button
	WOW.state.auras = {}; WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	local P = ns.Presets
	local TEAL = "|cff" .. P.LIGHT_COLOR
	ns.db.vendorPrices = { [TITANS] = 100000, [SUPREME] = 70000, [MONGOOSE] = 10000, [STEW] = 5000 }
	p = P.New("Light")
	for _, id in ipairs({ TITANS, SUPREME, MONGOOSE, STEW }) do P.AddItem(p, id) end
	p.items[2].light, p.items[3].light = true, true
	P.Force(p.id); P.Changed(); WOW.Advance(1)
	local function Costs(of)
		local c = ns.Auction.PresetCost(of or p)
		return c.buff .. " " .. c.death .. " " .. c.hour
	end
	local function Title() ns.ConfigUI.CostTooltip(WOW.Stub); return GameTooltip.text end
	ns.ConfigUI.Show(); ns.ConfigUI.selected = p.id; ns.ConfigUI.Refresh()
	local f = ShConsumsConfig
	local normal, normalText = Costs(), f.cost.text.text
	eq(normal, "115000 15000 80000", "normal: the first flask, the elixir, the food")
	check(not normalText:find(TEAL, 1, true) and not Title():find(TEAL, 1, true), "normal: no teal")
	ns.settings.placement = "float"; ns.TrackerUI.Place(); ns.TrackerUI.Refresh()
	if not ns.OrderUI.Shown() then ns.OrderUI.Toggle() end
	WOW.Advance(1)
	local broker = LibStub("LibDataBroker-1.1").objects.ShConsums
	for _, way in ipairs({
		{ "the tracker", function() ns.TrackerUI.frame.lightBtn:Click() end },
		{ "the order preview", function() ns.OrderUI.drawer.lightBtn:Click() end },
		{ "the minimap menu", function() broker.OnClick(nil, "RightButton"); WOW.MenuClick("Light mode") end },
		{ "the key", function() P.ToggleLight() end },
	}) do
		way[2](); WOW.Advance(1)
		eq(Costs(), "80000 10000 45000", way[1] .. ": the flask and the elixir marked Light")
		local _, teal = f.cost.text.text:gsub(TEAL, "")
		check(f.cost.text.text ~= normalText and teal == 3, way[1] .. ": the open footer at once, its three amounts in teal")
		check(Title():find(TEAL, 1, true), way[1] .. ": the tooltip's title too")
		way[2](); WOW.Advance(1)
		check(Costs() == normal and f.cost.text.text == normalText, way[1] .. ": back to normal")
	end
	-- the preset edited, not the active one
	local other = P.New("Other", p)
	P.ToggleLight(p); WOW.Advance(1)
	eq(Costs(other), normal, "another preset: its own mode")
	ns.ConfigUI.selected = other.id; ns.ConfigUI.Refresh()
	check(not f.cost.text.text:find(TEAL, 1, true), "edited: no teal")
	P.ToggleLight(other); P.ToggleLight(p); WOW.Advance(1)
	check(f.cost.text.text:find(TEAL, 1, true), "its mode on, the active one's off: teal")

	-- the tooltip whole: the title, then the list (the totals are in the footer)
	local m, Icon = ns.Auction.Money, ns.Widgets.IconName
	P.ToggleLight(other); P.Force(other.id); WOW.Advance(1)
	local lines, owner = {}, nil
	local line, double, set, setOwner = GameTooltip.AddLine, GameTooltip.AddDoubleLine, GameTooltip.SetText, GameTooltip.SetOwner
	GameTooltip.SetOwner = function(_, o) owner, lines = o, {} end
	GameTooltip.IsOwned = function(_, o) return owner == o end
	GameTooltip.AddLine = function(_, text) lines[#lines + 1] = tostring(text) end
	GameTooltip.SetText = GameTooltip.AddLine
	GameTooltip.AddDoubleLine = function(_, l, r) lines[#lines + 1] = l .. " = " .. r end
	local function Expect(want, what) eq(table.concat(lines, "\n"), table.concat(want, "\n"), what) end
	local whole = { "What this preset costs", "At buying price",
		Icon(TITANS) .. " = " .. m(100000), Icon(MONGOOSE) .. " = " .. m(10000), Icon(STEW) .. " = " .. m(5000) }
	f.cost.scripts.OnEnter(f.cost)
	Expect(whole, "one tooltip for the three")
	-- the mouse already on it, the mode switched by the key
	P.ToggleLight(); WOW.Advance(1)
	Expect({ TEAL .. "What this preset costs|r", "At buying price",
		Icon(SUPREME) .. " = " .. m(70000), Icon(MONGOOSE) .. " = " .. m(10000) }, "the key: the open tooltip in light mode")
	P.ToggleLight(); WOW.Advance(1)
	Expect(whole, "and back")
	f.cost.scripts.OnLeave(f.cost)
	lines = {}
	P.ToggleLight(); WOW.Advance(1); P.ToggleLight(); WOW.Advance(1)
	eq(#lines, 0, "the mouse gone: not opened again")
	-- a long list: 7 lines, the last one for the rest
	local real, many = ns.Auction.PresetCost, {}
	ns.Auction.PresetCost = function() return { buff = 1, death = 1, hour = 1, lines = many, unknown = {}, untradable = {} } end
	for i = 1, 7 do many[i] = { id = MONGOOSE, n = 1, price = i * 100 } end
	ns.ConfigUI.CostTooltip(f.cost)
	check(#lines == 2 + 7 and not lines[#lines]:find("more"), "7: all of them")
	many[8] = { id = MONGOOSE, n = 1, price = 800 }
	ns.ConfigUI.CostTooltip(f.cost)
	check(#lines == 2 + 7 and lines[#lines] == "and 2 more (Shift: all) = " .. m(300), "8: the cheapest two as one, with their total")
	-- many without a price: some names, then how many
	local unknown = {}
	for i = 1, 6 do unknown[i] = MONGOOSE end
	ns.Auction.PresetCost = function() return { buff = 0, death = 0, hour = 0, lines = {}, unknown = unknown, untradable = {} } end
	ns.ConfigUI.CostTooltip(f.cost)
	check(lines[2]:find("and 2 more (Shift: all)", 1, true), "six without a price: four named")
	ns.Auction.PresetCost = real
	GameTooltip.AddLine, GameTooltip.AddDoubleLine, GameTooltip.SetText = line, double, set
	GameTooltip.SetOwner, GameTooltip.IsOwned = setOwner, nil
end
