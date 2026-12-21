-- Preparing at the open mailbox: whole attachments, none too many unless the
-- line is clicked (Transfer.lua).
local MONGOOSE, TITANS = 13452, 13510

function SETUP()
	WOW.UseBags({ [0] = 4, [1] = 4, [-1] = 8 })
	WOW.items[MONGOOSE] = { name = "Elixir of the Mongoose", stack = 20 }
	WOW.items[TITANS] = { name = "Flask of the Titans", stack = 5 }
end

function RUN()
	login()
	local ns = ShConsums
	local function Choice() return { p = ns.Presets.Preparing(), forKey = ns.Presets.PreparingFor() } end
	local P, T, S = ns.Presets, ns.Transfer, WOW.slots
	local p = P.New("Raid")
	P.AddItem(p, MONGOOSE).want = 20
	P.AddItem(p, TITANS).want = 2
	P.Changed()
	P.SetPreparing(p.id)
	local function Inbox(...)
		for bag = 0, 1 do for i = 1, 4 do S[bag][i] = nil end end
		WOW.inbox, WOW.taken, WOW.chat = { ... }, 0, {}
		WOW.Fire("BAG_UPDATE_DELAYED")
		WOW.Mail(true)
	end
	local function Take(id) T.TakeFromMail(Choice(), id); WOW.Advance(20) end
	local U = ns.TransferUI
	local function Line(id) for i, r in ipairs(ns.TrackerUI.rows) do if r:IsShown() and r.data and r.data.id == id then return r, i end end end
	local function Mine(id) for _, r in ipairs(U.frame.rows) do if r:IsShown() and r.data and r.data.id == id then return r end end end
	-- a line of the Mail window: its tooltip
	local function Lines(id)
		WOW.Advance(0.1)
		local out, add = {}, GameTooltip.AddLine
		GameTooltip.AddLine = function(_, l) out[#out + 1] = l end
		Mine(id).scripts.OnEnter(Mine(id)); Mine(id).scripts.OnLeave(Mine(id))
		GameTooltip.AddLine = add
		return table.concat(out, " / ")
	end
	local function Where(id) ns.TrackerUI.Refresh(); return Line(id).sub.text end

	-- the set that makes the count, not the biggest first; mails emptied go
	Inbox({ { MONGOOSE, 15 } }, { { MONGOOSE, 10 }, { TITANS, 2 } }, { { MONGOOSE, 10 } })
	Take()
	eq(WOW.Have(MONGOOSE) .. "/" .. WOW.Have(TITANS), "20/2", "10 + 10, and the flasks")
	eq(WOW.taken, 3, "three attachments")
	eq(#WOW.inbox, 1, "the mails moved up meanwhile")
	eq(WOW.inbox[1][1][2], 15, "the 15 left there")
	Take(); eq(WOW.taken, 3, "nothing more to take")

	-- too many in one: the line and the button say it, each takes it
	local B = U.frame.take
	S[0][1] = { MONGOOSE, 15 }
	Inbox({ { MONGOOSE, 20 } }); S[0][1] = { MONGOOSE, 15 }; WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Advance(1)
	check(Where(MONGOOSE):find("20 mail, +15 extra", 1, true), "the line: " .. Where(MONGOOSE))
	check(B:IsShown() and B:GetText():find("(15 extra)", 1, true), "the button stays, with the surplus: " .. tostring(B:GetText()))
	local tip, add, title = {}, GameTooltip.AddLine, GameTooltip.SetText
	GameTooltip.AddLine = function(_, l) tip[#tip + 1] = l end
	GameTooltip.SetText = function(_, l) tip[#tip + 1] = l end
	B.scripts.OnEnter(B); B.scripts.OnLeave(B)
	GameTooltip.AddLine, GameTooltip.SetText = add, title
	tip = table.concat(tip, " / ")
	check(tip == "" and not GameTooltip:IsShown(), "the lines say it all, there is room: no tooltip: " .. tip)
	check(Lines(MONGOOSE):find("Click: take 20 from mail", 1, true) and Lines(MONGOOSE):find("+15 extra: the attachments", 1, true), "the click told")
	Mine(MONGOOSE):Click()
	WOW.Advance(2)
	eq(WOW.Have(MONGOOSE), 35, "its click takes it")
	-- the button alone too, with what makes its count
	Inbox({ { MONGOOSE, 20 } }, { { TITANS, 2 } }); S[0][1] = { MONGOOSE, 13 }; WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Advance(1)
	check(B:GetText():find("(13 extra)", 1, true), "13 too many")
	B:Click(); WOW.Advance(10)
	eq(WOW.Have(MONGOOSE) .. "/" .. WOW.Have(TITANS), "33/2", "one click, all of it")
	-- the smallest surplus: 25 alone rather than 15 + 20
	Inbox({ { MONGOOSE, 15 } }, { { MONGOOSE, 18 } }, { { MONGOOSE, 8 } })
	eq((T.MailTotal(MONGOOSE, 20)), 23, "15 + 8")
	check(Where(MONGOOSE):find("23 mail, +3 extra", 1, true), "said on the line")
	Take(MONGOOSE)
	eq(WOW.Have(MONGOOSE), 23, "taken")
	-- an exact count: nothing about a surplus
	Inbox({ { MONGOOSE, 20 } })
	check(Where(MONGOOSE):find("20 mail", 1, true) and not Where(MONGOOSE):find("extra", 1, true), "no surplus")
	eq(B:GetText(), "Take what's missing", "the button neither")
	WOW.Mail(false)
	check(Where(MONGOOSE):find("20 mail", 1, true) and not U.frame:IsVisible(), "the mailbox closed: no window")

	-- cash on delivery: never
	Inbox({ { MONGOOSE, 20 }, cod = 500 })
	Take(); Take(MONGOOSE)
	eq(WOW.taken, 0, "cash on delivery: not taken")
	ns.TransferUI.Open(); WOW.Advance(0.1)
	check(not Mine(MONGOOSE) and not B:IsShown() and not U.frame.extra:IsShown(), "nothing to do with it")

	-- no bag room: nothing
	Inbox({ { MONGOOSE, 20 } }, { { TITANS, 2 } })
	for s = 1, 4 do S[0][s] = { 99, 1 }; S[1][s] = { 99, 1 } end
	S[0][1] = nil
	Take()
	eq(WOW.taken, 0, "nothing taken")
	check(chatContains("1 more free slot"), "how many slots lack")
	S[0][1] = { 99, 1 }
	check(Lines(TITANS):find("1 more free slot", 1, true), "the line too")

	-- the next one as soon as the mailbox confirms the last, before the bags show it
	Inbox({ { MONGOOSE, 5 }, { MONGOOSE, 5 }, { MONGOOSE, 5 }, { MONGOOSE, 5 }, { MONGOOSE, 5 }, { TITANS, 2 } })
	WOW.bagLag = 1
	local take, times = TakeInboxItem, {}
	TakeInboxItem = function(...) times[#times + 1] = WOW.now; return take(...) end
	T.TakeFromMail(Choice()); WOW.Advance(10)
	eq(#times, 5, "five taken")
	check(times[5] - times[1] < 4 * 0.15 + 0.1, "at the mailbox's pace: " .. times[5] - times[1])
	eq(WOW.Have(MONGOOSE) .. "/" .. WOW.Have(TITANS), "20/2", "the exact count all the same")
	check(not T.Busy() and #WOW.chat == 0, "over")
	-- the bags nearly full: those on their way have their slot kept
	times = {}
	Inbox({ { MONGOOSE, 10 } }, { { MONGOOSE, 10 } }, { { TITANS, 2 } })
	for s = 1, 4 do S[0][s] = { 99, 1 } end
	for s = 1, 2 do S[1][s] = { 99, 1 } end
	WOW.bagFull = nil
	T.TakeFromMail(Choice()); WOW.Advance(20)
	eq(WOW.Have(MONGOOSE) .. "/" .. WOW.Have(TITANS), "20/2", "all in")
	check(not WOW.bagFull and #WOW.chat == 0, "none without a slot")
	-- the mailbox says taken, the bags never get it: told
	WOW.bagLag = 60
	Inbox({ { TITANS, 2 } }); Take()
	check(chatContains("did not arrive") and not T.Busy(), "never in the bags: said")
	WOW.Advance(60); WOW.bagLag = nil
	-- the game still at work on the last one: waited for
	times = {}
	C_Mail = { IsCommandPending = function() return #times > 0 and WOW.now - times[#times] < 0.5 end }
	Inbox({ { MONGOOSE, 10 }, { MONGOOSE, 10 } }); Take()
	check(#times == 2 and times[2] - times[1] >= 0.5, "not before the game is done")
	C_Mail, TakeInboxItem = nil, take

	-- one that does not arrive; then taken by another addon
	Inbox({ { TITANS, 2 } })
	WOW.lost = true; Take(); WOW.lost = nil
	check(chatContains("did not arrive") and not T.Busy(), "said, over")
	Inbox({ { TITANS, 2 } }, { { MONGOOSE, 10 } }, { { MONGOOSE, 10 } })
	T.TakeFromMail(Choice())
	for m = 1, #WOW.inbox do if WOW.inbox[m] and WOW.inbox[m][1][1] == MONGOOSE then TakeInboxItem(m, 1) end end -- another addon
	WOW.Advance(20)
	eq(WOW.Have(MONGOOSE) .. "/" .. WOW.Have(TITANS), "20/2", "the count all the same, no more")
	eq(#WOW.chat, 0, "nothing said")
	-- a fight, the mailbox closed
	Inbox({ { TITANS, 2 } }, { { MONGOOSE, 10 } }, { { MONGOOSE, 10 } })
	WOW.state.combat = true; Take(); eq(WOW.taken, 0, "nothing in combat"); WOW.state.combat = false
	T.TakeFromMail(Choice()); WOW.Mail(false); WOW.Advance(10)
	check(WOW.taken == 1 and not T.Busy(), "closed: stops")

	-- expiring: only under 3 days, the mailbox closed too
	Inbox({ { TITANS, 2 }, days = 2.5 }, { { MONGOOSE, 20 }, days = 3.5 })
	check(Lines(TITANS):find("expires in 2 day", 1, true), "under 3 days: " .. Lines(TITANS))
	check(not Lines(MONGOOSE):find("expires", 1, true), "more: nothing")
	WOW.Mail(false)
	-- the tracker's line: remembered
	local function Expiry(id) local l = U.ExpiryLines(Line(id).data)[1]; return l and l[1] or "" end
	ns.TrackerUI.Refresh()
	check(Expiry(TITANS):find("expires in 2 day", 1, true) and Expiry(MONGOOSE) == "", "remembered, on the tracker's line")
	WOW.Advance(2 * 86400)
	check(Expiry(TITANS):find("less than a day", 1, true), "as time goes")

	-- preparing for another character: from this one's mailbox for it
	ns.db.chars["Mule-Bite"] = { faction = ns.char.faction, realm = "Bite", name = "Mule", class = "DRUID", classID = 11,
		bags = { [MONGOOSE] = 15 }, bank = {}, mail = {} }
	P.SetPreparing(p.id, "Mule-Bite")
	Inbox({ { MONGOOSE, 20 } }, { { TITANS, 2 } })
	check(Where(MONGOOSE):find("mail, +15 extra", 1, true), "its line: " .. Where(MONGOOSE))
	Take()
	eq(WOW.Have(MONGOOSE) .. "/" .. WOW.Have(TITANS), "20/2", "taken for it")

	-- a mail returned: counted at once in its sender's mailbox
	P.SetPreparing(nil)
	Inbox({ { MONGOOSE, 20 }, { TITANS, 2 }, sender = "Mule" }, { { TITANS, 1 }, sender = "Stranger" })
	ReturnInboxItem(2); ReturnInboxItem(1); WOW.Advance(1)
	local mail = ns.db.chars["Mule-Bite"].mail
	eq(mail[MONGOOSE] .. "/" .. mail[TITANS], "20/2", "in the sender's mailbox")
	eq(next(ns.char.mail), nil, "no longer in this one")
	eq(#WOW.chat, 0, "a stranger's: nothing, not a word")

	-- a full mailbox: read once for a drawing of the window, whatever its lines
	local many = {}
	for i = 1, 50 do many[i] = { { MONGOOSE, 1 } } end
	P.SetPreparing(p.id); Inbox(unpack(many))
	local read, item = 0, GetInboxItem
	GetInboxItem = function(...) read = read + 1; return item(...) end
	U.Update()
	GetInboxItem = item
	check(read <= 50 * 16, "read once: " .. read)

	-- preparing: Send all greyed, still found, and says why
	Inbox(); S[0][1] = { MONGOOSE, 20 }; S[0][2] = { TITANS, 2 }
	WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Advance(1)
	U.Open(); WOW.Advance(0.1); U.Update()
	local all = U.frame.all
	check(all:IsShown() and not all:IsEnabled() and all:GetText() == "Send all", "Send all: greyed while preparing")
	local said, add = "", GameTooltip.AddLine
	GameTooltip.AddLine = function(_, l) said = said .. l .. " / " end
	all.scripts.OnEnter(all); all.scripts.OnLeave(all)
	GameTooltip.AddLine = add
	check(said:find("Not while preparing: stop the preparation to send everything.", 1, true), "says why: " .. said)
	check(U.frame.prepare:GetText():find("Stop preparing", 1, true), "Stop preparing")
	P.SetPreparing(nil); WOW.Advance(1); U.Update()
	check(all:IsShown() and all:IsEnabled(), "Send all: not preparing")
end
