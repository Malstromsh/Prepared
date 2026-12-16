-- WoWSims setups merged when only the weapon stones or a potion differ; the
-- stones chosen for the weapons in hand.
local SHARP, WEIGHT, ELEMENTAL = 12404, 12643, 18262

function RUN()
	login()
	local ns = ShConsums
	local function labels(cls)
		local out = {}
		for _, sim in ipairs(ns.Presets.WowSimsForClass(cls)) do out[#out + 1] = ns.ConfigUI.SimLabel(sim) end
		return table.concat(out, " | ")
	end
	-- warriors: Fury and Arms one setup; protection apart
	local war = ns.Presets.WowSimsForClass(1)
	eq(#war, 2, "warriors: 2 setups")
	eq(labels(1), "Arms / Fury | Protection", "warriors' names (by their trees, in order)")
	check(war[1].stones and #war[1].stones.mh == 2 and #war[1].stones.oh == 1, "its stones: two for the main hand, one for the off hand")
	-- hunters: the ranged builds (a mana oil), the melee one (stones), the
	-- sim's default (a stone, the ranged builds' flask)
	eq(labels(4), "DPS", "a class's only setup: its role (every rogue)")
	eq(labels(3), "Beast Mastery / Marksmanship / Survival | Survival melee | Survival", "hunters' names: the trees, the build's own name when two setups share a tree")
	-- warlocks: by their stone; Demonology in both, so by build
	eq(labels(9), "Affliction / Demonology shadow / SM/Ruin | Demonology fire / Destruction", "warlocks' names")

	-- the stones for the weapons in hand
	local weapons = {}
	GetInventoryItemID = function(_, slot) return weapons[slot] end
	local kinds = { [1] = { 2, 8 }, [2] = { 2, 4 }, [3] = { 4, 6 } } -- 2H sword, 1H mace, shield
	GetItemInfoInstant = function(id) local k = kinds[id]; return id, nil, nil, nil, nil, k[1], k[2] end
	if C_Item then C_Item.GetItemInfoInstant = GetItemInfoInstant end
	local fury = war[1]
	weapons = { [16] = 1 } -- a two-handed sword
	eq(ns.Presets.FitStone("mh", fury.stones.mh), SHARP, "a sword: the sharpening stone")
	eq(ns.Presets.FitStone("oh", fury.stones.oh), nil, "nothing in the off hand: no stone")
	weapons = { [16] = 2, [17] = 2 } -- two maces
	eq(ns.Presets.FitStone("mh", fury.stones.mh), WEIGHT, "a mace: the weightstone")
	eq(ns.Presets.FitStone("oh", fury.stones.oh), WEIGHT, "a mace in the off hand: the weightstone (the sharpening stone's sibling)")
	weapons = { [16] = 2, [17] = 3 } -- a mace and a shield
	eq(ns.Presets.FitStone("oh", fury.stones.oh), nil, "a shield: no stone")
	-- imported: the stones it chose
	local p = ns.Presets.New("Fury")
	weapons = { [16] = 1 }
	ns.Presets.ImportWowSims(p, fury)
	local stone
	for _, e in ipairs(p.items) do if e.slot == "auto" then stone = e.id end end
	eq(stone, SHARP, "imported: the stone for the sword, on auto")
	ns.Commands.Run("sims list warrior")
	check(chatContains("WARRIOR") and chatContains("MH: "), "/prep sims shows the merged setups and their stones")
end

-- /prep sims: the welcome shows another class's setups (preview)
local baseMerge = RUN
function RUN()
	baseMerge()
	local ns = ShConsums
	for i = #ns.db.presets, 1, -1 do table.remove(ns.db.presets, i) end
	ns.Presets.Changed()
	ns.Commands.Run("sims")
	local f = ShConsumsConfig
	check(f:IsShown() and f.welcome.classBtn:IsShown(), "preview: the window, a class picker")
	ns.ConfigUI.previewClass = 1
	ns.ConfigUI.Refresh()
	eq(f.welcome.simRows[1].name.text, "Arms / Fury", "the warriors' setups")
	check(f.welcome.simRows[1].button:IsEnabled(), "another class: can be made too, to look at it")
	ns.Commands.Run("sims")
	check(not f.welcome.classBtn:IsShown() and f.welcome.simRows[1].button:IsEnabled(), "off again: this class's setups")
end

-- the icons of the specs a setup is for
local baseIcons = RUN
function RUN()
	baseIcons()
	local ns = ShConsums
	local function icons(cls, i) return #ns.ConfigUI.SimIcons(ns.Presets.WowSimsForClass(cls)[i]) end
	eq(icons(4, 1), 3, "rogues' only setup: the three specs")
	eq(icons(3, 1), 3, "hunters' ranged builds: three icons")
	eq(icons(3, 2), 1, "Survival melee: one")
	eq(icons(1, 1), 2, "warriors' Arms / Fury: two")
	eq(ns.ConfigUI.SimIcons(ns.Presets.WowSimsForClass(11)[3])[1], "Interface\\Icons\\Ability_Druid_CatForm", "the feral cat: its form")
	local row = ShConsumsConfig.welcome.simRows[1]
	check(row.icons[1]:IsShown(), "the welcome's rows show them")
end
