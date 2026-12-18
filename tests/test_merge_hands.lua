-- The same stone or oil in two entries, a hand each: one on Auto, the counts
-- added, at the login and at an import. Those set apart by a mark stay so.
local SHARP, OIL, DEADLY, MONGOOSE, STONE_STACK = 12404, 20750, 20844, 13452, 20

function SETUP() WOW.items[SHARP] = { name = "Dense Sharpening Stone", stack = STONE_STACK } end

local function Text(p)
	local out = {}
	for _, e in ipairs(p.items) do
		out[#out + 1] = e.id .. "/" .. tostring(e.slot) .. "/" .. tostring(e.want) .. (e.light and "l" or "") .. (e.manual and "m" or "") .. (e.off and "x" or "")
	end
	return table.concat(out, " ")
end

function RUN()
	login()
	local ns = ShConsums
	local P = ns.Presets
	local function Login(...)
		local p = P.New("Old")
		p.items = { ... }
		P.OnLogin()
		local text = Text(p)
		P.OnLogin()
		eq(Text(p), text, "the next login changes nothing")
		return text, p
	end

	local text, p = Login({ id = SHARP, slot = "mh", want = 20 }, { id = MONGOOSE, want = 5 }, { id = SHARP, slot = "oh", want = 10 })
	eq(text, SHARP .. "/auto/30 " .. MONGOOSE .. "/nil/5", "merged, in the first one's place")
	local shop = P.Shopping(p)
	eq(shop[1].want, 30, "the same count to keep as before")
	eq(Login({ id = OIL, want = 4 }, { id = OIL, slot = "oh", want = 4 }), OIL .. "/auto/8", "no hand: the main one")
	eq(Login({ id = OIL, slot = "auto", want = 4 }, { id = OIL, slot = "oh", want = 4 }), OIL .. "/auto/8", "auto and a hand")
	eq(Login({ id = OIL, slot = "oh", want = 4 }, { id = OIL, slot = "oh", want = 4 }), OIL .. "/oh/8", "twice one hand: that hand")
	eq(Login({ id = OIL, slot = "mh", want = 4, light = true, manual = true }, { id = OIL, slot = "oh", want = 4, light = true, manual = true }),
		OIL .. "/auto/8lm", "the same marks: kept")
	for _, mark in ipairs({ "light", "manual", "off" }) do
		local e = { id = OIL, slot = "oh", want = 4, [mark] = true }
		local _, q = Login({ id = OIL, slot = "mh", want = 4 }, e)
		check(#q.items == 2 and q.items[1].slot == "mh" and q.items[2].slot == "oh", "one marked " .. mark .. ": apart")
	end
	eq(Login({ id = DEADLY, slot = "mh", want = 4 }, { id = DEADLY, slot = "oh", want = 4 }), DEADLY .. "/mh/4 " .. DEADLY .. "/oh/4", "a poison: a hand each")

	-- a shared preset
	local q = P.New("Shared")
	q.items = { { id = SHARP, slot = "mh", want = 20 }, { id = SHARP, slot = "oh", want = 20 } }
	eq(Text(ns.Share.Import(assert(ns.Share.Decode(ns.Share.Encode(q))))), SHARP .. "/auto/40", "imported: merged")
	-- a WoWSims setup over a hand already set
	q.items = { { id = SHARP, slot = "mh", want = 3 } }
	P.ImportWowSims(q, { items = { { SHARP, "mh" }, { SHARP, "oh" } } })
	eq(Text(q), SHARP .. "/auto/" .. (3 + STONE_STACK), "added to a set hand: merged")
end
