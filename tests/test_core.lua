-- Presets, conditions, catalog filtering, stock and tracking.
local MONGOOSE, GRIZZLY, SQUID, TITANS, DENSE_WEIGHT, WIZARD_OIL, MAJOR_HEAL = 13452, 250351, 13928, 13510, 12643, 20750, 13446

function SETUP()
	WOW.items[MONGOOSE] = { name = "Elixir of the Mongoose" }
	WOW.state.bags[MONGOOSE] = 2
	WOW.state.bank[MONGOOSE] = 6
end

local function names(list)
	local out = {}
	for _, c in ipairs(list) do out[c.id] = true end
	return out
end

function RUN()
	login()
	local ns = ShConsums
	check(ns.db and ns.char, "saved variables ready")

	-- catalog: feral druid (31 points in the second tree) = physical + tank
	local roles = ns.Catalog.ActiveRoles()
	check(roles.P and roles.T and not roles.C and not roles.H, "feral roles from talents")
	local elixirs = names(ns.Catalog.List("elixir"))
	check(elixirs[MONGOOSE] and elixirs[GRIZZLY], "physical elixirs offered")
	local weapon = names(ns.Catalog.List("weapon"))
	check(weapon[DENSE_WEIGHT], "weightstone offered")
	check(not weapon[WIZARD_OIL], "wizard oil hidden for a feral")
	check(names(ns.Catalog.List("weapon", true))[WIZARD_OIL], "wizard oil with show all")
	local poisons = names(ns.Catalog.List("imbue"))
	check(not poisons[2892], "rogue poison hidden for a druid") -- Deadly Poison
	local potions = names(ns.Catalog.List("potion"))
	check(potions[MAJOR_HEAL], "healing potion is for everyone")
	check(not elixirs[2457], "Elixir of Minor Agility: a lower rank, hidden")
	check(names(ns.Catalog.List("elixir", false, true))[2457], "lower ranks shown on demand")
	UnitLevel = function() return 20 end
	local low = names(ns.Catalog.List("elixir", false, true))
	check(low[2457] and not low[MONGOOSE], "level 20, lower ranks: nothing above level 20")
	check(not names(ns.Catalog.List("elixir"))[MONGOOSE], "level 20: no mongoose")
	check(names(ns.Catalog.List("elixir", true))[MONGOOSE], "show all: everything")
	UnitLevel = nil
	check(elixirs[9187], "Greater Agility kept as the second rank")
	local food = names(ns.Catalog.List("food"))
	check(food[21151] and food[12217], "rum and chili kept whatever their level")
	check(not food[2680], "Spiced Wolf Meat hidden at 60")
	check(names(ns.Catalog.List("conjured"))[7676], "Thistle Tea kept: WoWSims uses it")
	local stones = ns.Catalog.List("conjured")
	local majors = 0
	for _, c in ipairs(stones) do if c.n == "Major Healthstone" then majors = majors + 1 end end
	eq(majors, 0, "no healthstone in the list (the Raid buffs tab's)")
	eq(ns.Catalog.Section(ns.Catalog.Get(MONGOOSE)), "Critical Strike", "mongoose under critical strike")
	eq(ns.Catalog.Section(ns.Catalog.Get(SQUID)), "Crit", "squid under crit")
	eq(ns.Catalog.Section(ns.Catalog.Get(21151)), "Stacks with Well Fed", "rums apart from the Well Fed foods")
	eq(#ns.Catalog.Sections(ns.Catalog.Get(21151)), 1, "a rum not in the Stamina foods")
	local foodSections = ns.ConfigUI.PickerSections(ns.Catalog.List("food"))
	eq(foodSections[#foodSections].label, "Stacks with Well Fed", "the foods beside Well Fed last")
	check(ns.ConfigUI.GainText({ 21151 }, 21114):find("not applied: Rumsey Rum Black Label first"), "Rum Dark beside Black Label: not applied")
	eq(ns.Catalog.Section(ns.Catalog.Get(12217)), "Stacks with Well Fed", "chili apart")
	local ms = ns.Catalog.Sections(ns.Catalog.Get(MONGOOSE))
	check(ms[1] == "Critical Strike" and ms[2] == "Agility" and #ms == 2, "mongoose also under agility")
	local secs = ns.ConfigUI.PickerSections(ns.Catalog.List("elixir", true, true))
	local order = {}
	for i, sec in ipairs(secs) do order[sec.key] = i end
	check(order.strength == 1 and order.agility == 2 and order.stamina and order.intellect and order.spirit
		and order.agility < order.intellect and order.spirit < order["critical strike"], "main stats first, in order")
	local inAgi = false
	for _, c in ipairs(secs[order.agility].items) do if c.id == MONGOOSE then inAgi = true end end
	check(inAgi, "mongoose listed under agility")
	local pot = {}
	for i, sec in ipairs(ns.ConfigUI.PickerSections(ns.Catalog.List("potion", true, true))) do pot[sec.key] = i end
	check(pot.healing == 1 and pot.mana == 2 and pot.combat and pot.protection and pot.other
		and pot.combat < pot.protection and pot.protection < pot.other, "potions by use: healing, mana, ..., combat, protection, other")
	eq(ns.Catalog.Section(ns.Catalog.Get(13455)), "Protection", "stoneshield: protection")
	eq(ns.Catalog.Section(ns.Catalog.Get(18253)), "Health and mana", "rejuvenation: health and mana")
	check(ns.Catalog.Stacks(21114), "Rumsey Rum Dark stacks with food")
	local rums = {}
	for _, c in ipairs(ns.Catalog.List("food")) do rums[c.id] = true end
	check(rums[21151] and rums[21114] and not rums[20709], "picker rums: Black Label and the rank under it, not Light")
	-- alternatives: other ranks first, then the section; the main stat too
	ns.char.roles = { P = true }
	local mg = ns.Catalog.Alternatives(MONGOOSE, {}, 3)
	check(mg[1].label == "Critical Strike" and mg[2] and mg[2].label == "Agility", "mongoose: crit, then agility")
	local agi = {}
	for _, o in ipairs(mg[2].items) do agi[o.n] = true end
	check(agi["Elixir of Greater Agility"], "an agility alternative: Greater Agility")
	local gfp = ns.Catalog.Alternatives(13457, {}, 3) -- Greater Fire Protection
	eq(gfp[1].items[1].n, "Fire Protection Potion", "protection potion: its other rank first")
	-- Winterfall Firewater (group "Attack Power") and Juju Might (stat "Attack power"): one section
	local wf, juju = ns.Catalog.Alternatives(12820, {}, 3), false
	for _, sec in ipairs(wf) do for _, o in ipairs(sec.items) do if o.id == 12460 then juju = true end end end
	check(juju, "Winterfall Firewater: Juju Might offered")
	-- every one of the section, not the closest three: Greater Agility names the Mongoose
	local mongoose = false
	for _, sec in ipairs(ns.Catalog.Alternatives(9187, nil, 12)) do
		for _, o in ipairs(sec.items) do if o.id == 13452 then mongoose = true end end
	end
	check(mongoose, "Greater Agility: the Mongoose offered")
	ns.char.roles = nil

	-- explosives needing Engineering: only for engineers (Ez-Thro for all)
	GetNumSkillLines = function() return #WOW.skills end
	GetSkillLineInfo = function(i) return WOW.skills[i] end
	WOW.skills = { "Herbalism", "Alchemy" }
	ns.Catalog.ResetProfessions()
	local ex = names(ns.Catalog.List("explosive"))
	check(not ex[16005] and ex[18588], "not an engineer: no Dark Iron Bomb, Ez-Thro Dynamite II offered")
	WOW.skills = { "Engineering" }
	ns.Catalog.ResetProfessions()
	check(names(ns.Catalog.List("explosive"))[16005], "engineer: Dark Iron Bomb offered")
	GetNumSkillLines, GetSkillLineInfo = nil, nil
	ns.Catalog.ResetProfessions()
	-- potions by role and mana
	local function PotionNames()
		local out = {}
		for _, c in ipairs(ns.Catalog.List("potion")) do out[c.n] = true end
		return out
	end
	local savedClass = { WOW.class, WOW.className, WOW.classID }
	WOW.class, WOW.className, WOW.classID = "WARRIOR", "WARRIOR", 1
	ns.char.roles = { P = true }
	local pots = PotionNames()
	check(pots["Major Healing Potion"] and pots["Major Frenzy Potion"], "warrior: healing and frenzy")
	check(not pots["Major Mana Potion"] and not pots["Major Spellblasting Potion"] and not pots["Major Mender's Potion"],
		"warrior: no mana, spellblasting or mender's")
	WOW.class, WOW.className, WOW.classID = savedClass[1], savedClass[2], savedClass[3]
	ns.char.roles = { C = true }
	pots = PotionNames()
	check(pots["Major Mana Potion"] and pots["Major Spellblasting Potion"] and not pots["Major Frenzy Potion"],
		"caster druid: mana and spellblasting, no frenzy")
	ns.char.roles = { C = true }
	check(not names(ns.Catalog.List("elixir"))[MONGOOSE], "manual roles: caster")
	ns.char.roles = nil

	-- presets and conditions
	local raid = ns.Presets.New("Raid")
	raid.cond.instance = { raid = true }
	raid.cond.size = { [10] = true, [20] = true }
	local brd = ns.Presets.New("BRD farm")
	brd.cond.places = { ["inst:230"] = true }
	brd.cond.group = { solo = true }
	local farm = ns.Presets.New("Manual farm")
	farm.auto = false
	local default = ns.Presets.New("Default")
	ns.Presets.Move(default.id, 1); ns.Presets.Move(default.id, 1); ns.Presets.Move(default.id, 1)
	eq(ns.Presets.Mine()[4], default, "default moved last")
	ns.Presets.Changed()
	eq(ns.Presets.Active(), default, "open world: default")

	WOW.GoTo(nil, { id = 409, name = "Molten Core", type = "raid", max = 20 })
	WOW.state.raid = true
	WOW.Fire("GROUP_ROSTER_UPDATE"); WOW.Advance(1)
	eq(ns.Presets.Active(), raid, "raid 20: raid preset")
	check(not chatContains("Raid"), "nothing in the chat (test_chat.lua: the tracker)")
	WOW.GoTo(nil, { id = 409, name = "Molten Core", type = "raid", max = 40 })
	eq(ns.Presets.Active(), default, "raid 40 does not match the size")

	WOW.state.raid = false
	WOW.GoTo(nil, { id = 230, name = "Blackrock Depths", type = "party", max = 5 })
	eq(ns.Presets.Active(), brd, "solo in BRD: farm preset")
	check(ns.db.placeNames["inst:230"] == "Blackrock Depths", "visited instance named")
	WOW.state.party = true
	WOW.Fire("GROUP_ROSTER_UPDATE"); WOW.Advance(1)
	eq(ns.Presets.Active(), default, "BRD in a group: not the solo preset")

	ns.Presets.Force(farm.id)
	local p, how = ns.Presets.Active()
	check(p == farm and how == "forced", "forced manual preset")
	WOW.GoTo(1427)
	eq(ns.Presets.Active(), farm, "forced survives a zone change")
	ns.Commands.Run("auto")
	eq(ns.Presets.Active(), default, "/shc auto")
	ns.Commands.Run("force man")
	eq(ns.Presets.Active(), farm, "/shc force by name prefix")
	ns.Presets.Force(nil)

	-- stacking
	ns.Presets.AddItem(default, MONGOOSE)
	ns.Presets.AddItem(default, GRIZZLY)
	ns.Presets.AddItem(default, SQUID)
	ns.Presets.AddItem(default, DENSE_WEIGHT)
	local second = ns.Presets.AddItem(default, DENSE_WEIGHT)
	eq(#default.items, 4, "an item is added once")
	local stone2 = ns.Presets.AddItem(default, 12404) -- Dense Sharpening Stone
	eq(stone2.slot, "auto", "a stone: on the weapons it goes on")
	default.items[4].slot, stone2.slot = "mh", "oh" -- by hand, for what follows
	local conflicts = ns.Presets.Conflicts(default)
	check(conflicts[1] and conflicts[2], "mongoose and grizzly do not stack")
	check(not conflicts[3], "food alone is fine")
	local stew = ns.Presets.New("Stew and rum")
	ns.Presets.AddItem(stew, 250068) -- Savory Turtle Stew, stamina
	ns.Presets.AddItem(stew, 21151)  -- Rumsey Rum Black Label, stamina
	check(next(ns.Presets.Conflicts(stew)) == nil, "rum stacks with a stamina food")
	ns.Presets.AddItem(stew, 21114)  -- Rumsey Rum Dark
	local rc = ns.Presets.Conflicts(stew)
	check(rc[2] and rc[3] and not rc[1], "two rums do not stack, the stew is fine")
	ns.Presets.Delete(stew.id)
	ns.Presets.Force(nil)
	local chili = ns.Presets.AddItem(default, 12217) -- Dragonbreath Chili stacks with Well Fed
	conflicts = ns.Presets.Conflicts(default)
	check(not conflicts[#default.items], "chili stacks with the food")
	ns.Presets.AddItem(default, 13931) -- Nightfin Soup: a second Well Fed food
	conflicts = ns.Presets.Conflicts(default)
	check(conflicts[3] and conflicts[#default.items], "two Well Fed foods do not stack")
	table.remove(default.items); table.remove(default.items)
	ns.Presets.RemoveItem(default, 2)

	-- shopping: bank counted while open, remembered after
	default.items[1].want = 5
	local row = ns.Presets.Shopping(default)[1]
	eq(row.bank, 0, "bank unknown before a visit")
	WOW.bankOpen = true
	WOW.Fire("BANKFRAME_OPENED")
	check(not chatContains("bank"), "nothing in the chat (test_chat.lua: the tracker's line)")
	WOW.bankOpen = false
	WOW.Fire("BANKFRAME_CLOSED")
	row = ns.Presets.Shopping(default)[1]
	check(row.bank == 6 and row.need == 3 and row.fromBank == 3 and row.toGet == 0, "bank remembered: take 3")
	WOW.state.bank[MONGOOSE] = 1
	ns.char.bank[MONGOOSE] = 1
	row = ns.Presets.Shopping(default)[1]
	check(row.fromBank == 1 and row.toGet == 2, "partly from bank")

	-- healthstones: not in presets (the Raid buffs tab's)
	check(ns.Presets.AddItem(farm, 9421) == nil, "no healthstone in a preset")

	-- tracking
	local now = WOW.now
	WOW.state.auras[1250986] = { expirationTime = now + 3000 } -- Grizzly, not in the preset: no Agility, it does not cover Mongoose
	WOW.state.auras[999] = { expirationTime = now + 800, icon = 136000, name = "Well Fed" }
	WOW.state.weapon.mh = { left = 1200 * 1000, id = 1703 }
	WOW.state.weapon.oh = { left = 1200 * 1000, id = 9999 }
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	local rows = ns.Tracker.Rows(default)
	eq(rows[1].state, "missing", "a weaker elixir of its group, not in the preset: due")
	eq(rows[1].via, nil, "not covered by Grizzly")
	WOW.state.auras[1250986] = nil
	WOW.state.auras[17538] = { expirationTime = now + 3000 } -- Mongoose itself
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	rows = ns.Tracker.Rows(default)
	eq(rows[1].state, "active", "elixir on")
	eq(rows[2].state, "active", "food via Well Fed")
	eq(rows[3].state, "active", "weightstone on main hand")
	eq(rows[4].state, "other", "off hand has another enchant")
	WOW.Advance(1080)
	rows = ns.Tracker.Rows(default)
	eq(rows[3].state, "low", "weightstone under 1/12 of 30 min")
	eq(rows[2].state, "missing", "food expired")

	-- due again under a share of the buff's duration (1/12)
	WOW.state.auras[17538] = { expirationTime = WOW.now + 100, duration = 900 } -- 15 min buff, 1:40 left
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	ns.settings.refreshMin = 0
	eq(ns.Tracker.Rows(default)[1].state, "active", "15 min buff: not due with 1:40 left")
	WOW.Advance(40)
	eq(ns.Tracker.Rows(default)[1].state, "low", "15 min buff: due under 1:15")
	ns.settings.refreshMin = 120
	WOW.state.auras[17538] = { expirationTime = WOW.now + 110, duration = 900 }
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	eq(ns.Tracker.Rows(default)[1].state, "low", "15 min buff: due under the 2 min minimum")
	WOW.state.auras[17538] = { expirationTime = WOW.now + 250, duration = 3600 }
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	eq(ns.Tracker.Rows(default)[1].state, "low", "1 h buff: due under 5 min")
	ns.settings.refreshShare = 20
	eq(ns.Tracker.Rows(default)[1].state, "active", "1/20: not yet with 4 min left")
	ns.settings.refreshShare = 12
	WOW.state.auras[17538] = { expirationTime = WOW.now + 3000 }
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)

	-- combat: no reading, the last one counts down
	WOW.state.combat = true
	WOW.state.auras = {}
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	rows = ns.Tracker.Rows(default)
	eq(rows[1].state, "active", "combat keeps the last reading")
	WOW.state.combat = false
	WOW.Fire("PLAYER_REGEN_ENABLED"); WOW.Advance(1)
	rows = ns.Tracker.Rows(default)
	eq(rows[1].state, "missing", "out of combat: read again")

	-- secret aura fields: present, time unknown
	WOW.state.secretAuras = true
	WOW.state.auras[17538] = { expirationTime = now + 3000 }
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	rows = ns.Tracker.Rows(default)
	check(rows[1].state == "active" and rows[1].expires == nil, "secret time: active, unknown end")
	WOW.state.secretAuras = false

	-- custom item
	check(ns.Catalog.AddCustom(123456), "custom item added")
	WOW.items[123456] = { name = "Forever Brew", spellID = 4242 }
	ns.Catalog.Build()
	local e = ns.Presets.AddItem(default, 123456)
	eq(ns.Catalog.Get(123456).b, 4242, "custom buff from the item spell")

	ns.Commands.Run("list")
	check(chatContains("shopping list for Default"), "/shc list")
	check(chatContains("^|cff33ccffPrepared|r: "), "chat shows Prepared")
	for _, l in ipairs(WOW.chat) do check(not l:find("ShConsums"), "no ShConsums in the chat: " .. l) end
	eq(SlashCmdList.SHCONSUMS ~= nil and SLASH_SHCONSUMS1, "/prep", "slash command")

	-- presets of another class are ignored
	WOW.className, WOW.class, WOW.classID = "Warrior", "WARRIOR", 1
	eq(#ns.Presets.Mine(), 0, "warrior sees no druid preset")
	check(ns.Presets.Match() == nil, "no match for the warrior")
end
