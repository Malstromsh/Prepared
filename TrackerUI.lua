-- ShConsums - TrackerUI
-- Compact list of the active preset's consumables: icon, name, time left.
-- Only those that leave a buff (what is only carried: the shopping list,
-- while preparing). A missing one stays in the list, greyed, with the count in the bags; those
-- with none left in the bags are one line at the bottom, "N out of stock"
-- (compact: one icon, their number on it).
-- Floating, anywhere on screen (beside the auction house while preparing there).
local _, ns = ...
local L = ns.L -- the client's language (Locales.lua)
local W = ns.Widgets

local TrackerUI = { name = "TrackerUI", rows = {}, noneLeft = {} }
ns.TrackerUI = TrackerUI

local ROW_HEIGHT, ICON = 20, 16
local PAD = 10 -- inner margin of the frame
local function Width()
	return math.max((ns.Look() and ns.Look().width) or 214, TrackerUI.minWidth or 0)
end
local function Inner() return Width() - 2 * PAD end -- width of the lines
local GOLD, GREY, ORANGE, RED, GREEN = "ffd100", "808080", "ff9933", "ff4040", "66dd66"
-- Preparing's own color (none of the counts' green, orange or red): a line
-- along the top, its tag under the title, its button's text
local PREP_ACCENT, PREP_RGB = "6fa8ff", { 0.44, 0.66, 1 }
-- the light mode's own color too: its label in the header, the line along
-- the top; the feather is its switch in normal mode.
local LIGHT_RGB, LIGHT_ICON = ns.Presets.LIGHT_RGB, ns.Presets.LIGHT_ICON
local TITLE_RIGHT = 40 -- room right of the title for its arrow and the cog
-- a consumable to use manually: a hand before its name, in the icon's corner
-- when compact
local HAND = "Interface\\CURSOR\\Point"
local HAND_ICON = "|T" .. HAND .. ":12:12:0:0|t "
-- the green tick of a complete line while preparing
local TICK_TEXT = "|TInterface\\RaidFrame\\ReadyCheck-Ready:10:10:0:0|t "
-- the purse of the Prepare button (the editor), at the start of the bottom line
local PREPARE_ICON = "|TInterface\\GossipFrame\\VendorGossipIcon:12:12:0:0|t "

local function CreateRow(parent, i)
	local row = CreateFrame("Button", nil, parent)
	-- in a fight, the buttons over the lines (RowClicks) hidden: its menu still
	row:SetScript("OnMouseUp", function(self, button) if button == "RightButton" then TrackerUI.RightClick(self) end end)
	row:SetSize(Inner(), ROW_HEIGHT)
	row:SetPoint("TOPLEFT", parent.content, "TOPLEFT", 0, -(i - 1) * ROW_HEIGHT)
	-- preparing: the line open in Craft or buy, in preparing's color (gold
	-- is the mouse over)
	row.open = row:CreateTexture(nil, "BACKGROUND")
	row.open:SetAllPoints(row)
	row.open:SetColorTexture(PREP_RGB[1], PREP_RGB[2], PREP_RGB[3], 0.22)
	row.open:Hide()
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	-- compact, over the icon and its sweep: the time left, and in the corners
	-- the hand of a weapon enchant, the mark of a manual one, the count
	row.over = CreateFrame("Frame", nil, row)
	row.over:SetAllPoints(row.icon)
	row.time = W.Text(row.over, "NumberFontNormalSmall")
	row.slot = W.Text(row.over, "NumberFontNormalSmall")
	row.slot:SetPoint("TOPLEFT", row.icon, "TOPLEFT", -1, 1)
	row.slot:Hide()
	row.stock = W.Text(row.over, "NumberFontNormalSmall")
	row.stock:SetPoint("BOTTOMRIGHT", row.icon, "BOTTOMRIGHT", 1, 0)
	row.hand = row.over:CreateTexture(nil, "OVERLAY")
	row.hand:SetPoint("TOPRIGHT", row.icon, "TOPRIGHT", 3, 3)
	row.hand:SetTexture(HAND)
	row.hand:Hide()
	-- the time left swept over it (the game's own: no numbers, OmniCC told so
	-- too, the time is written)
	row.cd = CreateFrame("Cooldown", nil, row, "CooldownFrameTemplate")
	row.cd:SetAllPoints(row.icon)
	row.over:SetFrameLevel((tonumber(row.cd:GetFrameLevel()) or 1) + 1)
	if row.cd.SetDrawEdge then row.cd:SetDrawEdge(false) end
	if row.cd.SetDrawBling then row.cd:SetDrawBling(false) end
	if row.cd.SetHideCountdownNumbers then row.cd:SetHideCountdownNumbers(true) end
	if row.cd.SetReverse then row.cd:SetReverse(true) end
	row.cd.noCooldownCount = true
	row.cd:Hide()
	row.right = W.Text(row, "GameFontHighlightSmall")
	row.name = W.Text(row, "GameFontHighlightSmall")
	if row.name.SetWordWrap then row.name:SetWordWrap(false) end
	-- preparing: where the missing ones come from, under the name
	row.sub = W.Text(row, "GameFontDisableSmall")
	if row.sub.SetWordWrap then row.sub:SetWordWrap(false) end
	row.sub:SetJustifyH("LEFT")
	row.sub:Hide()
	-- the empty tracker's line opens the window (a new install: set up)
	row:SetScript("OnClick", function(self)
		if self.empty == "setup" or self.empty == "nopreset" then ns.ConfigUI.Show() end
	end)
	row:SetScript("OnEnter", function(self) TrackerUI.RowTooltip(self) end)
	row:SetScript("OnLeave", function() GameTooltip:Hide() end)
	-- a drag on a line moves the tracker (those with a use button over
	-- them: RowClicks)
	row:RegisterForDrag("LeftButton")
	row:SetScript("OnDragStart", function()
		local start = parent:GetScript("OnDragStart")
		if start then start(parent) end
	end)
	row:SetScript("OnDragStop", function()
		local stop = parent:GetScript("OnDragStop")
		if stop then stop(parent) end
	end)
	return row
end

-- What the icon alone does not explain: { text, color } or nil.
local function StateReason(d)
	if d.via then return { L["Covered by %s (they do not stack)"]:format(ns.Catalog.Name(d.via)), 0.4, 0.87, 0.4 } end
	if d.coveredBy then return { L["Covered by %s, stronger: the scroll cannot go on"]:format(d.coveredBy), 0.4, 0.87, 0.4 } end
	if d.state == "other" then return { L["Another enchant is on this weapon"], 1, 0.6, 0.2 } end
	if d.state ~= "unfit" then return nil end
	local why
	if d.entry.slot == "auto" then
		why = d.unfit == "empty" and L["No melee weapon in hand"] or L["Does not go on the weapons in hand"]
	elseif d.unfit ~= "empty" then why = L["Does not go on this weapon"]
	else why = d.entry.slot == "oh" and L["No weapon in the off hand"] or L["No weapon in the main hand"] end
	return { why, 1, 0.6, 0.2 }
end

