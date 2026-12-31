-- Raid buffs: expected from the classes present, blessings by priority,
-- unwanted blessings, healthstone, tracker section (hidden in a fight).
local MONGOOSE = 13452

local roster = {}
function SETUP()
	-- raid roster: { class, subgroup }; the player is raid1
	GetNumGroupMembers = function() return #roster end
	GetRaidRosterInfo = function(i) local r = roster[i]; if r then return "P" .. i, 0, r[2], 60, r[1], r[1], "", r[3] ~= "offline", r[3] == "dead" end end
	UnitIsUnit = function(a, b) return a == "raid1" and b == "player" end
	WOW.state.bags[MONGOOSE] = 2
	-- older versions probed in-combat aura reading: cleared at login
	ShConsumsDB = { probe = { combat = "readable", spellID = 10938 } }
end

-- The tracker's shown raid lines and whether their header shows.
local function TrackerRaid(ns)
	local n, header = 0, false
	for _, row in ipairs(ns.TrackerUI.rows) do
		if row:IsShown() then
			if row.data and row.data.raid then n = n + 1 end
			if row.name.text and row.name.text:find("Raid buffs") then header = true end
		end
	end
	return n, header
end

local function rowsByKey(p)
	local out = {}
	for _, r in ipairs(ShConsums.RaidBuffs.Rows(p)) do out[r.key] = r end
	return out
end

