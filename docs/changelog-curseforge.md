## 0.6.0-beta.13: compact tracker, rebuff by key alone

**Compact layout, rebuilt**
- Bare icons, no frame or title, like a WeakAura. Icon size, spacing, icons per row, grid direction (in WeakAuras' words: "Right, then Down"...), time on or under the icon, time-left sweep, count in bags.
- Default: left to right, then down, 6 per row. If you already used the compact layout, its grid is kept.
- Floating, unlock it to move it: an overlay covers the icons and takes their clicks, nothing shifts when you lock it again. Two buttons center it on the screen.
- While preparing, the tracker becomes a list again, at its own place.
- The consumables out of stock and those not in light mode share one icon with their number. Its tooltip lists them.

**Show next consumable**
- One setting, per character: Button, Tracker highlight, or Both. In Tracker highlight, the rebuff button is hidden and the tracker outlines what your rebuff key uses next.
- It replaces "Show rebuff button on this character": where the button was hidden, you are now on Tracker highlight. /prep button switches between the two.
- The outline tells what the button tells: cooldown, a meal or drink counting down to its buff, a word when it waits ("stop", "chili"), a pale outline while waiting. Teal in light mode.
- The small icon beside the button is now called "Show upcoming (small icon)".

**Tracker**
- A line is used on release, never from a drag. The first use outside instances asks first, as the rebuff button does.
- Click through tracker: the mouse passes through it (Settings or the minimap button's menu, to turn it off too).
- Short tooltips on its lines; hold Shift for the full one.
- Only show missing buffs (was "Show only rebuffs due"): a consumable with none in your bags, or not marked Light in light mode, no longer keeps the tracker shown.
- In a capital city, a preset set to Always groups what is out of stock on one line, as everywhere else.

**Rebuff button**
- Hidden, its key still asks before the first use outside instances, now in sight, beside the tracker.
- A key pressed in a fight no longer reuses the last consumable.
- Docked to the tracker: choose its alignment along it, with horizontal and vertical offsets.
- The light mode key tells the new mode in the chat when the tracker's header does not show it.

**Menus and settings**
- Cog menus share one order and the Settings tab's words, and stay open when you change something. Locks show a padlock.
- Settings, in a cog's menu, opens the tab at that window's section.
- The Bank and Mail windows' placement is in the Settings tab too.
- Sliders: the mouse wheel scrolls the page instead of changing them.
