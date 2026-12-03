-- ShConsums - ConfigUI
-- Preset editor: the presets of the character's class on the left (priority
-- order), the selected preset on the right: name, activation condition,
-- consumables to keep up and to carry, shopping list.
local _, ns = ...
local W = ns.Widgets

local ConfigUI = { name = "ConfigUI", listButtons = {}, itemRows = {} }
ns.ConfigUI = ConfigUI

local WIDTH, HEIGHT = 720, 520
local LEFT_W, LIST_ROWS, LIST_ROW_H = 196, 10, 30
local ITEM_ROW_H = 30
local GOLD, GREY, ORANGE, RED, GREEN = "ffd100", "999999", "ff9933", "ff4040", "66dd66"

local function Selected()
	return ConfigUI.selected and ns.Presets.Get(ConfigUI.selected)
end

local function Select(id)
	ConfigUI.selected = id
	ConfigUI.Refresh()
end

-------------------------------------------------------------------------------
-- Menus
-------------------------------------------------------------------------------
local function CondMenu(field, entries, title)
	return function(_, root)
		local p = Selected()
		if not p then return end
		root:CreateTitle(title)
		for _, e in ipairs(entries) do
			root:CreateCheckbox(e.label,
				function() return p.cond[field] and p.cond[field][e.key] or false end,
				function() W.ToggleSet(p.cond, field, e.key); ns.Presets.Changed() end)
		end
		root:CreateDivider()
		root:CreateButton("Any (clear)", function() p.cond[field] = nil; ns.Presets.Changed() end)
	end
end

