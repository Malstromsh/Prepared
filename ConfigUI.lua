-- ShConsums - ConfigUI
-- Preset editor. Header: the selected preset and its state. Left panel: the
-- presets of the character's class (priority order). Right: activation, and
-- the consumables to keep up and to carry in a panel. Footer: shopping.
-- Second tab: options.
local _, ns = ...
local W = ns.Widgets

local ConfigUI = { name = "ConfigUI", listButtons = {}, itemRows = {} }
ns.ConfigUI = ConfigUI

local WIDTH, HEIGHT = 720, 540
local LEFT_W, LIST_ROWS, LIST_ROW_H = 200, 11, 34
local HEADER_H, FOOTER_H = 44, 30 -- header band under the title bar, footer band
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

-- Every activation setting in one menu: automatic, then one submenu per
-- condition.
local function ActivationMenu(owner, root)
	local p = Selected()
	if not p then return end
	root:CreateCheckbox("Activate automatically", function() return p.auto end,
		function() p.auto = not p.auto; ns.Presets.Changed() end)
	root:CreateDivider()
	root:CreateTitle("Where (every condition must match)")
	local group = root:CreateButton("Group")
	CondMenu("group", ns.Context.GROUPS, "Group")(owner, group)
	local instance = root:CreateButton("Instance type")
	CondMenu("instance", ns.Context.INSTANCE_KINDS, "Instance type")(owner, instance)
	local size = root:CreateButton("Raid size")
	CondMenu("size", SizeEntries(), "Raid size")(owner, size)
	local places = root:CreateButton("Places")
	PlacesMenu(owner, places)
	root:CreateDivider()
	root:CreateButton("Anywhere (clear every condition)", function() p.cond = {}; ns.Presets.Changed() end)
end

-- Raid buffs of the selected preset: which ones to expect and the
-- blessings by priority (the first ones, one per paladin).
local SHORT = { fort = "Fort", mark = "Mark", ai = "Int", spirit = "Spirit", bshout = "Shout", healthstone = "Stone",
	kings = "Kings", might = "Might", wisdom = "Wisdom" }
local BUFF_KEYS = { "fort", "mark", "ai", "spirit", "bshout", "healthstone" }

local RaidMenu
RaidMenu = function(owner, root)
	local p = Selected()
	if not p then return end
	local cfg = ns.RaidBuffs.Settings(p)
	local function changed() ns.Presets.Changed() end
	local function reopen() ns.Presets.Changed(); return W.ReopenMenu(owner, RaidMenu) end
	root:CreateTitle("Expected when the group can give it")
	for _, key in ipairs(BUFF_KEYS) do
		local fam = ns.RaidBuffs.FAMILIES[key]
		local label = key == "healthstone" and "Healthstone (warlock)"
			or (ns.RaidBuffs.Label(key) .. " (" .. fam.class:lower() .. ")")
		root:CreateCheckbox(label, function() return not cfg.off[key] end,
			function() cfg.off[key] = not cfg.off[key] or nil; changed() end)
	end
	root:CreateDivider()
	root:CreateTitle("Blessings by priority (the first ones, one per paladin)")
	for i, key in ipairs(cfg.blessings) do
		local sub = root:CreateButton(i .. ". " .. ns.RaidBuffs.Label(key))
		if i > 1 then
			sub:CreateButton("Move up", function()
				cfg.blessings[i], cfg.blessings[i - 1] = cfg.blessings[i - 1], cfg.blessings[i]
				return reopen()
			end)
		end
		if i < #cfg.blessings then
			sub:CreateButton("Move down", function()
				cfg.blessings[i], cfg.blessings[i + 1] = cfg.blessings[i + 1], cfg.blessings[i]
				return reopen()
			end)
		end
		sub:CreateButton("Remove", function() table.remove(cfg.blessings, i); return reopen() end)
	end
	local add
	for _, key in ipairs(ns.RaidBuffs.BLESSINGS) do
		local listed = false
		for _, k in ipairs(cfg.blessings) do if k == key then listed = true end end
		if not listed then
			add = add or root:CreateButton("Add a blessing")
			add:CreateButton(ns.RaidBuffs.Label(key), function() table.insert(cfg.blessings, key); return reopen() end)
		end
	end
end

