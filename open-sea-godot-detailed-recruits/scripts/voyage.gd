extends Node2D

const Profile = preload("res://scripts/profile.gd")

signal changed
signal draft_requested(offers: Array)
signal fusion_requested(recipes: Array)
signal result_ready(result: Dictionary)
signal sound(kind: String)

const Catalog = preload("res://scripts/catalog.gd")
const Boss = preload("res://scripts/boss_combat.gd")
const Gauntlet = preload("res://scripts/gauntlet.gd")
const NewBoss = preload("res://scripts/new_bosses.gd")
const BossArt = preload("res://scripts/boss_art.gd")
const EnemyArt = preload("res://scripts/enemy_art.gd")
const EnemyFleet = preload("res://scripts/enemy_fleet.gd")
const Power = preload("res://scripts/powerups.gd")
const Art = preload("res://scripts/sprite_art.gd")
const E = Catalog.ENEMIES
const METRE = Catalog.METRE
const BASE_RANGE = 20.0 * METRE
const CARD_BALANCE_VERSION := 1
const BOOMERANG_RADIUS := 18.0
const BOOMERANG_DRAW_SIZE := 48.0
const BOOMERANG_ORBIT_PER_PICK := 24.0
const BOOMERANG_PUSH := 2.0*METRE
const FIREWHEEL_RADIUS := 20.0*METRE
const FIREWHEEL_OUTBOUND := 0.65
const FIREWHEEL_RETURN := 2.55
const CELL = 500
const RANGES = {"cannon":BASE_RANGE,"harpoon":195.0,"mortar":BASE_RANGE,"tesla":18.0*METRE}
const PALETTE = {
	"water":Color("#092d62"),"shadow":Color("#061d45"),"ripple":Color("#18467a"),
	"teal":Color("#85f1e0"),"foam":Color("#d2f9ef"),"orange":Color("#ff974d"),
	"red":Color("#ff7868"),"gold":Color("#ffdc8d"),"navy":Color("#102233")
}

const SHIPS = preload("res://assets/ships.png")
const TERRAIN = preload("res://assets/terrain.png")
const SPRITES = {
	"rock":Rect2(141,235,187,144),
	"rocks":Rect2(512,149,347,274),"wreck":Rect2(986,60,491,421),
	"island":Rect2(81,641,244,264),"island_b":Rect2(418,572,513,389),
	"island_c":Rect2(1011,571,456,407)
}
const TERRAIN_KEYS = ["rock","rocks","wreck","island","island_b","island_c"]
# Longitudinal and lateral coordinates of the deck, with the bow first.
const SLOOP_DECK = [
	Vector2(32,0),Vector2(24,8),Vector2(13,14),Vector2(-4,17),
	Vector2(-19,15),Vector2(-26,10),Vector2(-28,5),Vector2(-28,-5),
	Vector2(-26,-10),Vector2(-19,-15),Vector2(-4,-17),Vector2(13,-14),Vector2(24,-8)
]
const SLOOP_HULL_LAYERS = [
	[6.0,0.95,Color("#07182c")],
	[3.0,0.97,Color("#047c82")],
	[0.0,1.0,Color("#12a9aa")],
	[-2.0,1.04,Color("#efcd88")],
	[-5.0,1.04,Color("#6f402c")],
	[-7.0,1.0,Color("#d79c56")],
	[-7.0,0.85,Color("#9f663c")]
]
# Trace the original sail and pennant in the atlas, leaving its old deck and cannons out.
const SLOOP_SAIL = [
	Vector2(151,58),Vector2(408,58),Vector2(408,277),Vector2(374,286),
	Vector2(365,300),Vector2(339,309),Vector2(300,319),Vector2(273,335),
	Vector2(242,335),Vector2(244,307),Vector2(151,302)
]
const SAIL_MAST_BASE = Vector2(307,333)

var profile
var rng = RandomNumberGenerator.new()
var seed_value := 1
var mode := "Voyage"
var player := Vector2.ZERO
var motion := Vector2.ZERO
var angle := -PI/2.0
var hull := 100.0
var hull_base := 100.0
var hull_slots := 4
var body_radius := 26.0
var handling := 2.45
var speed_base := 118.0
var armor := 0.0
var modules: Array = []
var yard_bonuses: Dictionary = {}
var guns: Array = []
var gun_mounts: Dictionary = {}
var elapsed := 0.0
var wave := 0.0
var boss_count := 0
var next_boss := 90.0
var boss_uid := 0
var bosses_down := 0
var level := 0
var xp := 0.0
var requirement := 10.0
var cards: Dictionary = {}
var offers: Array = []
var draft_count := 0
var lucky_rerolls := 0
var fusion_choices: Array = []
var consumed_cards: Dictionary = {}
var pending_finish := false
var killed := 0
var elites := 0
var subtotal := 0
var normal_spawns := 0
var next_elite := 60
var spawn_in := 0.1
var invincible := 0.0
var clock_time := 0.0
var shield_time := 0.0
var bullet_time := 0.0
var burst_time := 0.0
var burst_wait := 0.0
var stun := 0.0
var plank_rebuild := 0.0
var buoy_wait := 1.5
var storm_born_wait := 0.0
var enemies: Array = []
var boss_hazards: Array = []
var enemy_fields: Array = []
var boss_order: Array = []
var boss_cycle := 0
var gauntlet_started := false
var gauntlet_rest := 0.0
var boss_burn := 0.0
var destroyed_terrain: Dictionary = {}
var chest_reveals: Array = []
var shots: Array = []
var flames: Array = []
var mines: Array = []
var debris: Array = []
var effects: Array = []
var wakes: Array = []
var pickups: Array = []
var terrain: Array = []
var explored: Dictionary = {}
var area := Vector2i(10000,10000)
var id_counter := 1
var halted := false
var ended := false
var autosave_wait := 10.0
var hud_wait := 0.0
var notice := ""
var notice_time := 0.0
var command := {}
var training := false

func initialize(player_profile, voyage_mode: String, resume: Dictionary = {}):
	profile = player_profile
	mode = voyage_mode
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rng.randomize()
	seed_value = rng.randi()
	next_elite = rng.randi_range(50,75)
	modules = profile.outfit()
	yard_bonuses = profile.voyage_bonuses()
	lucky_rerolls = global_level("lucky_coin")
	hull_slots = int(profile.data.slots)
	build_loadout()
	hull = hull_base
	if not resume.is_empty():
		restore(resume)
	else:
		notice = "Sail through the mint XP orbs to draft your first card."
		notice_time = 5.0
		boss_order = Gauntlet.route(mode,rng)
		if mode=="Gauntlet":
			drop("gauntlet_chest",player+Vector2.from_angle(angle)*55.0)
			notice = "GAUNTLET · Collect the chest to draft five upgrades."
	if boss_order.is_empty(): boss_order = Gauntlet.route(mode,rng)
	refresh_map()
	if not fusion_choices.is_empty():
		halted = true
		fusion_requested.emit.call_deferred(fusion_choices)
	elif not offers.is_empty():
		halted = true
		draft_requested.emit.call_deferred(offers)
	changed.emit()

func build_loadout():
	hull_base = 100.0 + maxf(0,hull_slots-4)*5.0 + float(yard_bonuses.get("hull_add",0.0))
	body_radius = 26.0 + maxf(0,hull_slots-4)*1.1
	speed_base = 118.0
	handling = 2.45
	armor = float(yard_bonuses.get("armor_add",0.0)) + captain_modifier("armor",0.0)
	guns.clear()
	var rowers := 0.0
	for module in modules:
		var grade: int = module.level
		var efficiency: float = module.get("efficiency",module.get("crew",0))
		match String(module.type):
			"sail":
				speed_base += 30+7*(grade-1)
				rowers += efficiency
			"rudder": handling += 0.55 + float(grade-1)*0.18 + 0.15*efficiency
			"armor":
				hull_base += 24 + (grade-1)*8
				armor += 1 + (grade-1)*0.5
			_:
				var side: int = module.side
				guns.append({"id":module.id,"type":module.type,"level":grade,"side":side,
					"zone":Profile.module_zone(module),"crew":efficiency,"wait":0.0})
	speed_base *= (1.0 + rowers*0.025)*captain_modifier("speed")
	handling *= captain_modifier("turn")
	hull_base *= captain_modifier("hull")
	build_gun_mounts()

func captain_modifier(stat: String, fallback := 1.0) -> float:
	var kind: String = yard_bonuses.get("captain",{}).get("type","balanced")
	return float(Catalog.CAPTAINS.get(kind,{}).get(stat,fallback))

func global_level(upgrade: String) -> int:
	return int(yard_bonuses.get("globals",{}).get(upgrade,0))

func global_bonus(upgrade: String) -> float:
	return global_level(upgrade)*float(Catalog.GLOBAL_UPGRADES[upgrade].step)

func xp_multiplier() -> float:
	return (1.0+global_bonus("xp"))*(1.0+0.20*rank("medallion"))*captain_modifier("xp")

func projectile_scale() -> float:
	# Leave room for the base dimensions in the renderer's 32-bit vectors.
	return pow(2.0,mini(rank("size"),115))

func boomerang_scale() -> float:
	return 1.0+0.75*rank("size")

func pickup_scale() -> float:
	return 1.0+0.25*rank("pickup_range")

func crowd_control_multiplier() -> float:
	return pow(0.90,rank("sea_legs"))

func max_hull() -> float:
	return hull_base*(1.0+Catalog.HULL_PER_PICK*rank("hull"))+rank("repair")*Catalog.REPAIRS_HULL

func rank(id: String) -> int:
	return int(cards.get(id,0))

func tier(id: String) -> int:
	return maxi(0,rank(id)-1)

func uid() -> int:
	id_counter += 1
	return id_counter

func announce(message: String, duration: float = 2.0):
	notice = message
	notice_time = duration
	changed.emit()

func capture() -> Dictionary:
	return {
		"balance_version":CARD_BALANCE_VERSION,"mode":mode,"seed_value":seed_value,"rng_state":rng.state,"player":player,"motion":motion,"angle":angle,
		"modules":modules,"hull_slots":hull_slots,"elapsed":elapsed,"wave":wave,"boss_count":boss_count,"next_boss":next_boss,
		"yard_bonuses":yard_bonuses,"burst_time":burst_time,"burst_wait":burst_wait,
		"boss_uid":boss_uid,"bosses_down":bosses_down,"hull":hull,"level":level,"xp":xp,"requirement":requirement,
		"cards":cards,"offers":offers,"draft_count":draft_count,"fusion_choices":fusion_choices,"lucky_rerolls":lucky_rerolls,
		"consumed_cards":consumed_cards,"pending_finish":pending_finish,"killed":killed,"elites":elites,
		"subtotal":subtotal,"normal_spawns":normal_spawns,"next_elite":next_elite,"spawn_in":spawn_in,
		"invincible":invincible,"clock_time":clock_time,"shield_time":shield_time,"bullet_time":bullet_time,
		"stun":stun,"plank_rebuild":plank_rebuild,"buoy_wait":buoy_wait,"storm_born_wait":storm_born_wait,"enemies":enemies,"shots":shots,
		"flames":flames,"mines":mines,"effects":effects,"pickups":pickups,"explored":explored,
		"id_counter":id_counter,"guns":guns,"boss_hazards":boss_hazards,"enemy_fields":enemy_fields,"boss_order":boss_order,"boss_cycle":boss_cycle,"gauntlet_started":gauntlet_started,"gauntlet_rest":gauntlet_rest,"boss_burn":boss_burn,"destroyed_terrain":destroyed_terrain
	}

