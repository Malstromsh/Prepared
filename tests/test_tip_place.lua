-- The tooltips of each window of the addon: beside it, not over it (W.TipOpen). No
-- frame has a rect here: the window's right edge is the place asked for; the
-- sides, the scales and the neighbours are in test_tooltip.lua.
local MONGOOSE = 13452

function SETUP()
	WOW.UseBags({ [0] = 8, [1] = 8, [-1] = 8 })
	WOW.items[MONGOOSE] = { name = "Elixir of the Mongoose", stack = 20 }
end

function RUN()
	BankFrame, MailFrame = CreateFrame("Frame", "BankFrame"), CreateFrame("Frame", "MailFrame")
	login()
	local ns = ShConsums
	ns.TrackerUI.Place()
	WOW.slots[0][1] = { MONGOOSE, 20 }
	WOW.Fire("BAG_UPDATE_DELAYED")
	local p = ns.Presets.New("Raid")
	ns.Presets.AddItem(p, MONGOOSE).want = 5
	p.items[1].light = true
	p.auto = true
	ns.Presets.Changed(); WOW.Advance(1)
	ns.Commands.Run("")
	local f, t, C = ShConsumsConfig, ns.TrackerUI.frame, ns.ConfigUI
	C.selected = p.id
	C.Refresh()

	local owner, anchor
	GameTooltip.SetOwner = function(_, o, a) owner, anchor = o, a; GameTooltip:SetPoint("TOP", o, "BOTTOM") end
	local function Beside(window, b, what)
		owner, anchor = nil, nil
		GameTooltip:Hide()
		b.scripts.OnEnter(b)
		check(GameTooltip:IsShown() and owner == b and anchor == "ANCHOR_NONE", what .. ": placed by hand, shown")
		local n = 0
		for _ in pairs(GameTooltip.points or {}) do n = n + 1 end
		local at = (GameTooltip.points or {}).TOPLEFT
		check(n == 1 and at and at[2] == window and at[3] == "TOPRIGHT" and at[4] > 0, what .. ": beside its window")
	end
	local function None(b, what)
		GameTooltip:Hide()
		if b.scripts.OnEnter then b.scripts.OnEnter(b) end
		check(not GameTooltip:IsShown(), what .. ": no tooltip")
	end

	-- the editor
	local row = C.itemRows[1]
	for what, b in pairs({ ["the costs"] = f.cost, ["the bags"] = f.bags, ["Prepare"] = f.shopOpen, ["the resize grip"] = f.grip,
		["the order's tab"] = f.order, ["the icon"] = f.presetIcon, ["Auto"] = f.mode.auto, ["the activation"] = f.activation,
		["the link"] = f.linkBtn, ["the stats"] = f.statsInfo, ["the search"] = f.itemBox, ["the scale"] = f.sizeSlider.slider,
		["a line"] = row.hover, ["Light"] = row.lightPill, ["the count"] = row.want, ["+"] = row.plus }) do Beside(f, b, what) end
	None(f.presetBtn, "the presets' menu"); None(f.versionBtn, "the title")
	ns.Presets.SetPreparing(p.id); WOW.Advance(1)
	None(f.shopOpen, "Stop preparing")
	ns.Presets.SetPreparing(nil); WOW.Advance(1)
	ns.OrderUI.Toggle()
	check(f.tipSide == "near" and ns.OrderUI.drawer.tipSide == "left", "the nearest side, one only for the drawer")
	Beside(f, ns.OrderUI.drawer.icons[1], "an icon of the order")
	Beside(f, ns.OrderUI.drawer.lightBtn, "its light mode")

	-- its Settings and Raid buffs tabs
	local o, r = C.options, C.raidOptions
	for what, b in pairs({ ["an (i)"] = o.rebuffHelp, ["a box"] = o.compact, ["Hide in combat"] = o.hideInCombat,
		["Show title"] = o.showTitle, ["a key"] = o.bindKey, ["Show when solo"] = r.solo }) do Beside(f, b, what) end
	check(#o.rebuffHelp.lines <= 3 and #o.craftHelp.lines <= 3 and #o.transferHelp.lines <= 3, "three sentences at most")
	-- short enough to be read: a line each, two for a setting
	for _, b in ipairs({ o.generalHelp, o.trackerHelp, o.rebuffHelp, o.craftHelp, o.transferHelp }) do
		for _, line in ipairs(b.lines) do check(#line <= 90, "a short line in an (i): " .. line) end
	end
	for _, text in ipairs({ C.UPCOMING_TEXT, C.HEADER_TEXT, ns.TrackerUI.CLICK_THROUGH_TEXT }) do
		check(#text <= 90, "a setting's tooltip in one short line: " .. text)
	end
	C.SelectPage(2)
	Beside(f, r.blessings[1], "a blessing")
	eq(GameTooltip.text, "Drag: reorder.", "what does not show: the drag")
	C.SelectPage(1)

	-- the tracker
	ns.TrackerUI.footerAction = "prepare"
	local line
	for _, r in ipairs(t.rows) do if r:IsShown() and r.data and r.data.id == MONGOOSE then line = r end end
	for what, b in pairs({ ["Prepare"] = t.prepBtn, ["the Auctionator list"] = t.listBtn, ["a line"] = line }) do
		Beside(t, b, "tracker: " .. what)
	end
	ns.TrackerUI.footerAction = "stop"
	None(t.prepBtn, "Stop preparing"); None(t.titleHit, "the tracker's title")
	-- a cog needs no name: its menu starts with Settings
	None(t.gear, "the tracker's cog")
	Beside(t, t.lightBtn, "its light mode")

	-- the rebuff button
	local R = ns.Rebuff.frame
	Beside(R, ns.Rebuff.button, "the rebuff button"); Beside(R, R.header, "its bar"); None(R.header.gear, "its cog")
	GameTooltip.NumLines = function() return 0 end
	None(ns.Rebuff.button, "nothing to say")
	GameTooltip.NumLines = nil

	-- Craft or buy
	ns.CraftUI.Open(MONGOOSE)
	local craft = ns.CraftUI.frame
	for what, b in pairs({ ["the quantity"] = craft.count, ["a reagent"] = craft.reagents[1].hit, ["the craft price"] = craft.craftPrice }) do
		Beside(craft, b, what)
	end
	None(craft.gear, "its cog"); None(craft.searchItem, "Search"); None(craft.searchReagents, "Search reagents"); None(craft.max, "Make all")

	-- the Bank / Mail window, the mails' summary
	WOW.Bank(true); WOW.Advance(1); ns.TransferUI.Open(); WOW.Advance(1)
	local bank = ns.TransferUI.frame
	for what, b in pairs({ ["Store all"] = bank.all, ["a line"] = bank.rows[1], ["Minimize"] = bank.min }) do Beside(bank, b, "Bank: " .. what) end
	None(bank.extra, "Store extra, with room")
	WOW.Bank(false); WOW.Mail(true); WOW.Advance(1); ns.TransferUI.Open(); WOW.Advance(1)
	Beside(bank, bank.extra, "Mail: Send extra")
	bank.extra:Click(); WOW.Advance(1)
	Beside(PreparedSend, PreparedSend.attach, "Attach only")
end
