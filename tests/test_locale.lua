-- A French client: the translated texts show, and every screen still draws.
local MONGOOSE = 13452

function SETUP()
	GetLocale = function() return "frFR" end
	WOW.items[MONGOOSE] = { name = "Élixir de la mangouste" }
	WOW.state.bags[MONGOOSE] = 2
end

local function Texts(frame, out, depth)
	out = out or {}
	depth = depth or 0
	if depth > 12 or type(frame) ~= "table" then return out end
	for k, v in pairs(frame) do
		if type(v) == "table" and k ~= "parent" and k ~= "__index" then
			if type(v.text) == "string" then out[#out + 1] = v.text end
			if depth < 6 then Texts(v, out, depth + 1) end
		end
	end
	return out
end

function RUN()
	login()
	local ns = ShConsums
	local L = ns.L
	eq(L["Presets"], "Presets", "a key without its own text")
	eq(L["Raid buffs"], "Buffs de raid", "a translated text")
	eq(L["%s must be in the bags to use the Jujus."], "%s : requis dans les sacs pour utiliser les Jujus.", "the Jujus' warning")
	eq(L["Seated: used while eating and drinking"], "Assis : utilisé en mangeant et en buvant", "a step of the Order drawer")
	eq(L["not in Locales"], "not in Locales", "a missing text shows the key")
	eq(ns.StatText("Attack power +6, Spirit +3"), "Puissance d'attaque +6, Esprit +3", "stat names translated")
	eq(ns.StatText("Spell power +105 (vs some types)"), "Puissance des sorts +105 (vs some types)", "the rest of a part kept")

	-- every screen draws without a Lua error
	local ok, err = pcall(function()
		ns.Commands.Run("demo")
		ns.Commands.Run("")
		local f = ShConsumsConfig
		check(f.beta.title.text == "Prepared est en bêta" and f.beta.text.text:find("Il suffit de désactiver le consommable", 1, true), "the beta note in French")
		eq(f.beta.ok.text, "Compris", "its button")
		f.beta.ok:Click()
		f.welcome.sims[1]:Click()
		local p = ns.Presets.Mine()[1]
		p.items[#p.items + 1] = { id = MONGOOSE, want = 4 }
		ns.Presets.Changed()
		ns.ConfigUI.Refresh()
		for i = 1, #f.tabs do f.tabs[i]:Click() end
		f.tabs[1]:Click()
		ns.Presets.SetPreparing(p.id)
		ns.TrackerUI.Refresh()
		ns.Commands.Run("status")
		ns.Commands.Run("check")
		ns.Commands.Run("list")
		ns.Commands.Run("button"); ns.Commands.Run("button")
		ns.Presets.SetPreparing(nil)
		ns.Commands.Run("demo off")
	end)
	check(ok, "screens draw: " .. tostring(err))
	check(not chatContains("error in"), "no error caught by SafeCall")
	check(chatContains("aucun preset") or chatContains("preset :"), "the chat speaks French")
	local all = table.concat(Texts(ShConsumsConfig), "\n")
	check(all:find("Buffs de raid", 1, true) ~= nil, "the tabs in French")
end

-- the French review (2026-12-05): class names, the right button, the widths
local base = RUN
function RUN()
	base()
	local ns = ShConsums
	LOCALIZED_CLASS_NAMES_MALE = LOCALIZED_CLASS_NAMES_MALE or {}
	local saved = LOCALIZED_CLASS_NAMES_MALE.DRUID
	LOCALIZED_CLASS_NAMES_MALE.DRUID = "Druide"
	local unitClass = UnitClass
	UnitClass = function() return "Druidesse", "DRUID" end
	eq(ns.ClassName(), "Druide", "a class as a group: the masculine form")
	UnitClass, LOCALIZED_CLASS_NAMES_MALE.DRUID = unitClass, saved
	local b = ShConsums.Widgets.Button(UIParent, "Ajouter un consommable", 60, 22)
	check(b:GetWidth() >= #"Ajouter un consommable" * 6, "a button fits its text")
	b:SetText("OK")
	eq(b:GetWidth(), 60, "and keeps its own width for a short one")
end
