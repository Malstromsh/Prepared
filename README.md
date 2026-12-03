# ShConsums

Consumable presets per activity for WoW Forever.

- **Presets**: a list of consumables (flasks, elixirs, food, weapon stones and oils, scrolls, potions...)
  with how many to carry. A preset activates by itself when its condition matches (group type,
  instance type, raid size, places); the first matching preset in the list wins. A preset can also
  be manual only, and any preset can be forced (`/shc force <name>`, `/shc auto`).
- **Tracker**: the active preset's consumables with the time left, beside the character sheet or
  floating. A missing consumable stays in the list, greyed, with the count in the bags. An elixir
  of the same exclusive group (they do not stack) counts as done. Auras are hidden from addons in
  combat: the tracker reads them out of combat and counts down in combat.
- **Shopping list**: what is missing in the bags and what the bank can cover (the bank is counted
  each time it is opened; opening it also prints what to take).
- **Item picker**: filtered by the character's roles (from the talents, or chosen in Options);
  "Show all consumables" lifts the filter. Other items can be added by ID or link.

Commands: `/shc` (editor), `/shc list`, `/shc status`, `/shc auto`, `/shc force <name>`.

## Data

`Data.lua` is generated from the [WoWSims Forever](https://github.com/wowsims/forever) database
(MIT license) by `tools/gen_data.py`:

```sh
python3 tools/gen_data.py <wowsims-forever>/assets/database/db.json > Data.lua
```

## Tests

```sh
python3 tests/run.py
```

Runs the addon in Lua 5.1 (lupa) against a mocked WoW API.
