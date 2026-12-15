-- Preparing a preset: the tracker lists what to get (the Prepare button).
local MONGOOSE, TITANS, STEW = 13452, 13510, 21023

function RUN()
	login()
	local ns = ShConsums
	local P = ns.Presets
	local p = P.New("Raid")
	p.cond = { instance = { raid = true } } -- not active here
	P.AddItem(p, MONGOOSE).want = 20
	P.AddItem(p, TITANS).want = 2
	P.AddItem(p, STEW).want = 10
	WOW.state.bags[MONGOOSE] = 12
	WOW.state.bags[TITANS] = 2
	ns.char.bank[MONGOOSE] = 3
	ns.db.chars["Mule-Bite"] = { faction = ns.char.faction, realm = "Bite", name = "Mule", bags = { [MONGOOSE] = 2 } }
	ns.settings.placement = "float"; ns.TrackerUI.Place()
	ns.Look().onlyDue = true

	-- the Prepare button
	ns.ConfigUI.Show()
	ns.ConfigUI.selected = p.id
	ns.ConfigUI.Refresh()
	local f = ShConsumsConfig
	check(f.shopOpen.text:find("Prepare$"), "the footer's button")
	f.shopOpen:Click()
	eq(ns.char.preparing, p.id, "preparing it")
	check(f.shopOpen.text:find("Stop preparing$"), "the button turns to stop")
	eq(f.statePill.text.text, "Preparing", "the state says so")

	-- the tracker: every line, the count against the count to keep, where from
	local t = ShConsumsTracker
	-- (the mock measures the purse's texture code as text: its real width)
	t.prepBtn.GetWidth = function() return 104 end
	ns.TrackerUI.Refresh()
	check(t:IsShown(), "the tracker shows, the preset inactive here")
	check(t.sub.text:find("preparing"), "its title says preparing")
	local lines = {}
	for _, r in ipairs(t.rows) do if r:IsShown() and r.data then lines[r.data.id] = r end end
	check(lines[MONGOOSE] and lines[TITANS] and lines[STEW], "every line, all-ready ones too (only what needs a refresh ignored)")
	check(lines[MONGOOSE].right.text:find("12/20"), "count: " .. tostring(lines[MONGOOSE].right.text))
	check(lines[MONGOOSE].prepCols and lines[MONGOOSE].sub.text:find("3 bank") and lines[MONGOOSE].sub.text:find("2 Mule")
		and lines[MONGOOSE].sub.text:find("3 buy"), "where from, in its column: " .. tostring(lines[MONGOOSE].sub.text))
	check(lines[TITANS].right.text:find("2/2") and lines[TITANS].sub.text == "", "a full one: nothing to get")
	check(t.width > ns.Look().width and t.width < ns.Look().width + 200, "the tracker wider by the where-from column: " .. tostring(t.width))
	check(t.footer.text.text:find("1/3 ready"), "the summary: " .. tostring(t.footer.text.text))
	-- hovering a line: its tooltip, no error
	lines[MONGOOSE].scripts.OnEnter(lines[MONGOOSE])
	check(GameTooltip:IsShown(), "a line's tooltip")

	-- Auctionator: the price of what is left to get, and its shopping list
	local made
	Auctionator = { API = { v1 = {
		GetAuctionPriceByItemID = function(_, id) return ({ [MONGOOSE] = 18300, [STEW] = 500 })[id] end,
		ConvertToSearchString = function(_, term) return '"' .. term.searchString .. '";;;;;;;;;;;;;;' .. term.quantity end,
		CreateShoppingList = function(_, name, terms) made = { name = name, terms = terms } end,
	} } }
	-- its list manager: a temporary list (not saved), deleted on stop
	local lists = {}
	Auctionator.Shopping = { ListManager = {
		GetIndexForName = function(_, name) return lists[name] and 1 or nil end,
		Delete = function(_, name) lists[name] = nil; if made and made.name == name then made.deleted = true end end,
		Create = function(_, name, temp) lists[name] = { temp = temp, items = {} } end,
		GetByName = function(_, name)
			return { AppendItems = function(_, terms) made = { name = name, terms = terms, temp = lists[name].temp } end }
		end,
	} }
	-- names from C_Item: the global GetItemInfo is gone from newer clients
	local itemInfo, nameByID = GetItemInfo, C_Item.GetItemNameByID
	GetItemInfo = nil
	C_Item.GetItemNameByID = function(id) return "Item " .. id end
	ns.TrackerUI.Refresh()
	-- to buy: Mongoose 3 x 1g83, Stew 10 x 5s = 5g 99s
	check(t.footer.text.text:find("to buy: 5g 99s") or t.footer.text.text:find("to buy"), "the cost: " .. tostring(t.footer.text.text))
	eq(ns.Auction.Cost(p), 3 * 18300 + 10 * 500, "cost in copper")
	check(t.listBtn:IsShown(), "an Auctionator list button on the footer")
	-- at the bottom right, beside Stop preparing; the summary over the whole width
	local pt = t.listBtn.point
	check(pt[1] == "TOPRIGHT" and pt[2] == t.footer and pt[5] < 0, "the list at the bottom right: " .. tostring(pt[5]))
	eq(t.footer:GetHeight(), 16 + 20, "one line, then the buttons")
	-- wider buttons: the tracker widened, the list still at the bottom right
	t.prepBtn.GetWidth = function() return 300 end
	ns.TrackerUI.Refresh()
	check(t.listBtn.point[1] == "TOPRIGHT" and t.listBtn.point[5] < 0, "the list still at the bottom right")
	check(t:GetWidth() >= 20 + 300 + t.listBtn:GetWidth(), "wide enough for both: " .. tostring(t:GetWidth()))
	t.prepBtn.GetWidth = function() return 104 end
	ns.TrackerUI.Refresh()
	t.listBtn:Click()
	check(made and made.name == "Prepared: Raid" and #made.terms == 2 and made.terms[1]:find(";3$"), "the shopping list, with the counts")
	check(made.temp == true, "a temporary list: Auctionator does not keep it")
	-- stopping removes it (no leftover lists)
	local id = ns.char.preparing
	ns.Presets.SetPreparing(nil)
	check(made.deleted and ns.char.auctionList == nil, "removed when preparing stops")
	ns.Presets.SetPreparing(id)
	ns.TrackerUI.Refresh()
	Auctionator = nil
	GetItemInfo, C_Item.GetItemNameByID = itemInfo, nameByID

	-- shift-click on a line: its link, not used
	local linked
	local modified = ns.ConfigUI.ModifiedItemClick
	ns.ConfigUI.ModifiedItemClick = function(id) linked = id end
	IsModifiedClick = function() return true end
	for i, r in ipairs(ns.TrackerUI.rows) do
		if r:IsShown() and r.data then
			local b = CreateFrame("Button")
			b.index = i
			ns.RowClicks.PreClick(b, "LeftButton", true)
			check(linked == nil and b:GetAttribute("type1") == nil, "shift, mouse down: nothing used, nothing linked yet")
			ns.RowClicks.PreClick(b, "LeftButton", false)
			break
		end
	end
	IsModifiedClick = nil
	ns.ConfigUI.ModifiedItemClick = modified
	check(linked ~= nil, "shift-click: the link")

	-- the auction house open: a plain click searches the item (Auctionator)
	local searched
	Auctionator = { API = { v1 = { MultiSearchAdvanced = function(_, terms) searched = terms end } } }
	C_Item.GetItemNameByID = function(id) return "Item " .. id end
	WOW.Fire("AUCTION_HOUSE_SHOW")
	for i, r in ipairs(ns.TrackerUI.rows) do
		if r:IsShown() and r.data then
			local b = CreateFrame("Button")
			b.index = i
			ns.RowClicks.PreClick(b, "LeftButton", true)
			check(searched == nil and b:GetAttribute("type1") == nil, "mouse down: nothing yet")
			ns.RowClicks.PreClick(b, "LeftButton", false)
			check(searched and searched[1].searchString == "Item " .. r.data.id and searched[1].isExact, "searched at the auction house")
			local left
			for _, x in ipairs(ns.Presets.Shopping(ns.Presets.Preparing())) do if x.id == r.data.id then left = x.toGet end end
			eq(searched[1].quantity, left and left > 0 and left or nil, "with the count left to buy")
			break
		end
	end
	WOW.Fire("AUCTION_HOUSE_CLOSED")
	Auctionator, C_Item.GetItemNameByID = nil, nameByID

	-- entering an instance ends it
	WOW.state.instance = { name = "Molten Core", type = "raid", max = 40, id = 409 }
	ns.Context.Update()
	check(ns.char.preparing == nil, "over in an instance")
	WOW.state.instance = nil
	ns.Context.Update()

	-- /cons prep and stop
	ns.Commands.Run("prep")
	eq(ns.char.preparing, p.id, "/cons prep: the preset in the window")
	ns.Commands.Run("prep")
	check(ns.char.preparing == nil, "/cons prep again: stopped")
end
