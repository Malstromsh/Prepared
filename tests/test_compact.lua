-- The compact layout: bare icons in a grid, its directions and alignments, the
-- time, the sweep and the count on them, a list while preparing, the clicks.
local MONGOOSE, STEW, TITANS, SHARP, POTION = 13452, 250068, 13510, 12404, 13444
local MARGIN_REBUFF = 4 -- the rebuff button's frame around it
local worn = { [16] = 1, [17] = 1 }

function SETUP()
	for _, id in ipairs({ MONGOOSE, STEW, SHARP, POTION }) do WOW.state.bags[id] = 5 end
	GetInventoryItemID = function(_, slot) return worn[slot] end
	local instant = C_Item.GetItemInfoInstant
	C_Item.GetItemInfoInstant = function(id) if id == 1 then return 1, nil, nil, nil, nil, 2, 7 end return instant(id) end -- a sword
	-- an account in the old compact layout
	ShConsumsDB = { settings = { look = { compact = true, width = 214, grow = "up" } } }
end

function RUN()
	login()
	local ns = ShConsums
	local T, P, look = ns.TrackerUI, ns.Presets, ns.Look()

	-- the old compact layout: the same grid, with the new settings
	check(look.compactSize == 24 and look.compactGap == 10 and look.compactPerLine == 5, "migrated: the same cells (the wider gap), 5 in a line")
	check(look.compactTime == "under" and look.compactDir == "rightup" and look.compactSweep and look.compactStock, "the time under it, growing upwards")
	look.compactSize = 40; ns.InitDB()
	eq(look.compactSize, 40, "once")
	-- back at the default (a reset, the defaults no longer saved): it stays there
	look.compactSize, look.compactGap, look.compactPerLine = nil, nil, nil
	ns.InitDB(); ns.InitDB()
	check(rawget(look, "compactSize") == nil and look.compactSize == 36 and look.compactGap == 0 and look.compactPerLine == 10,
		"a reload does not bring the old grid back")
	-- from beta.14: its size saved at 34, then dropped as a default
	local db = ShConsumsDB
	ShConsumsDB = { settings = { look = { compact = true, compactSize = 34, width = 214 } } }
	ns.InitDB(); ns.InitDB()
	eq(ShConsumsDB.settings.look.compactSize, 34, "an update from beta.14 keeps the defaults")
	ShConsumsDB = db; ns.InitDB(); look = ns.Look()
	ShConsumsDB.settings.look = {}; ns.InitDB()
	look = ns.Look()
	check(look.compact == false and look.compactSize == 36 and look.compactGap == 0 and look.compactPerLine == 10 and look.compactTime == "in", "the others: the defaults")

	-- the centering once apart: in the direction
	local function Migrated(dir, x, y)
		ShConsumsDB.settings.look = { compact = true, compactSize = 30, compactDir = dir, compactCenterX = x, compactCenterY = y }
		ns.InitDB()
		local l = ns.Look()
		check(l.compactCenterX == nil and l.compactCenterY == nil, "no longer saved")
		return l.compactDir
	end
	for dir, want in pairs({ rightdown = "centerdown", leftdown = "centerdown", rightup = "centerup", leftup = "centerup" }) do
		eq(Migrated(dir, true, false), want, dir .. ", centered")
		eq(Migrated(dir, true, true), want, dir .. ", centered both ways")
		eq(Migrated(dir, false, true), dir, dir .. ", centered vertically: ignored")
		eq(Migrated(dir, false, false), dir, dir .. ": kept")
	end
	for dir in pairs(T.DIRECTIONS) do eq(Migrated(dir), dir, dir .. ": kept") end
	ShConsumsDB.settings.look = {}; ns.InitDB()
	look = ns.Look()

	-- the grid: each direction, 3 in a row or a column, 5 icons then 2 raid buffs;
	-- one gap both ways
	look.compactSize, look.compactGap, look.compactPerLine = 30, 5, 3
	local function Grid(groups)
		local spots, w, h = T.Grid(groups, look)
		local out = {}
		for _, s in ipairs(spots) do out[#out + 1] = s[1] .. "," .. s[2] end
		return table.concat(out, " "), w, h
	end
	local n = 0
	for dir, want in pairs({
		rightdown = "0,0 35,0 70,0 0,35 35,35 0,70 35,70", rightup = "0,70 35,70 70,70 0,35 35,35 0,0 35,0",
		leftdown = "70,0 35,0 0,0 70,35 35,35 70,70 35,70", leftup = "70,70 35,70 0,70 70,35 35,35 70,0 35,0",
		centerdown = "0,0 35,0 70,0 17,35 52,35 17,70 52,70", centerup = "0,70 35,70 70,70 17,35 52,35 17,0 52,0",
		downright = "0,0 0,35 0,70 35,0 35,35 70,0 70,35", downleft = "70,0 70,35 70,70 35,0 35,35 0,0 0,35",
		upright = "0,70 0,35 0,0 35,70 35,35 70,70 70,35", upleft = "70,70 70,35 70,0 35,70 35,35 0,70 0,35",
	}) do
		n = n + 1
		look.compactDir = dir
		local got, w, h = Grid({ 5, 2 })
		eq(got, want, dir)
		check(w == 100 and h == 100, dir .. ", its size: " .. w .. " x " .. h)
		check(T.DIRECTIONS[dir], dir .. ": known")
	end
	eq(n, 10, "ten directions")
	look.compactDir, look.compactPerLine, look.compactTime = "downright", 20, "under"
	local _, cw, ch = Grid({ 7, 2 })
	check(cw == 65 and ch == 7 * 49 - 5, "columns: the raid buffs' own, the time under each icon")
	look.compactDir, look.compactTime = "rightdown", "in"
	look.compactPerLine = 1
	eq(Grid({ 3 }), "0,0 0,35 0,70", "one in a line")
	look.compactPerLine = 20
	local _, w, h = Grid({ 7, 2 })
	check(w == 7 * 35 - 5 and h == 65, "twenty in a line: the raid buffs on their own")
	_, w, h = Grid({ 0, 2 })
	check(w == 65 and h == 30, "the raid buffs alone: the first line")
	look.compactTime = "under"
	_, w, h = Grid({ 7, 2 })
	eq(h, 2 * (30 + 14) + 5, "the time under the icons: room for it")
	look.compactTime, look.compactPerLine = "in", 6

	-- the tracker: the icons alone
	look.onlyDue, look.compact = false, true
	T.Place()
	local p = P.New("Raid")
	for _, id in ipairs({ MONGOOSE, STEW, TITANS, POTION }) do P.AddItem(p, id).want = 10 end
	P.Force(p.id)
	WOW.state.auras[ns.Catalog.Get(MONGOOSE).b] = { expirationTime = WOW.now + 3130, duration = 3600 }
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	T.ApplyLook()
	local f = T.frame
	local mouse
	function f:EnableMouse(on) mouse = on end
	T.ApplyLook()
	local function Line(id) for i, row in ipairs(T.rows) do if row:IsShown() and row.data and row.data.id == id then return row, i end end end
	check(not f.title:IsShown() and not f.gear:IsShown() and not f.footer:IsShown() and not f.accent:IsShown(), "no title, no cog, no bottom line")
	check(f.backdropColor[4] == 0, "no background")
	eq(mouse, false, "the gaps let the clicks through")
	check(f:GetWidth() == 3 * 35 - 5 and f:GetHeight() == 30, "as large as its icons (three: no potion)")
	local row = Line(MONGOOSE)
	check(not row.name:IsShown() and not row.right:IsShown() and row.over:IsShown(), "no name")
	check(row.time.text:find("52m", 1, true) and row.time.point[1] == "CENTER", "its time on it, short: " .. row.time.text)
	check(row.cd:IsShown() and row.cd.cd[2] == 3600, "swept")
	check(row.stock.text:find("ffffff5", 1, true), "the count in the corner: " .. row.stock.text)
	check(Line(STEW).icon.desaturated and Line(STEW).time.text == "" and Line(STEW).icon.alpha == 0.6, "missing: greyed, no text")
	local last = T.rows[4] -- the header, then three (the potion: preparing only)
	check(not Line(TITANS) and last.data and last.data.out and last.data.ids[1] == TITANS and last.time.text:find("1|r", 1, true), "none left: the icon of those out of stock")
	check(not Line(POTION), "carried only: not on the tracker")
	Line(STEW).scripts.OnEnter(Line(STEW))
	check(GameTooltip:IsShown(), "a tooltip")
	-- the options
	look.compactTime, look.compactSweep, look.compactStock = "under", false, false; T.ApplyLook()
	row = Line(MONGOOSE)
	check(row.time.point[1] == "TOP" and row.time.point[3] == "BOTTOM" and f:GetHeight() == 44, "the time under it")
	check(not row.cd:IsShown() and row.stock.text == "", "no sweep, no count")
	look.compactTime, look.compactSweep, look.compactStock = "in", true, true; T.ApplyLook()

	-- each second: the times alone, when they change
	local redraws, sweeps, texts, Refresh = 0, 0, 0, T.Refresh
	row = Line(MONGOOSE)
	T.Refresh = function() redraws = redraws + 1 end
	function row.cd:SetCooldown() sweeps = sweeps + 1 end
	local SetText = row.time.SetText
	function row.time:SetText(t) texts = texts + 1; SetText(self, t) end
	T.nextChange = WOW.now + 1e6
	for _ = 1, 5 do T.Tick() end
	WOW.now = WOW.now + 60; T.Tick()
	check(redraws == 0 and sweeps == 0 and texts == 1, "six seconds: one text written, nothing else: " .. texts)
	T.Refresh = Refresh
	for left, text in pairs({ [45] = "45s", [60] = "1m", [3599] = "59m", [3870] = "1h" }) do eq(ns.Tracker.FormatShort(1000 + left, 1000), text, "short: " .. left) end

	-- a fight: no counts
	look.hideInCombat = false
	WOW.state.combat = true; WOW.Fire("PLAYER_REGEN_DISABLED")
	eq(Line(STEW).stock.text, "", "a fight: the count goes")
	T.Refresh()
	eq(Line(STEW).stock.text, "", "in a redraw too")
	check(Line(MONGOOSE).time.text:find("m", 1, true), "the time stays")
	WOW.state.combat = false; WOW.Fire("PLAYER_REGEN_ENABLED"); WOW.Advance(1)
	check(Line(STEW).stock.text:find("5"), "back after it")

	-- preparing: the list, then the icons again
	P.SetPreparing(p.id); WOW.Advance(1)
	row = Line(TITANS)
	check(row.name:IsShown() and row.right:IsShown() and row.sub:IsShown() and not row.over:IsShown(), "preparing: names, counts, where from")
	check(f.title:IsShown() and f.prepBtn:IsShown() and f:GetWidth() >= 214 and mouse == true, "its title, Stop preparing, its frame")
	P.SetPreparing(nil); WOW.Advance(1)
	check(not Line(STEW).name:IsShown() and not f.title:IsShown() and not f.prepBtn:IsShown() and f:GetWidth() == 100 and mouse == false, "stopped: the icons")

	-- nothing to show: an icon its tooltip names
	P.Force(nil); p.auto = false
	local Active = P.Active
	P.Active = function() return nil end
	T.Refresh()
	check(T.rows[1]:IsShown() and T.rows[1].icon.texture:find("QuestionMark"), "no preset: an icon")
	T.rows[1].scripts.OnEnter(T.rows[1])
	eq(GameTooltip:GetText(), "No active preset here", "named")
	P.Active = Active

	-- the clicks, once locked: the same use, each hand its own
	T.SetLocked(true)
	ns.settings.rebuffConfirmWorld = false
	p = P.New("Hands")
	p.items = { { id = SHARP, slot = "mh", want = 5 }, { id = SHARP, slot = "oh", want = 5 } }
	P.Force(p.id); WOW.Advance(1); T.Refresh()
	local rect = ns.Rebuff.ScreenRect
	ns.Rebuff.ScreenRect = function(r) return 100 + r.point[4], 500 + r.point[5], r:GetWidth(), r:GetHeight() end
	ns.RowClicks.Update()
	local hands = {}
	for i, r in ipairs(T.rows) do
		if r:IsShown() and r.data then
			local b = ns.RowClicks.buttons[i]
			check(b:IsShown() and b.width == 30 and b.height == 30 and b.point[4] == 100 + r.point[4], "a use button over the icon")
			ns.Rebuff.handLocks, ns.Rebuff.applying = {}, nil -- each on its own
			ns.RowClicks.PreClick(b, "LeftButton", false)
			hands[#hands + 1] = r.slot.text .. " " .. tostring(b:GetAttribute("macrotext1")):match("/use (%d+)$")
		end
	end
	eq(table.concat(hands, ", "), "MH 16, OH 17", "each hand")
	ns.Rebuff.ScreenRect = rect

	-- the overlay to move it: floating, unlocked, not preparing, not in a fight
	local s, mover = ns.settings, f.mover
	T.SetLocked(false)
	check(mover:IsShown() and mover.allPoints == f and mover.text.text == "Tracker", "unlocked: an overlay as large as the icons")
	check(mover:GetFrameLevel() > ShConsumsRowClicks:GetFrameLevel() + 5 and not ShConsumsRowClicks:IsShown(), "over them: no click uses anything")
	local tipped, add = {}, GameTooltip.AddLine
	GameTooltip.AddLine = function(_, l) tipped[#tipped + 1] = l end
	mover.scripts.OnEnter(mover); mover.scripts.OnLeave(mover)
	GameTooltip.AddLine = add
	check(tipped[1] == "Drag: move it" and tipped[2] == "Right-click: menu" and tipped[3]:find("^Lock tracker"), "its tooltip")
	mover:Click("RightButton")
	check(WOW.MenuEntry("Lock tracker"), "right-click: the tracker's menu")
	T.SetLocked(true)
	check(s.trackerLocked and not mover:IsShown() and ShConsumsRowClicks:IsShown(), "locked: none, the icons clicked")
	T.SetLocked(false)
	P.SetPreparing(p.id); WOW.Advance(1)
	check(not mover:IsShown(), "preparing: none")
	P.SetPreparing(nil); WOW.Advance(1)
	check(mover:IsShown(), "back")
	look.compact = false; T.ApplyLook()
	check(not mover:IsShown(), "a list: none")
	look.compact = true; T.ApplyLook()

	-- click through: the mouse ignores all of it, until turned off
	local took, parts = {}, { frame = f, cog = f.gear, title = f.titleHit, light = f.lightBtn, prepare = f.prepBtn, list = f.listBtn, line = T.rows[1] }
	for what, part in pairs(parts) do function part:EnableMouse(on) took[what] = on end end
	T.SetClickThrough(true)
	for what in pairs(parts) do eq(took[what], false, "click through: " .. what) end
	check(look.clickThrough and not mover:IsShown() and not ShConsumsRowClicks:IsShown(), "no overlay, no use button")
	check(not T.ShownToMove() and T.LockGreyed() == "Click through tracker is on", "its lock greyed, and why")
	local made = #T.rows
	for _, id in ipairs({ MONGOOSE, STEW, TITANS, POTION, 9088, 8412, 12820, 21151, 12451, 13454 }) do P.AddItem(p, id) end
	local Create, late = CreateFrame, 0
	CreateFrame = function(...)
		local new = Create(...)
		function new:EnableMouse(on) self.mouse = on end
		return new
	end
	WOW.Advance(1); T.Refresh()
	CreateFrame = Create
	for i = made + 1, #T.rows do if T.rows[i].mouse == false then late = late + 1 end end
	check(#T.rows > made and late == #T.rows - made, "the lines made since too")
	P.SetPreparing(p.id); WOW.Advance(1)
	for what in pairs(parts) do eq(took[what], false, "preparing: " .. what) end
	P.SetPreparing(nil); WOW.Advance(1)
	T.SetClickThrough(false)
	for what in pairs(parts) do eq(took[what], what ~= "frame", "back: " .. what) end
	check(mover:IsShown() and T.LockGreyed() == nil, "the overlay back")
	for _, part in pairs(parts) do part.EnableMouse = nil end

	-- dragged by it, saved by the point it is held by
	f.GetLeft, f.GetRight, f.GetTop, f.GetBottom = function() return 100 end, function() return 300 end, function() return 500 end, function() return 400 end
	local function Pos() return table.concat(s.compactPos, " ") end
	mover.scripts.OnDragStart(mover)
	check(f.dragging, "dragged by it")
	mover.scripts.OnDragStop(mover)
	eq(Pos(), "TOPLEFT BOTTOMLEFT 100 500", "its first corner")
	for _, c in ipairs({ { "leftdown", "TOPRIGHT BOTTOMLEFT 300 500" },
		{ "rightup", "BOTTOMLEFT BOTTOMLEFT 100 400" }, { "leftup", "BOTTOMRIGHT BOTTOMLEFT 300 400" },
		{ "centerdown", "TOP BOTTOMLEFT 200 500" }, { "centerup", "BOTTOM BOTTOMLEFT 200 400" },
		{ "downright", "TOPLEFT BOTTOMLEFT 100 500" }, { "downleft", "TOPRIGHT BOTTOMLEFT 300 500" },
		{ "upright", "BOTTOMLEFT BOTTOMLEFT 100 400" }, { "upleft", "BOTTOMRIGHT BOTTOMLEFT 300 400" } }) do
		look.compactDir = c[1]
		ns.ConfigUI.LookChanged()
		eq(Pos(), c[2], c[1] .. ": the same place, held by its own point")
		check(f.point[1] == s.compactPos[1], "anchored by it")
	end

	-- centered on the screen, one axis at a time, whatever point holds it
	local uw, uh, scale = UIParent.width, UIParent.height, 1
	UIParent.width, UIParent.height = 1600, 900
	f.GetScale = function() return scale end
	for _, c in ipairs({ { "rightdown", 1, "TOPLEFT BOTTOMLEFT 700 500", "TOPLEFT BOTTOMLEFT 100 500" },
		{ "leftup", 1, "BOTTOMRIGHT BOTTOMLEFT 900 400", "BOTTOMRIGHT BOTTOMLEFT 300 400" },
		{ "centerdown", 1, "TOP BOTTOMLEFT 800 500", "TOP BOTTOMLEFT 200 500" },
		{ "rightdown", 2, "TOPLEFT BOTTOMLEFT 300 500", "TOPLEFT BOTTOMLEFT 100 275" } }) do
		look.compactDir, scale = c[1], c[2]
		T.Center(false); eq(Pos(), c[3], c[1] .. " x" .. c[2] .. ": horizontally")
		check(f.point[1] == s.compactPos[1] and f.point[4] == s.compactPos[3], "placed there")
		T.Center(true); eq(Pos(), c[4], c[1] .. " x" .. c[2] .. ": vertically")
	end
	f.GetBottom = function() return 300 end -- 300 to 500: its middle under the screen's
	scale, look.compactDir = 1, "rightdown"
	T.Center(true); eq(Pos(), "TOPLEFT BOTTOMLEFT 100 550", "moved up, as far as needed")
	f.GetBottom = function() return 400 end
	T.SetLocked(true); T.Center(false); eq(Pos(), "TOPLEFT BOTTOMLEFT 700 500", "locked: all the same"); T.SetLocked(false)
	local function Stays(why) local was = Pos(); T.Center(false); T.Center(true); eq(Pos(), was, why); eq(T.CenterGreyed(), why, "why") end
	WOW.state.combat = true; Stays("Not during a fight"); WOW.state.combat = false
	P.SetPreparing(p.id); WOW.Advance(1); Stays("Not while preparing"); P.SetPreparing(nil); WOW.Advance(1)
	-- the same from the tracker's cog, just above Scale
	local function CogMenu() MenuUtil.CreateContextMenu(f.gear, T.Menu); return WOW.lastMenu end
	local where = {}
	for i, e in ipairs(CogMenu().entries) do if e.text then where[e.text] = where[e.text] or i end end
	check(where["Center on screen"] and where["Center on screen"] < where["Horizontal"]
		and where["Vertical"] < where["Scale"] and where["Compact layout"] < where["Center on screen"], "the cog: after Compact layout, before Scale")
	-- by its exact text: the grid direction's choices hold "Horizontal" too
	local function Click(text)
		for _, e in ipairs(WOW.lastMenu.entries) do if e.text == text and e.setSelected then return e.setSelected(e.data) end end
		error("no entry " .. text)
	end
	s.compactPos = { "TOPLEFT", "BOTTOMLEFT", 100, 500 }; T.Place()
	Click("Horizontal"); eq(Pos(), "TOPLEFT BOTTOMLEFT 700 500", "the cog: horizontally")
	s.compactPos = { "TOPLEFT", "BOTTOMLEFT", 100, 500 }; T.Place()
	CogMenu(); Click("Vertical"); eq(Pos(), "TOPLEFT BOTTOMLEFT 100 500", "the cog: vertically (already)")
	WOW.state.combat = true
	local e, said = CogMenu() and WOW.MenuEntry("Center on screen"), nil
	e.tooltip({ SetText = function() end, AddLine = function(_, t) said = t end })
	check(e.disabled and said == "Not during a fight", "the cog, a fight: greyed, and why")
	WOW.state.combat = false
	look.compact = false; T.Refresh()
	CogMenu(); eq(WOW.MenuEntry("Center on screen"), nil, "a list: none")
	look.compact = true; T.Refresh()
	UIParent.width, UIParent.height, f.GetScale = uw, uh, nil

	-- moved by Prepared, not by the game: from where it is seen (left 100, top
	-- 500), the cursor's offset kept, on the screen, in its own units
	UIParent.width, UIParent.height = 1600, 900
	look.compactDir = "rightdown"
	local es = 1
	f.GetEffectiveScale, f.GetScale = function() return es end, function() return es end
	local function At() return f.point[1] .. " " .. f.point[4] .. " " .. f.point[5] end
	local function Move(x, y) WOW.cursorX, WOW.cursorY = x, y; f.scripts.OnUpdate(f, 0.01) end
	for _, c in ipairs({ { "centered horizontally", false }, { "centered vertically", true } }) do
		T.Center(c[2])
		s.compactPos = { "TOPLEFT", "BOTTOMLEFT", 100, 500 }; T.Place()
		WOW.cursorX, WOW.cursorY = 150, 480
		mover.scripts.OnDragStart(mover)
		eq(At(), "TOPLEFT 100 500", c[1] .. ", then grabbed: where it is")
		Move(250, 380); eq(At(), "TOPLEFT 200 400", "follows the cursor")
		T.Refresh(); T.KeepPlace(); T.SavePosition(); T.Place(); WOW.Advance(1)
		check(f.dragging, "still dragged"); eq(At(), "TOPLEFT 200 400", "a redraw meanwhile: not placed again")
		Move(5000, -5000); eq(At(), "TOPLEFT " .. (1600 - f.width) .. " " .. f.height, "kept on the screen, bottom right")
		Move(-5000, 5000); eq(At(), "TOPLEFT 0 900", "top left")
		mover.scripts.OnDragStop(mover)
		check(not f.dragging and s.compactPos[1] == "TOPLEFT" and f.point[2] == UIParent, "dropped: saved by its corner")
	end
	-- an anchor past the screen's edge, shown clamped: grabbed where it is seen
	s.compactPos = { "TOPLEFT", "BOTTOMLEFT", 5000, -300 }; T.Place()
	WOW.cursorX, WOW.cursorY = 150, 480
	mover.scripts.OnDragStart(mover)
	eq(At(), "TOPLEFT 100 500", "past the edge: no jump")
	Move(160, 470); eq(At(), "TOPLEFT 110 490", "and it follows")
	mover.scripts.OnDragStop(mover)
	-- twice as large: the cursor (pixels) in its units
	es = 1.5
	WOW.cursorX, WOW.cursorY = 300, 750
	mover.scripts.OnDragStart(mover)
	Move(450, 600); eq(At(), "TOPLEFT 200 400", "x1.5: the same offset")
	Move(5000, 5000); eq(At(), "TOPLEFT " .. (1600 / 1.5 - f.width) .. " 600", "x1.5: the screen in its units")
	mover.scripts.OnDragStop(mover)
	es = 1
	-- the button up without a drop told (the overlay hidden meanwhile): dropped
	mover.scripts.OnDragStart(mover)
	WOW.mouseUp = true; Move(150, 480); WOW.mouseUp = nil
	check(not f.dragging, "released unseen: dropped")
	Move(400, 400); eq(At(), "TOPLEFT 100 500", "no longer follows")
	-- hidden while dragged: dropped
	mover.scripts.OnDragStart(mover)
	f:Hide(); check(not f.dragging, "hidden: dropped"); f:Show(); T.Refresh()
	f.GetEffectiveScale, f.GetScale, WOW.cursorX, WOW.cursorY = nil, nil, nil, nil
	UIParent.width, UIParent.height = uw, uh

	-- against the edges: nothing but the icons, the same place locked or not
	look.compactDir = "rightdown"
	local insets
	f.SetClampRectInsets = function(_, ...) insets = { ... } end
	P.SetPreparing(p.id); WOW.Advance(1)
	for _, pos in ipairs({ { "TOPLEFT", "BOTTOMLEFT", 0, 800 }, { "TOPLEFT", "BOTTOMLEFT", 900, 30 } }) do
		P.SetPreparing(p.id); WOW.Advance(1)
		s.compactPos, s.listPos = pos, nil; T.Place()
		local function There(what) check(f.point[1] == pos[1] and f.point[4] == pos[3] and f.point[5] == pos[4], what) end
		check(f.point[1] == "BOTTOMLEFT" and f.point[3] == "BOTTOMLEFT", "preparing: the list at its own place")
		P.SetPreparing(nil); WOW.Advance(1)
		check(mover:IsShown(), "stopped: the overlay"); There("stopped: the same place")
		T.SetLocked(true)
		local w, h = f.width, f.height
		check(not mover:IsShown(), "locked: none"); There("locked: the same place")
		T.SetLocked(false)
		check(mover:IsShown() and f.width == w and f.height == h, "unlocked: the same size"); There("unlocked: the same place")
	end
	check(insets == nil or (insets[1] == 0 and insets[2] == 0 and insets[3] == 0 and insets[4] == 0), "no margin asked for around the icons")
	look.compactDir = "centerdown"

	-- the rebuff button docked to the icons (its compact place, its own)
	f.width, f.height = 200, 100
	local at = ShConsumsRebuff
	local fw, fh = at.width, at.height
	eq(s.rebuffDockCompact, "below:start", "migrated: where the old Auto put it, the grid starting on the left")
	s.rebuffDockCompact = nil
	eq(s.rebuffDockCompact, "below:middle", "compact: under the middle by default")
	ns.Rebuff.Place()
	check(at.point[1] == "TOPLEFT" and at.point[4] == 200 - fw / 2 and at.point[5] == 396, "centered: under its middle")
	s.rebuffDockCompact = "below:end"; ns.Rebuff.Place()
	eq(at.point[4] + fw, 304, "at its end: the button in line with the icons, its frame's margin past them")
	s.rebuffDockCompact = "above:end"; ns.Rebuff.Place()
	eq(at.point[5] - fh, 504, "above: right over it")
	-- the button itself in line with the icons, not its frame
	s.rebuffDockCompact = "below:start"; ns.Rebuff.Place()
	eq(at.point[4] + ShConsumsRebuffButton.point[4], 100, "below: its left edge, the icons'")
	s.rebuffDockCompact = "right:start"; ns.Rebuff.ApplyLook()
	eq(at.point[5] + ShConsumsRebuffButton.point[5], 500, "beside: its top, the icons'")
	s.rebuffDockCompact = "right:end"; ns.Rebuff.Place()
	eq(at.point[5] - at.height + MARGIN_REBUFF, 400, "its bottom, the icons'")
	s.rebuffDockCompact = nil
	ns.Rebuff.ApplyLook()
	look.compactDir = "rightdown"

	-- nothing missing (a preset in Auto: forced, those out of stock keep it):
	-- unlocked, still there to be moved; locked, hidden
	look.onlyDue = true
	Active = P.Active
	P.Active = function() return p, "auto" end
	for id in pairs(WOW.state.bags) do WOW.state.bags[id] = 0 end
	WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Advance(1)
	check(f:IsShown() and mover:IsShown(), "unlocked: still there")
	WOW.state.combat = true; WOW.Fire("PLAYER_REGEN_DISABLED")
	check(not mover:IsShown() and not f:IsShown(), "a fight: gone")
	WOW.state.combat = false; WOW.Fire("PLAYER_REGEN_ENABLED"); WOW.Advance(1)
	check(f:IsShown() and mover:IsShown(), "after it: back")
	T.SetLocked(true)
	check(not f:IsShown(), "locked: hidden")
	-- from the minimap button's menu, a list too: until locked again
	local function Menu() ns.Minimap.OnClick(nil, "RightButton"); return WOW.MenuEntry("Lock tracker") end
	check(s.trackerLocked, "one lock: the tracker's")
	look.compact = false; T.Refresh()
	check(Menu().isSelected() and not f:IsShown(), "a list, the same lock")
	WOW.MenuClick("Lock tracker")
	check(not s.trackerLocked and f:IsShown() and not mover:IsShown(), "unlocked: shown to be moved, a list")
	Menu(); WOW.MenuClick("Lock tracker")
	check(s.trackerLocked and not f:IsShown(), "locked: hidden")
	s.trackerLocked = false; T.unlocked = nil; T.Refresh()
	check(not f:IsShown(), "unlocked since before: as ever")
	P.Active = Active
	-- greyed, and why
	local function Why()
		local e, said = Menu(), nil
		if not e.disabled then return nil end
		e.tooltip({ SetText = function() end, AddLine = function(_, t) said = t end })
		return said
	end
	eq(Why(), nil, "floating: not greyed")
	ns.char.trackerHidden = true; eq(Why(), "Tracker hidden", "hidden"); ns.char.trackerHidden = nil
	WOW.state.combat = true; eq(Why(), "Not during a fight", "a fight")
	WOW.MenuClick("Lock tracker")
	check(not s.trackerLocked, "a click then: nothing")
	WOW.state.combat = false
end