-- "Fort, Mark, Int · Kings > Might > Wisdom"
local function RaidText(p)
	local cfg = ns.RaidBuffs.Settings(p)
	local buffs, blessings = {}, {}
	for _, key in ipairs(BUFF_KEYS) do if not cfg.off[key] then buffs[#buffs + 1] = SHORT[key] end end
	for _, key in ipairs(cfg.blessings) do blessings[#blessings + 1] = SHORT[key] end
	local parts = { #buffs > 0 and table.concat(buffs, ", ") or "none" }
	if #blessings > 0 then parts[#parts + 1] = table.concat(blessings, " > ") end
	return table.concat(parts, " · ")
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
				local what = (c.k == "scroll" and "scroll") or (c.k == "elixir" and "elixir") or "consumable"
				tooltip:AddLine("Does not stack with another " .. c.gn .. " " .. what, 1, 0.6, 0.2, true)
			end
			if c.k == "food" and ns.Catalog.Stacks(c.id) then
				tooltip:AddLine("Stacks with a Well Fed food", 0.4, 0.87, 0.4, true)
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

-------------------------------------------------------------------------------
-- Left column: preset list. Each row: auto checkbox and force button; left
-- click selects, right click opens the actions, dragging reorders (the
-- first automatic preset whose conditions match wins).
-------------------------------------------------------------------------------
local function DeletePreset(p)
	local function doDelete()
		ns.Presets.Delete(p.id)
		if ConfigUI.selected == p.id then ConfigUI.selected = nil end
		ConfigUI.Refresh()
	end
	if StaticPopup_Show and StaticPopupDialogs then
		StaticPopupDialogs.SHCONSUMS_DELETE_PRESET = StaticPopupDialogs.SHCONSUMS_DELETE_PRESET or {
			text = "Delete the preset %s?", button1 = YES or "Yes", button2 = NO or "No",
			OnAccept = function(_, data) if data then data() end end,
			timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
		}
		StaticPopup_Show("SHCONSUMS_DELETE_PRESET", p.name, nil, doDelete)
	else
		doDelete()
	end
end

local function PresetMenu(owner, root)
	local p = ns.Presets.Get(owner.presetId)
	if not p then return end
	root:CreateTitle(p.name)
	local forced = ns.char.forced == p.id
	root:CreateButton(forced and "Stop forcing (back to automatic)" or "Force this preset", function()
		ns.Presets.Force(not forced and p.id or nil)
	end)
	root:CreateCheckbox("Activate automatically", function() return p.auto end,
		function() p.auto = not p.auto; ns.Presets.Changed() end)
	root:CreateDivider()
	root:CreateButton("Rename", function()
		W.Prompt("Rename the preset", p.name, function(name) p.name = name; ns.Presets.Changed() end)
	end)
	root:CreateButton("Duplicate", function() Select(ns.Presets.New(p.name .. " (copy)", p).id) end)
	root:CreateButton("Preparation checklist", function() ns.Prep.Show(p.id) end)
	root:CreateDivider()
	root:CreateButton(W.Color(RED, "Delete"), function() DeletePreset(p) end)
end

-- Row under the cursor while dragging a preset.
local function RowUnderMouse()
	for _, b in ipairs(ConfigUI.listButtons) do
		if b:IsShown() and b:IsMouseOver() then return b end
	end
end

local function CreateListButton(parent, i)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize((parent:GetWidth() or LEFT_W), LIST_ROW_H - 2)
	b:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -(i - 1) * LIST_ROW_H)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:RegisterForDrag("LeftButton")
	b.bg = b:CreateTexture(nil, "BACKGROUND")
	b.bg:SetAllPoints()
	b.bg:SetColorTexture(1, 1, 1, 0.06)
	b.activeBar = b:CreateTexture(nil, "ARTWORK")
	b.activeBar:SetPoint("TOPLEFT")
	b.activeBar:SetPoint("BOTTOMLEFT")
	b.activeBar:SetWidth(3)
	b.activeBar:SetColorTexture(0.4, 0.87, 0.4, 1)
	b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")

	b.force = W.ToggleButton(b, "Force", "Forced", 52, 18)
	b.force:SetPoint("RIGHT", b, "RIGHT", -2, 0)
	b.force:SetScript("OnClick", function(self)
		local id = self:GetParent().presetId
		ns.Presets.Force(ns.char.forced ~= id and id or nil)
	end)
	b.force:SetScript("OnEnter", function(self)
		local forced = ns.char.forced == self:GetParent().presetId
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(forced and "Forced" or "Force")
		GameTooltip:AddLine(forced and "Click to go back to the automatic preset."
			or "Use this preset everywhere until you click again.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	b.force:SetScript("OnLeave", function() GameTooltip:Hide() end)
	b.auto = CreateFrame("CheckButton", nil, b, "UICheckButtonTemplate")
	b.auto:SetSize(22, 22)
	b.auto:SetPoint("RIGHT", b.force, "LEFT", -2, 0)
	b.auto:SetScript("OnClick", function(self)
		local p = ns.Presets.Get(self:GetParent().presetId)
		if p then p.auto = self:GetChecked() and true or false; ns.Presets.Changed() end
	end)
	b.auto:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Automatic")
		GameTooltip:AddLine("Activates by itself where its conditions match. Unticked: only when forced.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	b.auto:SetScript("OnLeave", function() GameTooltip:Hide() end)

	b.name = W.Text(b, "GameFontNormal")
	b.name:SetPoint("TOPLEFT", 8, -4)
	b.name:SetPoint("RIGHT", b.auto, "LEFT", -2, 0)
	b.name:SetJustifyH("LEFT")
	if b.name.SetWordWrap then b.name:SetWordWrap(false) end
	b.cond = W.Text(b, "GameFontDisableSmall")
	b.cond:SetPoint("TOPLEFT", b.name, "BOTTOMLEFT", 0, -2)
	b.cond:SetPoint("RIGHT", b.auto, "LEFT", -2, 0)
	b.cond:SetJustifyH("LEFT")
	if b.cond.SetWordWrap then b.cond:SetWordWrap(false) end

	b:SetScript("OnClick", function(self, button)
		if button == "RightButton" then W.OpenMenu(self, PresetMenu) else Select(self.presetId) end
	end)
	b:SetScript("OnEnter", function(self)
		local p = ns.Presets.Get(self.presetId)
		if not p then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(p.name)
		GameTooltip:AddLine(p.auto and ("Automatic: " .. ns.Context.DescribeCond(p.cond)) or "Manual only", 1, 1, 1, true)
		GameTooltip:AddLine("Right-click: rename, duplicate, delete...", 0.6, 0.6, 0.6)
		GameTooltip:AddLine("Drag onto another preset to reorder: the first automatic preset that matches wins.", 0.6, 0.6, 0.6, true)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	b:SetScript("OnDragStart", function(self)
		ConfigUI.dragId = self.presetId
		ConfigUI.frame.dropLine:Show()
	end)
	b:SetScript("OnDragStop", function()
		local id = ConfigUI.dragId
		ConfigUI.dragId = nil
		ConfigUI.frame.dropLine:Hide()
		local target = RowUnderMouse()
		if id and target and target.presetId ~= id then ns.Presets.MoveTo(id, target.presetId) end
	end)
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

-- Header band under the title bar, with a line under it: the window's
-- title area for the current tab.
local function CreateHeader(f)
	if f.TopTileStreaks then f.TopTileStreaks:Hide() end
	local h = CreateFrame("Frame", nil, f)
	h:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -22)
	h:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -22)
	h:SetHeight(HEADER_H)
	h.bg = h:CreateTexture(nil, "BACKGROUND", nil, 1)
	h.bg:SetAllPoints()
	h.bg:SetColorTexture(0, 0, 0, 0.35)
	h.line = h:CreateTexture(nil, "ARTWORK")
	h.line:SetHeight(1)
	h.line:SetPoint("BOTTOMLEFT")
	h.line:SetPoint("BOTTOMRIGHT")
	h.line:SetColorTexture(1, 0.82, 0, 0.35)
	return h
end

-- Footer band at the bottom of a page, with a line above it.
local function CreateFooter(page)
	local foot = CreateFrame("Frame", nil, page)
	foot:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 4, 4)
	foot:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -4, 4)
	foot:SetHeight(FOOTER_H)
	foot.bg = foot:CreateTexture(nil, "BACKGROUND", nil, 1)
	foot.bg:SetAllPoints()
	foot.bg:SetColorTexture(0, 0, 0, 0.35)
	foot.line = foot:CreateTexture(nil, "ARTWORK")
	foot.line:SetHeight(1)
	foot.line:SetPoint("TOPLEFT")
	foot.line:SetPoint("TOPRIGHT")
	foot.line:SetColorTexture(1, 0.82, 0, 0.35)
	return foot
end

local BODY_TOP = -(22 + HEADER_H + 8)
local BODY_BOTTOM = 4 + FOOTER_H + 6

function ConfigUI.Create()
	if ConfigUI.frame then return ConfigUI.frame end
	local f = CreateFrame("Frame", "ShConsumsConfig", UIParent, "ButtonFrameTemplate")
	ConfigUI.frame = f
	if ButtonFrameTemplate_HidePortrait then ButtonFrameTemplate_HidePortrait(f) end
	if ButtonFrameTemplate_HideButtonBar then ButtonFrameTemplate_HideButtonBar(f) end
	if f.Inset then f.Inset:Hide() end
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
	if f.SetTitle then f:SetTitle(ns.DISPLAY_NAME) end
	table.insert(UISpecialFrames, "ShConsumsConfig")
	f:Hide()
	f:SetScript("OnShow", function() ConfigUI.Refresh() end)
	f.header = CreateHeader(f)

	-- pages, switched by the tabs under the window
	local page = CreateFrame("Frame", nil, f)
	page:SetAllPoints(f)
	f.presetsPage = page
	f.optionsPage = ConfigUI.CreateOptionsPage(f)
	f.lookPage = ConfigUI.CreateLookPage(f)
	f.pages = { f.presetsPage, f.optionsPage, f.lookPage }
	f.tabs = {}
	for i, label in ipairs({ "Presets", "Options", "Appearance" }) do
		local ok, tab = pcall(CreateFrame, "Button", "ShConsumsConfigTab" .. i, f, "PanelTabButtonTemplate")
		if not ok then tab = CreateFrame("Button", "ShConsumsConfigTab" .. i, f, "UIPanelButtonTemplate"); tab:SetSize(100, 24) end
		tab:SetText(label)
		tab:SetID(i)
		if i == 1 then tab:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 12, 2)
		else tab:SetPoint("LEFT", f.tabs[i - 1], "RIGHT", -14, 0) end
		if PanelTemplates_TabResize then pcall(PanelTemplates_TabResize, tab, 0) end
		tab:SetScript("OnClick", function() ConfigUI.SelectPage(i) end)
		f.tabs[i] = tab
	end
	f.Tabs = f.tabs
	if PanelTemplates_SetNumTabs then pcall(PanelTemplates_SetNumTabs, f, #f.tabs) end

	-- header: the selected preset and its state; where the character is
	f.hTitle = W.Text(page, "GameFontNormalLarge")
	f.hTitle:SetPoint("TOPLEFT", f.header, "TOPLEFT", 12, -6)
	f.hTitle:SetWidth(360)
	f.hTitle:SetJustifyH("LEFT")
	f.hSub = W.Text(page, "GameFontHighlightSmall")
	f.hSub:SetPoint("TOPLEFT", f.hTitle, "BOTTOMLEFT", 0, -3)
	f.hSub:SetWidth(360)
	f.hSub:SetJustifyH("LEFT")
	f.context = W.Text(page, "GameFontDisableSmall")
	f.context:SetPoint("TOPRIGHT", f.header, "TOPRIGHT", -12, -8)
	f.context:SetWidth(300)
	f.context:SetJustifyH("RIGHT")

	-- left: the presets of the class, in a panel
	f.listPanel = W.Panel(page)
	f.listPanel:SetPoint("TOPLEFT", page, "TOPLEFT", 10, BODY_TOP)
	f.listPanel:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 10, BODY_BOTTOM)
	f.listPanel:SetWidth(LEFT_W)
	f.list = CreateFrame("Frame", nil, f.listPanel)
	f.list:SetPoint("TOPLEFT", f.listPanel, "TOPLEFT", 5, -5)
	f.list:SetSize(LEFT_W - 10, LIST_ROWS * LIST_ROW_H)
	f.dropLine = f.list:CreateTexture(nil, "OVERLAY")
	f.dropLine:SetHeight(2)
	f.dropLine:SetColorTexture(1, 0.82, 0, 1)
	f.dropLine:Hide()
	f.list:SetScript("OnUpdate", function()
		if not ConfigUI.dragId then return end
		local target = RowUnderMouse()
		if target then
			f.dropLine:ClearAllPoints()
			f.dropLine:SetPoint("TOPLEFT", target, "TOPLEFT", 0, 1)
			f.dropLine:SetPoint("TOPRIGHT", target, "TOPRIGHT", 0, 1)
		end
	end)
	f.new = W.Button(f.listPanel, "New preset", LEFT_W - 10, 22)
	f.new:SetPoint("BOTTOMLEFT", f.listPanel, "BOTTOMLEFT", 5, 6)
	f.new:SetScript("OnClick", function()
		W.Prompt("Name of the new preset", "New preset", function(name) Select(ns.Presets.New(name).id) end)
	end)

	-- right: activation, then the consumables in a panel
	local x = 10 + LEFT_W + 12
	f.actLabel = W.Text(page, "GameFontNormal", "Activation")
	f.actLabel:SetPoint("TOPLEFT", page, "TOPLEFT", x, BODY_TOP - 4)
	f.activation = W.DropButton(page, 290, ActivationMenu)
	f.activation:SetPoint("LEFT", f.actLabel, "LEFT", 96, 0)
	f.actStatus = W.Text(page, "GameFontHighlightSmall")
	f.actStatus:SetPoint("LEFT", f.activation, "RIGHT", 10, 0)

	f.itemsTitle = W.Text(page, "GameFontNormal", "Consumables")
	f.raidLabel = W.Text(page, "GameFontNormal", "Raid buffs")
	f.raidLabel:SetPoint("TOPLEFT", f.actLabel, "BOTTOMLEFT", 0, -16)
	f.raid = W.DropButton(page, 370, RaidMenu)
	f.raid:SetPoint("LEFT", f.raidLabel, "LEFT", 96, 0)
	f.itemsTitle:SetPoint("TOPLEFT", f.raidLabel, "BOTTOMLEFT", 0, -18)
	f.add = W.Button(page, "Add consumable", 120)
	f.add:SetPoint("LEFT", f.itemsTitle, "LEFT", 96, 0)
	f.add:SetScript("OnClick", function(self) W.OpenMenu(self, PickerMenu) end)
	f.wowsims = W.Button(page, "From WoWSims", 104)
	f.wowsims:SetPoint("LEFT", f.add, "RIGHT", 4, 0)
	f.wowsims:SetScript("OnClick", function(self) W.OpenMenu(self, WowSimsMenu) end)
	f.itemBox = CreateFrame("EditBox", nil, page, "InputBoxTemplate")
	f.itemBox:SetSize(84, 20)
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
	f.itemAdd = W.Button(page, "Add", 44)
	f.itemAdd:SetPoint("LEFT", f.itemBox, "RIGHT", 4, 0)
	f.itemAdd:SetScript("OnClick", AddTyped)

	f.itemsPanel = W.Panel(page)
	f.itemsPanel:SetPoint("TOPLEFT", page, "TOPLEFT", x, BODY_TOP - 86)
	f.itemsPanel:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -12, BODY_BOTTOM)
	f.scroll = CreateFrame("ScrollFrame", nil, f.itemsPanel, "UIPanelScrollFrameTemplate")
	f.scroll:SetPoint("TOPLEFT", f.itemsPanel, "TOPLEFT", 6, -6)
	f.scroll:SetPoint("BOTTOMRIGHT", f.itemsPanel, "BOTTOMRIGHT", -28, 6)
	f.content = CreateFrame("Frame", nil, f.scroll)
	f.content:SetSize(WIDTH - x - 12 - 36, ITEM_ROW_H)
	f.scroll:SetScrollChild(f.content)
	-- dropping an item from the bags anywhere on the list adds it
	f.drop = CreateFrame("Button", nil, f.itemsPanel)
	f.drop:SetAllPoints(f.scroll)
	f.drop:SetFrameLevel(math.max(0, (tonumber(f.scroll:GetFrameLevel()) or 1) - 1))
	f.drop:SetScript("OnReceiveDrag", DropCursorItem)
	f.drop:SetScript("OnClick", DropCursorItem)
	f.empty = W.Text(f.content, "GameFontDisable", "No consumable yet: Add consumable, or start from WoWSims.")
	f.empty:SetPoint("TOPLEFT", 4, -6)
	f.none = W.Text(page, "GameFontDisable", "Create a preset with New preset.")
	f.none:SetPoint("CENTER", page, "CENTER", LEFT_W / 2, 0)

	-- footer: the selected preset's shopping
	f.footer = CreateFooter(page)
	f.shopTitle = W.Text(f.footer, "GameFontNormal", "Shopping")
	f.shopTitle:SetPoint("LEFT", f.footer, "LEFT", 10, 0)
	f.shop = W.Text(f.footer, "GameFontHighlightSmall")
	f.shop:SetPoint("LEFT", f.shopTitle, "RIGHT", 10, 0)
	f.bankSeen = W.Text(f.footer, "GameFontDisableSmall")
	f.bankSeen:SetPoint("LEFT", f.shop, "RIGHT", 10, 0)
	f.shopOpen = W.Button(f.footer, "Preparation checklist", 160, 20)
	f.shopOpen:SetPoint("RIGHT", f.footer, "RIGHT", -8, 0)
	f.shopOpen:SetScript("OnClick", function() ns.Prep.Show(ConfigUI.selected) end)

	ConfigUI.SelectPage(1)
	return f
