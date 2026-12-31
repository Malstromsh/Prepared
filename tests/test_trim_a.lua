-- Fewer settings, block A (0.6.0-beta.15): seven settings gone, their default
-- fixed. Their saved values erased once, a hidden border kept hidden by its
-- opacity; no active preset: neither the tracker nor the rebuff button (the raid
-- buffs alone with Show without active preset); a list always with its title;
-- the shopping line in the capitals and at the bank; the flask after the meal;
-- the Activation menu without its Auto box.
local MONGOOSE, STEW, TITANS = 13452, 250068, 13510

function SETUP()
	ShConsumsDB = { settings = {
		betaSeen = true, tipsSeen = true,
		hideNoPreset = false, flaskAfterMeal = false,
		look = { showTitle = false, shopCapitalOnly = false, prepBg = { 0.1, 0.2, 0.4, 0.9 },
			borderShown = false, border = { 1, 0, 0, 0.8 } },
	} }
	GetNumGroupMembers = function() return 2 end
	GetRaidRosterInfo = function(i) local c = ({ "DRUID", "PRIEST" })[i]; if c then return "P" .. i, 0, 1, 60, c, c, "", true, false end end
	UnitIsUnit = function(a, b) return a == "raid1" and b == "player" end
	for _, id in ipairs({ MONGOOSE, STEW, TITANS }) do WOW.state.bags[id] = 5 end
end

function RUN()
	login()
	local ns = ShConsums
	local s, look = ns.settings, ns.Look()

	-- 1. the migration: once, the saved values go
	for _, k in ipairs({ "hideNoPreset", "flaskAfterMeal" }) do eq(rawget(s, k), nil, "erased: " .. k) end
	for _, k in ipairs({ "showTitle", "shopCapitalOnly", "prepBg", "borderShown" }) do eq(rawget(look, k), nil, "erased: " .. k) end
	local b = look.border
	check(b[1] == 1 and b[2] == 0 and b[3] == 0 and b[4] == 0, "a hidden border: its color, opacity 0")
	check(ShConsumsDB.trimA, "once per account")
	local saved = ShConsumsDB
	-- hidden with the default color: the default's, opacity 0
	ShConsumsDB = { settings = { look = { borderShown = false } } }; ns.InitDB()
	b = ns.Look().border
	check(b[1] == 0.4 and b[4] == 0 and ns.LOOK_DEFAULTS.border[4] == 0.9, "the default color, opacity 0, the default untouched")
	-- shown: nothing written
	ShConsumsDB = { settings = { look = { borderShown = true } } }; ns.InitDB()
	check(rawget(ns.Look(), "border") == nil and rawget(ns.Look(), "borderShown") == nil, "a border shown: nothing written")
	-- once only: a key written again since stays (no second pass)
	ShConsumsDB = saved; ShConsumsDB.settings.hideNoPreset = false; ns.InitDB()
	eq(rawget(ns.settings, "hideNoPreset"), false, "a reload: no second pass")
	ns.settings.hideNoPreset = nil
	s, look = ns.settings, ns.Look()
	local T, R, tracker, button = ns.TrackerUI, ns.Rebuff, ShConsumsTracker, ShConsumsRebuff
	-- drawn at opacity 0
	local border
	tracker.SetBackdropBorderColor = function(_, ...) border = { ... } end
	T.ApplyLook()
	eq(border and border[4], 0, "the tracker's border drawn at opacity 0")

	-- 2. no active preset: neither the tracker nor the rebuff button
	s.rebuffConfirmWorld = false
	local function Refresh() T.Refresh(); R.Refresh(); WOW.Advance(1) end
	T.Place(); R.Place(); Refresh()
	check(ns.Presets.Active() == nil, "no preset")
	check(not tracker:IsShown() and not button:IsShown(), "docked: neither the tracker nor the button")
	s.rebuffPlacement, s.rebuffLocked = "free", true
	R.Place(); Refresh()
	check(not tracker:IsShown() and not button:IsShown(), "floating, locked: neither")
	-- in a group, Show without active preset: the raid buffs, never the button
	WOW.state.raid = true; WOW.Fire("GROUP_ROSTER_UPDATE"); WOW.Advance(2)
	local function RaidLines()
		local n = 0
		for _, row in ipairs(T.rows) do if row:IsShown() and row.data and row.data.raid then n = n + 1 end end
		return n
	end
	s.raidNoPreset = true; Refresh()
	check(tracker:IsShown() and RaidLines() > 0, "Show without active preset: the raid buffs")
	check(not button:IsShown(), "floating: the button still hidden")
	s.rebuffPlacement = "tracker"
	R.Place(); Refresh()
	check(tracker:IsShown() and not button:IsShown(), "docked: the button still hidden")
	s.raidNoPreset = nil; Refresh()
	check(not tracker:IsShown() and not button:IsShown(), "without it: both hidden")

	-- 3. a preset: a list, always with its title and its cog
	local p = ns.Presets.New("Raid")
	for _, id in ipairs({ MONGOOSE, STEW, TITANS }) do ns.Presets.AddItem(p, id).want = 10 end
	ns.Presets.Force(p.id)
	look.onlyDue = false; Refresh()
	check(tracker:IsShown() and tracker.title:IsShown() and tracker.gear:IsShown(), "a list: its title and its cog")

	-- 4. the shopping line: in the capitals and at the bank only
	T.InCapital = function() return false end; T.Refresh()
	eq(T.footerTip, nil, "outside a capital: no shopping line")
	check(not tracker.prepBtn:IsShown(), "nor Prepare")
	T.InCapital = function() return true end; T.Refresh()
	check(T.footerTip ~= nil and tracker.prepBtn:IsShown(), "in a capital: the shopping line and Prepare")
	T.InCapital = function() return false end
	WOW.bankOpen = true; WOW.Fire("BANKFRAME_OPENED"); WOW.Advance(1); T.Refresh()
	check(T.footerTip ~= nil, "at the bank: the shopping line")
	WOW.bankOpen = false; WOW.Fire("BANKFRAME_CLOSED"); WOW.Advance(1)

	-- 5. the flask: after the meal, whatever was saved
	eq(R.PhaseText(6), "flask, last (after the meal)", "the flask: after the meal")

	-- 6. the Settings tab and the Activation menu
	local C = ns.ConfigUI
	C.OpenSettings()
	local o = C.options
	for _, k in ipairs({ "hideNoPreset", "showTitle", "shopCapital", "prepBg", "borderShown", "flaskAfter" }) do
		eq(o[k], nil, "no box: " .. k)
	end
	C.SelectPage(1); C.selected = p.id; C.Refresh()
	C.frame.activation:Click()
	check(WOW.MenuEntry("Activate automatically") == nil and WOW.MenuEntry("Instance type") ~= nil,
		"Activation: its conditions, no Auto box (the Auto / Never control does it)")
	check(not chatContains("error in"), "no error")
end
