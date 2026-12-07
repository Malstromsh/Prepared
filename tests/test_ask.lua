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
end
