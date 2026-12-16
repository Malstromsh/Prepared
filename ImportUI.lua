-- ShConsums - ImportUI
-- What a shared preset holds, before it is imported: its icon and name, who
-- sent it, its class, its activation and its consumables (count kept, hand,
-- disabled, not for this class), the unknown items left out; Import makes
-- it a new preset (Share.Import), Cancel or Escape leaves it.
local _, ns = ...
local L = ns.L -- the client's language (Locales.lua)
local W = ns.Widgets
local ConfigUI = ns.ConfigUI

local WIDTH, ROW, MAX_ROWS = 380, 22, 12
local GREY, ORANGE = "808080", "e08040"

local function ClassColored(class)
	local name = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class] or class
	local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
	return c and c.colorStr and ("|c" .. c.colorStr .. name .. "|r") or name
end

local function CreateRow(parent, i)
	local row = CreateFrame("Frame", nil, parent)
	row:SetSize(WIDTH - 56, ROW)
	row:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -(i - 1) * ROW)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(18, 18)
	row.icon:SetPoint("LEFT", row, "LEFT", 4, 0)
	row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	row.name = W.Text(row, "GameFontHighlight")
	row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
	row.count = W.Text(row, "GameFontHighlight")
	row.count:SetPoint("RIGHT", row, "RIGHT", -4, 0)
	row.note = W.Text(row, "GameFontDisableSmall")
	row.note:SetPoint("RIGHT", row.count, "LEFT", -8, 0)
	row.name:SetPoint("RIGHT", row.note, "LEFT", -6, 0)
	row.name:SetJustifyH("LEFT")
	if row.name.SetWordWrap then row.name:SetWordWrap(false) end
	return row
end

function ConfigUI.CreateImportWindow()
	local f = CreateFrame("Frame", "ShConsumsImport", UIParent, "BackdropTemplate")
	f:SetSize(WIDTH, 200)
	f:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
	f:SetFrameStrata("DIALOG")
	f:SetToplevel(true)
	f:SetClampedToScreen(true)
	if f.SetBackdrop then
		f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
		f:SetBackdropColor(0.05, 0.05, 0.05, 0.95)
		f:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
	end
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	table.insert(UISpecialFrames, "ShConsumsImport")
	f:Hide()
	ns.Skin.Track("frame", f)

	f.title = W.Text(f, "GameFontNormal", L["Import a preset"])
	f.title:SetPoint("TOPLEFT", 12, -10)
	f.close = ns.Skin.Track("close", CreateFrame("Button", nil, f, "UIPanelCloseButton"))
	f.close:SetSize(22, 22)
	f.close:SetPoint("TOPRIGHT", -2, -2)

	-- the preset: icon, name, who sent it and for which class
	f.icon = f:CreateTexture(nil, "ARTWORK")
	f.icon:SetSize(36, 36)
	f.icon:SetPoint("TOPLEFT", 14, -34)
	f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	f.name = W.Text(f, "GameFontNormalLarge")
	f.name:SetPoint("TOPLEFT", f.icon, "TOPRIGHT", 10, -2)
	f.name:SetPoint("RIGHT", f, "RIGHT", -14, 0)
	f.name:SetJustifyH("LEFT")
	f.from = W.Text(f, "GameFontHighlightSmall")
	f.from:SetPoint("TOPLEFT", f.name, "BOTTOMLEFT", 0, -4)
	f.warn = W.Text(f, "GameFontHighlightSmall")
	f.warn:SetPoint("TOPLEFT", f.icon, "BOTTOMLEFT", 0, -8)
	f.warn:SetPoint("RIGHT", f, "RIGHT", -14, 0)
	f.warn:SetJustifyH("LEFT")

	-- its activation
	f.actHead = W.Heading(f, L["Activation"])
	f.actHead.line:SetWidth(WIDTH - 28)
	f.activation = W.Text(f, "GameFontHighlight")
	f.activation:SetPoint("TOPLEFT", f.actHead, "BOTTOMLEFT", 2, -10)
	f.activation:SetPoint("RIGHT", f, "RIGHT", -14, 0)
	f.activation:SetJustifyH("LEFT")

	-- its consumables
	f.itemsHead = W.Heading(f, L["Consumables"])
	f.itemsHead:SetPoint("TOPLEFT", f.activation, "BOTTOMLEFT", -2, -16)
	f.itemsHead.line:SetWidth(WIDTH - 28)
	f.scroll = ns.Skin.Track("scroll", CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate"))
	f.scroll:SetPoint("TOPLEFT", f.itemsHead, "BOTTOMLEFT", 0, -8)
	f.scroll:SetWidth(WIDTH - 54)
	W.SmoothScroll(f.scroll, ROW * 2)
	W.ScrollTrack(f.scroll)
	f.content = CreateFrame("Frame", nil, f.scroll)
	f.content:SetSize(WIDTH - 56, ROW)
	f.scroll:SetScrollChild(f.content)
	f.rows = {}
	f.unknown = W.Text(f, "GameFontDisableSmall")
	f.unknown:SetPoint("TOPLEFT", f.scroll, "BOTTOMLEFT", 2, -6)

	f.import = W.Button(f, L["Import"], 120, 24)
	f.import:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -4, 12)
	f.cancel = W.Button(f, CANCEL or "Cancel", 120, 24)
	f.cancel:SetPoint("BOTTOMLEFT", f, "BOTTOM", 4, 12)
	f.cancel:SetScript("OnClick", function() f:Hide() end)
	ConfigUI.importFrame = f
	return f
