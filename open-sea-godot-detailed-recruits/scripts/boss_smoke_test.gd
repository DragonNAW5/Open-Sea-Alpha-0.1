extends SceneTree
const Voyage = preload("res://scripts/voyage.gd")
const Boss = preload("res://scripts/boss_combat.gd")
const NewBoss = preload("res://scripts/new_bosses.gd")
const BossArt = preload("res://scripts/boss_art.gd")
const Profile = preload("res://scripts/profile.gd")
var failures: Array = []
func _initialize():
	call_deferred("run")

func check(ok: bool, message: String):
	if not ok:
		failures.append(message)
		printerr("FAIL: "+message)

func run():
	var g = Voyage.new()
	root.add_child(g)
	g.halted = true
	g.training = true
	g.profile = Profile.new()
	g.rng.seed = 20261210
	for kind in Boss.MOVES:
		for move in Boss.MOVES[kind]:
			g.player = Vector2.ZERO
			g.motion = Vector2.ZERO
			g.enemies.clear()
			g.boss_hazards.clear()
			g.effects.clear()
			g.boss_burn = 0.0
			g.stun = 0.0
			g.hull = 10000.0
			g.invincible = 0.0
			g.shield_time = 0.0
			g.terrain = [{"p":Vector2(-50,0),"r":20.0,"art":"wreck"}]
			var e: Dictionary = g.spawn_enemy(kind,Vector2(-180,0),false,true)
			Boss.setup(g,e)
			Boss.start(g,e,move)
			check(e.move==move and e.phase=="wind",move+" entered windup")
			check(BossArt.row(e)==1,move+" selects its windup pose")
			if move=="Bounce": check(g.stun==0.0,"Bounce windup leaves the player in control")
			var was_active = false
			var max_hazards = 0
			var max_count = 0
			for i in range(720):
				g.invincible = maxf(0,g.invincible-1.0/60.0)
				g.stun = maxf(0,g.stun-1.0/60.0)
				if e.phase!="pursue": Boss.tick(g,e,1.0/60.0)
				BossArt.advance(e,1.0/60.0)
				Boss.hazards(g,1.0/60.0,false)
				Boss.constrain(g)
				max_hazards = maxi(max_hazards,g.boss_hazards.size())
				max_count = maxi(max_count,int(e.get("count",0)))
				if e.phase not in ["wind","pursue"]: was_active=true
				if e.phase=="pursue" and i>300: break
			check(e.phase=="pursue",move+" returned to pursuit")
			check(was_active or max_hazards>0,move+" produced an attack phase or hazard")
			if move=="Motorboat": check(max_count==2,"Motorboat executed three charge cycles")
			if move=="Eater": check(max_count==3,"Eater executed three pecks")
			if move=="Ink Layer": check(max_hazards>=4,"Ink Layer produced four projectiles/slicks")
			if move=="Bounce" or move=="It's a Bird?": check(max_hazards>=3,move+" spawned three waves")
			print("MOVE ",move," — completed; hazards=",max_hazards)
	test_waves(g)
	test_animation(g)
	test_new_moves(g)
	test_eldritch_ranges(g)
	# Explicit beam, freeze, boundary, and persisted-state checks.
	g.enemies.clear()
	g.boss_hazards.clear()
	g.player=Vector2.ZERO
	g.hull=1000.0
	g.invincible=5.0
	var baron: Dictionary = g.spawn_enemy("baron",Vector2(-180,0),false,true)
	Boss.setup(g,baron)
	Boss.start(g,baron,"Kamehameha")
	check(is_equal_approx(baron.t,3.0),"Beam charge lasts three seconds")
	Boss.execute(g,baron)
	Boss.hazards(g,0.01,true)
	check(is_equal_approx(g.hull,1000.0),"Freeze suspends beam")
	Boss.hazards(g,0.01,false)
	check(g.hull<1000.0,"Beam bypasses normal invulnerability")
	g.player=Vector2(9999,9999)
	Boss.constrain(g)
	check(g.player.is_equal_approx(Boss.bound(g.player,baron.arena,g.body_radius)),"Arena clamps player")
	var snapshot: Dictionary = g.capture()
	check(snapshot.has("boss_hazards") and snapshot.enemies[0].has("arena"),"Snapshot includes encounter state")
	# Chests continue to use existing reward logic.
	g.player=Vector2.ZERO
	g.pickups.clear()
	g.drop("shield",g.player)
	g.update_pickups(0.01)
	check(g.shield_time==5.0 and g.profile.data.powerup_log.has("shield") and g.chest_reveals.size()>0,"Chest grants shield, reveals reward, and logs discovery")
	g.free()
	if failures.is_empty():
		print("OPEN SEA BOSS SMOKE: PASS")
		quit(0)
	else:
		printerr("OPEN SEA BOSS SMOKE: "+str(failures.size())+" failure(s)")
		quit(1)

