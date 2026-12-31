-- The rebuff button's old placement (0.6.0-beta.15: Placement, Side of the
-- tracker, Alignment and the offsets gone), once: floating stays floating at
-- its place; docked at Auto keeps its side, where Auto put it, by form; moved
-- along it or by an offset becomes floating at the same place on the screen,
-- once the tracker shows. The old keys erased.
local RUM = 21151

function SETUP()
	WOW.state.bags[RUM] = 5
	ShConsumsDB = { settings = { betaSeen = true, tipsSeen = true } }
end

function RUN()
	login()
	local ns = ShConsums
	local R, P = ns.Rebuff, ns.Presets
	local p = P.New("Raid")
	P.AddItem(p, RUM).want = 5
	P.Force(p.id); WOW.Advance(1)
	local saved = ShConsumsDB
	-- an account as an older version left it (its defaults already dropped)
	local function Old(settings, look)
		settings.look = look or {}
		ShConsumsDB = { settings = settings, defaultsDropped = true, compactGridMigrated = true, presets = saved.presets,
			chars = saved.chars, nextId = saved.nextId }
		ns.InitDB()
		return ns.settings, ns.Look()
	end
	local function Gone(s, l, what)
		check(rawget(s, "rebuffPlacement") == nil and rawget(s, "rebuffPos") == nil and rawget(l, "rebuffAnchor") == nil
			and rawget(l, "rebuffAlign") == nil and rawget(l, "rebuffOffsetX") == nil and rawget(l, "rebuffOffsetY") == nil,
			what .. ": the old keys erased")
	end

	-- floating: floating, at its place, both forms
	local s, l = Old({ rebuffPlacement = "free", rebuffPos = { "CENTER", "CENTER", 10, 20 } })
	check(s.rebuffDockList == "free" and s.rebuffDockCompact == "free", "floating: floating")
	check(s.rebuffPosList[3] == 10 and s.rebuffPosList[4] == 20 and s.rebuffPosCompact[4] == 20, "at its place, for both forms")
	check(s.rebuffPosList ~= s.rebuffPosCompact, "a place each")
	Gone(s, l, "floating")

	-- docked at Auto: its side, where Auto put it
	s, l = Old({ rebuffPlacement = "tracker" }, { rebuffAnchor = "above" })
	check(s.rebuffDockList == "above:start" and s.rebuffDockCompact == "above:middle", "above: the list's start, the centered icons' middle")
	Gone(s, l, "above")
	s, l = Old({}, { rebuffAnchor = "below", compactDir = "leftdown" })
	check(rawget(s, "rebuffDockList") == nil and s.rebuffDockList == "below:start", "below, a list: the default, nothing written")
	eq(s.rebuffDockCompact, "below:end", "icons growing to the left: at their right")
	s, l = Old({}, { rebuffAnchor = "below", compactDir = "rightdown" })
	eq(s.rebuffDockCompact, "below:start", "icons growing to the right: at their left")
	s, l = Old({ rebuffPlacement = "tracker" }, { rebuffAnchor = "left", compactDir = "leftdown" })
	check(s.rebuffDockList == "left:start" and s.rebuffDockCompact == "left:start", "beside it: its top, both forms")
	s, l = Old({})
	check(rawget(s, "rebuffDockList") == nil and rawget(s, "rebuffDockCompact") == nil, "the defaults: nothing written")
	s, l = Old({ rebuffPlacement = "sheet" })
	check(R.Docked() and rawget(s, "rebuffDockList") == nil, "the 0.4 name: docked")

	-- moved along its side or by an offset: floating at the same place, once
	-- the tracker shows
	local tracker, frame = ShConsumsTracker, ShConsumsRebuff
	tracker.GetLeft, tracker.GetTop = function() return 500 end, function() return 400 end
	tracker.GetWidth, tracker.GetHeight = function() return 250 end, function() return 100 end
	local fw = frame.width
	local function Pending(look, x, y, what)
		local st, lk = Old({}, look)
		check(st.rebuffDockPending ~= nil and R.Docked(), what .. ": docked until the tracker shows")
		Gone(st, lk, what)
		R.Place()
		local pos = st.rebuffPosList
		check(st.rebuffDockPending == nil and st.rebuffDockList == "free" and st.rebuffDockCompact == "free", what .. ": floating")
		check(pos and pos[1] == "TOPLEFT" and pos[3] == x and pos[4] == y and st.rebuffPosCompact[3] == x,
			what .. ": at the same place (" .. tostring(pos and pos[3]) .. ", " .. tostring(pos and pos[4]) .. ")")
		check(frame.point[4] == x and frame.point[5] == y, what .. ": placed there")
	end
	Pending({ rebuffAnchor = "below", rebuffAlign = "end" }, 750 - fw, 296, "below, at its end")
	Pending({ rebuffAnchor = "right", rebuffOffsetX = 10, rebuffOffsetY = -20 }, 764, 380, "right, moved by an offset")

	-- once: an old key written again since is left alone
	s = Old({ rebuffPlacement = "free" })
	ShConsumsDB.settings.rebuffPlacement = "free"; ShConsumsDB.settings.rebuffDockList = nil
	ns.InitDB()
	check(ns.settings.rebuffDockList == "below:start" and ShConsumsDB.dockMigrated, "a reload: no second pass")
	ShConsumsDB = saved; ns.InitDB()
	check(not chatContains("error in"), "no error")
end