func restore(packet: Dictionary):
	# Legacy voyages carry crew counts and hull modules in their own save snapshot.
	yard_bonuses = {}
	for key in capture():
		if packet.has(key) and key not in ["balance_version","rng_state","modules","guns"]:
			set(key,packet[key])
	modules = packet.get("modules",modules).duplicate(true)
	build_loadout()
	guns = packet.get("guns",guns)
	build_gun_mounts()
	rng.state = int(packet.get("rng_state",rng.state))
	if not packet.has("lucky_rerolls"):
		lucky_rerolls = global_level("lucky_coin")
	if not packet.has("boss_cycle") and mode=="Endless" and boss_count>0:
		boss_cycle = floori(float(boss_count-1 if boss_uid==0 else boss_count)/Gauntlet.ALL.size())
	if int(packet.get("balance_version",0))<CARD_BALANCE_VERSION:
		restore_legacy_cards()
	for enemy in enemies:
		if enemy.boss and not enemy.has("arena"):
			Boss.setup(self,enemy)
	# Turn previously banked tokens into pickups at the ship on the first load.
	for index in range(int(packet.get("fusion_tokens",0))):
		drop("fusion",player)

func restore_legacy_cards():
	# Preserve damage already taken when the new Hull bonus increases capacity.
	hull += hull_base*(Catalog.HULL_PER_PICK-0.10)*rank("hull")
	cards = cards.duplicate()
	consumed_cards = consumed_cards.duplicate()
	var had_rolling := cards.erase("rolling")
	var had_screen := cards.erase("screen")
	if had_rolling:
		cards["firewheel"] = 1
		consumed_cards.erase("firewheel")
	if had_screen or had_rolling:
		for id in ["arms","buoy"]:
			cards[id] = maxi(rank(id),4)
			consumed_cards.erase(id)
		consumed_cards.erase("screen")
	if not fusion_choices.is_empty():
		fusion_choices = available_recipes()
	for mine in mines:
		mine.radius = Catalog.BUOY_RADIUS[tier("buoy")]*METRE

func checkpoint() -> bool:
	if training:
		return true
	if ended:
		return false
	var previous: Dictionary = profile.data.resume
	profile.data.resume = capture().duplicate(true)
	if profile.flush():
		return true
	profile.data.resume = previous
	return false

func stage() -> int:
	return mini(boss_count,3)

func stamp() -> String:
	return "%02d:%02d" % [floori(wave/60.0),int(wave)%60]

func bonus() -> float:
	return pow(1.25, bosses_down)*(1.0+global_bonus("score"))

func payout() -> int:
	return int(floor(minf(9e15,subtotal * bonus())))

func _physics_process(delta: float):
	if halted or ended:
		return
	simulate(delta)
	queue_redraw()

func simulate(delta: float):
	elapsed += delta
	if mode=="Gauntlet":
		if boss_uid==0 and gauntlet_started and not pending_finish and draft_count==0 and offers.is_empty() and fusion_choices.is_empty():
			gauntlet_rest-=delta
			if gauntlet_rest<=0: start_boss()
		wave+=delta
	elif boss_uid == 0 and not pending_finish:
		wave += delta
		if wave >= next_boss:
			start_boss()
		else:
			update_spawning(delta)
	invincible = maxf(0,invincible-delta)
	var frozen = clock_time > 0
	clock_time = maxf(0,clock_time-delta)
	shield_time = maxf(0,shield_time-delta)
	bullet_time = maxf(0,bullet_time-delta)
	stun = maxf(0,stun-delta)
	plank_rebuild = maxf(0,plank_rebuild-delta)
	notice_time = maxf(0,notice_time-delta)
	move_player(delta)
	burst_time = maxf(0,burst_time-delta)
	burst_wait = maxf(0,burst_wait-delta)
	refresh_map()
	update_weapons(delta)
	update_objects(delta)
	if not frozen:
		update_enemies(delta)
	NewBoss.shots(self)
	update_shots(delta,frozen)
	update_effects(delta,frozen)
	NewBoss.update_hazards(self,delta,frozen)
	Boss.hazards(self,delta,frozen)
	EnemyFleet.update_fields(self,delta,frozen)
	Boss.constrain(self)
	for reveal in chest_reveals:
		reveal.t -= delta
	chest_reveals = chest_reveals.filter(func(r):return r.t>0)
	update_pickups(delta)
	clean_up()
	if hull <= 0.0:
		finish(false)
		return
	if not fusion_choices.is_empty() or not offers.is_empty():
		halted = true
	elif draft_count > 0:
		open_draft()
	elif pending_finish and not effects.any(func(effect): return effect.kind=="boss_defeat"):
		finish(true)
	autosave_wait -= delta
	if autosave_wait <= 0 and not ended:
		autosave_wait = 10.0
		checkpoint()
	hud_wait -= delta
	if hud_wait <= 0:
		hud_wait = 0.12
		changed.emit()

func move_player(delta: float):
	var turn = float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))
	turn -= float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
	if command.has("turn"):
		turn = float(command.turn)
	if stun <= 0:
		angle = wrapf(angle + turn*handling*(1.0+0.08*rank("turn"))*delta,-PI,PI)
	var throttle := 0.70
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		throttle = 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		throttle = 0.16
	if command.has("throttle"):
		throttle = float(command.throttle)
	var slow := minf(Boss.slow(self),EnemyFleet.slow(self))
	for enemy in enemies:
		if enemy.get("grabbed",false) and enemy.hp > 0 and enemy.t > 0 and clock_time <= 0:
			slow = minf(slow,1.0-0.54*crowd_control_multiplier())
	for field in effects:
		if field.kind == "slick" and player.distance_to(field.p) < field.radius:
			slow = minf(slow,1.0-0.34*crowd_control_multiplier())
	var target = Vector2.from_angle(angle)*speed_base*(1.0+Catalog.SHIP_SPEED_PER_PICK*rank("speed"))*throttle*slow
	motion = motion.lerp(target,1.0-exp(-3.0*delta))
	var travel := motion*(delta+4.0*minf(delta,burst_time))
	var steps := maxi(1,ceili(travel.length()/18.0))
	for substep in range(steps):
		player = move_object(player,travel/steps,body_radius*0.73)
	for enemy in enemies:
		if enemy.hp>0 and not enemy.batteries.is_empty():
			var span: float = enemy.r*0.81+body_radius*0.62
			var sep: Vector2 = player-enemy.p
			if sep.length_squared()<span*span:
				player = enemy.p + (Vector2.RIGHT if sep.is_zero_approx() else sep.normalized())*span
	Boss.constrain(self)
	if motion.length() > 65 and int(elapsed*24) != int((elapsed-delta)*24):
		wakes.append({"p":player-Vector2.from_angle(angle)*22,"life":0.52,"v":Vector2.from_angle(angle),
			"boost":rank("speed")>0,"burst":burst_time>0,"turning":rank("turn")>0 and absf(turn)>0.4})

func activate_burst() -> bool:
	if halted or ended or rank("burst")==0 or burst_wait>0.0:
		return false
	burst_time = Catalog.burst_duration(rank("burst"))
	burst_wait = burst_time+Catalog.BURST_COOLDOWN
	add_visual("glint",player,55.0,0.35)
	sound.emit("pickup")
	changed.emit()
	return true

func move_object(p: Vector2, step: Vector2, radius: float) -> Vector2:
	var out = p + step
	for item in terrain:
		if out.distance_squared_to(item.p) > pow(radius+item.r,2):
			continue
		var direction: Vector2 = p-item.p
		if direction.length() <= 0.01:
			direction = Vector2.UP
		var normal = direction.normalized()
		out = p + step.slide(normal)*0.60
		out = item.p + (out-item.p).normalized()*maxf((out-item.p).length(),item.r+radius)
	return out

func refresh_map():
	var cell = Vector2i(floori(player.x/CELL),floori(player.y/CELL))
	if cell == area:
		return
	area = cell
	terrain = [
		{"p":Vector2(-238,-145),"r":54.0,"art":"island"},
		{"p":Vector2(282,-276),"r":53.0,"art":"wreck"},
		{"p":Vector2(-420,-405),"r":42.0,"art":"rocks"}
	]
	var map_rng := RandomNumberGenerator.new()
	for y in range(cell.y-2,cell.y+3):
		for x in range(cell.x-2,cell.x+3):
			if x in [-1,0] and y in [-1,0]:
				continue
			map_rng.seed = hash(Vector3i(x,y,seed_value))
			if map_rng.randf() > 0.64:
				continue
			var p = Vector2(x*CELL,y*CELL)+Vector2(map_rng.randf_range(108,392),map_rng.randf_range(108,392))
			var terrain_sprite: String = TERRAIN_KEYS[map_rng.randi_range(0,TERRAIN_KEYS.size()-1)]
			var radius: float = {"rock":21.0,"rocks":41.0,"wreck":54.0,"island":45.0,"island_b":76.0,"island_c":67.0}[terrain_sprite]
			terrain.append({"p":p,"r":radius,"art":terrain_sprite})
	for landmark in explored.values():
		if landmark.p.distance_squared_to(player)<1700000.0:
			terrain.append(landmark)
	terrain = terrain.filter(func(item): return not destroyed_terrain.has(item.p))

func destroy_boss_terrain(item: Dictionary):
	destroyed_terrain[item.p] = true
	terrain.erase(item)
	effects.append({"kind":"blast","p":item.p,"radius":item.r,"t":0.35})

func obstructed(p: Vector2, radius := 10.0) -> bool:
	for item in terrain:
		if p.distance_squared_to(item.p) < pow(item.r+radius,2):
			return true
	return false

func sight(a: Vector2, b: Vector2) -> bool:
	for item in terrain:
		if Geometry2D.get_closest_point_to_segment(item.p,a,b).distance_squared_to(item.p) < pow(item.r*0.91,2):
			return false
	return true

func spawn_position() -> Vector2:
	var half_viewport = get_viewport_rect().size*0.5
	for tries in range(14):
		var direction = Vector2.from_angle(angle+rng.randf_range(-PI/3,PI/3))
		var distance = minf(half_viewport.x/maxf(absf(direction.x),0.01),half_viewport.y/maxf(absf(direction.y),0.01))+rng.randf_range(36,96)
		var p = player+direction*distance
		if not obstructed(p,50):
			return p
	return Vector2.INF

