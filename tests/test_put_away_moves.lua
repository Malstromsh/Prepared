-- Putting away: Store at the bank, Fill mail to the bank alt at the mailbox. The
-- addon never sends: only WOW.Send, the player's click, does.
local MONGOOSE, TITANS, BOUND = 13452, 13510, 12404

function SETUP()
	WOW.UseBags({ [0] = 16, [1] = 16, [-1] = 4, [5] = 2 })
	WOW.items[MONGOOSE] = { name = "Elixir of the Mongoose", stack = 5 }
	WOW.items[TITANS] = { name = "Flask of the Titans", stack = 5 }
	WOW.items[BOUND] = { name = "Dense Sharpening Stone", stack = 20 }
	StaticPopupDialogs = {}
	StaticPopup_Show = function(name, _, _, data) WOW.popup = { text = StaticPopupDialogs[name].text, yes = StaticPopupDialogs[name].button1, data = data } end
	SendMailNameEditBox = CreateFrame("EditBox", "SendMailNameEditBox")
	SendMailSubjectEditBox = CreateFrame("EditBox", "SendMailSubjectEditBox")
end

function RUN()
	MailFrame = CreateFrame("Frame", "MailFrame")
	BankFrame = CreateFrame("Frame", "BankFrame")
	login(); WOW.Advance(4)
	local ns = ShConsums
	local P, T, S, t = ns.Presets, ns.Transfer, WOW.slots, ShConsumsTracker
	local B = t.moveBtns[1]
	ns.settings.placement = "float"; ns.TrackerUI.Place()
	local p = P.New("Raid")
	P.AddItem(p, MONGOOSE).want = 20
	P.AddItem(p, TITANS).want = 2
	P.Changed()
	local function Reset()
		for _, bag in ipairs({ 0, 1, -1, 5 }) do for i = 1, 16 do S[bag][i] = nil end end
		WOW.popup, WOW.chat, WOW.moves, WOW.sendMail, WOW.sent = nil, {}, 0, {}, {}
	end
	local function Away() P.SetPuttingAway(p.id); WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Advance(1) end
	local function Tip(b)
		local lines, add = {}, GameTooltip.AddLine
		GameTooltip.AddLine = function(_, l) lines[#lines + 1] = l end
		b.scripts.OnEnter(b)
		GameTooltip.AddLine = add
		return table.concat(lines, " / ")
	end
	local function Where(id) ns.TrackerUI.Refresh(); for _, r in ipairs(t.rows) do if r:IsShown() and r.data and r.data.id == id then return r.sub.text end end end

	-- all of the list, under the count to keep too; nothing else
	Reset()
	S[0] = { { MONGOOSE, 4 }, { 99, 1 }, { TITANS, 3 } }; S[-1] = { { MONGOOSE, 2 } }
	WOW.Bank(true); check(not B:IsShown(), "no mode: no Store")
	Away()
	check(B:IsShown() and B.text == "Store" and t.point[2] == BankFrame, "Store, the tracker beside the bank")
	check(Tip(B):find("4 .*Mongoose") and Tip(B):find("3 .*Titans"), "what it stores")
	check(Where(MONGOOSE):find("bank", 1, true), "where it goes")
	B:Click(); WOW.Advance(8)
	eq(WOW.Have(MONGOOSE) + WOW.Have(TITANS), 0, "all stored")
	eq(S[-1][1][2], 5, "the stack there completed first")
	eq(S[0][2][1], 99, "what is not in the list stays")
	eq(P.PuttingAway(), nil, "nothing left: over")
	check(not B:IsShown() and #WOW.chat == 0, "no button any more, nothing said")

	-- regrouped in the bags first
	Reset(); S[0] = { { MONGOOSE, 3 }, { MONGOOSE, 2 } }; Away()
	B:Click(); WOW.Advance(0.3)
	eq(WOW.Have(MONGOOSE), 5, "regrouped before it leaves")
	WOW.Advance(5); eq(S[-1][1][2] .. "/" .. WOW.moves, "5/2", "one stack stored")
	-- too much: asked, Cancel moves nothing, Continue what fits
	Reset()
	for i = 1, 4 do S[0][i] = { MONGOOSE, 5 } end
	S[0][5] = { TITANS, 2 }
	S[-1] = { { 99, 1 }, { 99, 1 }, { 99, 1 } } -- 1 + 2 free for 5
	Away()
	check(Tip(B):find("2 more free slot", 1, true), "its tooltip says it")
	B:Click()
	check(WOW.popup and WOW.popup.text:find("2 more free slot", 1, true) and WOW.popup.yes == "Continue", "asked")
	eq(WOW.moves, 0, "nothing before the answer")
	WOW.popup.data.onAccept(); WOW.Advance(10)
	eq(WOW.Have(MONGOOSE) .. "/" .. WOW.Have(TITANS), "5/2", "what fits")
	check(P.PuttingAway() == p and Where(MONGOOSE), "the rest keeps its line")
	WOW.popup = nil; B:Click()
	check(not WOW.popup and chatContains("The bank is full: 2 more"), "full: said, no question")
	-- one free slot: the soulbound ones first, told by the item or by its stack
	local known = ns.Catalog.Tradable
	for _, how in ipairs({ "item", "stack" }) do
		if how == "item" then ns.Catalog.Tradable = function(id) if id == TITANS then return false, "bop" end return known(id) end end
		Reset()
		S[0] = { { MONGOOSE, 5 }, { TITANS, 2, bound = how == "stack" } }
		S[-1] = { { 99, 1 }, { 99, 1 }, { 99, 1 } }; S[5] = { { 99, 1 }, { 99, 1 } }
		Away(); B:Click(); WOW.popup.data.onAccept(); WOW.Advance(5)
		eq(WOW.Have(MONGOOSE) .. "/" .. WOW.Have(TITANS), "5/0", "the soulbound one stored, by its " .. how)
		ns.Catalog.Tradable = known
	end
	-- the soulbound ones alone: a button of their own, with others beside them
	local C = t.moveBtns[2]
	Reset(); S[0] = { { MONGOOSE, 5 }, { TITANS, 2, bound = true } }; Away()
	check(B.text == "Store" and C:IsShown() and C.action == "storeBound", "Store, and Store soulbound")
	check(Tip(C):find("Titans") and not Tip(C):find("Mongoose"), "what it stores")
	C:Click(); WOW.Advance(5)
	eq(WOW.Have(MONGOOSE) .. "/" .. WOW.Have(TITANS), "5/0", "they alone")
	check(P.PuttingAway() == p and B:IsShown() and not C:IsShown(), "the rest still to put away, with Store")
	Reset(); S[0] = { { TITANS, 2, bound = true } }; Away()
	check(B:IsShown() and not C:IsShown(), "all soulbound: Store does it")
	WOW.Bank(false)

	-- the mailbox, no bank alt: the items, the name left to the player
	Reset(); S[0] = { { MONGOOSE, 5 }, { TITANS, 2 } }
	ns.db.chars["Mule-Bite"] = { faction = ns.char.faction, realm = "Bite", name = "Mule", class = "DRUID", classID = 11, bags = {}, bank = {}, mail = {} }
	WOW.Mail(true); Away()
	check(B:IsShown() and B.text == "Fill mail" and Tip(B):find("You write who", 1, true), "no bank alt: said")
	check(Where(MONGOOSE):find("mail", 1, true) and not Where(MONGOOSE):find("Mule", 1, true), "where it goes")
	SendMailNameEditBox:SetText("Frien")
	B:Click(); WOW.Advance(3)
	check(#WOW.sendMail == 2 and SendMailNameEditBox:GetText() == "Frien", "attached, what the player wrote kept")
	check(not (ShConsumsConfig and ShConsumsConfig:IsShown()), "no settings to open")
	WOW.Send("Friend"); WOW.Advance(3)
	eq(P.PuttingAway(), nil, "sent: over")
	-- past 12: the next one to the name the player wrote
	Reset(); for i = 1, 14 do S[0][i] = { MONGOOSE, 5 } end
	SendMailNameEditBox:SetText(""); Away(); B:Click(); WOW.Advance(10)
	eq(SendMailNameEditBox:GetText(), "", "nobody yet")
	WOW.Send("Friend"); WOW.Advance(10)
	eq(#WOW.sendMail .. SendMailNameEditBox:GetText(), "2Friend", "the next one, to the same")
	WOW.Send("Friend"); WOW.Advance(3)
	-- one by default: this character's own setting
	Reset(); S[0] = { { MONGOOSE, 5 }, { TITANS, 2 } }; Away()
	check(B.cog:IsShown() and B.beside == 18, "a cog beside Fill mail")
	B.cog.scripts.OnEnter(B.cog); B.cog:Click()
	local o = ns.ConfigUI.options
	check(ShConsumsConfig:IsShown() and ns.ConfigUI.page == ns.ConfigUI.PAGE_SETTINGS and o.bankAltGlow:IsShown(), "to its setting, lit")
	o.bankAltGlow.scripts.OnUpdate(o.bankAltGlow, 0.4)
	check(o.bankAltGlow.alpha > 0.3, "it pulses")
	o.bankAltGlow.scripts.OnUpdate(o.bankAltGlow, 3)
	check(not o.bankAltGlow:IsShown(), "a moment only")
	eq(ns.ConfigUI.options.bankAlt.text, "By hand", "its row, none chosen")
	ns.ConfigUI.options.bankAlt:Click()
	eq(#WOW.lastMenu.entries, 2, "the other characters only, not this one")
	WOW.MenuClick("Mule")
	check(ns.Stock.BankAlt() == "Mule-Bite" and ns.char.bankAlt == "Mule-Bite", "chosen, for this character")
	eq(ns.ConfigUI.options.bankAlt.text, "Mule", "its row")
	WOW.Advance(0.1)
	check(not B.cog:IsShown() and B.beside == 0, "chosen: no cog")
	ShConsumsConfig:Hide(); WOW.Advance(1)
	check(Where(MONGOOSE):find("Mule mail", 1, true), "where it goes: " .. Where(MONGOOSE))
	check(Tip(B):find("To Mule", 1, true) and Tip(B):find("then click Send", 1, true), "its tooltip")
	B:Click(); WOW.Advance(3)
	eq(SendMailNameEditBox:GetText(), "Mule", "to the bank alt")
	eq(#WOW.sendMail, 2, "both attached")
	eq(#WOW.sent, 0, "never sent by the addon")
	eq(P.PuttingAway(), p, "attached, not sent: still on")
	WOW.Send("Mule"); WOW.Advance(3)
	eq(P.PuttingAway(), nil, "sent: nothing left, over")
	eq(ns.db.chars["Mule-Bite"].mail[MONGOOSE], 5, "in its mailbox")

	-- more than 12: the next one after the player's Send, then no more
	Reset()
	for i = 1, 15 do S[0][i] = { MONGOOSE, 5 } end
	S[1][1] = { TITANS, 1, bound = true }
	Away()
	check(Tip(B):find("More than one mail", 1, true), "told")
	B:Click(); WOW.Advance(10)
	eq(#WOW.sendMail, 12, "a full mail")
	WOW.Advance(20); eq(#WOW.sent, 0, "waits for the player")
	WOW.Send("Mule"); WOW.Advance(10)
	eq(#WOW.sendMail, 3, "the next one filled")
	WOW.Send("Mule"); WOW.Advance(5)
	check(not next(WOW.sendMail) and #WOW.chat == 0, "no third one, a bound item stays")
	eq(WOW.Have(TITANS), 1, "still here")
	-- regrouped first: 14 stacks of 4 are 12 of 5 at most, one mail
	Reset(); for i = 1, 14 do S[0][i] = { MONGOOSE, 4 } end
	Away()
	check(not Tip(B):find("More than one mail", 1, true), "counted regrouped")
	B:Click(); WOW.Advance(30)
	eq(#WOW.sendMail, 12, "all in one mail")
	eq(WOW.sendMail[1][2] + WOW.sendMail[11][2], 10, "in full stacks")
	WOW.Send("Mule"); WOW.Advance(3)
	eq(WOW.Have(MONGOOSE), 0, "nothing left")
	-- the mode stopped, the mailbox closed: no next one
	for _, case in ipairs({ "stop", "closed" }) do
		Reset(); for i = 1, 15 do S[0][i] = { MONGOOSE, 5 } end
		Away(); B:Click(); WOW.Advance(10)
		WOW.Send("Mule")
		if case == "stop" then P.SetPuttingAway(nil) elseif case == "closed" then WOW.Mail(false) end
		WOW.Advance(10)
		check(not next(WOW.sendMail), case .. ": no next one")
		if case == "closed" then WOW.Mail(true) end
	end

	-- Kerzo Postal Suite: its own boxes, its window opened before anything is
	-- attached (that empties the mail)
	local inbox, kerzo, opened = CreateFrame("Frame", "KPE_BandejaEntrada"), CreateFrame("Frame", "KPE_MarcoRedaccion"), 0
	CreateFrame("EditBox", "KPE_InputPara"); CreateFrame("EditBox", "KPE_InputAsunto")
	kerzo:Hide()
	function kerzo:AbrirNuevo() opened = opened + 1; WOW.sendMail = {}; KPE_InputPara:SetText(""); self:Show() end
	Reset(); S[0] = { { MONGOOSE, 5 } }; Away()
	check(t.point[2] == inbox, "the tracker beside its window")
	B:Click(); WOW.Advance(3)
	check(opened == 1 and KPE_InputPara:GetText() == "Mule" and KPE_InputAsunto:GetText() == "Prepared: Raid", "its boxes filled")
	eq(#WOW.sendMail, 1, "attached after it opened")
	WOW.Send("Mule"); WOW.Advance(2)
	S[0] = { { MONGOOSE, 5 } }; Away(); B:Click(); WOW.Advance(3)
	eq(opened, 1, "already open: not emptied")
	inbox:Hide(); kerzo:Hide(); KPE_InputPara:SetText("")
	WOW.Send("Mule"); WOW.Advance(2); S[0] = { { MONGOOSE, 5 } }; Away(); B:Click(); WOW.Advance(3)
	check(KPE_InputPara:GetText() == "" and SendMailNameEditBox:GetText() == "Mule", "not in use: the game's only")

	-- an item that cannot be mailed: said on its line
	local tradable = ns.Catalog.Tradable
	ns.Catalog.Tradable = function(id) if id == TITANS then return false, "bop" end return tradable(id) end
	Reset(); S[0] = { { TITANS, 2 } }; Away()
	check(Where(TITANS):find("cannot be mailed", 1, true) and not B:IsShown(), "bound: nothing to fill")
	ns.Catalog.Tradable = tradable
	-- its full name: in the setting and the tooltip, the first name on the line
	ns.db.chars["Mule-Bite"].fullName = "Mule Hurlenfer"
	Reset(); S[0] = { { MONGOOSE, 5 } }; Away(); ns.ConfigUI.RefreshSettings()
	eq(ns.ConfigUI.options.bankAlt.text, "Mule Hurlenfer", "the setting")
	ns.ConfigUI.options.bankAlt:Click()
	check(WOW.MenuEntry("Mule Hurlenfer"), "its menu")
	check(Tip(B):find("To Mule Hurlenfer", 1, true) and Where(MONGOOSE):find("Mule mail", 1, true), "the tooltip, the line")
	B:Click(); WOW.Advance(3)
	eq(SendMailNameEditBox:GetText(), "Mule Hurlenfer", "the mail")
	WOW.Send("Mule Hurlenfer"); WOW.Advance(3)
	ns.db.chars["Mule-Bite"].fullName = nil
	-- Forever, its full name not known yet: the items all the same, no name
	local realm = GetRealmName
	GetRealmName = function() return "" end
	Reset(); S[0] = { { MONGOOSE, 5 } }; Away()
	B:Click(); WOW.Advance(3)
	check(chatContains("full name is not known") and #WOW.sendMail == 1 and SendMailNameEditBox:GetText() == "", "attached, its name to write")
	GetRealmName = realm
	-- forgotten
	ns.ForgetChar("Mule-Bite")
	check(ns.Stock.BankAlt() == nil and ns.char.bankAlt == nil, "the character forgotten: none chosen")
end
