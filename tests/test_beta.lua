-- The beta note: once per account, the first time the window opens, over
-- the welcome or over the editor; back after Reset all, Everything.
function RUN()
	login()
	local ns = ShConsums
	ns.Commands.Run("")
	local f = ShConsumsConfig
	-- a new install: over the welcome, before any preset
	check(f.welcome:IsShown() and f.beta and f.beta:IsShown(), "over the welcome")
	check(f.beta.title.text:find("Prepared is in beta", 1, true), "its title")
	check(f.beta.text.text:find("only uses consumables from your presets", 1, true) and f.beta.text.text:find("let us know"), "its text")
	-- the activation question comes under it
	f.welcome.sims[1]:Click()
	local p = ns.Presets.Mine()[1]
	check(f.ask:IsShown() and f.beta:GetFrameLevel() > f.ask:GetFrameLevel(), "above the activation question")
	f.ask.scripts.OnKeyDown(f.ask, "ESCAPE")
	-- the window closed without reading it: back at the next opening
	f:Hide(); f:Show()
	check(f.beta:IsShown() and not ns.settings.betaSeen, "closed with the window: still to read")
	-- someone with presets: over the editor, the tips wait for it
	p.unset, p.auto = nil, true
	ns.settings.tipsSeen = nil
	ns.ConfigUI.selected = p.id
	f:Hide(); f:Show()
	check(not f.none:IsShown() and f.beta:IsShown(), "presets already: over the editor")
	check(not (ns.Tips.box and ns.Tips.box:IsShown()) and not ns.settings.tipsSeen, "the tips wait")
	ns.Commands.Run("tips")
	check(not (ns.Tips.box and ns.Tips.box:IsShown()), "/prep tips waits too")
	f.beta.ok:Click()
	check(not f.beta:IsShown() and ShConsumsDB.settings.betaSeen == true, "Got it: closed, saved for the account")
	check(ns.Tips.box and ns.Tips.box:IsShown(), "then the tips")
	ns.Tips.Hide()
	f:Hide(); f:Show()
	check(not f.beta:IsShown(), "not twice")
	-- Reset all: look and position leaves it, everything brings it back
	ns.ConfigUI.ResetAll(false)
	f:Hide(); f:Show()
	check(not f.beta:IsShown(), "look and position: not again")
	ns.ConfigUI.ResetAll(true)
	f:Hide(); f:Show()
	check(f.beta:IsShown(), "everything: shown again")
	-- /prep beta: again, the window open or closed
	f.beta.ok:Click()
	ns.Commands.Run("beta")
	check(f:IsShown() and f.beta:IsShown(), "/prep beta, window open")
	f.beta.ok:Click()
	f:Hide()
	ns.Commands.Run("beta")
	check(f:IsShown() and f.beta:IsShown(), "/prep beta, window closed")
	f.beta.ok:Click()
	check(ns.settings.betaSeen == true, "closed for good again")
end
