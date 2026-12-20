-- The version panel: opened from the title (name and version) or /prep about.
local function Special(name)
	for _, n in ipairs(UISpecialFrames) do if n == name then return true end end
	return false
end

function RUN()
	login()
	local ns = ShConsums
	ns.ConfigUI.Show()
	local f = ShConsumsConfig
	local btn = f.versionBtn
	eq(#f.tabs, 3, "no tab for it")
	check(f.about == nil, "made when first opened")

	eq(btn.points.TOPLEFT[2], f.titleIcon, "from the icon and the name")
	eq(btn.points.BOTTOMRIGHT[2], f.version, "to the version")
	check(f.version:IsShown() and f.version.text == "v" .. ns.VERSION, "the version in the title bar")
	local described
	for _, w in ipairs(WOW.frames) do described = described or w.text == "Consumables checklist & one-button rebuff" end
	check(not described, "no description beside it (the scale slider always cut it)")
	local moved
	f.StartMoving = function() moved = true end
	btn.scripts.OnDragStart(btn)
	check(moved, "the window still drags from its title")

	-- under the mouse: lit, no tooltip
	GameTooltip:Hide()
	btn.scripts.OnEnter(btn)
	check(not GameTooltip:IsShown(), "its click shows it all: no tooltip")
	eq(f.version.color[1], 1, "lit")
	btn.scripts.OnLeave(btn)
	eq(f.version.color[1], 0.5, "grey again")

	btn:Click()
	local a = f.about
	check(a:IsShown() and f.presetsPage:IsShown(), "a panel over the page")
	eq(f.version.color[1], 1, "lit while open")
	eq(a.icon.texture, ns.ICON, "the addon's icon")
	check(a.title.text:find("Prepared", 1, true) and a.title.text:find("v" .. ns.VERSION, 1, true), "name and version")
	eq(a.author.text, "Author: Malström", "author")
	eq(a.desc.text, "Consumables checklist & one-button rebuff", "description")
	check(a.copyHint.text:find("Ctrl+C", 1, true), "how to copy")
	eq(a.feedback.text, "Bugs, ideas: Discord or GitHub issues", "where to report")
	check(type(a:GetHeight()) == "number", "a height of its own")

	-- each contact: its logo, named by its tooltip, and its box
	for _, c in ipairs({ { a.discord, "Discord", "discord", "malstrm" },
		{ a.github, "GitHub", "github", "https://github.com/Malstromsh/Prepared" } }) do
		local box, name, file, value = c[1], c[2], c[3], c[4]
		eq(box:GetText(), value, name .. ": its text")
		eq(box.icon.texture.texture, "Interface\\AddOns\\Prepared\\Media\\" .. file .. ".tga", name .. ": its logo")
		box.icon.scripts.OnEnter(box.icon)
		eq(GameTooltip.text, name, name .. ": the logo's tooltip")
	end

	-- selected on a click, and what is typed is undone
	local box, selected = a.github, 0
	box.HighlightText = function(_, from) if not from then selected = selected + 1 end end
	box.scripts.OnEditFocusGained(box)
	box.scripts.OnMouseUp(box)
	eq(selected, 2, "selected whole")
	box:SetText("typed over")
	box.scripts.OnTextChanged(box)
	eq(box:GetText(), ns.GITHUB, "read-only")

	-- a second click on the version
	btn:Click()
	check(not a:IsShown() and f:IsShown(), "closed, the window stays")
	eq(f.version.color[1], 0.5, "no longer lit")

	-- a click elsewhere; not one in the panel, nor the version's (its own click closes)
	local overPanel, overVersion = true, false
	a.IsMouseOver = function() return overPanel end
	btn.IsMouseOver = function() return overVersion end
	btn:Click()
	check(a.events.GLOBAL_MOUSE_DOWN, "clicks watched while open")
	a.scripts.OnEvent(a, "GLOBAL_MOUSE_DOWN", "LeftButton")
	check(a:IsShown(), "a click in the panel: stays")
	overPanel, overVersion = false, true
	a.scripts.OnEvent(a, "GLOBAL_MOUSE_DOWN", "LeftButton")
	check(a:IsShown(), "on the version: left to its click")
	overVersion = false
	a.scripts.OnEvent(a, "GLOBAL_MOUSE_DOWN", "LeftButton")
	check(not a:IsShown() and not a.events.GLOBAL_MOUSE_DOWN, "elsewhere: closed, clicks no longer watched")

	-- Escape: the panel first, then the window; from a box too
	btn:Click()
	check(Special("PreparedAbout") and not Special("ShConsumsConfig"), "Escape closes the panel")
	a:Hide()
	check(Special("ShConsumsConfig") and not Special("PreparedAbout"), "then the window")
	btn:Click()
	a.discord:SetFocus()
	a.discord.scripts.OnEscapePressed(a.discord)
	check(not a:IsShown() and not a.discord:HasFocus(), "Escape in a box")

	-- closed with the window; /prep about opens both
	btn:Click()
	f:Hide()
	check(not a:IsShown() and Special("ShConsumsConfig"), "closed with the window")
	ns.Commands.Run("about")
	check(f:IsShown() and a:IsShown(), "/prep about")
	ns.Commands.Run("about")
	check(f:IsShown() and a:IsShown(), "again: still open")
end