func update_spawning(delta: float):
	if clock_time > 0:
		return
	spawn_in -= delta
	if spawn_in > 0:
		return
	var step = floori(wave/45.0)
	var frequency := 1.0+global_bonus("spawn")
	spawn_in = maxf(0.30,0.94-step*0.085)/frequency
	var cap := ceili(mini(120,28+step*9)*frequency)
	if enemies.size() >= cap:
		return
	var count = mini(1+floori(step/2.0),6)
	for index in range(count):
		var p = spawn_position()
		if p == Vector2.INF:
			continue
		var type := next_enemy_kind()
		if type in ["outpost","island_fort","port"]:
			if rng.randf() > 0.36 or enemies.any(func(e): return E[e.kind].attack=="fort"):
				type = "sail" if stage()<3 else "schooner"
		normal_spawns += 1
		var elite = normal_spawns >= next_elite
		if elite:
			if type in ["outpost","island_fort","port"]:
				type = "sail" if stage()<2 else "schooner"
			normal_spawns = 0
			next_elite = rng.randi_range(50,75)
		spawn_enemy(type,p,elite)

func next_enemy_kind() -> String:
	var fleet: Dictionary = Catalog.BOSS_FLEETS[next_boss_kind()]
	if rng.randf()>=0.70:
		return draw_card(Catalog.POOLS[stage()])
	var signature: String = fleet.signature
	if next_boss-wave<=30.0 and rng.randf()<0.28:
		var active := enemies.filter(func(e): return e.hp>0 and e.kind==signature)
		if active.size()<2:
			return signature
	return draw_card(fleet.common)

func spawn_enemy(kind: String, p: Vector2, elite := false, boss := false) -> Dictionary:
	var d: Dictionary = E[kind]
	var step = floori(wave/45.0)
	var hp = float(d.hp)*(1.0+step*0.12)*(2.0 if elite else 1.0)
	var damage = float(d.damage)*(1.0+step*0.08)*(3.0 if elite else 1.0)
	if boss:
		var depth = floori(float(boss_count)/9.0)
		if mode=="Gauntlet":
			hp = float(d.hp)*Gauntlet.scale_for(boss_count+1)
			damage = float(d.damage)*Gauntlet.scale_for(boss_count+1)
		else:
			hp = float(d.hp)*(1.0+depth*0.65)
			damage = float(d.damage)*(1.0+depth*0.33)
	hp *= 1.0+global_bonus("score")
	damage *= 1.0+global_bonus("score")*0.5
	var enemy = {"id":uid(),"kind":kind,"p":p,"hp":hp,"max":hp,"damage":damage,"r":float(d.radius),
		"elite":elite,"boss":boss,"phase":"pursue","t":0.0,"cd":rng.randf_range(0.0,0.55),"dir":(player-p).normalized(),
		"aim":p,"pin":0.0,"grabbed":false,"hit":false,"batteries":[],"flash":0.0,"seen":false,
		"burn":0.0,"slow":0.0,"slow_factor":1.0}
	if d.attack == "fort":
		for i in range(int(d.guns)):
			var facing = Vector2.from_angle(-PI/6+TAU*i/int(d.guns))
			enemy.batteries.append({"offset":facing*float(d.radius)*0.70,"hp":hp,"max":hp,"cd":0.7+i*0.5,"aim":Vector2.ZERO,"winding":false})
		enemy.hp *= d.guns
		enemy.max = enemy.hp
	enemies.append(enemy)
	return enemy

func next_boss_kind() -> String:
	var cycle := floori(float(boss_count)/Gauntlet.ALL.size()) if mode=="Endless" else 0
	if boss_order.is_empty() or boss_cycle!=cycle:
		boss_order = Gauntlet.route(mode,rng)
		boss_cycle = cycle
	return boss_order[boss_count%boss_order.size()]

func start_boss():
	var kind := next_boss_kind()
	var p = spawn_position()
	if p == Vector2.INF:
		p = player+Vector2.from_angle(angle)*470
	var enemy = spawn_enemy(kind,p,false,true)
	boss_uid = enemy.id
	Boss.setup(self,enemy)
	profile.observe(kind,false)
	announce("WANTED: "+E[kind].name+" — "+Catalog.BOSS_POSTERS[kind],5)
	sound.emit("boss")

func enemy_move_multiplier(enemy: Dictionary) -> float:
	return float(enemy.slow_factor) if enemy.slow>0.0 else 1.0

func update_enemies(delta: float):
	for enemy in enemies.duplicate():
		if enemy.hp <= 0: continue
		var config: Dictionary = E[enemy.kind]
		var distance: float = enemy.p.distance_to(player)
		enemy.flash = maxf(0,enemy.flash-delta)
		enemy.slow = maxf(0,enemy.slow-delta)
		if float(enemy.get("harpoon_dot",0.0))>0.0:
			var tick := minf(delta,float(enemy.harpoon_dot))
			enemy.harpoon_dot -= tick
			hit_enemy(enemy,float(enemy.harpoon_dps)*tick,enemy.p)
			if enemy.hp<=0: continue
		if enemy.burn>0:
			enemy.burn -= delta
			hit_enemy(enemy,5.0*delta,enemy.p)
			if enemy.hp<=0: continue
		if not enemy.seen and distance < 445.0:
			enemy.seen = true
			profile.observe(enemy.kind,enemy.elite)
		if distance > 1550.0 and not enemy.boss:
			enemy.abandoned = true
			enemy.hp = 0
			continue
		if not enemy.boss:
			EnemyArt.advance(enemy,delta)
		if enemy.pin > 0:
			enemy.pin -= delta
			enemy.erase("escort_at")
			continue
		if enemy.boss:
			if enemy.kind in ["dutchman","ironjaw","ouroboros","leviathan","cthulu"]: NewBoss.tick(self,enemy,delta)
			else: Boss.tick(self,enemy,delta)
			BossArt.advance(enemy,delta)
			continue
		if config.attack=="support":
			EnemyFleet.support(self,enemy,delta)
			continue
		if config.attack in ["contact","orbit"]:
			NewBoss.regular(self,enemy,delta)
			continue
		if config.attack == "fort":
			update_fort(enemy,config,delta)
			continue
		var buffed: bool = float(enemy.get("escort_buff_until",0.0))>elapsed
		enemy.cd -= delta*(1.4 if buffed else 1.0)
		enemy.t -= delta
		var toward: Vector2 = (player-enemy.p).normalized()
		if enemy.phase == "wind":
			if config.attack=="dive" and enemy.t>0.40:
				enemy.aim = player
				enemy.dir = toward
			if enemy.t <= 0:
				execute_attack(enemy,config)
			continue
		if enemy.phase == "ram":
			enemy.p = move_object(enemy.p,enemy.dir*(float(config.speed)+140)*delta*enemy_move_multiplier(enemy),enemy.r*0.68)
			if not enemy.hit and enemy.p.distance_to(player) < enemy.r+body_radius*0.67:
				enemy.hit = true
				hurt(enemy.damage)
				if String(enemy.kind).begins_with("wave"):
					motion += enemy.dir.rotated(PI/3)*250
			if enemy.t <= 0:
				enemy.phase = "pursue"
				enemy.cd = 0.9
				enemy.strike_at = elapsed-0.19
			continue
		if enemy.phase == "grab":
			if enemy.t <= 0:
				enemy.grabbed = false
				enemy.phase = "pursue"
				enemy.cd = 2.2
			elif enemy.grabbed:
				hurt(enemy.damage*delta,false,true)
			continue
		var attack_at := float(EnemyFleet.SPECIAL_RANGES.get(config.attack,90.0))
		match String(config.attack):
			"gun": attack_at = BASE_RANGE*0.86
			"surface": attack_at = 145.0
			"grab": attack_at = enemy.r + body_radius*0.7 + 19
			"boss": attack_at = BASE_RANGE*0.75
			"ram": attack_at = maxf(80.0,enemy.r+46.0)
		var in_range = distance < attack_at
		var clear = sight(enemy.p,player)
		if enemy.cd <= 0 and in_range and (clear or config.attack in ["surface","boss"]):
			enemy.phase = "wind"
			enemy.t = config.wind
			enemy.aim = player
			enemy.dir = toward
		elif config.speed > 0:
			var approach: Vector2 = toward
			var speed: float = config.speed*enemy_move_multiplier(enemy)
			if in_range and config.attack in ["gun","boss"]:
				approach = approach.rotated(1.15*(-1 if int(enemy.id)%2 else 1))
			if enemy.kind=="scuttle_crab":
				approach = approach.rotated(sin(elapsed*2.8+enemy.id)*0.72)
			if enemy.kind not in ["fish","school","bubble","monster","wave_small","wave_mid","wave_big"]:
				enemy.p = move_object(enemy.p,approach*speed*delta,enemy.r*0.65)
			else:
				enemy.p += approach*speed*delta
			enemy.dir = approach

func execute_attack(enemy: Dictionary, config: Dictionary):
	enemy.phase = "pursue"
	enemy.cd = 1.4
	enemy.strike_at = elapsed
	if EnemyFleet.release(self,enemy,config.attack):
		return
	match String(config.attack):
		"ram":
			enemy.phase = "ram"
			enemy.t = 0.56
			enemy.hit = false
		"gun","broadside":
			var cutter: bool = config.attack=="broadside"
			var target: Vector2 = enemy.aim if cutter else player
			if sight(enemy.p,target) and (cutter or enemy.p.distance_to(target)<=BASE_RANGE):
				var aim: Vector2 = (enemy.aim-enemy.p).normalized()
				var count: int = config.get("shots",1)
				for i in range(count):
					var offset = (i-(count-1)*0.5)*0.12
					var lead: Vector2 = Vector2.ZERO if cutter else aim*enemy.r*0.6
					var travel: float = EnemyFleet.SPECIAL_RANGES.broadside if cutter else BASE_RANGE*1.75
					enemy_shot(enemy.p+lead,aim.rotated(offset),enemy.damage,travel,125.0 if cutter else 0.0)
		"surface":
			enemy.p = enemy.aim
			effects.append({"kind":"blast","p":enemy.p,"radius":enemy.r+14.0,"t":0.35})
			if enemy.p.distance_to(player) < enemy.r+body_radius:
				hurt(enemy.damage)
		"grab":
			if enemy.p.distance_to(player) < enemy.r + body_radius+20:
				enemy.phase = "grab"
				enemy.t = 2.5
				enemy.grabbed = true
				announce("Kraken grab! Shoot the tentacle.")

func update_fort(enemy: Dictionary, config: Dictionary, delta: float):
	if config.speed > 0 and enemy.p.distance_to(player) > BASE_RANGE*0.60:
		enemy.p = move_object(enemy.p,(player-enemy.p).normalized()*float(config.speed)*delta,enemy.r*0.82)
	for gun in enemy.batteries:
		if gun.hp <= 0: continue
		gun.cd -= delta
		if gun.cd > 0.0: continue
		var p: Vector2 = enemy.p + gun.offset
		var distance: float = p.distance_to(player)
		if gun.winding:
			gun.winding = false
			gun.cd = 1.9
			if distance <= BASE_RANGE and sight(p,player):
				enemy.strike_at = elapsed
				enemy_shot(p,(gun.aim-p).normalized(),enemy.damage)
		elif distance <= BASE_RANGE and sight(p,player):
			gun.winding = true
			gun.aim = player
			gun.cd = config.wind

func enemy_shot(p: Vector2,direction: Vector2,damage: float,travel := BASE_RANGE*1.75,push := 0.0):
	shots.append({"from_enemy":true,"p":p,"v":direction*285,"t":1.75,"damage":damage,"r":4.5,
		"kind":"enemy","travel":0.0,"end":travel,"push":push})

