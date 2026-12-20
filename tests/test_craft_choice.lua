-- Craft or buy, what the player does: buying or crafting a consumable (kept
-- for each one), making or buying each reagent that is made itself (kept for
-- it, in every recipe); the totals, the crafts, the searches follow. Where
-- the quantity starts.
local FREE_ACTION, OIL, FISH, KELP, EMPTY, LEADED = 5634, 6370, 6358, 3820, 3371, 3372
local SAPPER, CLOTH, POWDER, TRIGGER, MITHRIL, STONE, ORE = 10646, 4338, 10505, 10560, 3860, 7912, 3858
local MONGOOSE, TITANS, JUJU, ROIDS, KABOB = 13452, 13510, 12451, 8410, 1017

local ah, have = {}, {}

function SETUP()
	WOW.items[FREE_ACTION] = { name = "Free Action Potion", stack = 5 }
	WOW.items[SAPPER] = { name = "Goblin Sapper Charge", stack = 10 }
	WOW.items[TITANS] = { name = "Flask of the Titans", stack = 20 }
	WOW.items[JUJU] = { name = "Juju Power", stack = 20 }
	WOW.items[KABOB] = { name = "Seasoned Wolf Kabob", stack = 20 }
end

function RUN()
	login()
	local ns = ShConsums
	local A, C, P = ns.Auction, ns.CraftUI, ns.Presets
	local searched
	Auctionator = { API = { v1 = {
		GetAuctionPriceByItemID = function(_, id) return ah[id] end,
		GetVendorPriceByItemID = function() return nil end,
		MultiSearchAdvanced = function(_, terms) searched = terms end,
	} } }
	Syndicator = { API = { GetInventoryInfoByItemID = function(id)
		return { characters = { { character = "Brioche", bags = have[id] or 0, bank = 0, mail = 0 } }, warband = { 0 } }
	end } }
	C_Item.GetItemNameByID = function(id) return "Item " .. id end
	local function Searched(msg, want)
		local got = {}
		for _, t in ipairs(searched or {}) do got[tonumber(t.searchString:match("%d+"))] = t.quantity or 0 end
		for id, n in pairs(want) do eq(got[id], n, msg .. ", " .. id) end
		for id in pairs(got) do check(want[id], msg .. ": not " .. id) end
		searched = nil
	end
	ah = { [FREE_ACTION] = 1000, [OIL] = 300, [FISH] = 40, [KELP] = 100,
		[SAPPER] = 5000, [CLOTH] = 200, [POWDER] = 800, [TRIGGER] = 9000, [MITHRIL] = 1500, [STONE] = 100, [ORE] = 300 }

	---------------------------------------------------------------------------
	-- The reagents, made or bought: nothing owned, 20 of each
	---------------------------------------------------------------------------
	local function Ways(ways) ns.settings.reagentWays = ways end
	local function Plan(id, ways, price, crafts, msg)
		Ways(ways)
		local plan = C.Plan(id, 20)
		eq(plan.pocket, price, msg .. ": spent"); eq(plan.market, price, msg .. ": its price")
		eq(plan.each, price / 20, msg .. ": the price of one")
		eq(plan.allCrafts, crafts, msg .. ": crafts")
		return plan
	end
	local plan = Plan(FREE_ACTION, nil, 20 * 308, 60, "Free Action, the cheaper")
	eq(plan.reagents[1].way, "make", "the oil made"); eq(plan.reagents[2].way, nil, "no choice for the kelp")
	plan = Plan(FREE_ACTION, { [OIL] = "buy" }, 20 * 740, 20, "Free Action, oils bought")
	eq(plan.reagents[1].way, "buy", "the oil bought")
	Plan(FREE_ACTION, { [OIL] = "make" }, 20 * 308, 60, "Free Action, oils made")
	-- 80 powders (20 in the triggers), 20 triggers, 20 bars, 20 charges
	Plan(SAPPER, nil, 20 * 1500, 140, "Sapper, the cheaper")
	Plan(SAPPER, { [TRIGGER] = "buy" }, 20 * (200 + 3 * 200 + 9000), 80, "Sapper, triggers bought")
	Plan(SAPPER, { [POWDER] = "buy" }, 20 * (200 + 3 * 800 + 300 + 200 + 800), 60, "Sapper, powders bought, the triggers' too")
	Plan(SAPPER, { [POWDER] = "buy", [TRIGGER] = "buy" }, 20 * 11600, 20, "Sapper, both bought")
	-- made though dearer
	ah[OIL] = 10
	eq(C.Plan(FREE_ACTION, 20).allCrafts, 20, "cheap oils: bought")
	Plan(FREE_ACTION, { [OIL] = "make" }, 20 * 308, 60, "dearer, made all the same")
	ah[OIL] = 300

	-- with some of each: what is there is neither bought nor crafted again
	have = { [OIL] = 10, [FISH] = 20, [KELP] = 20 }
	Ways({ [OIL] = "buy" })
	plan = C.Plan(FREE_ACTION, 20)
	eq(plan.canMake, 5, "bought: the oils make 5, not the fish"); eq(plan.limit, OIL, "the oil runs out")
	eq(plan.pocket, 30 * 300 + 20 * 40, "30 oils to buy"); eq(plan.allCrafts, 20, "20 crafts")
	eq(plan.reagents[1].fromRaw, 0, "no oil made"); eq(plan.reagents[1].bought, 30, "30 bought")
	Ways(nil)
	plan = C.Plan(FREE_ACTION, 20)
	eq(plan.canMake, 10, "made: the fish too"); eq(plan.allCrafts, 50, "10 oils are there")
	eq(plan.pocket, 30 * 4 + 40 * 40 + 20 * 40, "40 fish to buy")
	have = { [CLOTH] = 100, [POWDER] = 100, [TRIGGER] = 3, [MITHRIL] = 4 }
	eq(C.Plan(SAPPER, 20).canMake, 7, "Sapper: 3 triggers, 4 more from the bars")
	Ways({ [TRIGGER] = "buy" })
	eq(C.Plan(SAPPER, 20).canMake, 3, "Sapper, triggers bought: 3")
	have = {}
	-- no price: unknown when bought, not when made
	ah[TRIGGER] = nil
	eq(C.Plan(SAPPER, 20).pocket, nil, "no price for the triggers: unknown")
	Ways(nil)
	eq(C.Plan(SAPPER, 20).pocket, 30000, "made: known")
	ah[TRIGGER] = 9000

	---------------------------------------------------------------------------
	-- The window: the hammer and the coin
	---------------------------------------------------------------------------
	C.Open(FREE_ACTION, 20)
	local f = C.frame
	for _, b in ipairs({ f.buyPrice, f.craftPrice }) do b.text.GetStringWidth = function() return 90 end end -- the coins as drawn
	local way = f.reagents[1].way
	check(way:IsShown() and way.way == "make" and way.icon.texture:find("Hammer"), "the oil: a hammer")
	check(not f.reagents[2].way:IsShown() and not f.reagents[3].way:IsShown(), "none for the kelp and the vial")
	check(f.craftPrice.text.text:find("60 crafts"), "60 crafts beside the price")
	check(f.reagents[1].note.text:find("40 to make from bought |T" .. (1000 + FISH) .. ":", 1, true), "the bought fish with its icon: " .. f.reagents[1].note.text)
	-- its tooltip: both prices, the crafts saved
	local function Tip(owner)
		local lines = {}
		local line, double = GameTooltip.AddLine, GameTooltip.AddDoubleLine
		GameTooltip.AddLine = function(_, l) lines[#lines + 1] = l end
		GameTooltip.AddDoubleLine = function(_, l, r) lines[#lines + 1] = l .. "=" .. r end
		owner.scripts.OnEnter(owner)
		GameTooltip.AddLine, GameTooltip.AddDoubleLine = line, double
		return table.concat(lines, "\n")
	end
	local tip = Tip(way)
	check(tip:find(A.Money(84) .. " each", 1, true) and tip:find(A.Money(300) .. " each", 1, true), "both prices: " .. tip)
	check(tip:find("INV_Hammer_20:[%d:]+|t Craft=") and tip:find("INV_Misc_Coin_01:[%d:]+|t Buy="), "each way with its icon: " .. tip)
	check(tip:find("Crafting adds 40 crafts.", 1, true), "crafted: the crafts it adds: " .. tip)
	check(tip:find("Click: buy$"), "the click buys, no full stop: " .. tip)
	check(not tip:find("Right%-click"), "nothing chosen yet")
	eq(ns.settings.reagentWays, nil, "the tooltip changes nothing")
	way:Click()
	check(way.way == "buy" and way.icon.texture:find("Coin"), "a click: the coin")
	check(f.craftPrice.text.text:find("20 crafts"), "20 crafts")
	check(f.totals.pocket.text:find(A.ShortMoney(14800), 1, true), "You spend follows")
	check(not f.reagents[1].note:IsShown() and f.reagents[1].right.text:find("40 to buy"), "40 oils to buy")
	eq(ShConsumsDB.settings.reagentWays[OIL], "buy", "saved, for the oil")
	tip = Tip(way)
	check(tip:find("Buying saves 40 crafts.", 1, true) and tip:find("Applies to every recipe.", 1, true), "its tooltip: " .. tip)
	check(tip:find("Click: craft\nRight%-click: cheapest$"), "dearer: a right-click goes back: " .. tip)
	eq(ShConsumsDB.settings.reagentWays[OIL], "buy", "the tooltip keeps the choice")
	-- in every recipe
	eq(A.CraftCost(FREE_ACTION).each, 740, "the tooltips' price too")
	for id, r in pairs(ns.RECIPES) do
		if id ~= FREE_ACTION then
			for i = 1, #r[2], 2 do
				if r[2][i] == OIL then eq(C.Plan(id, 1).reagents[(i + 1) / 2].way, "buy", "in every recipe: " .. id) end
			end
		end
	end
	way:Click()
	eq(ShConsumsDB.settings.reagentWays[OIL], "make", "another click: the hammer, kept")
	tip = Tip(way)
	check(tip:find("Applies to every recipe.", 1, true) and not tip:find("Right%-click"), "chosen and the cheapest: no right-click line: " .. tip)
	way:Click("RightButton")
	eq(ns.settings.reagentWays, nil, "a right-click: the cheaper again")
	eq(way.way, "make", "the cheaper: made")
	C.Open(SAPPER, 20)
	check(not f.reagents[1].way:IsShown() and f.reagents[2].way:IsShown() and f.reagents[3].way:IsShown(), "the Sapper: the powder and the trigger")
	check(f.craftPrice.text.text:find("140 crafts"), "140 crafts")
	f.reagents[3].way:Click()
	check(f.craftPrice.text.text:find("80 crafts"), "the triggers bought: 80")
	Ways(nil)

	---------------------------------------------------------------------------
	-- Buying or crafting it: a click on its price
	---------------------------------------------------------------------------
	C.Open(FREE_ACTION, 20)
	check(not A.Buying(FREE_ACTION) and f.craftPrice.glow:IsShown() and not f.buyPrice.glow:IsShown(), "crafted until told otherwise")
	local tall = f:GetHeight()
	f.buyPrice:Click()
	check(f.buyPrice.glow:IsShown() and not f.craftPrice.glow:IsShown(), "bought: its price lit")
	check(f.totals.pocket.text:find(A.ShortMoney(20000), 1, true), "You spend: its price")
	check(not f.canMake.left:IsShown() and not f.max:IsShown(), "nothing to make")
	for _, l in ipairs(f.reagents) do check(not l.left:IsShown() and not l.note:IsShown() and not l.hit:IsShown() and not l.way:IsShown(), "no reagent") end
	check(f:GetHeight() <= tall - 4 * 15, "the window smaller")
	check(f.craftPrice.text.text:find("60 crafts"), "the comparison stays")
	check(Tip(f.buyPrice) == "" and Tip(f.craftPrice):find("Click: choose it", 1, true), "the one chosen is lit: no tooltip")
	Tip(f.count)
	C.Open(SAPPER, 20)
	check(f.craftPrice.glow:IsShown() and f.max:IsShown(), "another one: its own choice")
	C.Open(FREE_ACTION, 20)
	check(f.buyPrice.glow:IsShown(), "kept")
	eq(ShConsumsDB.settings.craftBuy[FREE_ACTION], true, "saved")
	-- never sold: it cannot be bought
	local tradable = ns.Catalog.Tradable
	ns.Catalog.Tradable = function(id) if id == ROIDS then return false, "bop" end return tradable(id) end
	C.Open(ROIDS)
	f.buyPrice:Click()
	check(not A.Buying(ROIDS) and f.craftPrice.glow:IsShown(), "bound: crafted")
	check(Tip(f.buyPrice):find("Never sold"), "says why")

	---------------------------------------------------------------------------
	-- The searches
	---------------------------------------------------------------------------
	WOW.Fire("AUCTION_HOUSE_SHOW"); WOW.Advance(1)
	C.Open(FREE_ACTION, 20)
	check(f.searchItem:IsShown() and not f.searchReagents:IsShown(), "bought: one search")
	f.searchItem:Click(); Searched("bought", { [FREE_ACTION] = 20 })
	f.craftPrice:Click()
	eq(ns.settings.craftBuy, nil, "crafted again: nothing saved")
	check(f.searchReagents:IsShown(), "the reagents' search back")
	f.searchReagents:Click(); Searched("oils made", { [FISH] = 80, [KELP] = 20 })
	way:Click()
	f.searchReagents:Click(); Searched("oils bought", { [OIL] = 40, [KELP] = 20 })
	Ways(nil)
	C.Open(SAPPER, 20)
	f.searchReagents:Click(); Searched("Sapper", { [CLOTH] = 40, [STONE] = 160, [ORE] = 20 })
	f.reagents[2].way:Click(); f.reagents[3].way:Click()
	f.searchReagents:Click(); Searched("Sapper, both bought", { [CLOTH] = 20, [POWDER] = 60, [TRIGGER] = 20 })
	Ways(nil)
	f:Hide()

	-- a click on a line being prepared: the same
	local p = P.New("Raid")
	P.AddItem(p, FREE_ACTION).want = 12
	P.SetPreparing(p.id); WOW.Advance(1)
	local function ClickLine()
		for i, r in ipairs(ns.TrackerUI.rows) do
			if r:IsShown() and r.data and r.data.prep and r.data.id == FREE_ACTION then
				local b = CreateFrame("Button"); b.index = i
				ns.RowClicks.PreClick(b, "LeftButton", false)
				eq(f.count:GetText(), "12", "the window at what is missing")
				return
			end
		end
		check(false, "its line")
	end
	ClickLine(); Searched("the line", { [FREE_ACTION] = 12, [OIL] = 0, [FISH] = 48, [KELP] = 12 })
	A.SetReagentWay(OIL, "make"); ClickLine(); Searched("the line, oils made", { [FREE_ACTION] = 12, [FISH] = 48, [KELP] = 12 })
	A.SetReagentWay(OIL, "buy"); ClickLine(); Searched("the line, oils bought", { [FREE_ACTION] = 12, [OIL] = 24, [KELP] = 12 })
	A.SetBuying(FREE_ACTION, true); ClickLine(); Searched("the line, bought", { [FREE_ACTION] = 12 })
	A.SetBuying(FREE_ACTION, false); Ways(nil)

	---------------------------------------------------------------------------
	-- Where the quantity starts
	---------------------------------------------------------------------------
	local function Start(id, n, msg) C.Open(id); eq(f.count:GetText(), tostring(n), msg) end
	WOW.state.bags[FREE_ACTION] = 4
	Start(FREE_ACTION, 8, "what is missing for the preset being prepared")
	WOW.state.bags[FREE_ACTION] = 12
	Start(FREE_ACTION, 5, "nothing missing: a stack")
	WOW.state.bags[FREE_ACTION] = nil
	P.AddItem(p, KABOB).want = 10
	Start(KABOB, 12, "10 missing, 3 a craft: 12")
	P.SetPreparing(nil)
	P.Force(p.id); WOW.Advance(1)
	check(P.Active() == p, "the preset active")
	Start(FREE_ACTION, 12, "what is missing for the active preset")
	local q = P.New("Farm")
	P.AddItem(q, FREE_ACTION).want = 3
	P.SetPreparing(q.id)
	Start(FREE_ACTION, 3, "the one being prepared first")
	P.SetPreparing(nil)
	Start(SAPPER, 10, "in no preset: a stack")
	Start(JUJU, 21, "a stack, on the multiples of a hand-in")
	Start(TITANS, 1, "a flask: one")
	Start(ROIDS, 1, "a unique one: one")
	for id in pairs(ns.RECIPES) do
		if ns.Catalog.Get(id) and C.DefaultCount(id) < 1 then check(false, "never 0: " .. id) end
	end

	-- the wheel: a craft at a time, ten with Shift, never under one
	Start(KABOB, 12, "the Kabobs")
	f.count.scripts.OnMouseWheel(f.count, -1); eq(f.count:GetText(), "9", "a craft less")
	WOW.shift = true
	f.count.scripts.OnMouseWheel(f.count, 1); eq(f.count:GetText(), "39", "ten more with Shift")
	for _ = 1, 3 do f.count.scripts.OnMouseWheel(f.count, -1) end
	WOW.shift = false
	eq(f.count:GetText(), "3", "one craft at least")

	-- all I can make: the button follows the choices
	have = { [OIL] = 10, [FISH] = 20, [KELP] = 20 }
	C.Open(FREE_ACTION, 20)
	f.max:Click(); eq(f.count:GetText(), "10", "the oils and the fish: 10")
	way:Click()
	f.max:Click(); eq(f.count:GetText(), "5", "the oils alone: 5")
	have = {}
	C.Refresh()
	check(not f.max:IsEnabled(), "nothing to make it with: greyed")
	Ways(nil)

	---------------------------------------------------------------------------
	-- The preset's cost: bought in the footer, the choices in its tooltip
	---------------------------------------------------------------------------
	local e = P.New("Cost")
	P.AddItem(e, TITANS)
	ah[TITANS], ah[13423], ah[13422], ah[8846], ah[13468] = 1000000, 3000, 1000, 1000, 300000
	ns.ConfigUI.selected = e.id
	local function Cost()
		eq(A.PresetCost(e).buff, 1000000, "the footer: bought")
		local right
		local double = GameTooltip.AddDoubleLine
		GameTooltip.AddDoubleLine = function(_, l, r) if l:find(ns.Catalog.Name(TITANS), 1, true) then right = r end end
		ns.ConfigUI.CostTooltip(WOW.Stub)
		GameTooltip.AddDoubleLine = double
		return right
	end
	eq(Cost(), A.Money(1000000), "its tooltip: the buying price only")
	eq(A.CraftCost(TITANS).each, 323620, "its oils made")
	A.SetReagentWay(13423, "buy")
	eq(A.CraftCost(TITANS).each, 338500, "its oils bought")
	eq(Cost(), A.Money(1000000), "the tooltip the same")
end
