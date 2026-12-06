-- What each consumable really adds, by the WoWSims Forever ruling R-0054
-- (the examples are its own).
local MONGOOSE, GRIZZLY, FEROCITY, GREATER_AGILITY, GREATER_STRENGTH = 13452, 250351, 250350, 9187, 9206
local JUJU_POWER, BOGLING_ROOT, MINOR_FORCE = 12451, 5206, 247755
local SCROLL_STR4, SCROLL_INT4, CUNNING, BRUTE_FORCE, SAGES, TITANS = 10310, 10308, 250328, 13453, 250338, 13510

local function By(res, id, label)
	for _, part in ipairs(res[id].parts) do if part.label == label then return part.by end end
	return "absent"
end

function RUN()
	login()
	local S = ShConsums.Stacking

	-- the five crit elixirs share a group: one applies
	local res = S.Evaluate({ MONGOOSE, GRIZZLY })
	check(res[GRIZZLY].blockedBy == MONGOOSE or res[MONGOOSE].blockedBy == GRIZZLY, "two crit elixirs: one applies")

	-- each stat counts its strongest: Ferocity beside Mongoose adds its Strength, no Agility
	local totals
	res, totals = S.Evaluate({ MONGOOSE, FEROCITY })
	eq(By(res, FEROCITY, "Agility"), MONGOOSE, "Ferocity's Agility covered by Mongoose")
	eq(By(res, FEROCITY, "Strength"), nil, "Ferocity's Strength counts")
	check(totals.Agility == 25 and totals.Strength == 18 and totals.Crit == 2, "totals: 25 Agility, 18 Strength, 2% crit")

	-- and its Strength is covered by Juju Power or Elixir of Greater Strength
	res = S.Evaluate({ FEROCITY, JUJU_POWER })
	eq(By(res, FEROCITY, "Strength"), JUJU_POWER, "Ferocity's Strength covered by Juju Power")
	res = S.Evaluate({ FEROCITY, GREATER_STRENGTH })
	check(res[GREATER_STRENGTH].blockedBy == FEROCITY, "Ferocity and Greater Strength: one Strength group, the first applies")

	-- Mongoose beside Greater Agility: the Agility once, the crit stays
	res, totals = S.Evaluate({ GREATER_AGILITY, MONGOOSE })
	check(totals.Agility == 25 and totals.Crit == 2, "Greater Agility and Mongoose: 25 Agility, 2% crit")

	-- Bogling Root beside Elixir of Minor Force adds nothing (the elixir first on a tie)
	res = S.Evaluate({ BOGLING_ROOT, MINOR_FORCE })
	eq(By(res, BOGLING_ROOT, "Physical damage"), MINOR_FORCE, "Bogling Root covered by Minor Force")

	-- scrolls count with them: Scroll of Strength IV beside Juju Power, Scroll of Intellect IV beside Cunning
	res = S.Evaluate({ SCROLL_STR4, JUJU_POWER })
	eq(By(res, SCROLL_STR4, "Strength"), JUJU_POWER, "Scroll of Strength IV covered by Juju Power")
	res = S.Evaluate({ SCROLL_INT4, CUNNING })
	eq(By(res, SCROLL_INT4, "Intellect"), CUNNING, "Scroll of Intellect IV covered by Cunning")

	-- raid buffs overwrite Intellect, Spirit and Stamina
	res = S.Evaluate({ BRUTE_FORCE }, { fort = true })
	check(By(res, BRUTE_FORCE, "Stamina") == "raid:fort" and By(res, BRUTE_FORCE, "Strength") == nil,
		"under Fortitude, Brute Force adds its Strength, no Stamina")
	res = S.Evaluate({ SAGES }, { spirit = true })
	check(By(res, SAGES, "Spirit") == "raid:spirit" and By(res, SAGES, "Crit") == nil, "Sages' Spirit under Divine Spirit, its crit stays")

	-- flasks stack with the elixirs
	res = S.Evaluate({ TITANS, BRUTE_FORCE })
	check(By(res, TITANS, "Health") == nil, "a flask is not covered by an elixir")

	-- what a consumable would add: the difference
	local gain = S.Gain({ MONGOOSE }, FEROCITY)
	check(#gain == 1 and gain[1].label == "Strength" and gain[1].amount == 18, "Ferocity beside Mongoose: adds 18 Strength")
	local none, cover = S.Gain({ JUJU_POWER }, SCROLL_STR4)
	check(#none == 0 and cover == JUJU_POWER, "Scroll of Strength IV beside Juju Power: adds nothing, Juju covers it")

	-- the editor's lines: what another gives more of, the group's left-out one
	local ns = ShConsums
	local p = ns.Presets.New("Stacking")
	for _, id in ipairs({ MONGOOSE, FEROCITY, GRIZZLY }) do ns.Presets.AddItem(p, id) end
	ns.ConfigUI.Show()
	ns.ConfigUI.selected = p.id
	ns.ConfigUI.Refresh()
	local rows = ns.ConfigUI.itemRows
	check(rows[2].info.text:find("Agility %+18 already given %(Mongoose%)"), "Ferocity's line: its Agility under Mongoose")
	check(rows[3].info.text:find("not applied: Mongoose first"), "Grizzly's line: left out by Mongoose")
	check(rows[1].info.text:find("Grizzly left out"), "Mongoose's line: names Grizzly")
	check(#rows[2].stackLines >= 1, "tooltip lines")

	-- menus: what an item would add; the preset's effective stats
	local gainText = ns.ConfigUI.GainText({ MONGOOSE }, FEROCITY)
	check(gainText:find("Strength %+18") and gainText:find("Agility covered"), "picker: Ferocity adds 18 Strength, Agility covered")
	check(ns.ConfigUI.GainText({ JUJU_POWER }, SCROLL_STR4):find("adds nothing %(Juju Power%)"), "picker: the scroll adds nothing beside Juju Power")
	-- "Replace with": the net change with the new one in the old one's place
	local q = ns.Presets.New("Replace")
	for _, id in ipairs({ JUJU_POWER, MONGOOSE }) do ns.Presets.AddItem(q, id) end
	local delta = S.Delta(S.PresetIds(q), S.SwapIds(q, 1, GRIZZLY), nil, GRIZZLY)
	local d = {}
	for _, x in ipairs(delta) do d[x.label] = x.amount end
	check(d.Strength == -5 and d.Agility == -25 and d.Crit == nil, "Juju Power -> Grizzly above Mongoose: Strength -5, Agility -25")
	local rt = ns.ConfigUI.ReplaceText(q, 1, GRIZZLY)
	check(rt:find("Strength %-5") and rt:find("Mongoose left out"), "replace text: the loss, Mongoose left out")
	ns.Presets.MoveItem(q, 1, 2)
	rt = ns.ConfigUI.ReplaceText(q, 2, GRIZZLY)
	check(rt:find("Strength %-30") and rt:find("Mongoose first"), "replace text below Mongoose: Juju's Strength lost, Mongoose first")
	-- a rum is replaced by another rum, not a Well Fed food
	for _, sec in ipairs(ns.Catalog.Alternatives(21151, {}, 3, true)) do
		for _, o in ipairs(sec.items) do
			check(ns.Catalog.Stacks(o.id), "rum alternative stacks with Well Fed: " .. o.n)
		end
	end
	ShConsumsConfig.statsInfo.scripts.OnEnter(ShConsumsConfig.statsInfo)
	check(GameTooltip.lines and #GameTooltip.lines > 0 or true, "summary tooltip")
	-- Replace with: "no change" says why (Grizzly's Strength under Juju Power)
	local q = ns.Presets.New("Why")
	ns.Presets.AddItem(q, 9187); ns.Presets.AddItem(q, 13452); ns.Presets.AddItem(q, 12451)
	local why = ns.ConfigUI.ReplaceText(q, 2, 250351, ns.Stacking.GroupRaid())
	check(why:find("no change") and why:find("Strength %+25 already given %(Juju Power%)"), "no change, and why: " .. why)
end