-- Shift held: the game's tooltip of the item (with the other addons' lines),
-- then all there is to say. use: what a click does (RowClicks), nil: nothing.
local function FullTooltip(self, d, use)
	local lines = {}
	if d.entry.manual then
		local rgb = ns.Presets.MANUAL_RGB
		lines[#lines + 1] = { L["Manual"], rgb[1], rgb[2], rgb[3] }
		lines[#lines + 1] = { ns.Presets.MANUAL_TEXT, 1, 1, 1 }
	end
	local state = StateReason(d)
	if state then lines[#lines + 1] = state end
	if d.entry.slot then
		local hand = d.entry.slot == "auto" and L["Auto"] or d.entry.slot == "oh" and L["Off hand"] or L["Main hand"]
		lines[#lines + 1] = { d.entry.auto and L["%s (auto)"]:format(hand) or hand, 0.7, 0.7, 0.7 }
	end
	if d.bags > 0 then
		lines[#lines + 1] = { string.format(L["In bags: %d (keep %d), in bank: %d"], d.bags, d.entry.want or 0, ns.Stock.Bank(d.id)), 0.7, 0.7, 0.7 }
	else
		lines[#lines + 1] = { string.format(L["In bags: %d (keep %d)"], d.bags, d.entry.want or 0), 0.7, 0.7, 0.7 }
		local where = TrackerUI.Elsewhere(d.id)
		local shade = where and 1 or 0.5
		lines[#lines + 1] = { where or L["none elsewhere"], shade, where and 0.6 or shade, where and 0.2 or shade }
	end
	if d.short and d.bags > 0 then lines[#lines + 1] = { L["Not enough for both hands"], 1, 0.25, 0.25 } end
	local mark = ns.Rebuff.MarkOf(d)
	W.ItemTooltip(self, d.via or d.id, lines, function()
		if mark then ns.Rebuff.MarkLines(mark) end
		-- a click: what it does, or what keeps it from it unless just told
		if use and use.why then
			if not (use.meal and mark and (mark.why == "chili" or mark.why == "eating")) then GameTooltip:AddLine(use.why, 1, 0.6, 0.2, true) end
		elseif use then GameTooltip:AddLine(L["Click: use it"], 0.4, 0.87, 0.4) end
		W.TipLong() -- Shift released: the short one again
	end)
end

-- Else a few lines: its name and hand, why it waits, what the bags lack, what
-- follows what is next, what a click does.
local function ShortTooltip(self, d, use)
	W.TipOpen(self)
	local slot, hand = d.entry.slot, ""
	if slot then
		hand = slot == "auto" and L["Auto"] or slot == "oh" and L["OH"] or L["MH"]
		if d.entry.auto and slot ~= "auto" then hand = L["%s (auto)"]:format(hand) end
		hand = " " .. W.Color(GREY, hand)
	end
	GameTooltip:SetText(ns.Catalog.Name(d.id) .. hand)
	local mark = ns.Rebuff.MarkOf(d)
	local why, r, g, b
	if mark then why, r, g, b = ns.Rebuff.MarkReason(mark) end
	if not why and use and use.why then why, r, g, b = use.why, 1, 0.6, 0.2 end
	if not why then
		local state = StateReason(d)
		if state then why, r, g, b = unpack(state)
		elseif d.entry.manual then why, r, g, b = L["Manual"], unpack(ns.Presets.MANUAL_RGB) end
	end
	if why then GameTooltip:AddLine(why, r, g, b, true) end
	local want = d.entry.want or 0
	if d.bags < want and not TrackerUI.fighting then
		local where = TrackerUI.Elsewhere(d.id)
		GameTooltip:AddLine(L["In bags: %d (keep %d)"]:format(d.bags, want) .. (where and ", " .. where or ""), 0.7, 0.7, 0.7, true)
	elseif d.short and d.bags > 0 then
		GameTooltip:AddLine(L["Not enough for both hands"], 1, 0.25, 0.25)
	end
	local following = mark and ns.Rebuff.FollowingText(mark)
	if following then GameTooltip:AddLine(following, 1, 1, 1, true) end
	if use and not use.why and not use.busy then GameTooltip:AddLine(L["Click: use it"], 0.4, 0.87, 0.4) end
	-- no cog to show it (compact, title hidden): the gesture
	local gear = TrackerUI.frame and TrackerUI.frame.gear
	if not (gear and gear:IsVisible()) then GameTooltip:AddLine(L["Right-click: menu"], 0.5, 0.5, 0.5) end
	GameTooltip:AddLine(L["Shift: full tooltip"], 0.5, 0.5, 0.5)
	W.TipLong()
	W.TipShow()
end

-- A line's tooltip. use: from the button over it (RowClicks).
function TrackerUI.RowTooltip(self, use)
	if not self.data then
		local click = self.empty == "setup" or self.empty == "nopreset"
		-- compact: an icon without text, its tooltip names it
		local name = self.emptyText
		if click or name then
			W.TipOpen(self)
			GameTooltip:SetText(name or ns.DISPLAY_NAME)
			if click then GameTooltip:AddLine(L["Click: choose the consumables to keep up (/prep)."], 1, 1, 1, true) end
			W.TipShow()
		end
		return
	end
	if self.data.raid then return TrackerUI.RaidTooltip(self, self.data) end
	if self.data.out then return TrackerUI.OutTooltip(self, self.data) end
	if self.data.others then return TrackerUI.OthersTooltip(self, self.data) end
	-- a line being prepared: the item, the counts (where from is on the line)
	if self.data.cache then return TrackerUI.CacheTooltip(self, self.data) end
	if self.data.prep then
		local d = self.data
		local lines = { { string.format(L["In bags: %d (keep %d)"], d.bags, d.want), 0.7, 0.7, 0.7 } }
		for _, h in ipairs(d.how) do lines[#lines + 1] = { h[1], 1, 0.6, 0.2 } end
		if ns.Auction.IsOpen() then
			lines[#lines + 1] = { ns.CraftUI.Has(d.id) and not ns.Auction.Buying(d.id) and L["Click: Craft or buy, and search at the auction house"]
				or L["Click: search it at the auction house"], 0.4, 0.87, 0.4 }
		end
		for _, l in ipairs(ns.TransferUI.ExpiryLines(d)) do lines[#lines + 1] = l end
		for _, l in ipairs(ns.Auction.CraftLines(d.id)) do lines[#lines + 1] = l end
		return W.ItemTooltip(self, d.id, lines)
	end
	if IsShiftKeyDown() then return FullTooltip(self, self.data, use) end
	ShortTooltip(self, self.data, use)
end

-- Section headers in the list (compact: hidden, the next ones on a new line).
local HEADERS = { consheader = L["Consumables"], header = L["Raid buffs"] }

local RAID_TEXT = {
	missing = L["Not on you"], surplus = L["Not expected: fewer paladins than blessings listed"],
	notwanted = L["Not in this preset's blessings"],
	healthstone = L["None in your bags: ask a warlock"],
}

function TrackerUI.RaidTooltip(owner, d)
	W.TipOpen(owner)
	GameTooltip:SetText(d.label)
	local text = RAID_TEXT[d.state]
	if text then GameTooltip:AddLine(text, 1, 1, 1, true) end
	local fam = ns.RaidBuffs.FAMILIES[d.key]
	if fam then
		local class = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[fam.class] or fam.class:lower()
		GameTooltip:AddLine((fam.party and L["From a %s of your party"] or L["From a %s"]):format(class), 0.6, 0.6, 0.6)
	end
	W.TipShow()
end

-- What is left of one out of the bags ("3 bank, 2 mail, 4 Mule"), or nil.
function TrackerUI.Elsewhere(id, others)
	local parts = {}
	local bank, mail = ns.Stock.Bank(id), ns.Stock.Mail(id)
	if bank > 0 then parts[#parts + 1] = L["%d bank"]:format(bank)
	elseif not ns.Stock.bankOpen and not ns.char.bankSeen then parts[#parts + 1] = L["bank?"] end
	if mail > 0 then parts[#parts + 1] = L["%d mail"]:format(mail) end
	for _, a in ipairs(ns.Stock.Alts(id, nil, others or ns.Stock.OtherChars())) do parts[#parts + 1] = ("%d %s"):format(a.n, a.name) end
	return #parts > 0 and table.concat(parts, ", ") or nil
end

-- "N out of stock": each one with what is left of it elsewhere, and whether
-- another enchant is on its weapon. d.light (compact, both in one icon): then
-- those not in light mode, the list's lines shared between the two.
local BOTH_LINES, BOTH_LEAST = 8, 4
function TrackerUI.OutTooltip(owner, d)
	local light = d.light
	W.TipOpen(owner)
	GameTooltip:SetText(L["%d out of stock"]:format(#d.ids))
	local others = ns.Stock.OtherChars()
	W.TipList(GameTooltip, d.ids, function(id)
		local found = TrackerUI.Elsewhere(id, others)
		local shade = found and 1 or 0.5
		GameTooltip:AddDoubleLine(W.IconName(id) .. (d.other[id] and " " .. W.Color(ORANGE, L["(other enchant)"]) or ""), found or L["none elsewhere"],
			1, 1, 1, shade, found and 0.6 or shade, found and 0.2 or shade)
	end, light and math.max(BOTH_LEAST, BOTH_LINES - #light.others) or nil)
	if light then
		GameTooltip:AddLine(L["%d not in light mode"]:format(light.n), 1, 0.82, 0)
		TrackerUI.OthersLines(light, math.max(BOTH_LEAST, BOTH_LINES - #d.ids))
	end
	W.TipShow()
end

local function SpellIcon(id)
	local icon = id and C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id)
	if not icon and id and GetSpellTexture then icon = GetSpellTexture(id) end
	return ns.Public(icon) or 134400
end

local function RaidRight(d, now)
	if d.state == "missing" then return W.Color(GREY, L["missing"]) end
	if d.state == "surplus" then return W.Color(GREY, "-") end
	if d.state == "notwanted" then return W.Color(ORANGE, L["not wanted"]) end
	if d.state == "healthstone" then return W.Color(GREY, L["ask"]) end
	local left = ns.Tracker.FormatLeft(d.expires, now)
	if left == "" then left = d.expires == 0 and "on" or "?" end
	return W.Color(d.state == "low" and ORANGE or "ffffff", left)
end

-- The parts shared by the tracker and its preview (Settings tab): backdrop,
-- title, subtitle, settings button, content, shopping line.
local function BuildFrame(f)
	f.rows = {}
	ns.Skin.Track("frame", f)
	f:SetSize(Width(), 60)
	if f.SetBackdrop then
		f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
		f:SetBackdropColor(0, 0, 0, 0.75)
		f:SetBackdropBorderColor(0.4, 0.4, 0.4, 0.9)
	end
	-- the preset's icon, then its name
	f.titleIcon = f:CreateTexture(nil, "ARTWORK")
	f.titleIcon:SetSize(14, 14)
	f.titleIcon:SetPoint("TOPLEFT", PAD, -PAD + 1)
	f.titleIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	f.title = W.Text(f, "GameFontNormal")
	f.title:SetPoint("TOPLEFT", PAD + 18, -PAD)
	f.title:SetPoint("RIGHT", f, "RIGHT", -TITLE_RIGHT, 0)
	if f.title.SetWordWrap then f.title:SetWordWrap(false) end
	f.title:SetJustifyH("LEFT")
	f.sub = W.Text(f, "GameFontDisableSmall")
	f.sub:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -2)
	f.sub:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
	-- one line: long conditions are cut, not wrapped over the lines below
	if f.sub.SetWordWrap then f.sub:SetWordWrap(false) end
	if f.sub.SetMaxLines then f.sub:SetMaxLines(1) end
	f.sub:SetJustifyH("LEFT")
	-- preparing: a line along the top, a tag behind "preparing"
	f.accent = f:CreateTexture(nil, "OVERLAY")
	f.accent:SetPoint("TOPLEFT", 1, -1)
	f.accent:SetPoint("TOPRIGHT", -1, -1)
	f.accent:SetHeight(2)
	f.accent:SetColorTexture(PREP_RGB[1], PREP_RGB[2], PREP_RGB[3], 0.9)
	f.accent:Hide()
	f.tag = f:CreateTexture(nil, "BACKGROUND", nil, 2)
	f.tag:SetColorTexture(PREP_RGB[1], PREP_RGB[2], PREP_RGB[3], 0.18)
	f.tag:Hide()
	f.gear = CreateFrame("Button", nil, f)
	f.gear:SetSize(16, 16)
	f.gear:SetPoint("TOPRIGHT", -PAD + 2, -PAD + 2)
	f.gear:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")
	-- no tooltip: a cog needs no name, its menu starts with Settings
	-- the light mode's switch, with a consumable marked Light only (DrawLight)
	f.lightBtn = W.LightSwitch(f, 16, function() return (ns.Presets.Active()) end)
	f.lightBtn:SetPoint("RIGHT", f.gear, "LEFT", -4, 0)
	f.content = CreateFrame("Frame", nil, f)
	f.content:SetSize(Inner(), ROW_HEIGHT)
	f.footer = CreateFrame("Button", nil, f)
	f.footer:SetSize(Inner(), 14)
	f.footer.text = W.Text(f.footer, "GameFontNormalSmall")
	f.footer.text:SetPoint("LEFT", f.footer, "LEFT", 0, 0)
	f.footer.text:SetPoint("RIGHT", f.footer, "RIGHT", 0, 0)
	f.footer.text:SetJustifyH("LEFT")
	if f.footer.text.SetWordWrap then f.footer.text:SetWordWrap(false) end
	-- the editor's Prepare button, here too: Prepare (where the shopping
	-- shows), Stop preparing (while preparing)
	f.prepBtn = W.Button(f.footer, PREPARE_ICON .. L["Prepare"], 90, 20)
	if f.prepBtn.SetNormalFontObject then f.prepBtn:SetNormalFontObject("GameFontNormalSmall") end
	if f.prepBtn.SetHighlightFontObject then f.prepBtn:SetHighlightFontObject("GameFontHighlightSmall") end
	f.prepBtn:Hide()
	-- preparing, with Auctionator and something to buy: the shopping list
	-- as a button at the bottom right
	f.listBtn = W.Button(f.footer, L["Auctionator list"], 80, 18)
	if f.listBtn.SetNormalFontObject then f.listBtn:SetNormalFontObject("GameFontNormalSmall") end
	if f.listBtn.SetHighlightFontObject then f.listBtn:SetHighlightFontObject("GameFontHighlightSmall") end
	f.listBtn:SetPoint("RIGHT", f.footer, "RIGHT", 0, 0)
	f.listBtn:Hide()
end

function TrackerUI.Create()
	if TrackerUI.frame then return TrackerUI.frame end
	local f = W.TipWindow(CreateFrame("Frame", "ShConsumsTracker", UIParent, "BackdropTemplate"))
	TrackerUI.frame = f
	BuildFrame(f)
	TrackerUI.rows = f.rows
	f:SetFrameStrata("MEDIUM")
	f:SetClampedToScreen(true)
	-- the cog: its own settings (as the Craft or buy window's); the name of
	-- the preset: the editor
	f.gear:SetScript("OnClick", function(self) TrackerUI.OpenMenu(self) end)
	TrackerUI.TitleButton(f)
	-- a right-click anywhere on it too: its menu without the cog (title hidden)
	for _, part in ipairs({ f, f.titleHit }) do
		part:SetScript("OnMouseUp", function(self, button) if button == "RightButton" then TrackerUI.RightClick(self) end end)
	end
	TrackerUI.LightButton(f)
	-- the bottom line: a Prepare button (where the shopping shows) that
	-- becomes Stop preparing, as in the editor; while preparing, what is
	-- ready above it, and the Auctionator list or the mail on its right.
	f.footer:EnableMouse(false)
	f.footer:RegisterForDrag("LeftButton")
	f.footer:SetScript("OnDragStart", function()
		local start = f:GetScript("OnDragStart")
		if start then start(f) end
	end)
	f.footer:SetScript("OnDragStop", function()
		local stop = f:GetScript("OnDragStop")
		if stop then stop(f) end
	end)
	f.prepBtn:SetScript("OnClick", function() TrackerUI.FooterClick() end)
	f.prepBtn:SetScript("OnEnter", function(self)
		local action, p = TrackerUI.footerAction, ns.Presets.Active()
		if not action or action == "stop" then return end -- Stop preparing says it
		W.TipOpen(self)
		GameTooltip:SetText(L["Click: prepare %s"]:format(p and p.name or ""))
		if TrackerUI.footerTip then GameTooltip:AddLine(TrackerUI.footerTip, 1, 0.6, 0.2, true) end
		GameTooltip:AddLine(L["The tracker lists what to get and where to find it, until you click here again or enter an instance."], 1, 1, 1, true)
		W.TipShow()
	end)
	f.prepBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
	f.listBtn:SetScript("OnClick", function()
		local p = ns.Presets.Preparing()
		if p and ns.Auction.Available() then ns.Auction.ShoppingList(p, ns.Presets.PreparingFor()) end
	end)
	f.listBtn:SetScript("OnEnter", function(self)
		W.TipOpen(self)
		GameTooltip:SetText(L["Auctionator shopping list"])
		GameTooltip:AddLine(L["What is left to buy, with the counts: Auctionator's Shopping tab. One list, removed when you stop preparing."], 1, 1, 1, true)
		W.TipShow()
	end)
	f.listBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

	-- dragging, unlocked (beside the auction house too: its place there is
	-- kept, relative to that window)
	f:SetMovable(true)
	-- moved by Prepared (DragMove), never by the game: no place of its own in
	-- the game's layout cache (older versions left one)
	if f.SetUserPlaced then f:SetUserPlaced(false) end
	if f.SetDontSavePosition then f:SetDontSavePosition(true) end
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function(self)
		if not TrackerUI.Locked() then
			TrackerUI.DragStart(self)
			-- the line buttons would stay behind: hidden until the drop
			-- (dragged by one of them: they hide themselves)
			if ns.RowClicks and ns.RowClicks.frame and not ns.RowClicks.dragging and not ns.InCombat() then ns.RowClicks.frame:Hide() end
		end
	end)
	f:SetScript("OnDragStop", function(self)
		if not self.dragging then return end -- locked, or already dropped
		TrackerUI.EndDrag(self)
		-- the place of the form shown only (the icons' or the list's)
		if TrackerUI.docked then TrackerUI.SaveDockOffset() else TrackerUI.SavePosition() end
		TrackerUI.Refresh() -- near the bottom of the screen: fewer lines while preparing
		if ns.RowClicks then ns.RowClicks.Update() end
		if ns.Rebuff and ns.Rebuff.Docked() then ns.Rebuff.Place() end
	end)

	TrackerUI.CreateMover(f)

	-- hidden in the middle of a drag: dropped where it is (no redraw from here)
	f:HookScript("OnHide", function(self)
		if not self.dragging then return end
		TrackerUI.EndDrag(self)
		if TrackerUI.docked then TrackerUI.SaveDockOffset() else TrackerUI.SavePosition() end
	end)
	-- refresh the timers every second while shown
	local elapsed = 0
	f:SetScript("OnUpdate", function(self, dt)
		if self.dragging then
			TrackerUI.DragMove(self)
			-- while dragged, the rebuff button placed under it follows every frame
			if self.dragging and ns.Rebuff and ns.Rebuff.Docked() then ns.Rebuff.Place() end
		end
		-- the line buttons and the rebuff button keep to the tracker's layer
		if ns.RowClicks then ns.RowClicks.SyncLayer() end
		if ns.Rebuff then ns.Rebuff.SyncLayer() end
		elapsed = elapsed + (dt or 0)
		if elapsed < 1 then return end
		elapsed = 0
		ns.SafeCall("tracker timers", TrackerUI.Tick)
	end)
	-- hidden because all is up, its own timer stops: this one brings it back
	-- when a buff starts fading
	local watch, since = CreateFrame("Frame"), 0
	watch:SetScript("OnUpdate", function(_, dt)
		if not TrackerUI.allUp then return end
		since = since + (dt or 0)
		if since < 2 then return end
		since = 0
		TrackerUI.Tick()
	end)
	TrackerUI.Place()
	return f
end

-- Compact, the tracker has nothing to be held by: unlocked, a veil over its
-- icons, exactly as large as them, is dragged instead (Bartender's and ElvUI's
-- way). It takes no room: locked or not, the icons are at the same place. It
-- takes their clicks. Floating only, not preparing, not in a fight.
function TrackerUI.CreateMover(f)
	-- the green veil and edge of what moves (W.MoveVeil), the rebuff button's too
	local m = W.MoveVeil(f, "Button")
	f.mover = m
	m.text = W.Text(m, "GameFontHighlightSmall", L["Tracker"])
	m.text:SetPoint("CENTER")
	m:EnableMouse(true)
	m:RegisterForClicks("RightButtonUp")
	m:RegisterForDrag("LeftButton")
	m:SetScript("OnClick", function(self) GameTooltip:Hide(); TrackerUI.OpenMenu(self) end)
	m:SetScript("OnDragStart", function()
		if not ns.InCombat() then GameTooltip:Hide(); f:GetScript("OnDragStart")(f) end
	end)
	m:SetScript("OnDragStop", function() f:GetScript("OnDragStop")(f) end)
	m:SetScript("OnEnter", function(self)
		W.TipOpen(self)
		GameTooltip:SetText(L["Tracker"])
		GameTooltip:AddLine(L["Drag: move it"], 1, 1, 1)
		GameTooltip:AddLine(L["Right-click: menu"], 1, 1, 1)
		GameTooltip:AddLine(L["Lock tracker, in this menu or the minimap button's, to hide this overlay and click the icons."], 0.7, 0.7, 0.7, true)
		W.TipShow()
	end)
	m:SetScript("OnLeave", function() GameTooltip:Hide() end)
	m:Hide()
end

function TrackerUI.SyncMover()
	local f = TrackerUI.frame
	local show = ns.Look().compact and not ns.Look().clickThrough and not TrackerUI.Locked() and not ns.Presets.Preparing()
		and not TrackerUI.fighting and not ns.InCombat() or false
	-- over the icons' texts and their use buttons (RowClicks: 10 levels up)
	if show then f.mover:SetFrameLevel((tonumber(f:GetFrameLevel()) or 1) + 20) end
	f.mover:SetShown(show)
end

-- Unlocked to be moved: shown out of combat even with nothing to show. The
-- compact layout, as long as it is; the list, unlocked by default, only from the
-- moment it is unlocked (TrackerUI.unlocked) to the next lock or reload.
function TrackerUI.ShownToMove()
	return not TrackerUI.Locked() and not ns.Look().clickThrough and (ns.Look().compact or TrackerUI.unlocked)
		and not TrackerUI.fighting and not ns.InCombat() and true or false
end

-- Why its lock is greyed, or nil.
function TrackerUI.LockGreyed()
	return ns.Look().clickThrough and L["Click through tracker is on"] or nil
end

-- Click through (option): the mouse ignores the tracker and all there is on it,
-- preparing too. Only the settings and the minimap button's menu bring it back.
-- Compact, the gaps between the icons let the clicks through anyway.
-- Nothing to do until one of these changes: called at each redraw.
function TrackerUI.SyncMouse()
	local f = TrackerUI.frame
	local on = not ns.Look().clickThrough
	local key = (on and "on" or "off") .. (f.lookCompact and " compact " or " list ") .. #f.rows .. (f.scrollBar and " bar" or "")
	if f.mouseKey == key then return end
	f.mouseKey = key
	f:EnableMouse(on and not f.lookCompact)
	for _, part in pairs({ f.gear, f.lightBtn, f.titleHit, f.prepBtn, f.listBtn, f.scrollBar }) do part:EnableMouse(on) end
	for _, row in ipairs(f.rows) do row:EnableMouse(on) end
end

TrackerUI.CLICK_THROUGH_TEXT = L["No click, tooltip or drag. Off: the minimap button's menu."]
-- The settings and the minimap button's menu.
function TrackerUI.SetClickThrough(on)
	ns.Look().clickThrough = on
	GameTooltip:Hide()
	ns.ConfigUI.LookChanged()
	TrackerUI.SyncMouse() -- hidden, it was not drawn
end

-- Locked or not, the list and the icons alike: the settings, its cog (the
-- right-click's menu) and the minimap button's menu. With the icons, the
-- rebuff button's lock too.
function TrackerUI.SetLocked(locked)
	ns.settings.trackerLocked = locked
	TrackerUI.unlocked = not locked
	TrackerUI.Refresh()
	-- with the compact tracker, the rebuff button's lock too (Rebuff.Locked)
	if TrackerUI.Form() == "compact" and ns.Rebuff and ns.Rebuff.LockChanged then ns.Rebuff.LockChanged() end
	ns.ConfigUI.RefreshSettings()
end

-- The preset's name as a button: a click opens the editor on its Presets
-- tab (closes it when it shows that already), a drag moves
-- the tracker as anywhere on it (a click only when it was not dragged).
-- the arrow right after the name, or at the title's edge when it is cut
function TrackerUI.PlaceTitleArrow(f)
	local arrow = f.titleArrow
	if not arrow then return end
	local w = tonumber(f.title:GetStringWidth()) or 0
	local max = tonumber(f.title:GetWidth()) or 0
	if max > 0 and w > max then w = max end
	arrow:ClearAllPoints()
	arrow:SetPoint("LEFT", f.title, "LEFT", w + 3, 0)
end

function TrackerUI.TitleButton(f)
	local hit = CreateFrame("Button", nil, f)
	f.titleHit = hit
	hit:SetPoint("TOPLEFT", f.titleIcon, "TOPLEFT", -2, 2)
	hit:SetPoint("BOTTOMRIGHT", f.title, "BOTTOMRIGHT", 14, -2) -- the arrow too
	hit:RegisterForDrag("LeftButton")
	hit:SetScript("OnMouseDown", function(self) self.dragged = nil end)
	hit:SetScript("OnDragStart", function(self)
		self.dragged = true
		local start = f:GetScript("OnDragStart")
		if start then start(f) end
	end)
	hit:SetScript("OnDragStop", function()
		local stop = f:GetScript("OnDragStop")
		if stop then stop(f) end
	end)
	hit:SetScript("OnClick", function(self)
		if self.dragged then self.dragged = nil; return end
		-- the preset it shows: the one prepared, else the active one
		local p = ns.Presets.Preparing() or ns.Presets.Active()
		ns.ConfigUI.OpenPresets(p and p.id)
	end)
	-- seen as a link at rest: an arrow after the name; on hover, the band lit
	local arrow = f:CreateTexture(nil, "ARTWORK")
	f.titleArrow = arrow
	arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
	arrow:SetSize(10, 10)
	arrow:SetVertexColor(0.6, 0.6, 0.6)
	local band = hit:CreateTexture(nil, "HIGHLIGHT")
	band:SetAllPoints()
	band:SetColorTexture(1, 1, 1, 0.08)
	hit:SetScript("OnEnter", function(self)
		self.color = { f.title:GetTextColor() }
		f.title:SetTextColor(1, 1, 1)
		arrow:SetVertexColor(1, 1, 1)
	end)
	hit:SetScript("OnLeave", function(self)
		if self.color and self.color[1] then f.title:SetTextColor(unpack(self.color)) end
		arrow:SetVertexColor(0.6, 0.6, 0.6)
	end)
end

-- The light mode's switch (W.LightSwitch): a drag on it too moves the
-- tracker as anywhere on it.
function TrackerUI.LightButton(f)
	local b = f.lightBtn
	b:RegisterForDrag("LeftButton")
	b:SetScript("OnMouseDown", function(self) self.dragged = nil end)
	b:SetScript("OnDragStart", function(self)
		self.dragged = true
		local start = f:GetScript("OnDragStart")
		if start then start(f) end
	end)
	b:SetScript("OnDragStop", function()
		local stop = f:GetScript("OnDragStop")
		if stop then stop(f) end
	end)
end

-- The switch as the mode is (f.light: "on", "off", nil: none), in both as wide
-- as its label is written: nothing moves when it is clicked. The title stops
-- before it.
local function DrawLight(f, title)
	local b = f.lightBtn
	local shown = title and f.light ~= nil
	b:SetShown(shown)
	b:Draw()
	f.title:SetPoint("RIGHT", f, "RIGHT", -TITLE_RIGHT - (shown and b:GetWidth() + 4 or 0), 0)
end

-- The light mode's key: the new mode is said in the chat when the tracker's
-- header does not show it (title hidden, compact, preparing, tracker hidden).
-- Without an active preset, the one shown in the /prep window: said with its
-- name unless its Order drawer shows it.
function TrackerUI.LightKey()
	local P = ns.Presets
	local p = P.KeyTarget()
	if not P.ToggleLight(p) then return end
	TrackerUI.Refresh() -- now: the switch may hide or show the tracker
	local mode = P.LightMode(p) and W.Color(P.LIGHT_COLOR, L["Light mode"]) or L["Normal mode"]
	if p ~= P.Active() then
		local d = ns.OrderUI and ns.OrderUI.drawer
		if d and d:IsVisible() and ns.OrderUI.preset == p then return end
		return ns.Print(mode .. " (" .. p.name .. ")")
	end
	local f = TrackerUI.frame
	if f and f.lightBtn:IsVisible() then return end
	ns.Print(mode)
end

-- Opened from its cog, or from the overlay that moves it when compact.
local cogMenu
-- No cog on screen (compact locked, title hidden): a point of its own at the
-- cursor, which no refresh of the tracker hides, so the menu built again after a
-- change in it stays there.
local cursorAnchor
local function CursorAnchor()
	cursorAnchor = cursorAnchor or CreateFrame("Frame", nil, UIParent)
	local x, y = GetCursorPosition()
	local scale = tonumber(UIParent:GetEffectiveScale()) or 1
	cursorAnchor:SetSize(1, 1)
	cursorAnchor:ClearAllPoints()
	cursorAnchor:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x / scale, y / scale)
	cursorAnchor:Show()
	return cursorAnchor
end
-- A right-click on it, a line or an icon: the cog's menu, where the cog opens
-- it (its cog, the overlay when compact), else at the cursor.
function TrackerUI.RightClick()
	GameTooltip:Hide()
	local f = TrackerUI.frame
	local at = (f.gear:IsVisible() and f.gear) or (f.mover:IsVisible() and f.mover) or CursorAnchor()
	TrackerUI.OpenMenu(at)
end
function TrackerUI.OpenMenu(cog)
	cogMenu = cogMenu or W.StaysOpen(TrackerUI.Menu, function() return tostring(TrackerUI.Locked()) end, true, TrackerUI.MenuBeside)
	W.OpenMenu(cog, cogMenu, nil, true, TrackerUI.MenuBeside)
end
-- Its menu beside it, never over what it changes: past the rebuff button
-- too when docked to it.
function TrackerUI.MenuBeside()
	local docked = ns.Rebuff and ns.Rebuff.Docked() and ns.Rebuff.frame
	return TrackerUI.frame, docked or nil
end

-- Its menu (the cog): what one changes while playing, with the Settings
-- tab's words and values (one setting, two places); the rest there. Always
-- floating: its lock alone where the others have their placement.
function TrackerUI.Menu(cog, root)
	local C = ns.ConfigUI
	local f = TrackerUI.frame
	W.SettingsEntry(root, cog ~= f.gear and f.lookCompact and "compact" or "tracker")
	W.LockEntry(root, L["Lock tracker"], TrackerUI.Locked,
		function() TrackerUI.SetLocked(not TrackerUI.Locked()) end, TrackerUI.LockGreyed())
	-- the list's growth; compact, its grid direction instead (under Appearance)
	if not ns.Look().compact then
		W.ValueEntry(root, L["Growth direction"], function(menu) C.GrowMenu(cog, menu) end)
	end
	root:CreateDivider()
	W.ExplainEntry(root:CreateCheckbox(L["Only show missing buffs"], function() return ns.Look().onlyDue and true or false end,
		function()
			ns.Look().onlyDue = not ns.Look().onlyDue
			C.LookChanged()
		end), L["Only show missing buffs"], L["Also those about to fade. Hidden when everything is up."])
	W.ValueEntry(root, L["Lines while preparing"], function(menu) C.LinesMenu(cog, menu) end)
	root:CreateTitle(L["Appearance"])
	-- the other form moves what the menu hangs from: closed, never opened elsewhere
	W.ExplainEntry(root:CreateCheckbox(L["Compact layout"], function() return ns.Look().compact and true or false end,
		function()
			ns.Look().compact = not ns.Look().compact
			C.LookChanged()
			return MenuResponse and MenuResponse.CloseAll or nil
		end), L["Compact layout"], L["Icons only; a list while preparing."])
	-- compact: its grid direction, its icons centered on the screen, as in the Settings tab
	if ns.Look().compact then
		-- no value beside it: its words too long for the menu, the radio shows it
		local grid = root:CreateButton(L["Grid direction"])
		for _, c in ipairs(C.LOOK_CHOICES.compactDir) do
			grid:CreateRadio(c[2], function() return ns.Look().compactDir == c[1] end, function()
				ns.Look().compactDir = c[1]
				C.LookChanged()
				return MenuResponse and MenuResponse.Refresh or nil -- stays open
			end)
		end
		local center = root:CreateButton(L["Center on screen"])
		center:CreateButton(L["Horizontal"], function() TrackerUI.Center(false) end)
		center:CreateButton(L["Vertical"], function() TrackerUI.Center(true) end)
		W.GreyEntry(center, L["Center on screen"], TrackerUI.CenterGreyed())
	end
	W.ValueEntry(root, L["Scale"], function(menu)
		W.SizeRadios(menu, function() return ns.Look().scale end, function(v)
			ns.Look().scale = v
			C.LookChanged()
		end)
	end)
	W.HideEntry(root, function() ns.SetHidden(true) end,
		L["Docked, the rebuff button hides with it."] .. "\n" .. L["Back with /prep show, or in Settings."])
end

-- Compact, the ways its grid fills: along the first direction, then the rows or
-- the columns along the second. "center": rows centered on the tracker's place.
TrackerUI.DIRECTIONS = {
	rightdown = { "right", "down" }, rightup = { "right", "up" }, leftdown = { "left", "down" }, leftup = { "left", "up" },
	centerdown = { "center", "down" }, centerup = { "center", "up" },
	downright = { "down", "right" }, downleft = { "down", "left" }, upright = { "up", "right" }, upleft = { "up", "left" },
}
function TrackerUI.Direction(look)
	local d = TrackerUI.DIRECTIONS[look.compactDir] or TrackerUI.DIRECTIONS.rightdown
	return d[1], d[2]
end
function TrackerUI.ByColumn(look)
	local first = TrackerUI.Direction(look)
	return first == "down" or first == "up"
end

-- The setting that holds the floating tracker's place, one by form: its icons
-- (compact, often mid-screen) and the list (put away on a side), the list shown
-- while preparing compact too: the same window. TrackerUI.placed: the one the
-- frame was placed by last (Place).
local function PosKey()
	return ns.Look().compact and not ns.Presets.Preparing() and "compactPos" or "listPos"
end
-- The form shown: "compact" (its icons) or "list" (preparing compact too).
function TrackerUI.Form() return PosKey() == "compactPos" and "compact" or "list" end
-- Its lock: one for both forms (each keeps its own place).
function TrackerUI.Locked() return ns.settings.trackerLocked and true or false end

-- The floating tracker's place, by the point that stays when its size
-- changes: a list that grows downward, its top; upward, its bottom; compact, the
-- first icon's corner, or the middle of its side when centered (while preparing:
-- as a list). Returns the point, its side ("LEFT", "RIGHT", "")
-- and its height ("TOP", "BOTTOM").
function TrackerUI.Held()
	local look = ns.Look()
	local side, height = "LEFT", look.grow == "up" and "BOTTOM" or "TOP"
	if PosKey() == "compactPos" then
		local first, second = TrackerUI.Direction(look)
		side = first == "center" and "" or (first == "left" or second == "left") and "RIGHT" or "LEFT"
		height = (first == "up" or second == "up") and "BOTTOM" or "TOP"
	end
	return height .. side, side, height
end

-- In the frame's own units, as its anchor offsets are. Not while the frame is
-- still at its other place (preparing just started or stopped).
function TrackerUI.SavePosition()
	local f, key = TrackerUI.frame, PosKey()
	-- dragged: saved once dropped, never re-anchored under the cursor
	if not f or f.dragging or TrackerUI.docked or TrackerUI.placed ~= key then return end
	local left, right, top, bottom = f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom()
	if not (left and right and top and bottom) then return end
	local point, side, height = TrackerUI.Held()
	local pos = { point, "BOTTOMLEFT",
		side == "LEFT" and left or side == "RIGHT" and right or (left + right) / 2,
		height == "TOP" and top or bottom }
	ns.settings[key] = pos
	f:ClearAllPoints()
	f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
end

-- The drag, done here rather than by the game's StartMoving: that one starts
-- from the anchor, not from what is seen (an anchor past the edge, shown
-- clamped, made it jump far from the cursor), and it goes on unseen when the
-- frame that began it hides before the button is up. Held by its top left
-- corner where it is seen, then each frame the cursor minus where it was
-- grabbed, kept on the screen; in its own units, as its anchor offsets are.
function TrackerUI.DragStart(f)
	f.dragging, f.grabX, f.grabY, f.dragX, f.dragY = true, nil, nil, nil, nil
	local scale = tonumber(f:GetEffectiveScale()) or 1
	local x, y = GetCursorPosition()
	local left, top = tonumber(f:GetLeft()), tonumber(f:GetTop())
	if not (left and top and tonumber(x) and tonumber(y) and scale > 0) then return end
	f.grabX, f.grabY = x / scale - left, y / scale - top
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
end
function TrackerUI.DragMove(f)
	if not f.grabX then return end
	-- the button up without a drop told (the overlay or a line hidden meanwhile)
	if not IsMouseButtonDown("LeftButton") then
		local stop = f:GetScript("OnDragStop")
		if stop then stop(f) end
		return
	end
	local scale, own = tonumber(f:GetEffectiveScale()) or 1, tonumber(f:GetScale()) or 1
	local x, y = GetCursorPosition()
	if not (tonumber(x) and tonumber(y) and scale > 0 and own > 0) then return end
	local left, top = x / scale - f.grabX, y / scale - f.grabY
	local screenW, screenH = (tonumber(UIParent:GetWidth()) or 0) / own, (tonumber(UIParent:GetHeight()) or 0) / own
	local w, h, rim = tonumber(f:GetWidth()) or 0, tonumber(f:GetHeight()) or 0, f.rim or 0
	if screenW > 0 then left = math.max(0 - rim, math.min(left, screenW - w + rim)) end
	if screenH > 0 then top = math.min(screenH + rim, math.max(top, h - rim)) end
	if left == f.dragX and top == f.dragY then return end
	f.dragX, f.dragY = left, top
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
end
-- Ends it where it is, nothing saved (OnDragStop saves); the lines' buttons
-- back if it began on one of them.
function TrackerUI.EndDrag(f)
	f.dragging, f.grabX, f.grabY, f.dragX, f.dragY = false, nil, nil, nil, nil
	if ns.RowClicks and ns.RowClicks.dragging and ns.RowClicks.EndDrag then ns.RowClicks.EndDrag() end
end

-- Compact, in the middle of the screen, on one axis: the other does not move.
-- Once, as a drag: its icons come and go around the point it is held by.
function TrackerUI.Center(vertical)
	local f = TrackerUI.frame
	if not f or TrackerUI.CenterGreyed() then return end
	local low = tonumber(vertical and f:GetBottom() or not vertical and f:GetLeft())
	local high = tonumber(vertical and f:GetTop() or not vertical and f:GetRight())
	local screen = tonumber(vertical and UIParent:GetHeight() or not vertical and UIParent:GetWidth())
	if not (low and high and screen) then return end
	TrackerUI.SavePosition()
	local pos = ns.settings.compactPos
	if not pos then return end
	local i = vertical and 4 or 3
	pos[i] = pos[i] + screen / 2 / (tonumber(f:GetScale()) or 1) - (low + high) / 2
	TrackerUI.Place()
end
-- Why its buttons are greyed, or nil. Preparing, it is a list, not its icons.
function TrackerUI.CenterGreyed()
	return ns.InCombat() and L["Not during a fight"]
		or ns.Presets.Preparing() and L["Not while preparing"] or nil
end

-- Held by another point from now on (a setting changed, an older version's
-- place): the same place on the screen. Before it is drawn again.
function TrackerUI.KeepPlace()
	local pos = ns.settings[PosKey()]
	if pos and pos[1] ~= TrackerUI.Held() and not ns.InCombat() then TrackerUI.SavePosition() end
end

-- Preparing at the auction house: the tracker beside its window (the shopping
-- list next to the shop), back to its own place when the window closes or
-- preparing stops. (At the bank and the mailbox: the Bank / Mail window.)
function TrackerUI.Dock()
	if not ns.Presets.Preparing() then return nil end
	if TrackerUI.auctionOpen then
		-- AuctionHouseFrame (newer clients) or AuctionFrame, whichever exists
		if AuctionHouseFrame and AuctionHouseFrame:IsShown() then return AuctionHouseFrame end
		if AuctionFrame and AuctionFrame:IsShown() then return AuctionFrame end
	end
end
TrackerUI.AuctionDock = TrackerUI.Dock

-- Dragged while beside a window: its place from that window's top right
-- corner, in its own units (as its anchor offsets are).
function TrackerUI.SaveDockOffset()
	local f, dock = TrackerUI.frame, TrackerUI.docked
	if not (f and dock) then return end
	local left, top = f:GetLeft(), f:GetTop()
	local right, dockTop = dock:GetRight(), dock:GetTop()
	if not (left and top and right and dockTop) then return end
	local mine, theirs = f:GetEffectiveScale() or 1, dock:GetEffectiveScale() or 1
	local x = (left * mine - right * theirs) / mine
	local y = (top * mine - dockTop * theirs) / mine
	ns.settings.dockOffsets = ns.settings.dockOffsets or {}
	ns.settings.dockOffsets.auction = { math.floor(x + 0.5), math.floor(y + 0.5) }
	TrackerUI.Place()
end

-- The layer of the tracker and of the Craft or buy window. Preparing at the
-- auction house: at least its window's, over the other addons' bars and frames,
-- under the menus and the tooltips. Else their usual one. Never changed in
-- combat (after it, then). The strata only, never SetToplevel: a
-- raised tracker may reach the highest level there is, where its buttons and
-- the lines' (RowClicks, 10 levels over it) no longer fit above it.
local function SetLayer(frame, want)
	if frame:GetFrameStrata() ~= want then frame:SetFrameStrata(want) end
end

-- The /prep window, shown with the tracker raised beside the auction house:
-- the tracker's layer, brought over it once (raised again at each refresh, it
-- would cover what the player opens since). Its usual layer otherwise.
-- Its children follow a change of its layer: its panels put back above.
local function SyncConfig(layer)
	local f = ns.ConfigUI and ns.ConfigUI.frame
	if not f then return end
	local want = layer and f:IsShown() and layer or "MEDIUM"
	if f:GetFrameStrata() == want then return end
	f:SetFrameStrata(want)
	if want ~= "MEDIUM" then f:Raise() end
	local panels = want == "DIALOG" and "FULLSCREEN" or "DIALOG"
	if f.search then SetLayer(f.search, panels) end
	if f.about then SetLayer(f.about, panels) end
	ns.Tips.SyncStrata(f, panels)
end

function TrackerUI.SyncStrata()
	local f = TrackerUI.frame
	if not f or ns.InCombat() then return end
	local dock, high = TrackerUI.docked, nil
	local usual = (dock and dock:GetFrameStrata()) or "MEDIUM"
	if TrackerUI.auctionOpen and ns.Presets.Preparing() then
		local over = dock == nil or usual == "BACKGROUND" or usual == "LOW" or usual == "MEDIUM" or usual == "HIGH"
		high = over and "HIGH" or "DIALOG"
	end
	SetLayer(f, high or usual)
	local craft = ns.CraftUI and ns.CraftUI.frame
	if craft then SetLayer(craft, high or "MEDIUM") end
	SyncConfig(dock and f:IsShown() and high or nil)
	if ns.Rebuff then ns.Rebuff.SyncLayer() end -- the rebuff button, floating too
end

-- Docked to the character sheet before 0.6.0-beta.14, never floating: beside
-- where the sheet opens, where it was seen, at its top. Once (Core: ns.fromSheet),
-- in UIParent's units turned into its own; on screen whatever the resolution
-- (clamped).
local SHEET_X, SHEET_Y = 450, -105
local function SheetKey() return ns.Look().compact and "compactPos" or "listPos" end
local function FromSheet()
	ns.fromSheet = nil
	local scale = tonumber(ns.Look().scale) or 1
	local height = tonumber(UIParent:GetHeight()) or 768
	local pos = { "TOPLEFT", "BOTTOMLEFT", SHEET_X / scale, (height + SHEET_Y) / scale }
	ns.settings[SheetKey()] = pos
	-- once drawn: held by the point its layout keeps (compact, growing upward)
	C_Timer.After(0, TrackerUI.KeepPlace)
	return pos
end

-- Never moved: where it starts, held by the point its layout keeps (it grows
-- from there, as once dragged). In its own units, as its anchor offsets are.
-- The list on the left, a little above the chat (left room for a taller chat
-- or a chat addon), growing upward; the icons centered in the upper part of the
-- screen, below the game's error messages (the bottom is often the player's:
-- action bars, cooldown and spell bars).
TrackerUI.LIST_X, TrackerUI.LIST_Y, TrackerUI.LIST_H = 30, 330, 300
TrackerUI.ICONS_Y = -190
function TrackerUI.PlaceDefault(f, key)
	local point, side, height = TrackerUI.Held()
	if key == "listPos" then
		-- its bottom there; growing downward: its top where a list of LIST_H would end
		local y = height == "TOP" and TrackerUI.LIST_Y + TrackerUI.LIST_H or TrackerUI.LIST_Y
		f:SetPoint(height .. "LEFT", UIParent, "BOTTOMLEFT", TrackerUI.LIST_X, y)
	else
		f:SetPoint(point, UIParent, "TOP", 0, TrackerUI.ICONS_Y)
	end
end

function TrackerUI.Place()
	local f = TrackerUI.frame
	if not f then return end
	local key = PosKey()
	local dock = TrackerUI.Dock()
	if f.dragging then
		-- under the cursor: left alone, unless it goes elsewhere (the icons'
		-- place to the list's or back, beside the auction house or no
		-- longer), where the drag ends, nothing saved
		if TrackerUI.placed == key and (dock or false) == (TrackerUI.docked or false) then return end
		TrackerUI.EndDrag(f)
	end
	if TrackerUI.placed and TrackerUI.placed ~= key then
		-- once drawn, what follows it is placed again (Switched)
		f.switched, f.lastHeight = true, nil
	end
	TrackerUI.placed = key
	f:ClearAllPoints()
	TrackerUI.docked = dock
	if dock then
		f:SetParent(UIParent)
		-- where it was dragged last beside it, else on its right
		local off = (ns.settings.dockOffsets or {}).auction
		f:SetPoint("TOPLEFT", dock, "TOPRIGHT", off and off[1] or 4, off and off[2] or 0)
		TrackerUI.UpdateShown()
	else
		f:SetParent(UIParent)
		local pos = ns.settings[key]
		if not pos and ns.fromSheet and key == SheetKey() then pos = FromSheet() end
		if pos then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
		else TrackerUI.PlaceDefault(f, key) end
		TrackerUI.UpdateShown()
	end
	TrackerUI.SyncMover()
	W.FitBorders() -- its scale may have changed
	TrackerUI.SyncStrata()
	if ns.RowClicks and not ns.InCombat() then ns.RowClicks.Update() end
	if ns.Rebuff and ns.Rebuff.Docked() then ns.Rebuff.Place() end
end

-- Drawn at its other place: held by today's point there, should the setting that
-- gives it have changed since.
local function Switched(f)
	if not f.switched or ns.InCombat() then return end
	f.switched = nil
	TrackerUI.KeepPlace()
end

-- Hidden in combat (option), beside the auction house too: a buff put back there would
-- not show. Until the auras are read again after it (EndFight). Not while
-- preparing: its counts in the bags stay right in a fight.
function TrackerUI.HiddenForFight()
	return (ns.Look().hideInCombat and (TrackerUI.fighting or ns.InCombat()) and not ns.Presets.Preparing()) and true or false
end

-- Hidden without an active preset (but its raid buffs: Show without active
-- preset, Raid buffs tab), and in combat (option); shown otherwise. Returns
-- whether it is shown.
function TrackerUI.UpdateShown(p)
	local f = TrackerUI.frame
	if not f then return false end
	-- preparing: its preset, even without an active one (a bank character)
	if p == nil then p = ns.Presets.Preparing() or ns.Presets.Active() end
	local want = true
	local anyway = ns.ConfigUI.SettingsOpen() or TrackerUI.ShownToMove()
	if not p and not TrackerUI.raidOnly and not anyway then want = false end
	if TrackerUI.allUp and not anyway then want = false end
	if ns.TrackerHidden() then want = false end -- hidden on this character
	if TrackerUI.HiddenForFight() then want = false end
	if want ~= (f:IsShown() and true or false) then
		f:SetShown(want)
		-- the rebuff button docked to it: placed again from its new state
		if ns.Rebuff and ns.Rebuff.Docked() then ns.Rebuff.Place() end
	end
	return want
end

-- Colors, border, width and title from the Settings tab.
local ConfigPreview = function() if ns.ConfigUI and ns.ConfigUI.RefreshPreviews then ns.ConfigUI.RefreshPreviews() end end
-- prep: the tracker while preparing (its own background color, see
-- Background; its title, the Stop preparing way out). Light mode: its accent
-- along the top says the mode. Compact: the icons alone, else the title.
local function Compact(look, prep) return look.compact and not prep and true or false end
local function ShowTitle(f, look, prep) return not Compact(look, prep) end
-- Preparing: the usual color when the player changed it, else a darker
-- default (ns.PREP_BG).
local function Background(look, prep)
	if not prep then return look.bg end
	for i, v in ipairs(ns.LOOK_DEFAULTS.bg) do
		if look.bg[i] ~= v then return look.bg end
	end
	return ns.PREP_BG
end
TrackerUI.Background = Background
-- The transparent rim of the list's border (UI-Tooltip-Border, edgeSize 12):
-- allowed past the screen's edge, the border itself against it.
TrackerUI.RIM = 2
local function ApplyFrameLook(f, look, prep)
	prep = prep and true or false
	local compact = Compact(look, prep)
	f.lookPrep, f.lookLight, f.lookCompact = prep, f.light == "on", compact
	-- the tracker (not its preview): compact or EllesmereUI's panel, no rim
	if f == TrackerUI.frame then
		local rim = (compact or f.skinBg) and 0 or TrackerUI.RIM
		if rim ~= (f.rim or 0) and f.SetClampRectInsets then f:SetClampRectInsets(rim, -rim, -rim, rim) end
		f.rim = rim
		-- the rebuff button's lock follows the form (Rebuff.Locked): its mark, once drawn
		if f.lockForm ~= nil and f.lockForm ~= compact and ns.Rebuff and ns.Rebuff.SyncLock then C_Timer.After(0, ns.Rebuff.SyncLock) end
		f.lockForm = compact
	end
	if f.skinBg then f.skinBg:SetShown(not compact) end
	if f.SetBackdrop and (f.skinBg or compact) then
		-- EllesmereUI look: its panel behind, this backdrop transparent
		f:SetBackdropColor(0, 0, 0, 0)
		f:SetBackdropBorderColor(0, 0, 0, 0)
	elseif f.SetBackdrop then
		f:SetBackdropColor(unpack(Background(look, prep)))
		f:SetBackdropBorderColor(unpack(look.border))
	end
	f:SetWidth(Width())
	f.content:SetWidth(Inner())
	f.footer:SetWidth(Inner())
	for _, row in ipairs(f.rows) do row.layoutKey = nil end -- laid out again
	f.mouseKey = nil
	local title = ShowTitle(f, look, prep)
	f.title:SetShown(title)
	f.titleIcon:SetShown(title)
	f.gear:SetShown(title)
	if f.titleHit then f.titleHit:SetShown(title) end
	if f.titleArrow then f.titleArrow:SetShown(title) end
end

-- The lines under the title block (the name, and "forced" when it is),
-- from the frame's left edge: the title is indented by the preset's icon.
-- Returns the title block's height.
local function PlaceContent(f, look, sub, prep)
	local title = ShowTitle(f, look, prep)
	DrawLight(f, title)
	local hasSub = title and sub ~= nil and sub ~= ""
	f.sub:SetShown(hasSub)
	f.content:ClearAllPoints()
	if Compact(look, prep) then
		f.content:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
		return 0
	end
	if not title then
		f.content:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -PAD)
		return 0
	end
	f.content:SetPoint("TOPLEFT", hasSub and f.sub or f.title, "BOTTOMLEFT", -18, -8)
	return 14 + (hasSub and 14 or 0) + 8
end

-- Another panel in the tracker's colors and border (the Craft or buy
-- window): the Settings tab's look, or EllesmereUI's panel behind it.
function TrackerUI.PaintLike(f)
	if not f.SetBackdrop then return end
	if f.skinBg then
		f:SetBackdropColor(0, 0, 0, 0)
		f:SetBackdropBorderColor(0, 0, 0, 0)
		return
	end
	local look = ns.Look()
	f:SetBackdropColor(unpack(Background(look, ns.Presets.Preparing() ~= nil)))
	f:SetBackdropBorderColor(unpack(look.border))
end

function TrackerUI.ApplyLook()
	local f = TrackerUI.frame
	if not f then return end
	local look = ns.Look()
	ApplyFrameLook(f, look, ns.Presets.Preparing() ~= nil)
	f:SetScale(look.scale or 1)
	W.FitBorders()
	TrackerUI.Refresh()
	if ConfigPreview then ConfigPreview() end
end

-- Lines worth showing with "Only show missing buffs".
local DUE_STATES = { missing = true, low = true, other = true, notwanted = true, healthstone = true }

-- A line: icon, name, time on the right. Compact: the icon alone, its texts
-- as large as it allows.
-- Preparing: one line per consumable in three columns: name, "12/20",
-- where the rest comes from; the tracker widened by that last column only,
-- as wide as its longest text (TrackerUI.howWidth, TrackerUI.minWidth).
-- The count's column too fits its longest one (TrackerUI.countWidth).
local COUNT_W, HOW_GAP, NAME_GAP = 40, 8, 6

-- A line's name stops before the text on its right, as wide as that one is
-- written (cut with "..."); no text there: the whole line. grow: only when
-- the text needs more room than it has (the timers, each second).
local function FitName(row, grow)
	local w = W.TextWidth(row.right)
	if w > 0 then w = w + NAME_GAP end
	if row.rightRoom and (row.rightRoom == w or grow and w < row.rightRoom) then return end
	row.rightRoom = w
	row.name:SetPoint("RIGHT", row, "RIGHT", -w, 0)
end

-- The time's letters, for an icon of that size; under it, it takes 2 px more.
local function TimeFont(size) return math.max(8, math.floor(size * 0.4 + 0.5)) end
local function FitFont(fs, size)
	if not (fs.GetFont and fs.SetFont) then return end
	local font = fs:GetFont()
	if font then fs:SetFont(font, size, "OUTLINE") end
end

local function LayoutRow(row, look)
	local howW, countW, compact = TrackerUI.howWidth or 0, TrackerUI.countWidth or COUNT_W, look.compact
	local key = compact and ("compact" .. look.compactSize .. look.compactTime) or (row.prepCols and ("prep" .. howW .. "/" .. countW) or "list")
	row.sub:SetShown(row.prepCols and not compact and true or false)
	if row.layoutKey == key then return end
	row.layoutKey, row.rightRoom = key, nil
	row.icon:ClearAllPoints()
	row.right:ClearAllPoints()
	row.name:ClearAllPoints()
	row.sub:ClearAllPoints()
	row.right:SetShown(not compact)
	row.name:SetShown(not compact)
	row.over:SetShown(compact and true or false)
	if compact then
		local size = look.compactSize
		row:SetSize(size, size)
		row.icon:SetSize(size, size)
		row.icon:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
		row.time:ClearAllPoints()
		if look.compactTime == "under" then row.time:SetPoint("TOP", row.icon, "BOTTOM", 0, -1)
		else row.time:SetPoint("CENTER", row.icon, "CENTER", 0, 0) end
		row.hand:SetSize(math.floor(size * 0.4), math.floor(size * 0.4))
		local small = math.max(8, math.floor(size * 0.34 + 0.5))
		FitFont(row.time, TimeFont(size)); FitFont(row.slot, small); FitFont(row.stock, small)
	else
		row:SetSize(Inner(), ROW_HEIGHT)
		row.icon:SetSize(ICON, ICON)
		row.icon:SetPoint("LEFT", 0, 0)
		row.name:SetPoint("LEFT", row.icon, "RIGHT", 5, 0)
		row.name:SetJustifyH("LEFT")
		row.right:SetJustifyH("RIGHT")
		if row.prepCols then
			row.sub:SetPoint("LEFT", row, "RIGHT", -howW, 0)
			row.sub:SetPoint("RIGHT", row, "RIGHT", 0, 0)
			row.right:SetPoint("RIGHT", row, "RIGHT", -howW - (howW > 0 and HOW_GAP or 0), 0)
			row.name:SetPoint("RIGHT", row, "RIGHT", -howW - (howW > 0 and HOW_GAP or 0) - countW, 0)
		else
			row.right:SetPoint("RIGHT", row, "RIGHT", 0, 0) -- the name: FitName
		end
	end
end

-- Compact: the place of each icon, from the grid's top left corner (x, y
-- downwards), then the grid's width and height. groups: how many icons in each,
-- a group starts a new row, or a new column. An incomplete one keeps to the side
-- the icons start from, or to the middle when centered.
function TrackerUI.Grid(groups, look)
	local size, per = look.compactSize, math.max(1, look.compactPerLine)
	local gapX, gapY = look.compactGap, look.compactGap
	local stepX = size + gapX
	local stepY = size + (look.compactTime == "under" and TimeFont(size) + 2 or 0) + gapY
	local first, second = TrackerUI.Direction(look)
	local lines, longest = {}, 0
	for _, n in ipairs(groups) do
		while n > 0 do
			local k = math.min(n, per)
			lines[#lines + 1], longest, n = k, math.max(longest, k), n - k
		end
	end
	if #lines == 0 then return {}, 0, 0 end
	local spots = {}
	if TrackerUI.ByColumn(look) then
		for l, k in ipairs(lines) do
			local x = (second == "left" and #lines - l or l - 1) * stepX
			for i = 1, k do spots[#spots + 1] = { x, (first == "up" and longest - i or i - 1) * stepY } end
		end
		return spots, #lines * stepX - gapX, longest * stepY - gapY
	end
	for l, k in ipairs(lines) do
		local y = (second == "up" and #lines - l or l - 1) * stepY
		local shift = first == "center" and math.floor((longest - k) * stepX / 2) or 0
		for i = 1, k do spots[#spots + 1] = { first == "left" and (longest - i) * stepX or shift + (i - 1) * stepX, y } end
	end
	return spots, longest * stepX - gapX, #lines * stepY - gapY
end

-- Places the slots in a list or, compact, in a grid; returns the content's
-- height, and its width when compact.
local function Layout(f, slots, look)
	if look.compact then
		local groups, shown = { 0 }, {}
		for i, d in ipairs(slots) do
			local row = f.rows[i]
			LayoutRow(row, look)
			if HEADERS[d] then
				row:Hide()
				groups[#groups + 1] = 0
			else
				shown[#shown + 1] = row
				groups[#groups] = groups[#groups] + 1
			end
		end
		local spots, width, height = TrackerUI.Grid(groups, look)
		for i, row in ipairs(shown) do
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", f.content, "TOPLEFT", spots[i][1], -spots[i][2])
		end
		return height, width
	end
	local y = 0
	for i in ipairs(slots) do
		local row = f.rows[i]
		LayoutRow(row, look)
		if not row.prepCols then FitName(row) end
		row:ClearAllPoints()
		row:SetWidth(Inner())
		row:SetPoint("TOPLEFT", f.content, "TOPLEFT", 0, -y)
		y = y + ROW_HEIGHT
	end
	return y
end

-- Whether the character is in a capital city (shopping line there only).
local CAPITALS = {
	[1453] = true, [1454] = true, [1455] = true, [1456] = true, [1457] = true, [1458] = true, -- classic ids
	[84] = true, [85] = true, [87] = true, [88] = true, [89] = true, [90] = true,             -- modern ids
}
function TrackerUI.InCapital()
	for key in pairs(ns.Context.places or {}) do
		local id = tonumber(key:match("^map:(%d+)$"))
		if id and CAPITALS[id] then return true end
	end
	return false
end

-- A line being prepared: where the missing ones come from, short ("16 Chat,
-- 4 buy"); the tooltip says it in full.
local HOW_COLORS = { bank = ORANGE, mail = ORANGE, extra = ORANGE, here = GREEN, alt = ORANGE, get = RED, ask = "8888ff", farm = "8888ff" }
local function PrepHow(d)
	local parts = {}
	for _, h in ipairs(d.how) do parts[#parts + 1] = W.Color(HOW_COLORS[h[2]] or GREY, h[3] or h[1]) end
	return table.concat(parts, W.Color(GREY, ", "))
end

-- The count of a line being prepared, colored by the hardest part of what
-- is missing: green all in the bags, orange all yours elsewhere (bank,
-- mail, another character), blue to farm or to ask for, red to buy.
local HOW_RANK = { get = 3, ask = 2, farm = 2 }
function TrackerUI.PrepCountColor(d)
	if d.need <= 0 then return GREEN end
	local worst, worstRank = nil, 0
	for _, h in ipairs(d.how or {}) do
		local rank = HOW_RANK[h[2]] or 1
		if rank > worstRank then worst, worstRank = h[2], rank end
	end
	if worstRank == 0 then return RED end -- missing, nowhere known
	return worstRank >= 2 and HOW_COLORS[worst] or ORANGE
end

local function HandText(d) return d.entry.slot == "oh" and L["OH"] or L["MH"] end

-- The lines whose text on the right is a count in the bags, not a time.
local COUNT_STATES = { stock = true, unknown = true, missing = true }

-- A line being prepared with its whole count in the bags: discreet, a green
-- tick before the count.
local function PrepDone(d) return d.prep and d.need <= 0 end

-- hideCounts: in a fight, no counts (not preparing's, the shopping list).
local function RowRight(d, now, hideCounts)
	if PrepDone(d) then return TICK_TEXT .. W.Color(GREY, d.bags .. "/" .. d.want) end
	if d.prep then return W.Color(TrackerUI.PrepCountColor(d), d.bags .. "/" .. d.want) end
	if hideCounts and COUNT_STATES[d.state] then return "" end
	if d.state == "stock" or d.state == "unknown" then
		local want = d.entry.want or 0
		return W.Color(d.bags < want and RED or GREY, want > 0 and (d.bags .. "/" .. want) or ("x" .. d.bags))
	end
	if d.state == "missing" then return W.Color(d.bags > 0 and not d.short and GREY or RED, "x" .. d.bags) end
	if d.state == "other" then return W.Color(ORANGE, L["other"]) end
	if d.state == "unfit" then return W.Color(GREY, d.unfit == "empty" and L["no weapon"] or L["not this weapon"]) end
	local left = ns.Tracker.FormatLeft(d.expires, now)
	if left == "" then left = d.expires == 0 and "on" or "?" end
	return W.Color(d.state == "low" and ORANGE or "ffffff", left)
end

-- Compact: the text on the icon, its time left or what is wrong ("" when its
-- grey says it).
local function IconText(d, now)
	if d.state == "other" or d.state == "notwanted" then return W.Color(ORANGE, "!") end
	if d.state == "unfit" then return W.Color(GREY, "-") end
	if d.state ~= "active" and d.state ~= "low" then return "" end
	if d.expires == nil then return "?" end
	return W.Color(d.state == "low" and ORANGE or "ffffff", ns.Tracker.FormatShort(d.expires, now))
end
-- The count in its corner: red with none left, too few for both hands, or, of
-- what leaves no buff, under the count to keep.
local function IconStock(d)
	local few = d.bags <= 0 or d.short or ((d.state == "stock" or d.state == "unknown") and d.bags < (d.entry.want or 0))
	return W.Color(few and RED or "ffffff", d.bags)
end

-- The consumables whose buff is missing with none left in the bags: out of
-- the list, in one line at its bottom (compact: one icon, after the others).
-- Which ones is decided out of combat only (TrackerUI.outKeys): one that runs
-- out in a fight keeps its line until the end of it. Returns the lines left,
-- and that line's data or nil.
local OUT_STATES = { missing = true, other = true }
local OUT_ICON = "Interface\\Icons\\INV_Misc_Bag_08"
function TrackerUI.LineKey(entry) return entry.id .. ":" .. (entry.slot or "") end
local function OutKey(d) return d.id .. ":" .. ((d.entry and d.entry.slot) or "") end
local function OutKeys(rows)
	local keys = {}
	for _, d in ipairs(rows) do
		if OUT_STATES[d.state] and d.bags <= 0 then keys[OutKey(d)] = true end
	end
	return keys
end
local function GroupOut(rows, keys)
	if not keys or not next(keys) then return rows, nil end
	local kept, ids, seen, other = {}, {}, {}, {}
	for _, d in ipairs(rows) do
		if d.state == "other" then other[d.id] = true end
		if not keys[OutKey(d)] then
			kept[#kept + 1] = d
		elseif not seen[d.id] then -- a stone for both hands: once
			seen[d.id] = true
			ids[#ids + 1] = d.id
		end
	end
	return kept, #ids > 0 and { out = true, ids = ids, other = other } or nil
end

-- A weapon enchant on a hand: one line for it, its own. Those it covers (the
-- preset's other stones for that hand) have none while it is on.
local function HandKey(d) return d.c.k .. ":" .. (d.entry.slot or "mh") end
local function OnePerHand(rows)
	local covered, on = false, {}
	for _, d in ipairs(rows) do
		if d.c and ns.Catalog.WEAPON_KINDS[d.c.k] then
			if d.via then covered = true
			elseif d.state == "active" or d.state == "low" then on[HandKey(d)] = d.id end
		end
	end
	if not covered then return rows end
	local kept = {}
	for _, d in ipairs(rows) do
		if not (d.via and ns.Catalog.WEAPON_KINDS[d.c.k] and on[HandKey(d)] == d.via) then kept[#kept + 1] = d end
	end
	return kept
end

-- In light mode, the consumables not marked Light: out of the list too, in
-- one line under it (grey lines passed for those out of stock). Only those
-- the rebuff button could use (ns.Tracker.GivesBuff). Returns the lines left, and that line's
-- data or nil.
local function GroupOthers(rows, light)
	if not light then return rows, nil end
	local kept, others, seen, n = {}, {}, {}, 0
	for _, d in ipairs(rows) do
		if not (d.notLight and ns.Tracker.GivesBuff(d.c)) then
			kept[#kept + 1] = d
		else
			others[#others + 1] = d
			if not seen[d.id] then seen[d.id], n = true, n + 1 end -- a stone for both hands: once
		end
	end
	return kept, #others > 0 and { others = others, n = n } or nil
end

-- "N not in light mode": each one with its time left or its count, a stone for
-- both hands a line each.
function TrackerUI.OthersLines(d, most)
	W.TipList(GameTooltip, d.others, function(o)
		GameTooltip:AddDoubleLine(W.IconName(o.id) .. (o.mark and W.Color(GREY, " " .. HandText(o)) or ""), RowRight(o, GetTime(), TrackerUI.fighting), 1, 1, 1, 1, 1, 1)
	end, most)
	GameTooltip:AddLine(L["The rebuff button leaves them until you are back in normal mode."], 0.7, 0.7, 0.7, true)
end
function TrackerUI.OthersTooltip(owner, d)
	W.TipOpen(owner)
	GameTooltip:SetText(L["%d not in light mode"]:format(d.n))
	TrackerUI.OthersLines(d)
	W.TipShow()
end

-- The line of what the rebuff button uses next (option): lit, or pale while it
-- waits. Compact: a glow around its icon, under its texts. Not gold (the mouse
-- over), blue (preparing) nor orange (about to fade).
-- A list: the line outlined, a light band in it. Light mode on: its teal.
local MARKS = { next = { 0.3, 1, 0.3, 0.16, 0.9 }, wait = { 0.75, 0.75, 0.75, 0.08, 0.5 }, -- color, band, outline
	light = { LIGHT_RGB[1], LIGHT_RGB[2], LIGHT_RGB[3], 0.16, 0.9 } }
local function MarkRow(row, tone, look, light)
	if not tone then
		if row.nextLine then row.nextLine:Hide(); row.nextGlow:Hide(); row.nextBorder:Hide() end
		return
	end
	if not row.nextLine then
		row.nextLine = row:CreateTexture(nil, "BACKGROUND")
		row.nextLine:SetAllPoints(row)
		row.nextBorder = CreateFrame("Frame", nil, row)
		row.nextBorder:SetAllPoints(row)
		W.PixelBorder(row.nextBorder, 1, 1, 1, 1)
		row.nextGlow = row.over:CreateTexture(nil, "ARTWORK")
		row.nextGlow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
		row.nextGlow:SetBlendMode("ADD")
		row.nextGlow:SetPoint("CENTER", row.icon, "CENTER", 0, 0)
	end
	local c, compact = MARKS[light and tone == "next" and "light" or tone], look.compact and true or false
	row.nextLine:SetColorTexture(c[1], c[2], c[3], c[4])
	row.nextBorder:SetBackdropBorderColor(c[1], c[2], c[3], c[5])
	row.nextGlow:SetVertexColor(c[1], c[2], c[3])
	row.nextGlow:SetAlpha(tone == "wait" and 0.6 or 1)
	row.nextGlow:SetSize(look.compactSize * 1.9, look.compactSize * 1.9) -- its ring is half its texture
	row.nextTone = tone
	row.nextLine:SetShown(not compact)
	row.nextBorder:SetShown(not compact)
	row.nextGlow:SetShown(compact)
end

-- The sweep over a line's icon: the cooldown of what the rebuff button uses
-- next while it runs, or what it waits for (f.recharge, its line only), the wait for
-- the buff of the meal in progress (row.meal, Rebuff.meal: the food's own line), else
-- its buff's time left (row.buffStart, row.buffLength: compact, as its option says),
-- else none.
-- That buff late: "0s" that long at most, then the line as usual.
local LATE = 2
local function MealWait(row, now) return row.meal ~= nil and now < row.meal.ends + LATE end
local function Sweep(f, row)
	local start, length, cooldown = row.buffStart, row.buffLength, false
	local cool, mark = f.recharge, ns.Rebuff.marked
	if cool and mark and type(row.data) == "table" and GetTime() < cool[1] + cool[2] and ns.Rebuff.MarkOf(row.data) == mark then
		start, length, cooldown = cool[1], cool[2], true
	elseif MealWait(row, GetTime()) then
		start, length, cooldown = row.meal.since, row.meal.ends - row.meal.since, true
	end
	if not start then
		if row.cdStart then
			row.cdStart, row.cdDuration = nil, nil
			if row.cd.Clear then row.cd:Clear() end
			row.cd:Hide()
		end
		return
	end
	if row.cdStart ~= start or row.cdDuration ~= length then
		row.cdStart, row.cdDuration = start, length
		-- a cooldown clears as it goes, a buff's time left darkens
		if row.cd.SetReverse then row.cd:SetReverse(not cooldown) end
		row.cd:SetCooldown(start, length)
	end
	row.cd:Show()
end

-- From Rebuff.UpdateCooldown: what is next recharges (its cooldown, the global
-- one) or waits (a stone's cast, a meal's or a drink's buff), or not (0). Over, the tracker's Tick puts the time left back.
function TrackerUI.SetRecharge(start, length)
	local f = TrackerUI.frame
	if not f then return end
	local cool = f.recharge
	if not (start > 0 and length > 0 and GetTime() < start + length) then
		if not cool then return end
		f.recharge = nil
	else
		if cool and cool[1] == start and cool[2] == length then return end
		f.recharge = { start, length }
	end
	for _, row in ipairs(f.rows) do if row:IsShown() then Sweep(f, row) end end
end

-- A line's time, as Draw writes it; the meal in progress: the time until its
-- buff, pale; row.word: why it waits, in a word.
local function TimeText(f, row, now)
	local d, compact = row.data, f.lookCompact
	if MealWait(row, now) then return W.Color("b0b0b0", ns.Tracker.FormatShort(row.meal.ends, now)) end
	if row.word then return row.word end
	if compact then return IconText(d, now) end
	return d.raid and RaidRight(d, now) or RowRight(d, now, TrackerUI.fighting)
end
local function WriteTime(f, row, now)
	local text = TimeText(f, row, now)
	if text == row.rightText then return end
	row.rightText = text
	;(f.lookCompact and row.time or row.right):SetText(text)
	if row.layoutKey == "list" then FitName(row, true) end
end

-- Why the outlined line waits, in a word; on an icon in smaller letters when it is
-- too wide for it, not at all when they would be too small.
local WORD_MIN = 8
local function MarkWord(f, row, mark)
	local word = ns.Rebuff.StateWord(mark.action, mark.why, f.lookCompact)
	if not (word and f.lookCompact) then return word end
	local full, room = TimeFont(ns.Look().compactSize), tonumber(row.icon:GetWidth()) or 0
	FitFont(row.time, full)
	row.time:SetText(word)
	row.rightText = nil -- written again by Highlight
	local width = W.TextWidth(row.time)
	if width > room then
		row.wordFont = true
		FitFont(row.time, math.max(WORD_MIN, math.floor(full * room / width)))
		width = W.TextWidth(row.time)
	end
	return width <= room and word or nil
end
-- The time's letters again, the word gone.
local function TimeFontBack(row)
	if not row.wordFont then return end
	row.wordFont = nil
	FitFont(row.time, TimeFont(ns.Look().compactSize))
end

-- From Rebuff.marked and Rebuff.meal, worked out by the button's refresh. redrawn: the lines
-- may have changed places. Never in combat: its start takes the mark away.
function TrackerUI.Highlight(redrawn)
	local f = TrackerUI.frame
	if not f then return end
	local fight = ns.InCombat()
	local mark = not fight and ns.Rebuff.marked or nil
	local meal = not fight and ns.Rebuff.meal or nil
	local shown = (mark or meal) and (mark and mark.key .. mark.tone .. (ns.Rebuff.StateWord(mark.action, mark.why) or "") or "")
		.. (meal and " " .. meal.id .. " " .. meal.since or "") or nil
	if f.markShown == shown and not (redrawn and shown) then return end
	f.markShown = shown
	for _, row in ipairs(f.rows) do
		local of = shown and row.data and ns.Rebuff.MarkOf(row.data)
		MarkRow(row, of and of.tone, ns.Look(), f.light == "on")
		if row.data and row:IsShown() then
			local eaten = meal and row.data.id == meal.id and not row.data.raid and meal or nil
			-- its time while it counts down, the word after
			local word = of and not (eaten and GetTime() < eaten.ends + LATE) and MarkWord(f, row, mark) or nil
			if not word then TimeFontBack(row) end
			if word or eaten or row.word or row.meal or not row.rightText then
				row.word, row.meal = word, eaten
				WriteTime(f, row, GetTime())
			end
			Sweep(f, row)
		else
			row.word, row.meal = nil, nil
			TimeFontBack(row)
		end
	end
end

-- A fight begins: the counts go, once; the redraw at its end writes them
-- back. A tracker not drawn now may hold an old grouping: none in this fight.
-- The raid buffs' section goes too: one redraw, only when it shows.
-- Hidden in combat (option): only that, nothing is redrawn.
function TrackerUI.StartFight()
	TrackerUI.fighting = true
	TrackerUI.lastFight = { redraws = 0, total = 0, max = 0, start = GetTime() }
	ns.Rebuff.marked, ns.Rebuff.meal = nil, nil
	TrackerUI.Highlight()
	local f = TrackerUI.frame
	if f.dragging then f:GetScript("OnDragStop")(f) end -- its overlay goes: dropped here
	if f.mover:IsShown() then
		f.mover:Hide()
		TrackerUI.UpdateShown() -- shown only to be moved: no longer
	end
	if not f:IsVisible() then TrackerUI.outKeys = nil end
	if TrackerUI.HiddenForFight() then TrackerUI.UpdateShown() return end
	if not f:IsVisible() then return end
	local raidShown = false
	for _, row in ipairs(f.rows) do
		local d = row.data
		if d and d.raid and row:IsShown() then raidShown = true end
		if f.lookCompact then
			row.stock:SetText("")
		elseif d and not d.raid and not d.prep and COUNT_STATES[d.state] and row:IsShown() then
			row.rightText = ""
			row.right:SetText("")
			if row.layoutKey == "list" then FitName(row) end
		end
	end
	if raidShown then TrackerUI.Refresh() end
end

-- A fight ends: the weapons and the auras read at once, then the tracker drawn
-- from them, never from what was known before the fight. Hidden in it and the
-- auras not readable yet: it waits for them, a moment at most once out of
-- combat (they may stay restricted there). Another fight ends the wait.
local READ_AGAIN = 0.3
local function EndFight(retried)
	ns.Tracker.ReadHands()
	ns.Tracker.Snapshot()
	local inCombat = ns.InCombat()
	if TrackerUI.HiddenForFight() and (inCombat or (ns.Tracker.snapshot.restricted and not retried)) then
		local fight = TrackerUI.lastFight
		C_Timer.After(READ_AGAIN, function()
			if TrackerUI.fighting and TrackerUI.lastFight == fight then ns.SafeCall("end of the fight", EndFight, not inCombat) end
		end)
		return
	end
	TrackerUI.fighting = false
	TrackerUI.Refresh() -- the counts back, those out of stock grouped
	-- after a wait: the rebuff button, left as it was until then
	if retried ~= nil and ns.Rebuff then ns.Rebuff.Refresh(); ns.Rebuff.Place() end
end

-- Fills a tracker frame (the real one or the preview): title, the lines
-- (consumables, then f.outOfStock: the line of those with none left, and
-- f.notInMode: in light mode, the line of those not marked Light, then the
-- raid buffs under a header), the shopping line;
-- sets and returns its height.
-- An empty tracker still says why: no preset, no consumable in it, or (only
-- what needs a refresh) all buffs up.
local EMPTY = {
	setup = { L["No preset yet: click to set one up"], GOLD, "Interface\\Icons\\INV_Potion_62" },
	nopreset = { L["No active preset here"], GREY, "Interface\\Icons\\INV_Misc_QuestionMark" },
	noitems = { L["No consumable in this preset"], GREY, "Interface\\Icons\\INV_Misc_QuestionMark" },
	nobuff = { L["No buff to follow in this preset"], GREY, "Interface\\Icons\\INV_Misc_QuestionMark" },
	allup = { L["All buffs up"], GREEN, "Interface\\RaidFrame\\ReadyCheck-Ready" },
	prepnone = { L["Nothing to keep: set the counts in the preset"], GREY, "Interface\\Icons\\INV_Misc_QuestionMark" },
}

-- Preparing at the auction house: the tracker's height left, above the Craft
-- or buy window when it is under it (nil: no limit, the lines set in the
-- settings). Moved by the player: whatever its place, only the bottom of the
-- screen counts. At its default place, with that window: the two go down a
-- little under the auction house at most.
local AH_TABS = 30 -- the auction house's tabs, under its frame
local AH_BELOW = 60 -- how far under those tabs the two may go
local SCREEN_MARGIN = 10 -- kept free at the bottom of the screen
function TrackerUI.PrepMaxHeight(f)
	if not ns.Auction.IsOpen() then return nil end
	local craft, ah = ns.CraftUI and ns.CraftUI.Docked(), TrackerUI.docked
	local moved = not ah or (ns.settings.dockOffsets or {}).auction ~= nil
	if not moved and not craft then return nil end
	-- held by its bottom or its middle (no auction house window to sit beside):
	-- its top follows its height, nothing to measure from
	if not ah and (select(3, TrackerUI.Held()) ~= "TOP" or not ns.settings[PosKey()]) then return nil end
	local top = tonumber(f:GetTop())
	if not top then return nil end
	local fs = tonumber(f:GetEffectiveScale()) or 1
	local lowest = SCREEN_MARGIN * (tonumber(UIParent:GetEffectiveScale()) or 1)
	if not moved then
		local bottom = tonumber(ah:GetBottom())
		if not bottom then return nil end
		lowest = math.max(lowest, (bottom - AH_TABS - AH_BELOW) * (tonumber(ah:GetEffectiveScale()) or 1))
	end
	local under = craft and ((tonumber(craft:GetHeight()) or 0) + 6) * (tonumber(craft:GetEffectiveScale()) or 1) or 0
	return (top * fs - lowest - under) / fs
end

-- The lines that fit maxH and maxLines (the header kept, a line saying how
-- many are shown), from TrackerUI.prepOffset; the mouse wheel scrolls them,
-- a bar on the right shows where. Returns the slots, and { offset, room,
-- lines, header } when scrolled.
local function FitLines(f, slots, maxH, fixed, maxLines)
	local header = slots[1] == "consheader" and 1 or 0
	local fits = maxH and math.floor((maxH - fixed) / ROW_HEIGHT) or math.huge
	if maxLines then fits = math.min(fits, header + maxLines + 1) end
	local lines = #slots - header
	local room = math.max(fits - header - 1, 4) -- one line for the count, at least 4 shown
	if lines <= room + 1 then
		TrackerUI.prepOffset = 0
		return slots, nil
	end
	local offset = math.max(0, math.min(TrackerUI.prepOffset or 0, lines - room))
	TrackerUI.prepOffset = offset
	local out = header == 1 and { "consheader" } or {}
	for i = header + offset + 1, header + offset + room do out[#out + 1] = slots[i] end
	out[#out + 1] = W.Color(GREY, L["%d-%d of %d"]:format(offset + 1, offset + room, lines))
	return out, { offset = offset, room = room, lines = lines, header = header }
end

-- The scroll bar on the right of the lines: its thumb as tall as the part
-- shown, where it is; a click on the bar goes there.
local function DrawScrollBar(f, info)
	if not f.scrollBar then
		f.scrollBar = W.LineBar(f, function(offset)
			TrackerUI.prepOffset = offset
			TrackerUI.Refresh()
		end)
	end
	local bar = f.scrollBar
	if not info then return bar:Hide() end
	local h = info.room * ROW_HEIGHT
	bar:ClearAllPoints()
	-- at the frame's right edge, in its margin (the where-from column ends
	-- at the lines' right)
	local width = tonumber(f:GetWidth()) or Width()
	bar:SetPoint("TOPRIGHT", f.content, "TOPLEFT", width - PAD - 2, -info.header * ROW_HEIGHT)
	bar:Set(info, h)
end

-- Preparing: the summary's line, over the whole width; under it Stop
-- preparing and, at the bottom right, the list. The tracker is
-- widened to hold them (DrawPreparing).
local SUMMARY_H, BUTTON_GAP = 16, 6
local function PrepText(action)
	return PREPARE_ICON .. (action == "stop" and W.Color(PREP_ACCENT, L["Stop preparing"]) or L["Prepare"])
end

local function Draw(f, title, sub, rows, raid, shopText, look, now, empty, icon, action, maxH, maxLines)
	f.title:SetText(title)
	-- preparing: its background and title, its color along the top and
	-- behind its tag
	local preparing = action == "stop"
	local light = f.light == "on"
	if f == TrackerUI.frame and (f.lookPrep ~= preparing or f.lookLight ~= light or f.lookCompact ~= Compact(look, preparing)) then ApplyFrameLook(f, look, preparing) end
	local titleH = PlaceContent(f, look, sub, preparing)
	TrackerUI.PlaceTitleArrow(f) -- once the title has its width
	f.titleIcon:SetTexture(icon or ns.ICON)
	f.sub:SetText(sub)
	local accent = light and LIGHT_RGB or PREP_RGB
	f.accent:SetColorTexture(accent[1], accent[2], accent[3], 0.9)
	f.accent:SetShown(preparing or (light and not look.compact))
	f.tag:SetShown(preparing and f.sub:IsShown())
	if preparing then
		f.tag:ClearAllPoints()
		f.tag:SetPoint("TOPLEFT", f.sub, "TOPLEFT", -3, 2)
		f.tag:SetSize(math.min((tonumber(f.sub:GetStringWidth()) or 60) + 6, Inner()), (tonumber(f.sub:GetStringHeight()) or 10) + 3)
	end
	local slots = {}
	for _, d in ipairs(rows) do
		if not look.onlyDue or DUE_STATES[d.state] then
			if #slots == 0 then slots[1] = "consheader" end
			slots[#slots + 1] = d
		end
	end
	local raidShown = {}
	for _, d in ipairs(raid) do
		if not look.onlyDue or DUE_STATES[d.state] then raidShown[#raidShown + 1] = d end
	end
	-- those out of stock and those not in light mode: at the end of the
	-- consumables, under their header, before the raid buffs (compact: one
	-- icon, the bag, for both, the raid buffs on their own line); alone above
	-- the raid buffs, they get the consumables' header
	if (f.outOfStock or f.notInMode) and #slots == 0 and #raidShown > 0 then slots[1] = "consheader" end
	if look.compact and (f.outOfStock or f.notInMode) then
		if f.outOfStock then f.outOfStock.light = f.notInMode end
		slots[#slots + 1] = f.outOfStock or f.notInMode
	elseif not look.compact then
		if f.outOfStock then slots[#slots + 1] = f.outOfStock end
		if f.notInMode then slots[#slots + 1] = f.notInMode end
	end
	if #raidShown > 0 then
		slots[#slots + 1] = "header"
		for _, d in ipairs(raidShown) do slots[#slots + 1] = d end
	end
	if #slots == 0 then slots[1] = EMPTY[empty] and empty or "allup" end
	-- preparing: so many lines at most (the setting), and at the auction
	-- house with the Craft or buy window under it, the lines that fit; the
	-- rest a mouse wheel away
	local scrollInfo
	if maxH or maxLines then
		local footerH = action and ((action == "stop" and shopText) and SUMMARY_H or 0) + 22 or 0
		slots, scrollInfo = FitLines(f, slots, maxH, PAD + titleH + PAD - 2 + footerH, maxLines)
	end
	if f.EnableMouseWheel and not ns.InCombat() then f:EnableMouseWheel(scrollInfo ~= nil and not (f == TrackerUI.frame and look.clickThrough)) end
	if scrollInfo and not f.wheel then
		f.wheel = true
		f:SetScript("OnMouseWheel", function(_, delta)
			TrackerUI.prepOffset = math.max(0, (TrackerUI.prepOffset or 0) - delta) -- a line a notch
			TrackerUI.Refresh()
		end)
	end
	if scrollInfo or f.scrollBar then DrawScrollBar(f, scrollInfo) end
	local craft = ns.CraftUI and ns.CraftUI.frame
	local openId = craft and craft:IsShown() and craft.id
	for i, d in ipairs(slots) do
		local row = f.rows[i] or CreateRow(f, i)
		f.rows[i] = row
		row.open:SetShown(openId ~= nil and type(d) == "table" and d.prep and d.id == openId or false)
		row.prepCols = type(d) == "table" and d.prep or false
		row.slot:Hide(); row.hand:Hide() -- shown again on a line that has it
		row.stock:SetText("")
		row.emptyText = nil
		if row.prepCols then row.sub:SetText(PrepHow(d)) end
		if type(d) == "string" then
			row.data, row.timed = nil, nil
			row.empty = EMPTY[d] and d or nil
			row.icon:SetTexture(nil)
			if row.icon.SetDesaturated then row.icon:SetDesaturated(false) end
			row.icon:SetAlpha(1)
			local e = EMPTY[d]
			row.name:SetText(e and W.Color(e[2], e[1]) or W.Color(GOLD, HEADERS[d] or d))
			row.right:SetText("")
			row.rightText = ""
			-- compact: no names, an icon tells it
			if e and look.compact then row.icon:SetTexture(e[3]); row.emptyText = e[1]; row.time:SetText("") end
		elseif d.out or d.others then
			row.data, row.timed, row.empty = d, nil, nil
			local n = d.others and d.n or #d.ids + (d.light and d.light.n or 0)
			row.icon:SetTexture(d.others and LIGHT_ICON or OUT_ICON)
			if row.icon.SetDesaturated then row.icon:SetDesaturated(true) end
			row.icon:SetAlpha(0.6)
			row.name:SetText(W.Color(GREY, (d.others and L["%d not in light mode"] or L["%d out of stock"]):format(n)))
			row.rightText = look.compact and W.Color("c0c0c0", n) or "" -- compact: no names
			;(look.compact and row.time or row.right):SetText(row.rightText)
		elseif d.raid then
			row.data = d
			local fam = ns.RaidBuffs.FAMILIES[d.key]
			row.icon:SetTexture(d.key == "healthstone" and ns.Catalog.Icon(5512) or SpellIcon(d.spellID or (fam and fam.ids[1])))
			local dim = d.state == "missing" or d.state == "surplus" or d.state == "healthstone"
			if row.icon.SetDesaturated then row.icon:SetDesaturated(dim) end
			row.icon:SetAlpha(d.state == "surplus" and 0.35 or (dim and 0.6 or 1))
			local color = (d.state == "notwanted" and ORANGE) or (dim and GREY) or nil
			row.name:SetText(color and W.Color(color, d.label) or d.label)
			row.timed = (d.state == "active" or d.state == "low") and d.expires and d.expires > 0 and "raid" or nil
			row.rightText = look.compact and IconText(d, now) or RaidRight(d, now)
			;(look.compact and row.time or row.right):SetText(row.rightText)
		else
			row.data = d
			local shownId = d.via or d.id
			row.icon:SetTexture(ns.Catalog.Icon(shownId))
			-- preparing: what is left to get in full color, what is complete
			-- faded (its icon keeps its colors)
			local done = PrepDone(d)
			-- a missing one greyed only when every line is shown: with "Only
			-- show missing buffs" all that is shown is to rebuff, grey would
			-- tell nothing apart
			local grey = d.state == "other" or d.state == "unfit"
				or (d.state == "missing" and not d.prep and not look.onlyDue)
			local dim = grey or done
			if row.icon.SetDesaturated then row.icon:SetDesaturated(grey) end
			-- compact: paler with none left to put it back (the last one used in this fight)
			row.icon:SetAlpha(look.compact and OUT_STATES[d.state] and d.bags <= 0 and 0.35 or dim and 0.6 or 1)
			local name = ns.Catalog.Name(shownId)
			if d.coveredBy then name = d.coveredBy end
			-- enchants for both hands: which one, before the name (cut at its end)
			if d.mark then
				local hand = HandText(d)
				name = hand .. " " .. name
				row.slot:SetText(hand)
				row.slot:SetShown(look.compact and true or false)
			end
			local manual = d.entry ~= nil and d.entry.manual == true
			row.hand:SetShown(manual and look.compact and true or false)
			row.name:SetText((manual and HAND_ICON or "")
				.. (d.cache and W.Color(ORANGE, name) or dim and W.Color(GREY, name) or ((d.via or d.coveredBy) and W.Color(GREEN, name) or name)))
			row.timed = not d.prep and d.expires and d.expires > 0 and d.state ~= "other" and "item" or nil
			local noCounts = TrackerUI.fighting and f == TrackerUI.frame
			if look.compact then
				row.rightText = IconText(d, now)
				row.time:SetText(row.rightText)
				if look.compactStock and not noCounts then row.stock:SetText(IconStock(d)) end
			else
				row.rightText = RowRight(d, now, noCounts)
				row.right:SetText(row.rightText)
			end
		end
		-- compact: the swipe of a buff with a known end and duration
		local d2 = type(d) == "table" and d or nil
		local start = look.compact and look.compactSweep and d2 and d2.expires and d2.expires > 0 and d2.duration and (d2.expires - d2.duration)
		row.buffStart, row.buffLength = start or nil, start and d2.duration or nil
		Sweep(f, row)
		row:Show()
	end
	for i = #slots + 1, #f.rows do f.rows[i]:Hide(); f.rows[i].data = nil end
	if f == TrackerUI.frame then TrackerUI.SyncMouse() end
	local contentH, gridW = Layout(f, slots, look)
	if gridW then
		f.prepBtn:Hide()
		f.footer:Hide()
		f:SetSize(gridW, contentH)
		return contentH
	end

	local h = PAD + titleH + contentH + PAD - 2
	if action then
		f.footer:ClearAllPoints()
		f.footer:SetPoint("TOPLEFT", f.content, "TOPLEFT", 0, -contentH - 2)
		f.footer:SetWidth(Inner()) -- as wide as the tracker now (preparing widens it)
		-- preparing: what is ready, the list at the bottom right
		local lineH = 0
		f.listBtn:Hide()
		if action == "stop" and shopText then
			f.footer.text:SetText(W.Color(ORANGE, shopText))
			f.footer.text:ClearAllPoints()
			f.footer.text:SetPoint("TOPLEFT", f.footer, "TOPLEFT", 0, 0)
			f.footer.text:SetPoint("RIGHT", f.footer, "RIGHT", 0, 0)
			f.footer.text:Show()
			lineH = SUMMARY_H
			if TrackerUI.footerList then
				f.listBtn:ClearAllPoints()
				f.listBtn:SetPoint("TOPRIGHT", f.footer, "TOPRIGHT", 0, -lineH - 1)
				f.listBtn:Show()
				-- its names being loaded: the list comes then
				f.listBtn:SetEnabled(not ns.Auction.Loading())
			end
		else
			f.footer.text:SetText("")
			f.footer.text:Hide()
		end
		-- the button: Prepare, or Stop preparing
		f.prepBtn:SetText(PrepText(action))
		f.prepBtn:ClearAllPoints()
		f.prepBtn:SetPoint("TOPLEFT", f.footer, "TOPLEFT", 0, -lineH)
		f.prepBtn:Show()
		f.footer:SetHeight(lineH + 20)
		f.footer:Show()
		h = h + lineH + 22
	else
		f.prepBtn:Hide()
		f.footer:Hide()
	end
	f:SetHeight(h)
	return h
end

-- The shopping line: in the capitals, and at any open bank.
local function ShopShown() return ns.Stock.bankOpen or TrackerUI.InCapital() end

-- What the tracker shows changes with events (auras, bags, presets: a
-- full redraw then) and with time. Time only moves the timers, until a buff
-- turns "low" or ends: the moment of the first such change is kept, and
-- each second until then only the timers' texts are written (Tick). Every
-- addon shares the game's one thread: the second-by-second work is kept
-- to that.
local FULL_EVERY = 15 -- a full redraw at least this often, to be safe
function TrackerUI.NextChange(rows, raid)
	local now, next = GetTime(), math.huge
	local function consider(d)
		if not (d.expires and d.expires > now) then return end
		next = math.min(next, d.expires)
		local lowAt = d.expires - ns.Tracker.RefreshAt({ duration = d.duration })
		if lowAt > now then next = math.min(next, lowAt) end
	end
	for _, d in ipairs(rows) do consider(d) end
	for _, d in ipairs(raid) do consider(d) end
	TrackerUI.nextChange = math.min(next, now + FULL_EVERY)
end

function TrackerUI.Tick()
	local f = TrackerUI.frame
	if not f then return end
	-- preparing: nothing moves with time (the counts change by events)
	if ns.Presets.Preparing() then return end
	if TrackerUI.HiddenForFight() then return end
	local now = GetTime()
	if not TrackerUI.nextChange or now >= TrackerUI.nextChange then return TrackerUI.Refresh() end
	-- hidden (all buffs up, on this character...): nothing to write until then
	if not f:IsVisible() then return end
	if f.recharge and now >= f.recharge[1] + f.recharge[2] then TrackerUI.SetRecharge(0) end
	local over = false
	for _, row in ipairs(f.rows) do
		if row.data and row:IsShown() then
			if row.meal and not MealWait(row, now) then over = true
			elseif row.timed or row.meal then WriteTime(f, row, now) end
		end
	end
	if over then ns.Rebuff.meal = nil; TrackerUI.Highlight(true) end
end

-- A redraw asked for: done once, at the next frame, however many ask.
local refreshPending = false
function TrackerUI.RequestRefresh()
	if refreshPending then return end
	refreshPending = true
	C_Timer.After(0, function()
		refreshPending = false
		ns.SafeCall("tracker redraw", TrackerUI.Refresh)
	end)
end

-- "Shopping: 2 in bank, 3 to get", or nil: what the Prepare button needs.
-- Not worked out again in a fight: the last one of that preset stays.
local shopFor, shopLast
local function ShopText(p, look)
	if ns.InCombat() and p and shopFor == p.id then return shopLast end
	local c = ns.Presets.ShoppingCounts(p)
	local text
	if c.bank + c.mail + c.alt + c.get + c.farm > 0 and ShopShown() then
		local parts = {}
		if c.bank > 0 then parts[#parts + 1] = L["%d in bank"]:format(c.bank) end
		if c.mail > 0 then parts[#parts + 1] = L["%d in mail"]:format(c.mail) end
		if c.alt > 0 then parts[#parts + 1] = L["%d on alts"]:format(c.alt) end
		if c.get > 0 then parts[#parts + 1] = L["%d to get"]:format(c.get) end
		if c.farm > 0 then parts[#parts + 1] = L["%d to farm"]:format(c.farm) end
		text = L["Shopping: %s"]:format(table.concat(parts, ", "))
	end
	shopFor, shopLast = p and p.id, text
	return text
end

-- The redraws of the last fight, counted and timed (/prep perf): few are
-- expected, one every FULL_EVERY seconds and when a buff turns low or ends.
-- { redraws, total, max (ms), start, length (seconds, once over) }
local Redraw
function TrackerUI.Refresh()
	local fight = TrackerUI.lastFight
	if not (fight and not fight.length and debugprofilestop) then return Redraw() end
	local start = debugprofilestop()
	Redraw()
	local ms = debugprofilestop() - start
	fight.redraws, fight.total, fight.max = fight.redraws + 1, fight.total + ms, math.max(fight.max, ms)
end

function Redraw()
	local f = TrackerUI.frame
	if not f then return end
	-- preparing started or stopped, at the auction house or compact: moved in the
	-- same frame as it is drawn
	if (TrackerUI.Dock() or false) ~= (TrackerUI.docked or false) or TrackerUI.placed ~= PosKey() then TrackerUI.Place() end
	TrackerUI.SyncStrata()
	local p, how = ns.Presets.Active()
	local look = ns.Look()
	local prep = ns.Presets.Preparing()
	if prep then
		TrackerUI.outKeys, f.outOfStock = nil, nil -- the shopping list: every line
		f.light, f.notInMode = nil, nil -- it counts every consumable, whatever the mode
		return TrackerUI.DrawPreparing(f, prep, look)
	end
	-- hidden in combat: nothing worked out until its end
	if TrackerUI.HiddenForFight() then TrackerUI.UpdateShown(p or false) return end
	f.light = ns.Presets.HasLight(p) and (ns.Presets.LightMode(p) and "on" or "off") or nil
	f.accent:Hide(); f.tag:Hide() -- preparing's color, also when nothing is drawn
	if f.lookPrep then ApplyFrameLook(f, look, false) end
	if TrackerUI.minWidth then
		TrackerUI.minWidth, TrackerUI.howWidth, TrackerUI.countWidth = nil, nil, nil
		f:SetWidth(Width())
	end
	-- the buffs only: what is only carried (potions, explosives,
	-- healthstones...) is the shopping list's, while preparing
	local all = ns.Tracker.Rows(p)
	local rows = {}
	for _, d in ipairs(all) do
		if d.state ~= "stock" and d.state ~= "unknown" then rows[#rows + 1] = d end
	end
	-- the raid buffs: none in a fight (auras unreadable there, values from
	-- before it would look current); the redraw at its end brings them back
	local fight = TrackerUI.fighting or ns.InCombat()
	local raid = look.showRaid and not fight and ns.RaidBuffs and ns.RaidBuffs.Rows(p) or {}
	TrackerUI.NextChange(rows, raid)
	if not fight then TrackerUI.outKeys = OutKeys(rows) end
	-- "Only show missing buffs" and nothing needs it: hidden (shown with
	-- an "All buffs up" line while the Settings tab is open). What cannot be
	-- put back does not keep it: none left in the bags (as they were before a
	-- fight: one used up in it does not hide the tracker), not marked Light in
	-- light mode; except for a preset forced to Always (below).
	if not fight then
		TrackerUI.noneLeft = {}
		for _, d in ipairs(rows) do if d.bags <= 0 then TrackerUI.noneLeft[d.id] = true end end
	end
	local due = false
	for _, d in ipairs(rows) do
		if DUE_STATES[d.state] and not d.notLight and not TrackerUI.noneLeft[d.id] then due = true break end
	end
	for _, d in ipairs(raid) do if DUE_STATES[d.state] then due = true break end end
	-- raid buffs without a preset (setting): the tracker shows for them
	TrackerUI.raidOnly = not p and #raid > 0
	local lines
	lines, f.notInMode = GroupOthers(rows, f.light == "on")
	lines = OnePerHand(lines)
	lines, f.outOfStock = GroupOut(lines, TrackerUI.outKeys)
	-- a preset forced to Always: its "out of stock" or "not in light mode"
	-- line keeps it on screen (the active ones still hidden)
	local keep = how == "forced" and (f.outOfStock or f.notInMode) and true or false
	TrackerUI.allUp = (p ~= nil or TrackerUI.raidOnly) and look.onlyDue and not due and not keep
	if not TrackerUI.UpdateShown(p or false) or not f:IsVisible() then return end
	local title, sub
	if p then
		title = p.name
		-- the conditions are in the editor; only "forced" is worth a line
		sub = how == "forced" and W.Color(ORANGE, L["always"]) or ""
	else
		title, sub = ns.DISPLAY_NAME, "" -- the line below says there is no preset
	end
	local shopText = not look.compact and ShopText(p, look) or nil -- compact: no Prepare button
	-- "all buffs up" only with a preset
	local icon = ns.ConfigUI and ns.ConfigUI.PresetIcon and ns.ConfigUI.PresetIcon(p) or ns.ICON
	local empty = (not p and #raid == 0 and (#ns.Presets.Mine() == 0 and "setup" or "nopreset")) or ((#rows == 0 and #raid == 0) and (#all == 0 and "noitems" or "nobuff")) or "allup"
	TrackerUI.footerAction = (shopText and p) and "prepare" or nil
	TrackerUI.footerTip = shopText -- what is missing and where, in the button's tooltip
	local h = Draw(f, title, sub, lines, raid, nil, look, GetTime(), empty, icon, TrackerUI.footerAction)
	Switched(f)
	TrackerUI.Highlight(true)
	TrackerUI.SyncMover()
	if ns.RowClicks then ns.RowClicks.Update() end
	-- the rebuff button docked to the tracker follows its size
	if h ~= f.lastHeight or f:GetWidth() ~= f.lastWidth then
		f.lastHeight, f.lastWidth = h, f:GetWidth()
		if ns.Rebuff and ns.Rebuff.Docked() then ns.Rebuff.Place() end
	end
end

-- Preparing a preset (the Prepare button): its consumables with the count in
-- the bags against the count to keep and, under each one missing, where the
-- rest comes from (bank, mail, other characters, to get). Every line shows,
-- "Only show missing buffs" or not; no raid buffs.
function TrackerUI.PrepRows(p)
	local rows = {}
	local forKey = ns.Presets.PreparingFor()
	-- the surplus, told where it can be put away: the bank or the mailbox open
	local extras = {}
	if ns.TransferUI.Kind() then
		for _, item in ipairs(ns.Transfer.ExtraItems({ p = p, forKey = forKey })) do extras[item.id] = item.n end
	end
	for _, r in ipairs(ns.Presets.Shopping(p, forKey)) do
		if (r.want or 0) > 0 then
			local mail = ns.Transfer.HereMail(r, forKey)
			if mail > 0 and ns.Stock.mailOpen then
				local total, extra = ns.Transfer.MailTotal(r.id, mail)
				if extra > 0 then r.mailTotal, r.mailExtra = total, extra end
			end
			local how, extra = ns.Presets.HowToGet(r), extras[r.id]
			if extra then how[#how + 1] = { L["%d past the count to keep"]:format(extra), "extra", L["+%d extra"]:format(extra) } end
			rows[#rows + 1] = { prep = true, id = r.id, bags = r.bags, want = r.want, need = r.need,
				-- in this character's mailbox, in the one's prepared for: when it expires
				mail = mail, theirMail = forKey and r.fromMail or 0,
				how = how, state = r.need > 0 and "missing" or "active" }
		end
	end
	return rows
end

-- A Juju in the preset and no Cache of Mau'ari in the bags: it could not be
-- used. Not for another character: its bags are not known to hold one or not.
function TrackerUI.CacheMissing(p)
	return not ns.Presets.PreparingFor() and ns.Stock.CacheMissing(p)
end

-- Its line: as a consumable's, 0/1 and where it is.
function TrackerUI.CacheRow(p)
	if not TrackerUI.CacheMissing(p) then return nil end
	local where, how = ns.Stock.CacheWhere(), nil
	if where == "bank" then how = { L["%d from the bank"]:format(1), "bank", L["%d bank"]:format(1) }
	elseif where == "unknown" then how = { L["Not in the bags; the bank has not been read: open it once."], "bank", L["bank?"] }
	else how = { L["Neither in the bags nor in the bank: ask Witch Doctor Mau'ari, in Everlook (Winterspring)."], "get", L["to get"] } end
	return { prep = true, cache = where, id = ns.Catalog.MAUARI_CACHE, bags = 0, want = 1, need = 1, how = { how }, state = "missing" }
end

function TrackerUI.CacheTooltip(owner, d)
	local lines = { { L["%s must be in the bags to use the Jujus."]:format(ns.Catalog.Name(d.id)), 1, 1, 1 }, { d.how[1][1], 1, 0.6, 0.2 } }
	if d.cache == "bank" then
		lines[#lines + 1] = { L["At the bank, the Bank window takes it."], 0.7, 0.7, 0.7 }
	end
	W.ItemTooltip(owner, d.id, lines)
end

function TrackerUI.DrawPreparing(f, p, look)
	TrackerUI.raidOnly, TrackerUI.allUp = false, false
	if not TrackerUI.UpdateShown(p) or not f:IsVisible() then return end
	local rows = TrackerUI.PrepRows(p)
	-- the Cache of Mau'ari: a reminder in the list, just before the first Juju
	local cache = TrackerUI.CacheRow(p)
	if cache then
		local at = 1
		for i, d in ipairs(rows) do if ns.Catalog.JUJUS[d.id] then at = i break end end
		table.insert(rows, at, cache)
	end
	-- the where-from column and the counts' as wide as their longest text
	if not f.measure then
		f.measure = W.Text(f, "GameFontDisableSmall")
		f.measureCount = W.Text(f, "GameFontHighlightSmall")
		f.measureSummary = W.Text(f, "GameFontNormalSmall")
		for _, m in ipairs({ f.measure, f.measureCount, f.measureSummary }) do m:Hide() end
	end
	local howW, countW = 0, COUNT_W
	local function Measure(d)
		f.measure:SetText(PrepHow(d))
		howW = math.max(howW, W.TextWidth(f.measure))
		f.measureCount:SetText(RowRight(d))
		countW = math.max(countW, W.TextWidth(f.measureCount) + NAME_GAP)
	end
	for _, d in ipairs(rows) do Measure(d) end
	local forKey = ns.Presets.PreparingFor()
	local c = ns.Presets.ShoppingCounts(p, forKey)
	-- always a bottom line: it is where the preparation stops
	local shopText = c.total > 0 and (c.ready == c.total and L["All ready"] or L["%d/%d ready"]:format(c.ready, c.total))
		or L["Stop preparing"]
	-- what is left to get, at Auctionator's last prices ("+": some unknown)
	if shopText and c.get > 0 and ns.Auction.Available() then
		local cost, unknown = ns.Auction.Cost(p, forKey)
		if cost > 0 then shopText = shopText .. L[", to buy: %s"]:format(ns.Auction.Money(cost) .. (unknown > 0 and "+" or "")) end
	end
	TrackerUI.footerList = c.get > 0 and ns.Auction.Available() and true or false
	TrackerUI.footerAction = "stop"
	-- wide enough for the where-from column, the two buttons and the summary on
	-- one line (the width set is back once stopped)
	local minWidth = ((look and look.width) or 214) + (howW > 0 and howW + HOW_GAP or 0)
	if c.total > 0 then
		f.prepBtn:SetText(PrepText("stop"))
		f.measureSummary:SetText(shopText)
		minWidth = math.max(minWidth, 2 * PAD + W.TextWidth(f.measureSummary))
		local buttons = tonumber(f.prepBtn:GetWidth()) or 90
		if TrackerUI.footerList then
			f.listBtn:SetText(f.listBtn:GetText()) -- fitted again, in its own font and at today's scale
			buttons = buttons + BUTTON_GAP + (tonumber(f.listBtn:GetWidth()) or 80)
		end
		minWidth = math.max(minWidth, 2 * PAD + math.ceil(buttons))
	end
	TrackerUI.howWidth, TrackerUI.countWidth = howW, countW
	if TrackerUI.minWidth ~= minWidth then
		TrackerUI.minWidth = minWidth
		f:SetWidth(Width())
		f.content:SetWidth(Inner())
	end
	-- every line, as a list: the names and where to find them are needed
	local all = setmetatable({ onlyDue = false, compact = false }, { __index = look })
	local forName = forKey and (ns.db.chars[forKey].name or forKey)
	local h = Draw(f, p.name, W.Color(PREP_ACCENT, forName and L["preparing for %s"]:format(forName) or L["preparing"]), rows, {},
		c.total > 0 and shopText or nil, all, GetTime(), "prepnone",
		ns.ConfigUI and ns.ConfigUI.PresetIcon and ns.ConfigUI.PresetIcon(p) or ns.ICON, "stop", TrackerUI.PrepMaxHeight(f),
		(tonumber(look.prepLines) or 0) > 0 and look.prepLines or nil)
	Switched(f)
	TrackerUI.SyncMover()
	if ns.RowClicks then ns.RowClicks.Update() end
	if h ~= f.lastHeight then
		f.lastHeight = h
		if ns.Rebuff and ns.Rebuff.Docked() then ns.Rebuff.Place() end
	end
end

-- The bottom line clicked: prepares the active preset, or stops preparing.
function TrackerUI.FooterClick()
	local action = TrackerUI.footerAction
	if action == "stop" then
		ns.Presets.SetPreparing(nil)
	elseif action == "prepare" then
		local p = ns.Presets.Active()
		if not p then return end
		ns.Presets.SetPreparing(p.id)
	else
		return
	end
	GameTooltip:Hide()
	if ns.ConfigUI.frame and ns.ConfigUI.frame:IsShown() then ns.ConfigUI.Refresh() end
end

-------------------------------------------------------------------------------
-- Preview in the Settings tab: the same drawing with sample lines, one of
-- each state, so every setting shows its effect. Scaled down to fit when
-- wider than the room given.
-------------------------------------------------------------------------------
function TrackerUI.CreatePreview(parent)
	local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	BuildFrame(f)
	f.gear:EnableMouse(false)
	f.footer:EnableMouse(false)
	f.prepBtn:EnableMouse(false)
	return f
end

-- opts (the Raid buffs tab): rows = its consumable lines, raid = its raid
-- buff lines (shown when the tracker shows raid buffs).
function TrackerUI.DrawPreview(f, room, opts)
	local look, now = ns.Look(), GetTime()
	ApplyFrameLook(f, look)
	local rows = {
		{ id = 13510, state = "active", expires = now + 6120, duration = 7200, bags = 3, entry = { want = 5 } },
		{ id = 13452, state = "low", expires = now + 150, duration = 3600, bags = 4, entry = { want = 10 } },
		{ id = 20452, state = "missing", bags = 6, entry = { want = 10 } },
		{ id = 12404, state = "active", expires = now + 1500, duration = 1800, bags = 8, entry = { want = 10, slot = "mh" } },
		{ id = 21151, state = "missing", bags = 0, entry = { want = 5 } },
	}
	local raid = look.showRaid and ((opts and opts.raid) or {
		{ raid = true, key = "fort", label = L["Fortitude"], state = "active", expires = now + 1500, duration = 1800 },
		{ raid = true, key = "kings", label = L["Blessing of Kings"], state = "missing" },
	}) or {}
	if opts and opts.rows then rows = opts.rows
	elseif look.compact then
		-- a few more: a second line, a stone on each hand
		rows[4].mark = true
		rows[#rows + 1] = { id = 12404, state = "missing", bags = 8, mark = true, entry = { want = 10, slot = "oh" } }
		rows[#rows + 1] = { id = 9088, state = "active", expires = now + 2900, duration = 3600, bags = 5, entry = { want = 5 } }
		rows[#rows + 1] = { id = 8412, state = "active", expires = now + 1700, duration = 3600, bags = 2, entry = { want = 5 } }
	end
	rows, f.outOfStock = GroupOut(rows, OutKeys(rows))
	-- outside a capital city: no shopping line
	Draw(f, L["Raid night"], "", rows, raid, nil, look, now, "allup", ns.ICON)
	-- the missing one with some left, as the next
	for _, row in ipairs(f.rows) do
		MarkRow(row, ns.Highlighted() and not opts and row.data and row.data.id == 20452 and "next", look)
	end
	return TrackerUI.FitPreview(f, room)
end

-- The preview at the tracker's scale, or smaller to fit in room pixels.
function TrackerUI.FitPreview(f, room)
	local scale = math.min(ns.Look().scale or 1, room / math.max(1, f:GetWidth()))
	f:SetScale(scale)
	return scale
end

-- An item the tracker has to do with: the preset's, or one drawn (another
-- elixir that covers one of them).
local function Concerns(id)
	local p = ns.Presets.Preparing() or ns.Presets.Active()
	for _, e in ipairs(p and p.items or {}) do if e.id == id then return true end end
	for _, row in ipairs(TrackerUI.rows) do
		local d = row.data
		if d and (d.id == id or d.via == id) then return true end
	end
	return false
end

function TrackerUI.OnLogin()
	TrackerUI.Create()
	TrackerUI.fighting = ns.InCombat() and true or false -- a /reload in a fight
	TrackerUI.Refresh()
	-- a place saved by another anchor (older versions: by its centre) is
	-- held by the chosen edge from now on, once laid out
	C_Timer.After(1, TrackerUI.KeepPlace)
	-- several changes in one frame (loot, the end of a fight): one redraw
	ns.Tracker.Listen(TrackerUI.RequestRefresh)
	ns.Presets.Listen(TrackerUI.RequestRefresh)
	ns.Stock.Listen(TrackerUI.RequestRefresh)
	ns.Auction.OnLoading(TrackerUI.RequestRefresh)
	-- the game loads items for every addon (a link in the chat, a scan)
	local itemData = ns.Debounce(0.3, TrackerUI.Refresh, "tracker redraw (item data)")
	ns.On("GET_ITEM_INFO_RECEIVED", function(_, id) if Concerns(tonumber(id)) then itemData() end end)
	TrackerUI.ApplyLook()
	-- the tracker can hide in combat: it is not a protected frame,
	-- and nothing protected is anchored to it
	ns.On("PLAYER_REGEN_DISABLED", TrackerUI.StartFight)
	ns.On("PLAYER_REGEN_ENABLED", function()
		local fight = TrackerUI.lastFight
		if fight and not fight.length then fight.length = GetTime() - fight.start end
		TrackerUI.SyncStrata() -- the auction house closed in the fight
		EndFight()
	end)
	-- the auction house's window is shown once the event is handled
	ns.On("AUCTION_HOUSE_SHOW", function()
		TrackerUI.auctionOpen = true
		C_Timer.After(0, TrackerUI.Refresh)
	end)
	ns.On("AUCTION_HOUSE_CLOSED", function()
		TrackerUI.auctionOpen = false
		TrackerUI.Refresh()
	end)
	-- what is too many, told on its lines there
	ns.On("MAIL_SHOW", function() C_Timer.After(0, TrackerUI.Refresh) end)
	ns.On("MAIL_CLOSED", function() TrackerUI.Refresh() end)
end
ns.RegisterModule(TrackerUI)
