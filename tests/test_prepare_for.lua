-- Preparing another character's preset from this one (a bank character).
local MONGOOSE, TITANS, POISON = 13452, 13510, 2892

function RUN()
	login()
	local ns = ShConsums
	local P = ns.Presets
	-- Garrosh, a warrior of the account, and its preset (made on it)
	ns.db.chars["Garrosh-Bite"] = { name = "Garrosh", realm = "Bite", faction = ns.char.faction, class = "WARRIOR", classID = 1,
		bags = { [MONGOOSE] = 10 }, bank = { [MONGOOSE] = 2 }, mail = {} }
	ns.db.chars["Other-Bite"] = { name = "Other", realm = "Bite", faction = ns.char.faction, class = "MAGE", classID = 8,
		bags = { [MONGOOSE] = 50 } }
	local raid = { id = 900, name = "Warrior raid", class = "WARRIOR", auto = true, cond = {}, items = {
		{ id = MONGOOSE, want = 20 }, { id = TITANS, want = 2 }, { id = POISON, want = 5 } }, creator = "Garrosh-Bite" }
	table.insert(ns.db.presets, raid)
	check(not P.Visible(raid) and P.VisibleFor(raid, "Garrosh-Bite"), "Garrosh's preset, not this druid's")
	eq(#P.For("Garrosh-Bite"), 1, "its presets")

	-- this character (the bank) has 3 Mongoose and a flask
	WOW.state.bags[MONGOOSE] = 3
	WOW.state.bags[TITANS] = 1

	-- the header's button: every other character's presets under their name
	ns.ConfigUI.Show()
	check(ShConsumsConfig.prepFor:IsShown(), "Prepare for in the header (no preset here)")
	ShConsumsConfig.prepFor:Click()
	local title = WOW.MenuEntry("Garrosh")
	check(title and title.kind == "title", "Garrosh as a heading")
	check(WOW.MenuEntry("Warrior raid").text:find("1 to get"), "how far")
	-- in the presets menu: Prepare for > Warrior raid (one level)
	ShConsumsConfig.presetBtn:Click()
	eq(WOW.MenuEntry("Warrior raid").parent, "Prepare for", "one level under Prepare for")
	WOW.MenuClick("Warrior raid")
	eq(ns.char.preparing, 900, "preparing Garrosh's preset")
	eq(P.PreparingFor(), "Garrosh-Bite", "for Garrosh")

	-- the rows: Garrosh's bags and counts; its bank, then here, then the others
	local rows = {}
	for _, r in ipairs(P.Shopping(raid, "Garrosh-Bite")) do rows[r.id] = r end
	local m = rows[MONGOOSE]
	check(m.bags == 10 and m.need == 10 and m.fromBank == 2 and m.fromHere == 3 and m.fromAlts == 5 and m.toGet == 0,
		"Mongoose: 10 in Garrosh's bags, 2 its bank, 3 here, 5 from Other")
	check(rows[TITANS].fromHere == 1 and rows[TITANS].toGet == 1, "Titans: 1 here, 1 to get")
	check(rows[POISON] == nil, "a rogue's poison left out for a warrior")
	local how = {}
	for _, h in ipairs(P.HowToGet(m)) do how[#how + 1] = h[3] end
	local me = ns.char.name
	eq(table.concat(how, ", "), "2 Garrosh bank, 3 " .. me .. " bags, 5 Other bags", "short where from: whose and where")
	-- bought at the auction house from here: in this character's mailbox
	ns.char.mail = { [TITANS] = 1 }
	for _, r in ipairs(P.Shopping(raid, "Garrosh-Bite")) do rows[r.id] = r end
	check(rows[TITANS].fromHereMail == 1 and rows[TITANS].toGet == 0, "Titans: 1 here, 1 in this character's mail")
	eq(P.HowToGet(rows[TITANS])[2][3], "1 " .. me .. " mail", "said so")
	eq(P.HowToGet(rows[TITANS])[2][1], "1 in " .. me .. "'s mailbox (this character)", "in full")
	ns.char.mail = {}

	-- the tracker
	ns.settings.placement = "float"; ns.TrackerUI.Place()
	ns.TrackerUI.Refresh()
	local t = ShConsumsTracker
	check(t.sub.text:find("preparing for Garrosh"), "title: " .. tostring(t.sub.text))

	-- hidden then shown again from the minimap button while preparing,
	-- with no active preset here (hidden without one: the default)
	ns.settings.hideNoPreset = true
	ns.SetAllHidden(true)
	check(not t:IsShown(), "hidden")
	ns.SetHidden(false); ns.SetShowNext("button")
	check(t:IsShown() and t.sub.text:find("preparing for Garrosh"), "shown again, preparing")

	-- at the auction house: beside its window, back to its place after
	AuctionFrame = CreateFrame("Frame", "AuctionFrame", UIParent)
	AuctionFrame:Show()
	WOW.Fire("AUCTION_HOUSE_SHOW")
	WOW.Advance(0.1)
	check(t.point[1] == "TOPLEFT" and t.point[2] == AuctionFrame, "beside the auction house")
	AuctionFrame:Hide()
	WOW.Fire("AUCTION_HOUSE_CLOSED")
	check(t.point[2] ~= AuctionFrame and not ns.TrackerUI.docked, "back to its place")
	AuctionFrame:Show()
	WOW.Fire("AUCTION_HOUSE_SHOW")
	WOW.Advance(0.1)
	check(ns.TrackerUI.docked == AuctionFrame, "beside it again")

	-- the bottom line stops it, where it started
	check(t.footer:IsShown() and t.prepBtn:IsShown() and t.prepBtn.text:find("Stop preparing") and ns.TrackerUI.footerAction == "stop", "its Stop preparing button")
	t.prepBtn:Click()
	WOW.Advance(0.01) -- the redraw: at the next frame
	check(ns.char.preparing == nil, "stopped from the tracker")
	check(not ns.TrackerUI.docked and t.point[2] ~= AuctionFrame, "not preparing: its own place, the auction house open")
	AuctionFrame:Hide()
	WOW.Fire("AUCTION_HOUSE_CLOSED")

	-- this character's own Prepare button prepares its own instead
	local mine = P.New("Mine")
	P.AddItem(mine, MONGOOSE).want = 1
	ns.ConfigUI.selected = mine.id
	ns.ConfigUI.Refresh()
	check(ShConsumsConfig.shopOpen.text:find("Prepare$"), "own preset: Prepare, not Stop")
	ShConsumsConfig.shopOpen:Click()
	check(ns.char.preparing == mine.id and P.PreparingFor() == nil, "now its own")

	-- a bound item (binds when picked up): neither this character nor the
	-- others can send it, no shop sells it: to farm
	C_Item.GetItemInfo = function(id)
		return "Item " .. id, nil, 1, 1, 1, "", "", 20, "", 0, 0, 0, 0, id == TITANS and 1 or 0
	end
	ns.char.mail = {}
	for _, r in ipairs(P.Shopping(raid, "Garrosh-Bite")) do rows[r.id] = r end
	local tit = rows[TITANS]
	check(tit.fromHere == 0 and tit.fromAlts == 0 and tit.toGet == tit.need and tit.untradable == "bop",
		"bound: nothing from here or the others, all to farm")
	local short = P.HowToGet(tit)
	eq(short[#short][3], tit.toGet .. " farm", "said: farm")
	check(short[#short][1]:find("binds when picked up"), "and why, in full")
	check(rows[MONGOOSE].fromHere > 0, "a tradable one still comes from here")
	ns.Auction.Search(TITANS)
	check(chatContains("not sold at the auction house"), "no auction house search for it")
	C_Item.GetItemInfo = nil
end
