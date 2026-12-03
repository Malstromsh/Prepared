# ShConsums

Consumable presets per activity for WoW Forever. In the game it is called "Consumables"
(windows, chat, options, key bindings); the folder and the addon list keep ShConsums.

- **Presets**: a list of consumables (flasks, elixirs, food, weapon stones and oils, scrolls, potions...)
  with how many to carry. A preset activates by itself when its condition matches (group type,
  instance type, raid size, places); the first matching preset in the list wins. A preset can also
  be manual only, and any preset can be forced (`/cons force <name>`, `/cons auto`).
- **Tracker**: the active preset's consumables with the time left, beside the character sheet or
  floating. A missing consumable stays in the list, greyed, with the count in the bags. An elixir
  of the same exclusive group (they do not stack) counts as done. Auras are hidden from addons in
  combat: the tracker reads them out of combat and counts down in combat.
- **Shopping list**: what is missing in the bags and what the bank can cover (the bank is counted
  each time it is opened; opening it also prints what to take).
- **Preparation checklist** (`/cons prep`, or the shopping line of the tracker): for the preset being
  prepared, or every preset combined, each consumable with the count in the bags against the count to
  carry and what is left: take from the bank or get. It follows the bags live.
- **WoWSims setups**: "From WoWSims" adds to a preset the consumables the simulator sets up for a spec
  or build of the class, with a default count to carry per kind, to adjust.
- **Rebuff button** (and key binding, Key Bindings > AddOns > Consumables): one press per consumable,
  out of combat, in order: weapon stones and oils first (standing), then the Well Fed food, then flasks
  and elixirs while eating, then scrolls and the foods that stack with Well Fed (rums, chili) once fed,
  since they would cancel the meal. A consumable is due when it is missing or ends within the warning
  time. When the game asks to replace a weapon enchant, the next press confirms it. The button shows the
  item's cooldown, is shown only when something is due, hides in combat, is dragged by its header (X
  turns it off, `/cons button` back on) or follows the tracker on the character sheet.
- **Item picker**: filtered by the character's roles (from the talents, or chosen in Options);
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
