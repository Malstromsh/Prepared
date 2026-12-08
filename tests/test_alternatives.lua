-- "Replace with" on a scroll of Strength or Agility: its other ranks, then
-- the elixirs and Jujus of its stat in a section of their own.
function RUN()
	login()
	local ns = ShConsums
	local function Find(alts, label, name)
		for _, s in ipairs(alts) do
			if s.label == label then
				for _, o in ipairs(s.items) do if o.n == name then return true end end
			end
		end
	end
	local str = ns.Catalog.Alternatives(10310, nil, 12, true)
	check(Find(str, "Strength", "Scroll of Strength III"), "its other rank")
	check(Find(str, "Elixirs & Jujus", "Juju Power"), "Juju Power")
	check(Find(str, "Elixirs & Jujus", "Elixir of Brute Force"), "Elixir of Brute Force")
	check(not Find(str, "Elixirs & Jujus", "Elixir of the Mongoose"), "not an Agility elixir")
	local agi = ns.Catalog.Alternatives(10309, nil, 12, true)
	check(Find(agi, "Elixirs & Jujus", "Elixir of the Mongoose"), "the Mongoose for Agility")
	check(Find(agi, "Elixirs & Jujus", "Elixir of Greater Agility"), "Greater Agility")
	-- an elixir does not offer the scrolls back
	for _, s in ipairs(ns.Catalog.Alternatives(13452, nil, 12, true)) do
		for _, o in ipairs(s.items) do check(o.k ~= "scroll", "no scroll for the Mongoose: " .. o.n) end
	end
end
