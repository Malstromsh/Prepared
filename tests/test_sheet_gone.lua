-- The tracker docked to the character sheet, gone (0.6.0-beta.14): an account
-- that had it floats from its first load, at a place in sight, its lock kept;
-- once only. Compact, preparing, reset.
local MONGOOSE, STEW = 13452, 250068

function SETUP()
	for _, id in ipairs({ MONGOOSE, STEW }) do WOW.state.bags[id] = 5 end
	UIParent.width, UIParent.height = 1600, 800
	-- docked, locked (greyed then), its side on the left, never floating
	ShConsumsDB = { settings = { placement = "sheet", trackerLocked = true, look = { side = "left", grow = "down" } } }
end

function RUN()
	login()
	local ns = ShConsums
	local T, P, s = ns.TrackerUI, ns.Presets, ns.settings
	local f = T.frame
	local function Text(pos) return pos and table.concat(pos, " ") or "none" end
	local function At() local a = f.point; return a and ("%s %s %s %s"):format(a[1], a[3], a[4], a[5]) or "none" end

	-- 1. docked before: floating, beside where the sheet opens
	check(s.placement == nil and ns.Look().side == nil, "the old keys gone")
	check(s.trackerLocked == true and s.compactLocked == true, "its lock as it was, the icons' too")
	eq(f:GetParent(), UIParent, "floating")
	eq(Text(s.listPos), "TOPLEFT BOTTOMLEFT 450 695", "beside where the sheet was, saved")
	eq(At(), "TOPLEFT BOTTOMLEFT 450 695", "placed there")
	check(not ns.fromSheet, "once")
	local p = P.New("Raid")
	for _, id in ipairs({ MONGOOSE, STEW }) do P.AddItem(p, id).want = 10 end
	P.Force(p.id); WOW.Advance(1)
	ns.Look().onlyDue = false; T.Refresh()
	check(not CharacterFrame:IsShown() and f:IsShown(), "shown, the sheet closed")
	check(ShConsumsRebuff:IsShown(), "the rebuff button with it")
	-- a reload: nothing moves
	ns.InitDB(); T.Place()
	eq(Text(s.listPos), "TOPLEFT BOTTOMLEFT 450 695", "a reload: the same place")
	check(s.placement == nil and not ns.fromSheet, "a reload: nothing to migrate")

	-- 2. floating once, then docked: its own place back (an older version's key)
	s.placement, s.trackerPos = "sheet", { "TOPLEFT", "BOTTOMLEFT", 20, 700 }
	ns.InitDB(); T.Place()
	eq(Text(s.listPos), "TOPLEFT BOTTOMLEFT 20 700", "its floating place kept")
	eq(At(), "TOPLEFT BOTTOMLEFT 20 700", "placed there")
	check(s.placement == nil and not ns.fromSheet, "migrated")

	-- 3. compact, larger, unlocked: in sight too, its overlay to move it
	s.placement, s.listPos, s.compactPos, s.trackerLocked, s.compactLocked = "sheet", nil, nil, false, false
	-- held by its top left, as the place the sheet gives (no rect here to move it)
	ns.Look().compact, ns.Look().scale, ns.Look().compactDir = true, 2, "rightdown"
	ns.InitDB(); ns.ConfigUI.LookChanged(); WOW.Advance(1)
	eq(Text(s.compactPos), "TOPLEFT BOTTOMLEFT 225 347.5", "in its own units")
	eq(Text(s.listPos), "none", "the list's not known")
	check(f.mover:IsShown(), "unlocked: the overlay")
	check(T.LockGreyed() == nil and T.CenterGreyed() == nil, "its lock and centering offered")
	-- preparing: the list at its own place, then the icons back
	P.SetPreparing(p.id); WOW.Advance(1)
	eq(f.point[1] .. " " .. f.point[3], "TOPLEFT BOTTOMLEFT", "preparing: the list on the left, by its top (it grows downward)")
	check(f:IsShown() and not f.mover:IsShown(), "preparing: shown, no overlay")
	P.SetPreparing(nil); WOW.Advance(1)
	eq(At(), "TOPLEFT BOTTOMLEFT 225 347.5", "the icons back at their place")

	-- 4. reset: the default floating place, nothing of the sheet
	ns.ConfigUI.ResetSection("tracker", true); WOW.Advance(1)
	check(s.placement == nil and s.compactPos == nil and s.listPos == nil and ns.Look().side == nil, "reset: no placement, no place")
	eq(f:GetParent(), UIParent, "reset: floating")
	eq(f.point[1] .. " " .. f.point[3], "BOTTOMLEFT BOTTOMLEFT", "reset: a list above the chat, growing upward")
end
