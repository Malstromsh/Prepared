## 0.6.0-beta.13: compact tracker rework and tracker highlight

**Compact tracker rework**
- Bare icons, no frame or title, like a WeakAura. Icon size, spacing, icons per row, grid direction (in WeakAuras' words: "Right, then Down"...), time on or under the icon, time-left sweep, count in bags.
- Default: like the game's buffs, left to right, 6 per row.
- Unlock to move it: an overlay covers the icons, nothing shifts when you lock it again. Two buttons center it on the screen.
- While preparing, the tracker becomes a list again, at its own place.
- Out of stock and not in light mode: one icon each.

**Tracker highlight**
- New setting, per character: Show next consumable: Button, Tracker highlight, or Both. In Tracker highlight, the rebuff button is hidden and the tracker outlines what your rebuff key uses next.
- The outline tells what the button told: cooldown, a meal or drink counting down to its buff, a word when it waits ("stop", "chili"), a pale outline while waiting.
- Teal in light mode.

**Tracker**
- A line is used on release, never from a drag. The first use outside instances asks first, as the rebuff button does.
- Click through tracker: the mouse passes through it (Settings, or the minimap menu to turn it off).
- Short tooltips on its lines; hold Shift for the full one.
- Only show missing buffs (was "Show only rebuffs due"): a consumable with none in your bags no longer keeps the tracker shown.

**Rebuff button**
- Hidden, its key still asks before the first use outside instances, in sight.
- A key pressed in a fight no longer reuses the last consumable.
- Docked to the tracker: aligned with it, with offsets.

**Menus and settings**
- Cog menus share one order and the Settings tab's words, and stay open when you change something. Locks show a padlock.
- Sliders: the mouse wheel scrolls the page instead of changing them.
