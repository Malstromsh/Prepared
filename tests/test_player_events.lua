-- The unit events read for the player only are asked of the game for it alone
-- (ns.OnPlayer); the group's keep every unit. Nothing on the hidden button in a
-- fight.
function RUN()
	login()
	local ns = ShConsums
	for _, event in ipairs({ "UNIT_AURA", "UNIT_INVENTORY_CHANGED", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP",
		"UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_DELAYED" }) do
		eq(ns.playerFrame.events[event], "player", event .. " for the player only")
		check(not ns.frame.events[event], event .. " not for every unit")
	end
	for _, event in ipairs({ "UNIT_FLAGS", "UNIT_CONNECTION" }) do
		check(ns.frame.events[event] == true, event .. " for every unit")
	end

	local seen = {}
	ns.OnPlayer("UNIT_TEST", function(event, unit, a, b) seen[#seen + 1] = { event, unit, a, b } end)
	WOW.Fire("UNIT_TEST", "raid5", 1, 2)
	eq(#seen, 0, "another unit: nothing")
	WOW.Fire("UNIT_TEST", "player", 1, 2)
	check(#seen == 1 and seen[1][2] == "player" and seen[1][4] == 2, "the player: the event's values, in their order")
	-- a client without RegisterUnitEvent: every unit, the others left out here
	ns.playerFrame.RegisterUnitEvent = function() error("unknown") end
	ns.OnPlayer("UNIT_TEST2", function() seen[#seen + 1] = true end)
	eq(ns.playerFrame.events.UNIT_TEST2, true, "registered for every unit")
	WOW.Fire("UNIT_TEST2", "raid5")
	eq(#seen, 1, "another unit left out")
	WOW.Fire("UNIT_TEST2", "player")
	eq(#seen, 2, "the player kept")

	-- the button's swipe: not in a fight
	local casts = 0
	UnitCastingInfo = function() casts = casts + 1 end
	WOW.Fire("UNIT_SPELLCAST_START", "player")
	eq(casts, 1, "a cast out of combat: read")
	WOW.state.combat = true
	WOW.Fire("UNIT_SPELLCAST_START", "player"); WOW.Fire("BAG_UPDATE_COOLDOWN"); WOW.Advance(1)
	eq(casts, 1, "in a fight: nothing")
	WOW.state.combat = false
	WOW.Fire("PLAYER_REGEN_ENABLED"); WOW.Advance(1)
	check(casts > 1, "its end: the button drawn again")
end
