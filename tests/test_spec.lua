-- Dual spec as an activation condition: both (none), primary or secondary.
local NO_DUAL = "no dual spec on this character"
local ns, P, C, f

local function Switch(spec)
	WOW.state.spec = spec
	WOW.Fire("ACTIVE_TALENT_GROUP_CHANGED", spec, 3 - spec)
	WOW.Advance(1)
end
local function Offered() return WOW.MenuEntry("Talent spec") ~= nil end
local function Entry(text)
	for _, e in ipairs(WOW.lastMenu.entries) do
		if e.parent == "Talent spec" and e.text:find(text, 1, true) then return e end
	end
end

function SETUP()
	WOW.state.specPoints = { { 0, 0, 0 }, { 0, 0, 0 } } -- level 5: no talents
end

function RUN()
	login()
	ns = ShConsums
	P, C = ns.Presets, ns.Context
	local both = P.New("Both presets")
	local p = P.New("Second") -- made last: first in the list
	ns.ConfigUI.Show()
	f = ShConsumsConfig
	ns.ConfigUI.selected = p.id
	ns.ConfigUI.Refresh()

	-- level 5, no talents
	check(C.dualSpec == false and C.spec == nil, "level 5: no dual spec")
	eq(P.Active(), p, "level 5: active")
	f.activation:Click()
	check(not Offered() and WOW.MenuEntry(NO_DUAL) == nil, "level 5: the menu as before")
	check(WOW.MenuEntry("Places") ~= nil, "with the other conditions")
	eq(C.SpecLabel(1), "Primary", "no talents: no tree")

	-- talents, not dual spec; a shared preset set to Secondary
	WOW.state.specPoints[1] = { 31, 5, 0 }
	WOW.Fire("PLAYER_TALENT_UPDATE"); WOW.Advance(1)
	p.cond.spec = { [2] = true }
	P.Changed(); WOW.Advance(1)
	eq(P.Active(), p, "without dual spec, a Secondary preset is active")
	check(C.IsAny(p.cond) and C.DescribeCond(p.cond) == "anywhere", "it counts as Both")
	check(f.activation.text:find("Anywhere", 1, true) and f.activation.text:find("|cff%x+Secondary · " .. NO_DUAL), "said in grey: " .. f.activation.text)
	f.activation:Click()
	check(not Offered(), "the condition not offered")
	eq(WOW.MenuEntry(NO_DUAL).kind, "title", "the menu says why")
	eq(p.cond.spec[2], true, "the condition kept")

	-- dual spec bought in a fight's time: read after it
	local version = C.version
	WOW.state.combat = true
	WOW.state.specs = 2
	WOW.Fire("PLAYER_TALENT_UPDATE"); WOW.Advance(1)
	WOW.Fire("GROUP_ROSTER_UPDATE"); WOW.Advance(1)
	check(C.version == version and not C.dualSpec, "not read in combat")
	WOW.state.combat = false
	WOW.Fire("PLAYER_REGEN_ENABLED"); WOW.Advance(1)
	check(C.dualSpec and C.spec == 1, "read after the fight")
	eq(P.Active(), both, "the condition applies from then on")
	check(not f.activation.text:find(NO_DUAL, 1, true) and f.activation.text:find("Secondary", 1, true), "the note gone: " .. f.activation.text)

	-- the menu: the game's names, the tree with the most points
	f.activation:Click()
	check(Offered() and WOW.MenuEntry(NO_DUAL) == nil, "offered")
	check(Entry("Primary").text:find("Primary (Balance)", 1, true) and Entry("Primary").text:find("(active)", 1, true), "Primary (Balance), active")
	check(Entry("Primary").text:find("^|TInterface\\Icons\\Spell_Nature_StarFall:"), "its tree's icon: " .. Entry("Primary").text)
	eq(Entry("Secondary").text, "Secondary", "an empty set: no tree, no icon")
	check(Entry("Secondary").isSelected() and not Entry("Both").isSelected(), "the choice marked")
	WOW.state.specPoints[2] = { 0, 21, 30 }
	eq(C.SpecLabel(2), "Secondary (Restoration)", "the tree with the most points")
	WOW.state.specPoints[2] = { 0, 30, 21 }
	WOW.Fire("PLAYER_TALENT_UPDATE"); WOW.Advance(1)
	check(f.activation.text:find("Secondary (Feral Combat)", 1, true), "the summary follows the talents: " .. f.activation.text)

	-- the switch, also just before a fight
	Switch(2)
	eq(P.Active(), p, "secondary: its preset")
	WOW.state.combat = true
	Switch(1)
	eq(P.Active(), p, "nothing changes in combat")
	WOW.state.combat = false
	WOW.Fire("PLAYER_REGEN_ENABLED"); WOW.Advance(1)
	eq(P.Active(), both, "after the fight: primary")

	-- one choice at a time, then none; a copy keeps it, an export does not
	f.activation:Click()
	Entry("Primary").setSelected()
	check(p.cond.spec[1] and not p.cond.spec[2], "primary instead of secondary")
	eq(P.Active(), p, "applied at once")
	local copy = P.New("Copy", p)
	check(copy.cond.spec[1] and copy.cond.spec ~= p.cond.spec, "kept by a copy")
	P.Delete(copy.id)
	eq(assert(ns.Share.Decode(ns.Share.Encode(p))).cond.spec, nil, "not exported")
	f.activation:Click()
	Entry("Both").setSelected()
	check(next(p.cond) == nil and C.IsAny(p.cond), "both: no condition")

	-- values that cannot be read: the last ones known
	WOW.state.spec = WOW.SECRET
	C.Update()
	check(C.dualSpec and C.spec == 1, "secret spec")
	WOW.state.specs = WOW.SECRET
	C.Update()
	check(C.dualSpec and C.spec == 1, "secret count")

	-- bought with no event seen: read when the menu opens
	WOW.state.specs, WOW.state.spec = 1, 1
	C.Update()
	check(not C.dualSpec, "one set")
	WOW.state.specs = 2
	f.activation:Click()
	check(Offered(), "offered as the menu opens")

	-- a client without the API
	C_SpecializationInfo, C_Traits, GetNumSpecGroups = nil, nil, nil
	p.cond.spec = { [2] = true }
	C.Update(); P.Changed()
	eq(P.Active(), p, "no API: holds nothing back")
	eq(C.SpecLabel(2), "Secondary", "no API: no tree")
	f.activation:Click()
	check(not Offered(), "no API: not offered")
end
