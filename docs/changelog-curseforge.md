## 0.6.0-beta.10: manual flasks, a minimap menu and clearer settings

**Manual by default**
- Flasks and Blasted Lands buffs are now Manual when added: tracked and bought, never used by the rebuff button. Click their tracker line to use them. To remove the mark, click Manual on their line in the preset editor.
- Your presets: a flask or Blasted Lands buff you had disabled is now enabled and Manual. Those in use do not change. A help bubble lists what changed and how to go back.

**Minimap button**
- Right-click opens a menu: Tracker, Rebuff button, Light mode (when the active preset has Light consumables), Prepare, Settings, Hide minimap button. It no longer hides everything at once.
- The icon greys out when the tracker or the rebuff button is hidden, and its tooltip says which.
- The game's addon menu by the minimap has the same clicks and tooltip.
- /prep minimap (or /prep mmb) shows or hides the minimap button.

**In combat**
- The tracker now hides in combat by default, docked or floating, for existing players too, and comes back once your buffs are read again. It stays shown while preparing. Settings: Hide in combat.
- Raid buffs are no longer read in combat (the game does not allow it): if you keep the tracker shown, their section hides during a fight.

**Weapon stones and oils**
- A hand just done is never done twice: pressing the rebuff button quickly no longer wastes a stone or an oil. During the cast, the button waits.
- WoWSims import: a sharpening stone and a weightstone are set to Auto, so each weapon gets the right one whatever you hold.
- The same stone or oil listed twice is merged into one Auto line, counts added (unless their Light, Manual or disabled marks differ).
- The tracker shows each hand clearly: MH / OH on both lines (on the icon in compact layout), one line per hand once its stone is on, the count in red when it is short for both hands.
- Preset cost counts one stone per weapon that gets it.
- The rebuff button's tooltip and small icon count what is really left in your bags: with one stone for two hands, the next stone of the preset shows for the other hand.

**Costs and bag room**
- Preset cost counts only the first of the consumables that do not stack (two flasks included).
- Bag room: the same item on two lines fills its stacks together.

**Rebuff order preview**
- Only the stones and oils that fit the weapons you hold, redrawn when you change weapons.
- What the button skips while you move turns pale on any preset, not only the active one.

**Preparing**
- What is left to get shows in full color; complete lines fade with a tick. The background is darker, unless you chose your own.
- /prep stays above the tracker beside the auction house.

**Wording**
- Settings, menus and tooltips use the terms of other addons: "Show X", Scale, Appearance, Auto / Never / Always for activation (Never was Off). French: Manuel, Fabriquer ou acheter.
- /prep help lists one line per command; /prep options opens the window.
- Craft or buy: the reagent tooltip shows the hammer and coin icons, Craft / Buy, and shorter click hints.
- Tooltips of the elements at the bottom of a window open just above them.
- The first help bubbles darken the rest of the screen.

**Fixes**
- Many consumables (Rough stones, Jujus, low-level food, explosives...) were not offered until a higher level than they require. The level used is now the one required.
