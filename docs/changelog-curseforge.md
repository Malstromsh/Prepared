## 0.6.0-beta.15: fewer settings, a rebuff button you drag into place

**Settings**
- The Settings tab goes from 42 rows to 29.
- Defaults are no longer saved: when a default improves, you get it unless you changed that setting.
- Without an active preset, the tracker hides. "Show without active preset" (Raid buffs tab) still shows the raid buffs.
- One lock for the tracker, as a list or as icons.
- The flask always comes after the meal.
- One scale, from 80 to 130%, for the /prep, Craft or buy and Bank / Mail windows.
- Rebuff threshold: 3, 5, 10 or 15 min per hour of buff (5 by default).
- The tracker's title always shows in the list. For a bare look, use the compact layout.
- The shopping line (what is in the bank, the mail, on alts) shows in capital cities and at an open bank.
- To hide the tracker's border, set its opacity to 0.
- Bank and Mail windows: one placement and one "Lines while preparing", shared with the tracker. Once dragged, each window keeps its own place.
- Roles, Show all consumables and Show lower ranks are now in the Add consumable menu.
- The Appearance row shows only with EllesmereUI installed.
- Bank alt: type a name, your characters and favorites are suggested. Favorites show in their class's color.

**Tracker**
- The list and the icons each keep their own place. By default, the list starts above the chat and the icons near the top of the screen.
- Compact layout: 36 px icons, 10 a row, no spacing by default. If you already use icons, your grid is kept.
- Right-click the tracker to open its menu. Its cog gains Center on screen, Growth direction (list) and Grid direction (icons).
- A stronger buff from outside the preset counts: Elixir of the Phalanx covers Elixir of Greater Defense, and any active flask covers the preset's elixirs.
- A missing consumable is greyed only when every line is shown.
- Outside preparation, only consumables that give a buff are listed. Potions, explosives and healthstones show while preparing.
- The "out of stock" and "not in light mode" lines sit above the raid buffs.
- Dragging the tracker follows the cursor and keeps it on screen.

**Rebuff button**
- Drag it next to the tracker to dock it: 12 spots light up and the nearest one takes it. Drop it anywhere else and it floats there.
- Docked on a side with no room, it moves to the opposite side, and comes back when there is room.
- Floating, "Dock to tracker" in its right-click menu brings it back. Placement, Side, Alignment and the offsets are gone.
- Locked by default. Unlocked, it shows a green veil and an open padlock: a click moves it and uses nothing. Its key still works.
- In compact layout, it follows the tracker's lock.
- A click uses the consumable on release, never after a drag.
- The upcoming icon sits beside the button without pushing it.
- Hidden in combat, docked or floating. Also hidden when the tracker is hidden on this character, unless it floats.
- "Key only" (in Settings) needs a bound key. If the key is removed, the button comes back and the chat says so.
- The note before the first use outside instances names the consumable and links to its setting. Its bar turns green when ready.

**Craft or buy and Bank / Mail**
- Craft or buy loads every item name first: no more "item:xxxx", and searches and the Auctionator list are complete.
- Both windows stay on screen.
- The Bank / Mail window starts minimized when there is nothing to do, and opens once there is.

**Menus**
- A cog before Settings in every menu.
- Menus open beside their window, on the right if there is room, otherwise on the left.
- A choice that moves the menu's button closes the menu.
- The tooltip under an open menu hides.
- A new preset says where its tracker will show and how to see it now.
- Shorter setting tooltips.
