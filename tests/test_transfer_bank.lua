-- Preparing at the open bank: the exact count taken, stacks split, the bag room
-- checked first (Transfer.lua).
local MONGOOSE, TITANS, JUICE = 13452, 13510, 21151
local BANK = -1

function SETUP()
	WOW.UseBags({ [0] = 4, [1] = 4, [-1] = 8, [5] = 4 })
	WOW.items[MONGOOSE] = { name = "Elixir of the Mongoose", stack = 20 }
	WOW.items[TITANS] = { name = "Flask of the Titans", stack = 5 }
	WOW.items[JUICE] = { name = "Rumsey Rum Black Label", stack = 20 }
end

function RUN()
	login()
	local ns = ShConsums
	local function Choice() return (ns.Transfer.ModeChoice()) end
	local P, T, S = ns.Presets, ns.Transfer, WOW.slots
	local p = P.New("Raid")
	P.AddItem(p, MONGOOSE).want = 25
	P.AddItem(p, TITANS).want = 2
	P.Changed()
	local function Fill(bag, ...) for i = 1, 8 do S[bag][i] = (select(i, ...)) or nil end end
	local function Reset()
		Fill(0); Fill(1); Fill(BANK); Fill(5)
		WOW.moves = 0
	end
	local function Take(id) T.TakeFromBank(Choice(), id); WOW.Advance(10) end

	-- 7 in an incomplete stack, 18 to take: no slot needed for 13 of them
	Fill(0, { MONGOOSE, 7 }); Fill(BANK, { MONGOOSE, 20 }, { MONGOOSE, 20 }, { TITANS, 5 })
	WOW.Bank(true)
	P.SetPreparing(p.id); WOW.Advance(1)
	Take()
	eq(WOW.Have(MONGOOSE), 25, "the exact count of Mongoose")
	eq(WOW.Have(TITANS), 2, "the flasks split")
	eq(WOW.Have(MONGOOSE, true), 22, "the rest stays")
	eq(S[0][1][2], 20, "the stack in the bags completed first")
	check(not T.Busy() and not WOW.cursor, "over, nothing on the cursor")
	local n = WOW.moves
	Take()
	eq(WOW.moves, n, "nothing more to take")

	-- whole stacks when they make the count
	Reset(); Fill(BANK, { MONGOOSE, 20 }, { MONGOOSE, 5 }, { TITANS, 2 })
	WOW.Advance(1); Take()
	eq(WOW.moves, 3, "three whole stacks, none split")
	eq(WOW.Have(MONGOOSE, true) + WOW.Have(TITANS, true), 0, "all taken")

	-- no room: nothing moves, how many slots lack
	Reset()
	Fill(BANK, { MONGOOSE, 20 }, { MONGOOSE, 20 }, { TITANS, 5 })
	for i = 1, 4 do S[0][i] = { 99, 1 }; S[1][i] = { 99, 1 } end
	S[1][4] = nil
	WOW.Advance(1)
	local _, missing = T.PlanBank(Choice())
	eq(missing, 2, "3 slots needed, one free")
	Take()
	eq(WOW.moves, 0, "nothing moved")
	check(chatContains("2 more free slot"), "how many are needed")
	-- one line alone fits
	Take(TITANS)
	eq(WOW.Have(TITANS), 2, "a line's own item")
	eq(WOW.Have(MONGOOSE), 0, "the others not")
	-- a herb bag holds no consumable
	Reset(); Fill(BANK, { TITANS, 5 })
	for i = 1, 4 do S[0][i] = { 99, 1 } end
	WOW.families[1] = 32
	WOW.Advance(1)
	eq(select(2, T.PlanBank(Choice())), 1, "its free slots do not count")
	WOW.families[1] = nil

	-- the line of the tracker: its tooltip, its click
	local function Line(id) for i, r in ipairs(ns.TrackerUI.rows) do if r:IsShown() and r.data and r.data.id == id then return r, i end end end
	local function Click(id)
		local _, i = Line(id)
		ns.RowClicks.PreClick({ index = i, SetAttribute = function() end }, "LeftButton", true)
		ns.RowClicks.PreClick({ index = i, SetAttribute = function() end }, "LeftButton", false)
	end
	local function Lines(id) local l = ns.TransferUI.RowLines(Line(id).data)[1]; return l and l[1] end
	Reset(); Fill(BANK, { TITANS, 5 }); WOW.Advance(1); ns.TrackerUI.Refresh()
	eq(Lines(TITANS), "Click: take 2 from bank", "the click told")
	eq(Lines(MONGOOSE), nil, "none in the bank: no click")
	Line(TITANS).scripts.OnEnter(Line(TITANS))
	Click(TITANS); WOW.Advance(3)
	eq(WOW.Have(TITANS), 2, "a click takes it")

	-- equivalent items (one name, two ids): counted together, never stacked
	local same = ns.Catalog.Equivalents
	ns.Catalog.Equivalents = function(id) if id == MONGOOSE or id == 90001 then return { MONGOOSE, 90001 } end return same(id) end
	Reset(); Fill(0, { MONGOOSE, 10 }); Fill(BANK, { 90001, 20 })
	WOW.Advance(1); Take()
	eq(WOW.Have(90001), 15, "the equivalent completes the count")
	eq(S[0][1][2], 10, "in a stack of its own")
	ns.Catalog.Equivalents = same

	-- a locked stack: waited for
	Reset(); Fill(BANK, { TITANS, 2, locked = true }); WOW.Advance(1)
	T.TakeFromBank(Choice()); WOW.Advance(1)
	eq(WOW.moves, 0, "locked: waits")
	T.TakeFromBank(Choice()); check(T.Busy(), "a second click: ignored")
	S[BANK][1].locked = nil; WOW.Advance(2)
	eq(WOW.Have(TITANS), 2, "then taken")
	-- locked for good, then a move that never lands: said, and over
	Reset(); Fill(BANK, { TITANS, 2, locked = true }); WOW.Advance(1); WOW.chat = {}
	Take()
	check(chatContains("did not move") and not T.Busy(), "locked for good: said")
	S[BANK][1].locked = nil; WOW.lost, WOW.chat = true, {}
	Take()
	check(chatContains("did not move") and not T.Busy(), "never lands: said")
	WOW.lost = nil

	-- the bags fill during it: stops
	Reset(); Fill(BANK, { MONGOOSE, 20 }, { MONGOOSE, 5 }, { TITANS, 2 }); WOW.Advance(1); WOW.chat = {}
	T.TakeFromBank(Choice())
	for bag = 0, 1 do for i = 1, 4 do S[bag][i] = S[bag][i] or { 99, 1 } end end
	WOW.Advance(10)
	check(chatContains("did not move") and not T.Busy() and not WOW.cursor, "no room any more: stops and says so")

	-- an item on the cursor, a fight, the bank closed
	Reset(); Fill(BANK, { MONGOOSE, 20 }, { MONGOOSE, 5 }, { TITANS, 2 }); WOW.Advance(1); WOW.chat = {}
	WOW.cursor = { id = 99, n = 1, bag = 0, slot = 1 }
	Take()
	check(WOW.moves == 0 and WOW.cursor, "the player's item stays on the cursor")
	WOW.cursor = nil
	WOW.state.combat = true; Take(); eq(WOW.moves, 0, "nothing in combat"); WOW.state.combat = false
	T.TakeFromBank(Choice()); WOW.state.combat = true; WOW.Advance(10)
	eq(WOW.moves, 1, "a fight starts: stops there")
	WOW.state.combat = false
	T.TakeFromBank(Choice()); WOW.Bank(false); WOW.Advance(10)
	eq(WOW.moves, 2, "the bank closed: stops there")
	eq(#WOW.chat, 0, "neither says anything")

	-- preparing for another character: what it needs from this one's bank
	ns.db.chars["Mule-Bite"] = { faction = ns.char.faction, realm = "Bite", name = "Mule", class = "DRUID", classID = 11,
		bags = { [MONGOOSE] = 20 }, bank = {}, mail = {} }
	Reset(); Fill(BANK, { MONGOOSE, 20 }, { TITANS, 5 })
	WOW.Bank(true); P.SetPreparing(p.id, "Mule-Bite"); WOW.Advance(1)
	Take()
	eq(WOW.Have(MONGOOSE) .. "/" .. WOW.Have(TITANS), "5/2", "what the other one lacks")

	-- the Cache of Mau'ari: with a Juju in the preset, missing in the bags
	local CACHE, POWER = ns.Catalog.MAUARI_CACHE, 12451
	P.SetPreparing(p.id)
	Reset(); Fill(BANK, { CACHE, 1 }, { TITANS, 5 }); WOW.Advance(1)
	Take()
	eq(WOW.Have(CACHE) .. "/" .. WOW.Have(TITANS), "0/2", "no Juju: the Cache stays")
	P.AddItem(p, POWER).want = 5; P.Changed()
	eq(#T.BankItems(Choice()), 1, "a Juju: the Cache alone left to take")
	WOW.Advance(1)
	check(ShConsumsTracker.moveBtns[1]:IsShown(), "the button for it alone")
	for bag = 0, 1 do for i = 1, 4 do S[bag][i] = S[bag][i] or { 99, 1 } end end
	eq(select(2, T.PlanBank(Choice())), 1, "its slot counted")
	S[1][4] = nil; Take()
	eq(WOW.Have(CACHE), 1, "taken")
	eq(#T.BankItems(Choice()), 0, "in the bags: nothing more")
	S[BANK][1] = { CACHE, 1 }; S[1][4] = nil; WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Advance(1)
	P.SetPreparing(p.id, "Mule-Bite"); WOW.Advance(1)
	for _, item in ipairs(T.BankItems(Choice())) do check(item.id ~= CACHE, "not for another character") end
	P.RemoveItem(p, 3)

	-- the source open comes first
	P.SetPreparing(p.id); Reset(); Fill(BANK, { TITANS, 5 }); WOW.Bank(false); WOW.Advance(2)
	ns.char.bank[TITANS] = 5
	WOW.inbox = { { { TITANS, 2 } } }
	ns.char.mail = { [TITANS] = 2 }
	local function Row() for _, r in ipairs(P.Shopping(p)) do if r.id == TITANS then return r end end end
	check(Row().fromBank == 2 and Row().fromMail == 0, "the bank first")
	WOW.Mail(true)
	check(Row().fromBank == 0 and Row().fromMail == 2, "at the mailbox: the mail first")
end
