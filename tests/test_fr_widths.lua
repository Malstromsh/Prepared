-- A French client: the Settings' boxes and row names, and the editor's pills,
-- fit their place once measured (GetStringWidth, a character 6 wide here:
-- the default font at its small size; the mock counts characters).
local MONGOOSE = 13452

function SETUP()
	GetLocale = function() return "frFR" end
	WOW.items[MONGOOSE] = { name = "Élixir de la mangouste" }
	WOW.state.bags[MONGOOSE] = 2
end

local CHAR = 6
local function Width(fs)
	local text = (fs.text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("[\128-\191]", "")
	return #text * CHAR
end

function RUN()
	login()
	local ns = ShConsums
	WOW.charWidth = CHAR

	ns.ConfigUI.OpenSettings()
	local o = ns.ConfigUI.options
	check(o and o.minimap, "the Settings page built")
	eq(o.minimap.label.text, "Afficher le bouton de la minicarte", "a box in French")

	eq(o.onlyDue.label.text, "N'afficher que les buffs manquants", "its explanation in its tooltip")
	eq(o.compact.label.text, "Disposition compacte", "this one's too")

	-- every box: its text inside its section
	local boxes = { "minimap", "showAll", "lower", "trackerShown", "hideNoPreset", "lock", "clickThrough", "hideInCombat", "onlyDue",
		"showTitle", "shopCapital", "compact", "compactSweep", "compactStock", "rebuffConfirm", "flaskAfter", "rebuffLock", "header", "preview" }
	for _, k in ipairs(boxes) do
		local cb = o[k]
		local panel = cb.points.TOPLEFT[2]
		local room = panel:GetWidth() - cb.points.TOPLEFT[4] - 26
		check(Width(cb.label) <= room, k .. " fits: " .. cb.label.text .. " (" .. Width(cb.label) .. " of " .. room .. ")")
	end
	-- the box beside the Reset position button stops before it
	local gap = o.rebuffResetPos.points.LEFT[4] - 26 - 4
	check(Width(o.rebuffLock.label) + 20 <= gap, "Verrouiller la position before its button (" .. Width(o.rebuffLock.label) .. " of " .. gap .. ")")
	check(26 + Width(o.compact.label) + 4 <= o.compactLock.points.LEFT[4], "Disposition compacte before the lock beside it")
	check(190 + 46 + Width(o.compactLock.label) <= o.trackerPanel:GetWidth(), "the lock inside the panel")
	-- a row's name before its control
	for _, k in ipairs({ "bankAlt", "bankPlace", "mailPlace", "roles", "placement", "side", "grow", "warn", "prepLines", "lightKey", "scale", "width",
		"bg", "prepBg", "border", "showNext", "bindKey", "rebuffPlace", "anchor", "size", "craftPlace", "craftScale", "transferLines", "transferScale" }) do
		local c, label = o[k], o[k] and o[k].rowLabel
		if c and label then
			check(12 + Width(label) + 4 <= c.points.TOPLEFT[4], k .. ": " .. label.text .. " before its control")
		end
	end
	-- what shows the next consumable: each choice whole in its list
	for _, text in ipairs({ "Bouton", "Surlignage du tracker", "Les deux" }) do
		o.showNext:SetText(text)
		check(Width(o.showNext.label) <= o.showNext:GetWidth() - 30, text .. " fits")
	end
	-- why the next one waits, on an icon of the usual size
	for _, why in ipairs({ "moving", "chili" }) do
		check(Width({ text = ns.Rebuff.StateWord(nil, why, true) }) + 1 <= ns.LOOK_DEFAULTS.compactSize, why .. ": fits the icon")
	end
	-- the two that center it
	check(12 + Width(o.centerH.rowLabel) + 4 <= o.centerH.points.TOPLEFT[4], "Centrer à l'écran before its buttons")
	check(o.centerH.points.TOPLEFT[4] + o.centerH:GetWidth() + 8 + o.centerV:GetWidth() <= o.trackerPanel:GetWidth(), "both inside the panel")
	-- the grid's direction: each choice whole in its list, the list in the panel
	local dir = o.compactDir
	eq(#ns.ConfigUI.LOOK_CHOICES.compactDir, 10, "ten directions")
	for _, c in ipairs(ns.ConfigUI.LOOK_CHOICES.compactDir) do
		dir:SetText(c[2])
		check(Width(dir.label) <= dir:GetWidth() - 30, c[2] .. ": " .. Width(dir.label) .. " of " .. dir:GetWidth() - 30)
	end
	check(dir.points.TOPLEFT[4] + dir:GetWidth() <= o.trackerPanel:GetWidth(), "inside the panel")
	ns.Look().compactDir = "downright"; ns.ConfigUI.RefreshSettings()
	eq(o.compactPerLine.rowLabel.text, "Icônes par colonne", "by column")
	check(12 + Width(o.compactPerLine.rowLabel) + 4 <= o.compactPerLine.points.TOPLEFT[4], "before its slider")
	ns.Look().compactDir = "rightdown"; ns.ConfigUI.RefreshSettings()
	eq(o.grow.rowLabel.text, "Sens d'agrandissement", "a renamed row")
	eq(o.scale.rowLabel.text, "Échelle", "the tracker's scale")

	-- the editor's pills: as wide as "Manuel" and "Light", the name before them
	local p = ns.Presets.New("Raid")
	ns.Presets.AddItem(p, MONGOOSE)
	ns.ConfigUI.SelectPage(1); ns.ConfigUI.selected = p.id; ns.ConfigUI.Refresh()
	local line
	for _, row in ipairs(ns.ConfigUI.itemRows) do if row:IsShown() and row.id == MONGOOSE then line = row end end
	check(line, "the line")
	local light, hand = line.lightPill, line.manualPill
	eq(hand.text.text, "Manuel", "the Manual pill in French")
	eq(light.text.text, "Light", "the Light pill kept")
	eq(hand:GetWidth(), 6 * CHAR + 1 + 12, "Manuel: as wide as its text")
	ns.ConfigUI.ItemRowUnderMouse = function() return line end
	ns.ConfigUI.HighlightRows()
	eq(line.name.points.RIGHT[4], -120 - light:GetWidth() - 4 - hand:GetWidth() - 6, "the name stops before both")

	-- the Bank / Mail window: as wide as its longest name and counts ask, its buttons
	-- and its empty text inside it
	local U = ns.TransferUI
	p.name = "Raid"; ns.Presets.Force(p.id)
	p.items[1].want = 1
	for _, event in ipairs({ "BANKFRAME_OPENED", "MAIL_SHOW" }) do
		WOW.bankOpen = event == "BANKFRAME_OPENED"
		WOW.Fire(event); WOW.Advance(1); U.Open(); WOW.Advance(0.1)
		local w = U.frame
		-- the purse as drawn, not its texture code's length
		w.prepare.GetStringWidth = function(self) return Width({ text = (self.text or ""):gsub("|T.-|t ?", "") }) + 14 end
		U.Update()
		check(w.prepare:IsShown() and w.prepare:GetWidth() <= w:GetWidth() - 20, "Prepare inside it")
		check(w:IsShown(), event)
		check(28 + Width(w.name) <= w:GetWidth() + w.name.points.RIGHT[4], w.name.text .. " before the three buttons")
		local room = w:GetWidth() - 20
		local row = w.rows[1]
		check(row:IsShown() and 18 + Width(row.name) + 8 + Width(row.count) + 8 + Width(row.move) <= room, "a line: " .. row.name.text)
		local used = -6
		for _, b in ipairs({ w.extra, w.all }) do
			check(b:IsShown() and Width(b) + 20 <= b:GetWidth(), b.text .. ": its text inside")
			used = used + 6 + b:GetWidth()
		end
		check(used <= room, w.extra.text .. " + " .. w.all.text .. ": " .. used .. " of " .. room)
		check(w:GetWidth() < 340, "narrower than before: " .. w:GetWidth())
		eq(w.empty.text, "Rien à faire ici", "the empty text")
		-- a surplus in the mail: whole when the lines are as wide, else short
		local plan, fill = ns.Transfer.PlanMail, ns.MailPrep.Plan
		ns.Transfer.PlanMail = function() return { { id = MONGOOSE, n = 20 } }, 0, { { id = MONGOOSE, n = 17 } }, 17 end
		if event == "MAIL_SHOW" then
			for _, case in ipairs({ { true, "Prendre ce qui manque (17 en trop)" }, { false, "Prendre (17 en trop)" } }) do
				if not case[1] then ns.MailPrep.Plan = function() return {}, nil, 0 end end -- without the two others
				local lines = U.Lines
				if not case[1] then U.Lines = function() return {}, { complete = 0, away = 0, cod = 0 } end end
				U.Update(); U.Lines = lines
				eq(w.take.text, case[2], "its text, the window " .. w:GetWidth() .. " wide")
				check(Width(w.take) + 20 <= w.take:GetWidth() and w.take:GetWidth() <= w:GetWidth() - 20, "inside")
			end
		end
		ns.Transfer.PlanMail, ns.MailPrep.Plan = plan, fill; U.Update()
		-- the summary of the mails: its two buttons side by side, inside it
		if event == "MAIL_SHOW" then
			w.all:Click()
			local s = PreparedSend
			s.to:SetText("Inconnu"); ns.SendUI.Draw()
			check(s:IsShown() and s.send.text == "Envoyer quand même", "the summary, a stranger")
			check(s.send:GetWidth() + 6 + s.attach:GetWidth() <= s:GetWidth() - 20, "its buttons inside: " .. s.send:GetWidth() .. " + " .. s.attach:GetWidth() .. " of " .. s:GetWidth())
			s.close:Click()
		end
		check(Width(w.empty) <= room, "inside it")
		WOW.bankOpen = false; WOW.Fire("BANKFRAME_CLOSED"); WOW.Fire("MAIL_CLOSED"); WOW.Advance(0.1)
	end
end
