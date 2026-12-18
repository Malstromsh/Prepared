-- The bag room a preset asks for, in the editor's footer after the costs:
-- red "+N" short, gold "just fits", green "N free" (what is carried counts).
local TITANS, MONGOOSE, STEW = 13510, 13452, 250068
local STONE = 12404

function SETUP()
	WOW.items[TITANS] = { name = "Flask of the Titans", stack = 1 }
	WOW.items[MONGOOSE] = { name = "Elixir of the Mongoose", stack = 20 }
	WOW.items[STEW] = { name = "Stew", stack = 20 }
	WOW.state.bags[MONGOOSE] = 5
end

function RUN()
	login()
	local ns = ShConsums
	local p = ns.Presets.New("Raid")
	ns.Presets.AddItem(p, TITANS).want = 2      -- 2 slots
	ns.Presets.AddItem(p, MONGOOSE).want = 30   -- 2 slots, 1 taken already
	ns.Presets.AddItem(p, STEW).want = 20       -- 1 slot
	ns.Presets.Changed(); WOW.Advance(1)
	-- 2 + 1 + 1 slots to fill
	WOW.freeSlots = { [0] = 2, [1] = 0 }
	local room = ns.Stock.BagRoom(p)
	eq(room.extra, 4, "4 slots to fill (5 Mongoose carried take one)")
	eq(room.free, 2, "2 free")
	check(ns.ConfigUI.BagsText(p):find("ff4040%+2"), "red +2: " .. ns.ConfigUI.BagsText(p))
	WOW.freeSlots = { [0] = 4 }
	check(ns.ConfigUI.BagsText(p):find("just fits"), "gold: just fits")
	WOW.freeSlots = { [0] = 7 }
	check(ns.ConfigUI.BagsText(p):find("66dd66.-3 free"), "green: 3 free")
	-- an item in two entries (a hand each, one marked Light): its stacks once
	WOW.items[STONE] = { name = "Dense Sharpening Stone", stack = 20 }
	local function Stones(want, have)
		local q = { items = { { id = STONE, slot = "mh", want = want, light = true }, { id = STONE, slot = "oh", want = want } } }
		WOW.state.bags[STONE] = have
		return ns.Stock.BagRoom(q).extra
	end
	eq(Stones(10, 0), 1, "10 + 10: one slot")
	eq(Stones(20, 20), 1, "20 + 20, 20 carried: one more")
	eq(Stones(20, 40), 0, "40 carried: none")
	-- the editor's footer, and its tooltip
	ns.Commands.Run("")
	local f = ShConsumsConfig
	ns.ConfigUI.Refresh()
	check(f.bags:IsShown() and f.bags.text.text:find("3 free"), "in the footer")
	local lines = {}
	GameTooltip.AddLine = function(_, t) lines[#lines + 1] = t end
	GameTooltip.AddDoubleLine = function(_, l, r) lines[#lines + 1] = l .. "=" .. r end
	f.bags.scripts.OnEnter(f.bags)
	check(GameTooltip:IsShown(), "its tooltip")
	-- short: no list of the consumables, the answer only
	local text = table.concat(lines, "|")
	check(text:find("fits in your bags, with 3 slots left"), "the answer: " .. text)
	check(not text:find("Flask of the Titans"), "no list: " .. text)
end
