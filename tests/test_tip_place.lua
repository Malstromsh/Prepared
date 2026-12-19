-- The tooltips of what is at the bottom of a window (the editor's footer, the
-- tracker's, Craft or buy's searches): above the element, from its left edge.
local MONGOOSE = 13452

function SETUP()
	WOW.state.bags[MONGOOSE] = 5
end

function RUN()
	login()
	local ns = ShConsums
	local p = ns.Presets.New("Raid")
	ns.Presets.AddItem(p, MONGOOSE)
	p.auto = true
	ns.Presets.Changed(); WOW.Advance(1)
	ns.Commands.Run("")
	local f, t = ShConsumsConfig, ns.TrackerUI.frame
	ns.ConfigUI.selected = p.id
	ns.ConfigUI.Refresh()

	local owner, anchor
	GameTooltip.SetOwner = function(_, o, a) owner, anchor = o, a; GameTooltip:SetPoint("TOP", o, "BOTTOM") end
	local function Above(b, what)
		owner, anchor = nil, nil
		GameTooltip:Hide()
		b.scripts.OnEnter(b)
		check(GameTooltip:IsShown() and owner == b and anchor == "ANCHOR_NONE", what .. ": placed by hand, shown")
		local at = GameTooltip.points.BOTTOMLEFT
		check(at and at[2] == b and at[3] == "TOPLEFT" and at[4] == 0 and at[5] > 0, what .. ": above, from its left edge")
		check(not GameTooltip.points.TOP, what .. ": no other anchor left")
	end
	for _, key in ipairs({ "buff", "death", "hour" }) do Above(f.cost[key], "the cost, " .. key) end
	Above(f.bags, "the bags")
	Above(f.shopOpen, "Prepare")
	Above(f.grip, "the resize grip")
	Above(f.order, "the order's tab")

	ns.TrackerUI.footerAction = "prepare"
	Above(t.prepBtn, "the tracker's Prepare")
	Above(t.listBtn, "its Auctionator list")
	Above(t.mailBtn, "its Fill mail")

	ns.CraftUI.Open(MONGOOSE)
	Above(ns.CraftUI.frame.searchItem, "Craft or buy: Search")
	Above(ns.CraftUI.frame.searchReagents, "Craft or buy: Search reagents")
end
