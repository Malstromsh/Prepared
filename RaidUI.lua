-- ShConsums - RaidUI
-- The Raid buffs tab of the window: the one place for the group's buffs.
-- Whether the tracker shows them, which ones to expect when the group can
-- give them, the blessings by priority, and where each stands now (on you,
-- missing, nobody to give it).
local _, ns = ...
local W = ns.Widgets
local ConfigUI = ns.ConfigUI

local BUFF_KEYS = { "fort", "mark", "ai", "spirit", "bshout", "healthstone" }
local HEALTHSTONE_ID = 5512
local ROW = 26
local GREY, GREEN, RED, ORANGE = "808080", "66dd66", "e06060", "e0a040"

local function SpellIcon(key)
	local fam = ns.RaidBuffs.FAMILIES[key]
	local id = fam and fam.ids[1]
	local icon = id and C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id)
	if not icon and id and GetSpellTexture then icon = GetSpellTexture(id) end
	return icon or "Interface\\Icons\\INV_Misc_QuestionMark"
end

local function ClassName(class)
	local name = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class]
	return name or (class:sub(1, 1) .. class:sub(2):lower())
end

local function ClassColored(class)
	local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
	local hex = c and c.colorStr and c.colorStr:sub(3) or "c0c0c0"
	return W.Color(hex, ClassName(class))
end

local function Minutes(left)
	if not left then return "" end
	if left >= 60 then return string.format(", %d min", math.floor(left / 60)) end
	return string.format(", %d s", math.floor(left))
end

-- Where a buff stands for the character now, as a short colored text.
function ConfigUI.RaidStatus(key, expected)
	local s = ns.RaidBuffs.Status(key)
	if key == "healthstone" then
		if s.stones > 0 then return W.Color(GREEN, "In your bags") end -- unique item
		if not s.group then return W.Color(GREY, "Not in a group") end
		if s.count == 0 then return W.Color(GREY, "No warlock in the group") end
		return expected and W.Color(RED, "Missing") or W.Color(GREY, "Not tracked")
	end
	if s.rec then return W.Color(GREEN, "On you" .. Minutes(s.left)) end
	if not s.group then return W.Color(GREY, "Not in a group") end
	local fam = ns.RaidBuffs.FAMILIES[key]
	if s.count == 0 then
		return W.Color(GREY, "No " .. ClassName(fam.class):lower() .. (fam.party and " in your party" or " in the group"))
	end
	if expected == "later" then return W.Color(GREY, "Needs more paladins") end
	return expected and W.Color(RED, "Missing") or W.Color(GREY, "Not tracked")
end

local function Icon(parent, size)
	local t = parent:CreateTexture(nil, "ARTWORK")
	t:SetSize(size, size)
	t:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	return t
end

-- A small arrow or remove button; the game's templates, text if missing.
local function SmallButton(parent, template, fallback)
	local ok, b = pcall(CreateFrame, "Button", nil, parent, template)
	if not ok or not b then b = W.Button(parent, fallback, 22, 20) end
	b:SetSize(20, 20)
	return b
end

