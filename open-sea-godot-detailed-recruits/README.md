# Open Sea

A playable desktop prototype for Godot 4. Tested with Godot 4.7.2 and the Compatibility renderer. The project includes its source, art, and sound generation, with no add-ons required.

## Play

1. Unzip the archive.
2. In the Godot Project Manager, choose **Import** and select the extracted folder's **project.godot**.
3. Open the project and press **F5** to run the game. Select **Start Voyage**, then **Set Sail**.

| Input | Action |
| --- | --- |
| **A / D**, or **Left / Right** | Turn the ship |
| **W / S**, or **Up / Down** | Full sail or slow down. The ship otherwise cruises forward. |
| **J** | Manual fire. Automatic fire is enabled by default when an enemy enters a gun's firing lane. |
| **Space** | Activate Coup De Burst once you draft it |
| **1 / 2 / 3** | Pick a card when the draft is open |
| **Esc** | Pause or go back |

## Voyage

Defeat enemies and sail through mint XP orbs. Each draft offers three distinct cards. The first two slots independently roll a 33% chance to upgrade an equipped Object that is below Tier IV. The third slot draws from all valid options. XP overflows into the next level. Large rewards may queue multiple drafts.

Medallion grants +20% XP per pick. Pickup Range adds 25% of the starting pickup radius per pick. Projectile Size adds 50% of base projectile size per pick. Sea Legs makes slows 10% weaker and stuns 10% shorter per pick. Coup De Burst applies 5× movement speed for 1 to 2.5 seconds, gaining 0.5 seconds per tier. Its 8-second cooldown begins when the burst ends.

The wave clock scales enemies and kill XP every 45 seconds. Bosses enter at 90-second marks and pause the wave clock until defeated. Clear Captain Clack, The Great Gulp, Admiral Ink, and The Barnacle Baron to unlock Endless. Endless loops the boss roster as waves continue scaling. Finishing a voyage by winning, sinking, or returning to port pays the earned Shipyard Points.

Clearing a fort pays one regular kill and drops a power-up. A Magnet pulls pickups already in the world. Clocks add 3 seconds of enemy freeze. Shield refreshes to 5 seconds. Bullet refreshes to 10 seconds of 5× damage and projectile speed. Repair Crates restore 25% of maximum hull. XP Caches give six current-wave enemy kills' worth of XP, with a minimum of 10 before XP modifiers.

Fusion pickups drop only with at least one Tier IV Object equipped. Bosses then have a 50% drop chance and regular enemies have a 0.15% chance. Collect a pickup to fuse immediately. With several possible recipes, choose one before play resumes. A pickup is spent when collected without a valid recipe. Firewheel combines Flamethrower and Boomerang at Tier IV. Powder Screen combines Small Arms and Powder Buoy at Tier IV. Rolling Broadside combines those two Fusions.

Tesla Tower is a 360° shipyard weapon that deals 40 damage to a single enemy within 18 m, with a 5 s recharge at Mk I. Each module level adds 8% of the base recharge rate. Lightning Augment replaces cannonballs with bolts within the fitted cannon’s firing lane. Each tier adds a generation of two branches per hit, with a maximum of 3, 7, 15, or 31 distinct targets per shot. Each hop needs a target within 10 m and deals half its parent bolt’s damage.

## Shipyard and Compendium

The starter hull has four deck slots, a sail, two cannons, and two Common crew. The Shipyard has five tabs.

- **Vessel** shows the sloop rocking with its lower hull in the water. The Dockmaster’s Board shows the fitted count for each deck. Select a brass deck plate, then a slot on the ship to fit a module and assign reserve crew. Use **Storehouse** to buy equipment or upgrade spares. Hull reinforcement uses no slot.
- **Global** opens the merchant’s tent. Hover over a counter item to hear what it upgrades. The merchant sells upgrades for enemy spawn rate, the score multiplier and its difficulty increase, XP, and standard power-up drops. XP gains +5% per level. Drops gain +2 percentage points per level, with one guaranteed drop for every full 100%. Each of these modifiers is applied when a voyage begins.
- **Recruit** opens the tavern, with three randomized recruits. Hover over a recruit for their rarity, specialty, and price. A hired recruit’s seat refills and the tavern refreshes after a voyage. Use **Crew Roster** to assign, upgrade, or dismiss crew. The roster holds twice the number of deck slots, with up to two crew per post.
- **Training** shows the crew at their fitted modules. Hover for station details and price, then click to train. Each level adds 10% station effectiveness. A matching crew specialty adds a separate 25% boost.
- **Captain** opens the quarters. Click the desk nameplate to rename the captain and the brass plate above the desk to rename the vessel. Select an outfit to change the captain’s type and voyage bonuses.

Shipyard purchases have no upgrade-level cap. An ongoing voyage keeps the loadout and bonuses it started with. Old saved crew counts convert to Common crew at their assigned posts, and old Sturdier Wood modules convert to slot-free hull bonuses.

The Compendium fills as you encounter enemies and draft cards. Browse unlocked entries by type, card tier reached, and highest voyage level associated with a card. Enemy entries show base stats and distinguish regular enemies, elites, and bosses.

A local save stores your shipyard, unlocks, options, and current voyage. Save & Main Menu creates a resume point. The voyage also checkpoints while you play and when you draft a card.

## Tuning

First-pass combat values, shipyard costs, card effects, and enemy tables are in `scripts/catalog.gd`. Voyage timings, reward logic, and map generation are in `scripts/voyage.gd`. The game is keyboard-and-mouse and uses pixel-art atlases for the sloop, terrain, enemies, cards, and effects.

`scripts/sprite_art.gd` maps enemy types and headings to the atlas. Each enemy type has two rows of 64 × 64 frames, one for normal movement and one for attacks. Each row has eight complete, upright poses in clockwise order starting east. Add future enemies as new rows and select them by heading at draw time.