func update_weapons(delta: float):
	var fired := false
	var manual = Input.is_physical_key_pressed(KEY_J) or bool(command.get("fire",false))
	for gun in guns:
		var lightning: bool = gun.type=="cannon" and rank("lightning")>0
		if gun.type=="cannon" and rank("chain")>0:
			fired = fire_chain(gun,delta,manual,lightning) or fired
		gun.wait -= delta
		if gun.wait > 0: continue
		var direction = gun_direction(gun)
		var weapon_range: float = RANGES[gun.type]
		var is_tesla: bool = gun.type=="tesla"
		var padding := lightning_padding() if lightning else 0.0
		var target = find_target(gun_position(gun),direction,weapon_range,is_tesla,padding)
		if target.is_empty() and (not manual or is_tesla or lightning): continue
		if not manual and not profile.data.settings.auto_fire: continue
		if not target.is_empty():
			direction = gun_anchor(gun).direction_to(target.p)
		var origin = gun_muzzle(gun,direction)
		gun.visual_swing = angle_difference(gun_direction(gun).angle(),direction.angle())
		gun.visual_until = elapsed+0.14
		var grade: int = gun.level
		var travel_power := 5.0 if bullet_time > 0 else 1.0
		var power := damage_multiplier()*captain_modifier("damage")
		var reload_time := 2.0
		var damage := 10.0 + (grade-1)*3.0
		var velocity := 425.0
		match String(gun.type):
			"harpoon":
				reload_time = 2.8
				damage = 13.0 + (grade-1)*4.0
				velocity = 570.0
			"mortar":
				reload_time = 3.4
				damage = 20.0 + (grade-1)*6.0
				velocity = 295.0
			"tesla":
				reload_time = 6.0
				damage = 40.0
		if is_tesla or lightning:
			discharge(origin,target,damage*power,rank("lightning") if lightning else 0,lightning)
		else:
			var shot_radius = (5.2 if gun.type == "mortar" else 4.0)*projectile_scale()
			shots.append({"from_enemy":false,"p":origin,"v":direction*velocity*travel_power,"t":2.6,"damage":damage*power,
				"r":shot_radius,"kind":gun.type,"end":weapon_range,"travel":0.0})
			effects.append({"kind":"muzzle","p":origin+direction*4,"radius":8.0,"t":0.14,
				"visual":"muzzle","bearing":direction,"duration":0.14})
		if lightning:
			reload_time *= 2.0
		gun.wait = weapon_reload(gun,reload_time)
		if rank("rate")>0:
			add_visual("impact",origin-direction*6,12.0,0.12)
		if gun.type == "cannon":
			if rank("flame") > 0:
				var flame_time: float = Catalog.FLAME_TIME[tier("flame")]
				flames.append({"id":gun.id,"p":origin,"dir":direction,"t":flame_time,"spread":0.34,
					"range":Catalog.FLAME_RANGE[tier("flame")]*METRE,"damage":Catalog.FLAME_DPS[tier("flame")]*power})
			if rank("firewheel") > 0:
				launch_firewheel(gun,origin,direction,travel_power)
		fired = true
	if fired:
		sound.emit("fire")

func weapon_reload(gun: Dictionary,base: float) -> float:
	var upgrade := 0.08 if gun.type=="tesla" else 0.06
	return base/(1.0+upgrade*(gun.level-1))*pow(0.95,gun.crew)*pow(Catalog.FIRE_RATE_MULTIPLIER,rank("rate"))*captain_modifier("reload")

func fire_chain(gun: Dictionary,delta: float,manual: bool,lightning: bool) -> bool:
	gun.chain_wait = maxf(0.0,float(gun.get("chain_wait",0.0))-delta)
	if gun.chain_wait>0.0 or (not manual and not profile.data.settings.auto_fire):
		return false
	var direction := gun_direction(gun)
	var target := find_target(gun_position(gun),direction,BASE_RANGE)
	if target.is_empty() and not manual:
		return false
	if not target.is_empty():
		direction = gun_anchor(gun).direction_to(target.p)
	var speed := 425.0*(5.0 if bullet_time>0.0 else 1.0)
	var strength: float = (5.0+(gun.level-1)*1.5)*damage_multiplier()*captain_modifier("damage")
	shots.append({"from_enemy":false,"p":gun_muzzle(gun,direction),"v":direction*speed,"t":2.6,
		"damage":strength,"r":5.5*projectile_scale(),"kind":"chain","end":BASE_RANGE,"travel":0.0})
	gun.chain_wait = weapon_reload(gun,4.0 if lightning else 2.0)*0.5
	return true

func gun_direction(gun: Dictionary) -> Vector2:
	return Vector2.from_angle(angle + float(gun.side)*PI*0.5)

func build_gun_mounts():
	gun_mounts.clear()
	var counts := {}
	var indices := {}
	for gun in guns:
		var zone: String = Profile.module_zone(gun)
		counts[zone] = counts.get(zone,0)+1
	for gun in guns:
		var zone: String = Profile.module_zone(gun)
		var side: int = gun.side
		var index: int = indices.get(zone,0)
		var count: int = counts[zone]
		indices[zone] = index+1
		if zone in ["Mast","Shipwheel"]:
			var fore := -3.0 if zone=="Mast" else -13.0
			var beam := lerpf(-7.0,7.0,float(index+1)/float(count+1))
			gun_mounts[gun.id] = Vector2(fore,beam)
		elif absi(side)==1:
			var lanes := ceili(count/6.0)
			var lane := index%lanes
			var station := floori(index/float(lanes))
			var stations := ceili((count-lane)/float(lanes))
			var fore := lerpf(-20.0,19.0,float(station+1)/float(stations+1))
			var beam := lerpf(12.0,3.0,float(lane)/maxi(1,lanes-1))
			gun_mounts[gun.id] = Vector2(fore,side*beam)
		else:
			var row_index := floori(index/3.0)
			var across := index%3
			var row_size := mini(3,count-row_index*3)
			var rows := ceili(count/3.0)
			var fore := lerpf(22.0,4.0,float(row_index)/maxi(1,rows-1))*(1.0 if side==0 else -1.0)
			gun_mounts[gun.id] = Vector2(fore,(across-(row_size-1)*0.5)*5.0)

func gun_anchor(gun: Dictionary) -> Vector2:
	var grow := body_radius/26.0
	var hardpoint: Vector2 = gun_mounts[gun.id]
	return player+(sloop_on_water(hardpoint,Vector2.from_angle(angle))+Vector2.UP*7.0)*grow

func gun_muzzle(gun: Dictionary, bearing: Vector2) -> Vector2:
	if gun.type=="tesla":
		return gun_anchor(gun)+Vector2.UP*17.0*(body_radius/26.0)
	var length := 11.0 if gun.type=="mortar" else 14.0
	return gun_anchor(gun)+sloop_on_water(Vector2(length,0),bearing)*(body_radius/26.0)

func gun_position(gun: Dictionary) -> Vector2:
	return gun_muzzle(gun,gun_direction(gun))

func find_target(origin: Vector2,direction: Vector2,distance: float,omni := false,padding := 0.0) -> Dictionary:
	var best := {}
	var best_d := distance*distance
	for enemy in enemies:
		if enemy.hp <= 0: continue
		var d = origin.distance_squared_to(enemy.p)
		var threshold := 0.69-padding/maxf(1.0,sqrt(d))
		if d >= best_d or (not omni and direction.dot(origin.direction_to(enemy.p)) < threshold) or not sight(origin,enemy.p):
			continue
		best_d = d
		best = enemy
	return best

func discharge(origin: Vector2, target: Dictionary, damage: float, stages: int, from_cannon: bool):
	var visited := {}
	var enemy := target
	var source := origin
	for depth in range(stages+1):
		var point: Vector2 = enemy.p
		visited[enemy.id] = true
		hit_enemy(enemy,damage*pow(0.5,depth)*point_blank_multiplier(point),source)
		add_lightning(source,point,depth,projectile_scale() if from_cannon else 1.0)
		if depth==stages:
			break
		enemy = nearest_unstruck(point,visited,lightning_padding() if from_cannon else 0.0)
		if enemy.is_empty():
			break
		source = point

func lightning_padding() -> float:
	return 4.0*(projectile_scale()-1.0)

func add_lightning(source: Vector2,target: Vector2,depth: int,size: float,storm := false):
	effects.append({"kind":"lightning","p":source,"target":target,"t":0.27,"depth":depth,"size":size,"storm":storm})

func nearest_unstruck(point: Vector2,visited: Dictionary,padding := 0.0) -> Dictionary:
	var nearest: Dictionary = {}
	var limit := pow(Catalog.LIGHTNING_JUMP_RANGE*METRE+padding,2)
	for enemy in enemies:
		if enemy.hp<=0.0 or visited.has(enemy.id):
			continue
		var distance: float = point.distance_squared_to(enemy.p)
		if distance<=limit:
			limit=distance
			nearest=enemy
	return nearest

func damage_multiplier() -> float:
	return 5.0 if bullet_time > 0 else 1.0

func point_blank_multiplier(at: Vector2) -> float:
	return 1.0+Catalog.POINT_BLANK_PER_PICK*rank("point_blank") if at.distance_to(player)<8.0*METRE else 1.0

func launch_firewheel(gun: Dictionary, origin: Vector2, direction: Vector2, travel_power: float):
	var turn := -1.0 if gun.side<0 else 1.0
	shots.append({"from_enemy":false,"p":origin,"v":direction*220.0,"t":1.0,"kind":"wheel",
		"damage":Catalog.FIREWHEEL_DAMAGE*damage_multiplier(),"r":9.0*projectile_scale(),"hits":{},
		"wheel_heading":direction.angle(),"wheel_turn":turn,"wheel_age":0.0,"wheel_speed":travel_power,
		"wheel_offset":origin-player,"wheel_radius":FIREWHEEL_RADIUS})

func mortar_radius() -> float:
	return (6.0 if rank("explosive")==0 else Catalog.MORTAR_RADIUS[tier("explosive")])*METRE

