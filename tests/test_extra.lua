-- Preparing, more in the bags than the count to keep: the surplus stored at the
-- bank, or mailed to the bank alt.
local MONGOOSE, TITANS = 13452, 13510

function SETUP()
	WOW.UseBags({ [0] = 16, [1] = 16, [-1] = 4 })
	WOW.items[MONGOOSE] = { name = "Elixir of the Mongoose", stack = 20 }
	WOW.items[TITANS] = { name = "Flask of the Titans", stack = 5 }
	StaticPopupDialogs = {}
	StaticPopup_Show = function(name, _, _, data) WOW.popup = { text = StaticPopupDialogs[name].text, data = data } end
	SendMailNameEditBox = CreateFrame("EditBox", "SendMailNameEditBox")
	SendMailSubjectEditBox = CreateFrame("EditBox", "SendMailSubjectEditBox")
end

function RUN()
	login(); WOW.Advance(4)
	local ns = ShConsums
	local P, S, t = ns.Presets, WOW.slots, ShConsumsTracker
	ns.settings.placement = "float"; ns.TrackerUI.Place()
	local p = P.New("Raid")
	P.AddItem(p, MONGOOSE).want = 20
	P.AddItem(p, TITANS).want = 2
	P.Changed()
	local function Set(bags, bank)
		for _, bag in ipairs({ 0, 1, -1 }) do for i = 1, 16 do S[bag][i] = nil end end
		for i, s in pairs(bags) do S[0][i] = s end
		for i, s in pairs(bank or {}) do S[-1][i] = s end
		WOW.popup, WOW.chat, WOW.moves, WOW.sendMail, WOW.sent = nil, {}, 0, {}, {}
		WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Advance(1)
	end
	local function Button(text) for _, b in ipairs(t.moveBtns) do if b:IsShown() and b.text == text then return b end end end
	local function Line(id) ns.TrackerUI.Refresh(); for i, r in ipairs(t.rows) do if r:IsShown() and r.data and r.data.id == id then return r, i end end end
	local function Click(id)
		local _, i = Line(id)
		ns.RowClicks.PreClick({ index = i, SetAttribute = function() end }, "LeftButton", true)
		ns.RowClicks.PreClick({ index = i, SetAttribute = function() end }, "LeftButton", false)
	end
	local function Tip(id) local l = ns.TransferUI.RowLines(Line(id).data)[1]; return l and l[1] end

	-- the bank: 20 kept, 15 stored, from 15 + 15 + 5
	P.SetPreparing(p.id)
	Set({ { MONGOOSE, 15 }, { MONGOOSE, 15 }, { MONGOOSE, 5 }, { TITANS, 2 } })
	check(not Line(MONGOOSE).sub.text:find("extra", 1, true), "no bank open: nothing on the line")
	WOW.Bank(true)
	check(Line(MONGOOSE).sub.text:find("+15 extra", 1, true), "in the column on the right: " .. Line(MONGOOSE).sub.text)
	check(Line(TITANS).sub.text == "", "the exact count: nothing")
	local b = Button("Store extra")
	check(b and not Button("Take from bank"), "Store extra alone")
	b.scripts.OnEnter(b)
	b:Click(); WOW.Advance(10)
	eq(WOW.Have(MONGOOSE) .. "/" .. WOW.Have(MONGOOSE, true), "20/15", "20 kept, 15 stored")
	eq(S[0][1][2], 20, "in one stack")
	eq(WOW.Have(TITANS), 2, "the rest untouched")
	check(not Button("Store extra") and P.Preparing() == p, "gone, still preparing")
	-- one item only, by its line; beside Take from bank
	Set({ { MONGOOSE, 20 }, { MONGOOSE, 4 }, { TITANS, 5 } })
	eq(Tip(TITANS), "Click: store 3 in the bank", "the click told")
	Click(TITANS); WOW.Advance(5)
	eq(WOW.Have(MONGOOSE) .. "/" .. WOW.Have(TITANS), "24/2", "its own surplus alone")
	Set({ { MONGOOSE, 24 } }, { { TITANS, 5 } })
	local shown = {}
	for _, m in ipairs(t.moveBtns) do if m:IsShown() then shown[#shown + 1] = m.action end end
	eq(table.concat(shown, ","), "takeBank,storeExtra", "both, side by side")
	eq(Tip(TITANS), "Click: take 2 from bank", "a line to take: no surplus")
	-- the bank nearly full: asked
	Set({ { MONGOOSE, 20 }, { MONGOOSE, 10 }, { TITANS, 5 } }, { { 99, 1 }, { 99, 1 }, { 99, 1 } })
	Button("Store extra"):Click()
	check(WOW.popup and WOW.popup.text:find("1 more free slot", 1, true) and WOW.moves == 0, "asked")
	WOW.popup.data.onAccept(); WOW.Advance(10)
	eq(WOW.Have(MONGOOSE) .. "/" .. WOW.Have(TITANS), "20/5", "what fits")
	WOW.Bank(false)

	-- the mailbox: to the bank alt, chosen first
	ns.db.chars["Mule-Bite"] = { faction = ns.char.faction, realm = "Bite", name = "Mule", class = "DRUID", classID = 11, bags = {}, bank = {}, mail = {} }
	Set({ { MONGOOSE, 15 }, { MONGOOSE, 15 }, { MONGOOSE, 5 }, { TITANS, 3 } })
	WOW.Mail(true)
	check(Tip(MONGOOSE):find("choose the bank alt", 1, true), "no bank alt: said")
	Button("Fill mail"):Click()
	check(ShConsumsConfig:IsShown(), "its click: the settings")
	ShConsumsConfig:Hide(); ns.Stock.SetBankAlt("Mule-Bite"); WOW.Advance(1)
	eq(Tip(MONGOOSE), "Click: fill a mail to Mule with 15", "the line's click")
	Button("Fill mail"):Click(); WOW.Advance(10)
	local sent = {}
	for _, a in pairs(WOW.sendMail) do sent[a[1]] = (sent[a[1]] or 0) + a[2] end
	eq(sent[MONGOOSE] .. "/" .. sent[TITANS], "15/1", "the surplus attached")
	eq(SendMailNameEditBox:GetText() .. "/" .. #WOW.sent, "Mule/0", "to it, not sent")
	WOW.Send("Mule"); WOW.Advance(5)
	eq(WOW.Have(MONGOOSE) .. "/" .. WOW.Have(TITANS), "20/2", "the counts kept")
	check(not Button("Fill mail") and not next(WOW.sendMail), "nothing more")
	Set({ { MONGOOSE, 20 }, { MONGOOSE, 4 }, { TITANS, 5 } })
	Click(MONGOOSE); WOW.Advance(5)
	eq(#WOW.sendMail, 1, "a line: its own")
	eq(WOW.sendMail[1][1] .. "x" .. WOW.sendMail[1][2], MONGOOSE .. "x4", "the 4")
	WOW.Send("Mule"); WOW.Advance(3)
	-- past 12, the next mail
	p.items[2].want = 1; P.Changed()
	local bags = {}
	for i = 1, 14 do bags[i] = { TITANS, 5 } end
	Set(bags); Button("Fill mail"):Click(); WOW.Advance(20)
	eq(#WOW.sendMail, 12, "a full mail")
	WOW.Send("Mule"); WOW.Advance(20)
	eq(#WOW.sendMail, 2, "then the rest")
	WOW.Send("Mule"); WOW.Advance(3)
	eq(WOW.Have(TITANS), 1, "one kept")
	eq(#WOW.chat, 0, "nothing in the chat")

	-- preparing for another character: no surplus here
	Set({ { MONGOOSE, 20 }, { MONGOOSE, 20 } })
	P.SetPreparing(p.id, "Mule-Bite"); WOW.Advance(1)
	eq(#ns.TransferUI.ExtraHere(), 0, "for another: the counts are its own")
end
