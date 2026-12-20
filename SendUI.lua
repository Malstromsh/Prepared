-- ShConsums - SendUI
-- The summary of the mails to send, beside the Mail window: to whom, what, how
-- many mails, the postage. One click on Send and they go one after the other
-- (MailPrep.SendAll), exactly what it lists. A recipient that is neither one of
-- the account's characters nor a favorite is told before.
local _, ns = ...
local L = ns.L -- the client's language (Locales.lua)
local W = ns.Widgets

local SendUI = { name = "SendUI" }
ns.SendUI = SendUI

local PAD, WIDTH, BUTTON_H, MOST = 10, 250, 20, 12 -- MOST: items listed, the end of a longer list on one line
local BAR_H, BAR_GAP = 10, 2
local GREEN, ORANGE, RED, GREY = "66dd66", "ff9933", "ff4040", "999999"

local view = nil -- { choice, all, id }: what is asked for, while it is open

-- What the recipient is, in words; and whether the mails can go to it.
local function Status(r)
	if not r then return W.Color(GREY, L["Type who it goes to."]), false end
	if r.own then return W.Color(RED, L["This is the character you are playing."]), false end
	if r.noFull then return W.Color(RED, L["%s's full name is not known yet: log on %s once with the addon."]:format(r.name, r.name)), false end
	if r.key then return W.Color(GREEN, L["One of your characters: %s"]:format(r.name)), true end
	if r.favorite then return W.Color(GREEN, L["One of your favorites: %s"]:format(r.name)), true end
	if r.guild then return W.Color(ORANGE, L["%s is in your guild, but neither one of your characters nor a favorite. A mail sent cannot be taken back."]:format(r.name)), true end
	return W.Color(ORANGE, L["%s is neither one of your characters nor a favorite. Check the name: a mail sent cannot be taken back."]:format(r.name)), true
end

local function Recipient()
	if view.choice.forKey then
		local key = view.choice.forKey
		return { name = ns.Stock.FullName(key) or key, key = key, noFull = ns.Stock.NoFullName(key) }
	end
	return ns.Stock.Recipient(SendUI.frame.to:GetText())
end

-------------------------------------------------------------------------------
-- The favorites: characters of another account, friends. No warning for them.
-------------------------------------------------------------------------------
local function SetTo(name)
	if not (view and SendUI.frame) then return end
	SendUI.frame.to:SetText(name)
	SendUI.Draw()
end

-- Add, remove: at the end of the recipient's menu and the bank alt's.
-- added(name): once one is.
function SendUI.FavoriteTools(root, added)
	local add = root:CreateButton(L["Add a favorite"], function()
		W.Prompt(L["Full name of the character (of another account, a friend):"], "", function(name)
			name = ns.Stock.AddFavorite(name)
			if name and added then added(name) end
		end)
	end)
	W.ExplainEntry(add, L["Add a favorite"], L["A character of another account, a friend: mails go to it without a warning."])
	local list = ns.Stock.Favorites()
	if #list == 0 then return end
	local remove = root:CreateButton(L["Remove a favorite"])
	for _, name in ipairs(list) do
		remove:CreateButton(name, function()
			ns.Stock.RemoveFavorite(name)
			SendUI.Draw()
		end)
	end
end

local function RecipientMenu(_, root)
	if root.SetScrollMode then root:SetScrollMode(300) end
	for _, c in ipairs(ns.Stock.OtherChars()) do
		root:CreateButton(ns.ConfigUI.CharName(c, true), function() SetTo(ns.Stock.FullName(c.key) or c.name) end)
	end
	for _, name in ipairs(ns.Stock.Favorites()) do
		root:CreateButton(name, function() SetTo(name) end)
	end
	root:CreateDivider()
	SendUI.FavoriteTools(root, SetTo)
end

-------------------------------------------------------------------------------
-- The names suggested under the box as it is typed in: a click, or the arrows
-- then Enter or Tab.
-------------------------------------------------------------------------------
local SUGGEST, SUGGEST_H = 8, 18
local FROM = { char = L["character"], favorite = L["favorite"], guild = L["guild"] }

local function HideSuggestions()
	if SendUI.suggest then SendUI.suggest:Hide() end
end

