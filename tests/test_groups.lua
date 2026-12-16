-- The exclusive groups' lists: worked out once, right for every consumable,
-- again when the catalog is built again.
function RUN()
	login()
	local ns = ShConsums
	local C = ns.Catalog
	local wrong, grouped = 0, 0
	for _, c in pairs(C.byId) do
		local want, n = {}, 0
		if c.g or c.k == "flask" then
			for id, o in pairs(C.byId) do if C.SameGroup(o, c) then want[id], n = true, n + 1 end end
			grouped = grouped + 1
		end
		local got = C.GroupMembers(c)
		if #got ~= n then wrong = wrong + 1 end
		for _, o in ipairs(got) do if not want[o.id] then wrong = wrong + 1 end end
	end
	check(grouped > 50, "consumables with a group: " .. grouped)
	eq(wrong, 0, "every list as the rule says")
	eq(#C.GroupMembers(nil), 0, "nothing for nothing")

	local flask
	for _, c in pairs(C.byId) do if c.k == "flask" then flask = c break end end
	check(C.GroupMembers(flask) == C.GroupMembers(flask), "kept from one call to the next")
	local n = #C.GroupMembers(flask)
	ns.CONSUMABLES[#ns.CONSUMABLES + 1] = { id = 99999, k = "flask", n = "Flask of Tests", r = "" }
	C.Build()
	eq(#C.GroupMembers(flask), n + 1, "the catalog built again: one more")
	C.AddCustom(88888) -- an item added by hand: no group
	eq(#C.GroupMembers(C.Get(88888)), 0, "an item added by hand")
	eq(#C.GroupMembers(C.Get(99999)), n + 1, "the others still there")
end
