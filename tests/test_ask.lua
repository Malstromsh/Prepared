-- The first preset, from the welcome: where it turns on is asked as it is
-- made (raids ticked), rather than left for the Activation dropdown.
function RUN()
	login()
	local ns = ShConsums
	ns.Commands.Run("")
	local f = ShConsumsConfig
	check(f.none:IsShown() and f.welcome.custom:IsShown(), "the welcome: WoWSims and the custom preset")
	check(f.welcome.other.text == "Custom preset", "its heading")
	check(f.welcome.hints.text:find("drag them from your bags"), "how its consumables come in")
	f.beta.ok:Click() -- the beta note first (test_beta.lua)
	-- a custom preset: named, then asked
	f.new:Click()
	local p = ns.Presets.Mine()[1]
	check(p and p.unset and f.ask and f.ask:IsShown(), "asked where it turns on")
	check(f.ask.title.text:find(p.name, 1, true), "about this preset")
	check(f.ask.checks[1]:GetChecked(), "raids ticked")
	check(f.activation:GetText():find("Raid") and f.activation.pulse, "the dropdown shows the answer ticked, pulsing: " .. f.activation:GetText())
	f.ask.checks[2]:Click() -- dungeons
	check(f.ask.checks[2]:GetChecked() and not f.ask.checks[1]:GetChecked(), "one answer")
	check(f.activation:GetText():find("Dungeon") and f.activation.pulse, "it follows: " .. f.activation:GetText())
	f.ask.ok:Click()
	check(not f.ask:IsShown(), "closed")
	check(p.auto and not p.unset and p.cond.instance and p.cond.instance.dungeon and not p.cond.instance.raid, "dungeons, automatic")
	check(not f.activation.pulse, "set: no more pulsing")
	-- not on here: where it shows, over the list, which goes down for it
	local panelY = f.itemsPanel.point[5]
	check(f.hereNote:IsShown() and f.hereNote.text == "The tracker shows in dungeons. To see it now: Prepare.", "the line: " .. tostring(f.hereNote.text))
	check(panelY < ns.ConfigUI.BODY_TOP - 26, "the list below it")
	-- prepared: no line (the tracker shows it); stopped: back
	ns.Presets.SetPreparing(p.id); ns.ConfigUI.Refresh()
	check(not f.hereNote:IsShown() and f.itemsPanel.point[5] == ns.ConfigUI.BODY_TOP - 26, "preparing: no line, the list in its place")
	ns.Presets.SetPreparing(nil); ns.ConfigUI.Refresh()
	check(f.hereNote:IsShown(), "stopped: the line back")
	-- on here (Always): no line
	ns.Presets.Force(p.id); ns.ConfigUI.Refresh()
	check(not f.hereNote:IsShown(), "active here: no line")
	ns.Presets.Force(nil); ns.ConfigUI.Refresh()
	check(f.hereNote:IsShown(), "not active again: the line")
	-- then two tips: Auto / Never / Always (not here: the tracker hidden), then Prepare
	local tips = ns.Tips.box
	check(tips and tips:IsShown() and ns.Tips.current.target == f.mode, "a tip on Auto / Never / Always")
	check(tips.text.text:find("does not turn on here") and tips.text.text:find("click .-%[Always%]") and tips.text.text:find("Dungeon"), "where it turns on, and not here: " .. tips.text.text)
	check(tips.text.text:find("Never.-: never turns on by itself") and tips.text.text:find("Always.-: on everywhere"), "each button, then what it does")
	check(tips.glow:IsShown() and tips.veil:IsShown(), "the buttons lit, the rest darkened")
	eq(tips.next.text, "Next", "Next")
	tips.next:Click()
	check(ns.Tips.current.target == f.shopOpen and tips.text.text:find("Prepare"), "then Prepare")
	eq(tips.next.text, "Got it", "the last one")
	tips.next:Click()
	check(not tips:IsShown() and not tips.glow:IsShown() and not tips.veil:IsShown() and ns.settings.tipsSeen, "closed")
	-- the answers are copies: changing one preset's leaves the next answer alone
	p.cond.instance.party = true
	ns.Presets.Delete(p.id); ns.ConfigUI.selected = nil; ns.ConfigUI.Refresh()
	-- the first from WoWSims: asked too; Escape leaves it for the dropdown
	f.welcome.sims[1]:Click()
	local q = ns.Presets.Mine()[1]
	check(f.ask:IsShown() and f.ask.checks[1]:GetChecked(), "WoWSims: asked, raids ticked")
	f.ask.scripts.OnKeyDown(f.ask, "ESCAPE")
	check(not f.ask:IsShown() and q.unset and not q.auto, "Escape: still to choose")
	ns.ConfigUI.Refresh()
	check(f.activation:GetText():find("choose where"), "the dropdown asks again")
	-- a second one: not asked
	ns.ConfigUI.StartFromWowSims(ns.Presets.WowSimsForClass()[1])
	check(not f.ask:IsShown(), "a second preset: not asked")
	-- OK on the first answer: raids
	ns.ConfigUI.AskActivation(q)
	f.ask.ok:Click()
	check(q.auto and q.cond.instance.raid and not q.cond.instance.dungeon, "raids")
	ns.ConfigUI.selected = q.id; ns.ConfigUI.Refresh()
	eq(f.hereNote.text, "The tracker shows in raids. To see it now: Prepare.", "raids: its line")
	check(f.hereNote:IsShown(), "shown")
	-- another preset shown: not its line
	local other
	for _, o in ipairs(ns.Presets.Mine()) do if o.id ~= q.id then other = o end end
	ns.ConfigUI.selected = other.id; ns.ConfigUI.Refresh()
	check(not f.hereNote:IsShown(), "another preset: no line")
	ns.ConfigUI.selected = q.id; ns.ConfigUI.Refresh()
	-- the window closed: gone
	f:Hide(); f:Show(); ns.ConfigUI.Refresh()
	check(not f.hereNote:IsShown() and ns.ConfigUI.hereNote == nil, "closed: the line gone")
	-- Everywhere: on here, no line
	ns.ConfigUI.AskActivation(q)
	f.ask.checks[4]:Click(); f.ask.ok:Click()
	ns.ConfigUI.selected = q.id; ns.ConfigUI.Refresh()
	check(not f.hereNote:IsShown(), "Everywhere: no line")
	ns.ConfigUI.AskActivation(q)
	f.ask.ok:Click()
	-- someone with presets from before the tips: shown once, as the editor opens
	ns.settings.tipsSeen = nil
	ns.Tips.Hide()
	ns.ConfigUI.selected = q.id -- set (a preset still to set gets the dropdown's pulse instead)
	f:Hide(); f:Show()
	check(ns.Tips.box:IsShown(), "shown to those with presets already")
	f:Hide(); f:Show()
	check(ns.Tips.box:IsShown() and not ns.settings.tipsSeen, "closed with the window: still to read")
	ns.Tips.box.next:Click(); ns.Tips.box.next:Click()
	check(ns.settings.tipsSeen, "Got it: seen")
	f:Hide(); f:Show()
	check(not ns.Tips.box:IsShown(), "not twice")
	-- /prep tips: again, on the preset shown
	ns.Tips.Hide()
	ns.Commands.Run("tips")
	check(ns.Tips.box:IsShown(), "/prep tips shows them again")
end
