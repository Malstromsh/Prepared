-- A lock by form, as its place: the list's (trackerLocked, preparing compact
-- too) and the icons' (compactLocked). The cog's and the minimap button's entry
-- lock the form shown; the migration, the reset.
local MONGOOSE, STEW = 13452, 250068

function SETUP()
	for _, id in ipairs({ MONGOOSE, STEW }) do WOW.state.bags[id] = 5 end
	-- an older version's lock, shared
	ShConsumsDB = { settings = { trackerLocked = true } }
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

	-- migration: the icons start with the shared lock, once
	check(s.trackerLocked == true and s.compactLocked == true, "both locked, as before")
	local function Migrated(settings)
		local db = ShConsumsDB
		ShConsumsDB = { settings = settings }; ns.InitDB()
		local got = tostring(ns.settings.trackerLocked) .. " " .. tostring(ns.settings.compactLocked)
		ShConsumsDB = db; ns.InitDB()
		return got
	end
	eq(Migrated({}), "false false", "a new install: unlocked")
	eq(Migrated({ trackerLocked = false }), "false false", "unlocked before")
	eq(Migrated({ trackerLocked = false, compactLocked = true }), "false true", "migrated: as they are")
	s, look = ns.settings, ns.Look()

	local function Dragged()
		f.scripts.OnDragStart(f)
		local was = f.dragging
		f.scripts.OnDragStop(f)
		return was and true or false
	end
	local function Compact(on) look.compact = on; ns.ConfigUI.LookChanged(); WOW.Advance(0.01) end

	-- the list always moved, the icons never
	s.trackerLocked, s.compactLocked = false, true
	Compact(false)
	check(not T.Locked() and Dragged(), "a list: dragged")
	Compact(true)
	check(T.Locked() and not Dragged() and not f.mover:IsShown(), "compact: locked, no overlay")
	-- preparing compact: the list, its lock
	P.SetPreparing(p.id); WOW.Advance(0.01)
	check(not T.Locked() and Dragged(), "preparing compact: the list's lock")
	P.SetPreparing(nil); WOW.Advance(0.01)
	check(T.Locked() and not Dragged(), "stopped: the icons' again")

	-- the cog's menu: the form shown
	T.OpenMenu(f.gear); WOW.MenuClick("Lock tracker")
	check(not s.compactLocked and not s.trackerLocked and f.mover:IsShown(), "the cog, compact: the icons unlocked")
	Compact(false)
	T.OpenMenu(f.gear); WOW.MenuClick("Lock tracker")
	check(s.trackerLocked and not s.compactLocked, "the cog, a list: the list locked")
	-- the minimap button's
	ns.Minimap.OnClick(nil, "RightButton")
	check(WOW.MenuEntry("Lock tracker").isSelected(), "the minimap button: the list's, locked")
	WOW.MenuClick("Lock tracker")
	check(not s.trackerLocked and not s.compactLocked, "unlocked from there")
	Compact(true)
	ns.Minimap.OnClick(nil, "RightButton"); WOW.MenuClick("Lock tracker")
	check(s.compactLocked and not s.trackerLocked, "compact: the icons locked from there")

	-- reset with the options: both unlocked
	s.trackerLocked, s.compactLocked = true, true
	ns.ConfigUI.ResetSection("tracker", true)
	check(s.trackerLocked == false and s.compactLocked == false, "reset: both")
end
