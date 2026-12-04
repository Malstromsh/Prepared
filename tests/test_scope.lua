-- Who sees a preset: its class (default), one character, or all of them.
local MONGOOSE, POISON = 13452, 2892

function RUN()
	login()
	local ns = ShConsums
	local P = ns.Presets
	local function visible(p) for _, q in ipairs(P.Mine()) do if q == p then return true end end return false end

	local classP = P.New("Class")
	local mineP = P.New("Mine")
	P.SetScope(mineP, "char")
	local allP = P.New("All")
	P.AddItem(allP, MONGOOSE)
	P.AddItem(allP, POISON)
	P.SetScope(allP, "all")
	check(classP.scope == nil and mineP.scope == "char" and mineP.owner == ns.CharKey(), "scopes saved")
	check(visible(classP) and visible(mineP) and visible(allP), "this character sees all three")

	-- the poison: a rogue's, left out for a druid
	local enabled = P.Enabled(allP)
	check(#enabled == 1 and enabled[1].id == MONGOOSE, "a consumable of another class left out")
	eq(#ns.Stacking.PresetIds(allP), 1, "and out of the stats")

	-- another character of the same class
	local name = UnitName
	UnitName = function() return "Alt" end
	check(visible(classP) and not visible(mineP) and visible(allP), "an alt of the class: not the other's own preset")
	ns.char.forced = mineP.id
	local active = P.Resolve()
	check(active ~= mineP, "another character's preset cannot be forced here")
	-- the alt cannot take the shared preset away from its maker
	check(not P.CanShare(allP) and not P.SetScope(allP, "char") and allP.scope == "all", "only its maker changes who sees it")
	local copy = P.New("All (copy)", allP)
	check(copy.scope == "char" and copy.owner == "Alt-" .. (GetRealmName() or "?") and #copy.items == 2, "a duplicate is the alt's own")
	P.Delete(copy.id)
	UnitName = name

	-- another class
	local class, classID, className = WOW.class, WOW.classID, WOW.className
	WOW.class, WOW.classID, WOW.className = "ROGUE", 4, "Rogue"
	check(not visible(classP) and visible(allP), "another class: not the class preset, the shared one")
	eq(#P.Enabled(allP), 2, "the rogue gets the poison")
	WOW.class, WOW.classID, WOW.className = class, classID, className

	-- back to the class
	P.SetScope(mineP, "class")
	check(mineP.scope == nil and mineP.owner == nil and visible(mineP), "back to the class")

	-- the menu
	ns.ConfigUI.Show()
	ns.ConfigUI.selected = allP.id
	ns.ConfigUI.Refresh()
	ShConsumsConfig.presetBtn:Click()
	WOW.MenuClick("Only Chat-Bite")
	eq(allP.scope, "char", "Shared with: only this character")
	local row
	for _, r in ipairs(ns.ConfigUI.itemRows) do if r.id == POISON then row = r end end
	check(row and row.info.text:find("not for your class"), "the poison's line says why")
end
