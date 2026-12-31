-- A buff on that does not stack with a consumable of the preset and is at
-- least as strong covers it, from the preset or not; a weaker one does not.
local PHALANX, GDEF, LDEF, GFORT = 250329, 13445, 3389, 250335
local GAGI, FEROCITY, MONGOOSE = 9187, 250350, 13452
local TITANS, PRECISION = 13510, 274275
local SPELL = { [PHALANX] = 1250920, [GDEF] = 11348, [LDEF] = 3220, [GFORT] = 1250931,
	[GAGI] = 11334, [FEROCITY] = 1250985, [TITANS] = 17626, [PRECISION] = 1293742 }

function SETUP()
	for id in pairs(SPELL) do WOW.state.bags[id] = 5 end
end

local ns
local function aura(id, left) WOW.state.auras[SPELL[id]] = left and { expirationTime = WOW.now + left, duration = 3600 } or nil end
local function read() WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1) end
local function row(p, id)
	for _, r in ipairs(ns.Tracker.Rows(p)) do if r.id == id then return r end end
end
local function nextIds()
	local out = {}
	local a = ns.Rebuff.Next()
	if a then out[a.id] = true end
	for _, r in ipairs(ns.Tracker.Rows(ns.Presets.Active())) do
		if r.state == "missing" or r.state == "low" then out[r.id] = true end
	end
	return out, a and a.id
end
local function preset(name, ids)
	local p = ns.Presets.New(name)
	for _, id in ipairs(ids) do ns.Presets.AddItem(p, id).manual = nil end
	ns.Presets.Force(p.id)
	WOW.Advance(1)
	return p
end

function RUN()
	login()
	ns = ShConsums
	ns.Look().onlyDue = false
	local C = ns.Catalog

	-- the lists: other groups, at least as strong, kept
	local function ids(list) local s = {} for _, o in ipairs(list) do s[o.id] = true end return s end
	local r = ids(C.Rivals(C.Get(GDEF)))
	check(r[PHALANX], "Phalanx covers Greater Defense")
	check(not r[LDEF], "not its own group (Lesser Defense)")
	local ra = ids(C.Rivals(C.Get(GAGI)))
	check(ra[MONGOOSE], "Mongoose covers Greater Agility")
	check(not ra[FEROCITY], "not Ferocity, weaker (Agility 18)")
	check(C.Rivals(C.Get(GDEF)) == C.Rivals(C.Get(GDEF)), "kept from one call to the next")
	eq(#C.Rivals(C.Get(TITANS)), 0, "a flask: none")

	-- 1. Phalanx on, not in the preset: Greater Defense covered
	local p = preset("Tank", { GDEF })
	aura(PHALANX, 3000); read()
	local d = row(p, GDEF)
	eq(d.state, "active", "Greater Defense done under Phalanx")
	eq(d.via, PHALANX, "by Phalanx")
	local due, nxt = nextIds()
	check(not due[GDEF] and nxt ~= GDEF, "neither due nor next")
	-- its tooltip says so
	local lines = {}
	local add = GameTooltip.AddLine
	GameTooltip.AddLine = function(self, text, ...) lines[#lines + 1] = text; return add(self, text, ...) end
	for _, rw in ipairs(ns.TrackerUI.rows) do if rw.data and rw.data.id == GDEF then rw.scripts.OnEnter(rw) end end
	GameTooltip.AddLine = add
	local said = false
	for _, t in ipairs(lines) do if tostring(t):find("Covered by", 1, true) then said = true end end
	check(said, "tooltip: Covered by")

	-- 2. Phalanx under the rebuff threshold: due again; gone: missing
	aura(PHALANX, 60); read()
	eq(row(p, GDEF).state, "low", "Phalanx ending: Greater Defense low")
	check(nextIds()[GDEF], "due again")
	aura(PHALANX, nil); read()
	eq(row(p, GDEF).state, "missing", "Phalanx gone: missing")
	eq(row(p, GDEF).via, nil, "covered by nothing")

	-- 4. weaker, same group, not in the preset: due (Greater Defense replaces it)
	aura(LDEF, 3000); read()
	eq(row(p, GDEF).state, "missing", "Lesser Defense out of the preset covers nothing")
	check(nextIds()[GDEF], "Greater Defense due over Lesser Defense")
	aura(LDEF, nil)

	-- 3. weaker, other group: Ferocity does not cover Greater Agility
	local pa = preset("Melee", { GAGI })
	aura(FEROCITY, 3000); read()
	eq(row(pa, GAGI).state, "missing", "Ferocity weaker: Greater Agility due")
	aura(FEROCITY, nil)

	-- 5. stronger, same group, not in the preset: Phalanx covers Greater Fortitude
	local pf = preset("Health", { GFORT })
	aura(PHALANX, 3000); read()
	local df = row(pf, GFORT)
	check(df.state == "active" and df.via == PHALANX, "Phalanx covers Greater Fortitude (same group)")
	aura(PHALANX, nil)

	-- 6. both in the preset (an "or" group): the one on covers the other, whatever its strength
	local po = preset("Or", { TITANS, PRECISION, GDEF, LDEF })
	aura(PRECISION, 7200); aura(LDEF, 3000); read()
	local dt = row(po, TITANS)
	check(dt.state == "active" and dt.via == PRECISION, "Natural Precision covers Titans (both in the preset)")
	local dg = row(po, GDEF)
	check(dg.state == "active" and dg.via == LDEF, "Lesser Defense covers Greater Defense (both in the preset)")
	-- a flask out of the preset covers too: the one drunk is not wasted
	local pt = preset("Titans", { TITANS })
	local df2 = row(pt, TITANS)
	check(df2.state == "active" and df2.via == PRECISION, "Natural Precision out of the preset covers Titans")
	check(not nextIds()[TITANS], "Titans not due")
end
