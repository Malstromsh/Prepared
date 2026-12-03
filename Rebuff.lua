-- ShConsums - Rebuff
-- One button (and key binding) that uses the active preset's next missing
-- consumable, one per press, out of combat only. Order:
--   1. weapon stones, oils and poisons: applying one is a cast that would
--      interrupt eating, so they go first, standing;
--   2. the Well Fed food;
--   3. while eating: flasks, elixirs and the other buffs;
--   4. once fed: scrolls and the foods that stack with Well Fed (chili,
--      rums), which would cancel the meal.
-- A consumable is due when it is missing, has less than a share of its
-- duration left (Tracker.RefreshAt: 5 min of an hour by default), or
-- (weapons) another enchant is on the hand. Items not in the bags are
-- skipped. When the game asks to replace a weapon enchant, the next press
-- confirms it.
--
-- Addons may use items only from a click or a key press of the player, and
-- never in combat: the button is a secure action button whose macro is set
-- right before each press (PreClick). It sits in a small frame with a
-- header (drag to move, X to close), hidden in combat by a secure state
-- handler and out of combat when there is nothing to do. It can follow the
-- tracker on the character sheet instead of standing free.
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
	if c.k == "scroll" then return 4 end -- reading one interrupts eating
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
local SIZE, HEADER = 40, 14
local WAIT_ICON = "Interface\\Icons\\INV_Misc_PocketWatch_01"

local function ItemCooldown(id)
	local fn = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
	if not (fn and id) then return 0, 0 end
	local ok, start, duration = pcall(fn, id)
	start, duration = ok and ns.Public(start), ok and ns.Public(duration)
	return tonumber(start) or 0, tonumber(duration) or 0
end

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
	if Rebuff.frame then return Rebuff.frame end
	-- container: header + button. Hidden in combat by the game (secure
	-- snippet), shown or hidden by the addon out of combat only.
	local ok, f = pcall(CreateFrame, "Frame", "ShConsumsRebuff", UIParent, "SecureHandlerStateTemplate")
	if not ok then f = CreateFrame("Frame", "ShConsumsRebuff", UIParent) end
	Rebuff.frame = f
	f:SetSize(SIZE + 8, SIZE + HEADER + 6)
	f:SetFrameStrata("HIGH")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:SetAttribute("_onstate-combat", [[ if newstate == "1" then self:Hide() end ]])
	if RegisterStateDriver then RegisterStateDriver(f, "combat", "[combat] 1; 0") end

	-- header: drag to move, X to close
	local h = CreateFrame("Frame", nil, f, "BackdropTemplate")
	f.header = h
	h:SetPoint("TOPLEFT")
	h:SetPoint("TOPRIGHT")
	h:SetHeight(HEADER)
	if h.SetBackdrop then
		h:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
		h:SetBackdropColor(0, 0, 0, 0.6)
	end
	h.text = W.Text(h, "GameFontNormalSmall", "Buffs")
	h.text:SetPoint("LEFT", 3, 0)
	if h.text.SetFont then
		local font, _, flags = h.text:GetFont()
		if font then h.text:SetFont(font, 9, flags) end
	end
	h.close = CreateFrame("Button", nil, h)
	h.close:SetSize(HEADER, HEADER)
	h.close:SetPoint("RIGHT", 0, 0)
	h.close:SetNormalTexture("Interface\\Buttons\\UI-StopButton")
	h.close:SetHighlightTexture("Interface\\Buttons\\UI-StopButton", "ADD")
	h.close:SetScript("OnClick", function()
		ns.settings.rebuffShown = false
		Rebuff.UpdateVisibility()
		ns.Print("rebuff button hidden: /cons button or the Options tab brings it back")
	end)
	h:EnableMouse(true)
	h:RegisterForDrag("LeftButton")
	h:SetScript("OnDragStart", function()
		if ns.InCombat() or ns.settings.rebuffLocked or ns.settings.rebuffPlacement == "sheet" then return end
		f:StartMoving()
	end)
	h:SetScript("OnDragStop", function()
		f:StopMovingOrSizing()
		local point, _, rel, x, y = f:GetPoint(1)
		ns.settings.rebuffPos = { point, rel, x, y }
	end)
	h:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Rebuff")
		GameTooltip:AddLine(ns.settings.rebuffPlacement == "sheet" and "Follows the character sheet (Options tab)"
			or "Drag to move. X hides it (Options tab or /cons button to bring it back).", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	h:SetScript("OnLeave", function() GameTooltip:Hide() end)

	local b = CreateFrame("Button", "ShConsumsRebuffButton", f, "SecureActionButtonTemplate")
	Rebuff.button = b
	b:SetSize(SIZE, SIZE)
	b:SetPoint("TOP", h, "BOTTOM", 0, -2)
	b:RegisterForClicks("AnyUp", "AnyDown")
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetAllPoints()
	b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	local okCd, cd = pcall(CreateFrame, "Cooldown", nil, b, "CooldownFrameTemplate")
	if okCd and cd then
		cd:SetAllPoints()
		b.cooldown = cd
	end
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
			local start, duration = ItemCooldown(action.id)
			if start > 0 and duration > 1.5 then
				GameTooltip:AddLine(string.format("Cooldown: %ds", math.ceil(start + duration - GetTime())), 1, 0.6, 0.2)
			end
		elseif why == "waiting for food" then
			GameTooltip:SetText("Waiting for the food buff")
			GameTooltip:AddLine("Scrolls, rums and chili come after the meal.", 1, 1, 1, true)
		end
		GameTooltip:AddLine("Click or key binding: use the next consumable.", 0.6, 0.6, 0.6, true)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)

	Rebuff.Place()
	return f
