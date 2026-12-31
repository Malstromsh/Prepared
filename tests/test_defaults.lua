-- The defaults are read, never written (0.6.0-beta.15). An account from before,
-- where each default was written at the first login: once, the values equal to
-- today's default go (taken for untouched), the others stay. A default changed
-- later then reaches whoever never touched it; Reset goes back to nil.

function SETUP()
	ShConsumsDB = { settings = {
		-- as an older version wrote them: the defaults...
		trackerLocked = false, rebuffConfirmWorld = true, rebuffDockList = "below:start",
		rebuffLocked = false, -- the button's old default (unlocked), locked now: no choice
		-- ...and choices
		refreshShare = 6, rebuffDockCompact = "left:end",
		look = {
			bg = { 0, 0, 0, 0.75 }, border = { 0.4, 0.4, 0.4, 0.9 }, scale = 1, onlyDue = true, compactSize = 34,
			width = 260, compactSweep = false, compactDir = "leftup",
		},
	} }
end

function RUN()
	login()
	local ns = ShConsums
	local s, look = ns.settings, ns.Look()

	-- 1. the old defaults gone, the choices kept
	for _, k in ipairs({ "trackerLocked", "rebuffConfirmWorld", "rebuffDockList", "rebuffLocked" }) do
		eq(rawget(s, k), nil, "setting equal to the default, dropped: " .. k)
	end
	for _, k in ipairs({ "bg", "border", "scale", "onlyDue", "compactSize" }) do
		eq(rawget(look, k), nil, "look equal to the default, dropped: " .. k)
	end
	eq(rawget(s, "refreshShare"), 6, "a chosen setting kept")
	eq(rawget(s, "rebuffDockCompact"), "left:end", "a chosen place kept")
	eq(s.rebuffLocked, true, "the rebuff button: locked by default")
	eq(rawget(look, "width"), 260, "a chosen look kept")
	eq(rawget(look, "compactSweep"), false, "a chosen box off kept")
	eq(rawget(look, "compactDir"), "leftup", "a chosen direction kept")
	check(ShConsumsDB.defaultsDropped, "once per account")

	-- 2. read through: the defaults as before
	eq(s.trackerLocked, false, "read: the default setting")
	eq(s.rebuffConfirmWorld, true, "read: a box on by default")
	eq(look.scale, 1, "read: the default scale")
	eq(look.bg[4], 0.75, "read: the default color")
	eq(look.hideInCombat, true, "read: hide in combat")
	eq(rawget(look, "hideInCombat"), nil, "its old migration's value dropped too")

	-- 3. a default changed in a later version reaches the untouched, not the others
	local old = ns.LOOK_DEFAULTS.compactSize
	ns.LOOK_DEFAULTS.compactSize = 40
	eq(look.compactSize, 40, "untouched: the new default")
	ns.LOOK_DEFAULTS.compactSize = old
	ns.DEFAULT_SETTINGS.refreshShare = 20
	eq(s.refreshShare, 6, "chosen: kept over a new default")
	ns.DEFAULT_SETTINGS.refreshShare = 12

	-- 4. a reload: nothing dropped again (a value set to the default since is a choice)
	s.rebuffConfirmWorld = true
	ns.InitDB()
	s, look = ns.settings, ns.Look()
	eq(rawget(s, "rebuffConfirmWorld"), true, "a reload: no second drop")
	eq(s.trackerLocked, false, "a reload: the defaults still read")
	eq(rawget(look, "width"), 260, "a reload: the choices still there")

	-- 5. the defaults never changed by a write (a color is a new table)
	look.bg = { 1, 0, 0, 1 }
	eq(ns.LOOK_DEFAULTS.bg[1], 0, "a color chosen: the default untouched")

	-- 6. Reset: back to nil, the defaults read
	look.scale, s.rebuffConfirmWorld = 1.5, false
	ns.ConfigUI.ResetSection("tracker", true)
	ns.ConfigUI.ResetSection("rebuff", true)
	eq(rawget(look, "bg"), nil, "reset: the color back to nil")
	eq(rawget(look, "width"), nil, "reset: the width back to nil")
	eq(look.width, 214, "reset: the default width read")
	eq(rawget(s, "rebuffConfirmWorld"), nil, "reset everything: an option back to nil")
	eq(s.rebuffConfirmWorld, true, "reset: its default read")

	-- 7. a new install: nothing written
	ShConsumsDB = nil
	ns.InitDB()
	local n = 0
	for k in pairs(ShConsumsDB.settings.look) do n = n + 1 end
	eq(n, 0, "a new install: no look saved")
	eq(rawget(ShConsumsDB.settings, "rebuffConfirmWorld"), nil, "a new install: no default setting saved")
	eq(ns.settings.rebuffConfirmWorld, true, "a new install: read")
end