func update_shots(delta: float, frozen: bool):
	for shot in shots:
		if shot.t <= 0: continue
		if shot.from_enemy and frozen: continue
		if shot.kind=="wheel":
			update_firewheel(shot,delta)
			continue
		shot.t -= delta
		var before: Vector2 = shot.p
		var travel_step: Vector2 = shot.v*delta
		var available: float = shot.end-shot.travel
		if travel_step.length()>available:
			travel_step = travel_step.limit_length(maxf(0,available))
		shot.p += travel_step
		shot.travel += travel_step.length()
		var finished: bool = shot.travel >= shot.end-0.01
		if not sight(before,shot.p):
			shot.t = 0.0
			if shot.kind=="mortar":
				explosion(shot.p,mortar_radius(),shot.damage)
			continue
		if shot.from_enemy:
			if segment_hit(before,shot.p,player,body_radius*0.7+shot.r):
				hurt(shot.damage)
				if shield_time<=0.0 and shot.get("push",0.0)>0.0:
					motion += Vector2(shot.v).normalized()*shot.push*crowd_control_multiplier()
				shot.t = 0.0
			elif finished:
				shot.t = 0.0
			continue
		for enemy in enemies:
			if enemy.hp<=0 or not segment_hit(before,shot.p,enemy.p,enemy.r+shot.r):
				continue
			var multiplier := point_blank_multiplier(enemy.p)
			var damage: float = shot.damage*multiplier
			if multiplier>1.0:
				add_visual("impact",shot.p,29.0,0.19)
			if shot.kind=="mortar":
				explosion(shot.p,mortar_radius(),damage)
			else:
				hit_enemy(enemy,damage,shot.p)
				if shot.kind=="harpoon":
					enemy.harpoon_dot = maxf(float(enemy.get("harpoon_dot",0.0)),3.0)
					var dot: float = 0.15 if rank("stun_harpoon")==0 else Catalog.HARPOON_DOT[tier("stun_harpoon")]
					enemy.harpoon_dps = maxf(float(enemy.get("harpoon_dps",0.0)),damage*dot)
					var pin = 0.65 if rank("stun_harpoon")==0 else 0.95+0.35*tier("stun_harpoon")
					enemy.pin = maxf(enemy.pin,pin)
					if rank("stun_harpoon")>0:
						add_visual("pin",shot.p,31.0,0.30)
				if shot.kind=="chain":
					enemy.slow = 1.5+0.5*tier("chain")
					enemy.slow_factor = 1.0-Catalog.CHAIN_SLOW[tier("chain")]
					add_visual("snare",shot.p,29.0,0.27)
			shot.t = 0.0
			break
		if shot.t>0 and finished:
			if shot.kind=="mortar":
				explosion(shot.p,mortar_radius(),shot.damage)
			shot.t = 0.0

func update_firewheel(shot: Dictionary,delta: float):
	var previous: Vector2 = shot.p
	if not shot.has("wheel_heading"):
		# An in-flight wheel from an older voyage joins the return spiral where it is.
		var offset := previous-player
		shot.wheel_id = uid()
		shot.wheel_heading = offset.angle()
		shot.wheel_turn = 1.0
		shot.wheel_radius = offset.length()
		shot.wheel_age = FIREWHEEL_OUTBOUND
		shot.wheel_speed = 1.0
		shot.damage *= Catalog.FIREWHEEL_DAMAGE/27.0
		shot.r = 9.0*projectile_scale()
	shot.wheel_age += delta*shot.wheel_speed
	shot.p = player+firewheel_offset(shot,shot.wheel_age)
	if shot.wheel_age>=FIREWHEEL_OUTBOUND+FIREWHEEL_RETURN:
		shot.t = 0.0
	shot.v = (Vector2(shot.p)-previous)/maxf(0.0001,delta)
	for enemy in enemies:
		if enemy.hp>0 and not shot.hits.has(enemy.id) and segment_hit(previous,shot.p,enemy.p,enemy.r+shot.r):
			shot.hits[enemy.id] = true
			hit_enemy(enemy,shot.damage,shot.p)
			enemy.burn = maxf(enemy.burn,2.3)

func firewheel_offset(shot: Dictionary,age: float) -> Vector2:
	var heading: float = shot.wheel_heading
	if age<FIREWHEEL_OUTBOUND and shot.has("wheel_offset"):
		var outer := Vector2.from_angle(heading)*float(shot.wheel_radius)
		return Vector2(shot.wheel_offset).lerp(outer,age/FIREWHEEL_OUTBOUND)
	var progress := clampf((age-FIREWHEEL_OUTBOUND)/FIREWHEEL_RETURN,0.0,1.0)
	var radius: float = shot.wheel_radius*(1.0-progress)
	return Vector2.from_angle(heading+shot.wheel_turn*TAU*1.25*progress)*radius

func segment_hit(a: Vector2,b: Vector2,p: Vector2,radius: float) -> bool:
	return Geometry2D.get_closest_point_to_segment(p,a,b).distance_squared_to(p) <= radius*radius

func hit_enemy(enemy: Dictionary, damage: float, source: Vector2):
	if enemy.hp <= 0: return
	damage *= NewBoss.damage_scale(enemy)
	if damage<=0: return
	if enemy.kind == "fort_ship" and (source-enemy.p).normalized().dot(enemy.dir)< -0.45:
		damage *= 1.45
	if enemy.kind=="ironback_shark" and (source-enemy.p).normalized().dot(enemy.dir)>0.48:
		damage *= 0.55
	if not enemy.batteries.is_empty():
		var selected: Dictionary = {}
		var best := INF
		for gun in enemy.batteries:
			var d: float = source.distance_squared_to(enemy.p+gun.offset)
			if gun.hp > 0 and d < best:
				best = d
				selected = gun
		if not selected.is_empty():
			enemy.hp -= minf(selected.hp,damage)
			selected.hp = maxf(0,selected.hp-damage)
	else:
		enemy.hp = maxf(0,enemy.hp-damage)
	enemy.flash = 0.10

func hurt(amount: float,bypass := false,continuous := false):
	if shield_time>0 or (not bypass and not continuous and invincible>0):
		return
	if rank("planks")>0 and plank_rebuild <= 0 and not continuous:
		plank_rebuild = Catalog.PLANK_TIME[tier("planks")]
		add_visual("planks",player,67.0,0.45)
		announce("Spare Planks blocked a hit.")
		return
	hull -= maxf(amount*0.25,amount-(armor+Catalog.IRON_PER_PICK*rank("iron"))*(0.06 if continuous else 1.0))
	if not continuous:
		invincible = 0.48
		if rank("iron")>0:
			add_visual("iron",player,47.0,0.23)
		sound.emit("hit")

func add_visual(sprite_id: String, p: Vector2, span: float, duration: float):
	effects.append({"kind":"sprite","visual":sprite_id,"p":p,"radius":span*0.5,"t":duration,"duration":duration})

func explosion(p: Vector2,radius: float,damage: float,exclude := -1,visual := "blast"):
	effects.append({"kind":"blast","p":p,"radius":radius,"t":0.34,"duration":0.34,"visual":visual})
	for enemy in enemies:
		if enemy.id!=exclude and enemy.p.distance_to(p)<enemy.r+radius:
			hit_enemy(enemy,damage,p)

func update_objects(delta: float):
	if rank("storm_born")>0:
		storm_born_wait -= delta
		if storm_born_wait<=0.0:
			storm_born_wait += Catalog.STORM_BORN_INTERVAL
			storm_born_strike()
	var aura_tier = rank("arms")
	var buoy_tier = rank("buoy")
	var aura = body_radius + Catalog.ARMS_RANGE[maxi(0,aura_tier-1)]*METRE
	var size := projectile_scale()
	if aura_tier > 0:
		for enemy in enemies:
			if enemy.hp>0 and enemy.p.distance_to(player)<aura+enemy.r:
				hit_enemy(enemy,Catalog.ARMS_DPS[aura_tier-1]*delta*damage_multiplier()*point_blank_multiplier(enemy.p),player)
				if elapsed>=float(enemy.get("aura_visual_at",0.0)):
					enemy.aura_visual_at = elapsed+0.24
					add_visual("smoke",enemy.p.lerp(player,0.20),20.0,0.16)
	if rank("boomerang")>0:
		var reach := BOOMERANG_RADIUS*boomerang_scale()
		for i in range(rank("boomerang")):
			var point = orbit_position(i)
			for enemy in enemies:
				if enemy.hp>0 and enemy.p.distance_to(point)<enemy.r+reach:
					var contacts: Dictionary = enemy.get("contacts",{})
					if float(contacts.get(i,0.0))<=elapsed:
						hit_enemy(enemy,Catalog.BOOMERANG_DAMAGE*damage_multiplier(),point)
						if enemy.hp>0:
							push_from_boomerang(enemy)
						add_visual("impact",point,21.0,0.18)
						contacts[i] = elapsed+Catalog.ORBIT_TIME[tier("boomerang")]*0.64
						enemy.contacts = contacts
	if buoy_tier > 0:
		buoy_wait -= delta
		if buoy_wait <= 0:
			buoy_wait = Catalog.BUOY_TIME[buoy_tier-1]
			mines.append({"p":player-Vector2.from_angle(angle)*body_radius*1.4,
				"age":0.0,"radius":Catalog.BUOY_RADIUS[buoy_tier-1]*METRE,"damage":(18+6*(buoy_tier-1))*damage_multiplier(),"dead":false})
	for mine in mines:
		mine.age += delta
		if mine.dead or mine.age<0.4: continue
		for enemy in enemies:
			if enemy.hp <= 0: continue
			if mine.p.distance_to(enemy.p)<20.0*size+enemy.r:
				mine.dead = true
				explosion(mine.p,mine.radius*size,mine.damage)
				break
	mines = mines.filter(func(m): return not m.dead and m.age<24.0)
	for flame in flames:
		flame.t -= delta
		for gun in guns:
			if gun.id==flame.id:
				flame.p = gun_position(gun)
				flame.dir = gun_direction(gun)
				break
		for enemy in enemies:
			var offset: Vector2 = enemy.p-flame.p
			if offset.length()<flame.range+enemy.r and flame.dir.dot(offset.normalized())>cos(flame.spread) and sight(flame.p,enemy.p):
				hit_enemy(enemy,flame.damage*delta,flame.p)
				enemy.burn = maxf(enemy.burn,1.8)
	flames = flames.filter(func(f): return f.t>0)

func push_from_boomerang(enemy: Dictionary):
	var step := Boss.direction(player,enemy.p)*BOOMERANG_PUSH
	var destination := move_object(enemy.p,step,enemy.r*0.65)
	if enemy.boss and enemy.has("arena"):
		destination = Boss.bound(destination,enemy.arena,enemy.r*0.65)
	enemy.p = destination

func storm_born_strike():
	var radius := Catalog.STORM_BORN_RANGE*METRE
	var strikes: Array = []
	for enemy in enemies:
		if enemy.hp<=0 or player.distance_squared_to(enemy.p)>radius*radius:
			continue
		var point: Vector2 = enemy.p
		strikes.append({"source":point+Vector2(-22,-88),"target":enemy,"depth":0})
		var nearest := nearest_unstruck(point,{enemy.id:true})
		if not nearest.is_empty():
			strikes.append({"source":point,"target":nearest,"depth":1})
	var damage := Catalog.STORM_BORN_DAMAGE*damage_multiplier()
	for strike in strikes:
		hit_enemy(strike.target,damage,strike.source)
		add_lightning(strike.source,strike.target.p,strike.depth,projectile_scale(),true)

func orbit_position(index: int) -> Vector2:
	var count = maxi(1,rank("boomerang"))
	var t: float = elapsed * TAU/Catalog.ORBIT_TIME[tier("boomerang")] + index*TAU/count
	# Each pick adds 18 pixels of sprite radius and 6 pixels of extra clearance.
	var radius := body_radius+38.0+BOOMERANG_ORBIT_PER_PICK*rank("size")
	return player+Vector2.from_angle(t)*radius

