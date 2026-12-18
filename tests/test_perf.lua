-- /prep perf: the tracker's redraws of the last fight, every part timed, nothing
-- used nor changed by the measure.
local MONGOOSE, RUM = 13452, 21151

function SETUP() WOW.state.bags[MONGOOSE], WOW.state.bags[RUM] = 5, 5 end

function RUN()
	login()
	ShConsums.Look().hideInCombat = false -- the tracker kept in fights
	local ns = ShConsums
	local P, T = ns.Presets, ns.TrackerUI
	ns.Look().onlyDue = false
	ns.settings.placement = "float"; T.Place()
	local clock = 0
	debugprofilestop = function() clock = clock + 1 return clock end
	local function Perf() WOW.chat = {}; ns.Commands.Run("perf"); WOW.Advance(3) end

	Perf()
	check(chatContains("no fight since"), "no fight yet")
	check(not chatContains("tooltip"), "no preset: its parts left out")

	local p = P.New("Raid")
	P.AddItem(p, MONGOOSE); P.AddItem(p, RUM).light = true
	P.Force(p.id); WOW.Advance(1)
	WOW.state.combat = true; WOW.Fire("PLAYER_REGEN_DISABLED")
	T.Refresh(); T.Refresh()
	WOW.Advance(30)
	WOW.state.combat = false; WOW.Fire("PLAYER_REGEN_ENABLED"); WOW.Advance(1)
	T.Refresh()
	eq(T.lastFight.redraws, 2, "the fight's redraws only")
	local b, mode = ns.Rebuff.button, ns.char.lightMode
	local macro, lock = b:GetAttribute("macrotext1"), ns.Rebuff.mealLock
	Perf()
	check(chatContains("last fight %(30 s%): 2 tracker redraws"), "said")
	for _, part in ipairs({ "button, a press:", "a press in light mode", "button's tooltip", "Rebuff order preview" }) do
		check(chatContains(part), "timed: " .. part)
	end
	check(not chatContains("Craft or buy window"), "Craft or buy closed: left out")
	check(ns.char.lightMode == mode and not P.LightMode(p), "the mode as it was")
	check(b:GetAttribute("macrotext1") == macro and ns.Rebuff.mealLock == lock, "nothing set on the button")
	debugprofilestop = nil
end