end

-- Shows what data (Share.Decode) holds; from: who sent it, if a link did.
function ConfigUI.ShowImport(data, from)
	local f = ConfigUI.importFrame or ConfigUI.CreateImportWindow()
	f.data = data
	f.icon:SetTexture(data.icon or (data.items[1] and ns.Catalog.Icon(data.items[1].id)) or ns.ICON)
	f.name:SetText(data.name)
	local parts = {}
	if from then parts[#parts + 1] = L["from %s"]:format(Ambiguate and Ambiguate(from, "short") or from) end
	if data.class then parts[#parts + 1] = L["for %s"]:format(ClassColored(data.class)) end
	f.from:SetText(table.concat(parts, ", "))
	local other = data.class and data.class ~= (ns.ClassInfo())
	f.warn:SetText(other and W.Color(ORANGE, L["Made for another class: what yours cannot use stays in the list, left out of the tracker."]) or "")
	f.actHead:ClearAllPoints()
	f.actHead:SetPoint("TOPLEFT", other and f.warn or f.icon, "BOTTOMLEFT", 0, other and -12 or -14)

	local cond = ns.Context.DescribeCond(data.cond)
	f.activation:SetText((data.auto and L["Automatic, "] or W.Color(GREY, L["Not automatic (forced by hand), "])) .. cond
		.. (data.fromWowSims and W.Color(GREY, L[" (to set after the import)"]) or ""))

	f.itemsHead:SetText(L["Consumables (%d)"]:format(#data.items))
	for i, e in ipairs(data.items) do
		local row = f.rows[i] or CreateRow(f.content, i)
		f.rows[i] = row
		row.icon:SetTexture(ns.Catalog.Icon(e.id))
		row.name:SetText(ns.Catalog.Name(e.id))
		local c = ns.Catalog.Get(e.id)
		local fixed = e.want == nil and c and ns.Presets.FIXED_WANT[c.k]
		row.count:SetText(e.want and e.want > 0 and ("x" .. e.want) or (fixed and ("x" .. fixed))
			or (e.want == nil and W.Color(GREY, L["a stack"]) or ""))
		local notes = {}
		if e.slot == "mh" then notes[#notes + 1] = L["main hand"] elseif e.slot == "oh" then notes[#notes + 1] = L["off hand"]
		elseif e.slot == "auto" then notes[#notes + 1] = L["Auto"] end
		if e.off then notes[#notes + 1] = L["disabled"] end
		if e.light then notes[#notes + 1] = W.Color(ns.Presets.LIGHT_COLOR, L["Light"]) end
		if e.manual then notes[#notes + 1] = L["Never by the button"] end
		if not ns.Presets.ForMyClass(e.id) then notes[#notes + 1] = W.Color(ORANGE, L["not for your class"]) end
		row.note:SetText(table.concat(notes, ", "))
		row:SetAlpha(e.off and 0.5 or 1)
		row:Show()
	end
	for i = #data.items + 1, #f.rows do f.rows[i]:Hide() end
	local shown = math.max(1, math.min(#data.items, MAX_ROWS))
	f.content:SetHeight(math.max(1, #data.items) * ROW)
	f.scroll:SetHeight(shown * ROW)
	local n = #data.unknown
	f.unknown:SetText(n > 0 and L["%d unknown item(s) left out"]:format(n) or "")

	f.import:SetScript("OnClick", function()
		f:Hide()
		local p = ns.Share.Import(data)
		ConfigUI.Show()
		ConfigUI.SelectPage(1)
		ConfigUI.selected = p.id
		ConfigUI.Refresh()
		ns.Print(L["preset %s imported: %d consumables."], p.name, #p.items)
	end)
	-- the window's height: everything above the list, the list, the buttons
	local top = 34 + 36 + (other and 30 or 0) + 14 + 18 + 22 + 16 + 18 + 8
	f:SetHeight(top + shown * ROW + (n > 0 and 22 or 8) + 48)
	f:Show()
	f:Raise()
end

-------------------------------------------------------------------------------
-- Where to paste: a preset of this addon (one line) or a WoWSims JSON
-- export (many lines), hence a box of several lines.
-------------------------------------------------------------------------------
function ConfigUI.CreatePasteWindow()
	local f = CreateFrame("Frame", "ShConsumsPaste", UIParent, "BackdropTemplate")
	f:SetSize(WIDTH, 230)
	f:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
	f:SetFrameStrata("DIALOG")
	f:SetToplevel(true)
	f:SetClampedToScreen(true)
	if f.SetBackdrop then
		f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
		f:SetBackdropColor(0.05, 0.05, 0.05, 0.95)
		f:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
	end
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	table.insert(UISpecialFrames, "ShConsumsPaste")
	f:Hide()
	ns.Skin.Track("frame", f)
	f.title = W.Text(f, "GameFontNormal", L["Import a preset"])
	f.title:SetPoint("TOPLEFT", 12, -10)
	f.close = ns.Skin.Track("close", CreateFrame("Button", nil, f, "UIPanelCloseButton"))
	f.close:SetSize(22, 22)
	f.close:SetPoint("TOPRIGHT", -2, -2)
	f.hint = W.Text(f, "GameFontHighlightSmall",
		L["Paste a preset shared from %s (SHC1...), or a WoWSims export: Export, JSON, with Consumables."]:format(ns.DISPLAY_NAME))
	f.hint:SetPoint("TOPLEFT", 12, -30)
	f.hint:SetPoint("RIGHT", f, "RIGHT", -12, 0)
	f.hint:SetJustifyH("LEFT")
	local panel = W.Panel(f)
	panel:SetPoint("TOPLEFT", 10, -62)
	panel:SetPoint("BOTTOMRIGHT", -10, 44)
	f.scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
	f.scroll:SetPoint("TOPLEFT", 6, -6)
	f.scroll:SetPoint("BOTTOMRIGHT", -26, 6)
	W.ScrollTrack(f.scroll)
	f.box = CreateFrame("EditBox", nil, f.scroll)
	f.box:SetMultiLine(true)
	f.box:SetAutoFocus(false)
	f.box:SetFontObject(ChatFontNormal or GameFontHighlightSmall)
	f.box:SetWidth(WIDTH - 60)
	f.box:SetHeight(120)
	f.box:SetScript("OnEscapePressed", function() f:Hide() end)
	f.scroll:SetScrollChild(f.box)
	-- a click anywhere in the panel, the scroll frame or the window types in
	-- the box (the box itself is only as tall as its text)
	local function focus() f.box:SetFocus() end
	panel:EnableMouse(true)
	panel:SetScript("OnMouseDown", focus)
	f.scroll:EnableMouse(true)
	f.scroll:SetScript("OnMouseDown", focus)
	f:SetScript("OnMouseDown", focus)
	f.scroll:SetScript("OnSizeChanged", function(self, _, h) f.box:SetHeight(math.max(h or 0, 20)) end)
	f.ok = W.Button(f, L["Next"], 120, 24)
	f.ok:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -4, 12)
	f.cancel = W.Button(f, CANCEL or "Cancel", 120, 24)
	f.cancel:SetPoint("BOTTOMLEFT", f, "BOTTOM", 4, 12)
	f.cancel:SetScript("OnClick", function() f:Hide() end)
	f.ok:SetScript("OnClick", function()
		local text = f.box:GetText()
		if not (text and text:match("%S")) then return end
		f:Hide()
		if f.onAccept then f.onAccept(text) end
	end)
	ConfigUI.pasteFrame = f
	return f
end

function ConfigUI.ShowPaste(onAccept)
	local f = ConfigUI.pasteFrame or ConfigUI.CreatePasteWindow()
	f.onAccept = onAccept
	f.box:SetText("")
	f:Show()
	f:Raise()
	f.box:SetFocus()
end