func update_effects(delta: float,frozen: bool):
	for effect in effects:
		if frozen and effect.kind in ["ring","slick"]: continue
		effect.t -= delta
		if effect.kind!="ring": continue
		var previous: float = effect.radius
		effect.radius += 190*delta
		var offset: Vector2 = player-effect.p
		var distance = offset.length()
		if not effect.hit and distance+body_radius*0.55>=previous and distance-body_radius*0.55<=effect.radius:
			if absf(angle_difference(effect.gap,offset.angle()))>0.48:
				effect.hit = true
				hurt(effect.damage)
				if effect.stun and shield_time<=0:
					stun = maxf(stun,0.7*crowd_control_multiplier())
	effects = effects.filter(func(f): return f.t>0)
	for wake in wakes:
		wake.life -= delta
	wakes = wakes.filter(func(w): return w.life>0)

func clean_up():
	var dead = enemies.filter(func(e): return e.hp <= 0.00001)
	while not dead.is_empty():
		enemies = enemies.filter(func(e): return e.hp > 0.00001)
		for enemy in dead:
			if not enemy.get("abandoned",false):
				reward_enemy(enemy)
		dead = enemies.filter(func(e): return e.hp <= 0.00001)
	shots = shots.filter(func(s): return s.t > 0.0)

func reward_enemy(enemy: Dictionary):
	profile.observe(enemy.kind,enemy.elite)
	var reward_at: Vector2 = enemy.p
	if E[enemy.kind].attack=="fort":
		var direction := enemy.p.direction_to(player) as Vector2
		reward_at += (direction if not direction.is_zero_approx() else Vector2.RIGHT)*(enemy.r+32.0)
		var remains = {"p":enemy.p,"r":enemy.r*0.8,"art":"island_b" if enemy.kind=="island_fort" else "rocks"}
		explored[enemy.id] = remains
		terrain.append(remains)
	if obstructed(reward_at,10):
		reward_at += reward_at.direction_to(player)*(enemy.r+28.0)
	if enemy.boss:
		effects.append(BossArt.defeat(enemy))
		boss_hazards = boss_hazards.filter(func(h): return h.owner!=enemy.id)
		boss_burn = 0.0
		bosses_down += 1
		boss_count += 1
		subtotal += 100
		boss_uid = 0
		next_boss += 90.0
		if mode=="Gauntlet":
			Gauntlet.levels(self,2)
			gauntlet_rest=2.5
			for minion in enemies:
				if minion.get("summoned_by",-1)==enemy.id:
					minion.abandoned=true; minion.hp=0.0
		else: grant_xp(100.0)
		maybe_drop_fusion(reward_at+Vector2(20,12),0.50)
		drop_bonus_powerups(reward_at)
		if (boss_count >= 4 and mode=="Voyage") or (boss_count >= 9 and mode=="Gauntlet"):
			pending_finish = true
		announce(E[enemy.kind].name+" defeated! +2 levels" if mode=="Gauntlet" else "%s defeated! +%s XP" % [E[enemy.kind].name,String.num(100.0*xp_multiplier(),2)])
		sound.emit("boss")
		return
	effects.append({"kind":"blast","p":reward_at,"radius":enemy.r+8.0,"t":0.28})
	killed += 1
	if enemy.elite:
		elites += 1
		subtotal += 10
	else:
		subtotal += 1
	if enemy.burn>0 and rank("magazine")>0:
		var radius: float = Catalog.MAGAZINE_RADIUS[tier("magazine")]*METRE
		explosion(enemy.p,radius,14+6*tier("magazine"),-1,"magazine")
		for target in enemies:
			if target.p.distance_to(enemy.p)<radius+target.r:
				target.burn = maxf(2.2,target.burn)
	if mode!="Gauntlet": drop("xp",reward_at,Catalog.xp_per_kill(floori(wave/45.0)))
	if E[enemy.kind].attack=="fort":
		drop_standard_powerup(reward_at+Vector2(15,8))
	else:
		maybe_drop_fusion(reward_at+Vector2(15,8),0.0015)
	drop_bonus_powerups(reward_at)

func maybe_drop_fusion(at: Vector2, chance: float) -> bool:
	for id in Catalog.OBJECTS:
		if rank(id)>=4:
			if rng.randf()>=chance:
				return false
			drop("fusion",at)
			return true
	return false

func drop_bonus_powerups(reward_at: Vector2):
	var power_chance := global_bonus("powerups")
	var power_drops := floori(power_chance)
	if power_chance>power_drops and rng.randf()<power_chance-power_drops:
		power_drops+=1
	for index in range(power_drops):
		var direction := Vector2.from_angle(index*2.39996)
		drop_standard_powerup(reward_at+direction*(20.0+3.0*sqrt(float(index))))

func drop_standard_powerup(at: Vector2):
	var kind: String = Catalog.POWERUPS[rng.randi_range(0,Catalog.POWERUPS.size()-1)]
	if mode=="Gauntlet" and kind=="xp_cache": kind="repair_crate"
	drop(kind,at)

func drop(kind: String,p: Vector2,value := 0.0):
	pickups.append({"p":p,"kind":kind,"value":value,"pull":false,"dead":false})

func update_pickups(delta: float):
	var reach := pickup_scale()
	for item in pickups:
		if item.dead: continue
		var distance: float = item.p.distance_to(player)
		if item.pull or (item.kind=="xp" and distance<66.0*reach):
			item.p = item.p.move_toward(player,delta*(maxf(480.0,distance*1.3) if item.pull else 230.0))
		if item.p.distance_to(player) <= (body_radius*0.76+8.0)*reach:
			item.dead = true
			if item.kind == "xp":
				grant_xp(item.value)
			else:
				chest_reveals.append({"p":item.p,"kind":item.kind,"t":1.1})
				profile.data.powerup_log[item.kind] = true
				powerup(item.kind)
				if not fusion_choices.is_empty():
					break
	pickups = pickups.filter(func(item): return not item.dead)

func powerup(kind: String):
	match kind:
		"gauntlet_chest":
			if mode=="Gauntlet" and not gauntlet_started:
				gauntlet_started=true
				gauntlet_rest=2.5
				Gauntlet.levels(self,5)
				announce("GAUNTLET · Five upgrades unlocked!")
		"magnet":
			for item in pickups:
				if not item.dead:
					item.pull = true
			announce("MAGNET · All existing pickups inbound")
		"clock":
			clock_time += 3.0
			announce("CLOCK · Enemies frozen")
		"shield":
			shield_time = 5.0
			announce("SHIELD · 5 s invincible")
		"bullet":
			bullet_time = 10.0
			announce("BULLET · 5× damage and projectile speed")
		"repair_crate":
			var healed := minf(max_hull()*0.25,max_hull()-hull)
			hull += healed
			add_visual("repair_crate",player,51.0,0.58)
			announce("REPAIR CRATE · +%d hull" % roundi(healed))
		"xp_cache":
			var reward := maxf(10.0,6.0*Catalog.xp_per_kill(floori(wave/45.0)))
			grant_xp(reward)
			add_visual("xp_cache",player,49.0,0.48)
			announce("XP CACHE · +%s XP" % String.num(reward*xp_multiplier(),2))
		"fusion":
			resolve_fusion_pickup()
	sound.emit("pickup")

func grant_xp(amount: float):
	xp += amount*xp_multiplier()
	while xp >= requirement:
		xp -= requirement
		level += 1
		requirement = floor(minf(1e250,requirement*1.75))
		draft_count += 1
		profile.data.best_level = maxi(profile.data.best_level,level)
		for card in cards:
			profile.record_card(card,rank(card) if card in Catalog.OBJECTS else 0,level)

func draft_pool() -> Dictionary:
	var upgrades: Array = []
	var general: Array = Catalog.STATS.duplicate()
	if hull>=max_hull()-0.01:
		general.erase("repair")
	for card in Catalog.OBJECTS:
		if consumed_cards.has(card):
			continue
		if rank(card)==0:
			if card in ["flame","chain","lightning"] and not guns.any(func(g): return g.type=="cannon"):
				continue
			if card=="explosive" and not guns.any(func(g): return g.type=="mortar"):
				continue
			if card=="magazine" and rank("flame")==0 and rng.randf()>0.15:
				continue
			if card=="stun_harpoon" and not guns.any(func(g): return g.type=="harpoon"):
				continue
			general.append(card)
		elif rank(card)<4:
			upgrades.append(card)
	return {"upgrades":upgrades,"general":general}

func draw_card(pool: Array) -> String:
	if pool.is_empty():
		return ""
	return String(pool[rng.randi_range(0,pool.size()-1)])

func open_draft():
	if draft_count<=0:
		return
	offers = draft_choices()
	present_draft()

func draft_choices(previous: Array = []) -> Array:
	var pools = draft_pool()
	var choices: Array = []
	var remaining: Array = (pools.general+pools.upgrades).filter(func(c): return not previous.has(c))
	var exclude: Array = previous if remaining.size()>=3 else []
	for slot in range(3):
		var upgrades: Array = pools.upgrades.filter(func(c): return not choices.has(c) and not exclude.has(c))
		var general: Array = pools.general.filter(func(c): return not choices.has(c) and not exclude.has(c))
		var card := ""
		if slot==2:
			card = draw_card(general+upgrades)
		elif (rng.randf()<0.33 and not upgrades.is_empty()) or general.is_empty():
			card = draw_card(upgrades)
		else:
			card = draw_card(general)
		if not card.is_empty():
			choices.append(card)
	return choices

func reroll_draft() -> bool:
	if not halted or draft_count<=0 or offers.is_empty() or lucky_rerolls<=0 or not fusion_choices.is_empty():
		return false
	var previous := offers
	var before: int = rng.state
	var choices := draft_choices(offers)
	if choices.size()!=offers.size() or choices.all(func(c): return offers.has(c)):
		rng.state = before
		return false
	lucky_rerolls -= 1
	offers = choices
	if not checkpoint():
		offers = previous
		lucky_rerolls += 1
		rng.state = before
		return false
	present_draft(false)
	return true

func present_draft(save := true):
	halted = true
	if save:
		checkpoint()
	sound.emit("level")
	draft_requested.emit(offers)

func choose_card(id: String):
	if not offers.has(id):
		return
	var old_hull := max_hull()
	cards[id] = rank(id)+1
	if id=="hull":
		hull += max_hull()-old_hull
		add_visual("hull",player,62.0,0.65)
	elif id=="repair":
		hull = minf(max_hull(),hull+max_hull()*Catalog.REPAIRS_FRACTION)
		add_visual("repair",player,64.0,0.65)
	profile.record_card(id,rank(id) if id in Catalog.OBJECTS else 0,level)
	draft_count -= 1
	offers.clear()
	halted = false
	if draft_count>0:
		open_draft()
	else:
		checkpoint()
	changed.emit()

func available_recipes() -> Array:
	var result: Array = []
	for recipe in Catalog.RECIPES:
		var needed: Dictionary = Catalog.RECIPES[recipe]
		var valid := true
		for id in needed:
			if rank(id)<needed[id]:
				valid = false
		if valid and not cards.has(recipe):
			result.append(recipe)
	return result

func resolve_fusion_pickup():
	fusion_choices=available_recipes()
	if fusion_choices.is_empty():
		announce("FUSION SPENT · No recipe was ready")
		return
	if fusion_choices.size()==1:
		fuse(fusion_choices[0])
		return
	halted = true
	checkpoint()
	fusion_requested.emit(fusion_choices)

