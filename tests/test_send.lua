-- The summary of the mails to send, and its one click: SendAll sends them one after
-- the other, what was listed and nothing else (SendUI.lua, Transfer.lua).
local MONGOOSE, TITANS = 13452, 13510

function SETUP()
	ShConsumsDB = { chars = {} }
	WOW.UseBags({ [0] = 16, [1] = 16, [2] = 16 })
	WOW.items[MONGOOSE] = { name = "Elixir of the Mongoose", stack = 5 }
	WOW.items[TITANS] = { name = "Flask of the Titans", stack = 5 }
	StaticPopupDialogs = {}
	StaticPopup_Show = function(name, _, _, data) WOW.popup = { text = StaticPopupDialogs[name].text, yes = StaticPopupDialogs[name].button1, data = data } end
	WOW.money = 100000
	GetMoney = function() return WOW.money end
	-- the server: each mail answered a moment later
	local send = SendMail
	SendMail = function(name, subject, body)
		send(name, subject, body)
		C_Timer.After(0.3, function()
			if WOW.answer == "none" then return end
			if WOW.answer == "failed" then return WOW.Fire("MAIL_FAILED") end
			for _, a in pairs(WOW.sendMail) do WOW.slots[a.bag][a.slot] = nil end
			WOW.sendMail = {}
			WOW.Fire("MAIL_SUCCESS"); WOW.Fire("MAIL_SEND_SUCCESS"); WOW.Fire("BAG_UPDATE_DELAYED")
		end)
	end
	ClearSendMail = function()
		for _, a in pairs(WOW.sendMail) do WOW.slots[a.bag][a.slot].locked = nil end
		WOW.sendMail = {}
	end
end

