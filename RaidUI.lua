-- ShConsums - RaidUI
-- The Raid buffs tab of the window: the one place for the group's buffs.
-- Whether the tracker shows them, which ones to expect when the group can
-- give them, the blessings by priority, and where each stands now (on you,
-- missing, nobody to give it).
local _, ns = ...
local L = ns.L -- the client's language (Locales.lua)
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
	if left >= 60 then return L[", %d min"]:format(math.floor(left / 60)) end
	return L[", %d s"]:format(math.floor(left))
end

-- Where a buff stands for the character now, as a short colored text.
function ConfigUI.RaidStatus(key, expected)
	local s = ns.RaidBuffs.Status(key)
	if key == "healthstone" then
		if s.stones > 0 then return W.Color(GREEN, L["In your bags"]) end -- unique item
		if not s.group then return W.Color(GREY, L["Not in a group"]) end
		if s.count == 0 then return W.Color(GREY, L["No warlock in the group"]) end
		return expected and W.Color(RED, L["Missing"]) or W.Color(GREY, L["Not tracked"])
	end
	if s.rec then return W.Color(GREEN, L["On you"] .. Minutes(s.left)) end
	if not s.group then return W.Color(GREY, L["Not in a group"]) end
	local fam = ns.RaidBuffs.FAMILIES[key]
	if s.count == 0 then
		return W.Color(GREY, (fam.party and L["No %s in your party"] or L["No %s in the group"]):format(ClassName(fam.class):lower()))
	end
	if expected == "later" then return W.Color(GREY, L["Needs more paladins"]) end
	return expected and W.Color(RED, L["Missing"]) or W.Color(GREY, L["Not tracked"])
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

-- A section's "Reset" (at its heading's right, as on the Settings tab):
-- asks first, saying what goes back to its default.
local function ResetButton(content, s, what, reset)
	local b = W.Button(content, L["Reset"], 64, 18)
	b:SetPoint("BOTTOMRIGHT", s.panel, "TOPRIGHT", 0, 6)
	b:SetScript("OnClick", function()
		W.Confirm(L["Back to the defaults?"] .. "\n" .. what, function()
			reset()
			ns.Presets.Changed()
			ns.TrackerUI.Refresh()
			ConfigUI.RefreshRaid()
		end)
	end)
	return b
end

-- What the defaults are, from the class and roles (RaidBuffs.Defaults).
function ConfigUI.ResetRaid(which)
	local cfg = ns.RaidBuffs.Settings()
	local defaults = ns.RaidBuffs.Defaults(ns.ClassInfo())
	if which == "tracker" then
		ns.Look().showRaid = ns.LOOK_DEFAULTS.showRaid
		ns.settings.raidNoPreset, ns.settings.raidSolo = nil, nil
	elseif which == "buffs" then
		cfg.off = defaults.off
	elseif which == "blessings" then
		cfg.blessings = defaults.blessings
	end
end

