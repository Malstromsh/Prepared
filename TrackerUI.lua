-- ShConsums - TrackerUI
-- Compact list of the active preset's consumables: icon, name, time left.
-- A missing one stays in the list, greyed, with the count in the bags; those
-- with none left in the bags are one line at the bottom, "N out of stock".
-- Placement: beside the character sheet (shown with it) or floating.
local _, ns = ...
local L = ns.L -- the client's language (Locales.lua)
local W = ns.Widgets

local TrackerUI = { name = "TrackerUI", rows = {} }
ns.TrackerUI = TrackerUI

local ROW_HEIGHT, ICON = 20, 16
local PAD = 10 -- inner margin of the frame
local CELL_W, CELL_H, CELL_ICON = 34, 38, 24 -- compact mode: icons in a grid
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
-- a consumable to use manually: a hand before its name, on the icon's corner
-- in the compact layout
local HAND = "Interface\\CURSOR\\Point"
local HAND_ICON = "|T" .. HAND .. ":12:12:0:0|t "
-- the green tick of a complete line while preparing
local TICK = "Interface\\RaidFrame\\ReadyCheck-Ready"
local TICK_TEXT = "|T" .. TICK .. ":10:10:0:0|t "
-- the purse of the Prepare button (the editor), at the start of the bottom line
local PREPARE_ICON = "|TInterface\\GossipFrame\\VendorGossipIcon:12:12:0:0|t "

