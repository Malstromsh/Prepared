-- Raid buffs: expected from the classes present, blessings by priority,
-- unwanted blessings, healthstone, in-combat probe, tracker section.
local MONGOOSE = 13452

local roster = {}
function SETUP()
	-- raid roster: { class, subgroup }; the player is raid1
	GetNumGroupMembers = function() return #roster end
	GetRaidRosterInfo = function(i) local r = roster[i]; if r then return "P" .. i, 0, r[2], 60, r[1], r[1] end end
	UnitIsUnit = function(a, b) return a == "raid1" and b == "player" end
	WOW.state.bags[MONGOOSE] = 2
end

local function rowsByKey(p)
	local out = {}
	for _, r in ipairs(ShConsums.RaidBuffs.Rows(p)) do out[r.key] = r end
	return out
end

function RUN()
	login()
	local ns = ShConsums
	local p = ns.Presets.New("Raid")
	ns.Presets.AddItem(p, MONGOOSE)
	ns.Presets.Force(p.id)

	-- defaults for a feral druid (physical + tank): Kings, Might, Light, Sanctuary; never Salvation
	local cfg = ns.RaidBuffs.Settings(p)
	eq(table.concat(cfg.blessings, ","), "kings,might,light,sanctuary", "tank blessings")
	check(cfg.never.salvation, "tank: never Salvation")
	check(not cfg.off.ai, "druid uses mana: Intellect expected")

	eq(#ns.RaidBuffs.Rows(p), 0, "solo: no raid buffs")

	-- a raid: priest, mage, 2 paladins, a warrior in another party, a warlock
	roster = { { "DRUID", 1 }, { "PRIEST", 1 }, { "MAGE", 2 }, { "PALADIN", 2 }, { "PALADIN", 3 }, { "WARRIOR", 4 }, { "WARLOCK", 1 } }
	WOW.state.raid = true
	WOW.Fire("GROUP_ROSTER_UPDATE"); WOW.Advance(1)
	local r = rowsByKey(p)
	check(r.fort and r.fort.state == "missing", "Fortitude expected (priest)")
	check(r.ai and r.mark and r.spirit, "Intellect, Mark, Spirit expected")
	check(not r.bshout, "no warrior in my party: no Battle Shout")
	check(r.kings.state == "missing" and r.might.state == "missing", "2 paladins: Kings and Might expected")
	eq(r.light.state, "surplus", "Light: not enough paladins")
	eq(r.healthstone.state, "healthstone", "warlock and no healthstone")

	-- buffs on
	WOW.state.auras[10938] = { expirationTime = WOW.now + 1800, duration = 1800 } -- Fortitude
	WOW.state.auras[25898] = { expirationTime = WOW.now + 900, duration = 900 }   -- Greater Kings
	WOW.state.auras[25894] = { expirationTime = WOW.now + 900, duration = 900 }   -- Greater Wisdom
	WOW.state.auras[25895] = { expirationTime = WOW.now + 900, duration = 900 }   -- Greater Salvation
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	r = rowsByKey(p)
	eq(r.fort.state, "active", "Fortitude on")
	eq(r.kings.state, "active", "Kings on")
	eq(r.might.state, "missing", "Might still missing (Wisdom instead)")
	eq(r.wisdom.state, "notwanted", "Wisdom: not wanted")
	eq(r.salvation.state, "remove", "Salvation: remove it")
	WOW.state.bags[9421] = 1
	check(rowsByKey(p).healthstone == nil, "healthstone in the bags")

	-- unticked buff, priority change
	cfg.off.spirit = true
	cfg.blessings = { "might", "kings" }
	r = rowsByKey(p)
	check(not r.spirit, "Spirit turned off")
	check(r.might.state == "missing" and r.kings.state == "active", "both expected with 2 paladins")

	-- the tracker shows the section, right-click removes Salvation
	CharacterFrame:Show()
	ns.TrackerUI.Refresh()
	local header, salv
	for i, row in ipairs(ns.TrackerUI.rows) do
		if row:IsShown() and row.name.text and row.name.text:find("Raid buffs") then header = i end
		if row.data and row.data.key == "salvation" then salv = i end
		row.GetLeft = function() return 600 end
		row.GetTop = function() return 500 - i * 18 end
		row.GetWidth = function() return 200 end
		row.GetHeight = function() return 18 end
	end
	check(header and header == 2, "Raid buffs header after the consumable")
	check(salv and ns.TrackerUI.rows[salv].right.text:find("remove"), "Salvation line says remove")
	ns.RowClicks.Update()
	local b = ns.RowClicks.buttons[salv]
	b.scripts.PreClick(b)
	eq(b:GetAttribute("type2"), "cancelaura", "right-click cancels the aura")
	eq(b:GetAttribute("type1"), nil, "left click does nothing on a raid line")

	-- the editor's raid buffs dropdown
	ns.ConfigUI.Show()
	local f = ShConsumsConfig
	ns.ConfigUI.selected = p.id; ns.ConfigUI.Refresh()
	check(f.raid.text:find("Might > Kings") and f.raid.text:find("no Salv"), "summary: " .. tostring(f.raid.text))
	f.raid:Click()
	WOW.MenuClick("Arcane Intellect")
	check(cfg.off.ai, "Intellect turned off from the menu")
	f.raid:Click()
	WOW.MenuClick("Move down")
	eq(cfg.blessings[1], "kings", "Kings moved up")

	-- in-combat probe
	WOW.state.combat = true
	WOW.Fire("PLAYER_REGEN_DISABLED")
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	eq(ns.db.probe and ns.db.probe.combat, "readable", "probe: readable with the mock")
	WOW.state.combat = false
	WOW.state.secretAuras = true
	WOW.state.combat = true
	WOW.Fire("PLAYER_REGEN_DISABLED")
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	eq(ns.db.probe.combat, "secret", "probe: secret fields")
	WOW.state.combat = false
	WOW.state.secretAuras = false
	ns.Commands.Run("probe")
	check(chatContains("in%-combat aura reading: secret"), "/cons probe")
end
