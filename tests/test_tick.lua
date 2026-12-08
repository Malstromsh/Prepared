-- The tracker's second-by-second work: the timers' texts only, a full
-- redraw when a buff turns low or ends, or on an event.
local MONGOOSE = 13452

function SETUP() WOW.state.bags[MONGOOSE] = 5 end

function RUN()
	login()
	ShConsums.Look().onlyDue = false -- every line (the default shows only what needs a refresh)
	local ns = ShConsums
	local p = ns.Presets.New("Raid")
	ns.Presets.AddItem(p, MONGOOSE).want = 5
	ns.settings.placement = "float"; ns.TrackerUI.Place()
	-- the elixir on, an hour left
	local aura = ns.Catalog.Get(MONGOOSE).b
	WOW.state.auras[aura] = { expirationTime = WOW.now + 3600, duration = 3600 }
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	ns.TrackerUI.Refresh()
	local full = 0
	local rows = ns.Tracker.Rows
	ns.Tracker.Rows = function(...) full = full + 1 return rows(...) end
	local t = ShConsumsTracker
	local row
	for _, r in ipairs(t.rows) do if r.data and r.data.id == MONGOOSE then row = r end end
	check(row and row.timed == "item", "the elixir's line has a timer")
	local before = row.right.text
	for _ = 1, 5 do WOW.now = WOW.now + 1; t.scripts.OnUpdate(t, 1) end
	eq(full, 0, "5 seconds: no full redraw")
	check(row.right.text ~= before, "the timer moved: " .. tostring(before) .. " -> " .. tostring(row.right.text))
	-- an event: a full redraw
	ns.Tracker.Changed(); ns.Presets.Changed(); ns.Stock.Changed()
	WOW.Advance(0.01)
	eq(full, 1, "three changes in a frame: one redraw")
	-- the moment it turns low (1h / 12 = 5 min left): a full redraw
	full = 0
	WOW.now = WOW.now + 3600 - 299
	t.scripts.OnUpdate(t, 1)
	check(full == 1 and row.data.state == "low", "turned low: redrawn (" .. tostring(row.data and row.data.state) .. ")")
	ns.Tracker.Rows = rows

	-- a slow moment noted: what, how long
	local clock = 0
	debugprofilestop = function() return clock end
	ns.SafeCall("something slow", function() clock = clock + 7 end)
	local last = ns.spikes[#ns.spikes]
	check(last and last.label == "something slow" and last.ms == 7, "slow moment noted")
	debugprofilestop = nil

	-- /cons perf: the pieces timed, no error (no profiler in the mock)
	debugprofilestop = function() return os.clock() * 1000 end
	ns.Commands.Run("perf")
	WOW.Advance(1)
	check(chatContains("each piece") and chatContains("tracker, each second") and chatContains("a chat line"), "perf report, piece by piece")
	debugprofilestop = nil

	-- /cons demo: made-up characters in Prepare for, then gone
	local mine = #ns.Presets.Mine()
	ns.Commands.Run("demo")
	local others = ns.ConfigUI.OthersPresets()
	check(#others >= 5, "five made-up characters with presets: " .. #others)
	eq(#ns.Presets.Mine(), mine, "this character's presets untouched")
	ns.ConfigUI.Show()
	ShConsumsConfig.presetBtn:Click()
	check(WOW.MenuEntry("Abaddon") and WOW.MenuEntry("Molten Core"), "in the Prepare for menu")
	ns.Commands.Run("demo off")
	eq(#ns.ConfigUI.OthersPresets(), 0, "removed")
end