function ConfigUI.CreateRaidPage(f)
	local page = CreateFrame("Frame", nil, f)
	page:SetAllPoints(f)
	page:Hide()
	local o = {}
	ConfigUI.raidOptions = o

	o.title = W.Text(page, "GameFontNormalLarge", "Raid buffs")
	o.title:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -28)
	o.sub = W.Text(page, "GameFontHighlightSmall", "What your group can give you, checked by the tracker")
	o.sub:SetPoint("TOPLEFT", o.title, "BOTTOMLEFT", 0, -3)

	local scroll = ns.Skin.Track("scroll", CreateFrame("ScrollFrame", nil, page, "UIPanelScrollFrameTemplate"))
	o.scroll = scroll
	scroll:SetPoint("TOPLEFT", page, "TOPLEFT", 8, ConfigUI.BODY_TOP + 4)
	scroll:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -30, 10)
	W.SmoothScroll(scroll, 70)
	local content = CreateFrame("Frame", nil, scroll)
	local width = (tonumber(f:GetWidth()) or 520) - 60
	content:SetSize(width, 100)
	scroll:SetScrollChild(content)
	local sw = width - 20
	local y = 4

	-- the tracker
	local s = ConfigUI.Section(content, "Tracker", y, sw)
	o.show = s:Check(W.Check(s.panel, "Show the raid buffs in the tracker", function(checked)
		ns.Look().showRaid = checked
		ns.TrackerUI.Refresh()
		ConfigUI.RefreshRaid()
	end))
	o.noPreset = s:Check(W.Check(s.panel, "Also when no preset is active", function(checked)
		ns.settings.raidNoPreset = checked or nil
		ns.TrackerUI.Refresh()
	end), 20)
	s:Help("The tracker lists the buffs below in a group, under the consumables.",
		"Only what the group can give: Fortitude with a priest in the group, Battle Shout with a warrior in your party.",
		"Without an active preset, the tracker shows only the raid buffs (Also when no preset is active).")
	y = s:Done()

	-- the buffs
	s = ConfigUI.Section(content, "Expected buffs", y, sw)
	o.buffs = {}
	for _, key in ipairs(BUFF_KEYS) do
		local row = {}
		row.check = W.Check(s.panel, "", function(checked)
			ns.RaidBuffs.Settings().off[key] = (not checked) or nil
			ns.Presets.Changed()
			ConfigUI.RefreshRaid()
		end)
		s:Check(row.check)
		row.icon = Icon(s.panel, 16)
		row.icon:SetPoint("LEFT", row.check, "RIGHT", 2, 0)
		row.icon:SetTexture(key == "healthstone" and ns.Catalog.Icon(HEALTHSTONE_ID) or SpellIcon(key))
		local fam = ns.RaidBuffs.FAMILIES[key]
		row.check.label:ClearAllPoints()
		row.check.label:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
		row.check.label:SetText((key == "healthstone" and "Healthstone" or ns.RaidBuffs.Label(key))
			.. "  " .. ClassColored(key == "healthstone" and "WARLOCK" or fam.class))
		row.check:SetHitRectInsets(0, -240, 0, 0)
		row.status = W.Text(s.panel, "GameFontHighlightSmall")
		row.status:SetPoint("RIGHT", row.check, "LEFT", sw - 20, 0)
		o.buffs[key] = row
	end
	s:Help("Expected when someone in the group can give it; untick a buff you do not want asked for.",
		"A healthstone is expected in your bags when a warlock is in the group; untick it if you do not use them.")
	y = s:Done()

	-- the blessings
	s = ConfigUI.Section(content, "Blessings by priority", y, sw)
	o.paladins = W.Text(s.panel, "GameFontDisableSmall")
	o.paladins:SetPoint("TOPLEFT", s.panel, "TOPLEFT", 12, -s.y - 2)
	s.y = s.y + 18
	o.blessings = {}
	for i = 1, #ns.RaidBuffs.BLESSINGS do
		local row = CreateFrame("Frame", nil, s.panel)
		row:SetSize(sw - 16, ROW - 2)
		s:Add(row, ROW, 8)
		row.rank = W.Text(row, "GameFontNormal", i .. ".")
		row.rank:SetPoint("LEFT", row, "LEFT", 4, 0)
		row.icon = Icon(row, 18)
		row.icon:SetPoint("LEFT", row, "LEFT", 22, 0)
		row.name = W.Text(row, "GameFontHighlight")
		row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
		row.remove = ns.Skin.Track("close", SmallButton(row, "UIPanelCloseButton", "x"))
		row.remove:SetPoint("RIGHT", row, "RIGHT", 0, 0)
		row.down = SmallButton(row, "UIPanelScrollDownButtonTemplate", "v")
		row.down:SetPoint("RIGHT", row.remove, "LEFT", -4, 0)
		row.up = SmallButton(row, "UIPanelScrollUpButtonTemplate", "^")
		row.up:SetPoint("RIGHT", row.down, "LEFT", -2, 0)
		row.status = W.Text(row, "GameFontHighlightSmall")
		row.status:SetPoint("RIGHT", row.up, "LEFT", -10, 0)
		row.up:SetScript("OnClick", function() ns.RaidBuffs.MoveBlessing(i, -1); ns.Presets.Changed(); ConfigUI.RefreshRaid() end)
		row.down:SetScript("OnClick", function() ns.RaidBuffs.MoveBlessing(i, 1); ns.Presets.Changed(); ConfigUI.RefreshRaid() end)
		row.remove:SetScript("OnClick", function()
			table.remove(ns.RaidBuffs.Settings().blessings, i)
			ns.Presets.Changed()
			ConfigUI.RefreshRaid()
		end)
		o.blessings[i] = row
	end
	o.addBlessing = W.DropButton(s.panel, 200, function(_, root)
		local cfg = ns.RaidBuffs.Settings()
		for _, key in ipairs(ns.RaidBuffs.BLESSINGS) do
			local listed = false
			for _, k in ipairs(cfg.blessings) do if k == key then listed = true end end
			if not listed then
				root:CreateButton(ns.RaidBuffs.Label(key), function()
					table.insert(cfg.blessings, key)
					ns.Presets.Changed()
					ConfigUI.RefreshRaid()
				end)
			end
		end
	end)
	o.addBlessing:SetText("Add a blessing")
	s:Add(o.addBlessing, ROW + 2, 12)
	s:Help("One blessing per paladin: with two paladins in the group, the first two of the list are expected.",
		"The others show only when on you. A blessing missing from the list shows as not wanted when a paladin could give the right one.")
	y = s:Done()
	content:SetHeight(y + 20)

	-- where each buff stands, kept current while the tab is shown
	local elapsed = 0
	page:SetScript("OnUpdate", function(_, dt)
		elapsed = elapsed + (dt or 0)
		if elapsed < 1 then return end
		elapsed = 0
		ConfigUI.RefreshRaid()
	end)
	return page
