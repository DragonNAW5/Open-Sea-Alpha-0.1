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

Medallion grants +20% XP per pick. Pickup Range adds 25% of the starting pickup radius per pick. Projectile Size doubles shot size, Powder Buoy blast radius, and lightning thickness per pick. Each pick adds 75% of base Boomerang size and moves its orbit about 1.85 m farther from the ship. Sea Legs makes slows 10% weaker and stuns 10% shorter per pick. Coup De Burst applies 5× movement speed for 1 to 2.5 seconds, gaining 0.5 seconds per tier. Its 8-second cooldown begins when the burst ends.

The wave clock scales enemies and kill XP every 45 seconds. Bosses enter at 90-second marks and pause the wave clock until defeated. Clear Captain Clack, two different randomly selected middle bosses, and The Barnacle Baron to unlock Endless. Endless shuffles the nine-boss roster each cycle. Finishing a voyage by winning, sinking, or returning to port pays the earned Shipyard Points.

Clearing a fort pays one regular kill and drops a power-up. A Magnet pulls pickups already in the world. Clocks add 3 seconds of enemy freeze. Shield refreshes to 5 seconds. Bullet refreshes to 10 seconds of 5× damage and projectile speed. Repair Crates restore 25% of maximum hull. XP Caches give six current-wave enemy kills' worth of XP, with a minimum of 10 before XP modifiers.

Fusion pickups drop only with at least one Tier IV Object equipped. Bosses then have a 50% drop chance and regular enemies have a 0.15% chance. Collect a pickup to fuse immediately. With several possible recipes, choose one before play resumes. A pickup is spent when collected without a valid recipe. Firewheel combines Flamethrower IV and Boomerang IV. Storm Born combines Lightning Augment IV and Small Arms IV.

Tesla Tower is a 360° shipyard weapon that deals 40 damage to a single enemy within 18 m, with a 6 s recharge at Mk I. Each module level adds 8% of the base recharge rate. Lightning Augment replaces cannonballs with bolts within the fitted cannon’s firing lane. Each tier adds one chain hop, with a maximum of 2, 3, 4, or 5 distinct targets per shot. Doubles the base cannon reload time. Each hop needs a target within 10 m and deals half its parent bolt’s damage.

## Shipyard and Compendium

The starter hull has four deck slots, a sail, two cannons, and two Common crew. The Shipyard has five tabs.

- **Vessel** shows six mounting zones on the sloop: Bow, Starboard, Stern, Port, Mast, and Shipwheel. Select a zone to see its fitted modules, available modules, and the open slots shared by the whole vessel. Select a mounted module from another zone to move it. To swap two fitted modules, choose the one to swap out in the destination zone, then choose the incoming module. Installing a Storehouse spare over a fitted module sends the old module to the Storehouse and releases its crew to reserve. Use the same panel to upgrade or store fitted modules and assign reserve crew when fitting. Close the panel with **Close** or **Esc**. **Storehouse** sells modules and upgrades spares. Hull reinforcement uses no slot.
- **Global** opens the merchant’s tent. Hover over a counter item to hear what it upgrades. The merchant sells upgrades for enemy spawn rate, the score multiplier and its difficulty increase, XP, and standard power-up drops. Lucky Coin costs 75 points each and adds one card-draft reroll per owned coin at the start of a voyage. XP gains +5% per level. Drops gain +2 percentage points per level, with one guaranteed drop for every full 100%. Each of these modifiers is applied when a voyage begins.
- **Recruit** opens the tavern, with three randomized recruits. Hover over a recruit for their rarity, specialty, and price. A hired recruit’s seat refills and the tavern refreshes after a voyage. Use **Crew Roster** to assign, upgrade, or dismiss crew. The roster holds twice the number of deck slots, with up to two crew per post.
- **Training** shows the crew at their fitted modules. Hover for station details and price, then click to train. Each level adds 10% station effectiveness. A matching crew specialty adds a separate 25% boost.
- **Captain** opens the quarters. Click the desk nameplate to rename the captain and the brass plate above the desk to rename the vessel. Select an outfit to change the captain’s type and voyage bonuses.

Shipyard purchases have no upgrade-level cap. An ongoing voyage keeps the loadout and bonuses it started with. Old saved crew counts convert to Common crew at their assigned posts, and old Sturdier Wood modules convert to slot-free hull bonuses.

The Compendium fills as you encounter enemies and draft cards. Browse unlocked entries by type, card tier reached, and highest voyage level associated with a card. Enemy entries show base stats and distinguish regular enemies, elites, and bosses.

A local save stores your shipyard, unlocks, options, and current voyage. Save & Main Menu creates a resume point. The voyage also checkpoints while you play and when you draft a card.

## Tuning