local function CreateRow(parent, i)
	local row = CreateFrame("Button", nil, parent)
	row:SetSize(Inner(), ROW_HEIGHT)
	row:SetPoint("TOPLEFT", parent.content, "TOPLEFT", 0, -(i - 1) * ROW_HEIGHT)
	-- preparing: the line open in Craft or buy, in preparing's color (gold
	-- is the mouse over)
	row.open = row:CreateTexture(nil, "BACKGROUND")
	row.open:SetAllPoints(row)
	row.open:SetColorTexture(PREP_RGB[1], PREP_RGB[2], PREP_RGB[3], 0.22)
	row.open:Hide()
	-- the Cache of Mau'ari in the open bank: a click takes it, in the
	-- tooltips' "Click:" green
	row.take = row:CreateTexture(nil, "BACKGROUND")
	row.take:SetAllPoints(row)
	row.take:SetColorTexture(0.4, 0.87, 0.4, 0.28)
	row.take:Hide()
	row.takeBar = row:CreateTexture(nil, "BORDER")
	row.takeBar:SetPoint("TOPRIGHT", row, "TOPLEFT", -1, 0)
	row.takeBar:SetPoint("BOTTOMRIGHT", row, "BOTTOMLEFT", -1, 0)
	row.takeBar:SetWidth(2)
	row.takeBar:SetColorTexture(0.4, 0.87, 0.4, 1)
	row.takeBar:Hide()
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	row.hand = row:CreateTexture(nil, "OVERLAY")
	row.hand:SetSize(12, 12)
	row.hand:SetPoint("TOPLEFT", row.icon, "TOPLEFT", -3, 3)
	row.hand:SetTexture(HAND)
	row.hand:Hide()
	-- compact: the hand of a weapon enchant, on the icon's corner, over its sweep
	row.over = CreateFrame("Frame", nil, row)
	row.over:SetAllPoints(row.icon)
	row.slot = W.Text(row.over, "NumberFontNormalSmall")
	row.slot:SetPoint("BOTTOMRIGHT", row.icon, "BOTTOMRIGHT", 2, -1)
	row.slot:Hide()
	row.tick = row:CreateTexture(nil, "OVERLAY")
	row.tick:SetSize(12, 12)
	row.tick:SetPoint("TOPRIGHT", row.icon, "TOPRIGHT", 3, 3)
	row.tick:SetTexture(TICK)
	row.tick:Hide()
	-- compact mode: the time left swept over the icon (the time is written
	-- under it: no numbers, OmniCC told so too)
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
	row:SetScript("OnClick", function(self, button)
		-- in the bank's or the mailbox's window: no button over the lines there
		if self.data and TrackerUI.InWindow() then return ns.RowClicks.Plain(self.data, button, false) end
		if self.empty == "setup" or self.empty == "nopreset" then ns.ConfigUI.Show() end
	end)
	row:SetScript("OnEnter", function(self)
		if not self.data then
			if self.empty == "setup" or self.empty == "nopreset" then
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT", TrackerUI.PastTracker(self), 0)
				GameTooltip:SetText(ns.DISPLAY_NAME)
				GameTooltip:AddLine(L["Click: choose the consumables to keep up (/prep)."], 1, 1, 1, true)
				GameTooltip:Show()
			end
			return
		end
		if self.data.raid then return TrackerUI.RaidTooltip(self, self.data) end
		if self.data.out then return TrackerUI.OutTooltip(self, self.data) end
		if self.data.others then return TrackerUI.OthersTooltip(self, self.data) end
		-- a line being prepared: the item, the counts (where from is on the line)
		if self.data.cache then return TrackerUI.CacheTooltip(self, self.data) end
		if self.data.away then
			local d = self.data
			local lines = { { L["In bags: %d"]:format(d.bags), 0.7, 0.7, 0.7 } }
			for _, h in ipairs(d.how) do lines[#lines + 1] = { h[1], 1, 0.6, 0.2 } end
			return W.ItemTooltip(self, d.id, lines, TrackerUI.PastTracker(self))
		end
		if self.data.prep then
			local d = self.data
			local lines = { { string.format(L["In bags: %d (keep %d)"], d.bags, d.want), 0.7, 0.7, 0.7 } }
			for _, h in ipairs(d.how) do lines[#lines + 1] = { h[1], 1, 0.6, 0.2 } end
			if ns.Auction.IsOpen() then
				lines[#lines + 1] = { ns.CraftUI.Has(d.id) and not ns.Auction.Buying(d.id) and L["Click: Craft or buy, and search at the auction house"]
					or L["Click: search it at the auction house"], 0.4, 0.87, 0.4 }
			end
			for _, l in ipairs(ns.TransferUI.RowLines(d)) do lines[#lines + 1] = l end
			for _, l in ipairs(ns.Auction.CraftLines(d.id)) do lines[#lines + 1] = l end
			return W.ItemTooltip(self, d.id, lines, TrackerUI.PastTracker(self))
		end
		local d, lines = self.data, {}
		if d.entry.manual then
			local rgb = ns.Presets.MANUAL_RGB
			lines[#lines + 1] = { L["Manual"], rgb[1], rgb[2], rgb[3] }
			lines[#lines + 1] = { ns.Presets.MANUAL_TEXT, 1, 1, 1 }
		end
		if d.via then lines[#lines + 1] = { L["Covered by %s (they do not stack)"]:format(ns.Catalog.Name(d.via)), 0.4, 0.87, 0.4 } end
		if d.coveredBy then lines[#lines + 1] = { L["Covered by %s, stronger: the scroll cannot go on"]:format(d.coveredBy), 0.4, 0.87, 0.4 } end
		if d.state == "missing" then lines[#lines + 1] = { L["Not active"], 1, 0.25, 0.25 } end
		if d.state == "other" then lines[#lines + 1] = { L["Another enchant is on this weapon"], 1, 0.6, 0.2 } end
		if d.state == "unfit" then
			local why
			if d.entry.slot == "auto" then
				why = d.unfit == "empty" and L["No melee weapon in hand"] or L["Does not go on the weapons in hand"]
			elseif d.unfit ~= "empty" then why = L["Does not go on this weapon"]
			else why = d.entry.slot == "oh" and L["No weapon in the off hand"] or L["No weapon in the main hand"] end
			lines[#lines + 1] = { why, 1, 0.6, 0.2 }
		end
		if d.entry.slot then
			local hand = d.entry.slot == "auto" and L["Auto"] or d.entry.slot == "oh" and L["Off hand"] or L["Main hand"]
			lines[#lines + 1] = { d.entry.auto and L["%s (auto)"]:format(hand) or hand, 0.7, 0.7, 0.7 }
		end
		lines[#lines + 1] = { string.format(L["In bags: %d (keep %d), in bank: %d"], d.bags, d.entry.want or 0, ns.Stock.Bank(d.id)), 0.7, 0.7, 0.7 }
		if d.short and d.bags > 0 then lines[#lines + 1] = { L["Not enough for both hands"], 1, 0.25, 0.25 } end
		W.ItemTooltip(self, d.via or d.id, lines, TrackerUI.PastTracker(self))
	end)
	row:SetScript("OnLeave", function() GameTooltip:Hide() end)
	-- a drag on a line moves the tracker (the section headers, the lines
	-- of the consumables having their use buttons over them)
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

-- Section headers in the list (hidden in compact mode, a gap instead).
local HEADERS = { consheader = L["Consumables"], header = L["Raid buffs"] }

local RAID_TEXT = {
	missing = L["Not on you"], surplus = L["Not expected: fewer paladins than blessings listed"],
	notwanted = L["Not in this preset's blessings"],
	healthstone = L["None in your bags: ask a warlock"],
}

-- A line's tooltip starts past the tracker's right edge (its scroll bar
-- and border stay seen): how far from the line's right.
local function PastTracker(row)
	local f = TrackerUI.frame
	local fr, rr = f and tonumber(f:GetRight()), tonumber(row:GetRight())
	if not (fr and rr) then return 12 end
	return math.max(0, fr - rr) + 4
end
TrackerUI.PastTracker = PastTracker

function TrackerUI.RaidTooltip(owner, d)
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT", PastTracker(owner), 0)
	GameTooltip:SetText(d.label)
	local text = RAID_TEXT[d.state]
	if text then GameTooltip:AddLine(text, 1, 1, 1, true) end
	local fam = ns.RaidBuffs.FAMILIES[d.key]
	if fam then
		local class = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[fam.class] or fam.class:lower()
		GameTooltip:AddLine((fam.party and L["From a %s of your party"] or L["From a %s"]):format(class), 0.6, 0.6, 0.6)
	end
	GameTooltip:Show()
end

-- "N out of stock": each one with what is left of it elsewhere.
function TrackerUI.OutTooltip(owner, d)
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT", PastTracker(owner), 0)
	GameTooltip:SetText(L["%d out of stock"]:format(#d.ids))
	local others = ns.Stock.OtherChars()
	for _, id in ipairs(d.ids) do
		local parts = {}
		local bank, mail = ns.Stock.Bank(id), ns.Stock.Mail(id)
		if bank > 0 then parts[#parts + 1] = L["%d bank"]:format(bank)
		elseif not ns.Stock.bankOpen and not ns.char.bankSeen then parts[#parts + 1] = L["bank?"] end
		if mail > 0 then parts[#parts + 1] = L["%d mail"]:format(mail) end
		for _, a in ipairs(ns.Stock.Alts(id, nil, others)) do parts[#parts + 1] = ("%d %s"):format(a.n, a.name) end
		local found = #parts > 0
		local shade = found and 1 or 0.5
		GameTooltip:AddDoubleLine(W.IconName(id), found and table.concat(parts, ", ") or L["none elsewhere"],
			1, 1, 1, shade, found and 0.6 or shade, found and 0.2 or shade)
	end
	GameTooltip:Show()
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
	f.gear:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(L["Settings"]); GameTooltip:Show()
	end)
	f.gear:SetScript("OnLeave", function() GameTooltip:Hide() end)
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
	-- beside it, the bank or the mailbox open and no mode on: Put away
	f.awayBtn = W.Button(f.footer, L["Put away"], 70, 20)
	if f.awayBtn.SetNormalFontObject then f.awayBtn:SetNormalFontObject("GameFontNormalSmall") end
	if f.awayBtn.SetHighlightFontObject then f.awayBtn:SetHighlightFontObject("GameFontHighlightSmall") end
	f.awayBtn:Hide()
	-- preparing, with Auctionator and something to buy: the shopping list
	-- as a button at the bottom right
	f.listBtn = W.Button(f.footer, L["Auctionator list"], 80, 18)
	if f.listBtn.SetNormalFontObject then f.listBtn:SetNormalFontObject("GameFontNormalSmall") end
	if f.listBtn.SetHighlightFontObject then f.listBtn:SetHighlightFontObject("GameFontHighlightSmall") end
	f.listBtn:SetPoint("RIGHT", f.footer, "RIGHT", 0, 0)
	f.listBtn:Hide()
	-- preparing for another character, at the mailbox: the mail to it
	f.mailBtn = W.Button(f.footer, L["Fill mail"], 80, 18)
	if f.mailBtn.SetNormalFontObject then f.mailBtn:SetNormalFontObject("GameFontNormalSmall") end
	if f.mailBtn.SetHighlightFontObject then f.mailBtn:SetHighlightFontObject("GameFontHighlightSmall") end
	f.mailBtn:SetPoint("RIGHT", f.footer, "RIGHT", 0, 0)
	f.mailBtn:Hide()
	-- at the bank or the mailbox: what moves (two at most)
	f.moveBtns = { ns.TransferUI.CreateButton(f.footer), ns.TransferUI.CreateButton(f.footer) }
end

function TrackerUI.Create()
	if TrackerUI.frame then return TrackerUI.frame end
	local f = CreateFrame("Frame", "ShConsumsTracker", UIParent, "BackdropTemplate")
	TrackerUI.frame = f
	BuildFrame(f)
	TrackerUI.rows = f.rows
	f:SetFrameStrata("MEDIUM")
	f:SetClampedToScreen(true)
	-- the cog: its own settings (as the Craft or buy window's); the name of
	-- the preset: the editor
	f.gear:SetScript("OnClick", function(self) W.OpenMenu(self, TrackerUI.Menu) end)
	TrackerUI.TitleButton(f)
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
		if not action then return end
		W.TooltipAbove(self)
		if action == "stop" then
			GameTooltip:SetText(ns.Presets.PuttingAway() and L["Click: stop putting away"] or L["Click: stop preparing"])
		else
			GameTooltip:SetText(L["Click: prepare %s"]:format(p and p.name or ""))
			if TrackerUI.footerTip then GameTooltip:AddLine(TrackerUI.footerTip, 1, 0.6, 0.2, true) end
			GameTooltip:AddLine(L["The tracker lists what to get and where to find it, until you click here again or enter an instance."], 1, 1, 1, true)
		end
		GameTooltip:Show()
	end)
	f.prepBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
	f.awayBtn:SetScript("OnClick", function(self)
		GameTooltip:Hide()
		W.OpenMenu(self, function(_, root) ns.ConfigUI.PutAwayMenu(root, true) end)
	end)
	f.awayBtn:SetScript("OnEnter", function(self)
		W.TooltipAbove(self)
		GameTooltip:SetText(L["Put away"])
		GameTooltip:AddLine(ns.TransferUI.AWAY_TEXT, 1, 1, 1, true)
		GameTooltip:AddLine(L["Click: choose the preset"], 0.4, 0.87, 0.4)
		GameTooltip:Show()
	end)
	f.awayBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
	f.listBtn:SetScript("OnClick", function()
		local p = ns.Presets.Preparing()
		if p and ns.Auction.Available() then ns.Auction.ShoppingList(p, ns.Presets.PreparingFor()) end
	end)
	f.listBtn:SetScript("OnEnter", function(self)
		W.TooltipAbove(self)
		GameTooltip:SetText(L["Auctionator shopping list"])
		GameTooltip:AddLine(L["What is left to buy, with the counts: Auctionator's Shopping tab. One list, removed when you stop preparing."], 1, 1, 1, true)
		GameTooltip:Show()
	end)
	f.listBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
	f.mailBtn:SetScript("OnClick", function() ns.MailPrep.Fill() end)
	f.mailBtn:SetScript("OnEnter", function(self) ns.MailPrep.Tooltip(self) end)
	f.mailBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)


	-- dragging (floating placement only)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function(self)
		-- floating, or beside the auction house or the mailbox (its place
		-- there is kept, relative to that window)
		if (ns.settings.placement == "float" or TrackerUI.docked) and not ns.settings.trackerLocked then
			self:StartMoving()
			self.dragging = true
			-- the line buttons would stay behind: hidden until the drop
			if ns.RowClicks and ns.RowClicks.frame and not ns.InCombat() then ns.RowClicks.frame:Hide() end
		end
	end)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		self.dragging = false
		if TrackerUI.docked then TrackerUI.SaveDockOffset() else TrackerUI.SavePosition() end
		TrackerUI.Refresh() -- near the bottom of the screen: fewer lines while preparing
		if ns.RowClicks then ns.RowClicks.Update() end
		if ns.Rebuff and ns.settings.rebuffPlacement == "tracker" then ns.Rebuff.Place() end
	end)

	-- refresh the timers every second while shown
	local elapsed = 0
	f:SetScript("OnUpdate", function(self, dt)
		-- while dragged, the rebuff button placed under it follows every frame
		if self.dragging and ns.Rebuff and ns.settings.rebuffPlacement == "tracker" then ns.Rebuff.Place() end
		if TrackerUI.docked then TrackerUI.SyncLevel() end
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

-- How far the character sheet's side tabs stick out of its right edge
-- (Forever puts them along that edge), so the docked tracker sits beyond.
local TABS_FALLBACK = 60
function TrackerUI.SideTabsWidth()
	local right = tonumber(CharacterFrame:GetRight())
	if not right then return TABS_FALLBACK end
	local width, any = 0, false
	local tabs = {}
	for _, tab in ipairs(CharacterFrame.Tabs or {}) do tabs[#tabs + 1] = tab end
	for i = 1, 12 do
		local tab = _G["CharacterFrameTab" .. i]
		if tab then tabs[#tabs + 1] = tab end
	end
	for _, tab in ipairs(tabs) do
		local tabRight = tab.IsShown and tab:IsShown() and tonumber(tab:GetRight())
		if tabRight then
			any = true
			width = math.max(width, tabRight - right)
		end
	end
	if not any then return TABS_FALLBACK end
	return width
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
		local p = ns.Presets.Mode() or ns.Presets.Active()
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
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(L["Click: open %s"]:format(ns.DISPLAY_NAME))
		GameTooltip:AddLine(ns.DISPLAY_NAME .. " v" .. ns.VERSION, 0.5, 0.5, 0.5)
		GameTooltip:Show()
	end)
	hit:SetScript("OnLeave", function(self)
		if self.color and self.color[1] then f.title:SetTextColor(unpack(self.color)) end
		arrow:SetVertexColor(0.6, 0.6, 0.6)
		GameTooltip:Hide()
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

-- Its menu (the cog): what one changes while playing, with the Settings
-- tab's words and values (one setting, two places); the rest there.
function TrackerUI.Menu(_, root)
	local C, s = ns.ConfigUI, ns.settings
	-- first: a click away from the cog, the menu is tall
	root:CreateButton(L["Settings"], function() C.OpenSettings() end)
	root:CreateDivider()
	root:CreateTitle(L["Placement"])
	C.PlacementMenu(_, root)
	local lock = root:CreateCheckbox(L["Lock floating tracker"], function() return s.trackerLocked and true or false end,
		function()
			s.trackerLocked = not s.trackerLocked
			C.RefreshSettings()
		end)
	if lock and lock.SetEnabled then lock:SetEnabled(s.placement == "float") end
	root:CreateTitle(L["Content"])
	W.ExplainEntry(root:CreateCheckbox(L["Show only rebuffs due"], function() return ns.Look().onlyDue and true or false end,
		function()
			ns.Look().onlyDue = not ns.Look().onlyDue
			C.LookChanged()
		end), L["Show only rebuffs due"], L["The tracker is hidden when all buffs are up."])
	root:CreateTitle(L["Lines while preparing"])
	C.ChoiceMenu("prepLines", C.LOOK_CHOICES.prepLines)(_, root)
	root:CreateTitle(L["Appearance"])
	W.ExplainEntry(root:CreateCheckbox(L["Compact layout"], function() return ns.Look().compact and true or false end,
		function()
			ns.Look().compact = not ns.Look().compact
			C.LookChanged()
		end), L["Compact layout"], L["Icons and timers only."])
	root:CreateTitle(L["Scale"])
	W.SizeRadios(root, function() return ns.Look().scale end, function(v)
		ns.Look().scale = v
		C.LookChanged()
	end)
end

-- Docked: child of the character sheet, at its right. Floating: free.
-- The floating tracker's place, by the edge that stays when its height
-- changes (Settings: grows downward, the top stays; upward, the bottom
-- stays). In the frame's own units, as its anchor offsets are.
function TrackerUI.SavePosition()
	local f = TrackerUI.frame
	if not f or ns.settings.placement ~= "float" or TrackerUI.docked then return end
	local left, top, bottom = f:GetLeft(), f:GetTop(), f:GetBottom()
	if not (left and top and bottom) then return end
	if ns.Look().grow == "up" then
		ns.settings.trackerPos = { "BOTTOMLEFT", "BOTTOMLEFT", left, bottom }
	else
		ns.settings.trackerPos = { "TOPLEFT", "BOTTOMLEFT", left, top }
	end
	f:ClearAllPoints()
	local pos = ns.settings.trackerPos
	f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
end

-- Preparing at the auction house, the bank or the mailbox: the tracker beside its
-- window (the shopping list next to the shop), back to its own place when
-- the window closes or preparing stops.
function TrackerUI.Dock()
	local _, mode = ns.Presets.Mode()
	-- no mode, but Put away to offer and the character sheet closed: beside the
	-- window too (floating, the tracker stays at its place)
	if not mode and not (TrackerUI.footerAway and ns.settings.placement == "sheet") then return nil end
	if TrackerUI.auctionOpen and mode == "prepare" then
		-- AuctionHouseFrame (newer clients) or AuctionFrame, whichever exists
		if AuctionHouseFrame and AuctionHouseFrame:IsShown() then return AuctionHouseFrame end
		if AuctionFrame and AuctionFrame:IsShown() then return AuctionFrame end
	end
	-- the bank or the mailbox in sight: the game's or another addon's (a mail
	-- being read: beside that one)
	return ns.TransferUI.Window("bank") or ns.TransferUI.Window("mail")
end
TrackerUI.AuctionDock = TrackerUI.Dock

-- "auction", "bank" or "mail": the place kept beside each kind of window.
function TrackerUI.DockKind(dock)
	if dock and (dock == AuctionFrame or dock == AuctionHouseFrame) then return "auction" end
	return ns.Stock.bankOpen and "bank" or "mail"
end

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
	ns.settings.dockOffsets[TrackerUI.DockKind(dock)] = { math.floor(x + 0.5), math.floor(y + 0.5) }
	TrackerUI.Place()
end

-- The layer of the tracker and of the Craft or buy window. Preparing at the
-- auction house: at least its window's, over the other addons' bars and frames,
-- under the menus and the tooltips. Beside the bank or the mailbox: its window's
-- (SyncLevel); floating while one is open: above it. Else their usual one.
-- Never changed in combat (after it, then). The strata only, never SetToplevel: a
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

-- Beside the bank or the mailbox, the tracker is a child of its window: the game
-- brings both to the front at a click on either, and the bags over both. (Which
-- window is in front does not show in GetFrameLevel: it cannot be followed.)
-- Among what the window holds, it is the highest.
local OVER_WINDOW, TOP_LEVEL = 10, 9900 -- the game's highest is 10000
-- The highest level in a window: its border, portrait, title and close button
-- are some 500 over the window itself on the modern client. Read again when the
-- window's level changes, and every second (a tab, a panel shown).
local top = {}
-- The window the tracker is in, or nil.
function TrackerUI.InWindow()
	local dock = TrackerUI.docked
	if dock and TrackerUI.DockKind(dock) ~= "auction" then return dock end
end
-- Its size stays its own there, whatever the window's scale.
local function Scale()
	local window, own = TrackerUI.InWindow(), ns.Look().scale or 1
	if not window then return own end
	return own * (tonumber(UIParent:GetEffectiveScale()) or 1) / (tonumber(window:GetEffectiveScale()) or 1)
end
local function TopLevel(window)
	local level, now = tonumber(window:GetFrameLevel()) or 1, GetTime()
	if top.window == window and top.level == level and now - top.at < 1 then return top.highest end
	local highest, strata = level, window:GetFrameStrata()
	local function Visit(...)
		for i = 1, select("#", ...) do
			local child = select(i, ...)
			if child ~= TrackerUI.frame and not (child.IsForbidden and child:IsForbidden() == true) and child:IsShown() then
				if child:GetFrameStrata() == strata then highest = math.max(highest, tonumber(child:GetFrameLevel()) or 1) end
				Visit(child:GetChildren())
			end
		end
	end
	Visit(window:GetChildren())
	top.window, top.level, top.at, top.highest = window, level, now, highest
	return highest
end
function TrackerUI.SyncLevel()
	local f = TrackerUI.frame
	if not f or ns.InCombat() then return end
	local window = TrackerUI.InWindow()
	if window then
		TrackerUI.ownLevel = TrackerUI.ownLevel or tonumber(f:GetFrameLevel()) or 1
		local want = math.min(TopLevel(window) + OVER_WINDOW, TOP_LEVEL)
		if f:GetFrameLevel() ~= want then f:SetFrameLevel(want) end
	elseif TrackerUI.ownLevel then
		f:SetFrameLevel(TrackerUI.ownLevel)
		TrackerUI.ownLevel = nil
	end
end

function TrackerUI.SyncStrata()
	local f = TrackerUI.frame
	if not f or ns.InCombat() then return end
	local dock, high = TrackerUI.docked, nil
	local usual = (dock and dock:GetFrameStrata())
		or (ns.settings.placement == "sheet" and CharacterFrame and CharacterFrame:GetFrameStrata()) or "MEDIUM"
	-- beside the bank or the mailbox in a mode, or dragged over it
	local storage = (ns.Stock.bankOpen or ns.Stock.mailOpen) and (dock ~= nil or ns.settings.placement == "float")
	if TrackerUI.auctionOpen and ns.Presets.Preparing() then
		local over = dock == nil or usual == "BACKGROUND" or usual == "LOW" or usual == "MEDIUM" or usual == "HIGH"
		high = over and "HIGH" or "DIALOG"
	elseif storage and not dock then
		-- floating, a layer above the bank's or the mailbox's window: a click
		-- raises that window, the tracker dragged there would stay under it
		local window = ns.TransferUI.Window("bank") or ns.TransferUI.Window("mail")
		usual = window and window:GetFrameStrata() or usual
		high = (usual == "BACKGROUND" or usual == "LOW" or usual == "MEDIUM") and "HIGH" or "DIALOG"
	end
	SetLayer(f, high or usual)
	TrackerUI.SyncLevel()
	local craft = ns.CraftUI and ns.CraftUI.frame
	if craft then SetLayer(craft, high or "MEDIUM") end
	SyncConfig((dock or storage) and f:IsShown() and (high or usual) or nil)
end

-- How far the bank's tabs stick out of its window's right edge, on the screen:
-- what starts about there and goes a little past it. 0 without any.
local TAB_START, TAB_MOST = 12, 120
local function BankTabsWidth(window)
	local scale = tonumber(window:GetEffectiveScale()) or 1
	local edge, most = tonumber(window:GetRight()), 0
	if not edge then return 0 end
	edge = edge * scale
	local function Visit(...)
		for i = 1, select("#", ...) do
			local child = select(i, ...)
			if child ~= TrackerUI.frame and not (child.IsForbidden and child:IsForbidden() == true) and child:IsShown() then
				local s = tonumber(child:GetEffectiveScale()) or 1
				local left, right = tonumber(child:GetLeft()), tonumber(child:GetRight())
				if left and right and left * s >= edge - TAB_START * scale and right * s <= edge + TAB_MOST * scale then
					most = math.max(most, right * s - edge)
				end
				Visit(child:GetChildren())
			end
		end
	end
	Visit(window:GetChildren())
	return math.floor(most + 0.5)
end

-- Beside the game's bank (not another addon's) at its default place: past the tabs, which may come a little
-- after the window (Redraw places it again then).
local function DockShift()
	local window = TrackerUI.InWindow()
	if not window or window ~= rawget(_G, "BankFrame") or (ns.settings.dockOffsets or {}).bank then return 0 end
	local ok, width = pcall(BankTabsWidth, window)
	return ok and width or 0
end

function TrackerUI.Place()
	local f = TrackerUI.frame
	if not f then return end
	f:ClearAllPoints()
	local dock = TrackerUI.Dock()
	TrackerUI.docked = dock
	local window = TrackerUI.InWindow()
	if f.SetIgnoreParentAlpha then f:SetIgnoreParentAlpha(window ~= nil) end
	if dock then
		f:SetParent(window or UIParent)
		-- where it was dragged last beside this kind of window, else on its right
		local off = (ns.settings.dockOffsets or {})[TrackerUI.DockKind(dock)]
		f:SetScale(Scale()) -- the offsets are in its own units
		TrackerUI.shift = DockShift()
		local shift = TrackerUI.shift / (tonumber(f:GetEffectiveScale()) or 1)
		f:SetPoint("TOPLEFT", dock, "TOPRIGHT", off and off[1] or 4 + shift, off and off[2] or 0)
		TrackerUI.UpdateShown()
	elseif ns.settings.placement == "sheet" and CharacterFrame then
		f:SetParent(CharacterFrame)
		if ns.Look().side == "left" then
			f:SetPoint("TOPRIGHT", CharacterFrame, "TOPLEFT", -4, -2)
		else
			local ok, tabs = pcall(TrackerUI.SideTabsWidth)
			f:SetPoint("TOPLEFT", CharacterFrame, "TOPRIGHT", (ok and tabs or TABS_FALLBACK) + 4, -2)
		end
		TrackerUI.UpdateShown()
	else
		f:SetParent(UIParent)
		local pos = ns.settings.trackerPos
		if pos then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
		else f:SetPoint("CENTER", UIParent, "CENTER", 0, 0) end -- a new install: in sight, to move
		TrackerUI.UpdateShown()
	end
	f:SetScale(Scale())
	W.FitBorders() -- its parent, thus its scale, may have changed
	TrackerUI.SyncStrata()
	if ns.RowClicks and not ns.InCombat() then ns.RowClicks.Update() end
	if ns.Rebuff and ns.settings.rebuffPlacement == "tracker" then ns.Rebuff.Place() end
end

-- Hidden in combat (option), docked or floating: a buff put back there would
-- not show. Until the auras are read again after it (EndFight). Not while
-- preparing: its counts in the bags stay right in a fight.
function TrackerUI.HiddenForFight()
	return (ns.Look().hideInCombat and (TrackerUI.fighting or ns.InCombat()) and not ns.Presets.Preparing()) and true or false
end

-- Hidden without an active preset (option), and in combat (option); shown
-- otherwise. Returns whether it is shown.
function TrackerUI.UpdateShown(p)
	local f = TrackerUI.frame
	if not f then return false end
	-- preparing: its preset, even without an active one (a bank character)
	if p == nil then p = ns.Presets.Mode() or ns.Presets.Active() end
	local want = true
	local settingsOpen = ns.ConfigUI.SettingsOpen()
	local needed = settingsOpen or TrackerUI.footerAway -- or Put away would have no place
	if ns.settings.hideNoPreset and not p and not TrackerUI.raidOnly and not needed then want = false end
	if TrackerUI.allUp and not needed then want = false end
	if ns.TrackerHidden() then want = false end -- hidden on this character
	if TrackerUI.HiddenForFight() then want = false end
	if want ~= (f:IsShown() and true or false) then
		f:SetShown(want)
		-- the rebuff button docked to it: placed again from its new state
		if ns.Rebuff and ns.settings.rebuffPlacement == "tracker" then ns.Rebuff.Place() end
	end
	return want
end

-- Colors, border, width and title from the Settings tab.
local ConfigPreview = function() if ns.ConfigUI and ns.ConfigUI.RefreshPreviews then ns.ConfigUI.RefreshPreviews() end end
-- prep: the tracker while preparing (its own background color, see
-- Background; its title always shown, the Stop preparing way out). In light
-- mode the title always shows too, with its label.
local function ShowTitle(f, look, prep) return look.showTitle or prep or f.light == "on" end
-- Preparing: the color chosen for it, else the usual one when the player
-- changed it, else a darker default (ns.PREP_BG).
local function Background(look, prep)
	if not prep then return look.bg end
	if look.prepBg then return look.prepBg end
	for i, v in ipairs(ns.LOOK_DEFAULTS.bg) do
		if look.bg[i] ~= v then return look.bg end
	end
	return ns.PREP_BG
end
TrackerUI.Background = Background
local function ApplyFrameLook(f, look, prep)
	prep = prep and true or false
	f.lookPrep, f.lookLight = prep, f.light == "on"
	if f.SetBackdrop and f.skinBg then
		-- EllesmereUI look: its panel behind, this backdrop transparent
		f:SetBackdropColor(0, 0, 0, 0)
		f:SetBackdropBorderColor(0, 0, 0, 0)
	elseif f.SetBackdrop then
		f:SetBackdropColor(unpack(Background(look, prep)))
		local b = look.border
		f:SetBackdropBorderColor(b[1], b[2], b[3], look.borderShown and b[4] or 0)
	end
	f:SetWidth(Width())
	f.content:SetWidth(Inner())
	f.footer:SetWidth(Inner())
	for _, row in ipairs(f.rows) do row.compact = nil end -- laid out again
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
	f:SetBackdropColor(unpack(Background(look, ns.Presets.Mode() ~= nil)))
	local b = look.border
	f:SetBackdropBorderColor(b[1], b[2], b[3], look.borderShown and b[4] or 0)
end

function TrackerUI.ApplyLook()
	local f = TrackerUI.frame
	if not f then return end
	local look = ns.Look()
	ApplyFrameLook(f, look, ns.Presets.Mode() ~= nil)
	f:SetScale(Scale())
	W.FitBorders()
	TrackerUI.Refresh()
	if ConfigPreview then ConfigPreview() end
end

-- Lines worth showing with "only rebuffs due".
local DUE_STATES = { missing = true, low = true, other = true, notwanted = true, healthstone = true }

-- A line: icon, name, time on the right. A compact cell: bigger icon, the
-- time under it, no name.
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

local function LayoutRow(row, compact)
	local howW, countW = TrackerUI.howWidth or 0, TrackerUI.countWidth or COUNT_W
	local key = compact and "compact" or (row.prepCols and ("prep" .. howW .. "/" .. countW) or "list")
	row.sub:SetShown(row.prepCols and not compact and true or false)
	if row.layoutKey == key then return end
	row.layoutKey, row.rightRoom = key, nil
	row.icon:ClearAllPoints()
	row.right:ClearAllPoints()
	row.name:ClearAllPoints()
	row.sub:ClearAllPoints()
	if compact then
		row:SetSize(CELL_W, CELL_H)
		row.icon:SetSize(CELL_ICON, CELL_ICON)
		row.icon:SetPoint("TOP", row, "TOP", 0, -1)
		row.right:SetPoint("TOP", row.icon, "BOTTOM", 0, -1)
		row.right:SetJustifyH("CENTER")
		row.name:Hide()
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
		row.name:Show()
	end
end

-- Places the slots in a list or, compact, in a grid (the raid buffs start a
-- new line); returns the content height.
local function Layout(f, slots, compact)
	local y, col, cols = 0, 0, math.max(1, math.floor((Inner()) / CELL_W))
	for i, d in ipairs(slots) do
		local row = f.rows[i]
		LayoutRow(row, compact)
		if not compact and not row.prepCols then FitName(row) end
		row:ClearAllPoints()
		if not compact then
			row:SetWidth(Inner())
			row:SetPoint("TOPLEFT", f.content, "TOPLEFT", 0, -y)
			y = y + ROW_HEIGHT
		elseif HEADERS[d] then
			if col > 0 then y, col = y + CELL_H, 0 end
			row:Hide()
			if y > 0 then y = y + 4 end
		else
			row:SetPoint("TOPLEFT", f.content, "TOPLEFT", col * CELL_W, -y)
			col = col + 1
			if col >= cols then y, col = y + CELL_H, 0 end
		end
	end
	if compact and col > 0 then y = y + CELL_H end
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
-- tick before the count (on the icon's corner when compact).
local function PrepDone(d) return d.prep and d.need <= 0 end

-- hideCounts: in a fight, no counts (not preparing's, the shopping list).
local function RowRight(d, now, hideCounts)
	if d.away then return "x" .. d.bags end -- putting away: what is left here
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

-- The consumables whose buff is missing with none left in the bags: out of
-- the list, in one line at its bottom. Which ones is decided out of combat
-- only (TrackerUI.outKeys): one that runs out in a fight keeps its line until
-- the end of it. Returns the lines left, and that line's data or nil.
local OUT_STATES = { missing = true, other = true }
local OUT_ICON = "Interface\\Icons\\INV_Misc_Bag_08"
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
	local kept, ids, seen = {}, {}, {}
	for _, d in ipairs(rows) do
		if not keys[OutKey(d)] then
			kept[#kept + 1] = d
		elseif not seen[d.id] then -- a stone for both hands: once
			seen[d.id] = true
			ids[#ids + 1] = d.id
		end
	end
	return kept, #ids > 0 and { out = true, ids = ids } or nil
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
-- one line under it (grey lines passed for those out of stock). Returns the
-- lines left, and that line's data or nil.
local function GroupOthers(rows, light)
	if not light then return rows, nil end
	local kept, others, seen, n = {}, {}, {}, 0
	for _, d in ipairs(rows) do
		if not d.notLight then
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
function TrackerUI.OthersTooltip(owner, d)
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT", PastTracker(owner), 0)
	GameTooltip:SetText(L["%d not in light mode"]:format(d.n))
	for _, o in ipairs(d.others) do
		GameTooltip:AddDoubleLine(W.IconName(o.id) .. (o.mark and W.Color(GREY, " " .. HandText(o)) or ""), RowRight(o, GetTime(), TrackerUI.fighting), 1, 1, 1, 1, 1, 1)
	end
	GameTooltip:AddLine(L["The rebuff button leaves them until you are back in normal mode."], 0.7, 0.7, 0.7, true)
	GameTooltip:Show()
end

-- A fight begins: the counts go, once; the redraw at its end writes them
-- back. A tracker not drawn now may hold an old grouping: none in this fight.
-- The raid buffs' section goes too: one redraw, only when it shows.
-- Hidden in combat (option): only that, nothing is redrawn.
function TrackerUI.StartFight()
	TrackerUI.fighting = true
	TrackerUI.lastFight = { redraws = 0, total = 0, max = 0, start = GetTime() }
	local f = TrackerUI.frame
	if not f:IsVisible() then TrackerUI.outKeys = nil end
	if TrackerUI.HiddenForFight() then TrackerUI.UpdateShown() return end
	if not f:IsVisible() then return end
	local raidShown = false
	for _, row in ipairs(f.rows) do
		local d = row.data
		if d and d.raid and row:IsShown() then raidShown = true end
		if d and not d.raid and not d.prep and COUNT_STATES[d.state] and row:IsShown() then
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
-- (consumables, the raid buffs under a header, then f.outOfStock: the line of
-- those with none left, and f.notInMode: in light mode, the line of those not
-- marked Light), the shopping line;
-- sets and returns its height.
-- An empty tracker still says why: no preset, no consumable in it, or (only
-- what needs a refresh) all buffs up.
local EMPTY = {
	setup = { L["No preset yet: click to set one up"], GOLD, "Interface\\Icons\\INV_Potion_62" },
	nopreset = { L["No active preset here"], GREY, "Interface\\Icons\\INV_Misc_QuestionMark" },
	noitems = { L["No consumable in this preset"], GREY, "Interface\\Icons\\INV_Misc_QuestionMark" },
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
	-- held by its bottom (no auction house window to sit beside): its top
	-- follows its height, nothing to measure from
	if not ah and ns.Look().grow == "up" then return nil end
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
		local bar = CreateFrame("Button", nil, f)
		bar:SetWidth(6)
		bar.track = bar:CreateTexture(nil, "BACKGROUND")
		bar.track:SetPoint("TOP"); bar.track:SetPoint("BOTTOM")
		bar.track:SetWidth(3)
		bar.track:SetColorTexture(1, 1, 1, 0.12)
		bar.thumb = bar:CreateTexture(nil, "ARTWORK")
		bar.thumb:SetWidth(3)
		bar.thumb:SetColorTexture(1, 0.82, 0, 0.8)
		bar:SetScript("OnMouseDown", function(self)
			local i = self.info
			if not (i and GetCursorPosition) then return end
			local _, cy = GetCursorPosition()
			local scale = tonumber(self:GetEffectiveScale()) or 1
			local top, h = tonumber(self:GetTop()), tonumber(self:GetHeight())
			if not (top and h and h > 0) then return end
			local at = (top - cy / scale) / h -- 0 at the top, 1 at the bottom
			TrackerUI.prepOffset = math.floor(at * i.lines - i.room / 2 + 0.5)
			TrackerUI.Refresh()
		end)
		f.scrollBar = bar
	end
	local bar = f.scrollBar
	if not info then return bar:Hide() end
	bar.info = info
	local h = info.room * ROW_HEIGHT
	bar:ClearAllPoints()
	-- at the frame's right edge, in its margin (the where-from column ends
	-- at the lines' right)
	local width = tonumber(f:GetWidth()) or Width()
	bar:SetPoint("TOPRIGHT", f.content, "TOPLEFT", width - PAD - 2, -info.header * ROW_HEIGHT)
	bar:SetHeight(h)
	bar.thumb:ClearAllPoints()
	bar.thumb:SetPoint("TOP", bar, "TOP", 0, -h * info.offset / info.lines)
	bar.thumb:SetHeight(math.max(8, h * info.room / info.lines))
	bar:Show()
end

-- Preparing: the summary's line, over the whole width; under it Stop
-- preparing and, at the bottom right, the list or the mail. The tracker is
-- widened to hold them (DrawPreparing).
local SUMMARY_H, BUTTON_GAP = 16, 6
-- The buttons at the bottom right: the list or the mail, beside Stop preparing;
-- then those of the open bank or mailbox (TransferUI), beside them when they
-- fit, else on a second row. Each with its width, what it has beside it on its
-- right (Fill mail's cog: btn.beside) and the gap before it.
local function ButtonsWidth(btns)
	local w = 0
	for _, btn in ipairs(btns) do w = w + BUTTON_GAP + (tonumber(btn:GetWidth()) or 80) + (btn.beside or 0) end
	return math.ceil(w)
end
local function FooterButtons(f)
	return { (TrackerUI.footerButton == "list" and f.listBtn) or (TrackerUI.footerButton == "mail" and f.mailBtn) or nil }
end
-- room: the width they may take; their short texts when the whole ones do not
-- fit (longer in French). Kept for Draw: f.moves.
local function MoveButtons(f, room)
	local out, keys = {}, ns.TransferUI.Actions()
	for _, short in ipairs({ false, true }) do
		for i, key in ipairs(keys) do
			out[i] = f.moveBtns[i]
			out[i]:SetAction(key, short)
		end
		if ButtonsWidth(out) - BUTTON_GAP <= room then break end
	end
	f.moves = out
	return out
end
-- The second row: in the corners, under Stop preparing and the list.
local function PlaceCorners(f, btns, y)
	for i, btn in ipairs(btns) do
		local corner = i == 1 and "TOPLEFT" or "TOPRIGHT"
		btn:ClearAllPoints()
		btn:SetPoint(corner, f.footer, corner, i == 1 and 0 or -(btn.beside or 0), y)
		btn:Show()
	end
end
-- One row of them, from the footer's right edge.
local function PlaceButtons(f, btns, y)
	for i, btn in ipairs(btns) do
		btn:ClearAllPoints()
		if i == 1 then btn:SetPoint("TOPRIGHT", f.footer, "TOPRIGHT", -(btn.beside or 0), y)
		else btn:SetPoint("RIGHT", btns[i - 1], "LEFT", -BUTTON_GAP - (btn.beside or 0), 0) end
		btn:Show()
	end
end
local function PrepText(action)
	return PREPARE_ICON .. (action == "stop" and W.Color(PREP_ACCENT, ns.Presets.PuttingAway() and L["Stop putting away"] or L["Stop preparing"]) or L["Prepare"])
end

local function Draw(f, title, sub, rows, raid, shopText, look, now, empty, icon, action, maxH, maxLines)
	f.title:SetText(title)
	-- preparing: its background and title, its color along the top and
	-- behind its tag
	local preparing = action == "stop"
	local light = f.light == "on"
	if f == TrackerUI.frame and (f.lookPrep ~= preparing or f.lookLight ~= light) then ApplyFrameLook(f, look, preparing) end
	local titleH = PlaceContent(f, look, sub, preparing)
	TrackerUI.PlaceTitleArrow(f) -- once the title has its width
	f.titleIcon:SetTexture(icon or ns.ICON)
	f.sub:SetText(sub)
	local accent = light and LIGHT_RGB or PREP_RGB
	f.accent:SetColorTexture(accent[1], accent[2], accent[3], 0.9)
	f.accent:SetShown(preparing or light)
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
	if #raidShown > 0 then
		slots[#slots + 1] = "header"
		for _, d in ipairs(raidShown) do slots[#slots + 1] = d end
	end
	if f.outOfStock then slots[#slots + 1] = f.outOfStock end
	if f.notInMode then slots[#slots + 1] = f.notInMode end
	if #slots == 0 then slots[1] = EMPTY[empty] and empty or "allup" end
	-- preparing: so many lines at most (the setting), and at the auction
	-- house with the Craft or buy window under it, the lines that fit; the
	-- rest a mouse wheel away
	local notice = preparing and f.notice or nil -- the line to click, always in sight
	local scrollInfo
	if (maxH or maxLines) and not look.compact then
		local footerH = action and ((action == "stop" and shopText) and SUMMARY_H or 0) + 22 or 0
		slots, scrollInfo = FitLines(f, slots, maxH, PAD + titleH + PAD - 2 + footerH + (notice and ROW_HEIGHT or 0), maxLines)
	end
	if notice then
		table.insert(slots, slots[1] == "consheader" and 2 or 1, notice)
		if scrollInfo then scrollInfo.header = scrollInfo.header + 1 end -- the bar starts under it
	end
	if f.EnableMouseWheel and not ns.InCombat() then f:EnableMouseWheel(scrollInfo ~= nil) end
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
		local take = notice ~= nil and d == notice
		row.take:SetShown(take); row.takeBar:SetShown(take)
		row.prepCols = type(d) == "table" and d.prep or false
		row.slot:Hide(); row.hand:Hide(); row.tick:Hide() -- shown again on a line that has it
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
			if e and look.compact then row.icon:SetTexture(e[3]) end
		elseif d.out or d.others then
			row.data, row.timed, row.empty = d, nil, nil
			local n = d.others and d.n or #d.ids
			row.icon:SetTexture(d.others and LIGHT_ICON or OUT_ICON)
			if row.icon.SetDesaturated then row.icon:SetDesaturated(true) end
			row.icon:SetAlpha(0.6)
			row.name:SetText(W.Color(GREY, (d.others and L["%d not in light mode"] or L["%d out of stock"]):format(n)))
			row.rightText = look.compact and W.Color(GREY, n) or "" -- compact: no names
			row.right:SetText(row.rightText)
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
			local right = RaidRight(d, now)
			if look.compact then
				right = (d.state == "notwanted" and W.Color(ORANGE, "!")) or ((d.state == "missing" or d.state == "surplus") and "")
					or (d.state == "healthstone" and W.Color(GREY, L["ask"])) or right
			end
			row.right:SetText(right)
			row.rightText = right
		else
			row.data = d
			local shownId = d.via or d.id
			row.icon:SetTexture(ns.Catalog.Icon(shownId))
			-- preparing: what is left to get in full color, what is complete
			-- faded (its icon keeps its colors)
			local done = PrepDone(d)
			local grey = d.state == "other" or d.state == "unfit" or (d.state == "missing" and not d.prep)
			local dim = grey or done
			if row.icon.SetDesaturated then row.icon:SetDesaturated(grey) end
			row.icon:SetAlpha(dim and 0.6 or 1)
			row.tick:SetShown(done and look.compact and true or false)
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
				.. (d.cache and W.Color(d == notice and GREEN or ORANGE, name) or dim and W.Color(GREY, name) or ((d.via or d.coveredBy) and W.Color(GREEN, name) or name)))
			row.timed = not d.prep and d.expires and d.expires > 0 and d.state ~= "other" and "item" or nil
			local right = RowRight(d, now, TrackerUI.fighting and f == TrackerUI.frame)
			if look.compact and d.state == "other" then right = W.Color(ORANGE, "!") end
			if look.compact and d.state == "unfit" then right = W.Color(GREY, "-") end
			if look.compact and done then right = W.Color(GREY, d.bags .. "/" .. d.want) end
			row.right:SetText(right)
			row.rightText = right
		end
		-- compact: the swipe of a buff with a known end and duration
		local d2 = type(d) == "table" and d or nil
		local start = look.compact and d2 and d2.expires and d2.expires > 0 and d2.duration and (d2.expires - d2.duration)
		if start then
			if row.cdStart ~= start or row.cdDuration ~= d2.duration then
				row.cdStart, row.cdDuration = start, d2.duration
				row.cd:SetCooldown(start, d2.duration)
			end
			row.cd:Show()
		elseif row.cdStart then
			row.cdStart, row.cdDuration = nil, nil
			if row.cd.Clear then row.cd:Clear() end
			row.cd:Hide()
		end
		row:Show()
	end
	for i = #slots + 1, #f.rows do f.rows[i]:Hide(); f.rows[i].data = nil end
	local contentH = Layout(f, slots, look.compact)

	local h = PAD + titleH + contentH + PAD - 2
	if action then
		f.footer:ClearAllPoints()
		f.footer:SetPoint("TOPLEFT", f.content, "TOPLEFT", 0, -contentH - 2)
		f.footer:SetWidth(Inner()) -- as wide as the tracker now (preparing widens it)
		-- preparing: what is ready, the list or the mail on its right
		local lineH, secondH = 0, 0
		for _, btn in ipairs({ f.listBtn, f.mailBtn, f.moveBtns[1], f.moveBtns[2] }) do btn:Hide() end
		if action == "stop" and shopText then
			f.footer.text:SetText(W.Color(ORANGE, shopText))
			f.footer.text:ClearAllPoints()
			f.footer.text:SetPoint("TOPLEFT", f.footer, "TOPLEFT", 0, 0)
			f.footer.text:SetPoint("RIGHT", f.footer, "RIGHT", 0, 0)
			f.footer.text:Show()
			lineH = SUMMARY_H
			-- the list or the mail at the bottom right, beside Stop preparing
			local btns, moves = FooterButtons(f), f.moves or {}
			if #moves > 0 and (tonumber(f.prepBtn:GetWidth()) or 90) + ButtonsWidth(btns) + ButtonsWidth(moves) > Inner() then
				secondH = 22
				PlaceCorners(f, moves, -lineH - secondH - 1)
			else
				for _, btn in ipairs(moves) do btns[#btns + 1] = btn end
			end
			PlaceButtons(f, btns, -lineH - 1)
		else
			f.footer.text:SetText("")
			f.footer.text:Hide()
		end
		-- the button: Prepare, or Stop preparing
		f.prepBtn:SetText(PrepText(action))
		f.prepBtn:ClearAllPoints()
		f.prepBtn:SetPoint("TOPLEFT", f.footer, "TOPLEFT", 0, -lineH)
		f.prepBtn:SetShown(action ~= "away")
		-- Put away beside it, under it when the tracker is too narrow, alone
		local away = f == TrackerUI.frame and TrackerUI.footerAway or false
		f.awayBtn:SetShown(away)
		if away then
			f.awayBtn:SetText(f.awayBtn:GetText()) -- fitted again, at today's scale
			local used = action ~= "away" and (tonumber(f.prepBtn:GetWidth()) or 90) + BUTTON_GAP or 0
			if used > 0 and used + (tonumber(f.awayBtn:GetWidth()) or 70) > Inner() then used, lineH = 0, lineH + 22 end
			f.awayBtn:ClearAllPoints()
			f.awayBtn:SetPoint("TOPLEFT", f.footer, "TOPLEFT", used, -lineH)
		end
		f.footer:SetHeight(lineH + secondH + 20)
		f.footer:Show()
		h = h + lineH + secondH + 22
	else
		f.prepBtn:Hide()
		f.awayBtn:Hide()
		f.footer:Hide()
	end
	f:SetHeight(h)
	return h
end

-- The shopping line: in the capitals (setting), and at any open bank.
local function ShopShown(look) return not look.shopCapitalOnly or ns.Stock.bankOpen or TrackerUI.InCapital() end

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
	if ns.Presets.Mode() then return end
	if TrackerUI.HiddenForFight() then return end
	local now = GetTime()
	if not TrackerUI.nextChange or now >= TrackerUI.nextChange then return TrackerUI.Refresh() end
	-- hidden (all buffs up, a closed sheet...): nothing to write until then
	if not f:IsVisible() then return end
	for _, row in ipairs(f.rows) do
		if row.timed and row.data and row:IsShown() then
			local text = row.timed == "raid" and RaidRight(row.data, now) or RowRight(row.data, now)
			if text ~= row.rightText then
				row.rightText = text
				row.right:SetText(text)
				if row.layoutKey == "list" then FitName(row, true) end
			end
		end
	end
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
	if c.bank + c.mail + c.alt + c.get + c.farm > 0 and ShopShown(look) then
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
	-- Put away in the footer: at the bank or the mailbox, no mode on, with
	-- something of a preset in the bags. The tracker shows for it.
	TrackerUI.footerAway = (ns.Stock.bankOpen or ns.Stock.mailOpen) and not ns.Presets.Mode() and not ns.InCombat()
		and not TrackerUI.fighting and #ns.Presets.WithInBags() > 0 or false
	-- preparing started or stopped at the auction house
	if (TrackerUI.Dock() or false) ~= (TrackerUI.docked or false)
		or (TrackerUI.docked and not f.dragging and DockShift() ~= (TrackerUI.shift or 0)) then TrackerUI.Place() end
	TrackerUI.SyncStrata()
	local p, how = ns.Presets.Active()
	-- docked to a closed character sheet: nothing to draw
	local parent = f:GetParent()
	if parent and not parent:IsVisible() then return end
	local look = ns.Look()
	local prep = ns.Presets.Preparing()
	if prep then
		TrackerUI.outKeys, f.outOfStock = nil, nil -- the shopping list: every line
		f.light, f.notInMode = nil, nil -- it counts every consumable, whatever the mode
		return TrackerUI.DrawPreparing(f, prep, look)
	end
	-- hidden in combat: nothing worked out until its end
	if TrackerUI.HiddenForFight() then TrackerUI.UpdateShown(p or false) return end
	local away = ns.Presets.PuttingAway()
	if away then
		TrackerUI.outKeys, f.outOfStock = nil, nil
		f.light, f.notInMode = nil, nil
		return TrackerUI.DrawPreparing(f, away, look, true)
	end
	f.light = ns.Presets.HasLight(p) and (ns.Presets.LightMode(p) and "on" or "off") or nil
	f.accent:Hide(); f.tag:Hide() -- preparing's color, also when nothing is drawn
	if f.lookPrep then ApplyFrameLook(f, look, false) end
	if TrackerUI.minWidth then
		TrackerUI.minWidth, TrackerUI.howWidth, TrackerUI.countWidth = nil, nil, nil
		f:SetWidth(Width())
	end
	local rows = ns.Tracker.Rows(p)
	-- the raid buffs: none in a fight (auras unreadable there, values from
	-- before it would look current); the redraw at its end brings them back
	local fight = TrackerUI.fighting or ns.InCombat()
	local raid = look.showRaid and not fight and ns.RaidBuffs and ns.RaidBuffs.Rows(p) or {}
	TrackerUI.NextChange(rows, raid)
	if not TrackerUI.fighting and not ns.InCombat() then
		-- a preset set to always, in a capital city: the place to restock,
		-- each one keeps its line
		local apart = how == "forced" and TrackerUI.InCapital()
		TrackerUI.outKeys = not apart and OutKeys(rows) or nil
	end
	-- "only rebuffs due" and nothing needs it: hidden (shown with
	-- an "All buffs up" line while the Settings tab is open)
	local due = false
	for _, d in ipairs(rows) do if DUE_STATES[d.state] then due = true break end end
	for _, d in ipairs(raid) do if DUE_STATES[d.state] then due = true break end end
	-- raid buffs without a preset (setting): the tracker shows for them
	TrackerUI.raidOnly = not p and #raid > 0
	TrackerUI.allUp = (p ~= nil or TrackerUI.raidOnly) and look.onlyDue and not due
	if not TrackerUI.UpdateShown(p or false) or not f:IsVisible() then return end
	local title, sub
	if p then
		title = p.name
		-- the conditions are in the editor; only "forced" is worth a line
		sub = how == "forced" and W.Color(ORANGE, L["always"]) or ""
	else
		title, sub = ns.DISPLAY_NAME, "" -- the line below says there is no preset
	end
	local shopText = ShopText(p, look)
	-- "all buffs up" only with a preset
	local icon = ns.ConfigUI and ns.ConfigUI.PresetIcon and ns.ConfigUI.PresetIcon(p) or ns.ICON
	local empty = (not p and #raid == 0 and (#ns.Presets.Mine() == 0 and "setup" or "nopreset")) or ((#rows == 0 and #raid == 0) and "noitems") or "allup"
	TrackerUI.footerButton = nil
	TrackerUI.footerAction = (shopText and p) and "prepare" or (TrackerUI.footerAway and "away") or nil
	TrackerUI.footerTip = shopText -- what is missing and where, in the button's tooltip
	local lines
	lines, f.notInMode = GroupOthers(rows, f.light == "on")
	lines = OnePerHand(lines)
	lines, f.outOfStock = GroupOut(lines, TrackerUI.outKeys)
	local h = Draw(f, title, sub, lines, raid, nil, look, GetTime(), empty, icon, TrackerUI.footerAction)
	if ns.RowClicks then ns.RowClicks.Update() end
	-- the rebuff button docked under the tracker follows its height
	if h ~= f.lastHeight then
		f.lastHeight = h
		if ns.Rebuff and ns.settings.rebuffPlacement == "tracker" then ns.Rebuff.Place() end
	end
end

-- Preparing a preset (the Prepare button): its consumables with the count in
-- the bags against the count to keep and, under each one missing, where the
-- rest comes from (bank, mail, other characters, to get). Every line shows,
-- "only rebuffs due" or not; no raid buffs.
function TrackerUI.PrepRows(p)
	local rows = {}
	local forKey = ns.Presets.PreparingFor()
	-- the surplus, where it can be put away: the bank or the mailbox open
	local extras = {}
	for _, item in ipairs(ns.TransferUI.ExtraHere()) do extras[item.id] = item.n end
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
				-- in this character's bank and mailbox: a click takes it there;
				-- in the mailbox of the one prepared for
				bank = ns.Transfer.HereBank(r, forKey), mail = mail, theirMail = forKey and r.fromMail or 0,
				how = how, extra = extra, state = r.need > 0 and "missing" or "active" }
		end
	end
	return rows
end

-- A Juju in the preset and no Cache of Mau'ari in the bags: it could not be
-- used. Not for another character: its bags are not known to hold one or not.
function TrackerUI.CacheMissing(p)
	if ns.Presets.PreparingFor() then return false end
	for _, e in ipairs(ns.Presets.Enabled(p)) do
		if ns.Stock.JujuBlocked(e.id) then return true end
	end
	return false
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
		lines[#lines + 1] = ns.Stock.bankOpen and { L["Click: take it out of the bank"], 0.4, 0.87, 0.4 }
			or { L["At the bank, a click on this line takes it."], 0.7, 0.7, 0.7 }
	end
	W.ItemTooltip(owner, d.id, lines, TrackerUI.PastTracker(owner))
end

-- Putting away: what the bags still hold of the preset, and where it goes.
function TrackerUI.AwayRows(p)
	local rows = {}
	for _, item in ipairs(ns.Presets.InBags(p)) do
		rows[#rows + 1] = { prep = true, away = true, id = item.id, bags = item.n, want = item.n, need = item.n,
			how = { ns.TransferUI.AwayTo(item.id) }, state = "missing" }
	end
	return rows
end

-- away: putting away, drawn the same way (its lines, its words).
function TrackerUI.DrawPreparing(f, p, look, away)
	TrackerUI.footerAway = false
	TrackerUI.raidOnly, TrackerUI.allUp = false, false
	if not TrackerUI.UpdateShown(p) or not f:IsVisible() then return end
	local rows = away and TrackerUI.AwayRows(p) or TrackerUI.PrepRows(p)
	-- the Cache of Mau'ari: to take from the open bank, on top, always in
	-- sight; else a reminder in the list, just before the first Juju
	local cache = not away and TrackerUI.CacheRow(p) or nil
	f.notice = cache and cache.cache == "bank" and ns.Stock.bankOpen and cache or nil
	if cache and not f.notice then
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
	if not look.compact then
		for _, d in ipairs(rows) do Measure(d) end
		if f.notice then Measure(f.notice) end
	end
	local forKey = not away and ns.Presets.PreparingFor() or nil
	local c = away and { total = #rows, ready = 0, get = 0 } or ns.Presets.ShoppingCounts(p, forKey)
	-- always a bottom line: it is where the preparation stops
	local shopText = c.total > 0 and (c.ready == c.total and L["All ready"] or L["%d/%d ready"]:format(c.ready, c.total))
		or L["Stop preparing"]
	if away then shopText = L["%d to put away"]:format(#rows) end
	-- what is left to get, at Auctionator's last prices ("+": some unknown)
	if shopText and c.get > 0 and ns.Auction.Available() then
		local cost, unknown = ns.Auction.Cost(p, forKey)
		if cost > 0 then shopText = shopText .. L[", to buy: %s"]:format(ns.Auction.Money(cost) .. (unknown > 0 and "+" or "")) end
	end
	-- the footer's button: the mail to the other character at the mailbox,
	-- else the Auctionator list
	TrackerUI.footerButton = nil
	if ns.Stock.mailOpen and forKey then
		local plan, inMail = ns.MailPrep.Plan()
		if plan and (#plan > 0 or inMail > 0) then
			TrackerUI.footerButton = "mail"
		end
	end
	if not TrackerUI.footerButton and c.get > 0 and ns.Auction.Available() then TrackerUI.footerButton = "list" end
	TrackerUI.footerAction = "stop"
	-- wide enough for the where-from column, each row of buttons and the
	-- summary on one line (the width set is back once stopped)
	local minWidth = ((look and look.width) or 214) + (howW > 0 and howW + HOW_GAP or 0)
	if c.total > 0 then
		f.prepBtn:SetText(PrepText("stop"))
		f.measureSummary:SetText(shopText)
		minWidth = math.max(minWidth, 2 * PAD + W.TextWidth(f.measureSummary))
		local btns, moves = FooterButtons(f), MoveButtons(f, minWidth - 2 * PAD)
		for _, btn in ipairs(btns) do btn:SetText(btn:GetText()) end -- fitted again, in its own font and at today's scale
		local buttons = (tonumber(f.prepBtn:GetWidth()) or 90) + ButtonsWidth(btns)
		buttons = math.max(buttons, ButtonsWidth(moves) - BUTTON_GAP)
		minWidth = math.max(minWidth, 2 * PAD + math.ceil(buttons))
	end
	TrackerUI.howWidth, TrackerUI.countWidth = howW, countW
	if TrackerUI.minWidth ~= minWidth then
		TrackerUI.minWidth = minWidth
		f:SetWidth(Width())
		f.content:SetWidth(Inner())
	end
	local all = setmetatable({ onlyDue = false }, { __index = look })
	local forName = forKey and (ns.db.chars[forKey].name or forKey)
	local h = Draw(f, p.name, W.Color(PREP_ACCENT, away and L["putting away"] or forName and L["preparing for %s"]:format(forName) or L["preparing"]), rows, {},
		c.total > 0 and shopText or nil, all, GetTime(), "prepnone",
		ns.ConfigUI and ns.ConfigUI.PresetIcon and ns.ConfigUI.PresetIcon(p) or ns.ICON, "stop", TrackerUI.PrepMaxHeight(f),
		(tonumber(look.prepLines) or 0) > 0 and look.prepLines or nil)
	if ns.RowClicks then ns.RowClicks.Update() end
	if h ~= f.lastHeight then
		f.lastHeight = h
		if ns.Rebuff and ns.settings.rebuffPlacement == "tracker" then ns.Rebuff.Place() end
	end
end

-- The bottom line clicked: prepares the active preset, or stops preparing.
function TrackerUI.FooterClick()
	local action = TrackerUI.footerAction
	if action == "stop" then
		if ns.Presets.PuttingAway() then ns.Presets.SetPuttingAway(nil) else ns.Presets.SetPreparing(nil) end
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
	local scale = math.min(look.scale or 1, room / Width())
	f:SetScale(scale)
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
	if opts and opts.rows then rows = opts.rows end
	rows, f.outOfStock = GroupOut(rows, OutKeys(rows))
	-- the shopping line as outside a capital city: there it shows only with
	-- its option, so the preview tells what the option changes
	Draw(f, L["Raid night"], "", rows, raid, nil, look, now, "allup", ns.ICON,
		not look.shopCapitalOnly and "prepare" or nil)
	return scale
end

-- An item the tracker has to do with: the preset's, or one drawn (another
-- elixir that covers one of them).
local function Concerns(id)
	local p = ns.Presets.Mode() or ns.Presets.Active()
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
	C_Timer.After(1, function()
		local pos, want = ns.settings.trackerPos, ns.Look().grow == "up" and "BOTTOMLEFT" or "TOPLEFT"
		if pos and pos[1] ~= want and not ns.InCombat() then TrackerUI.SavePosition() end
	end)
	-- several changes in one frame (loot, the end of a fight): one redraw
	ns.Tracker.Listen(TrackerUI.RequestRefresh)
	ns.Presets.Listen(TrackerUI.RequestRefresh)
	ns.Stock.Listen(TrackerUI.RequestRefresh)
	-- the game loads items for every addon (a link in the chat, a scan)
	local itemData = ns.Debounce(0.3, TrackerUI.Refresh, "tracker redraw (item data)")
	ns.On("GET_ITEM_INFO_RECEIVED", function(_, id) if Concerns(tonumber(id)) then itemData() end end)
	TrackerUI.ApplyLook()
	-- the tracker can hide in combat, docked too: it is not a protected frame,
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
	-- (its window shown or hidden later, a mail opened: TransferUI.Window)
	ns.On("MAIL_SHOW", function() C_Timer.After(0, TrackerUI.Refresh) end)
	ns.On("MAIL_CLOSED", function() TrackerUI.Refresh() end)
	-- the bank's tabs, shown a little after its window
	ns.On("BANKFRAME_OPENED", function()
		C_Timer.After(0.5, function() if TrackerUI.InWindow() then TrackerUI.RequestRefresh() end end)
	end)
	if CharacterFrame and CharacterFrame.HookScript then
		CharacterFrame:HookScript("OnShow", function()
			-- the tabs have their final place once the sheet is laid out
			C_Timer.After(0, function() if ns.settings.placement == "sheet" then TrackerUI.Place() end end)
			ns.Tracker.Snapshot()
			TrackerUI.Refresh()
		end)
	end
end
ns.RegisterModule(TrackerUI)
