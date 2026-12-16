-- Dual spec as an activation condition: both (none), spec 1 or spec 2.
local function Switch(spec)
	WOW.state.spec = spec
	WOW.Fire("ACTIVE_TALENT_GROUP_CHANGED", spec, 3 - spec)
	WOW.Advance(1)
end

function RUN()
	login()
	local ns = ShConsums
	local P, C = ns.Presets, ns.Context
	local both = P.New("Both")
	local p = P.New("Second") -- made last: first in the list
	eq(P.Active(), p, "no spec condition: active in spec 1")
	Switch(2)
	eq(P.Active(), p, "and in spec 2")
	Switch(1)

	-- the menu
	ns.ConfigUI.Show()
	ns.ConfigUI.selected = p.id
	ns.ConfigUI.Refresh()
	local f = ShConsumsConfig
	f.activation:Click()
	eq(WOW.MenuEntry("Both specs").parent, "Talent spec", "a submenu of Activation")
	check(WOW.MenuEntry("Spec 1").text:find("(active)", 1, true), "the active spec marked")
	check(not WOW.MenuEntry("Spec 2").text:find("(active)", 1, true), "the other one not")
	WOW.MenuClick("Spec 2")
	check(p.cond.spec[2] and not p.cond.spec[1], "spec 2 chosen")
	eq(P.Active(), both, "spec 1 active: the next preset")
	WOW.Advance(1)
	check(f.activation.text:find("Spec 2"), "in the summary: " .. tostring(f.activation.text))

	-- the switch
	Switch(2)
	eq(P.Active(), p, "spec 2: its preset")
	Switch(1)
	eq(P.Active(), both, "back to spec 1")

	-- a fight started right after the switch: at its end
	local version = C.version
	WOW.state.combat = true
	Switch(2)
	eq(P.Active(), both, "nothing changes in combat")
	WOW.Fire("GROUP_ROSTER_UPDATE"); WOW.Advance(1)
	eq(C.version, version, "another event in combat neither")
	WOW.state.combat = false
	WOW.Fire("PLAYER_REGEN_ENABLED"); WOW.Advance(1)
	eq(P.Active(), p, "after the fight: spec 2's preset")

	-- one choice at a time, then none; a copy keeps it, an export does not
	f.activation:Click()
	WOW.MenuClick("Spec 1")
	check(p.cond.spec[1] and not p.cond.spec[2], "spec 1 instead of spec 2")
	eq(P.Active(), both, "applied at once")
	local copy = P.New("Copy", p)
	check(copy.cond.spec[1] and copy.cond.spec ~= p.cond.spec, "kept by a copy")
	P.Delete(copy.id)
	local data = assert(ns.Share.Decode(ns.Share.Encode(p)))
	eq(data.cond.spec, nil, "not exported")
	f.activation:Click()
	WOW.MenuClick("Both specs")
	check(C.IsAny(p.cond), "both specs: no condition")
	eq(P.Active(), p, "active again")

	-- an unreadable value: the last known spec stays
	p.cond.spec = { [2] = true }
	WOW.state.spec = WOW.SECRET
	C.Update()
	eq(C.spec, 2, "secret: last known spec")

	-- a client without the API: not offered, a saved condition not applied
	C_SpecializationInfo = nil
	C.spec = nil
	p.cond.spec = { [1] = true }
	C.Update(); P.Changed()
	eq(C.spec, nil, "no API: no spec")
	eq(P.Active(), p, "its condition holds nothing back")
	f.activation:Click()
	check(WOW.MenuEntry("Both specs") == nil and WOW.MenuEntry("Talent spec") == nil, "not offered")
	check(WOW.MenuEntry("Places") ~= nil, "the other conditions still there")
end
