-- What leaves the bags from the Bank / Mail window: Store extra, Store all, and at
-- the mailbox Attach only: WOW.Send is the player's click (test_send.lua: the addon's).
local MONGOOSE, TITANS = 13452, 13510

function SETUP()
	ShConsumsDB = { settings = { dockOffsets = { bank = { 1, 2 }, mail = { 3, 4 }, auction = { 5, 6 } } }, chars = { ["Chat-Bite"] = { name = "Chat", realm = "Bite", puttingAway = 1 },
		["Old-Bite"] = { name = "Old", realm = "Bite", puttingAway = 2 } } }
	WOW.UseBags({ [0] = 16, [1] = 16, [-1] = 4, [5] = 2 })
	WOW.items[MONGOOSE] = { name = "Elixir of the Mongoose", stack = 5 }
	WOW.items[TITANS] = { name = "Flask of the Titans", stack = 5 }
	StaticPopupDialogs = {}
	StaticPopup_Show = function(name, _, _, data) WOW.popup = { text = StaticPopupDialogs[name].text, yes = StaticPopupDialogs[name].button1, data = data } end
	SendMailNameEditBox = CreateFrame("EditBox", "SendMailNameEditBox")
	SendMailSubjectEditBox = CreateFrame("EditBox", "SendMailSubjectEditBox")
end

