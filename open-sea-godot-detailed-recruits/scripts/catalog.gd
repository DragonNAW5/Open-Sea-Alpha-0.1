extends RefCounted

const METRE = 13.0
const BOSS_IDS = ["clack", "gulp", "ink", "baron"]
const BOSS_POSTERS = {
	"clack":"The tide remembers the sound of his claws.",
	"gulp":"No sailor laughs at the yellow shape on the horizon.",
	"ink":"No chart marks the waters where his fleet disappeared.",
	"baron":"Some say the sea is his throne. Others say it is his prison."
}
const CARD_NAMES = {
	"flame":"Flamethrower", "boomerang":"Boomerang", "arms":"Small Arms",
	"buoy":"Powder Buoy", "planks":"Spare Planks", "rate":"Fire Rate",
	"size":"Projectile Size", "speed":"Ship Speed", "turn":"Turning", "hull":"Hull",
	"firewheel":"Firewheel", "screen":"Powder Screen", "rolling":"Rolling Broadside",
	"explosive":"Powder Keg Rounds", "stun_harpoon":"Stun Harpoon", "chain":"Chain Shot",
	"magazine":"Magazine Fire", "iron":"Iron Plating", "repair":"Emergency Repairs", "point_blank":"Point-Blank Volley",
	"medallion":"Medallion", "burst":"Coup De Burst", "pickup_range":"Pickup Range",
	"sea_legs":"Sea Legs", "lightning":"Lightning Augment"
}
const CARD_TEXT = {
	"flame":"Each cannon releases a cone of fire when it fires.",
	"boomerang":"Boomerangs orbit the hull and hit enemies they touch.",
	"arms":"The crew continuously damages every enemy within range of the hull.",
	"buoy":"Drop contact mines in your wake. Each one bursts in a small area.",
	"planks":"Blocks one damaging hit, then rebuilds.",
	"rate":"Weapon cooldown ×0.95 per pick, after crew bonuses.",
	"size":"Projectile size and collision radius +50% of base size per pick.",
	"speed":"Top speed +5% per pick.",
	"turn":"Turn speed +8% per pick.",
	"hull":"Maximum hull +10% per pick. Repairs the hull gained.",
	"firewheel":"Cannons launch flaming boomerangs. Each cannon can keep one in play.",
	"screen":"The crew's aura damages nearby enemies and ignites buoys when enemies enter its reach.",
	"rolling":"Flaming boomerangs can detonate your buoys, spreading fire into nearby enemies.",
	"explosive":"Mortar shells blast a wider area with each tier.",
	"stun_harpoon":"Mounted harpoons pin enemies for longer.",
	"chain":"Cannon hits briefly slow an enemy's movement.",
	"magazine":"Burning enemies explode when sunk and spread fire.",
	"iron":"Reduce incoming hit damage by 2 per pick.",
	"repair":"Repair 20 hull and increase maximum hull by 5 per pick.",
	"point_blank":"Weapons deal 15% more damage per pick within 8 m.",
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
	"screen":{"arms":4, "buoy":4},
	"rolling":{"firewheel":1, "screen":1}
}
const FLAME_RANGE = [7.0, 8.0, 9.0, 10.0]
const FLAME_TIME = [1.0, 1.5, 2.0, 2.5]
const ORBIT_TIME = [3.0, 2.7, 2.4, 2.1]
const ARMS_RANGE = [3.5, 4.0, 4.5, 5.0]
const ARMS_DPS = [2.0, 3.0, 4.0, 5.0]
const BUOY_TIME = [8.0, 7.0, 6.0, 5.0]
const BUOY_RADIUS = [49.0, 49.0, 62.0, 77.0]
const PLANK_TIME = [30.0, 25.0, 20.0, 15.0]
const BURST_COOLDOWN = 8.0

const GLOBAL_UPGRADES = {
	"spawn":{"name":"Enemy Spawn Rate","cost":55,"step":0.10,"text":"+10% enemy arrivals per level."},
	"score":{"name":"Score Multiplier","cost":70,"step":0.10,"text":"+10% Shipyard Points per level. Enemies also gain +10% hull and +5% damage."},
	"xp":{"name":"XP Gain","cost":65,"step":0.05,"text":"+5% XP from every source per level."},
	"powerups":{"name":"Power-up Spawn Rate","cost":85,"step":0.02,"text":"+2 percentage points per level for standard power-ups to drop from enemies. Every full 100% yields a guaranteed drop."}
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
	["row","fish","sail","sail","school","wave_small","outpost"],
	["row","fish","school","sail","schooner","bubble","brig","wave_mid","trap","outpost"],
	["row","school","schooner","bubble","brig","fort_ship","monster","wave_big","kraken","port","island_fort"]
]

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
		"flame": return "%s m range · %s s spray" % [FLAME_RANGE[i],FLAME_TIME[i]]
		"boomerang": return "%d boomerangs · %s s per orbit · 8 damage per contact" % [i+1,ORBIT_TIME[i]]
		"arms": return "%s m from hull · %s damage/s · continuous" % [ARMS_RANGE[i],ARMS_DPS[i]]
		"buoy": return "%s s per buoy · %.1f m blast · %d damage" % [BUOY_TIME[i],BUOY_RADIUS[i]/METRE,18+6*i]
		"planks": return "Blocks 1 hit · %s s rebuild" % PLANK_TIME[i]
		"explosive": return "%.1f m mortar blast radius" % [(78.0+12.0*(i+1))/METRE]
		"stun_harpoon": return "%.2f s pin on harpoon hit" % (0.95+0.35*i)
		"chain": return "%d%% slow for %.1f s" % [24+8*i,1.5+i*0.5]
		"magazine": return "%.1f m blast · %d damage · spreads fire" % [(42.0+10*i)/METRE,14+6*i]
		"burst": return "5× speed for %.1f s · %.0f s cooldown after use" % [burst_duration(tier),BURST_COOLDOWN]
		"lightning": return "%d jump stages · up to %d distinct enemies" % [i+1,i+2]
	return CARD_TEXT.get(id,"")

static func burst_duration(tier: int) -> float:
	return 1.0+0.5*(clampi(tier,1,4)-1)