func fuse(id: String):
	if not fusion_choices.has(id) or not available_recipes().has(id):
		return
	for card in Catalog.RECIPES[id]:
		cards.erase(card)
		consumed_cards[card] = true
	cards[id] = 1
	fusion_choices.clear()
	add_visual(id,player,83.0,0.58)
	profile.record_card(id,0,level)
	halted = false
	announce(Catalog.CARD_NAMES[id] + " equipped!")
	sound.emit("level")
	checkpoint()

func discard_fusion():
	if fusion_choices.is_empty():
		return
	fusion_choices.clear()
	halted = false
	announce("FUSION PICKUP DISCARDED")
	checkpoint()

func finish(win: bool):
	if ended:
		return
	ended = true
	halted = true
	var amount = payout()
	if not training:
		profile.data.points += amount
		profile.data.best_time = maxf(profile.data.best_time,wave)
		profile.data.best_level = maxi(profile.data.best_level,level)
		if win and mode=="Voyage":
			profile.data.endless = true
		profile.refresh_tavern()
		profile.data.resume = {}
		profile.flush()
	result_ready.emit({"win":win,"mode":mode,"clock":stamp(),"kills":killed-elites,
		"elites":elites,"bosses":bosses_down,"subtotal":subtotal,"multiplier":bonus(),"points":amount,"level":level})

func art(id: String,p: Vector2,size: Vector2,tint := Color.WHITE):
	draw_texture_rect_region(TERRAIN,Rect2(p-size/2.0,size),SPRITES[id],tint)

func poly(points: Array,color: Color):
	draw_colored_polygon(PackedVector2Array(points),color)

func _draw():
	var viewport = get_viewport_rect().size
	var center = viewport*0.5
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(Vector2.ZERO,viewport),Color("#071a32") if mode=="Gauntlet" else PALETTE.water)
	draw_set_transform(center-player)
	draw_water(viewport)
	if rank("storm_born")>0:
		draw_electrified_water()
	for item in terrain:
		if item.p.distance_to(player)<850:
			art(item.art,item.p-Vector2(0,item.r*0.13),Vector2(item.r*2.52,item.r*2.28))
	for wake in wakes:
		var side: Vector2 = wake.v.orthogonal()
		var p: Vector2 = wake.p
		var a: float = wake.life/0.52
		for s in [-1,1]:
			draw_line(p+side*s*7,p+side*s*15-wake.v*11,Color(0.36,0.72,0.94,a*0.66),2)
		if wake.get("boost",false):
			draw_line(p,p-wake.v*20,Color(0.46,0.97,0.9,a*0.63),2)
		if wake.get("burst",false):
			for flank in [-1,1]:
				var origin: Vector2 = p+side*flank*9
				draw_line(origin,origin-wake.v*44,Color(0.50,1.0,0.91,a*0.9),3)
		if wake.get("turning",false):
			draw_line(p-wake.v*6,p-wake.v*12+side*16,Color(0.63,0.87,0.97,a*0.64),2)
	for item in pickups:
		if item.kind!="xp" or item.p.distance_squared_to(player)>700000: continue
		draw_pickup(item)
	Boss.draw_arena(self)
	NewBoss.draw(self,true)
	Boss.draw_hazards(self,true)
	EnemyFleet.draw_fields(self)
	for effect in effects:
		if effect.kind in ["slick","ring"]:
			draw_effect(effect)
	for mine in mines:
		var height := sin(mine.age*6.0)*2.0
		Art.paint(self,"buoy",mine.p+Vector2(0,height),Vector2(29,29)*projectile_scale())
	for flame in flames:
		draw_flame(flame)
	for enemy in enemies:
		if enemy.p.distance_squared_to(player)<800000:
			draw_enemy(enemy)
	for shot in shots:
		draw_shot(shot)
	draw_player()
	for i in range(rank("boomerang")):
		var p = orbit_position(i)
		paint_directed("boomerang",p,Vector2.ONE*BOOMERANG_DRAW_SIZE*boomerang_scale(),elapsed*9.0+i)
	for effect in effects:
		if effect.kind not in ["slick","ring"]:
			draw_effect(effect)
	Boss.draw_hazards(self,false)
	NewBoss.draw(self,false)
	for item in pickups:
		if item.kind!="xp" and item.p.distance_squared_to(player)<700000:
			Power.chest(self,item)
	Power.reveal(self)
	draw_set_transform(Vector2.ZERO)
	Boss.draw_edge_warning(self,viewport)
	if mode=="Gauntlet": Gauntlet.storm(self)
	Power.rope(self)

func draw_water(viewport: Vector2):
	var first = Vector2i(floori((player.x-viewport.x/2)/74),floori((player.y-viewport.y/2)/74))
	var span = Vector2i(ceili(viewport.x/74)+2,ceili(viewport.y/74)+2)
	for y in range(first.y,first.y+span.y):
		for x in range(first.x,first.x+span.x):
			var signature = absi(hash(Vector2i(x,y)))
			if signature%8>1: continue
			var p = Vector2(74*x+signature%53,74*y+signature%47)
			var frame = int(elapsed*2.0+signature%5)%4 if profile.data.settings.water else 1
			var pace = 11.0+frame*2
			var color: Color = PALETTE.ripple if frame!=3 else Color("#123d72")
			draw_polyline(PackedVector2Array([p,p+Vector2(pace,0),p+Vector2(pace,3),p+Vector2(pace+11,3)]),color,2.0)

func draw_electrified_water():
	var radius := Catalog.STORM_BORN_RANGE*METRE
	var pulse := clampf(storm_born_wait/Catalog.STORM_BORN_INTERVAL,0.0,1.0)
	draw_circle(player,radius,Color(0.12,0.58,0.96,0.08+0.09*pulse))
	draw_arc(player,radius,0.0,TAU,80,Color(0.47,0.88,1.0,0.40+0.23*pulse),2.5,true)
	for streak in range(16):
		var phase := fposmod(elapsed*0.56+streak*0.618,1.0)
		var axis := Vector2.from_angle(streak*TAU/16.0+elapsed*0.3)
		var side := axis.orthogonal()
		var distance := lerpf(radius*0.19,radius*0.92,phase)
		var points := PackedVector2Array()
		for knot in range(5):
			var radial := axis*(distance+knot*radius*0.016)
			var lateral := side*(sin(knot*2.1+floorf(elapsed*15.0)+streak)*radius*0.028)
			points.append(player+(radial+lateral).limit_length(radius))
		var brightness := sin(phase*PI)*(0.45+0.35*pulse)
		draw_polyline(points,Color(0.20,0.71,1.0,brightness*0.6),5.0,true)
		draw_polyline(points,Color(0.73,0.97,1.0,brightness),1.5,true)

func draw_pickup(item: Dictionary):
	var p: Vector2 = item.p
	if item.kind=="xp":
		draw_circle(p,6,Color("#137e87"))
		poly([p+Vector2(0,-5),p+Vector2(5,0),p+Vector2(0,5),p+Vector2(-5,0)],PALETTE.teal)
		draw_rect(Rect2(p-Vector2(1,1),Vector2(2,2)),Color.WHITE)
		return
	if item.kind in ["repair_crate","xp_cache"]:
		Art.paint(self,item.kind,p+Vector2(0,sin(elapsed*4.2+p.x)*2.0),Vector2(33,33))
		return
	var color: Color = {"clock":PALETTE.teal,"shield":Color("#99bbff"),"bullet":PALETTE.orange,"magnet":PALETTE.red,"fusion":Color("#e2a9ff")}.get(item.kind,PALETTE.gold)
	draw_rect(Rect2(p-Vector2(12,12),Vector2(24,24)),PALETTE.navy)
	draw_rect(Rect2(p-Vector2(12,12),Vector2(24,24)),color,false,2)
	var letter: String = {"clock":"C","shield":"S","bullet":"B","magnet":"M","fusion":"F"}.get(item.kind,"?")
	draw_string(ThemeDB.fallback_font,p+Vector2(-5,5),letter,HORIZONTAL_ALIGNMENT_LEFT,-1,14,color)

func draw_effect(effect: Dictionary):
	match String(effect.kind):
		"boss_defeat":
			BossArt.draw_defeat(self,effect)
		"slick":
			draw_circle(effect.p,effect.radius,Color(0.17,0.11,0.32,0.64))
			draw_arc(effect.p,effect.radius*0.65,0,5.0,18,Color("#56366f"),3)
		"ring":
			var color: Color = PALETTE.teal if effect.stun else PALETTE.foam
			draw_arc(effect.p,effect.radius,effect.gap+0.48,effect.gap+TAU-0.48,48,color,4)
		"blast":
			draw_arc(effect.p,effect.radius,0,TAU,30,Color(1.0,0.63,0.30,minf(effect.t*2.8,0.87)),3.5)
			var alpha := clampf(effect.t/float(effect.get("duration",0.34)),0.0,1.0)
			var diameter: float = effect.radius*(1.9-0.55*alpha)
			Art.paint(self,effect.get("visual","blast"),effect.p,Vector2.ONE*diameter,Color(1,1,1,minf(1.0,alpha*1.45)))
		"muzzle":
			var bearing: Vector2 = effect.get("bearing",Vector2.RIGHT)
			paint_directed("muzzle",effect.p,Vector2(24,21),bearing.angle())
		"sprite":
			var alpha := clampf(effect.t/float(effect.duration),0.0,1.0)
			var lift := (1.0-alpha)*9.0
			var diameter: float = effect.radius*(2.0+0.4*(1.0-alpha))
			Art.paint(self,effect.visual,effect.p+Vector2.UP*lift,Vector2.ONE*diameter,Color(1,1,1,minf(1.0,alpha*1.5)))
		"lightning":
			draw_lightning(effect)

func draw_lightning(effect: Dictionary):
	var source: Vector2 = effect.p
	var target: Vector2 = effect.target
	var lateral := source.direction_to(target).orthogonal()
	var intervals := clampi(ceili(source.distance_to(target)/17.0),3,16)
	var path := PackedVector2Array([source])
	for index in range(1,intervals):
		var fraction := float(index)/intervals
		var zigzag := sin(source.x+index*5.13+floorf(elapsed*47.0))*9.0
		path.append(source.lerp(target,fraction)+lateral*zigzag*sin(fraction*PI))
	path.append(target)
	var fade := minf(effect.t*7.4,1.0)
	var size := minf(effect.get("size",1.0),get_viewport_rect().size.length()/12.0)
	var storm: bool = effect.get("storm",false)
	var glow := Color(0.25,0.78,1.0,0.66*fade) if storm else Color(0.17,0.65,1.0,0.5*fade)
	draw_polyline(path,glow,(7.0 if effect.depth==0 else 4.5)*size)
	draw_polyline(path,Color(0.76,1.0,1.0,fade),(3.0 if effect.depth==0 else 1.8)*size)
	if effect.t>0.12:
		Art.paint(self,"pin",target,Vector2(21,21)*size,Color(1,1,1,fade))