function RUN()
	login()
	ShConsums.Look().hideInCombat = false -- the tracker kept in fights
	local ns = ShConsums
	eq(ShConsumsDB.probe, nil, "the old in-combat probe's record cleared")
	local p = ns.Presets.New("Raid")
	ns.Presets.AddItem(p, MONGOOSE)
	ns.Presets.Force(p.id)

	-- defaults for a feral druid (physical + tank)
	local cfg = ns.RaidBuffs.Settings()
	eq(table.concat(cfg.blessings, ","), "kings,might,wisdom", "tank blessings by priority")
	check(ns.char.raid == cfg, "kept for the character, not in the preset")
	ns.char.raid = nil
	p.raid = { off = { mark = true }, blessings = { "kings", "light", "might", "sanctuary", "wisdom" } } -- an older preset
	cfg = ns.RaidBuffs.Settings()
	check(cfg.off.mark and cfg ~= p.raid, "an older preset's choices taken over")
	cfg.off.mark = nil
	eq(table.concat(cfg.blessings, ","), "kings,might,wisdom", "Light and Sanctuary dropped: not on Forever")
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
	eq(r.wisdom.state, "surplus", "Wisdom: not enough paladins")
	eq(r.healthstone.state, "healthstone", "warlock and no healthstone")

	-- buffs on
	WOW.state.auras[10938] = { expirationTime = WOW.now + 1800, duration = 1800 } -- Fortitude
	WOW.state.auras[25898] = { expirationTime = WOW.now + 900, duration = 900 }   -- Greater Kings
	WOW.state.auras[25894] = { expirationTime = WOW.now + 900, duration = 900 }   -- Greater Wisdom
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	r = rowsByKey(p)
	eq(r.fort.state, "active", "Fortitude on")
	eq(r.kings.state, "active", "Kings on")
	eq(r.might.state, "missing", "Might still missing (Wisdom instead)")
	eq(r.wisdom.state, "active", "Wisdom, third in the list: shown as a bonus")
	check(r.salvation == nil, "no Salvation on Forever")
	WOW.state.bags[9421] = 1
	check(rowsByKey(p).healthstone == nil, "healthstone in the bags")

	-- unticked buff, priority change
	cfg.off.spirit = true
	cfg.blessings = { "might", "kings" }
	r = rowsByKey(p)
	check(not r.spirit, "Spirit turned off")
	check(r.might.state == "missing" and r.kings.state == "active", "both expected with 2 paladins")
	eq(r.wisdom.state, "notwanted", "Wisdom off the list: not wanted")
	-- without a preset: nothing, unless the setting asks (default choices)
	check(next(rowsByKey(nil)) == nil, "no preset: no raid buffs by default")
	ns.settings.raidNoPreset = true
	local np = rowsByKey(nil)
	check(np.fort and np.kings and np.might, "no preset, setting on: the group's buffs and blessings")
	ns.settings.raidNoPreset = nil

	-- the priest offline, a warrior in my party but dead: neither expected
	local saved = roster
	roster = { { "DRUID", 1 }, { "PRIEST", 1, "offline" }, { "WARRIOR", 1, "dead" } }
	WOW.state.auras[10938] = nil
	WOW.Fire("GROUP_ROSTER_UPDATE"); WOW.Advance(1)
	r = rowsByKey(p)
	check(not r.fort, "the priest offline: no Fortitude line")
	check(not r.bshout, "the warrior dead: no Battle Shout line")
	roster = { { "DRUID", 1 }, { "PRIEST", 1 }, { "WARRIOR", 1 } }
	WOW.Fire("UNIT_CONNECTION", "raid2"); WOW.Advance(1)
	r = rowsByKey(p)
	check(r.fort and r.bshout, "back online and alive: expected again")
	WOW.state.auras[10938] = { expirationTime = WOW.now + 1800, duration = 1800 }

	-- no paladin in the group: a blessing on the player is a bonus, no line
	roster = { { "DRUID", 1 }, { "PRIEST", 1 } }
	WOW.Fire("GROUP_ROSTER_UPDATE"); WOW.Advance(1)
	r = rowsByKey(p)
	check(not r.wisdom and not r.kings and not r.might, "no paladin: no blessing line")
	roster = saved
	WOW.Fire("GROUP_ROSTER_UPDATE"); WOW.Advance(1)
	cfg.blessings = { "might", "kings", "wisdom" }
	roster[#roster + 1] = { "PALADIN", 5 }
	WOW.Fire("GROUP_ROSTER_UPDATE"); WOW.Advance(1)
	eq(rowsByKey(p).wisdom.state, "active", "3 paladins: the 3 blessings")
	cfg.blessings = { "might", "kings" }

	-- the tracker shows the section
	ns.TrackerUI.Refresh()
	local header, wis
	for i, row in ipairs(ns.TrackerUI.rows) do
		if row:IsShown() and row.name.text and row.name.text:find("Raid buffs") then header = i end
		if row.data and row.data.key == "wisdom" then wis = i end
	end
	check(header and header == 3, "Raid buffs header after the consumables' header and line")
	check(wis and ns.TrackerUI.rows[wis].right.text:find("not wanted"), "Wisdom line: not wanted")

	-- those out of stock: with the consumables, above the raid buffs' header
	ns.Presets.AddItem(p, 21151)
	ns.TrackerUI.Refresh()
	local out
	header = nil
	for i, row in ipairs(ns.TrackerUI.rows) do
		if row:IsShown() and row.name.text and row.name.text:find("Raid buffs") then header = i end
		if row:IsShown() and row.data and row.data.out then out = i end
	end
	check(out and header and out < header, "out of stock line above the Raid buffs header: " .. tostring(out) .. " " .. tostring(header))
	ns.Presets.RemoveItem(p, #p.items)
	ns.TrackerUI.Refresh()

	-- the Raid buffs tab
	ns.ConfigUI.Show()
	local f = ShConsumsConfig
	f.tabs[2]:Click()
	check(f.raidPage:IsShown() and not f.presetsPage:IsShown(), "raid buffs tab")
	local o = ns.ConfigUI.raidOptions
	check(o.blessings[1].name.text == "Blessing of Might" and o.blessings[2].name.text == "Blessing of Kings", "blessings listed by priority")
	check(o.blessings[3]:IsShown() and not o.blessings[3].listed and o.blessings[3].add:IsShown(), "two listed: the third in grey, with +")
	check(o.buffs.fort.status.text:find("On you") or o.buffs.fort.status.text:find("Missing"), "Fortitude status: " .. tostring(o.buffs.fort.status.text))
	o.buffs.ai.check:SetChecked(false); o.buffs.ai.check:Click()
	check(cfg.off.ai, "Intellect turned off from the tab")
	check(o.buffs.ai.status.text:find("Not tracked") or o.buffs.ai.status.text:find("On you"), "Intellect: not tracked")
	-- drag Kings above Might
	local b1, b2 = o.blessings[1], o.blessings[2]
	b2.scripts.OnDragStart(b2)
	b1.IsMouseOver = function() return true end
	b2.IsMouseOver = function() return false end
	b2.scripts.OnDragStop(b2)
	b1.IsMouseOver = nil; b2.IsMouseOver = nil
	eq(cfg.blessings[1], "kings", "Kings dragged up")
	check(ns.ConfigUI.blessingDrag == nil and not ns.ConfigUI.DragGhost():IsShown(), "drag over")
	-- the preview beside the tab: the raid lines from the choices
	local prev = ns.ConfigUI.RaidPreviewRows()
	local keys = {}
	for _, r in ipairs(prev) do keys[r.key] = r.state end
	check(not keys.ai and keys.kings == "active" and keys.might == "missing", "preview: Intellect off, Kings then Might")
	check(o.drawer:IsVisible(), "preview drawer shown with the tab")
	eq(o.drawer.width, 240, "scale 100%: the usual width")
	ns.Look().scale = 1.5
	ns.ConfigUI.DrawRaidPreview()
	check(o.drawer.width > 240 and o.preview.scale == 1.5 and o.layoutNote.width == o.drawer.width - 24, "scale 150%: wider, its notes follow")
	ns.Look().scale = 1
	ns.ConfigUI.DrawRaidPreview()
	eq(o.drawer.width, 240, "back to 100%")
	o.blessings[2].remove:Click()
	eq(#cfg.blessings, 1, "Might removed")
	local grey
	for _, r in ipairs(o.blessings) do if r:IsShown() and not r.listed and r.key == "might" then grey = r end end
	check(grey and not grey.remove:IsShown(), "Might now a grey line")
	grey.add:Click()
	eq(cfg.blessings[2], "might", "Might added back with +")
	-- the sub-options read alone, solo explained in its tooltip
	eq(o.noPreset.label:GetText(), "Show without active preset", "sub-option label: no preset")
	eq(o.solo.label:GetText(), "Show when solo", "sub-option label: solo")
	local tip, AddLine = nil, GameTooltip.AddLine
	GameTooltip.AddLine = function(_, text) tip = text end
	o.solo.scripts.OnEnter(o.solo)
	GameTooltip.AddLine = AddLine
	eq(tip, "Solo, only your own class's buffs are tracked.", "solo: explained in the tooltip")
	o.show:SetChecked(false); o.show:Click()
	check(not ns.Look().showRaid and not o.noPreset:IsEnabled(), "tracker toggle; without a preset greyed")
	o.show:SetChecked(true); o.show:Click()
	-- resets, asked first
	local Confirm = ns.Widgets.Confirm
	ns.Widgets.Confirm = function(text, onAccept) onAccept() end
	cfg.off.fort = true
	o.buffsReset:Click()
	check(not ns.RaidBuffs.Settings().off.fort, "expected buffs reset")
	ns.RaidBuffs.Settings().blessings = { "wisdom" }
	o.blessingsReset:Click()
	eq(#ns.RaidBuffs.Settings().blessings, 3, "blessings reset")
	ns.Look().showRaid = false; ns.settings.raidNoPreset = true
	o.trackerReset:Click()
	check(ns.Look().showRaid and not ns.settings.raidNoPreset, "tracker part reset")
	ns.Widgets.Confirm = Confirm
	cfg = ns.RaidBuffs.Settings()
	f.tabs[1]:Click()

	-- a fight: no raid buff read, their section hidden, back at its end
	ShConsumsConfig:Hide()
	ns.TrackerUI.Refresh()
	local before, withHeader = TrackerRaid(ns)
	check(before > 0 and withHeader, "out of combat: the raid buffs' section shows")
	check(ns.RaidBuffs.snapshot.fort ~= nil, "Fortitude read out of combat")
	WOW.state.combat = true
	WOW.Fire("PLAYER_REGEN_DISABLED")
	local n, h = TrackerRaid(ns)
	check(n == 0 and not h, "fight begun: the section hidden at once")
	WOW.state.auras[10938] = nil -- Fortitude gone in the fight
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	check(ns.RaidBuffs.snapshot.fort ~= nil, "in combat: auras never read")
	ns.TrackerUI.Refresh()
	n, h = TrackerRaid(ns)
	check(n == 0 and not h, "a redraw in the fight: still hidden")
	WOW.state.combat = false
	WOW.Fire("PLAYER_REGEN_ENABLED"); WOW.Advance(1)
	n, h = TrackerRaid(ns)
	check(n > 0 and h, "fight over: the section back")
	check(ns.RaidBuffs.snapshot.fort == nil, "fight over: read again")
	eq(rowsByKey(p).fort.state, "missing", "Fortitude gone in the fight: missing after it")
	ns.Commands.Run("probe")
	check(not chatContains("aura reading"), "/prep probe gone")
end