function RUN()
	login(); WOW.Advance(4)
	local ns = ShConsums
	local P, U, S, M = ns.Presets, ns.TransferUI, ns.Stock, ns.MailPrep
	local function Char(name, full) ns.db.chars[name .. "-Bite"] = { faction = ns.char.faction, realm = "Bite", name = name, fullName = full, class = "DRUID", classID = 11, bags = {}, bank = {}, mail = {} } end
	Char("Mule", "Mule Hurlenfer")
	local p = P.New("Raid")
	p.cond = { instance = { raid = true } }
	P.AddItem(p, MONGOOSE).want = 20
	P.AddItem(p, TITANS).want = 2
	P.Changed()
	local function Set(stacks, n)
		for bag = 0, 2 do for i = 1, 16 do WOW.slots[bag][i] = nil end end
		for i = 1, stacks do WOW.slots[i > 16 and 1 or 0][(i - 1) % 16 + 1] = { MONGOOSE, n or 5 } end
		WOW.chat, WOW.sendMail, WOW.sent, WOW.answer = {}, {}, {}, nil
		WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Advance(1)
		U.Open(); WOW.Advance(0.1)
	end
	local function Total() local n = 0; for _, m in ipairs(WOW.sent) do for _, a in pairs(m.items) do n = n + a[2] end end return n end
	local function Type(f, text) f.to:SetText(text); f.to.scripts.OnTextChanged(f.to, true) end
	WOW.Mail(true); Set(30)
	local all = U.frame.all
	eq(all.text, "Send all", "the Mail window's button")

	-- no bank alt: nobody yet, nothing can go
	all:Click()
	local f = PreparedSend
	check(f:IsVisible() and f.name.text == "Send 3 mails", "the summary: " .. tostring(f.name.text))
	check(f.items.text:find("Mongoose x150", 1, true) and f.cost.text:find("30 stack", 1, true), "what, how many stacks")
	eq(M.Postage(30), 900, "the postage")
	U.frame.GetRight, U.frame.GetTop = function() return 500 end, function() return 600 end; f.close:Click(); all:Click()
	check(f.point[2] == UIParent and f.point[4] == 504 and f.point[5] == 600, "on the right of the Mail window")
	U.frame.GetRight, U.frame.GetTop = function() return 700 end, function() return 650 end; U.Update(); ns.SendUI.Draw()
	check(f.point[4] == 504 and f.point[5] == 600, "the Mail window grows: it stays still")
	U.frame.GetRight, U.frame.GetTop = nil, nil
	check(not f.send:IsEnabled() and f.status.text:find("Type who", 1, true), "nobody: not sent")
	f.send:Click(); WOW.Advance(3); eq(#WOW.sent, 0, "not even by a click")
	-- one of the account's: by its first name too, sent to its full one
	Type(f, " mule ")
	check(f.send:IsEnabled() and f.send.text == "Send" and f.status.text:find("One of your characters: Mule Hurlenfer", 1, true) and not f.favorite:IsShown(), "mine: no warning")
	Type(f, ns.char.name); check(not f.send:IsEnabled(), "to oneself: no")
	-- a stranger: told
	Type(f, "Mulee")
	check(f.send.text == "Send anyway" and f.status.text:find("ff9933Mulee is neither", 1, true) and f.favorite:IsShown(), "a stranger: the warning")
	f.to:ClearFocus()
	-- names suggested as it is typed: mine, the favorites, the guild; never asked for
	IsInGuild = function() return true end
	local roster = { { "Mulgore Vent-Bite", "MAGE" }, { "Anna Mulder-Bite", "ROGUE" }, { "Élan Noir-Bite", "DRUID" }, { WOW.SECRET, "MAGE" }, { "Mule Hurlenfer-Bite", "DRUID" } }
	GetNumGuildMembers = function() return #roster end
	GetGuildRosterInfo = function(i) return roster[i][1], nil, nil, nil, nil, nil, nil, nil, nil, nil, roster[i][2] end
	C_GuildInfo = { GuildRoster = function() error("asked for: blocked on Forever") end }
	WOW.Fire("GUILD_ROSTER_UPDATE"); S.AddFavorite("Mulan Elsewhere")
	local function List()
		local s, out = ns.SendUI.suggest, {}
		if not (s and s:IsShown()) then return "" end
		for i, r in ipairs(s.rows) do if r:IsShown() then out[#out + 1] = (s.at == i and ">" or "") .. r.pick .. " " .. r.from.text end end
		return table.concat(out, ", ")
	end
	Type(f, "mul")
	eq(List(), ">Mule Hurlenfer character, Mulan Elsewhere favorite, Mulgore Vent guild, Anna Mulder guild", "in order, each once")
	local function Key(script, ...) f.to.scripts[script](f.to, ...) end
	Key("OnArrowPressed", "DOWN"); Key("OnArrowPressed", "DOWN"); Key("OnEnterPressed")
	check(f.to:GetText() == "Mulgore Vent" and List() == "" and #WOW.sent == 0, "the arrows, Enter: written, not sent")
	check(f.send.text == "Send anyway" and f.status.text:find("is in your guild", 1, true), "of the guild: told, still a warning")
	Type(f, "mul"); Key("OnArrowPressed", "UP"); Key("OnTabPressed"); eq(f.to:GetText(), "Anna Mulder", "up from the first: the last; Tab")
	Type(f, "él"); 
	-- the game: the focus lost as the mouse is pressed, then the press
	local sug = ns.SendUI.suggest
	sug.IsMouseOver = function() return true end
	Key("OnEditFocusLost"); check(sug:IsShown(), "the list stays under the mouse")
	sug.rows[1].scripts.OnMouseDown(sug.rows[1], "LeftButton"); sug.IsMouseOver = function() return false end
	eq(f.to:GetText(), "Élan Noir", "an accent, a click")
	Type(f, "mul"); Key("OnEditFocusLost"); eq(List(), "", "a click elsewhere: closed")
	Type(f, "mul"); Key("OnEscapePressed"); check(List() == "" and f:IsVisible(), "Escape: the list alone")
	Type(f, "Anna Mulder"); eq(List(), "", "written in full: none"); Type(f, ""); eq(List(), "", "nothing typed: none")
	Type(f, "zz"); eq(List(), "", "nobody")
	S.RemoveFavorite("Mulan Elsewhere"); IsInGuild = nil; WOW.Fire("GUILD_ROSTER_UPDATE")
	-- two of the same first name: not guessed
	Char("Other"); ns.db.chars["Other-Bite"].name = "Mule"; Type(f, "Mule")
	check(f.send.text == "Send anyway", "two Mules: not guessed"); ns.db.chars["Other-Bite"] = nil

	-- one click: all of them, what was listed
	Type(f, "mule"); f.send:Click()
	check(f.stop:IsVisible() and not f.send:IsShown() and f.status.text:find("Sending 1/3 to Mule Hurlenfer", 1, true), "under way")
	WOW.Advance(60)
	eq(#WOW.sent .. " " .. Total() .. " " .. WOW.sent[3].to, "3 150 Mule Hurlenfer", "three mails, one click")
	eq(WOW.sent[1].subject .. " " .. WOW.sent[3].subject, "Prepared: Raid [1/3] Prepared: Raid [3/3]", "numbered, as Kerzo groups them")
	check(chatContains("sent to Mule Hurlenfer") and not chatContains("Stopped") and not M.Sending() and not f:IsVisible(), "said, closed")
	eq(ns.db.chars["Mule-Bite"].mail[MONGOOSE], 150, "in its mailbox")

	-- a favorite: kept by the box, no warning the next time, a bank alt too
	Set(2); all:Click(); Type(f, "Alt Elsewhere"); f.favorite:SetChecked(true); f.send:Click(); WOW.Advance(20)
	check(#WOW.sent == 0 and WOW.popup and WOW.popup.text:find("Send 1 mail(s) to |cffff9933Alt Elsewhere|r?", 1, true) and WOW.popup.yes == "Send", "a stranger: asked first")
	check(#S.Favorites() == 0, "not a favorite before the answer")
	-- another name written, the summary closed: that answer is for nothing
	Type(f, "Someone"); WOW.popup.data.onAccept(); WOW.Advance(5); eq(#WOW.sent, 0, "another name since: not sent")
	f.close:Click(); WOW.popup.data.onAccept(); WOW.Advance(5); eq(#WOW.sent, 0, "closed since: not sent")
	all:Click(); Type(f, "Alt Elsewhere"); f.favorite:SetChecked(true); f.send:Click(); WOW.popup.data.onAccept(); WOW.popup = nil; WOW.Advance(20)
	eq(#WOW.sent .. WOW.sent[1].to, "1Alt Elsewhere", "sent")
	Set(2); all:Click(); Type(f, "alt elsewhere")
	check(f.send.text == "Send" and f.status.text:find("favorites: Alt Elsewhere", 1, true), "a favorite now")
	f.close:Click(); check(not f:IsVisible() and U.frame:IsVisible(), "closed: nothing sent")
	U.frame.gear:Click(); WOW.MenuClick("Alt Elsewhere")
	eq(S.BankAltName(), "Alt Elsewhere", "the bank alt, of another account")
	eq(S.BankAlt(), nil, "not one of this one's"); check(WOW.lastMenu, "menu")
	all:Click(); check(f.to:GetText() == "Alt Elsewhere" and f.send:IsEnabled(), "written there"); f.send:Click(); WOW.Advance(20)
	check(#WOW.sent == 1 and not WOW.popup, "two clicks in all, nothing asked")
	S.RemoveFavorite("Alt Elsewhere"); eq(S.BankAltName(), nil, "removed: no bank alt")
	S.SetBankAlt("Mule-Bite")

	-- an extra: a part of a stack split off
	Set(5); p.items[1].want = 18; P.Changed(); WOW.Advance(0.1)
	U.frame.extra:Click(); check(f.items.text:find("x7", 1, true), "the surplus"); f.send:Click(); WOW.Advance(20)
	eq(Total() .. " " .. WOW.Have(MONGOOSE), "7 18", "exactly")
	p.items[1].want = 20; P.Changed()

	-- one mail: no number; a long name cut the same in each, not inside an accent
	eq(WOW.sent[1].subject, "Prepared: Raid", "a mail alone")
	p.name = ("é"):rep(40); Set(30); all:Click(); f.send:Click(); WOW.Advance(60)
	local base, n = WOW.sent[3].subject:match("^(.-) (%[3/3%])$")
	check(n and #WOW.sent[3].subject <= 64 and (#base - #"Prepared: ") % 2 == 0 and WOW.sent[1].subject == base .. " [1/3]", "a long name: " .. #WOW.sent[3].subject)
	p.name = "Raid"
	-- the bar: a block for each mail, the one under way filled as its stacks go in
	local widths, progress = {}, ns.SendUI.Progress
	ns.SendUI.Progress = function(stack)
		progress(stack)
		local fill = f.bar.blocks[2].fill
		if stack and M.Sending().sent == 1 then widths[#widths + 1] = fill:IsShown() and fill:GetWidth() or 0 end
	end
	Set(30); all:Click(); check(f:IsShown() and not f.bar:IsShown(), "before Send: no bar"); f.send:Click()
	ns.SendUI.Progress = progress
	local b = f.bar.blocks
	check(f.bar:IsShown() and #b == 3 and not b[2].fill:IsShown() and not b[3].fill:IsShown(), "three blocks")
	check(b[1].fill:IsShown() and b[1].fill:GetWidth() < b[1].back:GetWidth(), "the first not full before it is gone")
	for _ = 1, 400 do if #WOW.sent == 2 then break end WOW.Advance(0.05) end
	local rises = #widths == 13
	for k = 2, #widths do rises = rises and widths[k] > widths[k - 1] end
	check(rises and widths[#widths] < b[2].back:GetWidth(), "the second grows with its 12 stacks: " .. table.concat(widths, " "))
	check(b[1].fill:GetWidth() == b[1].back:GetWidth() and not b[3].fill:IsShown(), "the first gone: its block full")
	check(math.abs(b[3].back.point[4] + b[3].back:GetWidth() - f.room) < 0.01, "as wide as the window's inside")
	WOW.Advance(60); check(not f:IsVisible(), "all gone: closed")
	-- stopped: the mail under way ends, no other
	Set(30); all:Click(); f.send:Click()
	for _ = 1, 400 do if #WOW.sent == 1 then break end WOW.Advance(0.05) end
	f.stop:Click(); WOW.Advance(30)
	eq(#WOW.sent, 1, "no more")
	check(chatContains("Stopped: 1 of 3") and not M.Sending() and not next(WOW.sendMail), "said")
	-- refused by the game
	Set(30); WOW.answer = "failed"; all:Click(); f.send:Click(); WOW.Advance(60)
	check(#WOW.sent == 1 and chatContains("refused") and chatContains("Stopped: 0 of 3") and WOW.Have(MONGOOSE) == 150, "refused: stops, all in the bags")
	-- no answer: not sent again
	Set(30); WOW.answer = "none"; all:Click(); f.send:Click(); WOW.Advance(60)
	check(#WOW.sent == 1 and chatContains("No answer"), "no answer: stops, told")
	ClearSendMail()
	-- the mailbox closed, a fight
	for _, how in ipairs({ "closed", "fight" }) do
		Set(30); all:Click(); f.send:Click(); WOW.Advance(0.5)
		if how == "closed" then WOW.Mail(false) else WOW.state.combat = true end
		WOW.Advance(30)
		check(#WOW.sent == 1 and not M.Sending() and not f:IsVisible() and chatContains("Stopped: 1 of 3"), how .. ": no other goes")
		WOW.state.combat = false; ClearSendMail(); WOW.Mail(true)
	end
	-- something else in the mail, gold in it: not sent
	GetSendMailMoney = function() return 500 end
	Set(2); all:Click(); f.send:Click(); WOW.Advance(10)
	check(#WOW.sent == 0 and chatContains("does not hold what was listed"), "gold written there: not sent")
	GetSendMailMoney = nil
	-- no money for the postage
	WOW.money = 10; Set(2); all:Click()
	check(not f.send:IsEnabled() and f.cost.text:find("not enough money", 1, true), "no money")
	WOW.money = 100000
	-- the bags changed after it was drawn: shown again, not sent
	Set(2); all:Click(); WOW.slots[0][3] = { MONGOOSE, 5 }; f.send:Click()
	check(not M.Sending() and f.items.text:find("x15", 1, true), "shown again"); f.close:Click()

	-- for another character: to it alone
	ns.db.chars["Mule-Bite"].mail = {}
	P.SetPreparing(p.id, "Mule-Bite"); Set(4); WOW.Advance(0.1)
	U.frame.extra:Click()
	check(not f.to:IsShown() and not f.pick:IsShown() and f.status.text:find("Mule Hurlenfer", 1, true), "no other name")
	f.send:Click(); WOW.Advance(20); eq(#WOW.sent .. WOW.sent[1].to, "1Mule Hurlenfer", "sent to it")
end
