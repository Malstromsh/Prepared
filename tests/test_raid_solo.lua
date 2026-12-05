-- Raid buffs solo (setting): the own class's buffs the character knows.
function RUN()
	login()
	local ns = ShConsums
	local p = ns.Presets.New("Farm")
	ns.Presets.AddItem(p, 13452)
	ns.Presets.Force(p.id)
	local function keys()
		local out = {}
		for _, r in ipairs(ns.RaidBuffs.Rows(p)) do out[#out + 1] = r.key end
		return table.concat(out, ",")
	end
	eq(keys(), "", "solo, by default: no raid buffs")
	ns.settings.raidSolo = true
	eq(keys(), "", "solo, Mark of the Wild not known yet: nothing")
	WOW.state.spells = { [1126] = true } -- Mark of the Wild, rank 1
	WOW.Fire("SPELLS_CHANGED")
	eq(keys(), "mark", "solo, a druid: its own Mark of the Wild")
	local s = ns.RaidBuffs.Status("mark")
	check(s.group and s.count == 1, "its status: expected")
	check(not ns.RaidBuffs.Status("ai").group, "another class's buff: not in a group")
	-- in a group: the group decides again
	UnitExists = UnitExists or function(u) return u == "player" end
	WOW.state.party = true
	check(not ns.RaidBuffs.Roster().solo, "in a group: the group's roster")
	WOW.state.party = nil
	ns.settings.raidSolo = nil
end
