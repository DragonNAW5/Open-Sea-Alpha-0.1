extends RefCounted

const METRE = 13.0
const BOSS_ARENA_HALF := Vector2(840,600)
const BOSS_IDS = ["clack", "gulp", "ink", "dutchman", "ironjaw", "ouroboros", "leviathan", "baron", "cthulu"]
const BOSS_POSTERS = {
	"dutchman":"Her crew draws no breath, and her captain never loses a soul he can reclaim.",
	"ironjaw":"A thousand harpoons have pierced his hide. Not one has convinced him to retreat.",
	"ouroboros":"There is no edge of the world. There is only the creature that coils around it.",
	"leviathan":"The sea does not always drown its victims. Sometimes, it drinks them.",
	"cthulu":"He was sleeping before the first ship was built. We should have let him dream.",
	"clack":"The tide remembers the sound of his claws.",
	"gulp":"No sailor laughs at the yellow shape on the horizon.",
	"ink":"No chart marks the waters where his fleet disappeared.",
	"baron":"Some say the sea is his throne. Others say it is his prison."
}
const CARD_NAMES = {
	"flame":"Flamethrower", "boomerang":"Boomerang", "arms":"Small Arms",
	"buoy":"Powder Buoy", "planks":"Spare Planks", "rate":"Fire Rate",
	"size":"Projectile Size", "speed":"Ship Speed", "turn":"Turning", "hull":"Hull",
	"firewheel":"Firewheel", "storm_born":"Storm Born",
	"explosive":"Powder Keg Rounds", "stun_harpoon":"Stun Harpoon", "chain":"Chain Shot",
	"magazine":"Magazine Fire", "iron":"Iron Plating", "repair":"Emergency Repairs", "point_blank":"Point-Blank Volley",
	"medallion":"Medallion", "burst":"Coup De Burst", "pickup_range":"Pickup Range",
	"sea_legs":"Sea Legs", "lightning":"Lightning Augment"
}
const CARD_TEXT = {
	"flame":"Each cannon releases a cone of fire. The spray gains 5 damage per second each tier.",
	"boomerang":"Large boomerangs orbit the hull, deal 12 damage, and push enemies on contact.",
	"arms":"The crew continuously damages every enemy within range of the hull.",
	"buoy":"Drop contact mines in your wake. Each one bursts in a small area.",
	"planks":"Blocks one damaging hit, then rebuilds.",
	"rate":"10% reduction to fire rate",
	"size":"Doubles shot size, Powder Buoy blast radius, and lightning thickness per pick. Boomerangs gain 75% of their base size and orbit farther out per pick.",
	"speed":"Top speed +15% per pick.",
	"turn":"Turn speed +8% per pick.",
	"hull":"Maximum hull +25% per pick. Repairs the hull gained.",
	"firewheel":"Cannons launch flaming wheels that sweep out and spiral home. Each wheel deals 50 damage per enemy hit and sets it ablaze.",
	"storm_born":"Every 0.5 s, lightning strikes all enemies within 20 m for 50 damage each. Each strike can jump once to the nearest other enemy within 10 m.",
	"explosive":"Mortar shells blast a wider area with each tier.",
	"stun_harpoon":"Mounted harpoons pin longer and deal more damage over 3 s.",
	"chain":"Each cannon independently fires slowing chains at twice its cannon-fire frequency.",
	"magazine":"Burning enemies explode when sunk and spread fire.",
	"iron":"Reduce incoming hit damage by 5 per pick.",
	"repair":"Gain 5 maximum hull and restore half of maximum hull.",
	"point_blank":"Weapons and Small Arms deal 25% more damage per pick within 8 m.",
	"medallion":"Gain 20% more XP per pick from all sources.",
	"burst":"Press Space for a burst at 5× movement speed. Duration increases by 0.5 s per tier.",
	"pickup_range":"Collect XP orbs and power-ups from 25% farther away per pick.",
	"sea_legs":"Slows are 10% weaker and stuns are 10% shorter per pick.",
	"lightning":"Replaces cannonballs with lightning. Each hit can arc to one untouched enemy within 10 m. Damage halves each jump. Doubles base cannon reload time."
}
const OBJECTS = ["flame", "boomerang", "arms", "buoy", "planks", "explosive", "stun_harpoon", "chain", "magazine", "burst", "lightning"]
const STATS = ["rate", "size", "speed", "turn", "hull", "iron", "repair", "point_blank", "medallion", "pickup_range", "sea_legs"]
const POWERUPS = ["magnet","clock","shield","bullet","repair_crate","xp_cache"]
const WEAPONS = ["cannon","harpoon","mortar","tesla"]
const RECIPES = {
	"firewheel":{"flame":4, "boomerang":4},
	"storm_born":{"lightning":4, "arms":4},
}
const FLAME_RANGE = [7.0, 8.0, 9.0, 10.0]
const FLAME_TIME = [1.0, 1.5, 2.0, 2.5]
const FLAME_DPS = [16, 21, 26, 31]
const ORBIT_TIME = [2.6, 2.35, 2.1, 1.85]
const BOOMERANG_DAMAGE = 12.0
const ARMS_RANGE = [4.0, 6.0, 8.0, 10.0]
const ARMS_DPS = [4, 8, 16, 32]
const BUOY_TIME = [6.0, 5.0, 4.0, 3.0]
const BUOY_RADIUS = [4.0, 5.0, 6.0, 7.0]
const PLANK_TIME = [15.0, 10.0, 8.0, 6.0]
const MORTAR_RADIUS = [7.0, 10.0, 13.0, 16.0]
const HARPOON_DOT = [0.30, 0.50, 0.75, 1.00]
const CHAIN_SLOW = [0.25, 0.50, 0.75, 1.00]
const MAGAZINE_RADIUS = [3.5, 6.0, 9.0, 12.0]
const FIRE_RATE_MULTIPLIER = 0.90
const SHIP_SPEED_PER_PICK = 0.15
const HULL_PER_PICK = 0.25
const IRON_PER_PICK = 5.0
const REPAIRS_HULL = 5.0
const REPAIRS_FRACTION = 0.50
const POINT_BLANK_PER_PICK = 0.25
const FIREWHEEL_DAMAGE = 50.0
const STORM_BORN_RANGE = 20.0
const STORM_BORN_INTERVAL = 0.50
const STORM_BORN_DAMAGE = 50.0
const LIGHTNING_JUMP_RANGE = 10.0
const BURST_COOLDOWN = 8.0

