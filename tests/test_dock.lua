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
