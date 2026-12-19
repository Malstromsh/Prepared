-- The layout follows the width of the texts (the default font is wider than
-- Arial Narrow): a long name is cut, nothing is written over its neighbour.
local DUMPLINGS, STAG_STEAK, STAG_MEAT, SOOTHING = 20452, 250071, 5471, 3713
local FREE_ACTION, OIL, FISH = 5634, 6370, 6358
local MONGOOSE, WEIGHTSTONE = 13452, 12643
local NARROW, WIDE = 4, 7 -- a character's width

function RUN()
	login()
	local ns = ShConsums
	local C, T, P = ns.CraftUI, ns.TrackerUI, ns.Presets
	local prices = { [DUMPLINGS] = 12345, [STAG_STEAK] = 1234567, [STAG_MEAT] = 200, [OIL] = 300, [FISH] = 1, [3820] = 400, [MONGOOSE] = 18300 }
	Auctionator = { API = { v1 = {
		GetAuctionPriceByItemID = function(_, id) return prices[id] end,
		GetVendorPriceByItemID = function(_, id) return ({ [SOOTHING] = 144, [3371] = 4, [3372] = 36 })[id] end,
	} } }
	C_Item.GetItemNameByID = function(id) return "A consumable with a long name " .. id end

	-- Craft or buy, "Same buff": three columns apart from each other, under
	-- their headers, the name stopped before the first
	WOW.state.bags[STAG_MEAT] = 281
	for _, char in ipairs({ NARROW, WIDE }) do
		WOW.charWidth = char
		C.Open(DUMPLINGS)
		local f = C.frame
		local left = {} -- where each column starts, from the window's left
		for j = 1, 3 do
			local stop = f.sameHead[j].points.TOPRIGHT[4]
			left[j] = stop - f.sameHead[j]:GetStringWidth()
			for _, b in ipairs(f.same) do
				if b:IsShown() then
					eq(b.cols[j].points.RIGHT[4] + 10, stop, "the numbers under their header")
					left[j] = math.min(left[j], stop - b.cols[j]:GetStringWidth())
				end
			end
			if j > 1 then check(left[j] >= f.sameHead[j - 1].points.TOPRIGHT[4] + 8, "column " .. j .. " apart, at " .. char) end
		end
		for _, b in ipairs(f.same) do
			if b:IsShown() then check(b.name.points.RIGHT[4] + 10 <= left[1] - 8, "the name stops before the prices, at " .. char) end
		end
		check(f.sameTitle.points.TOPRIGHT[4] <= left[1] - 8, "the block's title too")
	end

	-- a reagent made itself: its note on its own lines, the window taller
	C.Open(FREE_ACTION, 20)
	local f = C.frame
	local line = f.reagents[1]
	check(line.right.text:find("have 0|r$"), "the oil's line as any other: " .. line.right.text)
	check(line.note:IsShown() and line.note.text:find("40 to make from bought"), "the note: " .. tostring(line.note.text))
	check(line.note.points.TOPLEFT[4] > 10 and line.note.points.TOPLEFT[4] + line.note:GetWidth() <= f:GetWidth() - 10, "indented, within the window")
	check(line.note.points.TOPLEFT[5] < line.left.points.TOPLEFT[5], "under the oil's line")
	local one = f:GetHeight()
	line.note.GetStringHeight = function() return 36 end
	C.Refresh()
	check(f:GetHeight() >= one + 20, "wrapped on three lines: the window taller")
	check(f.reagents[2].left.points.TOPLEFT[5] <= line.note.points.TOPLEFT[5] - 36, "the next reagent under the note")
	C.Open(DUMPLINGS)
	check(not line.note:IsShown(), "no note left on another consumable")

	-- the prices to choose from, the quantity and its button, the totals, the
	-- hammers: nothing over its neighbour at the narrowest, whatever the font
	local function Drawn(fs) -- as the game draws it: an icon is 12 wide
		fs.GetStringWidth = function(self)
			local icons
			local text = (self.text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
			text, icons = text:gsub("|T.-|t", "")
			text = text:gsub("[\128-\191]", "") -- an accent: one character
			return #text * WOW.charWidth + icons * 12
		end
	end
	for j = 1, 3 do Drawn(f.totals[j]); Drawn(f.totHead[j]) end
	Drawn(f.each); Drawn(f.buyPrice.text); Drawn(f.craftPrice.text)
	prices[FREE_ACTION], prices[OIL], prices[FISH] = 12345, 3000, 900
	local place = C.Place
	C.Place = function() f:SetWidth(300); C.Refresh() end
	for _, words in ipairs({ { "Quantity", "Each", "Make all" }, { "Quantite", "A l'unite", "Le maximum faisable" } }) do
		f.countLabel:SetText(words[1]); f.each:SetText(words[2])
		rawset(ns.L, "Make all", words[3])
		for _, char in ipairs({ NARROW, 6, WIDE }) do
			WOW.charWidth = char
			for _, count in ipairs({ 1, 20, 9999 }) do
				local at = words[3] .. ", " .. count .. " at " .. char
				C.Open(FREE_ACTION, count)
				local label = f.each:IsShown() and f.each:GetStringWidth() + 8 or 0
				check(label + f.buyPrice:GetWidth() + 4 + f.craftPrice:GetWidth() <= 280, "the prices on one line: " .. at .. " " .. label + f.buyPrice:GetWidth() + 4 + f.craftPrice:GetWidth())
				for _, b in ipairs({ f.buyPrice, f.craftPrice }) do
					check(b:GetWidth() >= b.text:GetStringWidth() + 8, "a price within its button: " .. at)
				end
				check(f.craftPrice.text.text:find(" crafts$"), "its crafts always there: " .. at)
				check(10 + f.countLabel:GetStringWidth() + 10 + f.count:GetWidth() + 8 + f.max:GetWidth() <= 290, "the button after the quantity: " .. at)
				local x = 10
				for j = 1, 3 do
					local right = f.totals[j].points.TOPRIGHT[4]
					eq(f.totHead[j].points.TOPRIGHT[4], right, "a total under its header: " .. at)
					for _, t in ipairs({ f.totHead[j], f.totals[j] }) do check(right - t:GetStringWidth() >= x, "total " .. j .. " clear: " .. at) end
					x = right + 6
				end
				check(x - 6 <= 290.01, "the last one within the window: " .. at)
			end
		end
	end
	rawset(ns.L, "Make all", nil)
	-- the hammer at the end of the line, every text stopped before it
	local way = f.reagents[1].way
	check(way:IsShown() and way.points.TOPRIGHT[4] == -10, "the oil's hammer at the right edge")
	for i = 1, 3 do check(f.reagents[i].right.points.TOPRIGHT[4] <= -10 - way:GetWidth() - 4, "the texts stop before it") end
	check(f.reagents[1].hit.points.RIGHT[4] <= -10 - way:GetWidth(), "the line's tooltip too")
	C.Place = place
	f:Hide()

	-- the tracker: each name stopped before the text on its right
	ns.settings.placement = "float"; T.Place()
	ns.Look().onlyDue = false
	local p = P.New("Raid")
	p.cond = {}
	P.AddItem(p, MONGOOSE).want = 20
	P.AddItem(p, WEIGHTSTONE).want = 20
	ns.char.forced = nil
	local rows = { { id = WEIGHTSTONE, state = "unfit", unfit = "weapon", bags = 3, entry = { want = 5 } },
		{ id = MONGOOSE, state = "missing", bags = 1, entry = { want = 20 } },
		{ id = MONGOOSE, state = "stock", bags = 0, entry = { want = 20 } },
		{ id = MONGOOSE, state = "active", expires = WOW.now + 3000, duration = 3600, bags = 1, entry = { want = 20 } } }
	local real = ns.Tracker.Rows
	ns.Tracker.Rows = function() return rows end
	for _, char in ipairs({ NARROW, WIDE }) do
		WOW.charWidth = char
		T.Refresh()
		local seen = 0
		for _, row in ipairs(T.rows) do
			if row:IsShown() and row.data then
				seen = seen + 1
				check(-row.name.points.RIGHT[4] >= row.right:GetStringWidth() + 4, "the name stops before " .. row.right.text .. ", at " .. char)
			end
		end
		eq(seen, 4, "four lines")
		eq(T.rows[1].name.points.RIGHT[4], 0, "a header: the whole line")
	end
	-- a timer growing wider between two redraws: the name gives way
	local timed
	for _, row in ipairs(T.rows) do if row.timed and row:IsShown() then timed = row end end
	local before = timed.name.points.RIGHT[4]
	local format = ns.Tracker.FormatLeft
	ns.Tracker.FormatLeft = function() return "a wider time" end
	T.nextChange = WOW.now + 100
	T.Tick()
	check(timed.name.points.RIGHT[4] < before and -timed.name.points.RIGHT[4] >= timed.right:GetStringWidth() + 4, "a wider time: the name cut more")
	-- narrower: the name stays (no work each second)
	local room = timed.name.points.RIGHT
	ns.Tracker.FormatLeft = function() return "1s" end
	T.Tick()
	check(timed.name.points.RIGHT == room, "a narrower time: nothing moved")
	ns.Tracker.FormatLeft, ns.Tracker.Rows = format, real

	-- preparing: the button at the bottom right, beside Stop preparing, the
	-- summary over the whole width above, whatever the font and the width set
	local t = T.frame
	local set = ns.Look().width
	t.prepBtn.GetWidth = function() return 17 * WOW.charWidth + 34 end -- the purse as drawn
	local function Bottom(btn, what)
		local pt = btn.points.TOPRIGHT
		check(btn:IsShown() and pt[2] == t.footer and pt[5] == t.prepBtn.points.TOPLEFT[5] - 1, what .. ": on Stop preparing's line, right")
		check(t.footer:GetWidth() >= t.prepBtn:GetWidth() + btn:GetWidth() + 6, what .. ": both fit")
		local text = t.footer.text
		check(text.points.RIGHT[2] == t.footer and text.points.RIGHT[4] == 0, what .. ": the summary's whole width")
		check(text:GetStringWidth() <= t.footer:GetWidth(), what .. ": the summary on one line")
	end
	for _, width in ipairs({ 150, set, 360 }) do
		ns.Look().width = width
		for _, char in ipairs({ NARROW, WIDE, 10 }) do
			WOW.charWidth = char
			P.SetPreparing(p.id); WOW.Advance(1); T.Refresh()
			Bottom(t.listBtn, "the list, " .. width .. " wide, at " .. char)
			for _, row in ipairs(T.rows) do
				if row:IsShown() and row.prepCols then
					check(row.right.points.RIGHT[4] - row.right:GetStringWidth() >= row.name.points.RIGHT[4], "the count clear of the name")
				end
			end
			P.SetPreparing(nil); WOW.Advance(1); T.Refresh()
			eq(t:GetWidth(), width, "stopped: the width set")
		end
	end
	ns.Look().width = set
	-- the mail to another character: the same place
	ns.db.chars["Mule-Bite"] = { faction = ns.char.faction, realm = "Bite", name = "Mule", class = "DRUID", classID = 11, bags = {}, bank = {}, mail = {} }
	local plan = ns.MailPrep.Plan
	ns.MailPrep.Plan = function() return { { id = MONGOOSE, n = 1 } }, "Mule-Bite", 0 end
	P.SetPreparing(p.id, "Mule-Bite")
	ns.Stock.mailOpen = true
	T.Refresh()
	Bottom(t.mailBtn, "the mail")
	check(not t.listBtn:IsShown(), "one button")
	ns.Stock.mailOpen, ns.MailPrep.Plan = false, plan
	P.SetPreparing(nil)

	-- the version: the window's title bar, the tracker title's tooltip
	ns.ConfigUI.Show()
	eq(ShConsumsConfig.version.text, "v" .. ns.VERSION, "in the window")
	local said
	local add = GameTooltip.AddLine
	GameTooltip.AddLine = function(_, text) if tostring(text):find(ns.VERSION, 1, true) then said = true end end
	t.titleHit.scripts.OnEnter(t.titleHit)
	GameTooltip.AddLine = add
	check(said, "in the tracker title's tooltip")
end