const GLOBAL_UPGRADES = {
	"spawn":{"name":"Enemy Spawn Rate","cost":55,"step":0.10,"text":"+10% enemy arrivals per level."},
	"score":{"name":"Score Multiplier","cost":70,"step":0.10,"text":"+10% Shipyard Points per level. Enemies also gain +10% hull and +5% damage."},
	"xp":{"name":"XP Gain","cost":65,"step":0.05,"text":"+5% XP from every source per level."},
	"powerups":{"name":"Power-up Spawn Rate","cost":85,"step":0.02,"text":"+2 percentage points per level for standard power-ups to drop from enemies. Every full 100% yields a guaranteed drop."},
	"lucky_coin":{"name":"Lucky Coin","cost":75,"step":1.0,"text":"A leprechaun's gold coin. Each coin you own gives you one card-draft reroll per voyage."},
}
const CREW_RARITY = {
	"Common":{"efficiency":1.00,"cost":35,"color":Color("#dae6e8")},
	"Uncommon":{"efficiency":1.20,"cost":65,"color":Color("#85e0a6")},
	"Rare":{"efficiency":1.45,"cost":110,"color":Color("#83beff")},
	"Epic":{"efficiency":1.75,"cost":175,"color":Color("#c4a8ff")},
	"Legendary":{"efficiency":2.10,"cost":285,"color":Color("#ffcf75")}
}
const CREW_SPECIALTIES = {
	"general":"Deckhand", "sail":"Sailhand", "rudder":"Helmsman", "cannon":"Cannon Gunner",
	"harpoon":"Harpooner", "mortar":"Mortar Gunner", "tesla":"Coilwright", "hull":"Shipwright"
}
const STATIONS = {
	"sail":{"name":"Sail","bonus":"+2.5% ship speed per effective crew."},
	"rudder":{"name":"Rudder","bonus":"+0.15 rad/s turn speed per effective crew."},
	"cannon":{"name":"Cannon","bonus":"×0.95 reload time per effective crew."},
	"harpoon":{"name":"Harpoon","bonus":"×0.95 reload time per effective crew."},
	"mortar":{"name":"Mortar","bonus":"×0.95 reload time per effective crew."},
	"tesla":{"name":"Tesla Tower","bonus":"×0.95 recharge time per effective crew."},
	"hull":{"name":"Hull","bonus":"+8 hull and +0.25 damage reduction per effective crew."}
}
const CAPTAINS = {
	"balanced":{"name":"All-Rounder","text":"Standard starting stats."},
	"navigator":{"name":"Navigator","text":"+10% movement speed and +15% turn speed.","speed":1.10,"turn":1.15},
	"gunner":{"name":"Gunner","text":"+15% mounted weapon damage and −10% reload time.","damage":1.15,"reload":0.90},
	"quartermaster":{"name":"Quartermaster","text":"+20% max hull and 1 damage reduction.","hull":1.20,"armor":1.0},
	"scholar":{"name":"Scholar","text":"+15% XP gain from all sources.","xp":1.15}
}

