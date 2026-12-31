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
- Strict globals: `python tools/strict.py`. 80 names after
  0.6.0-beta.14, nearly all WoW APIs absent from the mock, plus Auctionator, EllesmereUI,
  Syndicator, ShConsumsDB. A NEW name after a change is a bug (typo, a local
  used before its definition).
- Generated data, never edit by hand: `Data.lua` (`tools/gen_data.py` from
  WoWSims' db.json, the required levels from `tools/levels_wowhead.json`, read
  by `tools/fetch_levels.py`), `Recipes.lua` (`tools/gen_recipes.py`),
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
- Mail: the addon sends only the mails of the summary the player has just confirmed
  (SendUI: to whom, what, how many), checked against it before each one goes. A
  recipient neither of the account nor a favorite is told first. Never on its own.
- Anonymity: no real name anywhere. Public identity: Malström. Keep the git
  author configured in the repository.
- The tracker is the raid checklist. A feature tied to a window of the game has
  its own Prepared window beside it, as Craft or buy at the auction house and
  Bank / Mail at the bank and the mailbox: no bank or mail action in the tracker
  nor in the editor's footer, which takes nothing more.
- Tooltips. Place: against the window of their element, outside it, level with it,
  growing upwards rather than under the window. On the right; in
  the editor the side nearest to the element, but always the left for its Order
  drawer (a row of icons keeps one side). The other when there is no room or another Prepared
  window in the way; never past that one: near the mouse first. `W.TipOpen(owner)`,
  the lines, `W.TipShow()`, never `GameTooltip:SetOwner`. (A menu's are placed by the
  game, the minimap button's by LibDBIcon.)
  Use: none that repeats what is shown or what a click makes obvious. Kept: why a
  button is greyed, what cannot be undone (a mail, a deposit, a purchase), what is
  hidden elsewhere, what a setting does, a gesture nothing shows (wheel, drag), and
  one line to name an icon without text, but a cog (known to all, its menu starts
  with Settings).
  Length: about 10 lines added by Prepared at most (the game's own lines of an item
  are not counted), one per consumable with its counts added up (`W.SumItems`), then
  "and N more (Shift: all)" (`W.TipList`): Shift held shows the whole list.
  A consumable's line of the tracker, not preparing: short, without the game's lines of the
  item; Shift held shows the full one (`TrackerUI.RowTooltip`).
- When the user asks a question, answer it; do not implement until asked.
- Never push, tag or publish without an explicit go. `.github/workflows` is
  edited by the user only.

## Wording

Every new label follows this glossary (from `docs/wording-audit.md`, the
reference addons' locales and the game's GlobalStrings).

- Boxes: "Show X" / "Hide X" without an article ("Show minimap button"),
  sentence case, short; the explanation goes in the tooltip or the
  section's help, not in parentheses. French: infinitive with the article
  ("Afficher le bouton de la minicarte"), "Masquer" (not "Cacher").
- A sub-option (a box indented under another) reads alone: it never completes
  its parent's sentence ("Show when solo", not "Also solo").
- Menus and buttons: no article ("Move to top"). Click hints: "Click: X",
  one line per click.
- A cog's menu, in this order (`W.SettingsEntry`, `W.DockRadios`, `W.LockEntry`, `W.HideEntry`): Settings (with its cog, in every menu),
  Placement and its lock (the tracker's: its lock alone, it is always floating),
  the content, Appearance, Scale or Size, Hide on this character. The words and values of the Settings tab; a greyed entry says why
  (`W.GreyEntry`).
- Numbered choices (lines, scale, size) in a menu: one entry, its label on the
  left, its value in grey on the right (one column for the menu), never touching; its
  choices in a submenu (`W.ValueEntry`), without the context the entry gives
  ("Below", not "Below the tracker"), the value in the same words. A section title
  over a single entry is a divider. A cog's submenus open toward the middle of
  the screen, as the minimap button's (`inward` of `W.OpenMenu`); the menu of the
  tracker and of the rebuff button opens beside what it changes, never over it
  (`beside` of `W.OpenMenu`): on the right when it and its submenus fit, else on
  the left, its submenus to the left.
- Chat help: one line per command, "/prep x: does y" (DBM's form).

| Notion | EN | FR |
|--------|----|----|
| the buff list on screen | tracker | tracker |
| the one button | rebuff button | bouton de rebuff |
| a buff to put back (the button, the threshold) | rebuff, to rebuff (never "due") | rebuff, à rebuff |
| the same in a setting's label | missing buffs | buffs manquants |
| the orange limit | rebuff threshold | seuil de rebuff |
| what the rebuff key uses next; how it shows (by character: the only way to hide the button; Settings only, needs a key) | next ("Show next consumable": Button / Key only (tracker outline) / Both) | prochain ("Afficher le prochain consommable" : Bouton / Touche seule (contour du tracker) / Les deux) |
| its mark on the tracker's line or icon; while it waits | outline, pale outline | contour, contour pâle |
| the one that follows the next, small beside the button | upcoming ("Show upcoming", the small icon in its tooltip) | suivant ("Afficher le suivant") |
| minimap | minimap button | bouton de la minicarte |
| preset | preset | preset |
| consumable | consumable | consommable (never "conso") |
| character | character, alts (short) | personnage (never "perso"), rerolls (short) |
| before a raid | Prepare, preparing | Préparer, en préparation |
| the window beside the bank, the mailbox | Bank window, Mail window (titles: Bank, Mail) | fenêtre Banque, fenêtre Courrier |
| up to the count to keep | Take what's missing (17 extra), short: Take (17 extra) | Prendre ce qui manque (17 en trop), Prendre (17 en trop) |
| past the count to keep | extra (+15 extra) | en trop (+15 en trop) |
| into the bank | Store extra, Store all | Déposer le surplus, Tout déposer |
| by mail | Send extra, Send all | Envoyer le surplus, Tout envoyer |
| a mail to the character prepared for | Send to Mule | Envoyer à Mule |
| one mail filled, sent by the player | Attach only | Joindre seulement |
| a name mails go to without a warning | favorite | favori |
| the default recipient of these mails, by character | bank alt (Bank alt: None) | reroll banque (Reroll banque : aucun) |
| the Bank or Mail window as an icon | minimize, expand | réduire, déplier |
| light mode | light mode, pill "Light" | mode light, pill "Light" |
| skipped by the button | Manual | Manuel |
| preset activation | Auto / Never / Always | Auto / Jamais / Toujours |
| the drawer of the order | Rebuff order preview, title "Rebuff order" | aperçu de l'ordre de rebuff, "Ordre de rebuff" |
| craft window | Craft or buy | Fabriquer ou acheter |
| to craft, a craft | craft | fabriquer, fabrication |
| reagent | reagent | composant |
| group buffs | raid buffs | buffs de raid |
| settings (also the first entry of a cog's or the minimap button's menu) | Settings | Réglages |
| key binding | key binding (label: Key) | raccourci (in a sentence: touche) |
| shopping | shopping list, shopping line | liste d'achats, ligne d'achats |
| auction house | auction house (AH) | hôtel des ventes (HV) |
| bags, bank, mail | bags, bank, mail | sacs, banque, courrier |
| docked / floating (Placement of the rebuff button, Craft or buy, the Bank and Mail windows, the same two words everywhere; to what it is docked: the entry's tooltip; the tracker is always floating) | Docked / Floating | Ancré / Flottant (a window: Ancrée / Flottante) |
| where along the tracker's side the docked button sits | alignment (Auto, Left / Top, Center, Right / Bottom) | alignement (Auto, Gauche / Haut, Centre, Droite / Bas) |
| moved from there, in pixels | horizontal offset, vertical offset | décalage horizontal, décalage vertical |
| lock (with its padlock: `W.LockEntry` in a menu, `W.LockBox` in the Settings tab) | lock ("Lock tracker", "Lock rebuff button"; compact, its own: "Lock icons") | verrouiller ("Verrouiller les icônes") |
| the mouse ignores the tracker | click through ("Click through tracker") | cliquer à travers ("Cliquer à travers le tracker") |
| slider in percent | scale | échelle |
| slider in pixels | size | taille |
| look | appearance | apparence |
| compact | compact layout | disposition compacte |
| the way its icons fill (WeakAuras' words) | grid direction ("Right, then Down") | sens de la grille ("Droite, puis bas") |
| its icons in a line, by the direction | icons per row, icons per column | icônes par ligne, icônes par colonne |
| the time left swept over an icon | sweep | balayage |
| what covers the icons to move them, unlocked | overlay | calque |

## Pitfalls seen before

- A `local function` used above its definition is nil at runtime: move it or
  go through a module field (`ns.X.Fn`).
- A frame with only one anchor and no width has no rect: WoW draws none of
  its text. Set its width (e.g. from the text's string width).
- Text widths differ by font and scale: the user plays with Arial Narrow,
  most players with the default font, and the game rasterizes fonts at each
  UI scale. Measure (`GetStringWidth`) and fit; never assume a width.
- A menu entry is measured by the game from its regions: a region anchored to
  the entry's right edge makes its width grow with itself (the menu became
  huge). Anchor from the left (the label's font string) and widen with an
  empty attached texture.
  In an entry's initializer, its label is not fitted yet (0 wide): measure
  texts on a font string of your own. A font string from `AttachFontString`
  comes from a pool with its last width and justification: set both.
- The mock's `GetStringWidth` counts characters, textures included; tests
  that depend on a width override it.
- Tests that move items: `WOW.UseBags(sizes)` in SETUP gives real slots, locks
  and a server delay.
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
conflicts), Stock (counts, bag room), Transfer (moves between bags, bank and mail, Fill
mail), Auction (prices, costs), Tracker (buff
states), RaidBuffs, Stacking, Widgets (W.* helpers), Tips (help bubbles),
Skin (EllesmereUI), TransferUI (the Bank / Mail window, the windows it sits by),
SendUI (the summary of the mails to send, the favorites),
TrackerUI, Rebuff (the button, its order), RowClicks,
ConfigUI (the /prep window, large), OrderUI (its Order drawer), CraftUI (Craft
or buy), ImportUI,
Commands (/prep).

## Release

Bump `ns.VERSION` in Core.lua and `## Version` in Prepared.toc; rewrite
`docs/changelog-curseforge.md` starting with `## <version>: <title>` (the
CurseForge upload uses it). GitHub release notes: a 5 to 6 line summary, then
`---`, then the details (Discord posts only what is above `---`). Tag
(annotated, `v<version>`) only when the user says the version is ready.