func draw_flame(flame: Dictionary):
	var p: Vector2 = flame.p
	var direction: Vector2 = flame.dir
	var flicker := 0.93+0.07*sin(elapsed*42.0)
	var breadth: float = flame.range*sin(flame.spread)*2.0*flicker
	var offset := get_viewport_rect().size*0.5-player
	draw_set_transform(offset+p,direction.angle())
	draw_texture_rect_region(Art.EFFECT_ATLAS,Rect2(0,-breadth/2.0,flame.range,breadth),Art.icon_region("jet"),
		Color(1,0.97+0.03*flicker,1,minf(1.0,flame.t*8.0)))
	draw_set_transform(offset)

func draw_shot(shot: Dictionary):
	var p: Vector2 = shot.p
	var color: Color = PALETTE.red if shot.from_enemy else PALETTE.gold
	var direction: Vector2 = shot.v.normalized()
	if shot.kind=="wheel":
		if shot.has("wheel_heading"):
			var trail := PackedVector2Array()
			for step in range(5,-1,-1):
				var age := maxf(0.0,shot.wheel_age-step*0.034)
				trail.append(player+firewheel_offset(shot,age))
			draw_polyline(trail,Color(1.0,0.45,0.16,0.47),4.0,true)
		paint_directed("firewheel",p,Vector2.ONE*shot.r*3.8,elapsed*13.0)
	elif shot.kind=="chain":
		paint_directed("chain",p,Vector2.ONE*shot.r*4.0,direction.angle())
	elif shot.kind=="harpoon":
		paint_directed("stun_harpoon",p-direction*7,Vector2.ONE*maxf(17.0,shot.r*4.0),direction.angle()+PI*0.25)
	else:
		draw_line(p-direction*12,p,Color(color,0.42),2)
		var projectile := "explosive" if not shot.from_enemy and shot.kind=="mortar" and rank("explosive")>0 else "round"
		Art.paint(self,projectile,p,Vector2.ONE*shot.r*2.45,Color("#ffb59f") if shot.from_enemy else Color.WHITE)

func paint_directed(sprite_id: String, p: Vector2, dimensions: Vector2, heading: float):
	var offset := get_viewport_rect().size*0.5-player
	draw_set_transform(offset+p,heading)
	Art.paint(self,sprite_id,Vector2.ZERO,dimensions)
	draw_set_transform(offset)

func draw_player():
	var alpha := 0.55 if invincible>0 and int(elapsed*18)%2 else 1.0
	var grow := body_radius/26.0
	var forward := Vector2.from_angle(angle)
	draw_sloop_hull(forward,grow,alpha)
	for gun in guns:
		draw_mounted_weapon(gun,grow,alpha)
	var mast_base := player+sloop_on_water(Vector2(-3,0),forward)*grow+Vector2.UP*5.0*grow
	draw_sloop_sail(mast_base,grow,alpha)
	if shield_time>0:
		draw_arc(player,body_radius+11,0,TAU,36,Color("#9af5ff"),2.5)
	if rank("planks")>0 and plank_rebuild<=0:
		Art.paint(self,"planks",player+Vector2(0,body_radius*0.72),Vector2(18,18))
	if rank("arms")>0:
		var radius: float = body_radius+Catalog.ARMS_RANGE[tier("arms")]*METRE
		for spoke in range(8):
			var theta = spoke*TAU/8.0 + elapsed*0.25
			draw_arc(player,radius,theta,theta+0.22,5,Color(0.69,0.89,0.81,0.32),1.5)

func draw_mounted_weapon(gun: Dictionary, grow: float, alpha: float):
	var anchor := gun_anchor(gun)
	if gun.type=="tesla":
		Art.paint(self,"tesla",anchor+Vector2.UP*10.0*grow,Vector2(22,27)*grow,Color(1,1,1,alpha))
		if gun.wait<0.45:
			draw_circle(gun_muzzle(gun,Vector2.ZERO),3.4*grow,Color(0.24,0.95,1.0,0.55*alpha))
		return
	var bearing := gun_direction(gun)
	if elapsed < float(gun.get("visual_until",0.0)):
		bearing = bearing.rotated(float(gun.get("visual_swing",0.0)))
	var muzzle := gun_muzzle(gun,bearing)
	var barrel_axis := anchor.direction_to(muzzle)
	var cradle := Rect2(anchor-Vector2(5,3)*grow,Vector2(10,7)*grow)
	draw_rect(cradle,Color(Color("#512f26"),alpha))
	draw_rect(cradle.grow(-grow),Color(Color("#d89b59"),alpha))
	draw_line(anchor-barrel_axis*3.0*grow,muzzle,Color(Color("#172338"),alpha),7.0*grow)
	var steel := Color("#9fc6c7") if gun.type=="harpoon" else Color("#8096b0")
	draw_line(anchor-barrel_axis*2.0*grow,muzzle-barrel_axis*2.0*grow,Color(steel,alpha),4.0*grow)
	draw_line(muzzle-barrel_axis*4.0*grow,muzzle,Color(Color("#354864"),alpha),6.0*grow)

func sloop_on_water(local: Vector2, forward: Vector2) -> Vector2:
	var on_water := forward*local.x+forward.orthogonal()*local.y
	return on_water*Vector2(1.0,0.73)

func draw_sloop_hull(forward: Vector2, grow: float, alpha: float):
	# Only the deck yaws. Layer heights remain vertical in screen space at every heading.
	var deck := PackedVector2Array()
	for point in SLOOP_DECK:
		deck.append(sloop_on_water(point,forward)*grow)
	for layer in SLOOP_HULL_LAYERS:
		var height: float = layer[0]
		var shrink: float = layer[1]
		var color: Color = layer[2]
		var outline := PackedVector2Array()
		for point in deck:
			outline.append(player+Vector2(0,height*grow)+(point*shrink).round())
		draw_colored_polygon(outline,Color(color,alpha))
	var plank_color := Color(Color("#754828"),alpha)
	for beam in [-8.0,0.0,8.0]:
		var start := player+sloop_on_water(Vector2(-22,beam),forward)*grow+Vector2.UP*7.0*grow
		var end_point := player+sloop_on_water(Vector2(19-absf(beam),beam),forward)*grow+Vector2.UP*7.0*grow
		draw_line(start.round(),end_point.round(),plank_color,1.5*grow)

func draw_sloop_sail(mast_base: Vector2, grow: float, alpha: float):
	# The sail's local up vector is screen up, independent of the ship's yaw.
	var vertices := PackedVector2Array()
	var texture_coords := PackedVector2Array()
	var atlas_size := SHIPS.get_size()
	for source in SLOOP_SAIL:
		vertices.append(mast_base+(source-SAIL_MAST_BASE)*(0.17*grow))
		texture_coords.append(source/atlas_size)
	draw_line(mast_base,mast_base+Vector2.UP*39.0*grow,Color(Color("#70462a"),alpha),4.0*grow)
	draw_polygon(vertices,PackedColorArray([Color(1,1,1,alpha)]),texture_coords,SHIPS)

func draw_enemy(enemy: Dictionary):
	var p: Vector2 = enemy.p
	var r: float = enemy.r
	var p_color = Color.WHITE if enemy.flash<=0 else Color(1.0,0.64,0.53)
	if enemy.pin>0:
		draw_arc(p,r+11,0,TAU,18,PALETTE.teal,2)
	if enemy.boss:
		Boss.draw_warning(self,enemy)
	if enemy.phase=="wind" and not enemy.boss and not EnemyFleet.draw_warning(self,enemy,E[enemy.kind].attack):
		var warning = PALETTE.orange
		match String(E[enemy.kind].attack):
			"ram": draw_line(p,p+enemy.dir*(r+64),warning,2)
			"grab": draw_arc(p,r+35,0,TAU,24,warning,2)
			"surface":
				draw_arc(enemy.aim,r+11,0,TAU,21,PALETTE.foam,2)
				for j in range(5):
					draw_circle(enemy.aim+Vector2.from_angle(j*TAU/5)*(r+5),3,PALETTE.foam)
			"gun": draw_line(p,p+enemy.dir*minf(BASE_RANGE,p.distance_to(player)),Color(1,.7,.24,.5),1.5)
			"boss":
				if enemy.kind in ["ink","baron"]:
					var radius := 103.0 if enemy.kind=="baron" else 88.0
					draw_circle(enemy.aim,radius,Color(1.0,0.31,0.19,0.15))
					draw_arc(enemy.aim,radius,0,TAU,44,warning,3)
				else:
					draw_arc(p,r+17,0,TAU,40,warning,3)
	if enemy.has("escort_at"):
		draw_dashed_line(p,enemy.escort_at,Color(0.42,1.0,0.77,0.66),2.5,7.0,true,true)
	if not enemy.batteries.is_empty():
		draw_fort(enemy)
	elif enemy.kind=="school":
		for i in range(5):
			var offset: Vector2 = enemy.dir*(-absf(i-2)*10)+enemy.dir.orthogonal()*(i-2)*10
			EnemyArt.draw_enemy(self,enemy,p+offset,56.0)
	else:
		var span := r*(3.1 if enemy.boss else 3.64)
		var height: float = enemy.get("air",0.0)
		if height>0:
			draw_circle(p,r*0.8,Color(0.01,0.04,0.08,0.3))
		if enemy.boss:
			BossArt.draw_boss(self,enemy,p+Vector2.UP*height,span,p_color)
		else:
			var scale := 1.35 if enemy.kind in ["spirit","lantern_wraith","abyss_eye","undertow_buoy"] else 1.0
			EnemyArt.draw_enemy(self,enemy,p+Vector2.UP*height,span*scale)
		if enemy.get("grabbed",false):
			draw_line(p,player,Color("#9d5ba2"),5)
	if enemy.get("slow",0.0)>0:
		Art.paint(self,"snare",p+Vector2(2,9),Vector2(23,18))
	if enemy.get("pin",0.0)>0:
		Art.paint(self,"pin",p+Vector2(0,-r),Vector2(16,16))
	if enemy.get("burn",0.0)>0:
		Art.paint(self,"burn",p+Vector2(7,-r*0.52+sin(elapsed*25.0+enemy.id)*2.5),Vector2(16,19))
	if enemy.boss or enemy.elite:
		var wide = r*1.6
		var bar = Rect2(p+Vector2(-wide/2,-r-18),Vector2(wide,5))
		draw_rect(bar,PALETTE.navy)
		bar.size.x *= clampf(enemy.hp/enemy.max,0,1)
		draw_rect(bar,PALETTE.red if enemy.boss else PALETTE.gold)

func draw_fort(enemy: Dictionary):
	var p: Vector2 = enemy.p
	var r: float = enemy.r
	EnemyArt.draw_enemy(self,enemy,p,r*3.4)
	for gun in enemy.batteries:
		var at: Vector2 = p+gun.offset
		draw_rect(Rect2(at-Vector2(8,8),Vector2(16,16)),Color("#35415b"))
		if gun.hp>0:
			var direction = at.direction_to(player)
			draw_line(at,at+direction*13,PALETTE.navy,7)
			draw_line(at-direction*2,at+direction*9,Color("#657a91"),3)
			if gun.winding:
				Art.paint(self,"glint",at+direction*15,Vector2(13,13),Color("#ffe9ab"))