const MODULES = {
	"cannon":{"name":"Cannon","cost":55,"description":"10 damage, 2.0 s reload, 20 m range at Mk I."},
	"sail":{"name":"Sail","cost":40,"description":"+30 px/s at Mk I. Additional sails stack."},
	"rudder":{"name":"Rudder","cost":40,"description":"+0.55 rad/s turning at Mk I."},
	"harpoon":{"name":"Harpoon","cost":75,"description":"Pins enemies briefly and applies damage over time."},
	"mortar":{"name":"Mortar","cost":105,"description":"Lobs explosive rounds into groups."},
	"tesla":{"name":"Tesla Tower","cost":145,"description":"40 damage · 6.0 s recharge · 18 m range · 360° targeting. Upgrades shorten recharge."},
}
const ENEMIES = {
	"spirit":{"name":"Spirit","type":"Undead","hp":15.0,"damage":6.0,"speed":169.0,"radius":14.0,"wind":0.0,"attack":"contact","text":"A restless sailor that passes through islands. Its cyan glow turns violet on elite spirits."},
	"shark":{"name":"Shark","type":"Sea Creature","hp":45.0,"damage":18.0,"speed":130.0,"radius":24.0,"wind":0.45,"attack":"orbit","text":"Circles once before charging at 22 m/s."},
	"scuttle_crab":{"name":"Scuttle Crab","type":"Sea Creature","hp":26.0,"damage":9.0,"speed":92.0,"radius":17.0,"wind":0.65,"attack":"ram","text":"Sidesteps and raises a claw before a short, straight lunge."},
	"gull_skimmer":{"name":"Gull Skimmer","type":"Seabird","hp":24.0,"damage":9.0,"speed":146.0,"radius":16.0,"wind":0.95,"attack":"dive","text":"Its shadow tracks your ship, then stops just before the dive."},
	"inkspitter":{"name":"Inkspitter","type":"Sea Creature","hp":46.0,"damage":10.0,"speed":76.0,"radius":21.0,"wind":0.85,"attack":"ink","text":"Lobs a marked ink shot that leaves a temporary slowing slick."},
	"lantern_wraith":{"name":"Lantern Wraith","type":"Undead","hp":38.0,"damage":4.0,"speed":111.0,"radius":18.0,"wind":0.0,"attack":"support","text":"Tethers to one nearby ghost ship and makes it reload faster."},
	"ghost_schooner":{"name":"Ghost Schooner","type":"Undead Vessel","hp":61.0,"damage":9.0,"speed":89.0,"radius":26.0,"wind":0.85,"attack":"gun","shots":3,"text":"A spectral schooner with a telegraphed three-shot broadside."},
	"ghost_brig":{"name":"Ghost Brig","type":"Undead Vessel","hp":88.0,"damage":11.0,"speed":76.0,"radius":29.0,"wind":0.90,"attack":"gun","shots":4,"text":"Watch the glowing gunports for its four-shot broadside."},
	"ironback_shark":{"name":"Ironback Shark","type":"Sea Creature","hp":70.0,"damage":16.0,"speed":112.0,"radius":27.0,"wind":0.65,"attack":"orbit","text":"Its reinforced nose absorbs damage. Bait its charge and fire into its flank."},
	"wake_eel":{"name":"Wake Eel","type":"Sea Creature","hp":42.0,"damage":9.0,"speed":117.0,"radius":19.0,"wind":0.75,"attack":"wake","text":"Slips forward and leaves a short, fading wake that slows ships crossing it."},
	"undertow_buoy":{"name":"Undertow Buoy","type":"Hazard","hp":35.0,"damage":0.0,"speed":0.0,"radius":19.0,"wind":0.90,"attack":"undertow","text":"Shoot the buoy or sail beyond the marked ripples before it pulls you in."},
	"breakwater_cutter":{"name":"Breakwater Cutter","type":"Ship","hp":107.0,"damage":10.0,"speed":73.0,"radius":30.0,"wind":0.85,"attack":"broadside","shots":3,"text":"Watch for a close-range broadside that pushes your ship sideways."},
	"abyss_eye":{"name":"Abyss Eye","type":"Eldritch","hp":43.0,"damage":17.0,"speed":0.0,"radius":21.0,"wind":1.0,"attack":"gaze","text":"Marks a narrow lane, then fires along it. Steer across the lane before the beam."},
	"dutchman":{"name":"Dutchman","type":"Undead Vessel","hp":575.0,"damage":19.0,"speed":55.0,"radius":113.0,"wind":0.85,"attack":"boss","text":"Ghostly galleon commanded by Davy Jones."},
	"ironjaw":{"name":"General IronJaw","type":"Sea Creature","hp":620.0,"damage":22.0,"speed":85.0,"radius":115.0,"wind":0.85,"attack":"boss","text":"The sea's relentless iron-jawed hunter."},
	"ouroboros":{"name":"Ouroboros","type":"Sea Creature","hp":740.0,"damage":22.0,"speed":60.0,"radius":45.0,"wind":0.0,"attack":"boss","text":"An ancient serpent. Floating kegs may be its undoing."},
	"leviathan":{"name":"Leviathan","type":"Abomination","hp":760.0,"damage":23.0,"speed":0.0,"radius":135.0,"wind":0.0,"attack":"boss","text":"An abyssal whirlpool. Attack while it draws water in."},
	"cthulu":{"name":"Commadore Cthulu","type":"Eldritch","hp":1050.0,"damage":26.0,"speed":45.0,"radius":130.0,"wind":0.85,"attack":"boss","text":"Three phases of escalating terror; enrages below 25% hull."},
	"row":{"name":"Rowboat","type":"Ship","hp":20.0,"damage":8.0,"speed":80.0,"radius":16.0,"wind":0.7,"attack":"ram","text":"Raises both oars, then rams along a straight line."},
	"fish":{"name":"Dartfish","type":"Sea Creature","hp":10.0,"damage":5.0,"speed":116.0,"radius":12.0,"wind":0.45,"attack":"ram","text":"A sharp wake warns of a straight lunge."},
	"sail":{"name":"Sailboat","type":"Ship","hp":35.0,"damage":9.0,"speed":77.0,"radius":19.0,"wind":0.65,"attack":"gun","text":"Tracks your position, fires one aimed shot, and reloads."},
	"school":{"name":"Fish School","type":"Sea Creature","hp":45.0,"damage":12.0,"speed":105.0,"radius":27.0,"wind":0.65,"attack":"ram","text":"A wedge of fins telegraphs a wide rush."},
	"schooner":{"name":"Schooner","type":"Ship","hp":67.0,"damage":9.0,"speed":85.0,"radius":26.0,"wind":0.85,"attack":"gun","shots":3,"text":"Telegraphs a three-shot broadside."},
	"bubble":{"name":"Bubbleback","type":"Sea Creature","hp":55.0,"damage":16.0,"speed":82.0,"radius":24.0,"wind":0.95,"attack":"surface","text":"Surfaces in a pale ring of bubbles. Shoot it as it emerges."},
	"brig":{"name":"Gun Brig","type":"Ship","hp":92.0,"damage":12.0,"speed":72.0,"radius":30.0,"wind":0.95,"attack":"gun","shots":4,"text":"Opens its gunports before firing a heavy broadside."},
	"fort_ship":{"name":"Fort Ship","type":"Ship","hp":140.0,"damage":22.0,"speed":50.0,"radius":34.0,"wind":1.05,"attack":"gun","text":"A heavy bow shot and an exposed stern."},
	"monster":{"name":"Great Shellback","type":"Sea Creature","hp":130.0,"damage":22.0,"speed":77.0,"radius":35.0,"wind":1.1,"attack":"surface","text":"Bubbles warn of a broad surfacing attack."},
	"wave_small":{"name":"Small Rogue Wave","type":"Hazard","hp":23.0,"damage":9.0,"speed":108.0,"radius":20.0,"wind":0.55,"attack":"ram","text":"Curves toward you, crests, and surges. Its crest can be shot."},
	"wave_mid":{"name":"Medium Rogue Wave","type":"Hazard","hp":44.0,"damage":14.0,"speed":96.0,"radius":31.0,"wind":0.75,"attack":"ram","text":"A wide, destructible surge that shoves your ship."},
	"wave_big":{"name":"Large Rogue Wave","type":"Hazard","hp":83.0,"damage":22.0,"speed":83.0,"radius":43.0,"wind":1.1,"attack":"ram","text":"Tracks slowly before committing to a wide straight surge."},
	"trap":{"name":"Kraken Trap","type":"Hazard","hp":45.0,"damage":5.0,"speed":0.0,"radius":20.0,"wind":0.85,"attack":"grab","text":"Dark bubbles precede a grab. Break the tentacle to end its slow and damage."},
	"kraken":{"name":"Giant Kraken Trap","type":"Hazard","hp":88.0,"damage":8.0,"speed":0.0,"radius":30.0,"wind":1.0,"attack":"grab","text":"A bigger grab with stronger damage over time. Steering and firing remain available."},
	"outpost":{"name":"Defended Outpost","type":"Fort","hp":40.0,"damage":9.0,"speed":0.0,"radius":30.0,"wind":0.55,"attack":"fort","guns":2,"text":"Two cannons. The last cannon cleared pays one kill and drops a power-up."},
	"island_fort":{"name":"Fortified Island","type":"Fort","hp":65.0,"damage":12.0,"speed":0.0,"radius":58.0,"wind":0.75,"attack":"fort","guns":3,"text":"Three shore batteries and an open approach. Clear every battery to claim its power-up."},
	"port":{"name":"Heavy Port","type":"Fort","hp":90.0,"damage":15.0,"speed":19.0,"radius":48.0,"wind":0.85,"attack":"fort","guns":2,"text":"A slow square rock dock. Clear both guns to claim its power-up."},
	"clack":{"name":"Captain Clack","type":"Sea Creature","hp":340.0,"damage":18.0,"speed":58.0,"radius":106.0,"wind":1.2,"attack":"boss","text":"A giant crab that snips, throws and bounces."},
	"gulp":{"name":"Moby Duck","type":"Sea Creature","hp":525.0,"damage":15.0,"speed":66.0,"radius":110.0,"wind":1.05,"attack":"boss","text":"A colossal duck that charges, swallows and spits fire."},
	"ink":{"name":"Admiral Ink","type":"Sea Creature","hp":780.0,"damage":20.0,"speed":58.0,"radius":114.0,"wind":1.15,"attack":"boss","text":"Throws four ink balls, grabs and throws vessels, and thrashes the surrounding sea."},
	"baron":{"name":"The Barnacle Baron","type":"Sea Creature","hp":1040.0,"damage":27.0,"speed":65.0,"radius":130.0,"wind":1.45,"attack":"boss","text":"Charges a devastating beam, breaches with three pushing waves, and dashes to pin vessels against the arena wall."},
}
const POOLS = [
	["row","row","fish","fish"],
	["row","fish","sail","sail","school","wave_small","outpost","spirit","shark"],
	["row","fish","school","sail","schooner","bubble","brig","wave_mid","trap","outpost","spirit","shark"],
	["row","school","schooner","bubble","brig","fort_ship","monster","wave_big","kraken","port","island_fort","spirit","shark"]
]
const BOSS_FLEETS = {
	"clack":{"common":["row","row","fish","wave_small"],"signature":"scuttle_crab"},
	"gulp":{"common":["fish","school","sail","school"],"signature":"gull_skimmer"},
	"ink":{"common":["bubble","trap","bubble","kraken"],"signature":"inkspitter"},
	"dutchman":{"common":["spirit","ghost_schooner","spirit","ghost_brig"],"signature":"lantern_wraith"},
	"ironjaw":{"common":["shark","school","shark","fish"],"signature":"ironback_shark"},
	"ouroboros":{"common":["fish","school","monster","school"],"signature":"wake_eel"},
	"leviathan":{"common":["wave_mid","wave_big","bubble","wave_mid"],"signature":"undertow_buoy"},
	"baron":{"common":["fort_ship","monster","wave_big","fort_ship"],"signature":"breakwater_cutter"},
	"cthulu":{"common":["spirit","kraken","spirit","trap"],"signature":"abyss_eye"},
}

