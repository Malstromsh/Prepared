-- The compact layout: bare icons in a grid, its directions and alignments, the
-- time, the sweep and the count on them, a list while preparing, the clicks.
local MONGOOSE, STEW, TITANS, SHARP, POTION = 13452, 250068, 13510, 12404, 13444
local worn = { [16] = 1, [17] = 1 }

function SETUP()
	for _, id in ipairs({ MONGOOSE, STEW, SHARP, POTION }) do WOW.state.bags[id] = 5 end
	GetInventoryItemID = function(_, slot) return worn[slot] end
	local instant = C_Item.GetItemInfoInstant
	C_Item.GetItemInfoInstant = function(id) if id == 1 then return 1, nil, nil, nil, nil, 2, 7 end return instant(id) end -- a sword
	-- an account in the old compact layout
	ShConsumsDB = { settings = { look = { compact = true, width = 214, grow = "up" } } }
end

function RUN()
	login()
	local ns = ShConsums
	local T, P, look = ns.TrackerUI, ns.Presets, ns.Look()

	-- the old compact layout: the same grid, with the new settings
	check(look.compactSize == 24 and look.compactGapX == 10 and look.compactGapY == 2 and look.compactPerLine == 5, "migrated: the same cells, 5 in a line")
	check(look.compactTime == "under" and look.compactDir == "rightup" and look.compactSweep and look.compactStock, "the time under it, growing upwards")
	look.compactSize = 40; ns.InitDB()
	eq(look.compactSize, 40, "once")
	ShConsumsDB.settings.look = {}; ns.InitDB()
	look = ns.Look()
	check(look.compact == false and look.compactSize == 30 and look.compactPerLine == 6 and look.compactTime == "in", "the others: the defaults")

	-- the grid: each direction and alignment, 3 in a line, 5 icons then 2
	look.compactSize, look.compactGapX, look.compactGapY, look.compactPerLine = 30, 5, 10, 3
	local function Grid(groups)
		local spots, w, h = T.Grid(groups, look)
		local out = {}
		for _, s in ipairs(spots) do out[#out + 1] = s[1] .. "," .. s[2] end
		return table.concat(out, " "), w, h
	end
	local X = { -- the lines, from the first: each icon's x
		right = { "0 35 70", "0 35", "0 35" }, left = { "70 35 0", "70 35", "70 35" },
		rightCentered = { "0 35 70", "17 52", "17 52" }, leftCentered = { "70 35 0", "52 17", "52 17" },
	}
	for _, side in ipairs({ "right", "left" }) do
		for _, way in ipairs({ "down", "up" }) do
			for _, cx in ipairs({ false, true }) do
				for _, cy in ipairs({ false, true }) do
					look.compactDir, look.compactCenterX, look.compactCenterY = side .. way, cx, cy
					local want = {}
					for l, xs in ipairs(X[side .. (cx and "Centered" or "")]) do
						for x in xs:gmatch("%d+") do want[#want + 1] = x .. "," .. (way == "down" and l - 1 or 3 - l) * 40 end
					end
					local got, w, h = Grid({ 5, 2 })
					eq(got, table.concat(want, " "), look.compactDir .. (cx and ", centered" or ""))
					check(w == 100 and h == 110, "its size: " .. w .. " x " .. h)
				end
			end
		end
	end
	look.compactDir, look.compactCenterX, look.compactCenterY = "rightdown", false, false
	look.compactPerLine = 1
	eq(Grid({ 3 }), "0,0 0,40 0,80", "one in a line")
	look.compactPerLine = 20
	local _, w, h = Grid({ 7, 2 })
	check(w == 7 * 35 - 5 and h == 70, "twenty in a line: the raid buffs on their own")
	_, w, h = Grid({ 0, 2 })
	check(w == 65 and h == 30, "the raid buffs alone: the first line")
	look.compactTime = "under"
	_, w, h = Grid({ 7, 2 })
	eq(h, 2 * (30 + 14) + 10, "the time under the icons: room for it")
	look.compactTime, look.compactPerLine = "in", 6

	-- the tracker: the icons alone
	look.onlyDue, look.compact = false, true
	ns.settings.placement = "float"; T.Place()
	local p = P.New("Raid")
	for _, id in ipairs({ MONGOOSE, STEW, TITANS, POTION }) do P.AddItem(p, id).want = 10 end
	P.Force(p.id)
	WOW.state.auras[ns.Catalog.Get(MONGOOSE).b] = { expirationTime = WOW.now + 3130, duration = 3600 }
	WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	T.ApplyLook()
	local f = T.frame
	local mouse
	function f:EnableMouse(on) mouse = on end
	T.ApplyLook()
	local function Line(id) for i, row in ipairs(T.rows) do if row:IsShown() and row.data and row.data.id == id then return row, i end end end
	check(not f.title:IsShown() and not f.gear:IsShown() and not f.footer:IsShown() and not f.accent:IsShown(), "no title, no cog, no bottom line")
	check(f.backdropColor[4] == 0, "no background")
	eq(mouse, false, "the gaps let the clicks through")
	check(f:GetWidth() == 4 * 35 - 5 and f:GetHeight() == 30, "as large as its icons")
	local row = Line(MONGOOSE)
	check(not row.name:IsShown() and not row.right:IsShown() and row.over:IsShown(), "no name")
	check(row.time.text:find("52m", 1, true) and row.time.point[1] == "CENTER", "its time on it, short: " .. row.time.text)
	check(row.cd:IsShown() and row.cd.cd[2] == 3600, "swept")
	check(row.stock.text:find("ffffff5", 1, true), "the count in the corner: " .. row.stock.text)
	check(Line(STEW).icon.desaturated and Line(STEW).time.text == "" and Line(STEW).icon.alpha == 0.6, "missing: greyed, no text")
	check(Line(TITANS).icon.alpha == 0.35 and Line(TITANS).stock.text:find("ff40400", 1, true), "none left: paler, a red 0")
	check(Line(POTION).stock.text:find("ff40405", 1, true), "carried, under the count to keep: red")
	Line(STEW).scripts.OnEnter(Line(STEW))
	check(GameTooltip:IsShown(), "a tooltip")
	-- the options
	look.compactTime, look.compactSweep, look.compactStock = "under", false, false; T.ApplyLook()
	row = Line(MONGOOSE)
	check(row.time.point[1] == "TOP" and row.time.point[3] == "BOTTOM" and f:GetHeight() == 44, "the time under it")
	check(not row.cd:IsShown() and row.stock.text == "", "no sweep, no count")
	look.compactTime, look.compactSweep, look.compactStock = "in", true, true; T.ApplyLook()

	-- each second: the times alone, when they change
	local redraws, sweeps, texts, Refresh = 0, 0, 0, T.Refresh
	row = Line(MONGOOSE)
	T.Refresh = function() redraws = redraws + 1 end
	function row.cd:SetCooldown() sweeps = sweeps + 1 end
	local SetText = row.time.SetText
	function row.time:SetText(t) texts = texts + 1; SetText(self, t) end
	T.nextChange = WOW.now + 1e6
	for _ = 1, 5 do T.Tick() end
	WOW.now = WOW.now + 60; T.Tick()
	check(redraws == 0 and sweeps == 0 and texts == 1, "six seconds: one text written, nothing else: " .. texts)
	T.Refresh = Refresh
	for left, text in pairs({ [45] = "45s", [60] = "1m", [3599] = "59m", [3870] = "1h" }) do eq(ns.Tracker.FormatShort(1000 + left, 1000), text, "short: " .. left) end

	-- a fight: no counts
	look.hideInCombat = false
	WOW.state.combat = true; WOW.Fire("PLAYER_REGEN_DISABLED")
	eq(Line(STEW).stock.text, "", "a fight: the count goes")
	T.Refresh()
	eq(Line(STEW).stock.text, "", "in a redraw too")
	check(Line(MONGOOSE).time.text:find("m", 1, true), "the time stays")
	WOW.state.combat = false; WOW.Fire("PLAYER_REGEN_ENABLED"); WOW.Advance(1)
	check(Line(STEW).stock.text:find("5"), "back after it")

	-- preparing: the list, then the icons again
	P.SetPreparing(p.id); WOW.Advance(1)
	row = Line(TITANS)
	check(row.name:IsShown() and row.right:IsShown() and row.sub:IsShown() and not row.over:IsShown(), "preparing: names, counts, where from")
	check(f.title:IsShown() and f.prepBtn:IsShown() and f:GetWidth() >= 214 and mouse == true, "its title, Stop preparing, its frame")
	P.SetPreparing(nil); WOW.Advance(1)
	check(not Line(TITANS).name:IsShown() and not f.title:IsShown() and not f.prepBtn:IsShown() and f:GetWidth() == 135 and mouse == false, "stopped: the icons")

	-- nothing to show: an icon its tooltip names
	P.Force(nil); p.auto = false
	local Active = P.Active
	P.Active = function() return nil end
	ns.settings.hideNoPreset = nil; T.Refresh()
	check(T.rows[1]:IsShown() and T.rows[1].icon.texture:find("QuestionMark"), "no preset: an icon")
	T.rows[1].scripts.OnEnter(T.rows[1])
	eq(GameTooltip:GetText(), "No active preset here", "named")
	P.Active = Active

	-- the clicks: the same use, each hand its own
	p = P.New("Hands")
	p.items = { { id = SHARP, slot = "mh", want = 5 }, { id = SHARP, slot = "oh", want = 5 } }
	P.Force(p.id); WOW.Advance(1); T.Refresh()
	local rect = ns.Rebuff.ScreenRect
	ns.Rebuff.ScreenRect = function(r) return 100 + r.point[4], 500 + r.point[5], r:GetWidth(), r:GetHeight() end
	ns.RowClicks.Update()
	local hands = {}
	for i, r in ipairs(T.rows) do
		if r:IsShown() and r.data then
			local b = ns.RowClicks.buttons[i]
			check(b:IsShown() and b.width == 30 and b.height == 30 and b.point[4] == 100 + r.point[4], "a use button over the icon")
			ns.RowClicks.PreClick(b, "LeftButton", true)
			hands[#hands + 1] = r.slot.text .. " " .. tostring(b:GetAttribute("macrotext1")):match("/use (%d+)$")
		end
	end
	eq(table.concat(hands, ", "), "MH 16, OH 17", "each hand")
	ns.Rebuff.ScreenRect = rect
end
