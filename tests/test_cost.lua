-- What a preset costs: a full buff, a death (the flask and the weapon stay),
-- an hour (each buff as often as it runs out).
local TITANS, MONGOOSE, STEW, SCROLL, STONE = 13510, 13452, 250068, 10310, 12404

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
end
