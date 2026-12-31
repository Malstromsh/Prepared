# Prepared: how it works (details)

Consumable presets per activity for WoW Forever. Written before the addon took the name
*Prepared* (it was *Consumables*, folder ShConsums): some names below are the old ones.

- **Presets**: a list of consumables (flasks, elixirs, food, weapon stones and oils, scrolls, potions...)
  with how many to keep in the bags (-/+ by stack, Shift by one), in the order of the tracker (drag a
  line to move it; right-click: options, Wowhead link). The editor opens on a card of the selected
  preset: its icon (chosen, or its first consumable's; also on the tracker), its name (click: the
  class's presets: switch, new, rename, duplicate, order, delete), its mode (Auto / Off / Forced),
  its state and its activation conditions (click: edit). With Auto, a preset activates by itself
  when its conditions match (group type, instance type, raid size, places, talent spec with dual spec: both, primary or secondary); the first matching
  preset in the list wins. Off: only when forced. Forced: everywhere (`/cons force <name>`,
  `/cons auto`). Shared with (in the presets menu): all characters of the class (default), only
  this character, or all characters (a consumable of another class is left out on the others).
- **Sharing**: Export... in the presets menu gives the preset as a line of text (`SHC1;...`) to
  paste on Discord or on another account; Import... (also on the welcome screen) makes it a new preset
  of this character's class, after saying what it holds (another class, unknown items left out): or a WoWSims export (Export > JSON, with Consumables): the
  consumables chosen in the sim become a preset (a stack of each to keep). The
  activation travels with it, but not the places (their names depend on the client's language) nor the talent spec
  (each character has its own two).
  The link button beside the preset's name puts "[Consumables: Name - Preset]" in the chat box: plain text for the
  server, turned into a link by the addon for those who have it (as ForeverAuras does). A click asks
  the sender (online) for the preset by addon whisper; it answers with the exported line, and the
  clicker gets the import confirmation.
- **Stacking**: what each consumable really adds, by the rules WoWSims Forever simulates (its
  ruling R-0054, from in-game checks): one elixir of each exclusive group (the first in the list;
  the five 25 stat + 2% crit elixirs share one), each stat of the elixirs, scrolls, Jujus and Bogling
  Root counted at its strongest amount only, one 2% crit, and Arcane Intellect, Divine Spirit and
  Power Word: Fortitude overwriting their stat when the group gives them. Each line greys what
  another consumable already gives (and names it), its tooltip says why; the item picker and
  "Replace with" and "Add similar" (right-click on a line; the new one goes just under it) show what an item would add to the preset; the info button beside "Consumables"
  sums up what the preset gives.
- **First start**: the tracker sits in the middle of the screen with a line to click; the window
  welcomes a class without a preset with one button per WoWSims setup of the class (a preset with its
  consumables, active everywhere until told where) or an empty preset.
- **Minimap button** (LibDBIcon, hidden from Settings > General): click opens the window on its
  presets (closes it when already there), right-click opens a menu: the tracker
  shown or not on this character (with the rebuff button: `/prep hide`, `/prep show`), Show next consumable (below), light mode, Prepare (with the
  character's presets), Lock tracker, Click through tracker, the Bank or Mail window while one is open, Settings, and hiding the
  minimap button. Its icon is greyed while the tracker is hidden, and its tooltip says so. Minimap button collectors (SexyMap, EllesmereUI...) gather it; info bars (Titan Panel,
  ChocolateBar...) show the active preset (LibDataBroker). Also in the game's addons
  button by the minimap, with the same clicks. Embedded libraries in `Libs/`: LibStub, CallbackHandler-1.0,
  LibDataBroker-1.1, LibDBIcon-1.0.
- **Tracker**: the active preset's consumables that leave a buff with the time left (what is only carried, a potion or
  an explosive, shows while preparing), floating anywhere on screen
  (moved by a drag once unlocked). A missing consumable stays in the list, greyed, with the count in the bags. Those with none
  left in the bags are one greyed line at the bottom, "N out of stock" (compact: one icon, their number on it), whose tooltip says what is left of each in the
  bank, the mail or on another character; one used up in a fight keeps its line until the end of it. The counts are
  hidden during a fight. With "Only show missing buffs", what cannot be put back (none left in the bags, not marked Light
  in light mode) does not keep the tracker on screen by itself, except for a preset forced to Always: its "out of stock"
  or "not in light mode" line keeps it. While preparing, every line and every count shows. An elixir
  of the same exclusive group (they do not stack) counts as done. Two flasks, or two enchants for the same hand, are one or the
  other too: the rebuff button uses the first of the preset that is in the bags, the others are then
  covered (for the weapons, the one on a hand has its only line). A sharpening stone needs a bladed weapon in its hand, a weightstone a blunt one (the Elemental
  Sharpening Stone any melee weapon): one that does not fit is greyed with the reason and never offered,
  as is any enchant for a hand without a melee weapon. A stone or an oil added to a preset is on Auto:
  each melee weapon in hand it goes on, a line for each hand (MH / OH) when both have one; the count to
  keep stays the total, and the preset's cost counts one for each hand. Main hand and Off hand can be chosen instead (right-click on its line);
  the same stone in two entries, a hand each (older presets, imports), becomes one on Auto with both counts;
  the weapon is read when the equipment changes. Auras are hidden from addons in
  combat: the tracker hides during a fight ("Hide in combat", on by default), and comes back
  at its end once they are read again. Not while preparing. With the option off, it counts down in combat from the
  last reading.
- **Shopping list**: what is missing in the bags and where to find it: the bank, the mailbox, the
  other characters of the account (same realm and faction: their bags, bank and mailbox), then what
  is left to get. Each character's bags are remembered as they change, its bank and mailbox when
  opened; mail sent to one of them counts in its mailbox. While the bank is open, the
  tracker shows the shopping line and Prepare outside the capitals too.
- **Preparing** (the Prepare button under a preset, `/cons prep`): the tracker lists that preset's
  consumables wherever the character is, every one with the count in the bags against the count to
  keep and, under each one missing, where the rest comes from (bank, mail, other characters, to get),
  until Stop preparing or entering an instance. What is left to get is in full color, a complete line is
  faded with a green tick before its count. Shift-click on a line links the item (the chat, the
  auction house's search). With Auctionator: the bottom line adds the cost of what is left to get at
  its last prices, and a click on it makes that an Auctionator shopping list with the counts
  ("Consumables: <preset>", its Shopping tab).
  Prepare for (presets menu): another character's preset prepared from this one, a bank character
  say: that character's bags and counts, its bank and mail first, then what this one has ("here"),
  then the others, then to buy.
  At the open bank or mailbox, what is past the count to keep is told on its line ("+15 extra"). The tooltip of a mail
  line tells when it expires within 3 days. What moves is in the Bank / Mail window.
- **Bank / Mail window**: a window of its own beside the bank's or the mailbox's (the tracker stays
  at its own place there), draggable, its place kept for each. On top, the preset: the one prepared, else the active one, else the
  first with something to do here. Another can be chosen, which neither prepares nor activates it: kept for the next
  visits of this character, as is the preset prepared last. A line for each of
  its consumables with something to do here: the count in the bags against the one to keep, then what moves, "+5" to take
  or "-3" to put away; its tooltip has the rest (what the bank or the mail holds, the attachments). A click on it does it.
  What is complete or not here is not listed: the title's tooltip counts them. The window is as wide and tall as it needs,
  with 15 lines at most (10, 15, 20 or all: Settings, its cog), the rest scrolled.
  - "Take what's missing": to the exact count at the bank, the last stack split (and the Cache of Mau'ari when the preset
    has Jujus). In the mail the attachments come whole: the exact count when some make it, else the smallest surplus,
    told in the button ("17 extra"), its tooltip lists them. Cash on delivery is never taken. Without the bag room nothing
    moves, and the number of slots lacking is said.
  - Under the lines, where the rest of what is missing is ("Elsewhere: Brioche 7, to buy 5"), each consumable in its
    tooltip. "Prepare" prepares the preset chosen: the tracker then tells it line by line.
  - "Store extra", "Store all": past the count to keep, or all that the bags hold of the list (not while preparing), with the Cache of
    Mau'ari when no Juju stays in the bags. The soulbound items go
    first; when it does not all fit, it asks before storing what does.
  - At the mailbox, "Send extra" and "Send all" open a summary: the recipient, the items, how many mails, the postage.
    Several mails end their subject with " [2/3]", by which Kerzo Postal Suite shows them as one.
    "Send" sends them one after the other, each compared with the summary before it goes. It stops when the game refuses
    one or does not answer, in combat, when the mailbox closes, or with "Stop" (the mail under way ends).
    A bar shows it, a block for each mail: green once gone, gold as the one under way is filled. The recipient is
    typed (the account's characters, the favorites and the guild are suggested: a click, or the arrows then Enter or Tab)
    or picked; by default the bank alt, set for each character (Settings, or the window's cog). One that is neither
    one of the account's characters nor a favorite is told before, "Send" then reads "Send anyway" and a dialog asks first. The favorites (a
    character of another account, a friend) are the account's, by realm; one can be the bank alt. "Attach only" fills one
    mail, the player sends it, then the next one is filled. Preparing for another character: "Send to <name>", what it
    needs, to it alone.

  Only the buttons with something to do show, none: "Nothing to do here". It shows as long as the bank or the mailbox is
  open, with no cross: on the preset chosen last if it has something to do here (to take, a surplus, or anything in the
  bags but while preparing), else the one prepared, else the active one if it has, else the first with something. Hidden
  in combat, closed with the bank or the mailbox. `/prep bank` (or mail) and the minimap button's menu expand it.
  Its dash minimizes it (and stops the mails being sent): the addon's icon then stands in its place, as
  a tab on the side of the bank's or the mailbox's window, above its own tabs, clear of the panels beside it; with an
  unknown window, where the Prepared one was. Its tooltip tells what there is to do, a click expands it. Kept, for the
  bank and for the mail apart; the commands and the menu above expand it.
  The stacks are regrouped in the bags after each take, and before storing or filling a mail (the game leaves 15 and 10
  apart): an attachment needs a free slot to land in, counted with it. A mail sent to, or returned to, another character
  of the account counts in its mailbox at once.
  The windows it knows: the game's, Baganator, EllesmereUI Bags, Bagnon, ElvUI (these two not checked on Forever), Kerzo
  Postal Suite. It goes with that window: behind the bags when they are clicked, back when either is. With an unknown one
  it opens in the middle of the screen.
- **WoWSims setups**: "From WoWSims" adds to a preset the consumables the simulator sets up for a spec
  or build of the class, with a default count to keep per kind, to adjust. A stone or an oil set up for one hand, or the
  same one for both, is added on Auto, and so are a sharpening stone and a weightstone, one a hand (they follow the
  weapons); with two other enchants, each keeps its hand. The same for a
  WoWSims export. A preset that already sets a hand for a stone or an oil gets the setup's hands.
- **Rebuff button** (and key binding, set in the Settings tab or Key Bindings > AddOns > Consumables): one press per consumable,
  out of combat, in order: the instant buffs that would cancel a meal (scrolls, rums, Jujus),
  weapon stones and oils (standing), the Well Fed food, then elixirs while eating; after the meal,
  Dragonbreath Chili and the flask. Any food eaten removes the chili's buff, a drink (Sage's Tea) does not: the
  chili waits as long as a food of the preset is due, on the move too, but not for a drink still to take. While
  eating or drinking (a mage's water too), only elixirs are offered, until the end of both, Well Fed already there
  or not: the rest would cut them short, the chili included. What waits is shown greyed, with the reason in its
  tooltip. During a mage's water the game refuses Sage's Tea: the button waits for the end of the drink. No food
  or drink is offered just after one was pressed either, until its effect shows.
  The Jujus need the Cache of Mau'ari in the bags: without it they are skipped, and the tracker says so while
  preparing, on a line before the first Juju, with where it is (the bank, a bank not read yet, to get again); the
  Bank window takes it. A
  consumable is to rebuff when it is missing or has less than a share of its duration left. When the game
  asks to replace a weapon enchant, the next press confirms it, if that hand is still due. A hand a stone or an oil was
  just used on is done from the press on, and nothing is offered during the cast: pressed fast, the button
  never puts a second one on the same hand. The button shows the item's cooldown,
  is shown only when something is to rebuff, hides in combat, follows the tracker (by default) or floats:
  unlocked, an overlay over it is dragged to move it. A right-click on it opens its menu. By the mouse, it uses an item only
  when released over it, never after a drag (docked, a drag on it moves the tracker); its key, as the game's "on key down"
  option says. Its layer is the tracker's: under the game's windows. With the tracker hidden on this character, a docked button hides with it (a floating one stays) and comes back with it. Its key works with the
  button hidden: the note of the first use outside instances shows beside the tracker then.
- **A click on a line of the tracker** (its icon when compact) uses its consumable, out of combat: as the mouse is released
  on it, whatever the game's "on key down" option. Released elsewhere, or dragged (the list moves by its lines too), it uses nothing.
  Outside instances the first click only asks, as the rebuff button does: a note beside the tracker, a second click on
  the same line uses it, then a minute without asking, the button's included ("Confirm first use outside instances").
- **Click through tracker** (Settings, Tracker, and the minimap button's menu; off by default): the mouse ignores the tracker, its
  title and its buttons, preparing too: no click, no tooltip, no drag. The rebuff button keeps its own.
- **Show next consumable** (Settings, Rebuff button, under its key; in no quick menu), by character: Button (by default),
  Key only (tracker outline: the button hidden, its key still works; `/prep button` switches) or Both. Key only needs a key:
  greyed without one; the key gone (or never bound on this character), back to Both, said in the chat with a link to the key's
  line. The first time on the account, a help bubble says how to use it and bring the button back. The outline marks the
  tracker's line, or its icon when compact, of what the
  next press of the button or its key uses, in green (teal in light mode); pale while it has to wait (a meal, moving, a cast...), with
  why in a word instead of its time ("stop", "chili", "eating", "drinking"; compact: when it fits the icon). Its icon shows
  the item's cooldown, the cast of the stone being applied, or the 10 s until the buff of the meal or the drink in progress, while
  it runs, as the button does. The preset's food or drink in progress counts down the same 10 s on its own line, the one
  highlighted or not. Its tooltip says
  why, then what follows. Nothing in combat.
- **The tooltip of a tracker's line** (its icon when compact), not preparing: a few lines, its name and hand, why it waits, the
  stock only when it is under the count to keep, what follows what is next, what a click does. With Shift, the full one: the
  game's of the item with the other addons' lines, then all the counts, the steps and the total cost. Preparing: always the full one.
- **Order** (a small arrow button above the editor's footer, on the drawer's edge once open): a drawer over the bottom of the list shows the preset's consumables
  as the rebuff button would use them, from no buff at all, step by step (instant, standing still, seated, after
  the meal, flask); a thin line parts the steps, and each icon's tooltip names its step and gives its place. What does not stack (two flasks) is pale behind
  the one used first, the "Manual" ones are pale at the end. In light mode (the switch on its left, the
  tracker's own, here for the preset edited, active or not), what
  it skips is greyed in its place, what is marked Light has a teal border. Those it skips while the character
  moves are pale, on any preset. A long row scrolls with the mouse wheel or the bar under it. Open or closed, it stays so from one session to the next.
- **Light mode**: the "Light" pill on a consumable's line in the editor (shown under the mouse, always once
  marked) marks it; the preset then has a second mode (a feather in the tracker's header, a key set in the Settings
  tab or Key Bindings > AddOns, or `/prep light`) where the rebuff button
  uses only those, for the trash or the first tries. A "Light" label in the header says it is on, the others
  that leave a buff are one line at the bottom, "N not in light mode", its tooltip lists them (what leaves
  none, a potion or an explosive, is not on the tracker). Kept per character for each preset;
  back to normal when nothing is marked anymore; never switched in combat. The shopping and the bag room count every
  consumable; the costs count those marked Light only (their amounts in teal), and the first of those that do not stack. "Use manually" (the amber "Manual" pill on a line): the rebuff button skips it,
  it stays tracked, with a hand on its line, whose click uses it; a meal so
  marked still goes before the chili. Flasks and Blasted Lands buffs are added Manual (a click on
  the pill removes it, for good). The button's tooltip lists what it will use, in order, with the total at
  the buying price. Both marks travel with an exported preset.
- **Cost** (the editor's footer): Buff, a full rebuff; Death, what a death makes you use again (without the flask and
  what is on the weapons); Hour, each buff used again as often as it runs out. Its tooltip details the full rebuff,
  the dearest first (past 12 lines, the end of the list as one).
- **Raid buffs** (in a group): a section of the tracker lists the class buffs the group can give
  (Fortitude, Divine Spirit, Arcane Intellect, Mark of the Wild, Battle Shout from the own party) and
  the paladin blessings, by priority, as many expected as there are paladins. A blessing not listed
  shows as not wanted. A healthstone is expected when a warlock is there. All of it is set in the
  **Raid buffs** tab, for the character (not per preset): shown in the tracker or not, also without a
  preset, the buffs expected, the blessings' order (arrows), and where each stands now (on you,
  missing, nobody in the group to give it).
  The game hides auras from addons in combat: the section is hidden during a fight and comes back,
  read again, at its end.
- **Settings** (third tab, one scrolling page with a section per element: general (style, item picker), tracker,
  rebuff button; live previews of the tracker and the button in a drawer beside the window): refresh threshold, background and border colors, scale, width, growth direction, lock, title, "Only show missing buffs", hidden in combat,
  compact layout (below), shopping line in capital cities only (and while the bank is open); rebuff button size, side of the tracker it sits on, alignment along it and offsets, and a small icon of the
  consumable after the next one.
- **The cogs' menus** stay open while settings are changed in them. Their first entry, Settings, opens the Settings tab
  at the section of the window it comes from, its heading lit for a moment.
- **Compact layout** (Settings, Tracker; its box in the tracker's cog too): bare icons, without frame, title, headers or
  bottom line. Its settings show under its box: icon size, spacing, icons per row (or column), grid direction
  (ten, as WeakAuras' grids: "Right, then Down", "Centered Horizontal, then Up", "Down, then Left"...), the time left on or under the icon, its sweep, the count in the bags in a corner;
  two small buttons center it on the screen, horizontally or vertically, also in the tracker's cog (Center on screen) (once, as a drag; floating, not preparing). The raid buffs
  have a line of their own. Those out of stock share one bag icon, their number on it, after the others; its tooltip says where some is left. In light mode, those not marked Light are counted in it too, listed apart in its tooltip (a feather of their own when nothing is out of stock).
  A list again while preparing, at its own place: where it is dragged then, else where the tracker was as a list, else the
  middle of the screen's right edge; the icons come back to theirs. Floating and unlocked, an overlay exactly over the icons
  moves it (right-click: its menu) and takes their clicks, shown out of
  combat even with nothing missing; **Lock tracker** (Settings, the cog, the minimap button's menu) hides it. Unlocking a
  floating list from there shows it too, until it is locked or the interface reloaded.
- **Version panel** (a click on the name or the version in the window's title bar, or `/prep about`): the version, the author's
  Discord name and the GitHub link in read-only boxes to copy from. Its logos: `Media/`, drawn by `tools/gen_media.py`
  from the official SVGs in `tools/logos/`.
- While the Settings tab is open, the tracker and the rebuff button show even when they would hide
  (no preset, nothing to rebuff), the button with a placeholder, to see where they sit.
- **Style** (Settings tab): classic by default; with EllesmereUI installed, its look can dress the
  windows, tracker and rebuff button (through its public skinning API, EllesmereUI.RegisterSkin).
- The editor window resizes vertically (grip in the bottom right corner; right-click: default height).
- **Item picker**: filtered by the character's roles (from the talents, or chosen in the General section of the Settings tab);
  "Show all consumables" lifts the filter. Other items can be added by ID or link.

Commands: `/cons` or `/consumables` (editor), `/cons prep`, `/cons list`, `/cons status`, `/cons auto`,
`/cons force <name>`, `/cons button`, `/cons reset`; `/shc` and `/sc` work too.

## Data

`Data.lua` is generated from the [WoWSims Forever](https://github.com/wowsims/forever) database
(MIT license) by `tools/gen_data.py`:

```sh
python3 tools/gen_data.py <wowsims-forever>/assets/database/db.json > Data.lua
```

`WowSimsPresets.lua` (the consumables of each spec and build) by `tools/gen_presets.py`:

```sh
python3 tools/gen_presets.py <wowsims-forever checkout> > WowSimsPresets.lua
```

## Tests

```sh
python3 tests/run.py
```

Runs the addon in Lua 5.1 (lupa) against a mocked WoW API.

## Updating from WoWSims

WoWSims Forever (https://github.com/wowsims/forever, MIT) is updated often and is the reference for
the consumables, the specs' setups and the stacking rules (its `docs/rulings`). To follow it:

```sh
python3 tools/update_wowsims.py            # sparse checkout in ../.wowsims-forever
```

It regenerates `Data.lua` and `WowSimsPresets.lua`, lists the consumables added, removed, regrouped
or whose stats changed, the rulings and evidence about consumables changed since the last update
(`tools/WOWSIMS_VERSION`), and runs the tests: `test_wowsims.lua` (every WoWSims pick offered to its
spec) and `test_stacking.lua` (the ruling R-0054's examples) tell when the addon has to follow.

