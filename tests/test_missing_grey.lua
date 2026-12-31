-- The tracker, not preparing: a missing consumable greyed only when every line
-- is shown; with "Only show missing buffs" all is at full opacity. The line
-- (compact: the icon) of those out of stock stays greyed; the same in the
-- Settings tab's preview.
local MONGOOSE, STEW, TITANS = 13452, 250068, 13510

function SETUP()
	for _, id in ipairs({ MONGOOSE, STEW }) do WOW.state.bags[id] = 5 end
end

function RUN()
	login()
	local ns = ShConsums
	local T, P, look = ns.TrackerUI, ns.Presets, ns.Look()
	look.hideInCombat = false
	T.Place()
	local p = P.New("Raid")
	for _, id in ipairs({ MONGOOSE, STEW, TITANS }) do P.AddItem(p, id).want = 10 end
	P.Force(p.id)
	local function Aura(left)
		WOW.state.auras[ns.Catalog.Get(MONGOOSE).b] = { expirationTime = WOW.now + left, duration = 3600 }
		WOW.Fire("UNIT_AURA", "player"); WOW.Advance(1)
	end
	local function Line(id) for _, row in ipairs(T.rows) do if row:IsShown() and row.data and row.data.id == id then return row end end end
	local function Out() for _, row in ipairs(T.rows) do if row:IsShown() and row.data and row.data.out then return row end end end
	local function Full(row) return row.icon.desaturated == false and row.icon.alpha == 1 and not row.name.text:find("808080") end
	local function Grey(row) return row.icon.desaturated == true and row.icon.alpha == 0.6 end

	for _, compact in ipairs({ false, true }) do
		local how = compact and "compact" or "list"
		look.compact = compact
		T.ApplyLook()

		-- every line shown: the missing one greyed, the active one in full
		look.onlyDue = false
		Aura(3000); T.Refresh()
		check(Line(MONGOOSE) and Full(Line(MONGOOSE)), how .. ", all shown: the active one in full")
		local stew = Line(STEW)
		check(stew and Grey(stew) and stew.name.text:find("808080"), how .. ", all shown: the missing one greyed")
		check(Out() and Grey(Out()), how .. ", all shown: those out of stock greyed")

		-- only the missing ones: all in full
		look.onlyDue = true
		Aura(60); T.Refresh()
		check(Line(STEW) and Full(Line(STEW)), how .. ", only missing: the missing one in full")
		check(Line(MONGOOSE) and Full(Line(MONGOOSE)), how .. ", only missing: the one about to fade in full")
		check(Out() and Grey(Out()), how .. ", only missing: those out of stock still greyed")
	end

	-- the Settings tab's preview: the same
	local pv = T.CreatePreview(UIParent)
	local function PreviewLine(id) for _, row in ipairs(pv.rows) do if row:IsShown() and row.data and row.data.id == id then return row end end end
	for _, compact in ipairs({ false, true }) do
		local how = compact and "preview, compact" or "preview, list"
		look.compact = compact
		look.onlyDue = false
		T.DrawPreview(pv, 1000)
		check(PreviewLine(20452) and Grey(PreviewLine(20452)), how .. ", all shown: the missing one greyed")
		look.onlyDue = true
		T.DrawPreview(pv, 1000)
		check(PreviewLine(20452) and Full(PreviewLine(20452)), how .. ", only missing: the missing one in full")
	end
end