First-pass combat values, shipyard costs, card effects, and enemy tables are in `scripts/catalog.gd`. Voyage timings, reward logic, and map generation are in `scripts/voyage.gd`. The game is keyboard-and-mouse and uses pixel-art atlases for the sloop, terrain, enemies, cards, and effects.

`scripts/sprite_art.gd` maps enemy types and headings to the atlas. Each enemy type has two rows of 64 × 64 frames, one for normal movement and one for attacks. Each row has eight complete, upright poses in clockwise order starting east. Add future enemies as new rows and select them by heading at draw time.

## Alpha 0.2 local test
All twelve boss moves are in scripts/boss_combat.gd. Chest UI and timed effects are in scripts/powerups.gd. Boss move coefficients, timings not explicitly agreed, arena size, and duck art are provisional. Saves are isolated using a separate application name. Run the included smoke test before exporting.

## Alpha 0.3 Gauntlet prototype
Clack starts the nine-boss Gauntlet, Baron fights fifth, and Cthulu fights ninth. A starting chest grants five levels and each boss grants two. Stage 1 starts at +10% boss HP and damage, increasing linearly.

The uploaded Dev Mode project was used as the base; its existing Dev Mode controls remain. This ZIP contains the complete Godot project. The Shipyard fitting changes were tested in Godot 4.7.2.

## Boss animation update

All nine bosses animate during encounters. Boss sheets use six 256 × 256 frames per row. From top to bottom the rows are idle, windup, three attacks, recovery, hit reaction, and defeat. Cthulu has a sheet for each of his four visual stages. The original portraits are in `assets/boss_art/`, and `tools/build_boss_sheets.gd` rebuilds the sheets.

For Captain Clack’s Bounce and Barnacle Baron’s It’s a Bird?, steer toward the teal arrows as soon as the landing circle appears. The three waves share four gaps and dissipate after 30 metres. Clack damages and pushes with each crest, and the Baron’s crests push. A direct landing can still stun. Cthulu’s Eye Contact and Worldbreaker have fixed ranges, visible on their ground indicators.

Run the portable Windows build by opening **OpenSea.exe**. The Godot project and the Windows build use the same Alpha 0.3 save location as the previous Shipyard patch.

From an imported Godot project, run `godot --headless --path . --script res://scripts/boss_smoke_test.gd` to exercise the boss changes and `godot --headless --path . --script res://scripts/gauntlet_test.gd` to check the encounter order and level rewards.

## Card balance update

Chain Shot fires from each equipped cannon on its own timer at half that cannon's reload interval, deals half the cannon's base damage, and slows enemies for 1.5 to 3 seconds depending on tier. Fire Rate shortens the reload interval by 10% per pick and stacks multiplicatively. Emergency Repairs raises maximum hull by 5 and restores 50% of the new maximum, capped at full hull.

Firewheel deals 50 damage per enemy per flight, launches out to 20 m, and spirals back to the current ship position. Storm Born deals 50 damage to each enemy within 20 m every 0.5 seconds. Each strike can jump once for another 50 damage to the nearest other enemy within 10 m.

Resuming a voyage with Powder Screen restores Small Arms IV and Powder Buoy IV. Resuming with Rolling Broadside also restores Firewheel.

Run `godot --headless --path . --script res://scripts/card_balance_test.gd` to exercise the updated weapon, Object, Fusion, and saved-voyage behavior.

## Enemy fleets and Lucky Coin

In Voyage and Endless, 70% of spawn rolls select the upcoming boss's themed roster and 30% use the general pool. Signature enemies can appear during the final 30 seconds before their boss, with up to two of that signature active. Gauntlet keeps its boss-rush structure. Dutchman, IronJaw, and Cthulu can call themed reinforcements through their existing summon attacks.

Captain Clack introduces Scuttle Crab, Moby Duck introduces Gull Skimmer, Admiral Ink introduces Inkspitter, Dutchman introduces Lantern Wraith and ghost ships, IronJaw introduces Ironback Shark, Ouroboros introduces Wake Eel, Leviathan introduces Undertow Buoy, Barnacle Baron introduces Breakwater Cutter, and Cthulu introduces Abyss Eye.

Boss barricades measure 1,680 by 1,200 world units. Large wave attacks retain their fixed travel limits and sail-through gaps. Off-screen boss windups and charges show an edge arrow. Ouroboros sweeps six lanes through the larger arena. Its animated head faces down the active lane, and the scaled body is drawn along the same trail used by its collision.

Buy Lucky Coins in Shipyard → Global. Each costs 75 Shipyard Points and supplies one reroll at the start of each new voyage. Reroll Cards changes the current level-up offers and uses one charge. Use multiple charges on one draft or spread them across levels. The button shows the charges left. Saved voyages keep their exact remaining charges and the refreshed offers.

Run `godot --headless --path . --script res://scripts/enemy_fleet_test.gd` to exercise purchases, rerolls, save and resume, enemy rosters, and arena geometry.
