-- ShConsums - Rebuff
-- One button (and key binding) that uses the active preset's next missing
-- consumable, one per press, out of combat only. Order:
--   1. weapon stones, oils and poisons: applying one is a cast that would
--      interrupt eating, so they go first, standing;
--   2. the Well Fed food;
--   3. while eating: flasks, elixirs, scrolls and the other buffs;
--   4. once fed: the foods that stack with Well Fed (chili, rums), which
--      eaten earlier would cancel the meal.
-- A consumable is due when it is missing, ends within the warning time, or
-- (weapons) another enchant is on the hand. Items not in the bags are
-- skipped. When the game asks to replace a weapon enchant, the next press
-- confirms it.
--
-- Addons may use items only from a click or a key press of the player, and
-- never in combat: the button is a secure action button whose macro is set
-- right before each press (PreClick), and it hides in combat.
local _, ns = ...
local W = ns.Widgets

local Rebuff = { name = "Rebuff", eatingUntil = 0 }
ns.Rebuff = Rebuff

local EAT_TIME = 30 -- seconds a meal lasts at most
local SLOT_ID = { mh = 16, oh = 17 }
local DUE = { missing = true, low = true, other = true }

local function Phase(row)
	local c = row.c
	if ns.Catalog.WEAPON_KINDS[c.k] then return 1 end
	if c.k == "food" then return ns.Catalog.Stacks(row.id) and 4 or 2 end
	return 3
end

-- The game's "replace the enchant?" dialog, when shown: its index.
function Rebuff.ReplacePopup()
	for i = 1, (STATICPOPUP_NUMDIALOGS or 4) do
		local popup = _G["StaticPopup" .. i]
		local which = popup and popup:IsShown() and popup.which
		if type(which) == "string" and which:find("REPLACE") and which:find("ENCHANT") and not which:find("TRADE") then
			return i
		end
	end
end

function Rebuff.Eating()
	return GetTime() < Rebuff.eatingUntil
end

-- Next action: { kind = "use", row = row, macro = ... }, { kind = "confirm",
-- macro = ... } or nil when nothing is due; second value: why nothing
-- ("combat", "no preset", "done", "missing in bags", "waiting for food").
function Rebuff.Next()
	if ns.InCombat() then return nil, "combat" end
	local popup = Rebuff.ReplacePopup()
	if popup then
		return { kind = "confirm", macro = "/click StaticPopup" .. popup .. "Button1", id = Rebuff.lastId }
	end
	local p = ns.Presets.Active()
	if not p then return nil, "no preset" end
	local rows = ns.Tracker.Rows(p)
	local foodPlanned, foodUp = false, true
	for _, row in ipairs(rows) do
		if row.c and row.c.k == "food" and not ns.Catalog.Stacks(row.id) then
			foodPlanned = true
			if DUE[row.state] then foodUp = false end
		end
	end
	local eating = Rebuff.Eating()
	local best, bestPhase, missingInBags, waiting = nil, 99, false, false
	for _, row in ipairs(rows) do
		if row.c and DUE[row.state] then
			local phase = Phase(row)
			if row.bags <= 0 then
				missingInBags = true
			elseif phase == 2 and eating then
				-- already eating: let the meal end
			elseif phase == 4 and foodPlanned and not foodUp then
				waiting = true -- eaten now it would cancel the Well Fed meal
			elseif phase < bestPhase then
				best, bestPhase = row, phase
			end
		end
	end
	if not best then
		if waiting then return nil, "waiting for food" end
		return nil, missingInBags and "missing in bags" or "done"
	end
	local macro = "/use [@player] item:" .. best.id
	if bestPhase == 1 then macro = "/use item:" .. best.id .. "\n/use " .. SLOT_ID[best.entry.slot or "mh"] end
	return { kind = "use", row = best, macro = macro, id = best.id, phase = bestPhase }
end