static func xp_per_kill(step: int) -> float:
	var early = [1.0,1.5,2.5,3.5,5.0,7.5,10.0]
	if step < early.size():
		return early[step]
	var xp := 10.0
	for index in range(6,step):
		xp = floor(minf(xp * 1.5,1e250))
		if xp>=1e250: break
	return xp

static func tier_stats(id: String, tier: int) -> String:
	var i = clampi(tier,1,4)-1
	match id:
		"flame": return "%s m range · %s s spray · %d damage/s" % [FLAME_RANGE[i],FLAME_TIME[i],FLAME_DPS[i]]
		"boomerang": return "%d boomerangs · %s s per orbit · %d damage per contact" % [i+1,ORBIT_TIME[i],int(BOOMERANG_DAMAGE)]
		"arms": return "%s m from hull · %s damage/s · continuous" % [ARMS_RANGE[i],ARMS_DPS[i]]
		"buoy": return "%s s per buoy · %s m blast · %d damage" % [BUOY_TIME[i],BUOY_RADIUS[i],18+6*i]
		"planks": return "Blocks 1 hit · %s s rebuild" % PLANK_TIME[i]
		"explosive": return "%s m mortar blast radius" % MORTAR_RADIUS[i]
		"stun_harpoon": return "%.2f s pin · %d%% of hit damage per second" % [0.95+0.35*i,roundi(HARPOON_DOT[i]*100.0)]
		"chain": return "%d%% slow for %.1f s · half cannon damage" % [roundi(CHAIN_SLOW[i]*100.0),1.5+i*0.5]
		"magazine": return "%s m blast · %d damage · spreads fire" % [MAGAZINE_RADIUS[i],14+6*i]
		"burst": return "5× speed for %.1f s · %.0f s cooldown after use" % [burst_duration(tier),BURST_COOLDOWN]
		"lightning": return "%d jump stages · up to %d distinct enemies" % [i+1,i+2]
	return CARD_TEXT.get(id,"")

static func burst_duration(tier: int) -> float:
	return 1.0+0.5*(clampi(tier,1,4)-1)
