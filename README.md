# Prepared

**Consumables checklist & one-button rebuff.** Your consumables ready for every raid, and one
button to put them all back up.

An addon for **World of Warcraft Forever**.

> **Beta.** It works and is used in raids, but it is still being tested. Bugs and ideas:
> [Issues](../../issues).

## What it does

- **A preset per activity.** Raid, dungeon, farming, fire resistance... each preset lists the
  consumables to keep up and how many to carry. It switches on by itself where it applies (raid,
  dungeon, a given place), or by hand.
- **A tracker.** The active preset's buffs with their time left, what is missing, what needs a
  rebuff soon, and how many you have in your bags. It hides in combat by default, where the game
  does not let addons read your buffs, and comes back after the fight (Settings: Hide in combat).
- **One rebuff button** (or a key). Each press uses the next consumable to rebuff, in the right order:
  the buffs that would cancel a meal first, then weapon stones and oils, then the food, then the
  elixirs while you eat, and **the flask last** (unless it is Manual, the default: see below). The editor's **Order** drawer (the small arrow at
  its bottom) shows that order, step by step. Running back to the boss after a wipe? It offers
  what works on the move first. Outside instances it asks before the first use, so a misclick in
  town does not drink a flask.
- **Light mode.** For the trash or the first tries: mark some of a preset's consumables Light, and
  a switch in the tracker's header (or a key, or `/prep light`) limits the rebuff button to them. A
  consumable marked Manual is tracked too, but only you use it: the button always skips it.
  Flasks and Blasted Lands buffs are Manual when added; click Manual on their line in the editor to
  let the button use them.
- **Raid buffs.** In a group, the tracker shows the class buffs your group can give you
  (Fortitude, Mark of the Wild, Arcane Intellect, blessings...) and which ones you are missing. Out of combat only.
- **Shopping, before the raid.** Click Prepare at the bottom of the tracker: it lists
  each consumable you lack and where to find it: your bank, your mailbox, your other characters,
  or to buy. With [Auctionator](https://www.curseforge.com/wow/addons/auctionator), one click makes
  the shopping list with the quantities. **Preparing for another character** (a mule buying for
  your main): at the mailbox, "Send to <name>" lists what it needs; you check it and click Send.
  **Craft or buy:** while preparing, hover a consumable in the tracker to see what its reagents cost against its own price, and
  which is cheaper. Click it at the auction house (or "Craft or buy..." in its menu) for a window:
  how many your reagents make (all your characters, with Syndicator), and for a count of your
  choosing what buying costs, what crafting costs, how many crafts it takes, and what you actually
  spend on what you lack. Click the price of buying or crafting to choose, for each consumable.
  For a food, the others giving the same buff are compared beside it, and searched with it. A
  reagent that is made itself (Blackmouth Oil from Oily Blackmouth) counts at the cheaper of
  buying or making it, until you choose: the hammer crafts it, the coin buys it, at the end of
  its line. What you spend, what you can make and the searches follow.
- **Bank and mail window.** At the bank or the mailbox, a window beside it takes what a preset is
  missing and puts away what is past the count to keep: into the bank, or into a mail to your bank
  alt. It also tells which character holds the rest. Before any mail, a summary: to whom, what, the
  postage. One click sends them all, after a confirmation when the recipient is neither one of your
  characters nor a favorite. Nothing is sent without that click.
- **WoWSims setups.** Start a preset from what [WoWSims Forever](https://github.com/wowsims/forever)
  sets up for your spec, or import a WoWSims export.
- **Stacking rules.** The editor tells what each consumable really adds: elixirs that do not
  stack, a stat already given by another one or by a raid buff.
- **Sharing.** Put a preset in the chat as a link: those with the addon click it to import it.
- **English and French.**

## Install

**With the CurseForge app** (easiest, updates by itself): search for **Prepared: Consumables & Rebuff**
in your Forever installation, or open [its page](https://www.curseforge.com/wow/addons/prepared-consumables).

**By hand:**

1. Download `Prepared-<version>.zip` from the latest [release](../../releases) (not "Source code": its folder has another name and the game does not load it).
2. Unzip it into `World of Warcraft\_forever_\Interface\AddOns` (it makes a `Prepared` folder).
3. Restart the game completely (a `/reload` is not enough for a new addon).

Then type `/prep`, or click the minimap button. Its right-click opens a menu: Settings, tracker, Show next
consumable, Lock tracker, Click through tracker, light mode, Prepare, the Bank or Mail window while one is open.

Optional: [Auctionator](https://www.curseforge.com/wow/addons/auctionator) (shopping lists),
EllesmereUI (its look for the windows), BugSack + BugGrabber (to report errors).

## Commands

| Command | What it does |
| --- | --- |
| `/prep` (or `/prep options`) | Opens the window (presets, raid buffs, settings) |
| `/prep shop` | Starts or stops preparing the selected preset |
| `/prep bank` (or `/prep mail`) | Opens the Bank or Mail window, at the bank or the mailbox |
| `/prep force <name>` / `/prep auto` | Forces a preset everywhere / back to automatic |
| `/prep light` | Turns the active preset's light mode on or off |
| `/prep hide` / `/prep show` | Hides or shows the tracker and the rebuff button |
| `/prep button` | Switches between the rebuff button and the tracker highlight on this character |
| `/prep minimap` (or `/prep mmb`) | Hides or shows the minimap button |
| `/prep rename <old name>` | After a character rename: its presets and data follow |
| `/prep forget <name>` | Forgets a deleted character |
| `/prep check` | Compares what the addon knows of your bags, bank and mail with the game |
| `/prep status` | The active preset, and where you are |
| `/prep about` | The version, and where to report bugs and ideas |
| `/prep help` | Lists all the commands |

## Reporting a bug

Open an [issue](../../issues) with what you did, what you expected and what happened. With
BugSack installed, paste the error it shows. Screenshots help.

## Credits

- Consumable data, spec setups and stacking rules: [WoWSims Forever](https://github.com/wowsims/forever)
  (MIT license).
- Recipes (reagents of the crafted consumables): [Wowhead's WoW Forever database](https://www.wowhead.com/forever).
- Libraries: LibStub, CallbackHandler-1.0, LibDataBroker-1.1, LibDBIcon-1.0.
- How it works in detail, for the curious and for contributors: [docs/DETAILS.md](docs/DETAILS.md).

## License

[MIT](LICENSE) © Malström
