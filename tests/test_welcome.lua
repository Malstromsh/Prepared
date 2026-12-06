-- The welcome window: a new install, after a few seconds; /prep welcome too.
function RUN()
	login()
	local ns = ShConsums
	ns.Commands.Run("welcome")
	local f = PreparedWelcome
	check(f and f:IsShown(), "the welcome window")
	eq(#f.steps, 4, "four steps")
	check(f.steps[1].text.text:find("preset"), "first step: the presets")
	check(f:GetHeight() > 150, "tall enough for its steps: " .. tostring(f:GetHeight()))
	f.later.scripts.OnClick(f.later)
	check(not f:IsShown(), "Later closes it")
	ns.Commands.Welcome()
	f.open.scripts.OnClick(f.open)
	check(not f:IsShown() and ShConsumsConfig and ShConsumsConfig:IsShown(), "Open Prepared: the editor")
	local esc = false
	for _, name in ipairs(UISpecialFrames) do if name == "PreparedWelcome" then esc = true end end
	check(esc, "Escape closes it")
end
