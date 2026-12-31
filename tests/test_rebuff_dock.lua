-- The rebuff button docked by a drag: 12 places around the tracker (4 sides,
-- 3 along each), those that keep it on the screen, one where they would
-- overlap (a tracker with few icons); the nearest lit, dropped
-- there; far from them, floating where it is dropped. No room on its side: the
-- opposite one, the choice kept. A place for each form (list, compact). Dock
-- to tracker, the way back. Locked by default: unlocked, the mouse moves it and
-- uses nothing, its key still uses; a help bubble the first time.
local RUM, STEW = 21151, 250068

function SETUP()
	for _, id in ipairs({ RUM, STEW }) do WOW.state.bags[id] = 5 end
	UIParent.width, UIParent.height = 1600, 800
	ShConsumsDB = { settings = { betaSeen = true, tipsSeen = true, rebuffConfirmWorld = false } }
end

function RUN()
	login()
	local ns = ShConsums
	local R, T, P, s = ns.Rebuff, ns.TrackerUI, ns.Presets, ns.settings
	local look = ns.Look()
	local tracker, frame, b = ShConsumsTracker, ShConsumsRebuff, ShConsumsRebuffButton
	look.onlyDue = false
	local p = P.New("Raid")
	for _, id in ipairs({ RUM, STEW }) do P.AddItem(p, id).want = 5 end
	P.Force(p.id); WOW.Advance(1)
	GetCVarBool = function() return false end

	-- the tracker's rect, set by hand (left, top, width, height)
	local function Tracker(left, top, width, height)
		tracker.GetLeft, tracker.GetTop = function() return left end, function() return top end
		tracker.GetWidth, tracker.GetHeight = function() return width end, function() return height end
		R.Place()
	end
	local fw, fh = frame.width, frame.height
	local function At() return frame.point[4], frame.point[5] end

	-- 1. locked by default, docked under the list's start
	check(s.rebuffLocked == true and rawget(s, "rebuffLocked") == nil, "a new account: locked, nothing saved")
	check(R.Dock() == "below" and select(2, R.Dock()) == "start", "docked under the list's start by default")
	Tracker(700, 500, 200, 100)
	local x, y = At()
	check(frame.point[1] == "TOPLEFT" and x == 700 and y == 396, "under it, at its left")

	-- 2. no room on its side: the opposite one, the choice kept; back with the room
	local function Case(where, dock, left, top, w, h, wantX, wantY, shown)
		s.rebuffDockList = dock
		Tracker(left, top, w, h)
		local ax, ay = At()
		check(ax == wantX and ay == wantY and R.shownSide == shown and s.rebuffDockList == dock,
			where .. ", " .. dock .. ": " .. tostring(ax) .. " " .. tostring(ay) .. " on " .. tostring(R.shownSide))
	end
	Case("bottom left corner", "below:start", 0, 100, 200, 100, 0, 104 + fh, "above")
	Case("bottom left corner", "left:middle", 0, 100, 200, 100, 204, 50 + fh / 2, "right")
	Case("top right corner", "above:end", 1400, 800, 200, 100, 1600 - fw, 696, "below")
	Case("top right corner", "right:start", 1400, 800, 200, 100, 1396 - fw, 800, "left")
	Case("top left corner", "left:start", 0, 800, 200, 100, 204, 800, "right")
	Case("bottom right corner", "right:end", 1400, 100, 200, 100, 1396 - fw, fh, "left")
	-- the room back: its own side again
	Case("moved up", "below:start", 0, 500, 200, 100, 0, 396, "below")
	-- neither side: the chosen one (the game keeps it on the screen)
	Case("as tall as the screen", "below:middle", 0, 800, 1600, 800, 800 - fw / 2, -4, "below")
	s.rebuffDockList = nil
	Tracker(700, 500, 200, 100)

	-- 3. unlocked: the mouse uses nothing, the key does; locked, both do
	local function Mouse()
		WOW.mouseUp = nil
		b.scripts.OnMouseDown(b, "LeftButton")
		b.scripts.PreClick(b, "LeftButton", true); b.scripts.PostClick(b, "LeftButton", true)
		WOW.mouseUp = true
		b.scripts.PreClick(b, "LeftButton", false)
		local macro = b:GetAttribute("type1") and b:GetAttribute("macrotext1")
		b.scripts.PostClick(b, "LeftButton", false)
		b.scripts.OnMouseUp(b, "LeftButton"); WOW.Advance(0.1)
		return macro
	end
	local function Key()
		WOW.mouseUp = true
		b.scripts.PreClick(b, "LeftButton", true); b.scripts.PostClick(b, "LeftButton", true)
		b.scripts.PreClick(b, "LeftButton", false)
		local macro = b:GetAttribute("type1") and b:GetAttribute("macrotext1")
		b.scripts.PostClick(b, "LeftButton", false)
		return macro
	end
	local RUM_MACRO = "/use [@player] item:" .. RUM
	-- each press afresh: no lock left from the one before
	local function Fresh() R.mealLock, R.lastId, R.lastAt = nil, nil, nil; WOW.Advance(10) end
	eq(Mouse(), RUM_MACRO, "locked: a click uses")
	Fresh()
	eq(Key(), RUM_MACRO, "locked: its key uses")
	Fresh()
	-- the help bubble, once, the first time it is unlocked
	local tips, show = {}, ns.Tips.Show
	ns.Tips.Show = function(parent, list, onDone) tips[#tips + 1] = { parent = parent, list = list, done = onDone } end
	R.SetLocked(false); WOW.Advance(0.1)
	check(#tips == 1 and tips[1].list[1].target == b and tips[1].list[1].text:find("^Drag it next to the tracker"), "unlocked: the bubble, on the button")
	tips[1].done()
	check(s.dockTipSeen, "seen")
	R.SetLocked(true); R.SetLocked(false); WOW.Advance(0.1)
	b.scripts.OnEnter(b); b.scripts.OnLeave(b)
	eq(#tips, 1, "once per account")
	ns.Tips.Show = show
	-- its tooltip says it
	local said, add = {}, GameTooltip.AddLine
	GameTooltip.AddLine = function(self, l, ...) said[#said + 1] = l; return add(self, l, ...) end
	b.scripts.OnEnter(b); b.scripts.OnLeave(b)
	GameTooltip.AddLine = add
	check(table.concat(said, "\n"):find("Unlocked: drag it to dock or place it. Lock it to use it.", 1, true), "its tooltip: unlocked, lock it to use it")
	eq(Mouse(), nil, "unlocked: a click uses nothing")
	Fresh()
	eq(Key(), RUM_MACRO, "unlocked: its key still uses")
	Fresh()

	-- 4. the drag: the places that fit, the nearest lit, docked there
	check(not (R.ghosts and R.ghosts.scripts.OnUpdate), "nothing each frame before a drag")
	local function Cursor(slot)
		local size = b:GetWidth()
		WOW.cursorX, WOW.cursorY = slot.x + 4 + size / 2 + 3, slot.y - 4 - size / 2 - 2
	end
	Tracker(700, 500, 200, 200) -- tall enough for 3 places beside it, none overlapping
	b.scripts.OnDragStart(b)
	check(frame.moving and #R.slots == 12, "the tracker in the middle: 12 places")
	local shown = 0
	for _, t in ipairs(R.ghosts.list) do if t:IsShown() then shown = shown + 1 end end
	check(R.ghosts:IsShown() and shown == 12, "each shown, pale")
	local target
	for _, slot in ipairs(R.slots) do if slot.side == "right" and slot.at == "middle" then target = slot end end
	Cursor(target)
	R.ghosts.scripts.OnUpdate(R.ghosts)
	check(R.lit == target and target.ghost.alpha == 1, "the nearest lit")
	local pale = 0
	for _, slot in ipairs(R.slots) do if slot ~= target and slot.ghost.alpha < 1 then pale = pale + 1 end end
	eq(pale, 11, "the others pale")
	check(target.ghost.veil.colorTexture[2] == ns.Widgets.MOVE_FILL[2] and target.ghost.pixelEdge, "the green of what moves, its edge")
	b.scripts.OnDragStop(b)
	check(s.rebuffDockList == "right:middle" and not frame.moving and not R.ghosts:IsShown(), "dropped: docked there")
	check(R.ghosts.scripts.OnUpdate == nil, "nothing each frame after it")
	x, y = At()
	check(x == 904 and y == 400 + fh / 2, "placed there")
	-- dropped far: floating where it is
	b.scripts.OnDragStart(b)
	WOW.cursorX, WOW.cursorY = 100, 700
	R.ghosts.scripts.OnUpdate(R.ghosts)
	check(R.lit == nil, "far: none lit")
	frame.GetLeft, frame.GetTop = function() return 80 end, function() return 720 end
	b.scripts.OnDragStop(b)
	frame.GetLeft, frame.GetTop = nil, nil
	local free = s.rebuffPosList
	check(s.rebuffDockList == "free" and free and free[3] == 80 and free[4] == 720 and not R.Docked(), "far: floating there")
	x, y = At()
	check(x == 80 and y == 720, "placed there")
	-- the tracker in a corner: those off the screen not offered
	Tracker(0, 800, 200, 200)
	b.scripts.OnDragStart(b)
	local off = false
	for _, slot in ipairs(R.slots) do
		if slot.side == "above" or slot.side == "left" then off = true end
		if not R.OnScreen(slot.x, slot.y, fw, fh) then off = true end
	end
	check(#R.slots == 6 and not off, "top left corner: below and right only, 6 places")
	shown = 0
	for _, t in ipairs(R.ghosts.list) do if t:IsShown() then shown = shown + 1 end end
	eq(shown, 6, "as many shown")
	-- a fight begins: the drag stopped, nothing kept
	WOW.state.combat = true; WOW.Fire("PLAYER_REGEN_DISABLED")
	check(not frame.moving and not R.ghosts:IsShown() and R.ghosts.scripts.OnUpdate == nil and s.rebuffDockList == "free", "a fight: the drag stopped, nothing kept")
	WOW.state.combat = false; WOW.Fire("PLAYER_REGEN_ENABLED"); WOW.Advance(1)
	Tracker(700, 500, 200, 100)

	-- 5. Dock to tracker: its menu, floating only
	b.scripts.OnMouseUp(b, "LeftButton"); WOW.Advance(0.1) -- the drag's release
	WOW.lastMenu = nil
	b.scripts.PostClick(b, "RightButton", false)
	WOW.MenuClick("Dock to tracker")
	check(R.Docked() and s.rebuffDockList == "below:start", "Dock to tracker: its default place")
	b.scripts.PostClick(b, "RightButton", false)
	check(WOW.MenuEntry("Dock to tracker") == nil, "docked: not offered")

	-- 6. a place for each form
	s.rebuffDockList = "left:end"
	look.compact = true; ns.ConfigUI.LookChanged(); WOW.Advance(0.1)
	eq(T.Form(), "compact", "compact")
	check(R.Dock() == "below" and select(2, R.Dock()) == "middle", "compact: its own place, under the middle")
	b.scripts.OnDragStart(b)
	WOW.cursorX, WOW.cursorY = 1500, 100
	frame.GetLeft, frame.GetTop = function() return 1450 end, function() return 150 end
	R.ghosts.scripts.OnUpdate(R.ghosts)
	b.scripts.OnDragStop(b)
	frame.GetLeft, frame.GetTop = nil, nil
	check(s.rebuffDockCompact == "free" and s.rebuffPosCompact[3] == 1450 and s.rebuffDockList == "left:end", "compact: floating, the list's place kept")
	look.compact = false; ns.ConfigUI.LookChanged(); WOW.Advance(0.1)
	check(T.Form() == "list" and R.Dock() == "left" and select(2, R.Dock()) == "end", "a list again: its own place")

	-- 7. locked: no drag
	R.SetLocked(true)
	b.scripts.OnDragStart(b)
	check(not frame.moving and not R.ghosts:IsShown(), "locked: not moved")
	b.scripts.OnDragStop(b)

	-- 8. how it looks unlocked: a green veil and edge, an open padlock, its
	-- icon greyed; locked, none of it (set by its lock only, never each frame)
	local mark = b.lockMark
	check(not mark:IsShown() and not b.icon.desaturated, "locked: no veil, the icon in colour")
	R.SetLocked(false)
	check(mark:IsShown() and mark.padlock.texture:find("unlock$") and b.icon.desaturated, "unlocked: the veil, an open padlock, the icon greyed")
	check(mark.veil.colorTexture[1] == ns.Widgets.MOVE_FILL[1] and mark.pixelEdge and mark.mouse ~= true, "the green veil and edge, the mouse left to the button")
	R.Refresh()
	check(b.icon.desaturated, "refreshed: still greyed")
	check(ShConsumsTracker.mover.veil.colorTexture[2] == mark.veil.colorTexture[2] and ShConsumsTracker.mover.pixelEdge,
		"the compact tracker's overlay: the same veil and edge")
	R.SetLocked(true)
	check(not mark:IsShown() and not b.icon.desaturated, "locked again: none of it")
	check(not mark:GetScript("OnUpdate"), "nothing each frame")

	-- 9. an unlocked button kept unlocked
	local db = ShConsumsDB
	ShConsumsDB = { settings = { rebuffLocked = false }, defaultsDropped = true }; ns.InitDB()
	eq(ns.settings.rebuffLocked, false, "unlocked by the player: kept")
	ShConsumsDB = { settings = {} }; ns.InitDB()
	eq(ns.settings.rebuffLocked, true, "nothing saved: locked")
	ShConsumsDB = db; ns.InitDB()
	s = ns.settings

	-- 10. kept on the screen by what is seen: the button, its margin past the edge
	local insets
	frame.SetClampRectInsets = function(_, ...) insets = { ... } end
	-- the upcoming icon's side reaches past the frame: kept on the screen too
	local function Seen()
		local ex = R.PreviewExtra()
		local l, r = 4, -4
		if frame.previewSide == "left" then l = -ex else r = ex end
		return insets and insets[1] == l and insets[2] == r and insets[3] == -4 and insets[4] == 4
	end
	R.Place()
	check(Seen(), "a list: its margin may go past the edge")
	look.compact = true; ns.ConfigUI.LookChanged(); WOW.Advance(0.1)
	T.SetLocked(true)
	-- compact against the top left corner: the places in line with its icons
	-- offered (the frame's margin past the edge), the button not moved away
	s.rebuffDockCompact = "below:start"
	Tracker(0, 800, 200, 100)
	x, y = At()
	check(x == -4 and y == 696 and R.shownSide == "below", "compact at the left edge: under its start, in line, not flipped")
	check(Seen(), "compact: the same")
	s.rebuffDockCompact = "right:start"
	Tracker(1400, 800, 200, 100)
	check(R.shownSide == "left", "compact at the right edge: no room on the right, the left")
	s.rebuffDockCompact = "left:start"
	Tracker(300, 800, 200, 100)
	x, y = At()
	check(y == 804 and R.shownSide == "left", "compact at the top: beside its top, in line, not flipped")

	-- 11. compact: one lock for the tracker and the button
	check(R.Locked() and not b.lockMark:IsShown(), "the tracker locked: the button too")
	T.SetLocked(false)
	check(not R.Locked() and b.lockMark:IsShown() and tracker.mover:IsShown(), "the tracker unlocked: the button too")
	Tracker(0, 800, 200, 200)
	b.scripts.OnDragStart(b)
	local found = {}
	for _, slot in ipairs(R.slots) do found[slot.side .. ":" .. slot.at] = true end
	check(#R.slots == 6 and found["below:start"] and found["right:start"], "the drag: those in line with its icons offered too")
	b.scripts.OnDragStop(b)
	R.SetLocked(true)
	check(s.trackerLocked and R.Locked() and not tracker.mover:IsShown() and not b.lockMark:IsShown(), "locked from the button: both")
	check(s.rebuffLocked == true, "the list's own lock untouched")
	R.SetLocked(false)
	check(not s.trackerLocked and not R.Locked(), "unlocked from the button: both")
	-- a list: the button's own lock again
	look.compact = false; ns.ConfigUI.LookChanged(); WOW.Advance(0.1)
	check(R.Locked() and not b.lockMark:IsShown() and not s.trackerLocked, "a list: its own lock, locked")
	check(tracker.rim == T.RIM, "a list: its border's rim may go past the edge")
	look.compact = true; ns.ConfigUI.LookChanged(); WOW.Advance(0.1)
	check(not R.Locked() and b.lockMark:IsShown() and tracker.rim == 0, "compact again: the tracker's lock, no rim")
	T.SetLocked(true)
	look.compact = false; ns.ConfigUI.LookChanged(); WOW.Advance(0.1)

	-- 12. the list dragged against the edge: its rim past it, the border against it
	tracker.GetLeft, tracker.GetTop, tracker.GetWidth, tracker.GetHeight = nil, nil, nil, nil
	tracker.grabX, tracker.grabY, tracker.dragX, tracker.dragY = 0, 0, nil, nil
	WOW.mouseUp = nil; WOW.cursorX, WOW.cursorY = -50, 900
	T.DragMove(tracker)
	check(tracker.point[4] == -T.RIM and tracker.point[5] == 800 + T.RIM, "top left: the rim past both edges")
	tracker.grabX = nil; WOW.mouseUp = true

	-- 13. the upcoming icon beside the button, by its place: the button placed
	-- as if there were none (the frame is the button's alone)
	look.rebuffPreview = true; R.ApplyLook()
	eq(frame.width, b:GetWidth() + 8, "the frame: the button and its margin, the icon outside")
	local pv = frame.preview
	local function Icon(dock, wantSide, what)
		s.rebuffDockList = dock
		Tracker(700, 500, 200, 100)
		local anchored = wantSide == "left" and pv.point[1] == "BOTTOMRIGHT" and pv.point[3] == "BOTTOMLEFT"
			or wantSide == "right" and pv.point[1] == "BOTTOMLEFT" and pv.point[3] == "BOTTOMRIGHT"
		check(frame.previewSide == wantSide and pv.point[2] == b and anchored, what)
	end
	Icon("below:end", "left", "under its right end: the icon toward the middle")
	eq(frame.point[4] + frame.width, 900, "and the button against its right end")
	Icon("below:start", "right", "under its start: on the right")
	Icon("above:middle", "right", "above its middle: on the right")
	Icon("left:middle", "left", "on its left: outward")
	eq(frame.point[4], 696 - frame.width, "the button 4 px from it")
	Icon("right:start", "right", "on its right: outward")
	-- a flip: by the side shown
	s.rebuffDockList = "left:start"
	Tracker(0, 500, 200, 100)
	check(R.shownSide == "right" and frame.previewSide == "right", "no room on the left: on the right, the icon outward there")
	-- floating against the screen's right edge: on the left
	s.rebuffDockList, s.rebuffPosList = "free", { "TOPLEFT", "BOTTOMLEFT", 1600 - frame.width, 400 }
	frame.GetRight = function() return 1600 end
	R.Place()
	eq(frame.previewSide, "left", "floating at the right edge: on the left")
	frame.GetRight = function() return 900 end
	R.Place()
	eq(frame.previewSide, "right", "floating elsewhere: on the right")
	frame.GetRight = nil
	-- a place kept only with room for the icon too
	s.rebuffDockList = "below:end"
	Tracker(1400, 500, 200, 100)
	check(R.OnScreen(1600 - frame.width, 400, frame.width, frame.height, "left"), "the icon on the left: fits")
	check(not R.OnScreen(1600 - frame.width, 400, frame.width, frame.height, "right"), "on the right: past the edge")
	look.rebuffPreview = false; R.ApplyLook()
	check(R.OnScreen(1600 - frame.width, 400, frame.width, frame.height, "right"), "no icon: the button alone")
	look.rebuffPreview = true; R.ApplyLook()
	s.rebuffDockList = nil

	-- 14. a tracker with few icons: one ghost where they would overlap
	local function Offered(w, h)
		Tracker(700, 500, w, h)
		b.scripts.OnDragStart(b)
		local got = {}
		for _, slot in ipairs(R.slots) do got[#got + 1] = slot.side .. ":" .. slot.at end
		local shown = 0
		for _, t in ipairs(R.ghosts.list) do if t:IsShown() then shown = shown + 1 end end
		local slots = R.slots
		WOW.cursorX, WOW.cursorY = 0, 0
		b.scripts.OnDragStop(b)
		return table.concat(got, " "), shown, slots
	end
	R.SetLocked(false)
	local got, shown = Offered(44, 44)
	eq(got, "below:middle above:middle left:middle right:middle", "one icon: the middle of each side")
	eq(shown, 4, "as many ghosts")
	got = Offered(110, 44)
	eq(got, "below:start below:end above:start above:end left:middle right:middle", "a few: the corners across, the middle beside")
	got = Offered(200, 200)
	eq(select(2, got:gsub(":", "")), 12, "wide and tall: the 12")
	-- dropped on a merged ghost: docked at its place
	Tracker(700, 500, 44, 44)
	b.scripts.OnDragStart(b)
	local target
	for _, slot in ipairs(R.slots) do if slot.side == "right" then target = slot end end
	Cursor(target)
	R.ghosts.scripts.OnUpdate(R.ghosts)
	b.scripts.OnDragStop(b)
	eq(s.rebuffDockList, "right:middle", "dropped there: docked at its middle")
	-- a button docked at a place no longer offered stays there
	s.rebuffDockList = "below:end"
	Tracker(700, 500, 44, 44)
	eq(frame.point[4] + frame.width, 744, "docked under its end: still there")
	R.SetLocked(true)
	s.rebuffDockList = nil
	check(not chatContains("error in"), "no error")
end
