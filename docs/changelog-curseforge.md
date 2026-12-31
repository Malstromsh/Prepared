## 0.6.0-beta.15: fewer settings, a rebuff button you drag into place

**Settings**
- The Settings tab goes from 42 rows to 29. Defaults are no longer saved: a default improved later reaches whoever never changed it, and what you chose is kept.
- Without an active preset the tracker hides (its raid buffs alone with "Show without active preset").
- One lock for the tracker, list and compact icons alike.
- The flask always waits for the end of the meal.
- One scale, 80 to 130%, for the /prep, Craft or buy and Bank / Mail windows.
- Rebuff threshold: one list, "3 / 5 / 10 / 15 min per hour of buff" (5 by default).
- The tracker's title always shows in a list. The shopping line shows in the capitals and at an open bank, preparing keeps the tracker's background (the default or your own color), and the border hides by its opacity alone.
- The Bank and Mail windows share one placement (each keeps its own place once dragged). One "Lines while preparing" for the tracker and the Bank / Mail window.
- Roles, Show all consumables and Show lower ranks move to the Add consumable menu. The Appearance row (Classic / EllesmereUI) shows only with EllesmereUI installed.
- The bank alt is typed in, with the names of your characters and favorites suggested; favorites are added and removed under it, in their class's color.

**Tracker**
- The list and the compact icons each keep their own place. Never moved, the list starts on the left above the chat and grows upward, the icons centered near the top of the screen.
- Compact layout: 36 px icons, 10 a row, no spacing by default (an account already using the icons keeps its grid).
- A right-click opens its menu, locked or not. Its cog gains Center on screen (compact), Growth direction (list) and Grid direction (compact).
- A stronger buff from outside the preset covers a consumable: Elixir of the Phalanx covers Elixir of Greater Defense, any flask already on covers its elixirs.
- A missing consumable is greyed only when every line is shown; with "Only show missing buffs" it stays at full opacity.
- Only consumables that give a buff are tracked: potions, explosives and healthstones show while preparing.
- The "out of stock" and "not in light mode" lines sit with the consumables, above the raid buffs.
- Dragging the tracker follows the cursor exactly and keeps it on the screen.

**Rebuff button**
- Docked by dragging it next to the tracker: 12 places around it light up, the nearest takes the button; dropped away from them, it floats there. Docked without room on its side, it moves to the opposite side and comes back with the room. Floating, "Dock to tracker" in its right-click menu brings it back. Placement, Side, Alignment and the offsets are gone.
- A right-click opens its menu (no header any more). Locked by default; unlocked, it shows a green veil and an open padlock, and a click moves it instead of using anything (its key still works). Compact, it follows the tracker's lock.
- A click uses the consumable on release over the button, never after a drag.
- The upcoming icon sits beside the button without pushing it: the button lines up with the tracker's corner.
- Hidden in combat, docked or floating. Hidden with the tracker when the tracker is hidden on this character (a floating button stays).
- Show next consumable: "Key only (tracker outline)" is in Settings only, greyed without a key; the key gone, back to Both, said in the chat.
- The note before the first use outside instances names the consumable and links to its setting; its bar stays full and turns green when ready, and it shows above the tooltips.

**Craft or buy and Bank / Mail**
- Craft or buy loads every name before drawing and searching: no more "item:xxxx" nor reagents missing from a search or the Auctionator list.
- Both windows stay on the screen.
- At the bank or the mailbox, the Bank / Mail window starts minimized when there is nothing to do there, and expands once there is.

**Menus**
- A cog before Settings in every menu.
- The menus of the tracker, the rebuff button, Craft or buy and the Bank / Mail window open beside their window: on the right when they and their submenus fit, else on the left.
- A choice that moves the menu's button (Compact layout, Docked / Floating) closes the menu.
- The hovered element's tooltip hides while its menu is open.
- A new preset says where its tracker shows and how to see it now. Setting tooltips are shorter.