local function PickSuggestion(name)
	HideSuggestions()
	SetTo(name)
	SendUI.frame.to:ClearFocus()
end

local function Highlight(s, at)
	s.at = at
	for i, row in ipairs(s.rows) do row.on:SetShown(i == at) end
end

local function CreateSuggestions(f)
	local s = CreateFrame("Frame", nil, f, "BackdropTemplate")
	SendUI.suggest = s
	if s.SetBackdrop then
		s:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
		s:SetBackdropColor(0.05, 0.05, 0.05, 0.98)
	end
	W.PixelBorder(s, 0.4, 0.4, 0.4, 1)
	s:SetPoint("TOPLEFT", f.to, "BOTTOMLEFT", -6, 0)
	s:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
	s:EnableMouse(true) -- not through it, to what it covers
	s.rows = {}
	for i = 1, SUGGEST do
		local row = CreateFrame("Button", nil, s)
		s.rows[i] = row
		row:SetHeight(SUGGEST_H)
		row:SetPoint("TOPLEFT", s, "TOPLEFT", 2, -2 - (i - 1) * SUGGEST_H)
		row:SetPoint("RIGHT", s, "RIGHT", -2, 0)
		row.on = row:CreateTexture(nil, "BACKGROUND")
		row.on:SetAllPoints(row)
		row.on:SetColorTexture(1, 0.82, 0, 0.2)
		row.from = W.Text(row, "GameFontDisableSmall")
		row.from:SetPoint("RIGHT", row, "RIGHT", -4, 0)
		row.name = W.Text(row, "GameFontHighlightSmall")
		row.name:SetPoint("LEFT", row, "LEFT", 4, 0)
		row.name:SetPoint("RIGHT", row.from, "LEFT", -6, 0)
		row.name:SetJustifyH("LEFT")
		if row.name.SetWordWrap then row.name:SetWordWrap(false) end
		row:SetScript("OnEnter", function() Highlight(s, i) end)
		-- as it is pressed: a click ends after the box lost the focus
		row:SetScript("OnMouseDown", function(self, button)
			if button == "LeftButton" then PickSuggestion(self.pick) end
		end)
	end
	s:Hide()
	return s
end

