-- WoWSims import and the preparation checklist.
local TITANS, MONGOOSE, DENSE_WEIGHT = 13510, 13452, 12643

function SETUP()
	WOW.state.bags[TITANS] = 2
	WOW.state.bags[MONGOOSE] = 1
	WOW.state.bank[MONGOOSE] = 2
end

function RUN()
	login()
	local ns = ShConsums
	local sims = ns.Presets.WowSimsForClass()
	local bear
	for _, s in ipairs(sims) do if s.spec == "Feral bear" then bear = s end end
	check(bear ~= nil, "WoWSims feral bear setup for a druid")
	for _, s in ipairs(sims) do check(s.cls == 11, "only druid setups") end

	-- import through the editor menu
	ns.ConfigUI.Show()
	local f = ShConsumsConfig
	f.new:Click()
	local p = ns.Presets.Mine()[1]
	f.wowsims:Click()
	WOW.MenuClick("Feral bear - Default")
	eq(#p.items, #bear.items, "every WoWSims item imported")
	local byId = {}
	for _, e in ipairs(p.items) do byId[e.id] = e end
	eq(byId[TITANS].want, 2, "flask: carry 2 by default")
	eq(byId[MONGOOSE].want, 4, "elixir: carry 4 by default")
	eq(byId[DENSE_WEIGHT].slot, "mh", "weightstone on the main hand")
	eq(ns.Presets.ImportWowSims(p, bear), 0, "a second import adds nothing")
	check(chatContains("added from WoWSims"), "import reported")

	-- checklist
	local rows = ns.Prep.Rows(p)
	local titans, mongoose
	for _, r in ipairs(rows) do
		if r.id == TITANS then titans = r end
		if r.id == MONGOOSE then mongoose = r end
	end
	check(titans.need == 0, "flasks ready")
	check(mongoose.need == 3 and mongoose.toGet == 3, "bank not counted yet: 3 to get")
	WOW.bankOpen = true
	WOW.Fire("BANKFRAME_OPENED")
	WOW.bankOpen = false
	WOW.Fire("BANKFRAME_CLOSED")

	ns.Commands.Run("prep")
	local prep = ShConsumsPrep
	check(prep:IsShown(), "/shc prep opens the checklist")
	eq(prep.target.text, p.name, "prepares the selected preset")
	check(prep.progress.text:find("1 / " .. #rows), "progress: " .. tostring(prep.progress.text))
	local row
	for _, r in ipairs(ns.Prep.rows) do if r.data and r.data.id == MONGOOSE then row = r end end
	check(row and row.status.text:find("2 bank") and row.status.text:find("1 get"), "2 from bank, 1 to get")

	-- the bags follow: taking the elixirs out of the bank
	WOW.state.bags[MONGOOSE] = 3
	WOW.state.bank[MONGOOSE] = 0
	ns.char.bank[MONGOOSE] = nil
	WOW.Fire("BAG_UPDATE_DELAYED"); WOW.Advance(1)
	check(row.status.text:find("1 get") and not row.status.text:find("bank"), "after the bank: 1 to get")

	-- hide ready lines
	prep.hideDone:SetChecked(true); prep.hideDone:Click()
	local shown = 0
	for _, r in ipairs(ns.Prep.rows) do if r:IsShown() then shown = shown + 1 end end
	eq(shown, #rows - 1, "ready flask hidden")

	-- combined target
	local q = ns.Presets.New("BG")
	ns.Presets.AddItem(q, MONGOOSE).want = 10
	ns.Prep.SetTarget(0)
	eq(prep.target.text, "All my presets", "combined target")
	local combined = ns.Presets.Combined()
	for _, e in ipairs(combined.items) do
		if e.id == MONGOOSE then eq(e.want, 10, "combined keeps the largest count") end
	end

	-- tracker footer opens the checklist for the active preset
	prep:Hide()
	ns.Presets.Force(p.id)
	CharacterFrame:Show()
	ns.TrackerUI.Refresh()
	ShConsumsTracker.footer:Click()
	check(prep:IsShown() and prep.target.text == p.name, "footer opens the checklist")
end
