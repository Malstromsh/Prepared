-- One lock for the tracker, the list and the compact icons alike (0.6.0-beta.15:
-- the icons' own lock merged into it). The migration; the cog's (the
-- right-click's) and the minimap button's entry lock both forms; the reset.
local MONGOOSE, STEW = 13452, 250068

function SETUP()
	for _, id in ipairs({ MONGOOSE, STEW }) do WOW.state.bags[id] = 5 end
	-- the icons in use, their own lock on, the list's off
	ShConsumsDB = { settings = { trackerLocked = false, compactLocked = true, look = { compact = true } } }
end

function RUN()
	login()
	WOW.Advance(2)
	local ns = ShConsums
	local T, P, s = ns.TrackerUI, ns.Presets, ns.settings
	local look, f = ns.Look(), T.frame
	look.onlyDue = false
	local p = P.New("Raid")
	for _, id in ipairs({ MONGOOSE, STEW }) do P.AddItem(p, id).want = 10 end
	P.Force(p.id); WOW.Advance(1)

	-- migration: the icons in use, theirs becomes the tracker's
	check(s.trackerLocked == true and rawget(s, "compactLocked") == nil, "compact in use: its lock kept, the key gone")
	local function Migrated(settings)
		local db = ShConsumsDB
		ShConsumsDB = { settings = settings }; ns.InitDB()
		local got = tostring(ns.settings.trackerLocked) .. " " .. tostring(rawget(ns.settings, "compactLocked"))
		ShConsumsDB = db; ns.InitDB()
		return got
	end
	eq(Migrated({}), "false nil", "a new install: unlocked")
	eq(Migrated({ trackerLocked = true, compactLocked = false }), "true nil", "a list in use: the list's lock")
	eq(Migrated({ trackerLocked = true, compactLocked = false, look = { compact = true } }), "false nil", "the icons in use: theirs")
	eq(Migrated({ trackerLocked = true, look = { compact = true } }), "true nil", "no lock of their own: the tracker's")
	s, look = ns.settings, ns.Look()
	s.trackerLocked = false

	local function Dragged()
		f.scripts.OnDragStart(f)
		local was = f.dragging
		f.scripts.OnDragStop(f)
		return was and true or false
	end
	local function Compact(on) look.compact = on; ns.ConfigUI.LookChanged(); WOW.Advance(0.01) end

	-- one lock: both forms follow it, preparing compact too
	s.trackerLocked = true
	Compact(false)
	check(T.Locked() and not Dragged(), "a list: locked")
	Compact(true)
	check(T.Locked() and not Dragged() and not f.mover:IsShown(), "compact: locked, no overlay")
	P.SetPreparing(p.id); WOW.Advance(0.01)
	check(T.Locked() and not Dragged(), "preparing compact: locked too")
	P.SetPreparing(nil); WOW.Advance(0.01)

	-- the cog's (the right-click's) menu, compact and a list: the same lock
	T.OpenMenu(f.mover:IsShown() and f.mover or f)
	check(WOW.MenuEntry("Lock tracker").isSelected(), "compact: its menu, locked")
	WOW.MenuClick("Lock tracker")
	check(not s.trackerLocked and f.mover:IsShown(), "compact: unlocked from its menu, the overlay")
	T.OpenMenu(f.mover); WOW.MenuClick("Lock tracker")
	check(s.trackerLocked and not f.mover:IsShown(), "compact: locked from its menu")
	Compact(false)
	T.OpenMenu(f.gear)
	check(WOW.MenuEntry("Lock tracker").isSelected(), "a list: the same lock, locked")
	WOW.MenuClick("Lock tracker")
	check(not s.trackerLocked and Dragged(), "a list: unlocked, dragged")
	-- the minimap button's
	ns.Minimap.OnClick(nil, "RightButton"); WOW.MenuClick("Lock tracker")
	check(s.trackerLocked, "the minimap button: locked")
	Compact(true)
	ns.Minimap.OnClick(nil, "RightButton")
	check(WOW.MenuEntry("Lock tracker").isSelected(), "compact: the same lock there")
	WOW.MenuClick("Lock tracker")
	check(not s.trackerLocked and f.mover:IsShown(), "compact: unlocked from there")

	-- the Settings tab: one box
	ns.ConfigUI.OpenSettings()
	local o = ns.ConfigUI.options
	check(o.lock and o.compactLock == nil, "one Lock tracker box, no Lock icons")

	-- reset with the options: unlocked
	s.trackerLocked = true
	ns.ConfigUI.ResetSection("tracker", true)
	check(s.trackerLocked == false, "reset: unlocked")
end
