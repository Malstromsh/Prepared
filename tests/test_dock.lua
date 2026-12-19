-- The Craft or buy window under the tracker while preparing at the auction
-- house: the tracker keeps to the height left (scrolls with the mouse
-- wheel), both within the auction house's height; dragged, the window
-- stays where it is put; its size and position from its cog.
function RUN()
	WOW.state.bags[12384] = 1 -- the Cache of Mau'ari: no warning line for the Jujus
	login()
	local ns = ShConsums
	local P = ns.Presets
	local p = P.New("Raid")
	p.cond = { instance = { raid = true } }
	local ids = {}
	for id in pairs(ns.RECIPES) do
		local c = ns.Catalog.Get(id)
		if c and c.k == "elixir" and #ids < 20 then ids[#ids + 1] = id; P.AddItem(p, id).want = 5 end
	end
	eq(#ids, 20, "20 elixirs")
	ns.settings.placement = "float"; ns.TrackerUI.Place()
	ns.Presets.SetPreparing(p.id); WOW.Advance(1)
	local t = ShConsumsTracker
	local function Shown()
		local n, more = 0, nil
		for _, r in ipairs(t.rows) do
			if r:IsShown() then
				if r.data then n = n + 1 elseif r.name.text and r.name.text:find(" of 20") then more = r.name.text end
			end
		end
		return n, more
	end
	-- the line open in Craft or buy: in preparing's color, while it is
	local function OpenRows()
		local n, id = 0, nil
		for _, r in ipairs(t.rows) do if r:IsShown() and r.open:IsShown() then n = n + 1; id = r.data.id end end
		return n, id
	end
	eq(OpenRows(), 0, "no window: no line")
	local made = {}
	for _, r in ipairs(t.rows) do
		if r:IsShown() and r.data and r.data.id and ns.RECIPES[r.data.id] and #made < 2 then made[#made + 1] = r.data.id end
	end
	eq(#made, 2, "two lines with a recipe")
	ns.CraftUI.Open(made[1])
	local n1, id1 = OpenRows()
	check(n1 == 1 and id1 == made[1], "its line, in blue")
	ns.CraftUI.Open(made[2])
	local _, id2 = OpenRows()
	eq(id2, made[2], "another one opened: its line")
	ns.CraftUI.frame:Hide()
	eq(OpenRows(), 0, "closed: none")
	-- preparing's own color: the line along the top, the tag, the button
	check(t.accent:IsShown() and t.tag:IsShown(), "preparing: its line and its tag")
	check(t.prepBtn:GetText():find("6fa8ff"), "its button's text in its color")
	-- 15 lines at most by default, the rest scrolled, anywhere
	local n0, more0 = Shown()
	eq(n0, 15, "15 lines at most while preparing")
	check(more0 and more0:find("1%-15 of 20"), "says which: " .. tostring(more0))
	check(t.scrollBar and t.scrollBar:IsShown(), "the scroll bar")
	ns.Look().prepLines = 0; ns.TrackerUI.Refresh()
	eq((Shown()), 20, "All: all 20 lines, no window")
	ns.Look().prepLines = 20; ns.TrackerUI.Refresh()
	eq((Shown()), 20, "20: all of them")
	ns.Look().prepLines = 0; ns.TrackerUI.Refresh()

	-- the auction house: 500 high, the tracker at its top
	AuctionHouseFrame = CreateFrame("Frame", "AuctionHouseFrame")
	AuctionHouseFrame.GetBottom = function() return 400 end
	AuctionHouseFrame.GetEffectiveScale = function() return 1 end
	AuctionHouseFrame:Show()
	t.GetTop = function() return 900 end
	t.GetEffectiveScale = function() return 1 end
	WOW.Fire("AUCTION_HOUSE_SHOW"); WOW.Advance(1)
	local C = ns.CraftUI
	C.Open(ids[1], nil, true)
	local f = C.frame
	f.GetEffectiveScale = function() return 1 end
	check(C.Docked(), "under the tracker")
	ns.TrackerUI.Refresh()
	local n, more = Shown()
	check(n < 20 and n >= 4, "the tracker keeps to the room left: " .. n .. " lines")
	check(more and more:find("^.-1%-"), "says which are shown: " .. tostring(more))
	check(t:GetHeight() + 4 + f:GetHeight() <= 500 + 30 + 60 + 0.5, "both at most 60 under the auction house's tabs")
	check(t:GetHeight() + 4 + f:GetHeight() > 500 + 30 + 60 - 20 - 6, "using that room")
	-- near the bottom of the screen: 10 left free, whatever the house's place
	AuctionHouseFrame.GetBottom = function() return 60 end
	t.GetTop = function() return 560 end
	ns.TrackerUI.Refresh()
	check(t:GetHeight() + 4 + f:GetHeight() <= 550 + 0.5, "never off the screen, 10 left")
	check(t:GetHeight() + 4 + f:GetHeight() > 550 - 20 - 6, "down to there")
	AuctionHouseFrame.GetBottom = function() return 400 end
	t.GetTop = function() return 900 end
	ns.TrackerUI.Refresh()
	check(t.scrollBar and t.scrollBar:IsShown(), "a scroll bar")
	eq(t.scrollBar.point[4], t:GetWidth() - 10 - 2, "at the right edge, in the margin")
	-- the mouse wheel: a line a notch
	t.scripts.OnMouseWheel(t, -1)
	local _, more2 = Shown()
	check(more2:find("^.-2%-"), "scrolled down one line: " .. more2)
	t.scripts.OnMouseWheel(t, 1); t.scripts.OnMouseWheel(t, 1)
	check(select(2, Shown()):find("^.-1%-"), "back at the top, not beyond")

	-- moved by the player: its height no longer follows its place
	local natural = f:GetHeight()
	AuctionHouseFrame.GetRight = function() return 800 end
	AuctionHouseFrame.GetTop = function() return 900 end
	t.GetLeft = function() return 804 end
	local function MoveTo(top)
		t.GetTop = function() return top end
		t.scripts.OnDragStart(t); t.scripts.OnDragStop(t) -- dropped: redrawn
		eq(f:GetHeight(), natural, "Craft or buy keeps its height, at " .. top)
		return (Shown())
	end
	ns.Look().prepLines = 12
	eq(MoveTo(1000), 12, "high on the screen: the lines set")
	check(ns.settings.dockOffsets.auction, "its place kept")
	eq(MoveTo(800), 12, "lower: the same lines, whatever the auction house's bottom")
	local whole = t:GetHeight()
	eq(MoveTo(whole + 4 + natural + 14), 12, "just fitting above the margin: the same still")
	local low = whole + natural - 60
	local fewer = MoveTo(low)
	check(fewer < 12 and fewer >= 4, "near the bottom of the screen: fewer lines, " .. fewer)
	check(low - t:GetHeight() - 4 - natural >= 10 - 0.5, "10 left under the two")
	check(low - t:GetHeight() - 4 - natural < 10 + 20 + 6, "no more lines lost than needed")
	-- without the window: the tracker alone, the same limit
	f:Hide()
	eq(MoveTo(low), 12, "the window closed: all the lines back")
	fewer = MoveTo(whole - 40)
	check(fewer < 12 and t:GetHeight() <= whole - 50 + 0.5, "alone near the bottom: fewer")
	-- its default place again: the auction house's bottom counts again
	ns.settings.dockOffsets = nil
	ns.Look().prepLines = 0
	t.GetTop = function() return 900 end
	ns.TrackerUI.Place()
	C.Open(ids[1], nil, true)
	check((Shown()) < 20, "at its default place: within the auction house")

	-- the layer: both over the bars and the frames, only while preparing at
	-- the auction house; never changed in combat
	local level = t:GetFrameLevel()
	local function Layers(want, msg)
		eq(t:GetFrameStrata(), want, msg .. ": the tracker"); eq(f:GetFrameStrata(), want, msg .. ": Craft or buy")
		check(not t.toplevel and not f.toplevel and t:GetFrameLevel() == level, msg .. ": their level left alone")
		-- the lines' buttons: over the tracker, in its layer
		if not WOW.state.combat then
			t.scripts.OnUpdate(t, 0)
			eq(ShConsumsRowClicks:GetFrameStrata(), want, msg .. ": the lines' buttons")
			eq(ShConsumsRowClicks:GetFrameLevel(), level + 10, msg .. ": over the tracker")
		end
	end
	Layers("HIGH", "at the auction house")
	AuctionHouseFrame:SetFrameStrata("DIALOG"); ns.TrackerUI.Refresh()
	Layers("DIALOG", "an auction house higher")
	AuctionHouseFrame:SetFrameStrata("FULLSCREEN_DIALOG"); ns.TrackerUI.Refresh()
	Layers("DIALOG", "never over the menus")
	AuctionHouseFrame:SetFrameStrata("MEDIUM"); ns.TrackerUI.Refresh()
	Layers("HIGH", "a low auction house")
	P.SetPreparing(nil); WOW.Advance(1)
	Layers("MEDIUM", "no longer preparing")
	P.SetPreparing(p.id); WOW.Advance(1)
	C.Open(ids[1], nil, false) -- not closed with the auction house
	Layers("HIGH", "preparing again")
	WOW.state.combat = true
	AuctionHouseFrame:Hide(); WOW.Fire("AUCTION_HOUSE_CLOSED"); WOW.Advance(1)
	Layers("HIGH", "closed in combat: unchanged")
	WOW.state.combat = false
	WOW.Fire("PLAYER_REGEN_ENABLED"); WOW.Advance(1)
	Layers("MEDIUM", "after the fight")
	MailFrame = CreateFrame("Frame", "MailFrame")
	WOW.Fire("MAIL_SHOW"); WOW.Advance(1)
	check(ns.TrackerUI.docked == MailFrame, "beside the mailbox")
	eq(t:GetFrameStrata(), "MEDIUM", "at the mailbox: its window's layer")
	MailFrame:SetFrameStrata("HIGH"); ns.TrackerUI.Refresh()
	eq(t:GetFrameStrata(), "HIGH", "a higher mailbox (another addon's): with it")
	-- in front of its window, going with it
	local function Frame(_) t.scripts.OnUpdate(t, 0.01) end
	local own = ns.TrackerUI.ownLevel
	MailFrame:SetFrameLevel(5); Frame()
	eq(t:GetFrameLevel(), 15, "just in front of it")
	eq(ns.RowClicks.frame:GetFrameLevel(), 25, "its lines' buttons too")
	-- the bags clicked: over both; the mailbox clicked: both over the bags
	local bags = CreateFrame("Frame", "TestBags", UIParent); bags:SetFrameLevel(70); Frame()
	check(t:GetFrameLevel() < bags:GetFrameLevel(), "behind the bags brought to the front")
	MailFrame:SetFrameLevel(90); Frame()
	check(t:GetFrameLevel() > 90, "back in front with the mailbox")
	-- the modern window: its border 500 over it, deep in it; a panel shown later;
	-- what is hidden or on another layer does not count
	local border = CreateFrame("Frame", nil, CreateFrame("Frame", nil, MailFrame)); border:SetFrameLevel(590)
	local menu = CreateFrame("Frame", nil, MailFrame); menu:SetFrameStrata("DIALOG"); menu:SetFrameLevel(800)
	local panel = CreateFrame("Frame", nil, MailFrame); panel:SetFrameLevel(700); panel:Hide()
	border:SetFrameStrata("HIGH"); panel:SetFrameStrata("HIGH"); border.parent:SetFrameStrata("HIGH")
	WOW.now = WOW.now + 2; Frame()
	eq(t:GetFrameLevel(), 600, "over its border too")
	panel:Show(); WOW.now = WOW.now + 2; Frame()
	eq(t:GetFrameLevel(), 710, "and a panel shown since")
	panel:Hide(); border:Hide(); WOW.now = WOW.now + 2; Frame()
	-- a click on the tracker raises the mailbox; on the bags over it, not
	local raises, under = 0, bags
	MailFrame.Raise = function(self) raises = raises + 1; self:SetFrameLevel(200) end
	GetMouseFoci = function() return { under } end
	WOW.Fire("GLOBAL_MOUSE_DOWN", "LeftButton"); eq(raises, 0, "a click on the bags")
	under = t.gear; WOW.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
	check(raises == 1 and t:GetFrameLevel() == 210, "a click on the tracker: both to the front")
	under = CreateFrame("Button", nil, ns.RowClicks.frame); WOW.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
	eq(raises, 2, "on a line too")
	WOW.state.combat = true; WOW.Fire("GLOBAL_MOUSE_DOWN", "LeftButton"); MailFrame:SetFrameLevel(5); Frame(); WOW.state.combat = false
	check(raises == 2 and t:GetFrameLevel() == 210, "nothing in a fight")
	GetMouseFoci = nil
	-- no mode, the tracker floating: the same, it can be dragged there
	P.SetPreparing(nil); WOW.Advance(1)
	check(ns.TrackerUI.docked == nil, "not docked")
	eq(t:GetFrameStrata(), "DIALOG", "floating, no mode: over the mailbox")
	eq(t:GetFrameLevel(), own, "its own level again")
	P.SetPreparing(p.id); WOW.Advance(1)
	MailFrame:SetFrameStrata("MEDIUM"); ns.TrackerUI.Refresh()
	eq(t:GetFrameStrata(), "MEDIUM", "back")
	MailFrame:Hide(); WOW.Fire("MAIL_CLOSED"); WOW.Advance(1)
	Layers("MEDIUM", "anywhere else")
	AuctionHouseFrame:Show(); WOW.Fire("AUCTION_HOUSE_SHOW"); WOW.Advance(1)
	Layers("HIGH", "the auction house again")
	C.Open(ids[1], nil, true)

	-- the /prep window: over the tracker beside the auction house, only there
	local cfg, raised = ns.ConfigUI.Create(), 0
	cfg.Raise = function() raised = raised + 1 end
	cfg.search = cfg.search or CreateFrame("Frame", nil, cfg)
	cfg.about = cfg.about or CreateFrame("Frame", nil, cfg)
	local function Config(want, times, msg)
		eq(cfg:GetFrameStrata(), want, msg .. ": /prep"); eq(raised, times, msg .. ": times raised")
	end
	cfg:Hide()
	Config("MEDIUM", 0, "closed")
	cfg:Show()
	Config("HIGH", 1, "opened beside the auction house")
	ns.TrackerUI.Refresh(); WOW.Advance(3)
	Config("HIGH", 1, "refreshed: not raised again")
	Layers("HIGH", "/prep open")
	eq(cfg.search:GetFrameStrata(), "DIALOG", "the search over it"); eq(cfg.about:GetFrameStrata(), "DIALOG", "the version panel too")
	-- a help bubble and its veil: as the search, the veil over everything
	ns.Tips.Show(cfg, { { target = cfg, text = "tip", veil = true } })
	local tip = ns.Tips.box
	-- the game gives the window's layer to its children
	local set = cfg.SetFrameStrata
	cfg.SetFrameStrata = function(self, v)
		set(self, v)
		for _, c in ipairs({ cfg.search, cfg.about, tip, tip.veil }) do c:SetFrameStrata(v) end
	end
	AuctionHouseFrame:SetFrameStrata("DIALOG"); ns.TrackerUI.Refresh()
	eq(tip:GetFrameStrata(), "FULLSCREEN_DIALOG", "the tip over its veil"); eq(tip.veil:GetFrameStrata(), "FULLSCREEN_DIALOG", "the veil over all")
	ns.Tips.Hide()
	Config("DIALOG", 2, "an auction house higher")
	eq(cfg.search:GetFrameStrata(), "FULLSCREEN", "the search still over it"); eq(cfg.about:GetFrameStrata(), "FULLSCREEN", "the version panel still")
	AuctionHouseFrame:SetFrameStrata("MEDIUM"); ns.TrackerUI.Refresh()
	Config("HIGH", 3, "a low one again")
	eq(cfg.search:GetFrameStrata(), "DIALOG", "the search put back over it"); eq(tip:GetFrameStrata(), "DIALOG", "a tip without its veil too")
	cfg:Hide()
	Config("MEDIUM", 3, "closed again")
	cfg:Show()
	P.SetPreparing(nil); WOW.Advance(1)
	Config("MEDIUM", 4, "no longer preparing")
	P.SetPreparing(p.id); WOW.Advance(1)
	Config("HIGH", 5, "preparing, /prep already open")
	WOW.state.combat = true
	AuctionHouseFrame:Hide(); WOW.Fire("AUCTION_HOUSE_CLOSED"); WOW.Advance(1)
	Config("HIGH", 5, "closed in combat: unchanged")
	WOW.state.combat = false
	WOW.Fire("PLAYER_REGEN_ENABLED"); WOW.Advance(1)
	Config("MEDIUM", 5, "after the fight")
	MailFrame:Show(); WOW.Fire("MAIL_SHOW"); WOW.Advance(1)
	Config("MEDIUM", 5, "at the mailbox: as usual")
	MailFrame:Hide(); WOW.Fire("MAIL_CLOSED"); WOW.Advance(1)
	AuctionHouseFrame:Show(); WOW.Fire("AUCTION_HOUSE_SHOW"); WOW.Advance(1)
	Config("HIGH", 6, "the auction house opened after /prep")
	cfg:Hide()
	C.Open(ids[1], nil, true)

	-- dragged: where it is put, the tracker whole again
	f.GetLeft = function() return 1300 end
	f.GetTop = function() return 700 end
	f.scripts.OnDragStop(f)
	eq(ns.settings.craftPos[1], 1300, "its place remembered")
	check(not C.Docked(), "no longer under the tracker")
	ns.TrackerUI.Refresh()
	eq((Shown()), 20, "the tracker whole again")
	check(not t.scrollBar:IsShown(), "no scroll bar")
	-- its cog: under the tracker again, a size
	f.gear:Click()
	WOW.MenuClick("Under the tracker")
	check(ns.settings.craftPos == nil and C.Docked(), "under the tracker again")
	f.gear:Click()
	WOW.MenuClick("120%")
	eq(ns.settings.craftScale, 1.2, "its own size")
	eq(f:GetScale(), 1.2, "applied")
	-- closed: the tracker whole
	f:Hide()
	ns.TrackerUI.Refresh()
	eq((Shown()), 20, "closed: the tracker whole")
	-- its title: the addon's name, then this window
	check(f.name.text ~= nil, "the consumable as the title")
	-- how fresh the prices are
	C.Open(ids[1])
	check(f.sub.text:find("Auctionator"), "no Auctionator: says where prices come from")
	Auctionator = { API = { v1 = {
		GetAuctionPriceByItemID = function() return 1000 end,
		GetAuctionAgeByItemID = function() return 3 end,
	} } }
	C.Refresh()
	check(f.sub.text:find("3 days old"), "the scan's age: " .. f.sub.text)
	check(f.sub.text:find("^Prepared") and f.sub.text:find("Craft or buy"), "the addon and the feature: " .. f.sub.text)
	-- the quantity with the mouse wheel
	f.count:SetText("20")
	f.count.scripts.OnMouseWheel(f.count, 1)
	eq(f.count:GetText(), "21", "one more")
	IsShiftKeyDown = function() return true end
	f.count.scripts.OnMouseWheel(f.count, -1)
	eq(f.count:GetText(), "11", "ten less with Shift")
	IsShiftKeyDown = function() return false end
	-- totals rounded, a price of one to the copper
	check(not f.totals.buy.text:find("Copper"), "a total without copper: " .. f.totals.buy.text)
	check(f.buyPrice.text.text:find("Silver"), "a price of one to the silver at least")
	-- buy against craft: one up and green, the other down and red
	for _, fs in ipairs({ f.buyPrice.text, f.craftPrice.text, f.totals[1], f.totals[2], f.totals[3] }) do
		fs.GetStringWidth = function() return 60 end -- the coins as drawn
	end
	C.Refresh()
	local e = f.buyPrice.text.text .. f.craftPrice.text.text
	check(e:find("Arrow%-Up%-Up") and e:find("Arrow%-Down%-Up"), "both arrows on the price of one: " .. e)
	check(e:find("66dd66") and e:find("ff5555"), "the cheaper green, the dearer red")
	-- as prices: the cheaper down, green; the dearer up, red
	check(e:find("Arrow%-Down%-Up[^|]*77:255:77|t|cff66dd66") and e:find("Arrow%-Up%-Up[^|]*255:77:77|t|cffff5555"), "down green, up red: " .. e)
	local tb, tc = f.totals.buy.text, f.totals.craft.text
	check((tb:find("Arrow%-Up") and tc:find("Arrow%-Down")) or (tb:find("Arrow%-Down") and tc:find("Arrow%-Up")), "the totals too: " .. tb .. " / " .. tc)
	-- no longer preparing: no line, no tag
	ns.Presets.SetPreparing(nil); WOW.Advance(1); ns.TrackerUI.Refresh()
	check(not t.accent:IsShown() and not t.tag:IsShown(), "the buffs tracker: neither")
end