local function SizeEntries()
	local out = {}
	for _, n in ipairs(ns.Context.SIZES) do out[#out + 1] = { key = n, label = n .. " players" } end
	return out
end

local PLACE_KINDS = { { "dungeon", "Dungeons" }, { "raid", "Raids" }, { "pvp", "Battlegrounds" }, { "zone", "Zones" } }

local function PlacesMenu(_, root)
	local p = Selected()
	if not p then return end
	local function toggle(key) return function() W.ToggleSet(p.cond, "places", key); ns.Presets.Changed() end end
	local function isSet(key) return function() return p.cond.places and p.cond.places[key] or false end end
	root:CreateTitle("Active in any of these places")
	local here = ns.Context.primary
	if here then root:CreateCheckbox("Here: " .. ns.Context.PlaceName(here), isSet(here), toggle(here)) end
	for key in pairs(p.cond.places or {}) do
		if key ~= here then root:CreateCheckbox(ns.Context.PlaceName(key), isSet(key), toggle(key)) end
	end
	root:CreateDivider()
	local known = ns.Context.KnownPlaces()
	for _, kind in ipairs(PLACE_KINDS) do
		local sub
		for _, place in ipairs(known) do
			if place.kind == kind[1] then
				sub = sub or root:CreateButton(kind[2])
				sub:CreateCheckbox(place.name, isSet(place.key), toggle(place.key))
			end
		end
	end
	root:CreateDivider()
	root:CreateButton("Anywhere (clear)", function() p.cond.places = nil; ns.Presets.Changed() end)
end

local function RolesText()
	local roles, names = ns.Catalog.ActiveRoles(), {}
	for _, r in ipairs(ns.Catalog.ROLES) do if roles[r.key] then names[#names + 1] = r.label end end
	return #names > 0 and table.concat(names, ", ") or "none"
end

local function InPreset(p, id)
	for i, e in ipairs(p.items) do if e.id == id then return i end end
end

local ICON_CROP = ":16:16:0:0:64:64:5:59:5:59|t "

local function PickerEntry(menu, p, c)
	local text = "|T" .. ns.Catalog.Icon(c.id) .. ICON_CROP .. ns.Catalog.Name(c.id)
	local cb = menu:CreateCheckbox(text, function() return InPreset(p, c.id) ~= nil end, function()
		local index = InPreset(p, c.id)
		if index then ns.Presets.RemoveItem(p, index) else ns.Presets.AddItem(p, c.id) end
	end)
	if cb and cb.SetTooltip then
		cb:SetTooltip(function(tooltip)
			if tooltip.SetItemByID then tooltip:SetItemByID(c.id) end
			if c.gn then
				tooltip:AddLine("Does not stack with another " .. c.gn .. " " .. (c.k == "scroll" and "scroll" or "elixir"), 1, 0.6, 0.2, true)
			end
			if #ns.Catalog.Equivalents(c.id) > 1 then
				tooltip:AddLine("Any Improved Healthstone rank counts", 0.6, 0.8, 1, true)
			end
		end)
	end
end

-- Items of a kind split by the stat they buff (elixirs, scrolls, food):
-- { { label, items }, ... }, alphabetical, "Other" last.
local function Sections(list)
	local byKey, out = {}, {}
	for _, c in ipairs(list) do
		local label = ns.Catalog.Section(c) or "Other"
		local key = label:lower()
		if not byKey[key] then
			byKey[key] = { label = label:sub(1, 1):upper() .. label:sub(2), items = {} }
			out[#out + 1] = byKey[key]
		end
		table.insert(byKey[key].items, c)
	end
	table.sort(out, function(a, b)
		if (a.label == "Other") ~= (b.label == "Other") then return b.label == "Other" end
		return a.label < b.label
	end)
	return out
end

local PickerMenu
PickerMenu = function(owner, root)
	local p = Selected()
	if not p then return end
	local showAll, allLevels = ns.char.showAll, ns.char.allLevels
	root:CreateTitle(showAll and "All consumables" or ("For: " .. RolesText()))
	-- the filters change the lists: rebuild the menu
	root:CreateCheckbox("Show all consumables", function() return ns.char.showAll or false end, function()
		ns.char.showAll = not ns.char.showAll or nil
		return W.ReopenMenu(owner, PickerMenu)
	end)
	local lower = root:CreateCheckbox("Show lower ranks", function() return ns.char.allLevels or false end, function()
		ns.char.allLevels = not ns.char.allLevels or nil
		return W.ReopenMenu(owner, PickerMenu)
	end)
	-- "Show all" already includes the lower ranks: greyed, its own state kept
	if showAll and lower then
		if lower.SetEnabled then lower:SetEnabled(false) end
		if lower.SetTooltip then
			lower:SetTooltip(function(tooltip)
				tooltip:SetText("Show lower ranks")
				tooltip:AddLine("Included in Show all consumables.", 1, 1, 1, true)
			end)
		end
	end
	root:CreateDivider()
	for _, kind in ipairs(ns.Catalog.KINDS) do
		local list = ns.Catalog.List(kind.key, showAll, allLevels)
		if #list > 0 then
			local sub = root:CreateButton(string.format("%s (%d)", kind.label, #list))
			if sub.SetScrollMode then pcall(sub.SetScrollMode, sub, 560) end
			local sections = ns.Catalog.Section(list[1]) and Sections(list) or nil
			if sections and #sections > 1 then
				-- one list, a header line per stat
				for i, section in ipairs(sections) do
					if i > 1 then sub:CreateDivider() end
					sub:CreateTitle(section.label)
					for _, c in ipairs(section.items) do PickerEntry(sub, p, c) end
				end
			else
				for _, c in ipairs(list) do PickerEntry(sub, p, c) end
			end
		end
	end
end

local function WowSimsMenu(_, root)
	local p = Selected()
	if not p then return end
	local sims = ns.Presets.WowSimsForClass()
	root:CreateTitle(#sims > 0 and "Add the consumables WoWSims sets up for" or "WoWSims has no setup for this class")
	for _, sim in ipairs(sims) do
		local b = root:CreateButton(string.format("%s - %s (%d items)", sim.spec, sim.name, #sim.items), function()
			local n = ns.Presets.ImportWowSims(p, sim)
			ns.Print("%d consumables added from WoWSims %s - %s", n, sim.spec, sim.name)
		end)
		if b and b.SetTooltip then
			b:SetTooltip(function(tooltip)
				tooltip:SetText(sim.spec .. " - " .. sim.name)
				for _, pick in ipairs(sim.items) do
					tooltip:AddLine(ns.Catalog.Name(pick[1]) .. (pick[2] and (" (" .. pick[2]:upper() .. ")") or ""), 1, 1, 1)
				end
				tooltip:AddLine("Items already in the preset are kept as they are.", 0.6, 0.6, 0.6, true)
			end)
		end
	end
end

local function ModeMenu(_, root)
	local _, how = ns.Presets.Active()
	local auto = ns.Presets.Match()
	root:CreateRadio("Automatic" .. (auto and (" (" .. auto.name .. ")") or " (none matches here)"),
		function() return how ~= "forced" end, function() ns.Presets.Force(nil) end)
	root:CreateDivider()
	for _, p in ipairs(ns.Presets.Mine()) do
		root:CreateRadio("Force: " .. p.name, function() return ns.char.forced == p.id end,
			function() ns.Presets.Force(p.id) end)
	end
end

local OptionsMenu
OptionsMenu = function(owner, root)
	local s = ns.settings
	local roles = root:CreateButton("Consumables offered")
	roles:CreateRadio("From my talents (" .. (function()
		local names = {}
		for _, r in ipairs(ns.Catalog.ROLES) do if ns.Catalog.SpecRoles()[r.key] then names[#names + 1] = r.label end end
		return table.concat(names, ", ")
	end)() .. ")", function() return ns.char.roles == nil end, function() ns.char.roles = nil end)
	roles:CreateDivider()
	for _, r in ipairs(ns.Catalog.ROLES) do
		roles:CreateCheckbox(r.label, function() return ns.Catalog.ActiveRoles()[r.key] or false end, function()
			local set = {}
			for k, v in pairs(ns.Catalog.ActiveRoles()) do set[k] = v end
			set[r.key] = not set[r.key] or nil
			ns.char.roles = set
		end)
	end
	root:CreateCheckbox("Show all consumables", function() return ns.char.showAll or false end, function()
		ns.char.showAll = not ns.char.showAll or nil
		return W.ReopenMenu(owner, OptionsMenu)
	end)
	local lower = root:CreateCheckbox("Show lower ranks", function() return ns.char.allLevels or false end,
		function() ns.char.allLevels = not ns.char.allLevels or nil end)
	if ns.char.showAll and lower and lower.SetEnabled then lower:SetEnabled(false) end
	root:CreateDivider()
	root:CreateTitle("Tracker")
	root:CreateRadio("Beside the character sheet", function() return s.placement == "sheet" end,
		function() s.placement = "sheet"; ns.TrackerUI.Place(); ns.TrackerUI.Refresh() end)
	root:CreateRadio("Floating (drag to move)", function() return s.placement == "float" end,
		function() s.placement = "float"; ns.TrackerUI.Place(); ns.TrackerUI.Refresh() end)
	root:CreateCheckbox("Lock floating tracker", function() return s.trackerLocked or false end,
		function() s.trackerLocked = not s.trackerLocked end)
	local warn = root:CreateButton("Warn when less than")
	for _, m in ipairs({ 2, 5, 10, 15, 30 }) do
		warn:CreateRadio(m .. " minutes left", function() return s.warnMinutes == m end,
			function() s.warnMinutes = m; ns.TrackerUI.Refresh() end)
	end
end

-------------------------------------------------------------------------------
-- Left column: preset list
-------------------------------------------------------------------------------
local function CreateListButton(parent, i)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(LEFT_W, LIST_ROW_H - 2)
	b:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -(i - 1) * LIST_ROW_H)
	b.bg = b:CreateTexture(nil, "BACKGROUND")
	b.bg:SetAllPoints()
	b.bg:SetColorTexture(1, 1, 1, 0.06)
	b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	b.name = W.Text(b, "GameFontNormal")
	b.name:SetPoint("TOPLEFT", 6, -3)
	b.name:SetPoint("RIGHT", b, "RIGHT", -6, 0)
	b.name:SetJustifyH("LEFT")
	b.cond = W.Text(b, "GameFontDisableSmall")
	b.cond:SetPoint("TOPLEFT", b.name, "BOTTOMLEFT", 0, -1)
	b.cond:SetPoint("RIGHT", b, "RIGHT", -6, 0)
	b.cond:SetJustifyH("LEFT")
	b:SetScript("OnClick", function(self) Select(self.presetId) end)
	return b
end

-------------------------------------------------------------------------------
-- Right side: consumable rows
-------------------------------------------------------------------------------
local function SaveWant(box)
	local p, row = Selected(), box:GetParent()
	local e = p and row.index and p.items[row.index]
	if not e then return end
	e.want = math.max(0, tonumber(box:GetText()) or 0)
	e.stackPending = nil
	box:ClearFocus()
	ns.Presets.Changed()
end

local function CreateItemRow(parent, i)
	local row = CreateFrame("Frame", nil, parent)
	row:SetSize(parent:GetWidth() or 470, ITEM_ROW_H)
	row:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -(i - 1) * ITEM_ROW_H)
	row.hover = CreateFrame("Frame", nil, row)
	row.hover:SetPoint("TOPLEFT", row, "TOPLEFT", 26, 0)
	row.hover:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -150, 0)
	row.hover:EnableMouse(true)
	row.hover:SetScript("OnEnter", function(self)
		local d = self:GetParent().id
		if d then W.ItemTooltip(self, d) end
	end)
	row.hover:SetScript("OnLeave", function() GameTooltip:Hide() end)
	row.hover:SetScript("OnReceiveDrag", function() ConfigUI.DropCursorItem() end)
	row.hover:SetScript("OnMouseDown", function() ConfigUI.DropCursorItem() end)
	-- unticked: kept in the list, ignored by the tracker and the shopping
	row.on = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
	row.on:SetSize(24, 24)
	row.on:SetPoint("LEFT", 0, 0)
	row.on:SetScript("OnClick", function(self)
		local p, index = Selected(), self:GetParent().index
		local e = p and index and p.items[index]
		if not e then return end
		e.off = not self:GetChecked() or nil
		ns.Presets.Changed()
	end)
	row.on:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("In use")
		GameTooltip:AddLine("Untick to keep the item in the list without tracking or buying it.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	row.on:SetScript("OnLeave", function() GameTooltip:Hide() end)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(24, 24)
	row.icon:SetPoint("LEFT", 26, 0)
	row.name = W.Text(row, "GameFontHighlight")
	row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 6, 0)
	row.name:SetPoint("RIGHT", row, "RIGHT", -150, 0)
	row.name:SetJustifyH("LEFT")
	row.info = W.Text(row, "GameFontDisableSmall")
	row.info:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -1)
	row.info:SetPoint("RIGHT", row, "RIGHT", -150, 0)
	row.info:SetJustifyH("LEFT")
	if row.info.SetWordWrap then row.info:SetWordWrap(false) end
	row.remove = CreateFrame("Button", nil, row, "UIPanelCloseButton")
	row.remove:SetSize(22, 22)
	row.remove:SetPoint("RIGHT", row, "RIGHT", 0, 0)
	row.remove:SetScript("OnClick", function(self)
		local p, index = Selected(), self:GetParent().index
		if p and index then ns.Presets.RemoveItem(p, index) end
	end)
	row.slot = W.Button(row, "MH", 36, 20)
	row.slot:SetPoint("RIGHT", row.remove, "LEFT", -4, 0)
	row.slot:SetScript("OnClick", function(self)
		local p, index = Selected(), self:GetParent().index
		local e = p and index and p.items[index]
		if not e then return end
		e.slot = e.slot == "oh" and "mh" or "oh"
		ns.Presets.Changed()
	end)
	row.slot:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText("Weapon: main hand / off hand"); GameTooltip:Show()
	end)
	row.slot:SetScript("OnLeave", function() GameTooltip:Hide() end)
	row.want = CreateFrame("EditBox", nil, row, "InputBoxTemplate")
	row.want:SetSize(32, 20)
	row.want:SetPoint("RIGHT", row.slot, "LEFT", -8, 0)
	row.want:SetAutoFocus(false)
	row.want:SetNumeric(true)
	row.want:SetMaxLetters(3)
	row.want:SetScript("OnEnterPressed", SaveWant)
	row.want:SetScript("OnEditFocusLost", SaveWant)
	row.want:SetScript("OnEscapePressed", function(self) self:ClearFocus(); ConfigUI.Refresh() end)
	row.wantLabel = W.Text(row, "GameFontDisableSmall", "carry")
	row.wantLabel:SetPoint("RIGHT", row.want, "LEFT", -6, 0)
	return row
end

-------------------------------------------------------------------------------
-- Window
-------------------------------------------------------------------------------
local function ParseItem(text)
	if not text then return nil end
	return tonumber(text:match("item:(%d+)")) or tonumber(text:match("^%s*(%d+)%s*$"))
end

local function AddItemId(id)
	local p = Selected()
	if not (p and id) then return false end
	ns.Catalog.AddCustom(id)
	ns.Presets.AddItem(p, id)
	return true
end

-- An item held on the cursor (picked up from the bags) is added and put back.
local function DropCursorItem()
	if not GetCursorInfo then return false end
	local kind, id = GetCursorInfo()
	if kind ~= "item" or not tonumber(id) then return false end
	ClearCursor()
	return AddItemId(tonumber(id))
end
ConfigUI.DropCursorItem = DropCursorItem

local function AddTyped()
	local f = ConfigUI.frame
	if DropCursorItem() then return end
	local id = ParseItem(f.itemBox:GetText())
	if not id then return ns.Print("type an item ID, or drag an item from your bags onto the list") end
	AddItemId(id)
	f.itemBox:SetText("")
	f.itemBox:ClearFocus()
end

function ConfigUI.Create()
	if ConfigUI.frame then return ConfigUI.frame end
	local f = CreateFrame("Frame", "ShConsumsConfig", UIParent, "ButtonFrameTemplate")
	ConfigUI.frame = f
	if ButtonFrameTemplate_HidePortrait then ButtonFrameTemplate_HidePortrait(f) end
	if ButtonFrameTemplate_HideButtonBar then ButtonFrameTemplate_HideButtonBar(f) end
	f:SetSize(WIDTH, HEIGHT)
	f:SetPoint("CENTER")
	f:SetFrameStrata("HIGH")
	f:SetToplevel(true)
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	if f.SetTitle then f:SetTitle("ShConsums") end
	table.insert(UISpecialFrames, "ShConsumsConfig")
	f:Hide()
	f:SetScript("OnShow", function() ConfigUI.Refresh() end)

	-- left column
	f.listTitle = W.Text(f, "GameFontNormal")
	f.listTitle:SetPoint("TOPLEFT", 14, -32)
	f.list = CreateFrame("Frame", nil, f)
	f.list:SetSize(LEFT_W, LIST_ROWS * LIST_ROW_H)
	f.list:SetPoint("TOPLEFT", f.listTitle, "BOTTOMLEFT", 0, -6)
	f.new = W.Button(f, "New", 62)
	f.new:SetPoint("TOPLEFT", f.list, "BOTTOMLEFT", 0, -6)
	f.new:SetScript("OnClick", function() Select(ns.Presets.New("New preset").id) end)
	f.copy = W.Button(f, "Copy", 62)
	f.copy:SetPoint("LEFT", f.new, "RIGHT", 4, 0)
	f.copy:SetScript("OnClick", function()
		local p = Selected()
		if p then Select(ns.Presets.New(p.name .. " (copy)", p).id) end
	end)
	f.delete = W.Button(f, "Delete", 64)
	f.delete:SetPoint("LEFT", f.copy, "RIGHT", 4, 0)
	f.delete:SetScript("OnClick", function()
		local p = Selected()
		if not p then return end
		if not IsShiftKeyDown() then return ns.Print("shift-click Delete to delete %s", p.name) end
		ns.Presets.Delete(p.id)
		ConfigUI.selected = nil
		ConfigUI.Refresh()
	end)
	f.up = W.Button(f, "Up", 62)
	f.up:SetPoint("TOPLEFT", f.new, "BOTTOMLEFT", 0, -4)
	f.up:SetScript("OnClick", function() if Selected() then ns.Presets.Move(ConfigUI.selected, -1) end end)
	f.down = W.Button(f, "Down", 62)
	f.down:SetPoint("LEFT", f.up, "RIGHT", 4, 0)
	f.down:SetScript("OnClick", function() if Selected() then ns.Presets.Move(ConfigUI.selected, 1) end end)
	f.prioHint = W.Text(f, "GameFontDisableSmall", "first match wins")
	f.prioHint:SetPoint("LEFT", f.down, "RIGHT", 6, 0)

	f.activeLabel = W.Text(f, "GameFontNormalSmall", "Active preset")
	f.activeLabel:SetPoint("TOPLEFT", f.up, "BOTTOMLEFT", 0, -14)
	f.mode = W.Button(f, "", LEFT_W, 22)
	f.mode:SetPoint("TOPLEFT", f.activeLabel, "BOTTOMLEFT", 0, -4)
	f.mode:SetScript("OnClick", function(self) W.OpenMenu(self, ModeMenu) end)
	f.prep = W.Button(f, "Preparation checklist", LEFT_W, 22)
	f.prep:SetPoint("TOPLEFT", f.mode, "BOTTOMLEFT", 0, -8)
	f.prep:SetScript("OnClick", function() ns.Prep.Show(ConfigUI.selected) end)
	f.options = W.Button(f, "Options", LEFT_W, 22)
	f.options:SetPoint("TOPLEFT", f.prep, "BOTTOMLEFT", 0, -4)
	f.options:SetScript("OnClick", function(self) W.OpenMenu(self, OptionsMenu) end)
	f.context = W.Text(f, "GameFontDisableSmall")
	f.context:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 14, 10)
	f.context:SetWidth(LEFT_W)
	f.context:SetJustifyH("LEFT")

	-- right side: the selected preset
	local x = 14 + LEFT_W + 16
	local right = CreateFrame("Frame", nil, f)
	f.right = right
	right:SetPoint("TOPLEFT", f, "TOPLEFT", x, -30)
	right:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 10)
	f.nameBox = CreateFrame("EditBox", nil, right, "InputBoxTemplate")
	f.nameBox:SetSize(220, 22)
	f.nameBox:SetPoint("TOPLEFT", right, "TOPLEFT", 6, -4)
	f.nameBox:SetAutoFocus(false)
	f.nameBox:SetMaxLetters(40)
	local function SaveName(self)
		local p = Selected()
		local text = self:GetText()
		if p and text and text:match("%S") and text ~= p.name then p.name = text; ns.Presets.Changed() end
		self:ClearFocus()
	end
	f.nameBox:SetScript("OnEnterPressed", SaveName)
	f.nameBox:SetScript("OnEditFocusLost", SaveName)
	f.nameBox:SetScript("OnEscapePressed", function(self) self:ClearFocus(); ConfigUI.Refresh() end)
	f.auto = W.Check(right, "Activate automatically when:", function(checked)
		local p = Selected()
		if p then p.auto = checked; ns.Presets.Changed() end
	end)
	f.auto:SetPoint("LEFT", f.nameBox, "RIGHT", 14, 0)

	local condW = 114
	f.condGroup = W.Button(right, "", condW)
	f.condGroup:SetPoint("TOPLEFT", f.nameBox, "BOTTOMLEFT", -6, -10)
	f.condGroup:SetScript("OnClick", function(self) W.OpenMenu(self, CondMenu("group", ns.Context.GROUPS, "Group")) end)
	f.condInstance = W.Button(right, "", condW)
	f.condInstance:SetPoint("LEFT", f.condGroup, "RIGHT", 4, 0)
	f.condInstance:SetScript("OnClick", function(self) W.OpenMenu(self, CondMenu("instance", ns.Context.INSTANCE_KINDS, "Instance type")) end)
	f.condSize = W.Button(right, "", condW)
	f.condSize:SetPoint("LEFT", f.condInstance, "RIGHT", 4, 0)
	f.condSize:SetScript("OnClick", function(self) W.OpenMenu(self, CondMenu("size", SizeEntries(), "Raid size")) end)
	f.condPlaces = W.Button(right, "", condW)
	f.condPlaces:SetPoint("LEFT", f.condSize, "RIGHT", 4, 0)
	f.condPlaces:SetScript("OnClick", function(self) W.OpenMenu(self, PlacesMenu) end)
	f.condText = W.Text(right, "GameFontDisableSmall")
	f.condText:SetPoint("TOPLEFT", f.condGroup, "BOTTOMLEFT", 2, -4)
	f.condText:SetPoint("RIGHT", right, "RIGHT", -4, 0)
	f.condText:SetJustifyH("LEFT")

	f.itemsTitle = W.Text(right, "GameFontNormal", "Consumables")
	f.itemsTitle:SetPoint("TOPLEFT", f.condText, "BOTTOMLEFT", -2, -14)
	f.add = W.Button(right, "Add consumable", 120)
	f.add:SetPoint("LEFT", f.itemsTitle, "RIGHT", 12, 0)
	f.add:SetScript("OnClick", function(self) W.OpenMenu(self, PickerMenu) end)
	f.wowsims = W.Button(right, "From WoWSims", 104)
	f.wowsims:SetPoint("LEFT", f.add, "RIGHT", 4, 0)
	f.wowsims:SetScript("OnClick", function(self) W.OpenMenu(self, WowSimsMenu) end)
	f.itemBox = CreateFrame("EditBox", nil, right, "InputBoxTemplate")
	f.itemBox:SetSize(90, 20)
	f.itemBox:SetPoint("LEFT", f.wowsims, "RIGHT", 12, 0)
	f.itemBox:SetAutoFocus(false)
	f.itemBox:SetScript("OnEnterPressed", AddTyped)
	f.itemBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	f.itemBox:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Other item")
		GameTooltip:AddLine("Item ID then Enter, or drag an item from your bags onto this box or the list.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	f.itemBox:SetScript("OnLeave", function() GameTooltip:Hide() end)
	f.itemBox:SetScript("OnReceiveDrag", DropCursorItem)
	f.itemBox:SetScript("OnMouseDown", DropCursorItem)
	f.itemAdd = W.Button(right, "Add", 44)
	f.itemAdd:SetPoint("LEFT", f.itemBox, "RIGHT", 4, 0)
	f.itemAdd:SetScript("OnClick", AddTyped)

	f.scroll = CreateFrame("ScrollFrame", nil, right, "UIPanelScrollFrameTemplate")
	f.scroll:SetPoint("TOPLEFT", f.itemsTitle, "BOTTOMLEFT", 0, -10)
	f.scroll:SetPoint("BOTTOMRIGHT", right, "BOTTOMRIGHT", -26, 34)
	-- dropping an item from the bags anywhere on the list adds it
	f.drop = CreateFrame("Button", nil, right)
	f.drop:SetAllPoints(f.scroll)
	f.drop:SetFrameLevel(math.max(0, (tonumber(f.scroll:GetFrameLevel()) or 1) - 1))
	f.drop:SetScript("OnReceiveDrag", DropCursorItem)
	f.drop:SetScript("OnClick", DropCursorItem)
	f.content = CreateFrame("Frame", nil, f.scroll)
	f.content:SetSize(WIDTH - x - 50, ITEM_ROW_H)
	f.scroll:SetScrollChild(f.content)
	f.empty = W.Text(f.content, "GameFontDisable", "No consumable yet: Add consumable, or start from WoWSims.")
	f.empty:SetPoint("TOPLEFT", 4, -6)

	-- shopping summary; the details are in the preparation checklist
	f.shopTitle = W.Text(right, "GameFontNormal", "Shopping")
	f.shopTitle:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 0, 10)
	f.shop = W.Text(right, "GameFontHighlightSmall")
	f.shop:SetPoint("LEFT", f.shopTitle, "RIGHT", 10, 0)
	f.shop:SetJustifyH("LEFT")
	f.bankSeen = W.Text(right, "GameFontDisableSmall")
	f.bankSeen:SetPoint("LEFT", f.shop, "RIGHT", 10, 0)
	f.shopOpen = W.Button(right, "Checklist", 80, 20)
	f.shopOpen:SetPoint("BOTTOMRIGHT", right, "BOTTOMRIGHT", -4, 6)
	f.shopOpen:SetScript("OnClick", function() ns.Prep.Show(ConfigUI.selected) end)

	f.none = W.Text(right, "GameFontDisable", "Create a preset with New.")
	f.none:SetPoint("CENTER")

	return f
end

local function CondButtonText(label, set, all)
	if not set or next(set) == nil then return label .. ": any" end
	local n = 0
	for _ in pairs(set) do n = n + 1 end
	if n == 1 and all then
		for _, e in ipairs(all) do if set[e.key] then return e.label end end
	end
	return label .. ": " .. n
end

-- "12/20 ready, 3 in bank, 5 to get"
local function ShoppingText(p)
	local total, ready, bank, get = 0, 0, 0, 0
	for _, r in ipairs(ns.Presets.Shopping(p)) do
		if (r.want or 0) > 0 then
			total = total + 1
			if r.need == 0 then ready = ready + 1 end
			if r.fromBank > 0 then bank = bank + 1 end
			if r.toGet > 0 or r.ask > 0 then get = get + 1 end
		end
	end
	if total == 0 then return W.Color(GREY, "set the carry counts") end
	local parts = { W.Color(ready == total and GREEN or "ffffff", ready .. "/" .. total .. " ready") }
	if bank > 0 then parts[#parts + 1] = W.Color(ORANGE, bank .. " in bank") end
	if get > 0 then parts[#parts + 1] = W.Color(RED, get .. " to get") end
	return table.concat(parts, ", ")
end

function ConfigUI.Refresh()
	local f = ConfigUI.frame
	if not f or not f:IsShown() then return end
	local class = UnitClass("player")
	f.listTitle:SetText("Presets - " .. (class or ""))
	local mine = ns.Presets.Mine()
	if not Selected() or Selected().class ~= (ns.ClassInfo()) then
		local active = ns.Presets.Active()
		ConfigUI.selected = active and active.id or (mine[1] and mine[1].id) or nil
	end
	local active, how = ns.Presets.Active()
	for i = 1, math.max(#mine, #ConfigUI.listButtons) do
		local b = ConfigUI.listButtons[i]
		local p = mine[i]
		if p and i <= LIST_ROWS then
			b = b or CreateListButton(f.list, i)
			ConfigUI.listButtons[i] = b
			b.presetId = p.id
			local mark = (p == active) and W.Color(GREEN, " *") or ""
			b.name:SetText((p.auto and p.name or W.Color(GREY, p.name)) .. mark)
			b.cond:SetText(p.auto and ns.Context.DescribeCond(p.cond) or "manual only")
			b.bg:SetColorTexture(1, 0.82, 0, p.id == ConfigUI.selected and 0.18 or 0.04)
			b:Show()
		elseif b then
			b:Hide()
		end
	end
	f.mode:SetText(active and ((how == "forced" and "Forced: " or "Auto: ") .. active.name) or "Automatic (none here)")
	f.context:SetText("Here: " .. ns.Context.Describe())

	local p = Selected()
	f.right:SetShown(true)
	local hasPreset = p ~= nil
	for _, w in ipairs({ f.nameBox, f.auto, f.condGroup, f.condInstance, f.condSize, f.condPlaces, f.condText,
		f.itemsTitle, f.add, f.wowsims, f.itemBox, f.itemAdd, f.scroll, f.drop, f.shopTitle, f.shop, f.bankSeen, f.shopOpen }) do
		w:SetShown(hasPreset)
	end
	f.none:SetShown(not hasPreset)
	f.copy:SetEnabled(hasPreset)
	f.delete:SetEnabled(hasPreset)
	f.up:SetEnabled(hasPreset)
	f.down:SetEnabled(hasPreset)
	if not p then return end

	if not f.nameBox:HasFocus() then f.nameBox:SetText(p.name) end
	f.auto:SetChecked(p.auto)
	f.condGroup:SetText(CondButtonText("Group", p.cond.group, ns.Context.GROUPS))
	f.condInstance:SetText(CondButtonText("Instance", p.cond.instance, ns.Context.INSTANCE_KINDS))
	f.condSize:SetText(CondButtonText("Size", p.cond.size, SizeEntries()))
	f.condPlaces:SetText(CondButtonText("Places", p.cond.places))
	local matches = ns.Context.Matches(p.cond)
	f.condText:SetText((p.auto and "" or W.Color(ORANGE, "Manual only (force it from Active preset). "))
		.. ns.Context.DescribeCond(p.cond) .. "  -  " .. (matches and W.Color(GREEN, "matches here") or W.Color(GREY, "not here")))

	local conflicts = ns.Presets.Conflicts(p)
	for i, e in ipairs(p.items) do
		local row = ConfigUI.itemRows[i] or CreateItemRow(f.content, i)
		ConfigUI.itemRows[i] = row
		row.index, row.id = i, e.id
		local c = ns.Catalog.Get(e.id)
		row.icon:SetTexture(ns.Catalog.Icon(e.id))
		row.on:SetChecked(not e.off)
		if row.icon.SetDesaturated then row.icon:SetDesaturated(e.off and true or false) end
		row.icon:SetAlpha(e.off and 0.5 or 1)
		row.name:SetText(e.off and W.Color(GREY, ns.Catalog.Name(e.id)) or ns.Catalog.Name(e.id))
		local info = c and c.s or (c and ns.Catalog.KIND_LABEL[c.k]) or ""
		if conflicts[i] then
			info = W.Color(ORANGE, "does not stack with " .. table.concat(conflicts[i], ", "))
		end
		if e.off then info = W.Color(GREY, "not in use") end
		row.info:SetText(info)
		if not row.want:HasFocus() then row.want:SetText(tostring(e.want or 0)) end
		local weapon = c and ns.Catalog.WEAPON_KINDS[c.k]
		row.slot:SetShown(weapon and true or false)
		if weapon then row.slot:SetText(e.slot == "oh" and "OH" or "MH") end
		row:Show()
	end
	for i = #p.items + 1, #ConfigUI.itemRows do ConfigUI.itemRows[i]:Hide(); ConfigUI.itemRows[i].index = nil end
	f.content:SetHeight(math.max(ITEM_ROW_H, #p.items * ITEM_ROW_H))
	f.empty:SetShown(#p.items == 0)

	f.shop:SetText(ShoppingText(p))
	local seen = ns.char.bankSeen
	f.bankSeen:SetText(seen and "" or W.Color(ORANGE, "open your bank once to count it"))
end

function ConfigUI.Show() ConfigUI.Create():Show() end
function ConfigUI.Toggle()
	local f = ConfigUI.Create()
	if f:IsShown() then f:Hide() else f:Show() end
end

local refreshSoon = ns.Debounce(0.1, function() ConfigUI.Refresh() end)
function ConfigUI.OnLogin()
	ns.Presets.Listen(refreshSoon)
	ns.Stock.Listen(refreshSoon)
	ns.Context.Listen(refreshSoon)
	ns.On("GET_ITEM_INFO_RECEIVED", refreshSoon)
end
ns.RegisterModule(ConfigUI)