func test_waves(g):
	for kind in ["clack","baron"]:
		for position in ["gap","crest","beyond"]:
			g.enemies.clear()
			g.boss_hazards.clear()
			g.player=Vector2.ZERO
			var boss: Dictionary = g.spawn_enemy(kind,Vector2.ZERO,false,true)
			Boss.setup(g,boss)
			boss.move = "Bounce" if kind=="clack" else "It's a Bird?"
			g.player = Vector2.from_angle(PI/4.0 if position=="crest" else 0.0)*(480.0 if position=="beyond" else 260.0)
			g.hull = 1000.0
			g.invincible = 0.0
			g.motion = Vector2.ZERO
			Boss.land(g,boss)
			var waves: Array = g.boss_hazards.filter(func(h): return h.kind=="wave")
			check(waves.size()==3 and waves[0].gap_angle==waves[2].gap_angle,kind+" reuses its gaps across all three waves")
			for step in range(170):
				Boss.hazards(g,1.0/60.0,false)
			check(g.boss_hazards.is_empty() and is_equal_approx(waves[2].radius,Boss.WAVE_LIMIT),kind+" waves expire at the travel limit")
			if position=="crest":
				check(g.motion.length()>0.0 and (g.hull<1000.0 if kind=="clack" else g.hull==1000.0),kind+" crest applies intended damage and push")
			else:
				check(g.hull==1000.0 and g.motion==Vector2.ZERO,kind+" leaves the "+position+" route safe")
	# A contact on the visible edge registers, and the same ship fits down the middle.
	var graze := Vector2.from_angle(Boss.WAVE_GAP_HALF-0.04)*260.0
	check(Boss.wave_hits(graze,26.0,259.0,261.0,0.0),"Crest edge can graze the hull")
	check(not Boss.wave_hits(Vector2(260,0),26.0,259.0,261.0,0.0),"A starter ship fits cleanly down the lane")
	var legacy := {"kind":"wave","p":Vector2.ZERO,"t":3.0,"radius":Boss.WAVE_LIMIT-2.0,"delay":0.0,"damage":10.0,"push":300.0,"hit":false}
	g.boss_hazards.assign([legacy])
	Boss.hazards(g,0.02,false)
	check(legacy.has("gap_angle") and g.boss_hazards.is_empty(),"Saved waves gain gaps and obey the travel limit")

func test_animation(g):
	for id in BossArt.TEXTURES:
		var atlas := BossArt.sheet(id)
		check(atlas!=null and atlas.get_size()==Vector2(1536,2048),id+" loads its 48-frame sprite sheet")
	g.enemies.clear()
	g.terrain.clear()
	g.player = Vector2.ZERO
	for kind in ["clack","gulp","ink","baron","dutchman","ironjaw","ouroboros","leviathan","cthulu"]:
		var boss: Dictionary = g.spawn_enemy(kind,Vector2(-200,0),false,true)
		Boss.setup(g,boss)
		g.update_enemies(0.01)
		g.update_enemies(0.2)
		check(BossArt.frame(boss,BossArt.row(boss))>0,kind+" advances its pose in the voyage update")
		check(BossArt.defeat(boss).kind=="boss_defeat",kind+" supplies a defeat animation")
		if kind=="cthulu":
			for stage in [[0.9,"cthulu"],[0.7,"cthulu_annoyance"],[0.4,"cthulu_danger"],[0.2,"cthulu_enraged"]]:
				boss.hp = boss.max*stage[0]
				check(BossArt.variant(boss)==stage[1],"Cthulu selects "+stage[1])
		g.enemies.clear()

func test_new_moves(g):
	for kind in NewBoss.MOVES:
		var moves: Array = NewBoss.MOVES[kind]
		for index in range(moves.size()):
			g.enemies.clear()
			g.boss_hazards.clear()
			g.player = Vector2.ZERO
			g.motion = Vector2.ZERO
			g.hull = 10000.0
			var boss: Dictionary = g.spawn_enemy(kind,Vector2(-200,0),false,true)
			Boss.setup(g,boss)
			boss.attack_index = index
			if kind=="cthulu":
				boss.last_phase = int(index/3.0)
				boss.hp = boss.max*[0.95,0.70,0.40][boss.last_phase]
			NewBoss.next_move(g,boss)
			check(boss.move==moves[index] and BossArt.row(boss)==1,moves[index]+" enters its windup")
			var attacked := false
			for step in range(640):
				NewBoss.tick(g,boss,1.0/60.0)
				BossArt.advance(boss,1.0/60.0)
				if BossArt.row(boss) in [2,3,4]:
					attacked = true
				if boss.phase=="pursue":
					break
			check(attacked and boss.phase=="pursue",moves[index]+" plays its attack and finishes")
	g.enemies.clear()
	g.boss_hazards.clear()

func test_eldritch_ranges(g):
	g.player = Vector2.ZERO
	var boss: Dictionary = g.spawn_enemy("cthulu",Vector2.ZERO,false,true)
	Boss.setup(g,boss)
	for kind in ["sweep","cross"]:
		var distance := NewBoss.EYE_SWEEP_RANGE if kind=="sweep" else NewBoss.WORLDBREAKER_RANGE
		for outside in [false,true]:
			g.boss_hazards.clear()
			g.player = Vector2(distance+80.0 if outside else distance-60.0,0.0)
			g.hull = 1000.0
			g.invincible = 0.0
			NewBoss.create(g,boss,kind,Vector2.ZERO,0.01,25.0,{"angle":-0.0085 if kind=="sweep" else 0.0})
			NewBoss.update_hazards(g,0.01,false)
			check(g.hull==1000.0 if outside else g.hull<1000.0,kind+" honors its finite range")
