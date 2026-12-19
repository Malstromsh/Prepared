-- Putting away a preset: the tracker lists what the bags still hold of it.
local MONGOOSE, TITANS, STONE = 13452, 13510, 5512

function RUN()
	login()
	local ns = ShConsums
	local P, t = ns.Presets, ShConsumsTracker
	ns.settings.placement = "float"; ns.TrackerUI.Place()
	local p = P.New("Raid")
	p.cond = { instance = { raid = true } } -- not active in town
	P.AddItem(p, MONGOOSE).want = 20
	P.AddItem(p, TITANS).want = 2
	P.Changed()
	local function Bags(m, f) WOW.state.bags[MONGOOSE], WOW.state.bags[TITANS] = m, f; WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Advance(2) end
	WOW.Advance(5)

	-- from the editor's footer, beside Prepare
	ns.ConfigUI.Show(); ns.ConfigUI.selected = p.id; ns.ConfigUI.Refresh()
	local f = ShConsumsConfig
	check(f.awayOpen:IsShown() and not f.awayOpen:IsEnabled(), "nothing in the bags: greyed")
	f.awayOpen.scripts.OnEnter(f.awayOpen)
	Bags(7, 3); ns.ConfigUI.Refresh()
	check(f.awayOpen:IsEnabled() and f.awayOpen.label == "Put away", "with something: on")
	f.awayOpen:Click(); WOW.Advance(1)
	eq(P.PuttingAway(), p, "putting it away")
	eq(f.awayOpen.label, "Stop putting away", "its button stops")
	eq(f.statePill.text.text, "Putting away", "the state says so")

	-- the tracker: the preset, what is left, where to; under the count too
	check(t:IsShown() and t.title.text == "Raid" and t.sub.text:find("putting away", 1, true), "the tracker, the preset inactive here")
	local function Line(id) for _, r in ipairs(t.rows) do if r:IsShown() and r.data and r.data.id == id then return r end end end
	check(Line(MONGOOSE).right.text:find("x7", 1, true) and Line(TITANS).right.text:find("x3", 1, true), "what is left")
	check(Line(MONGOOSE).sub.text:find("bank", 1, true), "where it goes")
	Line(MONGOOSE).scripts.OnEnter(Line(MONGOOSE))
	check(t.footer.text.text:find("2 to put away", 1, true) and t.prepBtn.text:find("Stop putting away", 1, true), "the footer")
	local why = select(2, ns.Rebuff.Next())
	eq(why, "preparing", "the rebuff button waits")
	-- no shop, no move by a click on a line
	eq(ns.TransferUI.Takes(Line(MONGOOSE).data), nil, "a click on a line: nothing")

	-- one mode at a time
	P.SetPreparing(p.id)
	check(P.Preparing() == p and not P.PuttingAway(), "preparing stops it")
	P.SetPuttingAway(p.id)
	check(P.PuttingAway() == p and not P.Preparing() and ns.char.preparing == nil, "and the other way")

	-- hidden in a fight (the option), back after
	WOW.state.combat = true; WOW.Fire("PLAYER_REGEN_DISABLED"); WOW.Advance(1)
	check(not t:IsShown(), "hidden in a fight")
	WOW.state.combat = false; WOW.Fire("PLAYER_REGEN_ENABLED"); WOW.Advance(3)
	check(t:IsShown(), "back after it")
	Bags(0, 3)
	check(not Line(MONGOOSE) and Line(TITANS), "one gone")
	Bags(0, 0)
	eq(P.PuttingAway(), nil, "nothing left: ends by itself")
	eq(#WOW.chat, 0, "without a word")
	Bags(1, 0); P.SetPuttingAway(p.id); ns.TrackerUI.Refresh()
	t.prepBtn:Click()
	eq(P.PuttingAway(), nil, "Stop putting away")

	-- a disabled consumable, a healthstone: not in the list
	p.items[2].off = true
	p.items[3] = { id = STONE, want = 1 }
	WOW.state.bags[STONE] = 1; Bags(1, 1)
	eq(#P.InBags(p), 1, "neither disabled nor conjured")
	p.items[2].off, p.items[3] = nil, nil; P.Changed()

	-- entering an instance stops it; started inside, it stays
	P.SetPuttingAway(p.id)
	WOW.GoTo(1427, { id = 409, name = "Molten Core", type = "raid", max = 40 }); WOW.Advance(1)
	eq(P.PuttingAway(), nil, "an instance entered")
	P.SetPuttingAway(p.id); WOW.Fire("ZONE_CHANGED"); WOW.Advance(1)
	eq(P.PuttingAway(), p, "started in the raid: kept")
	WOW.GoTo(1427, nil); WOW.Advance(1)
	eq(P.PuttingAway(), p, "and on the way out")
	P.SetPuttingAway(nil)

	-- the tracker's footer, beside Prepare, in a capital
	p.cond = {}; P.Force(p.id)
	ns.TrackerUI.Refresh()
	check(not t.awayBtn:IsShown(), "not outside")
	WOW.maps[1453] = { "Stormwind City", 3, 1415 }; WOW.GoTo(1453); ns.TrackerUI.Refresh()
	check(t.prepBtn:IsShown() and t.awayBtn:IsShown(), "both")
	Bags(20, 2); ns.TrackerUI.Refresh()
	check(not t.prepBtn:IsShown() and t.awayBtn:IsShown(), "all there: Put away alone")
	t.awayBtn.scripts.OnEnter(t.awayBtn)
	t.awayBtn:Click(); WOW.Advance(1)
	eq(P.PuttingAway(), p, "from the tracker")
	check(not t.awayBtn:IsShown(), "then Stop alone")
end
