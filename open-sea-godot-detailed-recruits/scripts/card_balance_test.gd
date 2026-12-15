extends SceneTree
const Voyage = preload("res://scripts/voyage.gd")
const Profile = preload("res://scripts/profile.gd")
const Catalog = preload("res://scripts/catalog.gd")

var failures := 0

func _initialize():
	call_deferred("run")

func check(condition: bool,message: String):
	if not condition:
		failures += 1
		printerr("FAIL: ",message)

func make_voyage() -> Voyage:
	var g := Voyage.new()
	g.training = true
	g.halted = true
	g.profile = Profile.new()
	g.modules = [{"id":1,"type":"cannon","level":1,"side":0,"efficiency":0.0}]
	g.build_loadout()
	g.angle = 0.0
	root.add_child(g)
	return g

func target(g,at: Vector2) -> Dictionary:
	var enemy: Dictionary = g.spawn_enemy("row",at)
	enemy.hp = 1000.0
	enemy.max = 1000.0
	return enemy

func run():
	test_weapons()
	test_objects()
	test_fusions()
	test_legacy()
	print("OPEN SEA CARD BALANCE: ", "PASS" if failures==0 else "%d failure(s)" % failures)
	quit(failures)

func test_weapons():
	var g := make_voyage()
	g.command.fire = true
	g.cards = {"flame":4,"chain":4,"rate":1,"size":2}
	g.update_weapons(0.01)
	var cannon: Dictionary = g.shots.filter(func(s): return s.kind=="cannon")[0]
	var chain: Dictionary = g.shots.filter(func(s): return s.kind=="chain")[0]
	check(cannon.r==16.0 and chain.r==22.0,"Two size picks quadruple cannon and chain hitboxes")
	check(is_equal_approx(g.guns[0].wait,1.8) and is_equal_approx(g.guns[0].chain_wait,0.9),"Chain reload is half of the live cannon reload")
	check(g.flames[0].damage==31.0,"Tier IV flamethrower uses 31 DPS")
	g.update_weapons(0.91)
	check(g.shots.size()==3 and g.shots.back().kind=="chain","Chain fires independently while cannon is reloading")
	var enemy := target(g,Vector2(65,0))
	g.shots.assign([chain])
	g.update_shots(0.15,false)
	check(enemy.slow==3.0 and enemy.slow_factor==0.0,"Tier IV Chain Shot applies 100% slow for three seconds")
	var before: Vector2 = enemy.p
	enemy.phase = "ram"
	enemy.dir = Vector2.LEFT
	enemy.t = 1.0
	g.update_enemies(0.10)
	check(enemy.p==before,"Chain Shot stops a moving enemy")
	for i in range(4):
		g.cards["stun_harpoon"] = i+1
		enemy.harpoon_dps = 0.0
		g.shots.assign([{"from_enemy":false,"kind":"harpoon","t":1.0,"damage":20.0,"p":Vector2.ZERO,
			"v":Vector2(600,0),"r":4.0,"end":200.0,"travel":0.0}])
		g.update_shots(0.12,false)
		check(is_equal_approx(enemy.harpoon_dps,20.0*Catalog.HARPOON_DOT[i]),"Harpoon applies its card-tier damage per second")
	g.cards = {"size":2}
	g.enemies.clear()
	var primary := target(g,Vector2(75,0))
	var secondary := target(g,Vector2(212,0))
	g.discharge(Vector2.ZERO,primary,10.0,1,true)
	check(secondary.hp==995.0 and g.effects.back().size==4.0,"Projectile Size widens lightning arcs and scales their visual")
	g.free()

