-- ShConsums - RowClicks
-- Clicking a line of the tracker uses its consumable (out of combat). Using
-- an item takes a secure action button, and a secure button inside the
-- tracker would make it protected in combat (no longer hidden nor moved
-- there). So the clickable buttons live in a separate frame laid over the
-- tracker's lines (placed, not anchored), hidden in combat by the game.
-- The item goes when the mouse is released on the line, never when it is
-- pressed, whatever the game's "on key down" option: a drag, or a press
-- released elsewhere, uses nothing.
local _, ns = ...
local L = ns.L -- the client's language (Locales.lua)
local W = ns.Widgets

local RowClicks = { name = "RowClicks", buttons = {} }
ns.RowClicks = RowClicks

local function Row(button) return ns.TrackerUI.rows[button.index] end

-- What a click on a line does without using the item: true when it is one of
-- these. Once per press, at its release.
function RowClicks.Plain(d, button, down)
	if not d or ns.InCombat() then return false end
	local left = not down and (button or "LeftButton") == "LeftButton"
	-- shift: the item's link, as everywhere (the chat, the auction house's
	-- search, Auctionator's), not used
	if not d.raid and IsModifiedClick and IsModifiedClick() then
		if not down then ns.ConfigUI.ModifiedItemClick(d.id) end
		return true
	end
	-- preparing at the auction house: a click searches the item there
	if d.prep and not d.cache and ns.Auction.IsOpen() then
		if not down then ns.CraftUI.SearchAndOpen(d.id) end
		return true
	end
	return false
end

