-- Craft or buy, what the player does: buying it, crafting it from bought
-- reagents, or crafting its reagents too. Kept for each consumable; the
-- totals, the crafts, the searches follow. Where the quantity starts.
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
	-- The three ways, nothing owned: 20 Free Action, 20 Sappers
	---------------------------------------------------------------------------
	local function Way(id, mode, price, crafts)
		local plan = C.Plan(id, 20, mode)
		eq(plan.pocket, price, id .. " " .. mode .. ": spent")
		if mode ~= "buy" then eq(plan.market, price, id .. " " .. mode .. ": its price") end
		eq(plan.allCrafts, crafts, id .. " " .. mode .. ": crafts")
		return plan
	end
	Way(FREE_ACTION, "buy", 20 * 1000, 0)
	Way(FREE_ACTION, "craft", 20 * (2 * 300 + 100 + 40), 20)
	Way(FREE_ACTION, "all", 20 * (2 * (2 * 40 + 4) + 100 + 40), 60)
	Way(SAPPER, "buy", 20 * 5000, 0)
	Way(SAPPER, "craft", 20 * (200 + 3 * 800 + 9000), 20)
	-- 80 powders (20 in the triggers), 20 triggers, 20 bars, 20 charges
	Way(SAPPER, "all", 20 * 1500, 140)
	eq(A.CraftCost(SAPPER, "craft").each, 11600, "a Sapper from bought parts")
	eq(A.CraftCost(SAPPER).each, 1500, "from the raw ones")

	-- with some of each: what is there is neither bought nor crafted again
	have = { [OIL] = 10, [FISH] = 20, [KELP] = 20 }
	local plan = C.Plan(FREE_ACTION, 20, "craft")
	eq(plan.canMake, 5, "craft: the oils make 5, not the fish"); eq(plan.limit, OIL, "the oil runs out")
	eq(plan.pocket, 30 * 300 + 20 * 40, "craft: 30 oils to buy"); eq(plan.allCrafts, 20, "craft: 20 crafts")
	eq(plan.reagents[1].fromRaw, 0, "craft: no oil made"); eq(plan.reagents[1].bought, 30, "craft: 30 bought")
	plan = C.Plan(FREE_ACTION, 20, "all")
	eq(plan.canMake, 10, "craft all: the fish too"); eq(plan.allCrafts, 50, "craft all: 10 oils are there")
	eq(plan.pocket, 30 * 4 + 40 * 40 + 20 * 40, "craft all: 40 fish to buy")
	have = { [CLOTH] = 100, [POWDER] = 100, [TRIGGER] = 3, [MITHRIL] = 4 }
	eq(C.Plan(SAPPER, 20, "craft").canMake, 3, "Sapper, craft: 3 triggers")
	eq(C.Plan(SAPPER, 20, "all").canMake, 7, "Sapper, craft all: 4 more from the bars")
	have = {}

	-- a part without a price: unknown when bought, not when made
	ah[TRIGGER] = nil
	eq(C.Plan(SAPPER, 20, "craft").pocket, nil, "no price for the triggers: unknown")
	eq(C.Plan(SAPPER, 20, "all").pocket, 30000, "made: known")
	ah[TRIGGER] = 9000

	---------------------------------------------------------------------------
	-- The way chosen: the default, kept for each one
	---------------------------------------------------------------------------
	eq(A.CraftMode(FREE_ACTION), "craft", "a reagent made itself: craft")
	eq(A.CraftMode(SAPPER), "craft", "the Sapper too")
	eq(A.CraftMode(MONGOOSE), "all", "no reagent made itself: craft all")
	eq(ns.settings.craftModes, nil, "nothing saved until chosen")

	C.Open(FREE_ACTION, 20)
	local f = C.frame
	f.each.right.GetStringWidth = function() return 200 end -- the coins as drawn
	eq(f.choice.value, "craft", "the selector on craft")
	eq(f.crafts[1].text, "", "buying: no craft"); eq(f.crafts[2].text, "20 crafts", "its crafts"); eq(f.crafts[3].text, "60 crafts", "with the oils")
	check(f.totals.pocket.text:find(A.ShortMoney(14800), 1, true), "You spend: the oils bought")
	check(not f.reagents[1].note:IsShown(), "no line on how the oil is made")
	local tall = f:GetHeight()
	f.choice.all:Click()
	eq(f.choice.value, "all", "craft all chosen")
	check(f.totals.pocket.text:find(A.ShortMoney(6160), 1, true), "You spend follows")
	check(f.reagents[1].note:IsShown() and f.reagents[1].note.text:find("40 to make from bought Item " .. FISH), "the oils made from bought fish")
	check(f.each.right.text:find("craft all"), "the price of one too")
	f.choice.buy:Click()
	check(f.totals.pocket.text:find(A.ShortMoney(20000), 1, true), "bought: its price")
	check(not f.canMake.left:IsShown() and not f.reagents[1].left:IsShown() and not f.reagents[1].note:IsShown()
		and not f.reagents[1].hit:IsShown(), "bought: no reagent")
	check(f:GetHeight() <= tall - 4 * 15, "the window smaller")
	check(f.crafts[2].text == "20 crafts" and f.totals.craft.text ~= "", "the comparison stays")
	check(f.each.right.text:find("craft ") and not f.each.right.text:find("craft all"), "against the default way of crafting")

	-- the selector's tooltip: each price, each number of crafts
	local rights = {}
	local double = GameTooltip.AddDoubleLine
	GameTooltip.AddDoubleLine = function(_, l, r) rights[l] = r end
	f.choice.craft.scripts.OnEnter(f.choice.craft)
	GameTooltip.AddDoubleLine = double
	check(rights["Buy"] == A.ShortMoney(20000), "tooltip: buy")
	check(rights["Craft"]:find(A.ShortMoney(14800), 1, true) and rights["Craft"]:find("20 crafts"), "tooltip: craft")
	check(rights["Craft all"]:find(A.ShortMoney(6160), 1, true) and rights["Craft all"]:find("60 crafts"), "tooltip: craft all")

	C.Open(SAPPER, 20)
	eq(f.choice.value, "craft", "another one: its own way")
	f.choice.all:Click()
	eq(f.crafts[3].text, "140 crafts", "140 crafts")
	C.Open(FREE_ACTION, 20)
	eq(f.choice.value, "buy", "kept")
	eq(ShConsumsDB.settings.craftModes[FREE_ACTION], "buy", "saved")
	eq(ShConsumsDB.settings.craftModes[SAPPER], "all", "for each one")
	A.SetCraftMode(SAPPER, "craft")
	eq(ShConsumsDB.settings.craftModes[SAPPER], nil, "the default: nothing saved")

	-- never sold: it cannot be bought, whatever was chosen
	local tradable = ns.Catalog.Tradable
	ns.Catalog.Tradable = function(id) if id == ROIDS then return false, "bop" end return tradable(id) end
	ns.settings.craftModes[ROIDS] = "buy"
	eq(A.CraftMode(ROIDS), "all", "bound: crafted")
	C.Open(ROIDS)
	check(not f.choice.buy:IsEnabled(), "Buy greyed")
	C.Open(FREE_ACTION, 20)
	check(f.choice.buy:IsEnabled(), "not for a potion")

	---------------------------------------------------------------------------
	-- The searches
	---------------------------------------------------------------------------
	WOW.Fire("AUCTION_HOUSE_SHOW"); WOW.Advance(1)
	C.Refresh()
	check(f.searchItem:IsShown() and not f.searchReagents:IsShown(), "bought: one search")
	f.searchItem:Click(); Searched("buy", { [FREE_ACTION] = 20 })
	f.choice.craft:Click()
	check(f.searchReagents:IsShown(), "crafted: the reagents' search back")
	f.searchReagents:Click(); Searched("craft", { [OIL] = 40, [KELP] = 20 })
	f.choice.all:Click()
	f.searchReagents:Click(); Searched("craft all", { [FISH] = 80, [KELP] = 20 })
	C.Open(SAPPER, 20)
	f.searchReagents:Click(); Searched("Sapper, craft", { [CLOTH] = 20, [POWDER] = 60, [TRIGGER] = 20 })
	f.choice.all:Click()
	f.searchReagents:Click(); Searched("Sapper, craft all", { [CLOTH] = 40, [STONE] = 160, [ORE] = 20 })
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
	A.SetCraftMode(FREE_ACTION, "buy"); ClickLine(); Searched("the line, buy", { [FREE_ACTION] = 12 })
	A.SetCraftMode(FREE_ACTION, "craft"); ClickLine(); Searched("the line, craft", { [FREE_ACTION] = 12, [OIL] = 24, [KELP] = 12 })
	A.SetCraftMode(FREE_ACTION, "all"); ClickLine()
	Searched("the line, craft all", { [FREE_ACTION] = 12, [OIL] = 0, [FISH] = 48, [KELP] = 12 })
	A.SetCraftMode(FREE_ACTION, "craft")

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

	-- the right-click: all I can make, the way chosen; nothing when bought
	have = { [OIL] = 10, [FISH] = 20, [KELP] = 20 }
	C.Open(FREE_ACTION, 20)
	local function All()
		WOW.lastMenu = nil
		f.count.scripts.OnMouseUp(f.count, "RightButton")
		local e = WOW.lastMenu and WOW.lastMenu.entries[1]
		if e then e.setSelected() end
		return e and e.text
	end
	eq(All(), "All I can make (5)", "craft: 5"); eq(f.count:GetText(), "5", "set")
	f.choice.all:Click()
	eq(All(), "All I can make (10)", "craft all: 10"); eq(f.count:GetText(), "10", "set")
	f.choice.buy:Click()
	eq(All(), nil, "bought: no menu")
	have = {}
	A.SetCraftMode(FREE_ACTION, "craft"); C.Refresh()
	All()
	eq(f.count:GetText(), "10", "nothing to make it with: unchanged")
	f.count.scripts.OnEnter(f.count)

	---------------------------------------------------------------------------
	-- The preset's cost: bought in the footer, the way chosen in its tooltip
	---------------------------------------------------------------------------
	local e = P.New("Cost")
	P.AddItem(e, TITANS)
	ah[TITANS], ah[13423], ah[13422], ah[8846], ah[13468] = 1000000, 3000, 1000, 1000, 300000
	ns.ConfigUI.selected = e.id
	local function CostLine(mode)
		A.SetCraftMode(TITANS, mode)
		eq(A.PresetCost(e).buff, 1000000, mode .. ": the footer, bought")
		local right
		GameTooltip.AddDoubleLine = function(_, l, r) if l:find(ns.Catalog.Name(TITANS), 1, true) then right = r end end
		ns.ConfigUI.CostTooltip(WOW.Stub)
		GameTooltip.AddDoubleLine = double
		return right
	end
	check(not CostLine("buy"):find("craft"), "bought: no craft price")
	check(CostLine("craft"):find("craft " .. A.Money(338500), 1, true), "craft: its oils bought")
	check(CostLine("all"):find("craft all " .. A.Money(323620), 1, true), "craft all: its oils made")
end
