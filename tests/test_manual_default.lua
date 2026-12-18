-- Flasks and Blasted Lands consumables: Manual as they are added, the
-- migration of the ones turned off, and the help bubble (once per account).
local TITANS, SUPREME, RESIST, MONGOOSE, RUM = 13510, 13512, 13513, 13452, 21151
local ROIDS, LUNG, SCORPOK, CORTEX, GIZZARD = 8410, 8411, 8412, 8423, 8424
local BLASTED = { ROIDS, LUNG, SCORPOK, CORTEX, GIZZARD }

function SETUP()
	-- presets from before: two flasks off, one in use, the two kinds mixed
	ShConsumsDB = { nextId = 5, settings = { betaSeen = true, tipsSeen = true }, presets = {
		{ id = 1, name = "Off", class = "DRUID", auto = true, cond = {}, items = {
			{ id = MONGOOSE, want = 5, off = true }, { id = TITANS, want = 2, off = true }, { id = SUPREME, want = 2, off = true },
			{ id = ROIDS, want = 1, off = true }, { id = GIZZARD, want = 1, off = true } } },
		{ id = 2, name = "In use", class = "DRUID", auto = true, cond = {}, items = { { id = TITANS, want = 2 }, { id = SCORPOK, want = 1 } } },
		{ id = 3, name = "Spare", class = "MAGE", auto = true, cond = {}, items = { { id = TITANS, want = 2 }, { id = SUPREME, want = 2, off = true } } },
		{ id = 4, name = "Nothing", class = "DRUID", auto = true, cond = {}, items = { { id = MONGOOSE, want = 5 } } },
	} }
end

local ns, P, C, f, p
local function Entry(q, id) for _, e in ipairs(q.items) do if e.id == id then return e end end end
local function Line(id) for _, row in ipairs(C.itemRows) do if row:IsShown() and row.id == id then return row end end end
local function Open() if f then f:Hide() end; C.Show(); f = C.frame; WOW.Advance(1) end
local function Bubble() return ns.Tips.Shown() and ns.Tips.box.veil:IsShown() end
-- as on an account that has not seen it, nothing on screen
local function Unseen()
	ns.Tips.Hide()
	ns.settings.manualTipSeen, ns.db.manualMoved, C.manualDue = nil, nil, nil
end
local function Fresh(name) p = P.New(name); C.selected = p.id; C.Refresh(); return p end