-------------------------------------------------------------------------------
-- Button
-------------------------------------------------------------------------------
local SIZE = 40
local DONE_ICON = "Interface\\RaidFrame\\ReadyCheck-Ready"
local IDLE_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"

local function PreClick(self)
	if ns.InCombat() then return end
	local action = Rebuff.Next()
	self.action = action
	self:SetAttribute("type1", action and "macro" or nil)
	self:SetAttribute("macrotext1", action and action.macro or nil)
end

local function PostClick(self)
	local action = self.action
	if action and action.kind == "use" then
		Rebuff.lastId = action.id
		if action.phase == 2 then Rebuff.eatingUntil = GetTime() + EAT_TIME end
	end
	C_Timer.After(0.5, Rebuff.Refresh)
end

function Rebuff.Create()
	if Rebuff.button then return Rebuff.button end
	local b = CreateFrame("Button", "ShConsumsRebuffButton", UIParent, "SecureActionButtonTemplate")
	Rebuff.button = b
	b:SetSize(SIZE, SIZE)
	b:SetFrameStrata("HIGH")
	b:SetClampedToScreen(true)
	b:RegisterForClicks("AnyUp", "AnyDown")
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetAllPoints()
	b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	b:SetPushedTexture("Interface\\Buttons\\UI-Quickslot-Depress")
	b.count = W.Text(b, "NumberFontNormal")
	b.count:SetPoint("BOTTOMRIGHT", -2, 2)
	b.label = W.Text(b, "GameFontNormalSmall")
	b.label:SetPoint("TOP", b, "BOTTOM", 0, -2)
	b:SetScript("PreClick", PreClick)
	b:SetScript("PostClick", PostClick)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		local action, why = Rebuff.Next()
		if action and action.kind == "confirm" then
			GameTooltip:SetText("Confirm the weapon enchant")
			GameTooltip:AddLine("Click to accept the replacement.", 1, 1, 1, true)
		elseif action then
			GameTooltip:SetText("Next: " .. ns.Catalog.Name(action.id))
			local steps = { "weapon (stand still)", "food (sit and eat)", "buff (fine while eating)", "after the meal" }
			GameTooltip:AddLine(steps[action.phase], 0.7, 0.7, 0.7)
		else
			local texts = { done = "Everything is up", ["no preset"] = "No preset for here",
				["missing in bags"] = "What is missing is not in your bags", ["waiting for food"] = "Waiting for the food buff",
				combat = "Not in combat" }
			GameTooltip:SetText(texts[why] or "Nothing to do")
		end
		GameTooltip:AddLine("Click or key binding: use the next consumable. Right-drag (or /cons move) to move it.", 0.6, 0.6, 0.6, true)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)

	-- moving: right-drag (the left button uses the consumable)
	b:SetMovable(true)
	b:RegisterForDrag("RightButton")
	b:SetScript("OnDragStart", function(self)
		if not ns.settings.rebuffLocked and not ns.InCombat() then self:StartMoving() end
	end)
	b:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local point, _, rel, x, y = self:GetPoint(1)
		ns.settings.rebuffPos = { point, rel, x, y }
	end)
	Rebuff.Place()
	Rebuff.CreateMover()

	-- the game hides it in combat (no addon code can show or hide it then)
	if RegisterStateDriver then RegisterStateDriver(b, "visibility", "[combat] hide; show") end
	Rebuff.ApplyShown()
	return b
end

function Rebuff.Place()
	local b = Rebuff.button
	if not b or ns.InCombat() then return end
	b:ClearAllPoints()
	local pos = ns.settings.rebuffPos
	if pos then b:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else b:SetPoint("CENTER", UIParent, "CENTER", 0, 120) end
end

