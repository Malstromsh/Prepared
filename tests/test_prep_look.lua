-- The tracker while preparing: its own background color (the usual one
-- until set), and its title shown even when the title is hidden.
local MONGOOSE = 13452

function RUN()
	login()
	local ns = ShConsums
	local P = ns.Presets
	local p = P.New("Raid")
	P.AddItem(p, MONGOOSE).want = 20
	P.Changed()
	ns.settings.placement = "float"; ns.TrackerUI.Place()
	local look = ns.Look()
	look.showTitle = false
	look.bg = { 0, 0, 0, 0.75 }
	ns.TrackerUI.ApplyLook(); WOW.Advance(1)
	local t = ns.TrackerUI.frame
	check(not t.title:IsShown(), "title hidden")
	-- preparing, no color of its own: the usual one, the title shown
	P.SetPreparing(p.id)
	ns.TrackerUI.Refresh(); WOW.Advance(1)
	check(t.title:IsShown() and t.gear:IsShown(), "title shown while preparing")
	eq(t.backdropColor[4], 0.75, "the usual background until set")
	-- a color of its own
	look.prepBg = { 0.1, 0.2, 0.4, 0.9 }
	ns.TrackerUI.ApplyLook(); WOW.Advance(1)
	eq(t.backdropColor[3], 0.4, "its own background while preparing")
	-- stopped: the usual one, the title hidden again
	P.SetPreparing(nil)
	ns.TrackerUI.Refresh(); WOW.Advance(1)
	eq(t.backdropColor[3], 0, "the usual background again")
	check(not t.title:IsShown(), "title hidden again")
	-- reset: its own color goes
	ns.ConfigUI.ResetSection("tracker")
	check(look.prepBg == nil, "reset")
end
