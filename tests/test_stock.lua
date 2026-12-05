-- The account's stock: bags, bank and mailbox of every character (Stock.lua).
local MONGOOSE, TITANS = 13452, 13510

function RUN()
	login()
	local ns = ShConsums
	local p = ns.Presets.New("Raid")
	ns.Presets.AddItem(p, MONGOOSE).want = 20
	ns.Presets.AddItem(p, TITANS).want = 2

	-- this character's bags, remembered for the others
	WOW.state.bags[MONGOOSE] = 5
	ns.Stock.ScanBags()
	eq(ns.char.bags[MONGOOSE], 5, "bags remembered")

	-- read slot by slot when the game allows it (bags, then the bank)
	local slots = { [0] = { [1] = { MONGOOSE, 3 }, [4] = { MONGOOSE, 2 }, [6] = { 999999, 1 } }, [-1] = { [2] = { TITANS, 4 } } }
	local C = C_Container
	C.GetContainerNumSlots = function(bag) return slots[bag] and 16 or 0 end
	C.GetContainerItemID = function(bag, slot) local s = slots[bag] and slots[bag][slot]; return s and s[1] end
	C.GetContainerItemInfo = function(bag, slot) local s = slots[bag] and slots[bag][slot]; return s and { stackCount = s[2] } end
	ns.Stock.ScanBags()
	eq(ns.char.bags[MONGOOSE], 5, "bags read by slot, stacks added up")
	check(ns.char.bags[999999] == nil, "untracked items left out")
	local savedBank = ns.char.bank
	ns.Stock.bankOpen = true
	ns.Stock.ScanBank()
	eq(ns.char.bank[TITANS], 4, "the bank read by slot")
	ns.Stock.bankOpen = false
	ns.char.bank = savedBank
	-- Forever: a reagent bag (5) among the bags, the bank in tabs
	Enum = { BagIndex = { ReagentBag = 5, CharacterBankTab_1 = 6, CharacterBankTab_2 = 7 } }
	eq(table.concat(ns.Stock.BagIds(), ","), "0,1,2,3,4,5", "Forever: the reagent bag with the bags")
	eq(table.concat(ns.Stock.BankIds(), ","), "6,7", "Forever: the bank's tabs only (not the reagent bag)")
	Enum = nil
	eq(table.concat(ns.Stock.BankIds(), ","), "-1,5,6,7,8,9,10", "classic: the bank and its bags")
	C.GetContainerNumSlots, C.GetContainerItemID, C.GetContainerItemInfo = nil, nil, nil
	ns.Stock.ScanBags()
	eq(ns.char.bags[MONGOOSE], 5, "without the slot API: as before")

	-- this character's mailbox, read when open
	WOW.inbox = { { [1] = { MONGOOSE, 3 } } }
	ns.Stock.ScanMail()
	eq(ns.Stock.Mail(MONGOOSE), 3, "mailbox read")

	-- two other characters: a mule of the same realm and faction, one of the other faction
	ns.db.chars["Mule-Bite"] = { faction = ns.char.faction, bags = { [MONGOOSE] = 4 }, bank = { [MONGOOSE] = 6, [TITANS] = 1 } }
	ns.db.chars["Horde-Bite"] = { faction = "Horde", bags = { [MONGOOSE] = 50 } }
	ns.db.chars["Far-Elsewhere"] = { faction = ns.char.faction, bags = { [MONGOOSE] = 50 } }
	local alts = ns.Stock.Alts(MONGOOSE)
	check(#alts == 1 and alts[1].name == "Mule" and alts[1].n == 10, "the mule only: same realm and faction")

	-- the shopping: bags 5, mail 3, mule 10, then 2 to get
	local row
	for _, r in ipairs(ns.Presets.Shopping(p)) do if r.id == MONGOOSE then row = r end end
	check(row.fromMail == 3 and row.fromAlts == 10 and row.toGet == 2, "mail, then the mule, then buy")
	local how = {}
	for _, h in ipairs(ns.Presets.HowToGet(row)) do how[#how + 1] = h[1] end
	eq(table.concat(how, ", "), "3 in the mail, 10 from Mule, 2 to buy", "where to get them")
	local c = ns.Presets.ShoppingCounts(p)
	check(c.mail == 1 and c.alt == 2 and c.get == 2, "counts: mail 1, alts 2, get 2 (Mongoose, Titans)")

	-- mail sent to the mule: in its mailbox
	WOW.sendMail = { [1] = { TITANS, 1 } }
	ns.Stock.OnSendMail("mule")
	ns.Stock.OnMailSent()
	eq(ns.db.chars["Mule-Bite"].mail[TITANS], 1, "mail sent to the mule counted in its mailbox")
	ns.Stock.OnSendMail("Stranger")
	ns.Stock.OnMailSent()
	check(ns.db.chars["Stranger-Bite"] == nil, "mail to someone else: nothing")

	-- won at the auction house: in the mailbox, from the game's message
	local nameByID = C_Item.GetItemNameByID
	C_Item.GetItemNameByID = function(id) return ({ [MONGOOSE] = "Elixir of the Mongoose", [TITANS] = "Flask of the Titans" })[id] end
	local before = ns.Stock.Mail(MONGOOSE)
	-- away from the auction house: the chat is not read
	WOW.Fire("CHAT_MSG_SYSTEM", "You won an auction for Elixir of the Mongoose (x5)")
	eq(ns.Stock.Mail(MONGOOSE), before, "not read away from the auction house")
	WOW.Fire("AUCTION_HOUSE_SHOW")
	WOW.Fire("CHAT_MSG_SYSTEM", "You won an auction for Elixir of the Mongoose (x5)")
	eq(ns.Stock.Mail(MONGOOSE), before + 5, "the stack bought, in the mail")
	WOW.Fire("CHAT_MSG_SYSTEM", "You won an auction for Flask of the Titans")
	eq(ns.Stock.Mail(TITANS), 1, "no count in the message: one")
	WOW.Fire("CHAT_MSG_SYSTEM", "You won an auction for Something Else (x3)")
	WOW.Fire("CHAT_MSG_SYSTEM", "Bid accepted.")
	eq(ns.Stock.Mail(MONGOOSE), before + 5, "other messages: nothing")
	-- only written into the chat (this client): read there, once over
	-- the windows, with a timestamp and colours
	WOW.now = WOW.now + 5
	WOW.Fire("AUCTION_HOUSE_CLOSED")
	WOW.now = WOW.now + 3 -- just closed: still read
	ChatFrame1:AddMessage("04:25:37 |cffffff00You won an auction for Elixir of the Mongoose (x2)|r")
	ChatFrame2:AddMessage("04:25:37 |cffffff00You won an auction for Elixir of the Mongoose (x2)|r")
	eq(ns.Stock.Mail(MONGOOSE), before + 7, "from the chat line, once")
	WOW.now = WOW.now + 20
	ChatFrame1:AddMessage("You won an auction for Elixir of the Mongoose (x2)")
	eq(ns.Stock.Mail(MONGOOSE), before + 7, "long after closing: not read")
	C_Item.GetItemNameByID = nameByID

	-- Forever: a first name and a surname, only the first one at first
	local unitName, fullName = UnitName, UnitFullName
	-- (the surname is UnitName's second value there)
	UnitName, UnitFullName = function() return "Brioche", "Dorée" end, function() return "Brioche" end
	eq(ns.PlayerName(), "Brioche", "the key keeps the first name")
	ns.Stock.LearnFullName()
	eq(ns.char.fullName, "Brioche Dorée", "the full name kept (for mail)")
	UnitName, UnitFullName = unitName, fullName

	-- /cons check: kept against the game
	ns.Stock.ScanBags()
	local r = ns.Stock.Check()
	local all = table.concat(r.bad, " | ")
	check(not all:find("bags kept"), "bags kept right: " .. all)
	ns.char.bags[MONGOOSE] = (ns.char.bags[MONGOOSE] or 0) + 4
	r = ns.Stock.Check()
	all = table.concat(r.bad, " | ")
	check(all:find("bags kept, " .. ns.Catalog.Name(MONGOOSE) .. ": kept %d+, the game %d+"), "a wrong count shown: " .. all)
	ns.Commands.Run("check")
	check(chatContains("check: ") , "/cons check prints")
	ns.Stock.ScanBags()
end