local function Suggest()
	local f = SendUI.frame
	local typed = f.to:GetText()
	local list = ns.Stock.Suggest(typed, SUGGEST)
	-- written in full already: nothing to complete
	if #list == 0 or (#list == 1 and list[1].name == typed) then return HideSuggestions() end
	local s = SendUI.suggest or CreateSuggestions(f)
	s:SetFrameLevel((tonumber(f:GetFrameLevel()) or 1) + 30)
	for i, row in ipairs(s.rows) do
		local c = list[i]
		row:SetShown(c ~= nil)
		if c then
			local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[c.class or ""]
			row.pick = c.name
			row.name:SetText(color and color.colorStr and ("|c" .. color.colorStr .. c.name .. "|r") or c.name)
			row.from:SetText(FROM[c.from])
		end
	end
	s.count = #list
	s:SetHeight(#list * SUGGEST_H + 4)
	s:Show()
	Highlight(s, 1)
end

-- Enter, Tab: the one lit; without any, the box is left. Never sends.
local function Validate(box)
	local s = SendUI.suggest
	if s and s:IsShown() then return PickSuggestion(s.rows[s.at].pick) end
	box:ClearFocus()
end

-------------------------------------------------------------------------------
-- The window.
-------------------------------------------------------------------------------
-- The mails under way: one block for each, green once gone, the one being filled
-- in gold as its stacks go in.
local function CreateBar(f)
	local bar = CreateFrame("Frame", nil, f)
	bar:SetHeight(BAR_H)
	bar.blocks = {}
	bar:Hide()
	return bar
end
local function DrawBar(job)
	local bar = SendUI.frame.bar
	local gap = job.total <= 30 and BAR_GAP or 0
	local width = (SendUI.frame.room - (job.total - 1) * gap) / job.total
	for i = 1, math.max(job.total, #bar.blocks) do
		local b = bar.blocks[i]
		if not b then
			b = { back = bar:CreateTexture(nil, "BACKGROUND"), fill = bar:CreateTexture(nil, "ARTWORK") }
			b.back:SetColorTexture(1, 1, 1, 0.15)
			bar.blocks[i] = b
		end
		local part = i > job.total and 0 or i <= job.sent and 1 or i == job.sent + 1 and job.part or 0
		b.back:SetShown(i <= job.total)
		b.fill:SetShown(part > 0)
		for _, t in pairs(b) do
			t:ClearAllPoints()
			t:SetPoint("TOPLEFT", bar, "TOPLEFT", (i - 1) * (width + gap), 0)
			t:SetSize(math.max(1, t == b.fill and width * part or width), BAR_H)
		end
		if part == 1 then b.fill:SetColorTexture(0.4, 0.87, 0.4, 1) else b.fill:SetColorTexture(1, 0.82, 0, 1) end
	end
end

local function Create()
	local f = W.SideWindow("PreparedSend", WIDTH, PAD, function() end, function() end)
	SendUI.frame = f
	f.gear:Hide()
	f.sub:Hide()
	f.titleIcon:SetTexture("Interface\\Icons\\INV_Letter_15")
	f.close:SetScript("OnClick", function()
		ns.MailPrep.Stop()
		SendUI.Close()
	end)
	f.to = ns.Skin.Track("editbox", CreateFrame("EditBox", nil, f, "InputBoxTemplate"))
	f.to:SetHeight(20)
	f.to:SetAutoFocus(false)
	f.to:SetMaxLetters(60)
	if f.to.SetFontObject then f.to:SetFontObject("GameFontHighlightSmall") end
	f.to:SetScript("OnTextChanged", function(_, user)
		if not (user and view) then return end
		SendUI.Draw()
		if view then Suggest() end
	end)
	f.to:SetScript("OnEnterPressed", Validate)
	f.to:SetScript("OnTabPressed", Validate)
	if f.to.SetAltArrowKeyMode then f.to:SetAltArrowKeyMode(false) end -- the arrows without Alt
	f.to:SetScript("OnArrowPressed", function(_, key)
		local s = SendUI.suggest
		local step = key == "DOWN" and 1 or key == "UP" and -1
		if not (step and s and s:IsShown()) then return end
		Highlight(s, (s.at - 1 + step) % s.count + 1)
	end)
	f.to:SetScript("OnEscapePressed", function(self)
		if SendUI.suggest and SendUI.suggest:IsShown() then return HideSuggestions() end
		self:ClearFocus()
	end)
	-- the mouse pressed on a name takes the focus first: the list stays for it
	f.to:SetScript("OnEditFocusLost", function()
		if SendUI.suggest and SendUI.suggest:IsMouseOver() == true then return end
		HideSuggestions()
	end)
	f.pick = W.DropButton(f, WIDTH - 2 * PAD, RecipientMenu)
	f.pick:SetText(L["Characters and favorites"])
	local function Text(template)
		local t = W.Text(f, template)
		t:SetJustifyH("LEFT")
		if t.SetWordWrap then t:SetWordWrap(true) end
		return t
	end
	f.status = Text("GameFontHighlightSmall")
	f.bar = CreateBar(f)
	f.favorite = W.Check(f, L["Add to favorites"])
	f.items = Text("GameFontHighlightSmall")
	f.cost = Text("GameFontHighlightSmall")
	f.send = W.Button(f, L["Send"], 60, BUTTON_H)
	f.attach = W.Button(f, L["Attach only"], 60, BUTTON_H)
	f.stop = W.Button(f, L["Stop"], 60, BUTTON_H)
	f.send:SetScript("OnClick", function() SendUI.Send() end)
	f.attach:SetScript("OnClick", function() SendUI.Attach() end)
	f.stop:SetScript("OnClick", function() ns.MailPrep.Stop() end)
	f.attach:SetScript("OnEnter", function(self)
		W.TooltipAbove(self)
		GameTooltip:SetText(L["Attach only"])
		GameTooltip:AddLine(L["Fills one mail: you click Send in the mailbox, then the next one is filled."], 1, 1, 1, true)
		GameTooltip:Show()
	end)
	f.attach:SetScript("OnLeave", function() GameTooltip:Hide() end)
	-- as wide as its two buttons side by side, the longer text of the first
	f.send:SetText(L["Send anyway"])
	f.send:SetWidth(1); f.attach:SetWidth(1)
	local both = (tonumber(f.send:GetWidth()) or 0) + 6 + (tonumber(f.attach:GetWidth()) or 0)
	f.room = math.max(WIDTH - 2 * PAD, math.ceil(both))
	f:SetWidth(f.room + 2 * PAD)
	f.pick:SetWidth(f.room)
	f:Hide()
	return f
end

local function Height(fs, room)
	local h = tonumber(fs:GetStringHeight()) or 0
	return h > 0 and h or 12 * math.max(1, math.ceil(W.TextWidth(fs) / room))
end

-- On the right of the Mail window as it is opened, then still: that one grows and
-- shrinks with its lines as the mails go. Where the player drags it, left there.
local function Place(f)
	local beside = ns.TransferUI.frame
	local right, top = tonumber(beside:GetRight()), tonumber(beside:GetTop())
	f:ClearAllPoints()
	-- (a child of it: the same units)
	if right and top then f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", right + 4, top)
	else f:SetPoint("TOPLEFT", beside, "TOPRIGHT", 4, 0) end
end

-- As things are: the bags, the name typed, the mails already gone.
function SendUI.Draw()
	local f = SendUI.frame
	if not (f and view) then return end
	local job = ns.MailPrep.Sending()
	if not ns.Stock.mailOpen or ns.InCombat() then return SendUI.Close() end
	local plan = job and view.plan or (ns.MailPrep.Plan(view.choice, view.all, view.id))
	if #plan == 0 then return SendUI.Close() end
	view.plan = plan
	local mails, stacks = ns.MailPrep.Mails(plan)
	ns.TrackerUI.PaintLike(f)
	f.name:SetText(mails == 1 and L["Send a mail"] or L["Send %d mails"]:format(mails))
	local forKey = view.choice.forKey
	local y, room = -PAD - 20, f.room
	local function Put(w, h, x)
		w:ClearAllPoints()
		w:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + (x or 0), y)
		if w.SetHeight and h then y = y - h end
		w:Show()
	end
	local function PutText(fs, text)
		fs:SetWidth(room)
		fs:SetText(text)
		Put(fs)
		y = y - Height(fs, room) - 6
	end
	if job or forKey then HideSuggestions() end
	f.to:SetShown(not (job or forKey)); f.pick:SetShown(not (job or forKey))
	local ok, unknown = false, false
	if job then
		f.favorite:Hide()
		PutText(f.status, L["Sending %d/%d to %s"]:format(math.min(job.sent + 1, job.total), job.total, job.to))
		f.bar:SetWidth(room)
		DrawBar(job)
		Put(f.bar, BAR_H)
		y = y - 8
	else
		f.bar:Hide()
		if not forKey then
			f.to:SetWidth(room - 6)
			Put(f.to, 24, 6) -- its border sticks out on the left
			Put(f.pick, 28)
		end
		local r, text = Recipient(), nil
		text, ok = Status(r)
		unknown = r ~= nil and ok and not (r.key or r.favorite)
		PutText(f.status, text)
		if unknown then Put(f.favorite, 26) else f.favorite:Hide(); f.favorite:SetChecked(false) end
	end
	local lines = {}
	local shown = #plan > MOST and MOST - 1 or #plan
	for i = 1, shown do lines[i] = W.IconName(plan[i].id) .. " x" .. plan[i].n end
	if shown < #plan then lines[#lines + 1] = W.Color(GREY, L["and %d more"]:format(#plan - shown)) end
	f.items:SetWidth(room)
	f.items:SetText(table.concat(lines, "\n"))
	Put(f.items)
	local h = tonumber(f.items:GetStringHeight()) or 0
	y = y - (h > 0 and h or 14 * #lines) - 6
	local postage = ns.MailPrep.Postage(stacks)
	local short = GetMoney and postage > (tonumber(GetMoney()) or postage)
	PutText(f.cost, L["%d stack(s), postage %s"]:format(stacks, ns.Auction.Money(postage))
		.. (short and " " .. W.Color(RED, L["(not enough money)"]) or ""))
	f.send:SetShown(not job); f.attach:SetShown(not job); f.stop:SetShown(job ~= nil)
	if job then
		f.stop:SetWidth(room)
		f.stop:SetEnabled(not job.stop)
		Put(f.stop)
	else
		f.send:SetText(unknown and L["Send anyway"] or L["Send"])
		f.send:SetEnabled(ok and not short)
		f.send:SetWidth(1); f.attach:SetWidth(1)
		local a, b = tonumber(f.send:GetWidth()) or 80, tonumber(f.attach:GetWidth()) or 80
		local more = math.max(0, math.floor((room - 6 - a - b) / 2))
		f.send:SetWidth(a + more); f.attach:SetWidth(b + more)
		Put(f.send); Put(f.attach, nil, a + more + 6)
	end
	f:SetHeight(-y + BUTTON_H + PAD)
end

function SendUI.Close()
	view = nil
	HideSuggestions()
	if SendUI.frame then SendUI.frame:Hide() end
end

-- From a button of the Mail window, or a line's click.
function SendUI.Open(choice, all, id)
	if ns.MailPrep.Sending() or not ns.MailPrep.Ready(choice, all, id) then return end
	local f = SendUI.frame or Create()
	local beside = ns.TransferUI.frame
	if f:GetParent() ~= beside then f:SetParent(beside) end
	f:SetFrameStrata(beside:GetFrameStrata())
	f:SetFrameLevel((tonumber(beside:GetFrameLevel()) or 1) + 20)
	view = { choice = choice, all = all, id = id }
	f.favorite:SetChecked(false)
	f.to:SetText(not choice.forKey and ns.Stock.BankAltName() or "")
	Place(f)
	f:Show()
	SendUI.Draw()
end

-- The player's click: what is listed, to who is written there. To a stranger, a
-- dialog asks first; agreed: the name it was asked for, the same summary.
function SendUI.Send(agreed)
	if not view or ns.MailPrep.Sending() then return end
	local r = Recipient()
	local _, ok = Status(r)
	if not ok then return end
	local stranger = not (r.key or r.favorite)
	if stranger and agreed ~= r.name then
		if agreed then return SendUI.Draw() end -- another name since
		local asked = view
		local mails = ns.MailPrep.Mails(view.plan)
		local text = L["Send %d mail(s) to %s?"]:format(mails, W.Color(ORANGE, r.name)) .. "\n\n"
			.. (r.guild and L["In your guild, but neither one of your characters nor a favorite."] or L["Neither one of your characters nor a favorite."])
			.. " " .. L["A mail sent cannot be taken back."]
		-- (the dialog formats its text: a % typed in the name)
		return W.Confirm(text:gsub("%%", "%%%%") .. "", function()
			if view == asked then SendUI.Send(r.name) end
		end, L["Send"], CANCEL or L["Cancel"])
	end
	if stranger and SendUI.frame.favorite:GetChecked() then ns.Stock.AddFavorite(r.name) end
	-- not what was listed any more (the bags changed since): shown again first
	local now, same = ns.MailPrep.Plan(view.choice, view.all, view.id), true
	for i = 1, math.max(#now, #view.plan) do
		local a, b = now[i], view.plan[i]
		same = same and a ~= nil and b ~= nil and a.id == b.id and a.n == b.n
	end
	if not same then return SendUI.Draw() end
	SendUI.frame.to:ClearFocus()
	ns.MailPrep.SendAll(view.choice, view.plan, r.name, SendUI.Progress)
	SendUI.Draw()
end

-- Each mail gone, then the end; stack: one more in the mail, the bar alone.
function SendUI.Progress(stack)
	local job = ns.MailPrep.Sending()
	if stack then
		if job and view and SendUI.frame.bar:IsShown() then DrawBar(job) end
		return
	end
	if job then return SendUI.Draw() end
	SendUI.Close()
end

-- One mail filled, as it is: the player sends it.
function SendUI.Attach()
	if not view then return end
	local r, v = Recipient(), view
	if r and (r.own or r.noFull) then r = nil end
	SendUI.Close()
	ns.MailPrep.Fill(v.choice, v.all, v.id, false, r and r.name or nil)
end

function SendUI.OnLogin()
	ns.Stock.Listen(function()
		if view then SendUI.Draw() end
	end)
end
ns.RegisterModule(SendUI)