function RUN()
	login(); WOW.Advance(4)
	local ns = ShConsums
	local P, U, S = ns.Presets, ns.TransferUI, WOW.slots
	-- a mode of an earlier version, saved: gone without a word
	for key, c in pairs(ns.db.chars) do eq(c.puttingAway, nil, key .. ": the old mode cleared") end
	check(ns.settings.dockOffsets.bank == nil and ns.settings.dockOffsets.mail == nil and ns.settings.dockOffsets.auction, "the tracker's places beside the bank and the mailbox too, not the auction house's")
	eq(#WOW.chat, 0, "without a word")
	ns.db.chars["Old-Bite"] = nil

	ns.TrackerUI.Place()
	local p = P.New("Raid")
	p.cond = { instance = { raid = true } }
	P.AddItem(p, MONGOOSE).want = 20
	P.AddItem(p, TITANS).want = 2
	P.Changed()
	local function Set(bags, bank)
		for _, bag in ipairs({ 0, 1, -1, 5 }) do for i = 1, 16 do S[bag][i] = nil end end
		for i, s in pairs(bags) do S[0][i] = s end
		for i, s in pairs(bank or {}) do S[-1][i] = s end
		WOW.popup, WOW.chat, WOW.moves, WOW.sendMail, WOW.sent = nil, {}, 0, {}, {}
		WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Advance(1)
		if U.Kind() then U.Open(); WOW.Advance(0.1) end
	end
	local function Tip(b)
		local lines, add = {}, GameTooltip.AddLine
		GameTooltip.AddLine = function(_, l) lines[#lines + 1] = l end
		b.scripts.OnEnter(b); b.scripts.OnLeave(b)
		GameTooltip.AddLine = add
		return table.concat(lines, " / ")
	end
	local function Line(id) for _, r in ipairs(U.frame.rows) do if r:IsShown() and r.data and r.data.id == id then return r end end end
	local function Sent()
		local n = {}
		for _, a in pairs(WOW.sendMail) do n[a[1]] = (n[a[1]] or 0) + a[2] end
		return (n[MONGOOSE] or 0) .. "/" .. (n[TITANS] or 0)
	end
	local function Have() return WOW.Have(MONGOOSE) .. "/" .. WOW.Have(TITANS) end
	WOW.Bank(true); Set({ { TITANS, 1 } })
	local extra, all = U.frame.extra, U.frame.all

	-- all of the list, under the count to keep too; nothing else
	Set({ { MONGOOSE, 4 }, { 99, 1 }, { TITANS, 3 } }, { { MONGOOSE, 2 } })
	check(Tip(all):find("4 .*Mongoose") and Tip(all):find("3 .*Titans"), "Store all: what it stores")
	check(Tip(extra) == "" and not GameTooltip:IsShown(), "Store extra: its line says it, no tooltip")
	all:Click(); WOW.Advance(8)
	eq(Have(), "0/0", "all stored")
	eq(S[-1][1][2], 5, "the stack there completed first")
	eq(S[0][2][1], 99, "what is not in the list stays")
	check(not all:IsShown() and not extra:IsShown() and U.frame.take:IsShown() and #WOW.chat == 0, "nothing left in the bags: only to take back")

	-- the surplus: 20 kept of 35, whatever the stacks
	WOW.items[MONGOOSE].stack = 20
	Set({ { MONGOOSE, 15 }, { MONGOOSE, 15 }, { MONGOOSE, 5 }, { TITANS, 2 } })
	extra:Click(); WOW.Advance(10)
	eq(Have() .. " " .. WOW.Have(MONGOOSE, true), "20/2 15", "20 kept, 15 stored")
	eq(S[0][1][2], 20, "in one stack")
	Set({ { MONGOOSE, 20 }, { MONGOOSE, 4 }, { TITANS, 5 } })
	Line(TITANS):Click(); WOW.Advance(5)
	eq(Have(), "24/2", "a line: its own surplus alone")
	WOW.items[MONGOOSE].stack = 5

	-- regrouped in the bags first
	Set({ { MONGOOSE, 3 }, { MONGOOSE, 2 } })
	all:Click(); WOW.Advance(0.3)
	eq(WOW.Have(MONGOOSE), 5, "regrouped before it leaves")
	WOW.Advance(5); eq(S[-1][1][2] .. "/" .. WOW.moves, "5/2", "one stack stored")
	-- too much: asked, Continue stores what fits
	local full = { { 99, 1 }, { 99, 1 }, { 99, 1 } } -- 1 + 2 free for 5
	Set({ { MONGOOSE, 5 }, { MONGOOSE, 5 }, { MONGOOSE, 5 }, { MONGOOSE, 5 }, { TITANS, 2 } }, full)
	check(Tip(all):find("2 more free slot", 1, true), "its tooltip says it")
	all:Click()
	check(WOW.popup and WOW.popup.text:find("2 more free slot", 1, true) and WOW.popup.yes == "Continue" and WOW.moves == 0, "asked first")
	WOW.popup.data.onAccept(); WOW.Advance(10)
	eq(Have(), "5/2", "what fits")
	check(Tip(all):find("The bank is full: 2 more", 1, true), "full: its tooltip")
	WOW.popup = nil; all:Click()
	check(not WOW.popup and chatContains("The bank is full: 2 more"), "its click says it too")
	-- one free slot: the soulbound ones first, told by the item or by its stack
	local known = ns.Catalog.Tradable
	for _, how in ipairs({ "item", "stack" }) do
		if how == "item" then ns.Catalog.Tradable = function(id) if id == TITANS then return false, "bop" end return known(id) end end
		Set({ { MONGOOSE, 5 }, { TITANS, 2, bound = how == "stack" } }, full)
		S[5] = { { 99, 1 }, { 99, 1 } }
		all:Click(); WOW.popup.data.onAccept(); WOW.Advance(5)
		eq(Have(), "5/0", "the soulbound one stored, by its " .. how)
		ns.Catalog.Tradable = known
	end
	WOW.Bank(false)

	-- the summary's other button: one mail filled, the player sends it
	local function Attach(button) button:Click(); if PreparedSend:IsVisible() then PreparedSend.attach:Click() end end
	-- the mailbox, no bank alt: the items, the name left to the player
	ns.db.chars["Mule-Bite"] = { faction = ns.char.faction, realm = "Bite", name = "Mule", class = "DRUID", classID = 11, bags = {}, bank = {}, mail = {} }
	WOW.Mail(true); Set({ { MONGOOSE, 5 }, { TITANS, 3 } })
	check(all.text == "Send all" and Tip(all):find("You write who", 1, true), "no bank alt: said")
	SendMailNameEditBox:SetText("Frien")
	Attach(all); WOW.Advance(3)
	check(Sent() == "5/3" and SendMailNameEditBox:GetText() == "Frien" and #WOW.sent == 0, "attached, what the player wrote kept, not sent")
	WOW.Send("Friend"); WOW.Advance(3)
	-- past 12: the next one to the name the player wrote
	local many = {}; for i = 1, 14 do many[i] = { MONGOOSE, 5 } end
	local function Many() local out = {}; for i = 1, 14 do out[i] = { MONGOOSE, 5 } end return out end
	Set(Many()); SendMailNameEditBox:SetText("")
	check(not Tip(all):find("Titans", 1, true), "what goes: in the summary its click opens")
	Attach(all); WOW.Advance(10)
	eq(#WOW.sendMail .. SendMailNameEditBox:GetText(), "12", "a full mail, nobody yet")
	WOW.Advance(20); eq(#WOW.sent, 0, "waits for the player")
	WOW.Send("Friend"); WOW.Advance(10)
	eq(#WOW.sendMail .. SendMailNameEditBox:GetText(), "2Friend", "the next one, to the same")
	eq(SendMailSubjectEditBox:GetText(), "Prepared: Raid [2/2]", "numbered")
	WOW.Send("Friend"); WOW.Advance(3); check(not next(WOW.sendMail), "no third one")
	-- another preset chosen, the mailbox closed: no next one
	local other = P.New("Other"); P.AddItem(other, MONGOOSE).want = 1; other.cond = p.cond; P.Changed()
	for _, case in ipairs({ "chosen", "closed" }) do
		Set(Many()); Attach(all); WOW.Advance(10)
		if case == "chosen" then
			local now = U.frame.preset.text
			U.frame.preset:Click(); WOW.MenuClick(now == "Raid" and "Other" or "Raid"); WOW.Advance(0.1)
		end
		WOW.Send("Friend")
		if case == "closed" then WOW.Mail(false) end
		WOW.Advance(10)
		check(not next(WOW.sendMail), case .. ": no next one")
		if case == "closed" then WOW.Mail(true) end
	end
	P.Delete(other.id); WOW.Mail(false); WOW.Mail(true)
	-- regrouped first: 14 stacks of 4 are 12 of 5 at most, one mail
	local fours = {}; for i = 1, 14 do fours[i] = { MONGOOSE, 4 } end
	Set(fours)
	Attach(all); WOW.Advance(30); eq(#WOW.sendMail .. " " .. Sent(), "12 56/0", "all in one mail")
	WOW.Send("Mule"); WOW.Advance(3)

	-- one by default: this character's own setting, in Settings and the cog
	ns.ConfigUI.OpenSettings()
	local o = ns.ConfigUI.options
	eq(o.bankAlt:GetText() .. "|" .. tostring(o.bankAlt.hint:IsShown()) .. "|" .. o.bankAlt.hint.text, "|true|None", "none chosen: the box empty, None in grey")
	check(o.bankAlt:GetParent() == o.transferPlace:GetParent() and o.bankAlt:GetParent() ~= o.minimap:GetParent(), "in the Craft or buy, bank and mail section")
	U.frame.gear:Click()
	eq(WOW.MenuEntry("Mule").parent, "Bank alt: None", "the cog: a menu of its own, the choice in its name")
	WOW.MenuClick("Mule"); WOW.Advance(0.1)
	check(ns.Stock.BankAlt() == "Mule-Bite" and ns.char.bankAlt == "Mule-Bite" and o.bankAlt.text == "Mule", "chosen, for this character")
	ns.ConfigUI.ResetAll(true); eq(ns.char.bankAlt, "Mule-Bite", "kept by Reset all")

	-- typed in the Settings: the names suggested
	local box, S = o.bankAlt, ns.Stock
	local function Type(b, text) b:SetText(text); b.scripts.OnTextChanged(b, true) end
	box:SetFocus(); box.scripts.OnEditFocusGained(box)
	check(o.bankAltList:IsShown() and o.bankAltList.at == 0 and o.bankAltList.count == 2 and o.bankAltList.rows[2].pick == "Mule", "focused: the account's and the favorites, none lit")
	eq(o.bankAltList:GetFrameStrata(), "FULLSCREEN_DIALOG", "over the window's border and tabs")
	box.scripts.OnEnterPressed(box); eq(ns.char.bankAlt, "Mule-Bite", "Enter without typing: kept")
	box:SetFocus(); Type(box, ""); box.scripts.OnEnterPressed(box)
	check(S.BankAlt() == nil and box:GetText() == "", "emptied: none")
	box:SetFocus(); Type(box, "mu"); check(o.bankAltList:IsShown() and o.bankAltList.at == 1, "typed: suggested, the first lit")
	o.scroll.scripts.OnMouseWheel(o.scroll, 1)
	check(not o.bankAltList:IsShown() and not box:HasFocus(), "the page scrolled: the list closed, the box left")
	box:SetFocus(); Type(box, "mu")
	box.scripts.OnEnterPressed(box); eq(ns.char.bankAlt, "Mule-Bite", "Enter: the lit one")
	box:SetFocus(); Type(box, "Alt Elsewhere"); box.scripts.OnEditFocusLost(box)
	check(S.BankAlt() == nil and S.BankAltName() == "Alt Elsewhere" and S.Favorite("alt elsewhere") == "Alt Elsewhere", "another account's: a favorite, the bank alt")
	check(o.favorites.rows[1]:IsShown() and o.favorites.rows[1].name.text == "Alt Elsewhere", "listed under")
	box:SetFocus(); Type(box, ns.char.name); box.scripts.OnEnterPressed(box)
	check(box:GetText() == "Alt Elsewhere" and chatContains("the character you are playing"), "oneself: refused, put back")
	box:SetFocus(); Type(box, "mu"); box.scripts.OnEscapePressed(box)
	check(not o.bankAltList:IsShown() and box:GetText() == "mu", "Escape: the list first")
	box.scripts.OnEscapePressed(box); eq(box:GetText(), "Alt Elsewhere", "then the name put back")
	-- the cross: the favorite gone, and the bank alt with it
	o.favorites.rows[1].remove:Click()
	check(#S.Favorites() == 0 and S.BankAltName() == nil and box:GetText() == "" and not o.favorites.rows[1]:IsShown(), "the cross: removed, none then")

	-- the favorites added there: the guild's suggested, never the account's
	local add = o.favoriteAdd
	add:SetFocus(); Type(add, "Mule"); check(not o.favoriteList:IsShown(), "the account's: not suggested")
	add.scripts.OnEnterPressed(add)
	check(#S.Favorites() == 0 and add:GetText() == "Mule" and chatContains("One of your characters"), "the account's: not a favorite")
	local h = o.content:GetHeight()
	Type(add, "Friend Far"); add.scripts.OnEnterPressed(add)
	check(S.Favorite("Friend Far") and add:GetText() == "" and o.favorites.rows[1].name.text == "Friend Far", "added, listed, the box emptied")
	eq(o.content:GetHeight() - h, 22, "its line: the page taller")
	S.AddFavorite("Zed"); ns.ConfigUI.RefreshSettings(); eq(o.content:GetHeight() - h, 42, "one more line")
	-- in its class's color, from the guild's roster, remembered when it is gone
	local guildOf = { IsInGuild, GetNumGuildMembers, GetGuildRosterInfo, RAID_CLASS_COLORS }
	IsInGuild = function() return true end
	GetNumGuildMembers = function() return 1 end
	GetGuildRosterInfo = function() return "Zed-Bite", nil, nil, nil, nil, nil, nil, nil, nil, nil, "MAGE" end
	RAID_CLASS_COLORS = { MAGE = { colorStr = "ff3fc7eb" } }
	WOW.Fire("GUILD_ROSTER_UPDATE"); ns.ConfigUI.RefreshSettings()
	eq(o.favorites.rows[2].name.text, "|cff3fc7ebZed|r", "a mage of the guild: its color")
	IsInGuild = nil; WOW.Fire("GUILD_ROSTER_UPDATE"); ns.ConfigUI.RefreshSettings()
	eq(o.favorites.rows[2].name.text, "|cff3fc7ebZed|r", "out of the roster: remembered")
	eq(o.favorites.rows[1].name.text, "Friend Far", "unknown: no color")
	IsInGuild, GetNumGuildMembers, GetGuildRosterInfo, RAID_CLASS_COLORS = unpack(guildOf, 1, 4)
	WOW.Fire("GUILD_ROSTER_UPDATE")
	-- a menu's Add a favorite: the Settings there, lit, the box focused; no popup
	ShConsumsConfig:Hide(); add:ClearFocus(); WOW.popup = nil
	U.frame.gear:Click(); WOW.MenuClick("Add a favorite")
	check(ShConsumsConfig:IsShown() and add:HasFocus() and o.glow:IsShown() and WOW.popup == nil, "opened at the favorites")
	S.RemoveFavorite("Friend Far"); S.RemoveFavorite("Zed"); S.SetBankAlt("Mule-Bite"); ns.ConfigUI.RefreshSettings()
	check(not (ns.db.mailFavoriteClass[GetRealmName()] or {}).Zed, "removed: its class forgotten")
	eq(o.content:GetHeight(), h, "the page as before")
	ShConsumsConfig:Hide()
	ns.db.chars["Mule-Bite"].fullName = "Mule Hurlenfer"
	Set({ { MONGOOSE, 23 - 3 }, { TITANS, 3 } })
	check(Tip(extra):find("To Mule Hurlenfer", 1, true) and Tip(extra):find("click Send", 1, true), "its full name in the tooltip")
	Attach(extra); WOW.Advance(8)
	eq(Sent() .. SendMailNameEditBox:GetText(), "0/1Mule Hurlenfer", "the surplus, to it")
	WOW.Send("Mule Hurlenfer"); WOW.Advance(3)
	eq(ns.db.chars["Mule-Bite"].mail[TITANS], 1, "in its mailbox")
	ns.db.chars["Mule-Bite"].fullName = nil
	-- Forever, its full name not known yet: the items all the same, no name
	local realm = GetRealmName
	GetRealmName = function() return "" end; ns.db.chars["Mule-Bite"].realm = ""
	Set({ { MONGOOSE, 5 } }); Attach(all); WOW.Advance(3)
	check(chatContains("full name is not known") and Sent() == "5/0" and SendMailNameEditBox:GetText() == "", "attached, its name to write")
	GetRealmName = realm; ns.db.chars["Mule-Bite"].realm = "Bite"

	-- Kerzo Postal Suite: its own boxes, its window opened before anything is
	-- attached (that empties the mail)
	local inbox, kerzo, opened = CreateFrame("Frame", "KPE_BandejaEntrada"), CreateFrame("Frame", "KPE_MarcoRedaccion"), 0
	CreateFrame("EditBox", "KPE_InputPara"); CreateFrame("EditBox", "KPE_InputAsunto")
	kerzo:Hide()
	function kerzo:AbrirNuevo() opened = opened + 1; WOW.sendMail = {}; KPE_InputPara:SetText(""); self:Show() end
	Set({ { MONGOOSE, 5 } })
	check(U.frame:GetParent() == inbox, "the window beside its own")
	Attach(all); WOW.Advance(3)
	check(opened == 1 and KPE_InputPara:GetText() == "Mule" and KPE_InputAsunto:GetText() == "Prepared: Raid" and Sent() == "5/0", "its boxes filled, attached after it opened")
	WOW.Send("Mule"); WOW.Advance(2)
	Set({ { MONGOOSE, 5 } }); Attach(all); WOW.Advance(3); eq(opened, 1, "already open: not emptied")
	inbox:Hide(); kerzo:Hide(); KPE_InputPara:SetText("")
	Set({ { MONGOOSE, 5 } }); Attach(all); WOW.Advance(3)
	check(KPE_InputPara:GetText() == "" and SendMailNameEditBox:GetText() == "Mule", "not in use: the game's only")
	ns.ForgetChar("Mule-Bite")
	check(ns.Stock.BankAlt() == nil and ns.char.bankAlt == nil, "the character forgotten: none chosen")
end