function RUN()
	login()
	ns = ShConsums
	P, C = ns.Presets, ns.ConfigUI

	-- 1. the migration
	local off, used, spare = P.Get(1), P.Get(2), P.Get(3)
	for _, id in ipairs({ TITANS, SUPREME, ROIDS, GIZZARD }) do
		check(not Entry(off, id).off and Entry(off, id).manual, "off: on and Manual, " .. id)
	end
	check(Entry(off, MONGOOSE).off and not Entry(off, MONGOOSE).manual, "another consumable stays off")
	check(not Entry(used, TITANS).manual and not Entry(used, SCORPOK).manual, "in use: left to the button")
	check(not Entry(spare, TITANS).manual and not Entry(spare, SUPREME).off and Entry(spare, SUPREME).manual,
		"one of an or group in use: the other moves too")
	-- what lets them all move: two that clash are always an or group
	local all = {}
	for id in pairs(ns.Catalog.byId) do if ns.Catalog.ManualByDefault(id) then all[#all + 1] = id end end
	check(#all >= 13, "the flasks and the Blasted Lands: " .. #all)
	for _, a in ipairs(all) do
		for _, b in pairs(ns.Catalog.byId) do
			if a ~= b.id and P.Clash({ id = a }, { id = b.id }) then
				check(ns.Catalog.SameGroup(ns.Catalog.Get(a), b), "an or group: " .. a .. " and " .. b.id)
			end
		end
	end
	eq(#ns.db.manualMoved, 5, "kept for the bubble")
	Entry(off, TITANS).off = true
	P.OnLogin()
	check(Entry(off, TITANS).off, "once: turned off again, it stays off")
	Entry(off, TITANS).off = nil

	-- 2. the bubble, at the first opening after it
	C.selected = 1
	Open()
	check(Bubble(), "the bubble, the rest darkened")
	local text = ns.Tips.box.text.text
	check(text:find("never used by the rebuff button", 1, true) and text:find("by default", 1, true) and text:find("click Manual", 1, true), "what it does, why, how to remove it")
	local plain = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	check(plain:find("\nOff: " .. table.concat({ ns.Catalog.Name(TITANS), ns.Catalog.Name(SUPREME), ns.Catalog.Name(ROIDS), ns.Catalog.Name(GIZZARD) }, ", ") .. "\n", 1, true),
		"a line per preset: " .. plain)
	check(plain:find("\nSpare: " .. ns.Catalog.Name(SUPREME) .. "\n", 1, true), "another class's too")
	check(not plain:find("In use:", 1, true) and not plain:find("Nothing:", 1, true), "not the others")
	check(plain:find("untick Enabled", 1, true), "how to go back")
	eq(ns.Tips.current.target, Line(TITANS), "on the first line moved")
	eq(ns.Tips.box.arrow.point[2], Line(TITANS).manualPill, "the arrow on its Manual pill")
	-- a fight: gone, still to read
	WOW.state.combat = true; WOW.Fire("PLAYER_REGEN_DISABLED")
	check(not ns.Tips.Shown() and not ns.Tips.box.veil:IsShown(), "a fight closes it")
	Open()
	check(not ns.Tips.Shown(), "never in a fight")
	WOW.state.combat = false; WOW.Fire("PLAYER_REGEN_ENABLED"); WOW.Advance(1)
	Open()
	check(Bubble() and not ns.settings.manualTipSeen, "back at the next opening")
	local veil, passed = ns.Tips.box.veil, nil
	function veil:SetPropagateKeyboardInput(on) passed = on end
	veil.scripts.OnKeyDown(veil, "W")
	check(Bubble() and passed == true, "the other keys go on to the game")
	veil.scripts.OnKeyDown(veil, "ESCAPE")
	check(not ns.Tips.Shown() and not veil:IsShown() and passed == false and f:IsShown(), "Escape closes it, not the window")
	check(ShConsumsDB.settings.manualTipSeen and ShConsumsDB.manualMoved == nil, "seen, for the account")
	Open()
	check(not ns.Tips.Shown(), "not twice")

	-- 3. each way in
	Fresh("Ways")
	check(P.AddItem(p, TITANS).manual and not P.AddItem(p, MONGOOSE).manual, "added: Manual, the others not")
	for _, id in ipairs(BLASTED) do check(P.AddItem(p, id).manual, "Blasted Lands: " .. id) end
	WOW.Advance(1); Line(TITANS).manualPill:Click(); WOW.Advance(1)
	check(not Entry(p, TITANS).manual, "taken off by the pill")
	P.AddItem(p, TITANS)
	P.ImportWowSims(p, { items = { { TITANS }, { SUPREME } } })
	check(not Entry(p, TITANS).manual, "nothing puts it back")
	P.OnLogin(); P.Changed(); WOW.Advance(1)
	check(not Entry(p, TITANS).manual, "nor a login")
	check(Entry(p, SUPREME).manual, "From WoWSims: Manual")
	WOW.cursorItem = TITANS
	Fresh("Drop"); C.DropCursorItem()
	check(Entry(p, TITANS).manual, "dropped from the bags")
	-- the line's menu
	local function Pick(id, under)
		Line(id).hover.scripts.OnMouseUp(Line(id).hover, "RightButton")
		for _, e in ipairs(WOW.lastMenu.entries) do
			if e.parent == under and type(e.text) == "string" and e.text:find(ns.Catalog.Name(RESIST), 1, true) then e.setSelected(); return true end
		end
	end
	WOW.Advance(1)
	check(Pick(TITANS, "Add similar") and Entry(p, RESIST).manual, "Add similar")
	-- Replace with
	Fresh("Replace"); P.AddItem(p, TITANS); WOW.Advance(1)
	check(Pick(TITANS, "Replace with") and Entry(p, RESIST).manual, "a flask for a flask: still Manual")
	p.items[1].manual = nil
	C.ReplaceItem(p, 1, TITANS)
	check(not p.items[1].manual, "left to the button: still so")
	C.ReplaceItem(p, 1, MONGOOSE)
	C.ReplaceItem(p, 1, TITANS)
	check(p.items[1].manual, "a flask for an elixir: Manual")
	C.ReplaceItem(p, 1, MONGOOSE)
	check(not p.items[1].manual, "an elixir for a flask: not anymore")
	p.items[1].manual = true
	C.ReplaceItem(p, 1, RUM)
	check(p.items[1].manual, "two others: the line's mark kept")
	-- a WoWSims preset, its JSON, a shared preset
	local sim = P.WowSimsForClass()[1]
	C.StartFromWowSims(sim)
	local marked = 0
	for _, e in ipairs(P.Mine()[1].items) do
		eq(e.manual == true, ns.Catalog.ManualByDefault(e.id), "from a WoWSims setup: " .. e.id)
		if e.manual then marked = marked + 1 end
	end
	check(marked > 0, "some of them")
	local data = ns.Share.DecodeWowSims('{"consumables": {"flaskId": 13510, "elixirIds": [13452]}}')
	check(data and data.items[1].manual and not data.items[2].manual, "a WoWSims export: shown Manual before the import")
	check(Entry(ns.Share.Import(data), TITANS).manual, "and after")
	Fresh("Shared")
	P.AddItem(p, TITANS).manual = nil; P.AddItem(p, SUPREME); P.AddItem(p, MONGOOSE).manual = true
	local got = ns.Share.Import((ns.Share.Decode(ns.Share.Encode(p))))
	check(not Entry(got, TITANS).manual and Entry(got, SUPREME).manual and Entry(got, MONGOOSE).manual, "a shared preset: the export's marks")
	ns.Commands.Run("demo")
	local demo = 0
	for _, q in ipairs(ns.db.presets) do
		if q.demo then for _, e in ipairs(q.items) do if e.manual then demo = demo + 1 end; if ns.Catalog.ManualByDefault(e.id) then demo = demo - 1 end end end
	end
	eq(demo, 0, "the demo's presets")
	ns.Commands.DemoOff()

	-- 4. the bubble's other moments
	WOW.Advance(1); ns.Tips.Hide()
	Open()
	Unseen(); Fresh("First")
	P.AddItem(p, MONGOOSE); WOW.Advance(1)
	check(not ns.Tips.Shown(), "an elixir: nothing to say")
	P.AddItem(p, TITANS); WOW.Advance(1)
	check(Bubble() and ns.Tips.current.target == Line(TITANS), "the first one added with the mark, on its line")
	check(not ns.Tips.box.text.text:find("now enabled", 1, true), "no migration to tell")
	ns.Tips.box.next:Click()
	check(not ns.Tips.Shown() and ns.settings.manualTipSeen, "Got it")
	P.AddItem(p, SUPREME); Line(MONGOOSE).manualPill:Click(); WOW.Advance(1)
	check(not ns.Tips.Shown(), "not twice")
	Line(MONGOOSE).manualPill:Click(); WOW.Advance(1)
	Unseen()
	WOW.Advance(1); Line(TITANS).manualPill:Click(); WOW.Advance(1)
	check(not ns.Tips.Shown(), "taking the mark off: nothing")
	Line(MONGOOSE).manualPill:Click(); WOW.Advance(1)
	check(Bubble() and ns.Tips.current.target == Line(MONGOOSE), "the first one marked by the pill")
	-- it waits for the beta note, the activation question, the first tips
	Unseen(); ns.settings.betaSeen, ns.settings.tipsSeen = nil, nil
	Open()
	C.StartFromWowSims(sim); C.AskActivation(P.Mine()[1]); WOW.Advance(1)
	check(f.beta:IsShown() and not ns.Tips.Shown(), "after the beta note")
	f.beta.ok:Click(); WOW.Advance(1)
	check(f.ask:IsShown() and not ns.Tips.Shown(), "after the activation question")
	f.ask.ok:Click(); WOW.Advance(1)
	check(Bubble() and ns.Tips.current.target == f.mode, "after the first tips, darkened too")
	ns.Tips.box.next:Click(); ns.Tips.box.next:Click(); WOW.Advance(1)
	check(Bubble() and ns.Tips.current.arrowTo, "then its turn")
	ns.Tips.box.next:Click()
	-- the line far down the list: scrolled to, the bubble above it
	Unseen(); Fresh("Long")
	for _, id in ipairs({ 13452, 21151, 250068, 12643, 12217, 12451, 10310 }) do P.AddItem(p, id) end
	f.scroll.GetHeight = function() return 120 end
	local wheel, bar = true, true
	function f.scroll:EnableMouseWheel(on) wheel = on end
	f.scroll.ScrollBar = { EnableMouse = function(_, on) bar = on end }
	P.AddItem(p, TITANS); WOW.Advance(1)
	check(Bubble() and not wheel and not bar and ns.Tips.box.veil.scripts.OnMouseWheel, "the list held still")
	eq(f.scroll.vscroll, 8 * 30 - 120, "the last line: scrolled to the end")
	eq(ns.Tips.current.side, "above", "the bubble above")
	ns.Tips.box.next:Click()
	check(wheel and bar, "closed: it scrolls again")
	Unseen(); Entry(p, RUM).manual = nil; P.Changed(); WOW.Advance(1)
	P.MoveItem(p, 8, 5); WOW.Advance(1); Line(TITANS).manualPill:Click(); Line(TITANS).manualPill:Click(); WOW.Advance(1)
	eq(f.scroll.vscroll, 4 * 30 + 15 - 60, "a line in the list: in the middle")
	-- always on a line: the preset with one moved is shown
	Unseen(); Fresh("Empty")
	ns.db.manualMoved = { { preset = 3, item = SUPREME } }
	Open()
	check(not ns.Tips.Shown() and ns.db.manualMoved, "only another class's: it waits")
	ns.db.manualMoved[2] = { preset = 1, item = ROIDS }
	Open()
	check(Bubble() and C.selected == 1 and ns.Tips.current.target == Line(ROIDS), "another preset shown for it")
end
