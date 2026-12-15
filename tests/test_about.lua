-- The About tab: version, author, links in read-only boxes to copy from.
local INVITE = "https://discord.example/invite"

function RUN()
	login()
	local ns = ShConsums
	local C = ns.ConfigUI

	-- without an invite: no Discord box
	ns.DISCORD = nil
	C.CreateAboutPage(CreateFrame("Frame"))
	check(C.about.discord == nil and C.about.github ~= nil, "no Discord line without its address")

	ns.DISCORD = INVITE
	C.Show()
	local f = ShConsumsConfig
	eq(f.tabs[C.PAGE_ABOUT].text, "About", "the tab after Settings")
	eq(C.PAGE_ABOUT, C.PAGE_SETTINGS + 1, "its place")
	f.tabs[C.PAGE_ABOUT]:Click()
	check(f.aboutPage:IsShown() and not f.settingsPage:IsShown() and not f.presetsPage:IsShown(), "its page alone")
	C.Refresh()
	local o = C.about
	eq(o.title.text, "Prepared v" .. ns.VERSION, "name and version")
	eq(o.author.text, "Author: Malström", "author")
	eq(o.desc.text, "Consumables checklist & one-button rebuff", "description")
	eq(o.feedback.text, "Bugs, ideas: Discord or GitHub issues", "where to report")
	eq(o.discord:GetText(), INVITE, "the Discord link")
	eq(o.github:GetText(), "https://github.com/Malstromsh/Prepared", "the GitHub link")

	-- selected on a click, and what is typed is undone
	local box, selected = o.github, 0
	box.HighlightText = function(_, from) if not from then selected = selected + 1 end end
	box:GetScript("OnEditFocusGained")(box)
	box:GetScript("OnMouseUp")(box)
	eq(selected, 2, "selected whole")
	box:SetText("typed over")
	box:GetScript("OnTextChanged")(box)
	eq(box:GetText(), ns.GITHUB, "read-only")
	eq(selected, 3, "still selected")

	f.tabs[1]:Click()
	check(f.presetsPage:IsShown() and not f.aboutPage:IsShown(), "back to the presets")
end