end

function ConfigUI.SelectPage(i)
	local f = ConfigUI.frame
	ConfigUI.page = i
	for j, page in ipairs(f.pages) do page:SetShown(i == j) end
	for j, tab in ipairs(f.tabs) do
		if j == i then
			if PanelTemplates_SelectTab then pcall(PanelTemplates_SelectTab, tab) end
		elseif PanelTemplates_DeselectTab then pcall(PanelTemplates_DeselectTab, tab) end
	end
	ConfigUI.Refresh()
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

-- "Raid group · Raid instance", "Anywhere", "Manual only"
local function ActivationText(p)
	if not p.auto then return W.Color(ORANGE, "Manual only") end
	local text = ns.Context.DescribeCond(p.cond)
	if text == "anywhere" then return "Anywhere" end
	return (text:gsub(", ", " · "))
end

function ConfigUI.Refresh()
	local f = ConfigUI.frame
	if not f or not f:IsShown() then return end
	if ConfigUI.page == 2 then return ConfigUI.RefreshOptions() end
	if ConfigUI.page == 3 then return ConfigUI.RefreshLook() end
	local mine = ns.Presets.Mine()
	if not Selected() or Selected().class ~= (ns.ClassInfo()) then
		local active = ns.Presets.Active()
		ConfigUI.selected = active and active.id or (mine[1] and mine[1].id) or nil
	end
	local active, how = ns.Presets.Active()
	for i = 1, math.max(#mine, #ConfigUI.listButtons) do
		local b = ConfigUI.listButtons[i]
		local q = mine[i]
		if q and i <= LIST_ROWS then
			b = b or CreateListButton(f.list, i)
			ConfigUI.listButtons[i] = b
			b.presetId = q.id
			local isActive, forced = q == active, ns.char.forced == q.id
			b.name:SetText(q.auto and q.name or W.Color(GREY, q.name))
			local cond = q.auto and ns.Context.DescribeCond(q.cond) or "manual only"
			if isActive then cond = W.Color(forced and ORANGE or GREEN, forced and "forced" or "active") .. " - " .. cond end
			b.cond:SetText(cond)
			b.activeBar:SetShown(isActive)
			b.auto:SetChecked(q.auto)
			b.force:SetOn(forced)
			b.bg:SetColorTexture(1, 0.82, 0, q.id == ConfigUI.selected and 0.18 or 0.04)
			b:Show()
		elseif b then
			b:Hide()
		end
	end
	f.context:SetText("Here: " .. ns.Context.Describe() .. "\nActive: "
		.. (active and (active.name .. (how == "forced" and " (forced)" or "")) or "none"))

	local p = Selected()
	local hasPreset = p ~= nil
	for _, w in ipairs({ f.actLabel, f.activation, f.actStatus, f.raidLabel, f.raid, f.itemsTitle, f.add, f.wowsims, f.itemBox, f.itemAdd,
		f.itemsPanel, f.footer }) do
		w:SetShown(hasPreset)
	end
	f.none:SetShown(not hasPreset)
	if not p then
		f.hTitle:SetText("Presets - " .. (UnitClass("player") or ""))
		f.hSub:SetText(W.Color(GREY, "no preset yet"))
		return
	end

	f.hTitle:SetText(p.name)
	local state
	if p == active then state = how == "forced" and W.Color(ORANGE, "Active (forced)") or W.Color(GREEN, "Active")
	elseif not p.auto then state = W.Color(GREY, "Manual only: force it in the list to use it")
	else state = W.Color(GREY, "Not active here") end
	f.hSub:SetText(state)
	f.activation:SetText(ActivationText(p))
	f.raid:SetText(RaidText(p))
	if p.auto then
		f.actStatus:SetText(ns.Context.Matches(p.cond) and W.Color(GREEN, "matches here") or W.Color(GREY, "not here"))
	else
		f.actStatus:SetText("")
	end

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
	f.bankSeen:SetText(ns.char.bankSeen and "" or W.Color(ORANGE, "open your bank once to count it"))
end

-------------------------------------------------------------------------------
-- Options page (second tab): three sections in panels
-------------------------------------------------------------------------------
local function RolesMenu(owner, root)
	root:CreateRadio("My talents (" .. (function()
		local names = {}
		for _, r in ipairs(ns.Catalog.ROLES) do if ns.Catalog.SpecRoles()[r.key] then names[#names + 1] = r.label end end
		return table.concat(names, ", ")
	end)() .. ")", function() return ns.char.roles == nil end, function() ns.char.roles = nil; ConfigUI.RefreshOptions() end)
	root:CreateDivider()
	root:CreateTitle("Or these roles")
	for _, r in ipairs(ns.Catalog.ROLES) do
		root:CreateCheckbox(r.label, function() return ns.char.roles ~= nil and ns.char.roles[r.key] or false end, function()
			local set = {}
			for k, v in pairs(ns.Catalog.ActiveRoles()) do set[k] = v end
			set[r.key] = not set[r.key] or nil
			ns.char.roles = set
			ConfigUI.RefreshOptions()
		end)
	end
end

local function PlacementMenu(_, root)
	local s = ns.settings
	for _, e in ipairs({ { "sheet", "Beside the character sheet" }, { "float", "Floating (drag it to move it)" } }) do
		root:CreateRadio(e[2], function() return s.placement == e[1] end, function()
			s.placement = e[1]; ns.TrackerUI.Place(); ns.TrackerUI.Refresh(); ConfigUI.RefreshOptions()
		end)
	end
end

-- Share of a buff's duration under which it is due again.
local SHARES = {
	{ 20, "1/20 of its duration (3 min of 1 h)" },
	{ 12, "1/12 of its duration (5 min of 1 h)" },
	{ 6, "1/6 of its duration (10 min of 1 h)" },
	{ 4, "1/4 of its duration (15 min of 1 h)" },
}
local SHARE_LABEL = { [20] = "1/20 of its duration", [12] = "1/12 of its duration", [6] = "1/6 of its duration",
	[4] = "1/4 of its duration" }

local MINIMUMS = { { 0, "no minimum" }, { 60, "1 min" }, { 120, "2 min" }, { 180, "3 min" }, { 300, "5 min" } }

local function WarnMenu(_, root)
	root:CreateTitle("Due again (orange, rebuff button) under")
	for _, m in ipairs(SHARES) do
		root:CreateRadio(m[2], function() return (ns.settings.refreshShare or 12) == m[1] end, function()
			ns.settings.refreshShare = m[1]; ns.TrackerUI.Refresh(); ns.Rebuff.Refresh(); ConfigUI.RefreshOptions()
		end)
	end
	root:CreateDivider()
	root:CreateTitle("and at least")
	for _, m in ipairs(MINIMUMS) do
		root:CreateRadio(m[2], function() return (ns.settings.refreshMin or 120) == m[1] end, function()
			ns.settings.refreshMin = m[1]; ns.TrackerUI.Refresh(); ns.Rebuff.Refresh(); ConfigUI.RefreshOptions()
		end)
	end
end

-- Label on the left, control 140 px further.
local function Row(parent, anchor, label, control, dy)
	local text = W.Text(parent, "GameFontHighlightSmall", label)
	text:SetPoint("TOPLEFT", anchor, "TOPLEFT", 12, dy)
	control:SetPoint("LEFT", text, "LEFT", 140, 0)
	return text
end

function ConfigUI.CreateOptionsPage(f)
	local page = CreateFrame("Frame", nil, f)
	page:SetAllPoints(f)
	page:Hide()
	local o = {}
	ConfigUI.options = o
	local colW = (WIDTH - 30) / 2

	o.title = W.Text(page, "GameFontNormalLarge", "Options")
	o.title:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -28)
	o.sub = W.Text(page, "GameFontHighlightSmall", "Shared by every preset of this character")
	o.sub:SetPoint("TOPLEFT", o.title, "BOTTOMLEFT", 0, -3)

	-- item picker
	o.pickerTitle = W.Heading(page, "Item picker")
	o.pickerTitle:SetPoint("TOPLEFT", page, "TOPLEFT", 12, BODY_TOP - 2)
	o.picker = W.Panel(page)
	o.picker:SetPoint("TOPLEFT", o.pickerTitle, "BOTTOMLEFT", -2, -8)
	o.picker:SetSize(colW, 104)
	o.pickerTitle.line:SetWidth(colW - 4)
	o.roles = W.DropButton(o.picker, 180, RolesMenu)
	Row(o.picker, o.picker, "Offer consumables for", o.roles, -14)
	o.showAll = W.Check(o.picker, "Show all consumables (every class, role, rank and level)", function(checked)
		ns.char.showAll = checked or nil
		ConfigUI.RefreshOptions()
	end)
	o.showAll:SetPoint("TOPLEFT", o.picker, "TOPLEFT", 8, -40)
	o.lower = W.Check(o.picker, "Show lower ranks", function(checked)
		ns.char.allLevels = checked or nil
		ConfigUI.RefreshOptions()
	end)
	o.lower:SetPoint("TOPLEFT", o.showAll, "BOTTOMLEFT", 0, -2)

	-- tracker
	o.trackerTitle = W.Heading(page, "Tracker")
	o.trackerTitle:SetPoint("TOPLEFT", o.picker, "BOTTOMLEFT", 2, -18)
	o.trackerTitle.line:SetWidth(colW - 4)
	o.tracker = W.Panel(page)
	o.tracker:SetPoint("TOPLEFT", o.trackerTitle, "BOTTOMLEFT", -2, -8)
	o.tracker:SetSize(colW, 104)
	o.placement = W.DropButton(o.tracker, 180, PlacementMenu)
	Row(o.tracker, o.tracker, "Placement", o.placement, -14)
	o.lock = W.Check(o.tracker, "Lock the floating tracker", function(checked)
		ns.settings.trackerLocked = checked
		ConfigUI.RefreshOptions()
	end)
	o.lock:SetPoint("TOPLEFT", o.tracker, "TOPLEFT", 8, -40)
	o.warn = W.DropButton(o.tracker, 190, WarnMenu)
	Row(o.tracker, o.tracker, "Refresh a buff under", o.warn, -76)

	-- rebuff button
	o.rebuffTitle = W.Heading(page, "Rebuff button")
	o.rebuffTitle:SetPoint("TOPLEFT", page, "TOPLEFT", 18 + colW, BODY_TOP - 2)
	o.rebuffTitle.line:SetWidth(colW - 4)
	o.rebuffPanel = W.Panel(page)
	o.rebuffPanel:SetPoint("TOPLEFT", o.rebuffTitle, "BOTTOMLEFT", -2, -8)
	o.rebuffPanel:SetSize(colW, 236)
	o.rebuff = W.Check(o.rebuffPanel, "Use the rebuff button", function(checked)
		ns.settings.rebuffShown = checked
		ns.Rebuff.Refresh()
		ConfigUI.RefreshOptions()
	end)
	o.rebuff:SetPoint("TOPLEFT", o.rebuffPanel, "TOPLEFT", 8, -10)
	o.rebuffPlace = W.DropButton(o.rebuffPanel, 180, function(_, root)
		for _, e in ipairs({ { "free", "Free (drag its header)" }, { "tracker", "Under the tracker (shown with it)" } }) do
			root:CreateRadio(e[2], function() return ns.settings.rebuffPlacement == e[1] end, function()
				ns.settings.rebuffPlacement = e[1]; ns.Rebuff.Place(); ns.Rebuff.Refresh(); ConfigUI.RefreshOptions()
			end)
		end
	end)
	Row(o.rebuffPanel, o.rebuffPanel, "Placement", o.rebuffPlace, -42)
	o.rebuffLock = W.Check(o.rebuffPanel, "Lock it", function(checked)
		ns.settings.rebuffLocked = checked
	end)
	o.rebuffLock:SetPoint("TOPLEFT", o.rebuffPanel, "TOPLEFT", 8, -64)
	o.rebuffReset = W.Button(o.rebuffPanel, "Reset position", 120, 22)
	o.rebuffReset:SetPoint("LEFT", o.rebuffLock, "LEFT", 160, 0)
	o.rebuffReset:SetScript("OnClick", function() ns.Rebuff.ResetPosition() end)
	o.binding = W.Text(o.rebuffPanel, "GameFontHighlightSmall")
	o.binding:SetPoint("TOPLEFT", o.rebuffLock, "BOTTOMLEFT", 4, -12)
	o.rebuffHelp = W.Text(o.rebuffPanel, "GameFontDisableSmall", "Shown out of combat when something is due. "
		.. "One press per consumable: first the instant buffs that would cancel a meal (scrolls, rums, chili...), "
		.. "then weapon stones (standing), then the food, then elixirs and flasks while eating. The cooldown on the "
		.. "icon tells when a press works again.")
	o.rebuffHelp:SetPoint("TOPLEFT", o.binding, "BOTTOMLEFT", 0, -10)
	o.rebuffHelp:SetWidth(colW - 24)
	o.rebuffHelp:SetJustifyH("LEFT")
	return page
end

function ConfigUI.RefreshOptions()
	local o = ConfigUI.options
	if not o then return end
	local names = {}
	local roles = ns.Catalog.ActiveRoles()
	for _, r in ipairs(ns.Catalog.ROLES) do if roles[r.key] then names[#names + 1] = r.label end end
	o.roles:SetText(ns.char.roles == nil and "My talents" or (#names > 0 and table.concat(names, ", ") or "nothing"))
	o.showAll:SetChecked(ns.char.showAll)
	o.lower:SetChecked(ns.char.allLevels)
	-- "Show all" includes the lower ranks: greyed, its own state kept
	o.lower:SetEnabled(not ns.char.showAll)
	if o.lower.label.SetTextColor then
		if ns.char.showAll then o.lower.label:SetTextColor(0.5, 0.5, 0.5) else o.lower.label:SetTextColor(1, 1, 1) end
	end
	local s = ns.settings
	o.placement:SetText(s.placement == "float" and "Floating" or "Beside the character sheet")
	o.lock:SetChecked(s.trackerLocked)
	o.lock:SetEnabled(s.placement == "float")
	local minimum = s.refreshMin or 120
	o.warn:SetText((SHARE_LABEL[s.refreshShare or 12] or ("1/" .. (s.refreshShare or 12)))
		.. (minimum > 0 and (", min " .. math.floor(minimum / 60) .. " min") or ""))
	o.rebuff:SetChecked(s.rebuffShown ~= false)
	o.rebuffPlace:SetText(s.rebuffPlacement == "tracker" and "Under the tracker" or "Free")
	o.rebuffLock:SetChecked(s.rebuffLocked)
	o.rebuffLock:SetEnabled(s.rebuffShown ~= false and s.rebuffPlacement ~= "tracker")
	o.rebuffReset:SetEnabled(s.rebuffPlacement ~= "tracker")
	local key = GetBindingKey and GetBindingKey("CLICK ShConsumsRebuffButton:LeftButton")
	o.binding:SetText("Key: " .. (key and W.Color("ffffff", key)
		or W.Color(GREY, "not bound (Key Bindings > AddOns > " .. ns.DISPLAY_NAME .. ")")))
end

-------------------------------------------------------------------------------
-- Appearance page (third tab): the tracker and the rebuff button
-------------------------------------------------------------------------------
local function LookChanged()
	ns.TrackerUI.Place()
	ns.TrackerUI.ApplyLook()
	ns.Rebuff.ApplyLook()
	if ns.RowClicks then ns.RowClicks.Update() end
	ConfigUI.RefreshLook()
end

local function ChoiceMenu(field, choices)
	return function(_, root)
		for _, c in ipairs(choices) do
			root:CreateRadio(c[2], function() return ns.Look()[field] == c[1] end,
				function() ns.Look()[field] = c[1]; LookChanged() end)
		end
	end
end

local LOOK_CHOICES = {
	scale = { { 0.8, "80%" }, { 0.9, "90%" }, { 1, "100%" }, { 1.1, "110%" }, { 1.25, "125%" } },
	width = { { 180, "Narrow (180)" }, { 214, "Normal (214)" }, { 250, "Wide (250)" }, { 300, "Wider (300)" } },
	side = { { "right", "Right of the character sheet" }, { "left", "Left of the character sheet" } },
	rebuffSize = { { 32, "Small (32)" }, { 40, "Normal (40)" }, { 48, "Large (48)" }, { 56, "Larger (56)" } },
	rebuffAnchor = { { "below", "Below the tracker" }, { "above", "Above the tracker" },
		{ "left", "Left of the tracker" }, { "right", "Right of the tracker" } },
}

local function ChoiceText(field)
	for _, c in ipairs(LOOK_CHOICES[field]) do if ns.Look()[field] == c[1] then return c[2] end end
	return tostring(ns.Look()[field])
end

local function LookCheck(parent, label, field)
	return W.Check(parent, label, function(checked) ns.Look()[field] = checked; LookChanged() end)
end

function ConfigUI.CreateLookPage(f)
	local page = CreateFrame("Frame", nil, f)
	page:SetAllPoints(f)
	page:Hide()
	local o = {}
	ConfigUI.look = o
	local colW = (WIDTH - 30) / 2

	o.title = W.Text(page, "GameFontNormalLarge", "Appearance")
	o.title:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -28)
	o.sub = W.Text(page, "GameFontHighlightSmall", "The tracker and the rebuff button")
	o.sub:SetPoint("TOPLEFT", o.title, "BOTTOMLEFT", 0, -3)

	-- tracker
	o.trackerTitle = W.Heading(page, "Tracker")
	o.trackerTitle:SetPoint("TOPLEFT", page, "TOPLEFT", 12, BODY_TOP - 2)
	o.trackerTitle.line:SetWidth(colW - 4)
	o.tracker = W.Panel(page)
	o.tracker:SetPoint("TOPLEFT", o.trackerTitle, "BOTTOMLEFT", -2, -8)
	o.tracker:SetSize(colW, 380)
	o.bg = W.Swatch(o.tracker, function() return ns.Look().bg end, function(c) ns.Look().bg = c; ns.TrackerUI.ApplyLook() end)
	Row(o.tracker, o.tracker, "Background", o.bg, -14)
	o.border = W.Swatch(o.tracker, function() return ns.Look().border end, function(c) ns.Look().border = c; ns.TrackerUI.ApplyLook() end)
	Row(o.tracker, o.tracker, "Border", o.border, -40)
	o.borderShown = LookCheck(o.tracker, "", "borderShown")
	o.borderShown:SetPoint("LEFT", o.border, "RIGHT", 10, 0)
	o.scale = W.DropButton(o.tracker, 160, ChoiceMenu("scale", LOOK_CHOICES.scale))
	Row(o.tracker, o.tracker, "Scale", o.scale, -66)
	o.width = W.DropButton(o.tracker, 160, ChoiceMenu("width", LOOK_CHOICES.width))
	Row(o.tracker, o.tracker, "Width", o.width, -92)
	o.side = W.DropButton(o.tracker, 160, ChoiceMenu("side", LOOK_CHOICES.side))
	Row(o.tracker, o.tracker, "Docked", o.side, -118)
	o.showTitle = LookCheck(o.tracker, "Show the title (preset name, settings button)", "showTitle")
	o.showTitle:SetPoint("TOPLEFT", o.tracker, "TOPLEFT", 8, -146)
	o.showRaid = LookCheck(o.tracker, "Show the raid buffs", "showRaid")
	o.showRaid:SetPoint("TOPLEFT", o.showTitle, "BOTTOMLEFT", 0, -2)
	o.onlyDue = LookCheck(o.tracker, "Only what needs a refresh (missing or fading)", "onlyDue")
	o.onlyDue:SetPoint("TOPLEFT", o.showRaid, "BOTTOMLEFT", 0, -2)
	o.hideInCombat = LookCheck(o.tracker, "Hide the floating tracker in combat", "hideInCombat")
	o.hideInCombat:SetPoint("TOPLEFT", o.onlyDue, "BOTTOMLEFT", 0, -2)
	o.compact = LookCheck(o.tracker, "Compact: icons and times only", "compact")
	o.compact:SetPoint("TOPLEFT", o.hideInCombat, "BOTTOMLEFT", 0, -2)
	o.shopCapital = LookCheck(o.tracker, "Shopping line in capital cities only", "shopCapitalOnly")
	o.shopCapital:SetPoint("TOPLEFT", o.compact, "BOTTOMLEFT", 0, -2)
	o.reset = W.Button(o.tracker, "Default look", 120, 22)
	o.reset:SetPoint("BOTTOMLEFT", o.tracker, "BOTTOMLEFT", 10, 10)
	o.reset:SetScript("OnClick", function()
		local look = ns.Look()
		for k, v in pairs(ns.LOOK_DEFAULTS) do
			if type(v) == "table" then look[k] = { v[1], v[2], v[3], v[4] } else look[k] = v end
		end
		LookChanged()
	end)

	-- rebuff button
	o.rebuffTitle = W.Heading(page, "Rebuff button")
	o.rebuffTitle:SetPoint("TOPLEFT", page, "TOPLEFT", 18 + colW, BODY_TOP - 2)
	o.rebuffTitle.line:SetWidth(colW - 4)
	o.rebuff = W.Panel(page)
	o.rebuff:SetPoint("TOPLEFT", o.rebuffTitle, "BOTTOMLEFT", -2, -8)
	o.rebuff:SetSize(colW, 160)
	o.size = W.DropButton(o.rebuff, 160, ChoiceMenu("rebuffSize", LOOK_CHOICES.rebuffSize))
	Row(o.rebuff, o.rebuff, "Size", o.size, -14)
	o.anchor = W.DropButton(o.rebuff, 160, ChoiceMenu("rebuffAnchor", LOOK_CHOICES.rebuffAnchor))
	Row(o.rebuff, o.rebuff, "With the tracker", o.anchor, -40)
	o.header = LookCheck(o.rebuff, "Show the header (drag, close)", "rebuffHeader")
	o.header:SetPoint("TOPLEFT", o.rebuff, "TOPLEFT", 8, -68)
	o.preview = LookCheck(o.rebuff, "Show the next one (small icon)", "rebuffPreview")
	o.preview:SetPoint("TOPLEFT", o.header, "BOTTOMLEFT", 0, -2)
	o.rebuffHelp = W.Text(o.rebuff, "GameFontDisableSmall",
		"\"With the tracker\" applies when its placement (Options tab) is under the tracker. Without the header, right-drag moves it.")
	o.rebuffHelp:SetPoint("TOPLEFT", o.preview, "BOTTOMLEFT", 4, -8)
	o.rebuffHelp:SetWidth(colW - 24)
	o.rebuffHelp:SetJustifyH("LEFT")
	return page
end

function ConfigUI.RefreshLook()
	local o = ConfigUI.look
	if not o then return end
	local look = ns.Look()
	o.bg:Refresh()
	o.border:Refresh()
	o.borderShown:SetChecked(look.borderShown)
	o.scale:SetText(ChoiceText("scale"))
	o.width:SetText(ChoiceText("width"))
	o.side:SetText(ChoiceText("side"))
	o.side:SetEnabled(ns.settings.placement == "sheet")
	o.showTitle:SetChecked(look.showTitle)
	o.showRaid:SetChecked(look.showRaid)
	o.onlyDue:SetChecked(look.onlyDue)
	o.hideInCombat:SetChecked(look.hideInCombat)
	o.hideInCombat:SetEnabled(ns.settings.placement == "float")
	o.compact:SetChecked(look.compact)
	o.shopCapital:SetChecked(look.shopCapitalOnly)
	o.size:SetText(ChoiceText("rebuffSize"))
	o.anchor:SetText(ChoiceText("rebuffAnchor"))
	o.anchor:SetEnabled(ns.settings.rebuffPlacement == "tracker")
	o.header:SetChecked(look.rebuffHeader)
	o.preview:SetChecked(look.rebuffPreview)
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
