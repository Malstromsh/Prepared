-- A character renamed (Chat -> Sha on Forever), or deleted.
function RUN()
	login()
	local ns = ShConsums
	local me = ns.CharKey()
	check(ns.char.guid == "Player-1-0000001", "the game's id kept")
	-- before the rename: the old record, its presets, Brioche preparing for it
	ns.db.chars["Old-Bite"] = { name = "Old", fullName = "Old Bite", realm = "Bite", class = ns.char.class,
		forced = 7, raid = { off = { healthstone = true } }, bank = { [13452] = 3 }, bankSeen = 100,
		bags = { [13452] = 9 } }
	ns.db.chars["Brioche-Bite"] = { name = "Brioche", realm = "Bite", class = "PRIEST", preparing = 1, preparingFor = "Old-Bite" }
	local mine = ns.Presets.New("Old's own")
	mine.scope, mine.owner, mine.creator = "char", "Old-Bite", "Old-Bite"
	ns.db.chars["Old-Bite"].forced = mine.id
	ns.char.raid = { off = { bshout = true } } -- the defaults of a first login
	ns.db.chars["Brioche-Bite"].bankAlt = "Old-Bite"
	ns.Commands.Run("rename Old")
	check(ns.db.chars["Old-Bite"] == nil, "the old record gone")
	eq(mine.owner, me, "its own preset follows")
	eq(mine.creator, me, "and stays its to share")
	eq(ns.char.forced, mine.id, "its settings follow (the preset forced)")
	check(ns.char.raid.off.healthstone and not ns.char.raid.off.bshout, "over the new defaults")
	eq(ns.char.bank[13452], 3, "the bank last seen follows")
	check((ns.char.bags or {})[13452] ~= 9, "the bags are this character's own reading")
	eq(ns.db.chars["Brioche-Bite"].preparingFor, me, "another character preparing for it: for the new name")
	eq(ns.db.chars["Brioche-Bite"].bankAlt, me, "the bank alt too")

	-- back to a name it had (Chat, Sha, Chat again): this record keeps its settings
	ns.charIsNew = false
	ns.db.chars["Sha-Bite"] = { name = "Sha", realm = "Bite", class = ns.char.class, raid = { off = { bshout = true } },
		trackerHidden = true }
	ns.Commands.Run("rename Sha")
	check(ns.db.chars["Sha-Bite"] == nil and ns.char.raid.off.healthstone and not ns.char.raid.off.bshout,
		"an existing record keeps its settings")
	eq(ns.char.trackerHidden, true, "and gets what it lacked")
	ns.char.trackerHidden = nil

	-- another class: not a rename
	ns.db.chars["Mage-Bite"] = { name = "Mage", realm = "Bite", class = "MAGE" }
	ns.Commands.Run("rename Mage")
	check(ns.db.chars["Mage-Bite"] ~= nil and chatContains("another character"), "another class is refused")

	-- renamed after the id was kept: seen at login (a first login under the new name)
	ns.charIsNew = true
	ns.db.chars["Older-Bite"] = { name = "Older", realm = "Bite", class = ns.char.class, guid = ns.char.guid, forced = 9 }
	local taken = ns.CheckRenamed()
	check(#taken == 1 and taken[1] == "Older" and ns.char.forced == 9, "a rename seen by the game's id")

	-- deleted: forgotten, its own presets with it, its shared ones open to all
	ns.db.chars["Gone-Bite"] = { name = "Gone", realm = "Bite", class = "MAGE" }
	local own = ns.Presets.New("Gone's own"); own.scope, own.owner, own.creator = "char", "Gone-Bite", "Gone-Bite"
	local shared = ns.Presets.New("Gone's shared"); shared.scope, shared.owner, shared.creator = "all", nil, "Gone-Bite"
	ns.db.chars["Brioche-Bite"].preparingFor = "Gone-Bite"
	ns.Commands.Run("forget Gone")
	check(ns.db.chars["Gone-Bite"] == nil, "forgotten")
	check(ns.Presets.Get(own.id) == nil, "its own preset gone")
	check(ns.Presets.Get(shared.id) ~= nil and shared.creator == nil, "its shared preset stays, anyone can change it")
	check(ns.db.chars["Brioche-Bite"].preparingFor == nil, "nobody prepares for it any more")
	ns.Commands.Run("forget " .. ns.PlayerName())
	check(ns.db.chars[me] ~= nil and chatContains("no other character named"), "never this character")
end