local function PreClick(self, button, down)
	self.used = nil
	if ns.InCombat() then return end
	-- pressed: nothing to use yet (the safety of a client that would not know
	-- useOnKeyDown, see CreateButton). The end of a drag: nothing either.
	if down then self.dragged = nil end
	-- right-click: the tracker's menu (PostClick), nothing used nor searched
	if down or self.dragged or button == "RightButton" then
		self:SetAttribute("type1", nil)
		return
	end
	local row = Row(self)
	local d = row and row:IsVisible() and row.data
	if d and RowClicks.Plain(d, button, down) then
		self:SetAttribute("type1", nil)
		return
	end
	if d and d.c and d.c.k == "food" then ns.Tracker.ReadMeal() end -- a drink just begun
	local weapon = d and d.c and ns.Catalog.WEAPON_KINDS[d.c.k]
	if weapon then ns.Tracker.ReadGear() end
	local usable = d and not d.raid and not d.prep and d.bags > 0 and d.state ~= "unfit"
		and not (ns.Rebuff.MealWouldRemove() and ns.Rebuff.IsMeal(d)) -- the chili: eaten by hand
		and not ns.Rebuff.FoodBlocked(d) -- already eating or drinking: after it
		and not (weapon and ns.Rebuff.HandBusy(d)) -- being applied, or that hand just done
		and not ns.Stock.JujuBlocked(d.id) -- no Cache of Mau'ari: the game refuses it
	-- outside an instance, the first one asks (the rebuff button's question)
	if usable and (button or "LeftButton") == "LeftButton" then
		usable = ns.Rebuff.Allowed({ kind = "use", id = d.id }, ns.TrackerUI.LineKey(d.entry))
	end
	self:SetAttribute("type1", usable and "macro" or nil)
	self:SetAttribute("macrotext1", usable and ns.Rebuff.Macro(d) or nil)
	if usable then
		ns.Rebuff.lastId, ns.Rebuff.lastAt = d.id, GetTime()
		if (button or "LeftButton") == "LeftButton" then
			self.used = d
			ns.Rebuff.LockHand(d)
		end
	end
end

local function PostClick(self, button, down)
	if down then return end -- a press is two clicks: once
	if button == "RightButton" then
		if not self.dragged then ns.TrackerUI.RightClick(self) end
		return
	end
	if self.used then ns.Rebuff.LockMeal(self.used) end
	self.used = nil
	C_Timer.After(0.5, function() ns.Rebuff.Refresh() end)
end

RowClicks.PreClick, RowClicks.PostClick = PreClick, PostClick

-- A drag on a line moves the tracker, as one on its title. The buttons stay
-- meanwhile, unseen: hidden, the game may not tell the end of the drag.
local function DragStart(self)
	self.dragged = true
	local tracker = ns.TrackerUI.frame
	if ns.InCombat() or not tracker then return end
	GameTooltip:Hide()
	RowClicks.dragging = true
	tracker:GetScript("OnDragStart")(tracker)
	if not tracker.dragging then RowClicks.dragging = nil return end -- locked, or docked
	RowClicks.frame:SetAlpha(0)
end
-- Also when a fight hides them in the middle of it.
local function DragStop()
	if not RowClicks.dragging then return end
	RowClicks.dragging = nil
	RowClicks.frame:SetAlpha(1)
	local tracker = ns.TrackerUI.frame
	tracker:GetScript("OnDragStop")(tracker)
end
-- The tracker's drag ended without this button's drop (the button up unseen).
RowClicks.EndDrag = DragStop

-- What a click on a line would do, for its tooltip; nil: it has nothing to use.
-- { why: what keeps it from it, meal: by the meal or the chili, busy: its hand }
local function Use(d)
	if not d or d.raid or d.prep or d.out or d.others or d.bags <= 0 or d.state == "unfit" then return nil end
	local chili = ns.Rebuff.MealWouldRemove()
	if chili and ns.Rebuff.IsMeal(d) then
		return { why = L["Eating would remove %s: eat it yourself if you want the food buff."]:format(ns.Catalog.Name(chili)), meal = true }
	elseif ns.Rebuff.FoodBlocked(d) then return { why = ns.Rebuff.WaitText(), meal = true }
	elseif ns.Stock.JujuBlocked(d.id) then
		return { why = L["%s must be in the bags to use the Jujus."]:format(ns.Catalog.Name(ns.Catalog.MAUARI_CACHE)) }
	end
	return { busy = ns.Rebuff.HandBusy(d) }
end

local function CreateButton(i)
	local b = CreateFrame("Button", "ShConsumsRowClick" .. i, RowClicks.frame, "SecureActionButtonTemplate")
	b.index = i
	b:RegisterForClicks("AnyUp", "AnyDown")
	b:SetAttribute("useOnKeyDown", false) -- on release, whatever the game's option
	b:RegisterForDrag("LeftButton")
	b:SetScript("OnDragStart", DragStart)
	b:SetScript("OnDragStop", DragStop)
	b:SetScript("PreClick", PreClick)
	b:SetScript("PostClick", PostClick)
	-- the line's tooltip, plus what a click does
	b:SetScript("OnEnter", function(self)
		local row = Row(self)
		if not row then return end
		ns.TrackerUI.RowTooltip(row, Use(row.data))
		W.TipRefill(self)
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	RowClicks.buttons[i] = b
	return b
end

function RowClicks.Create()
	-- hidden in combat by the game: its parent's visibility driver
	local f = CreateFrame("Frame", "ShConsumsRowClicks", W.CombatHider("ShConsumsRowClicksHolder"))
	RowClicks.frame = f
	f:SetAllPoints(UIParent)
	f:SetFrameStrata("MEDIUM") -- then the tracker's layer (Update)
	f:EnableMouse(false) -- only its buttons take the mouse
	f:SetScript("OnHide", DragStop)
end

-- The tracker's layer, just above it: a window over the tracker is over its
-- buttons too. Checked every frame while the tracker shows (its layer
-- changes beside the auction house), out of combat.
function RowClicks.SyncLayer()
	local f, tracker = RowClicks.frame, ns.TrackerUI.frame
	if not (f and tracker) or ns.InCombat() then return end
	local strata, level = tracker:GetFrameStrata() or "MEDIUM", (tonumber(tracker:GetFrameLevel()) or 1) + 10
	if f:GetFrameStrata() ~= strata then f:SetFrameStrata(strata) end
	if f:GetFrameLevel() ~= level then f:SetFrameLevel(level) end
end

-- Lays one button over each shown line of the tracker (compact: its icon), out of combat (not
-- over "N out of stock" nor "N not in light mode": nothing to use).
local lastLayout
function RowClicks.Update()
	local f = RowClicks.frame
	if not f or ns.InCombat() or RowClicks.dragging then return end
	local tracker = ns.TrackerUI.frame
	-- unlocked, compact: the overlay that moves it takes the clicks
	-- click through: nothing does
	if not (tracker and tracker:IsVisible()) or tracker.mover:IsShown() or ns.Look().clickThrough then
		f:Hide()
		lastLayout = nil
		return
	end
	local compact = tracker.lookCompact or false
	local rects, parts = {}, { compact and "icons" or "lines" }
	for i, row in ipairs(ns.TrackerUI.rows) do
		if row:IsShown() and row.data and not (row.data.out or row.data.others) then
			local left, top, width, height = ns.Rebuff.ScreenRect(row)
			if left then
				rects[#rects + 1] = { i, left, top, width, height }
				parts[#parts + 1] = string.format("%d:%.1f:%.1f:%.1f:%.1f", i, left, top, width, height)
			end
		end
	end
	RowClicks.SyncLayer()
	local layout = table.concat(parts, ";")
	if layout == lastLayout and f:IsShown() then return end
	lastLayout = layout
	local used = {}
	for _, r in ipairs(rects) do
		local b = RowClicks.buttons[r[1]] or CreateButton(r[1])
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", r[2], r[3])
		b:SetSize(r[4], r[5])
		if b.compact ~= compact then
			b.compact = compact
			b:SetHighlightTexture(compact and "Interface\\Buttons\\ButtonHilight-Square" or "Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
		end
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