-- Move mode: a handle above every other frame (the button may sit under
-- action bars or unit frames that take the mouse), left-drag to move.
function Rebuff.CreateMover()
	local b = Rebuff.button
	local m = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
	Rebuff.mover = m
	m:SetFrameStrata("DIALOG")
	m:SetPoint("TOPLEFT", b, "TOPLEFT", -4, 4)
	m:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 4, -4)
	if m.SetBackdrop then
		m:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 })
		m:SetBackdropColor(0.2, 0.8, 0.2, 0.35)
		m:SetBackdropBorderColor(0.4, 1, 0.4, 1)
	end
	m.text = W.Text(m, "GameFontHighlightSmall", "drag me\nright-click: done")
	m.text:SetPoint("TOP", m, "BOTTOM", 0, -2)
	m:EnableMouse(true)
	m:RegisterForDrag("LeftButton")
	m:SetScript("OnDragStart", function() if not ns.InCombat() then b:StartMoving() end end)
	m:SetScript("OnDragStop", function()
		b:StopMovingOrSizing()
		local point, _, rel, x, y = b:GetPoint(1)
		ns.settings.rebuffPos = { point, rel, x, y }
	end)
	m:SetScript("OnMouseUp", function(_, button) if button == "RightButton" then Rebuff.SetMoving(false) end end)
	m:Hide()
end

function Rebuff.SetMoving(on)
	if not Rebuff.mover then return end
	if on and ns.InCombat() then return ns.Print("not in combat") end
	if on then
		if ns.settings.rebuffShown == false then
			ns.settings.rebuffShown = true
			Rebuff.ApplyShown()
		end
		Rebuff.mover:Show()
	else
		Rebuff.mover:Hide()
	end
	if ns.ConfigUI and ns.ConfigUI.RefreshOptions then ns.ConfigUI.RefreshOptions() end
end

function Rebuff.ResetPosition()
	ns.settings.rebuffPos = nil
	Rebuff.Place()
end

function Rebuff.ApplyShown()
	local b = Rebuff.button
	if not b or ns.InCombat() then return end
	if ns.settings.rebuffShown == false then
		if UnregisterStateDriver then UnregisterStateDriver(b, "visibility") end
		b:Hide()
	else
		if RegisterStateDriver then RegisterStateDriver(b, "visibility", "[combat] hide; show") end
		b:Show()
	end
end

function Rebuff.Refresh()
	local b = Rebuff.button
	if not b or ns.InCombat() then return end
	local action, why = Rebuff.Next()
	if action then
		b.icon:SetTexture(ns.Catalog.Icon(action.id or Rebuff.lastId or 0))
		if b.icon.SetDesaturated then b.icon:SetDesaturated(false) end
		b.count:SetText(action.row and action.row.bags or "")
		b.label:SetText(action.kind == "confirm" and W.Color("ff9933", "confirm") or "")
	else
		b.icon:SetTexture(why == "done" and DONE_ICON or IDLE_ICON)
		if b.icon.SetDesaturated then b.icon:SetDesaturated(why ~= "done") end
		b.count:SetText("")
		b.label:SetText(why == "waiting for food" and W.Color("999999", "eating") or "")
	end
end

-- Eating ends early when the player moves.
local function StopEating() Rebuff.eatingUntil = 0 end

function Rebuff.OnLogin()
	_G.BINDING_HEADER_SHCONSUMS = ns.DISPLAY_NAME
	_G["BINDING_NAME_CLICK ShConsumsRebuffButton:LeftButton"] = "Use the next consumable"
	Rebuff.Create()
	Rebuff.Refresh()
	local refresh = ns.Debounce(0.2, Rebuff.Refresh)
	ns.Tracker.Listen(refresh)
	ns.Presets.Listen(refresh)
	ns.Stock.Listen(refresh)
	ns.On("PLAYER_REGEN_ENABLED", function() Rebuff.ApplyShown(); refresh() end)
	ns.On("PLAYER_REGEN_DISABLED", function() Rebuff.SetMoving(false) end)
	ns.On("PLAYER_STARTED_MOVING", StopEating)
	if hooksecurefunc and StaticPopup_Show then
		hooksecurefunc("StaticPopup_Show", function() refresh() end)
	end
end
ns.RegisterModule(Rebuff)
