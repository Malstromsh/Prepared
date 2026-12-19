-- The stacks regrouped around each transfer: the game leaves 15 and 10 apart
-- (Transfer.lua).
local MONGOOSE, TITANS, TWIN = 13452, 13510, 90001

function SETUP()
	WOW.UseBags({ [0] = 4, [1] = 4, [-1] = 8 })
	WOW.items[MONGOOSE] = { name = "Elixir of the Mongoose", stack = 20 }
	WOW.items[TWIN] = { name = "Elixir of the Mongoose", stack = 20 }
	WOW.items[TITANS] = { name = "Flask of the Titans", stack = 5 }
end

function RUN()
	login()
	local ns = ShConsums
	local function Choice() return { p = ns.Presets.Preparing(), forKey = ns.Presets.PreparingFor() } end
	local P, T, S = ns.Presets, ns.Transfer, WOW.slots
	local p = P.New("Raid")
	P.AddItem(p, MONGOOSE).want = 25
	P.AddItem(p, TITANS).want = 2
	P.Changed(); P.SetPreparing(p.id)
	local function Set(bags, bank, inbox)
		for _, bag in ipairs({ 0, 1, -1 }) do for i = 1, 8 do S[bag][i] = nil end end
		for i, s in pairs(bags) do S[i > 4 and 1 or 0][i > 4 and i - 4 or i] = s end
		for i, s in pairs(bank or {}) do S[-1][i] = s end
		WOW.inbox, WOW.moves, WOW.chat, WOW.taken = inbox or {}, 0, {}, 0
		WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Fire("MAIL_INBOX_UPDATE"); WOW.Advance(1)
	end
	-- the stacks of an item in the bags, the largest first
	local function Stacks(id)
		local out = {}
		for bag = 0, 1 do for i = 1, 4 do local s = S[bag][i]; if s and s[1] == id then out[#out + 1] = s[2] end end end
		table.sort(out, function(a, b) return a > b end)
		return table.concat(out, "+")
	end
	local function Full(n) local out = {}; for i = 1, n do out[i] = { 99, 1 } end return out end

	-- the mailbox
	WOW.Mail(true)
	Set({ { MONGOOSE, 15 } }, nil, { { { MONGOOSE, 10 } } })
	T.TakeFromMail(Choice()); WOW.Advance(10)
	eq(Stacks(MONGOOSE), "20+5", "15 and 10 from the mail")
	Set({ { MONGOOSE, 8 }, { MONGOOSE, 5 } }, nil, { { { MONGOOSE, 4 } }, { { MONGOOSE, 8 } } })
	T.TakeFromMail(Choice(), MONGOOSE); WOW.Advance(10)
	eq(Stacks(MONGOOSE), "20+5", "four stacks, a line's click")
	check(not WOW.cursor and not T.Busy() and #WOW.chat == 0, "over")

	-- one free slot: each attachment lands there, regrouped to free it again
	local bags = Full(6); bags[7] = { MONGOOSE, 1 }
	Set(bags, nil, { { { MONGOOSE, 8 } }, { { MONGOOSE, 8 } }, { { MONGOOSE, 3 } } })
	p.items[1].want = 20; P.Changed()
	eq(select(2, T.PlanMail(Choice())), 0, "enough with one free slot")
	T.TakeFromMail(Choice()); WOW.Advance(20)
	eq(Stacks(MONGOOSE), "20", "all in one stack")
	-- none free, nothing to regroup: refused
	bags = Full(7); bags[8] = { MONGOOSE, 12 }
	Set(bags, nil, { { { MONGOOSE, 8 } } })
	T.TakeFromMail(Choice()); WOW.Advance(5)
	check(WOW.taken == 0 and chatContains("1 more free slot"), "no slot to land in: refused")
	-- none free, two stacks to regroup: that frees one
	bags = Full(6); bags[7], bags[8] = { MONGOOSE, 6 }, { MONGOOSE, 6 }
	Set(bags, nil, { { { MONGOOSE, 8 } } })
	T.TakeFromMail(Choice()); WOW.Advance(10)
	eq(Stacks(MONGOOSE), "20", "regrouped first, then taken")
	WOW.Mail(false)

	-- the bank: what was apart in the bags too; the room counted so
	p.items[1].want = 25; P.Changed()
	WOW.Bank(true)
	bags = Full(5); bags[6], bags[7], bags[8] = { MONGOOSE, 8 }, { MONGOOSE, 4 }, { MONGOOSE, 3 }
	Set(bags, { { MONGOOSE, 10 }, { TITANS, 5 } })
	eq(select(2, T.PlanBank(Choice())), 0, "three stacks in one: room for the rest")
	T.TakeFromBank(Choice()); WOW.Advance(20)
	eq(Stacks(MONGOOSE) .. "/" .. Stacks(TITANS), "20+5/2", "taken, regrouped")
	-- other items left alone
	Set({ { MONGOOSE, 8 }, { MONGOOSE, 8 }, { TITANS, 1 }, { TITANS, 1 } }, { { MONGOOSE, 9 } })
	T.TakeFromBank(Choice()); WOW.Advance(10)
	eq(Stacks(MONGOOSE) .. "/" .. Stacks(TITANS), "20+5/1+1", "only the items moved")

	-- an equivalent item: in stacks of its own
	local same = ns.Catalog.Equivalents
	ns.Catalog.Equivalents = function(id) if id == MONGOOSE or id == TWIN then return { MONGOOSE, TWIN } end return same(id) end
	Set({ { MONGOOSE, 5 }, { MONGOOSE, 5 }, { TWIN, 4 }, { TWIN, 4 } }, { { TWIN, 7 } })
	T.TakeFromBank(Choice()); WOW.Advance(10)
	eq(Stacks(MONGOOSE) .. "/" .. Stacks(TWIN), "10/15", "never mixed")
	ns.Catalog.Equivalents = same

	-- a locked stack is not touched; a fight stops it
	Set({ { MONGOOSE, 5, locked = true }, { MONGOOSE, 5 }, { MONGOOSE, 5 } }, { { MONGOOSE, 10 } })
	S[0][4] = { 99, 1 }
	T.TakeFromBank(Choice()); WOW.Advance(0.2)
	eq(S[0][1][2], 5, "the locked one waits")
	WOW.state.combat = true; WOW.Advance(5); WOW.state.combat = false
	check(not T.Busy() and #WOW.chat == 0, "a fight: stops, nothing said")
end
