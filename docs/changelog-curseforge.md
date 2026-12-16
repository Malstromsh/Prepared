## 0.6.0-beta.9: light mode and rebuff order preview

**Light mode**
- Mark a preset's consumables Light with the "Light" pill on their line in the editor. Once one is marked, a switch in the tracker's header (for the active preset) and in the order preview (for the preset you edit) turns light mode on or off. The mode is saved for each preset, on each character.
- In light mode the rebuff button uses only what is marked Light. The rest leaves the tracker for one line at the bottom, "N not in light mode", and its tooltip lists them. Shopping and costs still count everything.
- Never switched during a fight. A key can be bound in the Settings (shown in the switch's tooltip), or type /prep light.

**Manual consumables**
- A consumable marked "Manual" (amber pill in the editor) is tracked and bought as usual, but the rebuff button never uses it: a click on its line in the tracker does. A hand marks it in the tracker.

**Rebuff order preview**
- A small arrow at the bottom of the preset editor opens a row of icons: the preset's consumables that give a buff, in the order the rebuff button uses them, a thin line between two steps, the manual ones last behind an amber line. Each icon's tooltip gives its step and why.
- In light mode, what the button skips is greyed in its place.
- The rebuff order is simpler: each step whole, no more elixir slipped between two scrolls.

**Performance**
- In a fight, the tracker is no longer redrawn when a group member is stunned, dies or disconnects, when the group changes or when your bags change (unless you are preparing). It catches up at the end of the fight. Out of combat, a group member's state counts only for a real death, return or disconnection.
- Items the game loads for another addon no longer redraw the tracker, in a fight or not.
- Your auras, casts and equipment are asked of the game for you alone, no longer for every unit in sight.
- Less work at each redraw and at each press of the rebuff button.
- /prep perf also times a press, the button's tooltip, the order preview and Craft or buy (when its window is open), and counts the tracker's redraws in the last fight.

**Tooltips**
- The rebuff button's tooltip lists what it will use, with the buying prices and their total.
- Consumables listed in a tooltip show their icon (preset cost, rebuff button, out of stock, not in light mode, WoWSims setup, Fill mail).
- The preset cost shows buying prices only, and the editor's lines no longer show craft prices. They are in Craft or buy.

**Editor**
- Right-click on a line: "Add similar" adds a related consumable just under it. The menu is regrouped, without "Keep in bags": the count is on the line itself.

**Chat**
- Prepared writes much less in the chat: only failures and refusals, answers to the /prep commands that ask for something, and what shows nowhere else. The bank reminder is gone: the tracker's Prepare button now shows while the bank is open, outside the capitals too, and its tooltip says what is missing and where.
