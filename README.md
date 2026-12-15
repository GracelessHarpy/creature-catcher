# Creature Catcher

A Roblox creature-collecting simulator. Lure wild creatures with bait, catch them,
and show them off on your base, where each one earns cash every second.
Spend cash on better bait, bigger bases and new zones, then rebirth for permanent bonuses.

## Play it in Studio (no setup needed)

1. Open **Roblox Studio** and sign in.
2. Double-click `CreatureCatcher.rbxlx` (or in Studio: **File > Open from File**).
3. Press **Play** (F5). The map builds itself when the game starts.
4. Walk forward into Sunny Meadow, pick a bait at the bottom, and click a creature.
5. Press **Base** to go home, then step on the green pad to collect your cash.

Progress won't save in Studio until step 2 below is done. That's normal.

## Publish it

1. **File > Publish to Roblox**, create a new game, name it.
2. **Home > Game Settings > Security**: turn on **Enable Studio Access to API Services** (lets saving work in Studio).
3. In Game Settings, set it to **Public** when you're ready for players.

## Turn on monetization

1. On [create.roblox.com](https://create.roblox.com), open your game > **Monetization**.
2. Create the passes and products listed in `src/shared/Config/Monetization.luau`
   (2x Cash, Auto Collect, Lucky Hands, VIP; 2x Luck, Cash Pack, Bait Crate).
3. Copy each ID into that file in place of the `0`. Store buttons appear automatically for any ID that isn't 0.

## Where to change things

| What | File |
| --- | --- |
| Creatures (names, income, difficulty, colors) | `src/shared/Config/Creatures.luau` |
| Bait prices and power | `src/shared/Config/Baits.luau` |
| Zone unlock prices | `src/shared/Config/Zones.luau` |
| Starting cash, slots, rebirth cost | `src/shared/Config/GameConfig.luau` |
| Robux passes and products | `src/shared/Config/Monetization.luau` |

## How the code is laid out

- `src/server` : game rules (saving, catching, income, shop, purchases, spawning)
- `src/client` : on-screen UI and click/tap to catch
- `src/shared` : config and helpers used by both

Built with [Rojo](https://rojo.space). To rebuild the place file: `rojo build default.project.json -o CreatureCatcher.rbxlx`.

## Features

- Catch wild creatures with bait across 4 zones (28 creatures, 6 rarities)
- **Variants:** any creature can spawn as Shiny (1 in 25, 2x income), Golden (1 in 150, 5x) or Rainbow (1 in 750, 15x). Tune in `src/shared/Config/Variants.luau`
- **Weekly limited creature:** one special creature per week (new one every Friday, noon Central), 1 in 100 spawns, gone forever after its week. 8 weeks are pre-scheduled in `src/shared/Config/Weekly.luau`; add more before Feb 12, 2027
- **Throw timing bar:** tapping a creature starts a timing bar. Green zone = 1.25x catch chance, gold zone = 2x, miss = 0.6x
- **Goals:** a Goal line always shows the next thing to do, with a cash reward (edit the list in `src/server/Services/QuestService.luau`)
- **Fusion:** 3 of the same creature fuse into the next variant (Normal, Shiny, Golden, Rainbow) from the Shop
- Base that earns cash every second, with upgrades, zone unlocks and rebirths
- **Raids:** hold "Steal" on a creature in another player's base, then run it to your own pad.
  The owner can tag you to stop it. Bases get a shield after a theft, and the Lock button gives a short shield.
- **Daily rewards** with a streak, and **offline earnings** (25% of income, up to 2 hours)
- **Index:** discover every creature in a zone for +10% income forever
- Saving, game passes and boosts

To test raids in Studio, use **Test > Start** with 2 players.

## Planned next

- Real creature models and sounds (creatures are simple shapes for now)
- Limited-time event creatures, friend boosts, a tutorial arrow for new players
