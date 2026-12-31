-- The tracker while preparing: a darker background by default, the player's
-- own kept (no color of its own since 0.6.0-beta.15), its title shown, compact too.
local MONGOOSE = 13452

function RUN()
	login()
	local ns = ShConsums
	local P = ns.Presets
	local p = P.New("Raid")
	P.AddItem(p, MONGOOSE).want = 20
	P.Changed()
	ns.TrackerUI.Place()
	local look = ns.Look()
	look.compact = true
	look.bg = { 0, 0, 0, 0.75 }
	ns.TrackerUI.ApplyLook(); WOW.Advance(1)
	local t = ns.TrackerUI.frame
	check(not t.title:IsShown(), "compact: no title")
	-- preparing, no color chosen: a darker default, the title shown
	P.SetPreparing(p.id)
	ns.TrackerUI.Refresh(); WOW.Advance(1)
	check(t.title:IsShown() and t.gear:IsShown(), "title shown while preparing")
	eq(t.backdropColor[4], 0.9, "a darker background by default")
	-- the usual one changed by the player: kept while preparing too
	look.bg = { 0.2, 0, 0, 0.5 }
	ns.TrackerUI.ApplyLook(); WOW.Advance(1)
	eq(t.backdropColor[4], 0.5, "the player's own background kept")
	look.bg = { 0, 0, 0, 0.75 }
	-- an old color of its own, left in the saved variables: ignored
	look.prepBg = { 0.1, 0.2, 0.4, 0.9 }
	ns.TrackerUI.ApplyLook(); WOW.Advance(1)
	eq(t.backdropColor[3], 0, "no background of its own while preparing")
	look.prepBg = nil
	-- stopped: compact again; a list, the usual background and its title
	P.SetPreparing(nil)
	ns.TrackerUI.Refresh(); WOW.Advance(1)
	check(not t.title:IsShown(), "compact again: no title")
	look.compact = false
	ns.TrackerUI.ApplyLook(); WOW.Advance(1)
	eq(t.backdropColor[4], 0.75, "a list: its usual opacity")
	check(t.title:IsShown(), "a list: its title")
end
