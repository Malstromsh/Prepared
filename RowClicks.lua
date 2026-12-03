-- ShConsums - RowClicks
-- Clicking a line of the tracker uses its consumable (out of combat). Using
-- an item takes a secure action button, and a secure button inside the
-- tracker would make the character sheet it is docked to protected in
-- combat. So the clickable buttons live in a separate frame laid over the
-- tracker's lines (placed, not anchored), hidden in combat by the game.
local _, ns = ...

local RowClicks = { name = "RowClicks", buttons = {} }
ns.RowClicks = RowClicks

local function Row(button) return ns.TrackerUI.rows[button.index] end

local function PreClick(self)
	if ns.InCombat() then return end
	local row = Row(self)
	local d = row and row:IsVisible() and row.data
	-- a raid buff line: right-click removes a blessing the preset never wants
	local removable = d and d.raid and d.state == "remove" and d.spellID
	local spell = removable and (ns.Public(C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(d.spellID)
		or (GetSpellInfo and GetSpellInfo(d.spellID))) or d.label)
	self:SetAttribute("type2", spell and "cancelaura" or nil)
	self:SetAttribute("unit2", spell and "player" or nil)
	self:SetAttribute("spell2", spell or nil)
	local usable = d and not d.raid and d.bags > 0
	self:SetAttribute("type1", usable and "macro" or nil)
	self:SetAttribute("macrotext1", usable and ns.Rebuff.Macro(d) or nil)
	if usable then ns.Rebuff.lastId, ns.Rebuff.lastAt = d.id, GetTime() end
end

local function CreateButton(i)
	local b = CreateFrame("Button", "ShConsumsRowClick" .. i, RowClicks.frame, "SecureActionButtonTemplate")
	b.index = i
	b:RegisterForClicks("AnyUp", "AnyDown")
	b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	b:SetScript("PreClick", PreClick)
	b:SetScript("PostClick", function() C_Timer.After(0.5, function() ns.Rebuff.Refresh() end) end)
	-- the line's tooltip, plus what a click does
	b:SetScript("OnEnter", function(self)
		local row = Row(self)
		local onEnter = row and row:GetScript("OnEnter")
		if onEnter then onEnter(row) end
		local d = row and row.data
		if d and d.raid then
			if d.state == "remove" then GameTooltip:AddLine("Right-click: remove it", 1, 0.25, 0.25); GameTooltip:Show() end
		elseif d and d.bags > 0 then
			GameTooltip:AddLine("Click: use it", 0.4, 0.87, 0.4)
			GameTooltip:Show()
		end
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	RowClicks.buttons[i] = b
	return b
end

function RowClicks.Create()
	local ok, f = pcall(CreateFrame, "Frame", "ShConsumsRowClicks", UIParent, "SecureHandlerStateTemplate")
	if not ok then f = CreateFrame("Frame", "ShConsumsRowClicks", UIParent) end
	RowClicks.frame = f
	f:SetAllPoints(UIParent)
	f:SetFrameStrata("HIGH")
	f:EnableMouse(false) -- only its buttons take the mouse
	f:SetAttribute("_onstate-combat", [[ if newstate == "1" then self:Hide() end ]])
	if RegisterStateDriver then RegisterStateDriver(f, "combat", "[combat] 1; 0") end
end

-- Lays one button over each shown line of the tracker, out of combat.
local lastLayout
function RowClicks.Update()
	local f = RowClicks.frame
	if not f or ns.InCombat() then return end
	local tracker = ns.TrackerUI.frame
	if not (tracker and tracker:IsVisible()) then
		f:Hide()
		lastLayout = nil
		return
	end
	local rects, parts = {}, {}
	for i, row in ipairs(ns.TrackerUI.rows) do
		if row:IsShown() and row.data then
			local left, top, width, height = ns.Rebuff.ScreenRect(row)
			if left then
				rects[#rects + 1] = { i, left, top, width, height }
				parts[#parts + 1] = string.format("%d:%.1f:%.1f:%.1f:%.1f", i, left, top, width, height)
			end
		end
	end
	local layout = table.concat(parts, ";")
	if layout == lastLayout and f:IsShown() then return end
	lastLayout = layout
	local used = {}
	for _, r in ipairs(rects) do
		local b = RowClicks.buttons[r[1]] or CreateButton(r[1])
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", r[2], r[3])
		b:SetSize(r[4], r[5])
		b:Show()
		used[r[1]] = true
	end
	for i, b in pairs(RowClicks.buttons) do if not used[i] then b:Hide() end end
	f:Show()
end

function RowClicks.OnLogin()
	RowClicks.Create()
	local tracker = ns.TrackerUI.frame
	if tracker then
		tracker:HookScript("OnShow", function() C_Timer.After(0, RowClicks.Update) end)
		tracker:HookScript("OnHide", RowClicks.Update)
	end
	ns.On("PLAYER_REGEN_ENABLED", function() C_Timer.After(0.1, RowClicks.Update) end)
	RowClicks.Update()
end
ns.RegisterModule(RowClicks)
