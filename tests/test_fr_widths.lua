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

	eq(o.onlyDue.label.text, "N'afficher que les rebuffs à faire", "its explanation in its tooltip")
	eq(o.compact.label.text, "Disposition compacte", "this one's too")

	-- every box: its text inside its section
	local boxes = { "minimap", "showAll", "lower", "trackerShown", "hideNoPreset", "lock", "hideInCombat", "onlyDue",
		"showTitle", "shopCapital", "compact", "rebuff", "rebuffConfirm", "flaskAfter", "rebuffLock", "header", "preview" }
	for _, k in ipairs(boxes) do
		local cb = o[k]
		local panel = cb.points.TOPLEFT[2]
		local room = panel:GetWidth() - cb.points.TOPLEFT[4] - 26
		check(Width(cb.label) <= room, k .. " fits: " .. cb.label.text .. " (" .. Width(cb.label) .. " of " .. room .. ")")
	end
	-- the box beside the Reset position button stops before it
	local gap = o.rebuffResetPos.points.LEFT[4] - 26 - 4
	check(Width(o.rebuffLock.label) <= gap, "Verrouiller la position before its button (" .. Width(o.rebuffLock.label) .. " of " .. gap .. ")")
	-- a row's name before its control
	for _, k in ipairs({ "bankAlt", "roles", "placement", "side", "grow", "warn", "prepLines", "lightKey", "scale", "width",
		"bg", "prepBg", "border", "bindKey", "rebuffPlace", "anchor", "size", "craftPlace", "craftScale" }) do
		local c, label = o[k], o[k] and o[k].rowLabel
		if c and label then
			check(12 + Width(label) + 4 <= c.points.TOPLEFT[4], k .. ": " .. label.text .. " before its control")
		end
	end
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

	-- the tracker's bank and mail buttons: on their row at the default width,
	-- which they do not widen; short when the whole text does not fit
	local t, TUI = ShConsumsTracker, ns.TransferUI
	ns.settings.placement = "float"; ns.TrackerUI.Place()
	t.prepBtn.GetWidth = function() return 130 end
	ns.Presets.SetPreparing(p.id)
	local plan, actions = ns.Transfer.PlanMail, TUI.Actions
	local function Row(extra, ...)
		local keys = { ... }
		TUI.Actions = function() return keys end
		ns.Transfer.PlanMail = function() return {}, 0, {}, extra end
		ns.TrackerUI.Refresh()
		local w, texts = -6, {}
		for i in ipairs(keys) do
			local b = t.moveBtns[i]
			check(b:IsShown() and Width(b) + 20 <= b:GetWidth(), "shown, its text inside: " .. b.text)
			w, texts[i] = w + 6 + b:GetWidth(), b.text
		end
		check(w <= t.width - 20, table.concat(texts, " + ") .. " on one row: " .. w .. " of " .. (t.width - 20))
		return table.concat(texts, " + ")
	end
	TUI.Actions = function() return {} end; ns.TrackerUI.Refresh()
	local alone = t.width
	eq(Row(0, "takeMail"), "Prendre au courrier", "the whole text when it fits")
	eq(Row(17, "takeMail"), "Prendre au courrier (+17 en trop)", "a surplus: whole, the lines are wide enough")
	eq(Row(0, "takeBank"), "Prendre à la banque", "the bank's")
	eq(t.width, alone, "the tracker not widened by them")
	ns.Look().width = 150; ns.TrackerUI.ApplyLook()
	eq(Row(17, "takeMail"), "Courrier (+17)", "a narrow tracker: short")
	eq(Row(0, "store", "storeBound"), "Déposer + Liés", "Store soulbound too")
	ns.Look().width = 214; ns.TrackerUI.ApplyLook()
	eq(Row(0, "storeExtra"), "Déposer le surplus", "the surplus to the bank")
	eq(Row(0, "takeBank", "storeExtra"), "Prendre + Surplus", "both: short")
	eq(Row(17, "takeMail", "fillExtra"), "Courrier (+17) + Surplus", "at the mailbox: short")
	eq(Row(0, "store", "storeBound"), "Déposer + Déposer les objets liés", "putting away: whole")
	eq(t.width, alone, "still not widened")
	ns.Transfer.PlanMail, TUI.Actions = plan, actions

	-- the editor's footer: its one button stops putting away, the texts before it
	ns.Presets.SetPreparing(nil); ns.Presets.SetPuttingAway(p.id)
	ns.ConfigUI.Refresh()
	local e = ShConsumsConfig
	-- the purse as drawn, 14 wide, not its texture code's length
	local purse = "|TInterface\\GossipFrame\\VendorGossipIcon:14:14:0:0|t "
	local function ButtonWidth(text) return math.max(132, #(text:gsub("[\128-\191]", "")) * CHAR + 18 + 20) end
	eq(e.shopOpen.text, purse .. "Arrêter le rangement", "its text")
	check(ButtonWidth("Arrêter le rangement") <= ButtonWidth("Arrêter la préparation"), "no wider than Stop preparing")
	e.shopOpen.GetWidth = function() return ButtonWidth("Arrêter le rangement") end
	e.footer.GetWidth = function() return 520 end
	e.cost.text.GetStringWidth, e.bags.text.GetStringWidth = function() return 200 end, function() return 70 end
	ns.ConfigUI.FitFooter(e)
	local used = 10 + 200 + e.bags.points.LEFT[4] + 70 + 10 + ButtonWidth("Arrêter le rangement") + 24
	check(used <= 520, "the costs and the bags before it: " .. used)
end