function ConfigUI.CreateRaidPage(f)
	local page = CreateFrame("Frame", nil, f)
	page:SetAllPoints(f)
	page:Hide()
	local o = {}
	ConfigUI.raidOptions = o

	o.title = W.Text(page, "GameFontNormalLarge", L["Raid buffs"])
	o.title:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -28)
	o.sub = W.Text(page, "GameFontHighlightSmall", L["What your group can give you, checked by the tracker"])
	o.sub:SetPoint("TOPLEFT", o.title, "BOTTOMLEFT", 0, -3)

	local scroll = ns.Skin.Track("scroll", CreateFrame("ScrollFrame", nil, page, "UIPanelScrollFrameTemplate"))
	o.scroll = scroll
	scroll:SetPoint("TOPLEFT", page, "TOPLEFT", 8, ConfigUI.BODY_TOP + 4)
	scroll:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -30, 10)
	W.SmoothScroll(scroll, 70)
	W.ScrollTrack(scroll)
	local content = CreateFrame("Frame", nil, scroll)
	local width = (tonumber(f:GetWidth()) or 520) - 38 -- as wide as the scroll frame
	content:SetSize(width, 100)
	scroll:SetScrollChild(content)
	local sw = width - 12
	local y = 4

	-- the tracker
	local s = ConfigUI.Section(content, L["Tracker"], y, sw)
	o.show = s:Check(W.Check(s.panel, L["Show raid buffs in tracker"], function(checked)
		ns.Look().showRaid = checked
		ns.TrackerUI.Refresh()
		ConfigUI.RefreshRaid()
	end))
	o.noPreset = s:Check(W.Check(s.panel, L["Show without active preset"], function(checked)
		ns.settings.raidNoPreset = checked or nil
		ns.TrackerUI.Refresh()
	end), 20)
	o.solo = s:Check(W.Check(s.panel, L["Show when solo"], function(checked)
		ns.settings.raidSolo = checked or nil
		ns.Presets.Changed()
		ns.TrackerUI.Refresh()
		ConfigUI.RefreshRaid()
	end), 20)
	o.solo:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(L["Show when solo"])
		GameTooltip:AddLine(L["Solo, only your own class's buffs are tracked."], 1, 1, 1, true)
		GameTooltip:Show()
	end)
	o.solo:HookScript("OnLeave", function() GameTooltip:Hide() end)
	s:Help(L["The tracker lists the buffs below in a group, under the consumables."],
		L["Only what the group can give: Fortitude with a priest in the group, Battle Shout with a warrior in your party."],
		L["Without an active preset, the tracker shows only the raid buffs (Show without active preset)."],
		L["Show when solo: only your own class's buffs that your character knows (Divine Spirit and Kings are talents)."])
	o.trackerReset = ResetButton(content, s, L["Raid buffs shown in the tracker, not without an active preset, not solo."],
		function() ConfigUI.ResetRaid("tracker") end)
	y = s:Done()

	-- the buffs
	s = ConfigUI.Section(content, L["Expected buffs"], y, sw)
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
		row.check.label:SetText((key == "healthstone" and L["Healthstone"] or ns.RaidBuffs.Label(key))
			.. "  " .. ClassColored(key == "healthstone" and "WARLOCK" or fam.class))
		row.check:SetHitRectInsets(0, -240, 0, 0)
		row.status = W.Text(s.panel, "GameFontHighlightSmall")
		row.status:SetPoint("RIGHT", row.check, "LEFT", sw - 20, 0)
		o.buffs[key] = row
	end
	s:Help(L["Expected when someone in the group can give it; untick a buff you do not want asked for."],
		L["A healthstone is expected in your bags when a warlock is in the group; untick it if you do not use them."])
	o.buffsReset = ResetButton(content, s, L["Every buff expected, but the healthstone and those your class has no use for (Intellect and Spirit without mana, Battle Shout for casters and healers)."],
		function() ConfigUI.ResetRaid("buffs") end)
	y = s:Done()

	-- the blessings
	s = ConfigUI.Section(content, L["Blessings by priority"], y, sw)
	o.paladins = W.Text(s.panel, "GameFontDisableSmall")
	o.paladins:SetPoint("TOPLEFT", s.panel, "TOPLEFT", 12, -s.y - 2)
	s.y = s.y + 18
	o.blessings = {}
	o.dropLine = s.panel:CreateTexture(nil, "OVERLAY")
	o.dropLine:SetHeight(2)
	o.dropLine:SetColorTexture(1, 0.82, 0, 1)
	o.dropLine:Hide()
	for i = 1, #ns.RaidBuffs.BLESSINGS do
		local row = CreateFrame("Button", nil, s.panel)
		row.index = i
		row:SetSize(sw - 16, ROW - 2)
		s:Add(row, ROW, 8)
		row.highlight = row:CreateTexture(nil, "BACKGROUND")
		row.highlight:SetAllPoints()
		row.highlight:SetColorTexture(1, 1, 1, 0.06)
		row.highlight:Hide()
		row.rank = W.Text(row, "GameFontNormal", i .. ".")
		row.rank:SetPoint("LEFT", row, "LEFT", 4, 0)
		row.icon = Icon(row, 18)
		row.icon:SetPoint("LEFT", row, "LEFT", 22, 0)
		row.name = W.Text(row, "GameFontHighlight")
		row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
		row.remove = ns.Skin.Track("close", SmallButton(row, "UIPanelCloseButton", "x"))
		row.remove:SetPoint("RIGHT", row, "RIGHT", 0, 0)
		row.status = W.Text(row, "GameFontHighlightSmall")
		row.status:SetPoint("RIGHT", row.remove, "LEFT", -10, 0)
		row.remove:SetScript("OnClick", function()
			table.remove(ns.RaidBuffs.Settings().blessings, i)
			ns.Presets.Changed()
			ConfigUI.RefreshRaid()
		end)
		-- a blessing not in the list: a grey line, + puts it back at the end
		row.add = W.Button(row, "+", 22, 20)
		row.add:SetPoint("RIGHT", row, "RIGHT", 0, 0)
		row.add:SetScript("OnClick", function(self)
			table.insert(ns.RaidBuffs.Settings().blessings, self:GetParent().key)
			ns.Presets.Changed()
			ConfigUI.RefreshRaid()
		end)
		-- drag to reorder, as the consumables: a shadow follows the cursor
		row:RegisterForDrag("LeftButton")
		row:SetScript("OnEnter", function(self)
			if ConfigUI.blessingDrag or not self.listed then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(self.name:GetText() or "")
			GameTooltip:AddLine(L["Drag: reorder."], 0.6, 0.6, 0.6)
			GameTooltip:Show()
		end)
		row:SetScript("OnLeave", function() GameTooltip:Hide() end)
		row:SetScript("OnDragStart", function(self)
			if not self.listed then return end
			GameTooltip:Hide()
			ConfigUI.blessingDrag = self.index
			self:SetAlpha(0.4)
			local g = ConfigUI.DragGhost()
			g.icon:SetTexture(self.icon:GetTexture())
			g.text:SetText(self.name:GetText())
			g:Show()
		end)
		row:SetScript("OnDragStop", function(self)
			local from = ConfigUI.blessingDrag
			ConfigUI.blessingDrag = nil
			self:SetAlpha(1)
			ConfigUI.DragGhost():Hide()
			o.dropLine:Hide()
			local target = ConfigUI.BlessingRowUnderMouse()
			if from and target and target.listed and target.index ~= from then
				ns.RaidBuffs.MoveBlessingTo(from, target.index)
				ns.Presets.Changed()
			end
			ConfigUI.RefreshRaid()
		end)
		o.blessings[i] = row
	end
	-- the hovered line lit; while dragging, where the line would go
	local hover = CreateFrame("Frame", nil, s.panel)
	hover:SetScript("OnUpdate", function()
		local hovered = ConfigUI.BlessingRowUnderMouse()
		for _, row in ipairs(o.blessings) do
			local on = row == hovered and not ConfigUI.blessingDrag
			if row.highlight:IsShown() ~= on then row.highlight:SetShown(on) end
		end
		local from = ConfigUI.blessingDrag
		if from and hovered and hovered.index ~= from then
			local edge = hovered.index < from and "TOP" or "BOTTOM"
			o.dropLine:ClearAllPoints()
			o.dropLine:SetPoint(edge .. "LEFT", hovered, edge .. "LEFT", 0, 0)
			o.dropLine:SetPoint(edge .. "RIGHT", hovered, edge .. "RIGHT", 0, 0)
			o.dropLine:Show()
		elseif o.dropLine:IsShown() then
			o.dropLine:Hide()
		end
	end)
	s:Help(L["One blessing per paladin: with two paladins in the group, the first two of the list are expected. Drag a line to reorder."],
		L["The others show only when on you. A blessing missing from the list shows as not wanted when a paladin could give the right one."])
	o.blessingsReset = ResetButton(content, s, L["Kings, then Might, then Wisdom; Wisdom before Might for casters and healers."],
		function() ConfigUI.ResetRaid("blessings") end)
	y = s:Done()
	content:SetHeight(y - 6)

	-- the tracker as it would look in a raid, beside the window
	local d = W.TipWindow(CreateFrame("Frame", nil, page, "BackdropTemplate"))
	o.drawer = d
	d:SetPoint("TOPLEFT", f, "TOPRIGHT", -2, -24)
	d:SetHeight((tonumber(f:GetHeight()) or 540) - 30)
	d:SetWidth(ConfigUI.DRAWER_W)
	d:EnableMouse(true)
	if d.SetBackdrop then
		d:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
		d:SetBackdropColor(0.05, 0.05, 0.05, 0.92)
		d:SetBackdropBorderColor(0.5, 0.5, 0.5, 0.9)
	end
	ns.Skin.Track("frame", d)
	o.previewRoom = ConfigUI.DRAWER_W - 24
	o.previewCaption = W.Heading(d, L["Tracker"])
	o.previewCaption:SetPoint("TOPLEFT", d, "TOPLEFT", 12, -12)
	o.previewCaption.line:SetWidth(o.previewRoom)
	o.previewNote = W.Text(d, "GameFontDisableSmall", L["in a raid with two paladins"])
	o.previewNote:SetPoint("LEFT", o.previewCaption, "RIGHT", 8, 0)
	-- an unscaled holder: the anchor offsets of a scaled frame are scaled too
	local holder = CreateFrame("Frame", nil, d)
	holder:SetSize(1, 1)
	holder:SetPoint("TOPLEFT", o.previewCaption, "BOTTOMLEFT", 0, -10)
	o.preview = ns.TrackerUI.CreatePreview(d)
	o.preview:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
	o.hiddenNote = W.Text(d, "GameFontDisableSmall", L["The tracker does not show the raid buffs."])
	o.hiddenNote:SetPoint("TOPLEFT", o.preview, "BOTTOMLEFT", 0, -10)
	o.hiddenNote:SetWidth(o.previewRoom)
	o.hiddenNote:SetJustifyH("LEFT")
	-- how the tracker draws its lines (compact, only what needs a refresh)
	-- is the Settings tab's: said here, with a way there
	o.layoutNote = W.Text(d, "GameFontDisableSmall")
	o.layoutNote:SetWidth(o.previewRoom)
	o.layoutNote:SetJustifyH("LEFT")
	o.layoutLink = W.Button(d, L["Tracker settings"], 130, 22)
	o.layoutLink:SetPoint("TOPLEFT", o.layoutNote, "BOTTOMLEFT", 0, -6)
	o.layoutLink:SetScript("OnClick", function() ConfigUI.SelectPage(ConfigUI.PAGE_SETTINGS) end)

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

