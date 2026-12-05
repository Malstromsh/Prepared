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
	ns.TrackerUI.Refresh()
	local t = ShConsumsTracker
	check(t:IsShown(), "the tracker shows, the preset inactive here")
	check(t.sub.text:find("preparing"), "its title says preparing")
	local lines = {}
	for _, r in ipairs(t.rows) do if r:IsShown() and r.data then lines[r.data.id] = r end end
	check(lines[MONGOOSE] and lines[TITANS] and lines[STEW], "every line, all-ready ones too (only what needs a refresh ignored)")
	check(lines[MONGOOSE].right.text:find("12/20"), "count: " .. tostring(lines[MONGOOSE].right.text))
	check(lines[MONGOOSE].tall and lines[MONGOOSE].sub.text:find("3 from the bank") and lines[MONGOOSE].sub.text:find("2 from Mule")
		and lines[MONGOOSE].sub.text:find("3 to get"), "where from, under it: " .. tostring(lines[MONGOOSE].sub.text))
	check(not lines[TITANS].tall and lines[TITANS].right.text:find("2/2"), "a full one: one line")
	check(t.footer.text.text:find("1/3 ready"), "the summary: " .. tostring(t.footer.text.text))
	-- hovering a line: its tooltip, no error
	lines[MONGOOSE].scripts.OnEnter(lines[MONGOOSE])
	check(GameTooltip:IsShown(), "a line's tooltip")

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
