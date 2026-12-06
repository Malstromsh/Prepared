-- Every consumable WoWSims sets up for a spec is offered by the item picker
-- to a level 60 character of that spec (its roles from its talents), with
-- the default filters (no "Show all", no "Show lower ranks").
local CLASS = { [1] = "WARRIOR", [2] = "PALADIN", [3] = "HUNTER", [4] = "ROGUE", [5] = "PRIEST", [7] = "SHAMAN",
	[8] = "MAGE", [9] = "WARLOCK", [11] = "DRUID" }
local ROLES = {
	DRUID = { Balance = "C", ["Feral bear"] = "PT", ["Feral cat"] = "PT", Restoration = "H" },
	PALADIN = { Holy = "H", Protection = "TP", Retribution = "P" },
	PRIEST = { DPS = "C", Healer = "H" },
	SHAMAN = { Elemental = "C", Enhancement = "P", Restoration = "H" },
	WARRIOR = { DPS = "P", Protection = "TP" },
	HUNTER = { DPS = "P" }, ROGUE = { DPS = "P" }, MAGE = { DPS = "C" }, WARLOCK = { DPS = "C" },
}

function RUN()
	login()
	local ns = ShConsums
	local total, missing = 0, {}
	for _, sim in ipairs(ns.WOWSIMS_PRESETS) do
		local class = CLASS[sim.cls]
		WOW.class, WOW.className, WOW.classID = class, class, sim.cls
		local roles = {}
		for r in ROLES[class][sim.spec]:gmatch(".") do roles[r] = true end
		ns.char.roles = roles
		for _, it in ipairs(sim.items) do
			total = total + 1
			local c = ns.Catalog.Get(it[1])
			-- healthstones: the Raid buffs tab's, never offered
			local found = ns.Catalog.IsHealthstone(it[1])
			if c and not found then
				local want = ns.Catalog.Equivalents(it[1])[1]
				for _, e in ipairs(ns.Catalog.List(c.k, false, false)) do
					if e.id == want then found = true break end
				end
			end
			if not found then
				missing[#missing + 1] = string.format("%s %s (%s): %s", class, sim.spec, sim.name, c and c.n or it[1])
			end
		end
	end
	for _, m in ipairs(missing) do print("not offered: " .. m) end
	check(total > 300, "every WoWSims setup checked (" .. total .. " items)")
	eq(#missing, 0, "every WoWSims pick offered to its spec")
	-- a pick of another class is not pushed: a warrior is not offered the
	-- warlock's spell power food for its own sake
	WOW.class, WOW.className, WOW.classID = "WARRIOR", "WARRIOR", 1
	ns.char.roles = { P = true }
	local offered = false
	for _, e in ipairs(ns.Catalog.List("elixir", false, false)) do if e.id == 9264 then offered = true end end
	check(not offered, "no shadow power elixir for a physical warrior")
	ns.char.roles = nil
end

-- a Default setup of a shared sim: named after its talent tree
local baseSims = RUN
function RUN()
	baseSims()
	local ns = ShConsums
	eq(ns.ConfigUI.SimLabel({ cls = 1, spec = "DPS", name = "Default", tree = 2 }), "Fury", "the DPS sim's default: its tree's name")
	eq(ns.ConfigUI.SimLabel({ cls = 11, spec = "Balance", name = "Default", tree = 1 }), "Balance", "a spec's own sim: the spec")
	eq(ns.ConfigUI.SimLabel({ cls = 3, spec = "DPS", name = "Beast Mastery" }), "Beast Mastery", "a build: its name")
	ns.Commands.Run("sims list warrior")
	check(chatContains("WARRIOR"), "/prep sims lists the setups")
end
