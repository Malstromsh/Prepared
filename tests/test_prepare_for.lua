-- Preparing another character's preset from this one (a bank character).
local MONGOOSE, TITANS, POISON = 13452, 13510, 2892

function RUN()
	login()
	local ns = ShConsums
	local P = ns.Presets
	-- Jaina, a warrior of the account, and its preset (made on it)
	ns.db.chars["Jaina-Bite"] = { name = "Jaina", realm = "Bite", faction = ns.char.faction, class = "WARRIOR", classID = 1,
		bags = { [MONGOOSE] = 10 }, bank = { [MONGOOSE] = 2 }, mail = {} }
	ns.db.chars["Other-Bite"] = { name = "Other", realm = "Bite", faction = ns.char.faction, class = "MAGE", classID = 8,
		bags = { [MONGOOSE] = 50 } }
	local raid = { id = 900, name = "Warrior raid", class = "WARRIOR", auto = true, cond = {}, items = {
		{ id = MONGOOSE, want = 20 }, { id = TITANS, want = 2 }, { id = POISON, want = 5 } }, creator = "Jaina-Bite" }
	table.insert(ns.db.presets, raid)
	check(not P.Visible(raid) and P.VisibleFor(raid, "Jaina-Bite"), "Jaina's preset, not this druid's")
	eq(#P.For("Jaina-Bite"), 1, "its presets")

	-- this character (the bank) has 3 Mongoose and a flask
	WOW.state.bags[MONGOOSE] = 3
	WOW.state.bags[TITANS] = 1

	-- the menu: Prepare for > Jaina > Warrior raid
	ns.ConfigUI.Show()
	ShConsumsConfig.presetBtn:Click()
	WOW.MenuClick("Warrior raid")
	eq(ns.char.preparing, 900, "preparing Jaina's preset")
	eq(P.PreparingFor(), "Jaina-Bite", "for Jaina")

	-- the rows: Jaina's bags and counts; its bank, then here, then the others
	local rows = {}
	for _, r in ipairs(P.Shopping(raid, "Jaina-Bite")) do rows[r.id] = r end
	local m = rows[MONGOOSE]
	check(m.bags == 10 and m.need == 10 and m.fromBank == 2 and m.fromHere == 3 and m.fromAlts == 5 and m.toGet == 0,
		"Mongoose: 10 in Jaina's bags, 2 its bank, 3 here, 5 from Other")
	check(rows[TITANS].fromHere == 1 and rows[TITANS].toGet == 1, "Titans: 1 here, 1 to get")
	check(rows[POISON] == nil, "a rogue's poison left out for a warrior")
	local how = {}
	for _, h in ipairs(P.HowToGet(m)) do how[#how + 1] = h[3] end
	eq(table.concat(how, ", "), "2 bank, 3 here, 5 Other", "short where from")

	-- the tracker
	ns.settings.placement = "float"; ns.TrackerUI.Place()
	ns.TrackerUI.Refresh()
	local t = ShConsumsTracker
	check(t.sub.text:find("preparing for Jaina"), "title: " .. tostring(t.sub.text))

	-- the cross on the tracker stops it
	check(t.stopPrep:IsShown(), "a stop cross on the tracker")
	t.stopPrep:Click()
	check(ns.char.preparing == nil and not t.stopPrep:IsShown(), "stopped from the tracker")

	-- this character has no preset: the welcome lists the others' presets
	ns.ConfigUI.selected = nil
	ns.ConfigUI.Refresh()
	local w = ShConsumsConfig.welcome
	check(w.prep:IsShown() and w.title.text == "No preset on this character", "the bank character's page")
	local btn
	for _, b in ipairs(w.prep.buttons) do if b:IsShown() and b.text:find("Warrior raid") then btn = b end end
	check(btn ~= nil, "a button per preset of another character")
	btn:Click()
	check(ns.char.preparing == 900 and P.PreparingFor() == "Jaina-Bite", "one click prepares it")

	-- this character's own Prepare button prepares its own instead
	local mine = P.New("Mine")
	P.AddItem(mine, MONGOOSE).want = 1
	ns.ConfigUI.selected = mine.id
	ns.ConfigUI.Refresh()
	check(ShConsumsConfig.shopOpen.text:find("Prepare$"), "own preset: Prepare, not Stop")
	ShConsumsConfig.shopOpen:Click()
	check(ns.char.preparing == mine.id and P.PreparingFor() == nil, "now its own")
end