end

function ConfigUI.RefreshRaid()
	local o = ConfigUI.raidOptions
	if not o then return end
	local cfg = ns.RaidBuffs.Settings()
	local look = ns.Look()
	o.show:SetChecked(look.showRaid)
	o.noPreset:SetChecked(ns.settings.raidNoPreset)
	o.noPreset:SetEnabled(look.showRaid and true or false)
	for key, row in pairs(o.buffs) do
		local expected = not cfg.off[key]
		row.check:SetChecked(expected)
		row.status:SetText(ConfigUI.RaidStatus(key, expected))
	end
	local roster = ns.RaidBuffs.Roster()
	local paladins = roster and roster.classes.PALADIN or 0
	o.paladins:SetText(not roster and "Not in a group"
		or (paladins == 0 and "No paladin in the group"
			or (paladins == 1 and "1 paladin in the group: the first blessing is expected"
				or (paladins .. " paladins in the group: the first " .. math.min(paladins, #cfg.blessings) .. " are expected"))))
	local n = #cfg.blessings
	for i, row in ipairs(o.blessings) do
		local key = cfg.blessings[i]
		row:SetShown(key ~= nil)
		if key then
			row.icon:SetTexture(SpellIcon(key))
			row.name:SetText(ns.RaidBuffs.Label(key))
			local expected = (i <= paladins) or (paladins > 0 and "later") or true
			row.status:SetText(ConfigUI.RaidStatus(key, expected))
			row.up:SetEnabled(i > 1)
			row.down:SetEnabled(i < n)
		end
	end
	o.addBlessing:SetShown(n < #ns.RaidBuffs.BLESSINGS)
end
