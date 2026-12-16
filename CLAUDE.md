# Prepared

WoW Forever addon (interface 16001, a Classic Era game on a modern client):
consumable presets per activity, a tracker of their buffs, a one-button
rebuff, stock across characters (bags, bank, mail), Craft or buy with
Auctionator. Internal name and SavedVariables: `ShConsums` / `ShConsumsDB`.

This folder is reached by the game through a junction
(`...\_forever_\Interface\AddOns\Prepared` -> `D:\dev\Prepared`): files here
are the live client's. Deleting a file here deletes it in game too.

## Commands

- Tests (offline, Lua 5.1 through lupa, mocked WoW API): `python tests/run.py`
  (one file: `python tests/run.py bags`). All 40+ files must PASS.
- Strict globals: `python tools/strict.py`. 71 names at 0.6.0-beta.8,
  nearly all WoW APIs absent from the mock, plus Auctionator, EllesmereUI,
  Syndicator, ShConsumsDB. A NEW name after a change is a bug (typo, a local
  used before its definition).
- Generated data, never edit by hand: `Data.lua` (`tools/gen_data.py` from
  WoWSims' db.json), `Recipes.lua` (`tools/gen_recipes.py`),
  `WowSimsPresets.lua` (`tools/gen_presets.py`).

Run both checks after every change, and add or adjust a test in `tests/` for
each behaviour changed (a test file defines `SETUP()` (optional) and `RUN()`,
with `check`, `eq`, `login()`, `WOW.*` from `tests/wow_mock.lua`).

## Rules

- Code, comments and commit messages in English. Player-facing text goes
  through `L["..."]`, with its French in `Locales.lua`.
- French wording: impersonal when possible, else "vous", never "tu".
- No em dash anywhere: code, comments, locales, docs, commits.
- Performance first: nothing new runs in combat or raid. Secure buttons and
  their attributes change only out of combat; no per-frame work outside a
  drag or an animation.
- Mail: the addon may fill a mail, it never sends one. The player clicks Send.
- Anonymity: no real name anywhere. Public identity: Malström. Keep the git
  author configured in the repository.
- When the user asks a question, answer it; do not implement until asked.
- Never push, tag or publish without an explicit go. `.github/workflows` is
  edited by the user only.

## Pitfalls seen before

- A `local function` used above its definition is nil at runtime: move it or
  go through a module field (`ns.X.Fn`).
- A frame with only one anchor and no width has no rect: WoW draws none of
  its text. Set its width (e.g. from the text's string width).
- Text widths differ by font and scale: the user plays with Arial Narrow,
  most players with the default font, and the game rasterizes fonts at each
  UI scale. Measure (`GetStringWidth`) and fit; never assume a width.
- The mock's `GetStringWidth` counts characters, textures included; tests
  that depend on a width override it.
- Tooltip contents are tested by replacing `GameTooltip.AddLine` /
  `AddDoubleLine` in the test.
- Food: any meal eaten removes Dragonbreath Chili (after the meal only); a
  drink (Sage's Tea, kind "food" too: `Tracker.IsDrink`) does not remove it,
  but using the chili cancels a drink in progress;
  Gift of Arthas and the Jujus stand the character up (before the meal).
  Be very careful with anything that eats.

## Files (load order in Prepared.toc)

Core (settings, defaults, version), Locales, Data / Recipes / WowSimsPresets
(generated), Share / Link (import, export), Catalog (items, kinds, groups,
alternatives), Context (where the player is), Presets (presets, activation,
conflicts), Stock (counts, bag room), Auction (prices, costs), Tracker (buff
states), RaidBuffs, Stacking, Widgets (W.* helpers), Tips (help bubbles),
Skin (EllesmereUI), TrackerUI, Rebuff (the button, its order), RowClicks,
ConfigUI (the /prep window, large), OrderUI (its Order drawer), CraftUI (Craft
or buy), ImportUI,
Commands (/prep).

## Release

Bump `ns.VERSION` in Core.lua and `## Version` in Prepared.toc; rewrite
`docs/changelog-curseforge.md` starting with `## <version>: <title>` (the
CurseForge upload uses it). GitHub release notes: a 5 to 6 line summary, then
`---`, then the details (Discord posts only what is above `---`). Tag
(annotated, `v<version>`) only when the user says the version is ready.