end

-- Free: where the player dragged it. Sheet: under the tracker beside the
-- character sheet, placed (not anchored: anchoring a protected frame to the
-- character sheet would make the sheet protected in combat) each time the
-- sheet opens.
function Rebuff.Place()
	local f = Rebuff.frame
	if not f or ns.InCombat() then return end
	f:ClearAllPoints()
	local tracker = ns.TrackerUI and ns.TrackerUI.frame
	if ns.settings.rebuffPlacement == "sheet" and tracker and CharacterFrame and CharacterFrame:IsShown() then
		local left, bottom = tonumber(tracker:GetLeft()), tonumber(tracker:GetBottom())
		if left and bottom then
			f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, bottom - 4)
			return
		end
	end
	local pos = ns.settings.rebuffPos
	if pos then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else f:SetPoint("CENTER", UIParent, "CENTER", 0, 120) end
end

function Rebuff.ResetPosition()
	ns.settings.rebuffPos = nil
	Rebuff.Place()
end

-- Shown out of combat when enabled, when there is something to press (or
-- a meal to wait for) and, docked, while the character sheet is open.
function Rebuff.UpdateVisibility()
	local f = Rebuff.frame
	if not f or ns.InCombat() then return end
	local action, why = Rebuff.Next()
	local show = ns.settings.rebuffShown ~= false and (action ~= nil or why == "waiting for food")
	if show and ns.settings.rebuffPlacement == "sheet" then show = CharacterFrame and CharacterFrame:IsShown() or false end
	f:SetShown(show and true or false)
end

function Rebuff.Refresh()
	local b = Rebuff.button
	if not b or ns.InCombat() then return end
	Rebuff.UpdateVisibility()
	local action, why = Rebuff.Next()
	local id
	if action then
		id = action.id or Rebuff.lastId
		b.icon:SetTexture(ns.Catalog.Icon(id or 0))
		if b.icon.SetDesaturated then b.icon:SetDesaturated(false) end
		b.count:SetText(action.row and action.row.bags or "")
		b.label:SetText(action.kind == "confirm" and W.Color("ff9933", "confirm") or "")
	elseif why == "waiting for food" then
		b.icon:SetTexture(WAIT_ICON)
		if b.icon.SetDesaturated then b.icon:SetDesaturated(true) end
		b.count:SetText("")
		b.label:SetText(W.Color("999999", "eating"))
	end
	-- the item's cooldown (elixirs share one): pressing does nothing until it ends
	if b.cooldown then
		local start, duration = ItemCooldown(id)
		if start > 0 and duration > 1.5 then b.cooldown:SetCooldown(start, duration)
		elseif b.cooldown.Clear then b.cooldown:Clear() end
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
	ns.On("PLAYER_REGEN_ENABLED", refresh)
	ns.On("BAG_UPDATE_COOLDOWN", refresh)
	ns.On("PLAYER_STARTED_MOVING", StopEating)
	if CharacterFrame and CharacterFrame.HookScript then
		-- docked: follow the sheet (placed once the tracker is laid out)
		CharacterFrame:HookScript("OnShow", function() C_Timer.After(0.05, function() Rebuff.Place(); Rebuff.Refresh() end) end)
		CharacterFrame:HookScript("OnHide", function() Rebuff.UpdateVisibility() end)
	end
	if hooksecurefunc and StaticPopup_Show then
		hooksecurefunc("StaticPopup_Show", function() refresh() end)
	end
end
ns.RegisterModule(Rebuff)
