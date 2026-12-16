-- "My talents": the roles of the active talent set's main tree, read without
-- GetNumTalentTabs / GetTalentTabInfo, which Forever does not have.
local function Roles()
	local out = ""
	local roles = ShConsums.Catalog.SpecRoles()
	for _, r in ipairs({ "P", "T", "C", "H" }) do if roles[r] then out = out .. r end end
	return out
end

function RUN()
	local S = WOW.state
	login()
	check(GetNumTalentTabs == nil and GetTalentTabInfo == nil, "the mock has no talent tab API, as the game")

	-- without dual spec Context.spec is nil: the first set
	eq(ShConsums.Context.spec, nil, "no dual spec")
	S.specPoints = { { 31, 5, 0 }, { 0, 0, 0 } }
	eq(Roles(), "C", "balance")
	S.specPoints[1] = { 5, 31, 0 }
	eq(Roles(), "PT", "feral")
	S.specPoints[1] = { 0, 5, 31 }
	eq(Roles(), "H", "restoration: the trees in the window's order")
	S.specPoints[1] = { 0, 0, 0 }
	eq(Roles(), "PTCH", "no points: every role of the class")

	-- dual spec: the active set
	S.specs = 2
	S.specPoints = { { 31, 0, 0 }, { 0, 0, 31 } }
	eq(Roles(), "C", "primary")
	S.spec = 2
	eq(Roles(), "H", "secondary")

	-- the functions ItemRack defines when the game has none: 0 points
	GetNumTalentTabs = function() return 3 end
	GetTalentTabInfo = function() return 0, nil, nil, nil, 0, nil, 0, true end
	eq(Roles(), "H", "another addon's functions change nothing")

	-- cannot be read
	S.spec = WOW.SECRET
	eq(Roles(), "C", "secret active set: the first one")
	S.spec = 1
	S.specPoints[1] = { WOW.SECRET, WOW.SECRET, WOW.SECRET }
	eq(Roles(), "PTCH", "secret points: every role")
	C_Traits = nil
	eq(Roles(), "PTCH", "no trait API: every role")
end