function ConfigUI.BlessingRowUnderMouse()
	local o = ConfigUI.raidOptions
	if not o then return end
	for _, row in ipairs(o.blessings) do
		if row:IsShown() and row:IsMouseOver() then return row end
	end
end

function ConfigUI.RefreshRaid()
	local o = ConfigUI.raidOptions
	if not o then return end
	local cfg = ns.RaidBuffs.Settings()
	local look = ns.Look()
	o.show:SetChecked(look.showRaid)
	o.noPreset:SetChecked(ns.settings.raidNoPreset)
	o.noPreset:SetEnabled(look.showRaid and true or false)
	o.solo:SetChecked(ns.settings.raidSolo)
	o.solo:SetEnabled(look.showRaid and true or false)
	for key, row in pairs(o.buffs) do
		local expected = not cfg.off[key]
		row.check:SetChecked(expected)
		row.status:SetText(ConfigUI.RaidStatus(key, expected))
	end
	local roster = ns.RaidBuffs.Roster()
	local paladins = roster and roster.classes.PALADIN or 0
	o.paladins:SetText(not roster and L["Not in a group"]
		or (paladins == 0 and L["No paladin in the group"]
			or (paladins == 1 and L["1 paladin in the group: the first blessing is expected"]
				or L["%d paladins in the group: the first %d are expected"]:format(paladins, math.min(paladins, #cfg.blessings)))))
	local n = #cfg.blessings
	-- the listed ones by priority, then the others in grey
	local keys, listed = {}, {}
	for _, key in ipairs(cfg.blessings) do keys[#keys + 1] = key; listed[key] = true end
	for _, key in ipairs(ns.RaidBuffs.BLESSINGS) do if not listed[key] then keys[#keys + 1] = key end end
	for i, row in ipairs(o.blessings) do
		local key = keys[i]
		row:SetShown(key ~= nil)
		if key then
			row.key, row.listed = key, i <= n
			row.icon:SetTexture(SpellIcon(key))
			row.name:SetText(ns.RaidBuffs.Label(key))
			row.rank:SetText(row.listed and (i .. ".") or "")
			row.remove:SetShown(row.listed)
			row.add:SetShown(not row.listed)
			row:SetAlpha(row.listed and 1 or 0.45)
			local expected = (i <= paladins) or (paladins > 0 and "later") or true
			row.status:SetText(row.listed and ConfigUI.RaidStatus(key, expected) or W.Color(GREY, L["not wanted"]))
		end
	end
	ConfigUI.DrawRaidPreview()
end

-- Sample lines for the preview: a raid with every class and two paladins.
local SAMPLES = {
	fort = { "active", 1500, 1800 }, mark = { "active", 1100, 1800 }, ai = { "low", 90, 1800 },
	spirit = { "missing" }, bshout = { "active", 80, 120 },
}
function ConfigUI.RaidPreviewRows()
	local cfg, now, out = ns.RaidBuffs.Settings(), GetTime(), {}
	local function add(key, sample, label)
		out[#out + 1] = { raid = true, key = key, label = label or ns.RaidBuffs.Label(key), state = sample[1],
			expires = sample[2] and (now + sample[2]) or nil, duration = sample[3] }
	end
	for _, key in ipairs(ns.RaidBuffs.BUFF_ORDER) do
		if not cfg.off[key] and SAMPLES[key] then add(key, SAMPLES[key]) end
	end
	for i, key in ipairs(cfg.blessings) do
		if i == 1 then add(key, { "active", 600, 900 }) elseif i == 2 then add(key, { "missing" }) end
	end
	if not cfg.off.healthstone then add("healthstone", { "healthstone" }, L["Healthstone"]) end
	return out
end

function ConfigUI.DrawRaidPreview()
	local o = ConfigUI.raidOptions
	if not (o and o.preview and o.drawer:IsVisible()) then return end
	local now = GetTime()
	ns.TrackerUI.DrawPreview(o.preview, o.previewRoom, {
		rows = { { id = 13510, state = "active", expires = now + 6120, duration = 7200, bags = 3, entry = { want = 5 } } },
		raid = ConfigUI.RaidPreviewRows(),
	})
	local look = ns.Look()
	o.hiddenNote:SetShown(not look.showRaid)
	o.layoutNote:ClearAllPoints()
	o.layoutNote:SetPoint("TOPLEFT", look.showRaid and o.preview or o.hiddenNote, "BOTTOMLEFT", 0, -12)
	local parts = {}
	if look.compact then parts[#parts + 1] = L["compact"] end
	if look.onlyDue then parts[#parts + 1] = L["only rebuffs due"] end
	o.layoutNote:SetText(L["Layout of the tracker (consumables and raid buffs alike): %s."]
		:format(#parts > 0 and table.concat(parts, ", ") or L["full lines, everything listed"]))
	-- taller than the window when the preview needs it
	local scale = o.preview.GetScale and tonumber(o.preview:GetScale()) or 1
	local need = 12 + 14 + 10 + (tonumber(o.preview:GetHeight()) or 0) * scale
		+ (look.showRaid and 0 or 30) + 12 + 30 + 6 + 22 + 14
	ConfigUI.FitDrawer(o.drawer, need)
end
