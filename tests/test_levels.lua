-- The level a consumable requires (c.lvl) against its item level (c.il, the
-- rank): what requires none is offered from level 1, the ranks unchanged.
local unitLevel = UnitLevel

local function Listed(list)
	local at = {}
	for i, c in ipairs(list) do at[c.id] = i end
	return at
end

function RUN()
	login()
	local ns = ShConsums
	local Catalog = ns.Catalog
	Catalog.ActiveRoles = function() return { P = true } end
	local level = 1
	UnitLevel = function() return level end

	for id, il in pairs({ [2862] = 5, [3239] = 5, [12451] = 60, [12450] = 60 }) do
		local c = Catalog.byId[id]
		check(c.lvl == 1 and c.il == il, c.n .. ": no level required, its item level kept")
	end
	local dense = Catalog.byId[12404]
	check(dense.lvl == 35 and dense.il == nil, "a level required stays: " .. tostring(dense.lvl))
	for _, c in ipairs(ns.CONSUMABLES) do
		if not c.lvl or c.lvl < 1 then check(false, c.n .. ": without a level") end
	end

	-- level 1: the Rough stones in the Weapon menu, nothing above
	local weapon = Listed(Catalog.List("weapon"))
	check(weapon[2862] and weapon[3239], "level 1: the Rough stones")
	check(not weapon[2863] and not weapon[3240], "level 1: not the Coarse ones")
	local p = ns.Presets.New("Level 1")
	ns.ConfigUI.Show()
	ns.ConfigUI.selected = p.id
	ns.ConfigUI.Refresh()
	ShConsumsConfig.add:Click()
	local found = {}
	for _, e in ipairs(WOW.lastMenu.entries) do
		if e.parent and e.parent:find("^Weapon stones") then
			for _, name in ipairs({ "Rough Sharpening Stone", "Rough Weightstone" }) do
				if e.text:find(name, 1, true) then found[name] = true end
			end
		end
	end
	check(found["Rough Sharpening Stone"] and found["Rough Weightstone"], "Add consumable, level 1: the Rough stones in its Weapon menu")

	-- level 5: what requires none does not hide the ranks of the level
	level = 5
	local elixirs = Listed(Catalog.List("elixir"))
	check(elixirs[2454] and elixirs[12451], "level 5: Minor Strength beside Juju Power")

	-- level 60: ranked by item level, as before
	level = 60
	elixirs = Listed(Catalog.List("elixir"))
	check(elixirs[12451] and elixirs[12460], "level 60: Juju Power and Juju Might")
	check(not elixirs[2454], "level 60: not Minor Strength")
	check(not Listed(Catalog.List("weapon"))[2862], "level 60: not the Rough stone")
	local all = Listed(Catalog.List("elixir", true))
	check(all[12451] < all[2454], "Juju Power ranked above Minor Strength")
	UnitLevel = unitLevel
end