func test_objects():
	var g := make_voyage()
	g.cards = {"arms":4,"point_blank":1}
	var close := target(g,Vector2(100,0))
	var far := target(g,Vector2(145,0))
	g.update_objects(0.1)
	check(close.hp==996.0 and is_equal_approx(far.hp,996.8),"Small Arms gains Point-Blank Volley inside 8 m")
	g.enemies.clear()
	g.cards = {"boomerang":1}
	var enemy := target(g,g.orbit_position(0)+Vector2(30,0))
	var before: float = enemy.p.x
	g.update_objects(0.01)
	check(enemy.hp==988.0 and enemy.p.x>before,"Larger boomerang hits for 12 and pushes its target")
	g.enemies.clear()
	var base_orbit := g.orbit_position(0).distance_to(g.player)
	for picks in range(1,4):
		g.cards["size"] = picks
		check(g.boomerang_scale()==1.0+0.75*picks,"Boomerangs add 75% of base size per pick")
		var orbit := g.orbit_position(0).distance_to(g.player)
		check(is_equal_approx(orbit-base_orbit,24.0*picks),"The orbit moves out with room for the sprite")
	g.cards["size"] = 2
	var orbit_point := g.orbit_position(0)
	var boomerang_edge := target(g,orbit_point+Vector2(60,0))
	var beyond_boomerang := target(g,orbit_point+Vector2(64,0))
	g.update_objects(0.01)
	check(boomerang_edge.hp==988.0 and beyond_boomerang.hp==1000.0,"The hitbox uses the new size at the wider orbit")
	g.enemies.clear()
	g.cards = {"buoy":4,"size":1}
	g.buoy_wait = 0.0
	g.update_objects(0.02)
	var mine: Dictionary = g.mines[0]
	check(mine.radius==91.0 and mine.damage==36.0 and g.buoy_wait==3.0,"Tier IV buoy drops every three seconds with 7 m base radius")
	target(g,mine.p)
	var outside := target(g,mine.p+Vector2(150,0))
	g.update_objects(0.45)
	check(outside.hp==964.0 and g.effects.back().radius==182.0,"Projectile Size doubles the buoy's damage radius and visual")
	g.cards = {"hull":2,"iron":1}
	g.hull = 40.0
	g.offers.assign(["repair"])
	g.draft_count = 1
	g.choose_card("repair")
	check(g.max_hull()==155.0 and g.hull==117.5,"Emergency Repairs adds five capacity and heals half the resulting maximum")
	g.hurt(20.0)
	check(g.hull==102.5,"Iron Plating reduces a normal hit by five")
	g.free()

func test_fusions():
	var g := make_voyage()
	g.cards = {"flame":4,"boomerang":4,"lightning":4,"arms":4}
	check(g.available_recipes()==["firewheel","storm_born"],"Only the two active fusions are available")
	g.fusion_choices = g.available_recipes()
	g.fuse("storm_born")
	check(g.rank("storm_born")==1 and g.rank("lightning")==0 and g.rank("arms")==0,"Storm Born consumes Tier IV Lightning and Small Arms")
	var inside := target(g,Vector2(200,0))
	var opposite := target(g,Vector2(-200,0))
	var nearest := target(g,Vector2(280,0))
	var far := target(g,Vector2(310,0))
	g.update_objects(0.01)
	check(inside.hp==950.0 and opposite.hp==950.0 and nearest.hp==950.0 and far.hp==1000.0,
		"Storm Born hits every enemy in range and jumps to its nearest other target")
	g.update_objects(0.20)
	check(inside.hp==950.0,"Storm Born waits between pulses")
	g.update_objects(0.30)
	check(inside.hp==900.0 and nearest.hp==900.0,"Storm Born repeats every half second")
	g.fusion_choices = g.available_recipes()
	g.fuse("firewheel")
	g.enemies.clear()
	var victim := target(g,Vector2(100,0))
	g.terrain.assign([{"p":Vector2(160,0),"r":20.0,"art":"rocks"}])
	g.launch_firewheel(g.guns[0],Vector2.ZERO,Vector2.RIGHT,1.0)
	g.launch_firewheel(g.guns[0],Vector2.ZERO,Vector2.RIGHT,1.0)
	check(g.shots[0].t>0.0,"A new shot leaves the previous Firewheel in flight")
	var wheel: Dictionary = g.shots[0]
	g.update_firewheel(wheel,Voyage.FIREWHEEL_OUTBOUND)
	check(wheel.t>0.0 and wheel.p.is_equal_approx(Vector2(260,0)) and victim.hp==950.0 and victim.burn>0.0,
		"Firewheel crosses terrain, reaches 20 m and hits once for 50")
	g.update_firewheel(wheel,0.65)
	check(wheel.t>0.0 and absf(wheel.p.y)>10.0,"Firewheel circles during its return")
	g.player = Vector2(70,45)
	g.update_firewheel(wheel,Voyage.FIREWHEEL_RETURN)
	check(wheel.t==0.0 and wheel.p==g.player,"Firewheel disappears at the moving ship")
	g.free()

func test_legacy():
	var g := make_voyage()
	var packet: Dictionary = g.capture()
	packet.balance_version = 0
	packet.cards = {"hull":2,"rolling":1}
	packet.consumed_cards = {"firewheel":true,"screen":true,"arms":true,"buoy":true}
	packet.fusion_choices = ["screen"]
	packet.hull = 90.0
	g.restore(packet)
	check(g.rank("rolling")==0 and g.rank("firewheel")==1 and g.rank("arms")==4 and g.rank("buoy")==4,
		"Removed legacy fusions refund usable ingredients")
	check(g.fusion_choices.is_empty() and not g.consumed_cards.has("arms"),"Retired options are dropped from saved fusion selection")
	check(g.hull==120.0 and g.max_hull()==150.0,"Legacy Hull ranks keep the same amount of missing hull")
	g.restore(g.capture())
	check(g.hull==120.0,"A migrated voyage does not receive the Hull increase again")
	g.free()

