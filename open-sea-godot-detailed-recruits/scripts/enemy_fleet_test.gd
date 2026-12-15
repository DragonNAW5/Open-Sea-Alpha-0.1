extends SceneTree
const Catalog = preload("res://scripts/catalog.gd")
const Voyage = preload("res://scripts/voyage.gd")
const Profile = preload("res://scripts/profile.gd")
const EnemyArt = preload("res://scripts/enemy_art.gd")
const Fleet = preload("res://scripts/enemy_fleet.gd")
const Boss = preload("res://scripts/boss_combat.gd")
const NewBoss = preload("res://scripts/new_bosses.gd")

class TestProfile extends Profile:
	var writable := true
	func flush() -> bool:
		return writable

var failures := 0

func _initialize():
	call_deferred("run")

func check(condition: bool,message: String):
	if not condition:
		failures += 1
		printerr("FAIL: ",message)

func run():
	test_coins()
	test_rosters_and_arena()
	test_enemies()
	test_sheets()
	print("OPEN SEA FLEETS: ", "PASS" if failures==0 else "%d failure(s)" % failures)
	quit(failures)

func game(profile: Profile,mode := "Voyage",resume := {}) -> Voyage:
	var result := Voyage.new()
	root.add_child(result)
	result.initialize(profile,mode,resume)
	result.halted = true
	return result

func test_coins():
	var profile := TestProfile.new()
	profile.data.points = 150
	profile.data.global_levels = {}
	profile.data.resume = {}
	check(profile.global_price("lucky_coin")==75 and profile.buy_global("lucky_coin"),"Merchant sells a Lucky Coin at 75 points")
	profile.writable = false
	check(not profile.buy_global("lucky_coin") and profile.data.points==75 and profile.global_level("lucky_coin")==1,"Failed purchase leaves coins and points intact")
	profile.writable = true
	var g := game(profile)
	check(g.lucky_rerolls==1 and not g.reroll_draft(),"One owned coin gives one charge usable on a draft only")
	g.draft_count = 2
	g.open_draft()
	var first := g.offers.duplicate()
	profile.writable = false
	check(not g.reroll_draft() and g.lucky_rerolls==1 and g.offers==first,"A failed checkpoint restores the draft and charge")
	profile.writable = true
	check(g.reroll_draft() and g.lucky_rerolls==0 and g.draft_count==2,"Reroll spends one charge and keeps queued picks")
	check(g.offers.size()==3 and not g.offers.any(func(c): return first.has(c)),"Reroll gives three fresh cards")
	var saved: Dictionary = profile.data.resume.duplicate(true)
	var resumed := game(profile,"Voyage",saved)
	check(resumed.lucky_rerolls==0 and resumed.offers==g.offers and not resumed.reroll_draft(),"Resume keeps the exact draft with no rerolls left")
	check(resumed.draft_count==2,"Resume keeps the number of picks")
	g.choose_card(g.offers[0])
	check(g.draft_count==1 and not g.reroll_draft(),"A later level-up doesn't restore the used charge")
	check(profile.buy_global("lucky_coin") and not profile.buy_global("lucky_coin"),"Another coin can be bought, subject to available points")
	var next := game(profile,"Endless")
	next.draft_count = 1
	next.open_draft()
	check(next.lucky_rerolls==2 and next.reroll_draft() and next.reroll_draft() and not next.reroll_draft(),"Two owned coins provide two total rerolls in the next voyage")
	next.free()
	resumed.free()
	g.free()

func test_rosters_and_arena():
	var profile := TestProfile.new()
	var g := game(profile)
	g.training = true
	g.rng.seed = 3200
	for boss in Catalog.BOSS_FLEETS:
		g.boss_order = [boss]
		var signature: String = Catalog.BOSS_FLEETS[boss].signature
		g.wave = 38.0
		var appeared := false
		for i in range(90):
			appeared = appeared or g.next_enemy_kind()==signature
		check(not appeared,"Signature appears only in the last 30 seconds")
		g.wave = 67.0
		for i in range(90):
			appeared = appeared or g.next_enemy_kind()==signature
		check(appeared,"The upcoming boss can spawn "+signature)
		g.spawn_enemy(signature,Vector2(500,0))
		g.spawn_enemy(signature,Vector2(550,0))
		appeared = false
		for i in range(90):
			appeared = appeared or g.next_enemy_kind()==signature
		check(not appeared,"Signature enemies respect their active cap")
		g.enemies.clear()
	g.mode = "Endless"
	g.boss_count = 9
	g.boss_cycle = 0
	var upcoming := g.next_boss_kind()
	var order := g.boss_order.duplicate()
	g.next_enemy_kind()
	g.start_boss()
	var active := Boss.active(g)
	check(g.boss_cycle==1 and g.boss_order==order and active.kind==upcoming,"Endless uses the advertised boss across shuffle boundaries")
	check(Boss.HALF==Vector2(840,600) and NewBoss.HALF==Boss.HALF,"Both boss systems share the expanded barricade")
	check(Boss.bound(Vector2(2000,2000),Vector2.ZERO,0)==Vector2(840,600),"The expanded bounds affect movement")
	var path := NewBoss.snake_path({"arena":Vector2.ZERO,"sweep":20000.0})
	check(path[0]==Vector2(-790,-500) and path[-1]==Vector2(-790,500),"Ouroboros covers the expanded arena with six lanes")
	g.free()

func cast(g: Voyage,id: String,origin: Vector2,aim: Vector2) -> Dictionary:
	var e := g.spawn_enemy(id,origin)
	e.aim = aim
	e.dir = origin.direction_to(aim)
	g.execute_attack(e,Catalog.ENEMIES[id])
	return e

func test_enemies():
	var g := game(TestProfile.new())
	g.training = true
	g.enemies.clear()
	g.terrain.clear()
	g.hull = 1000.0
	check(cast(g,"scuttle_crab",Vector2(90,0),Vector2.ZERO).phase=="ram","Scuttle Crab commits to a charge")
	var before := g.hull
	cast(g,"gull_skimmer",Vector2(110,0),Vector2.ZERO)
	check(g.hull<before,"Gull Skimmer damage is centered on its dive")
	for i in range(3):
		cast(g,"inkspitter",Vector2(120,0),Vector2.ZERO)
	check(g.enemy_fields.size()==2 and Fleet.slow(g)==1.0,"Ink has a telegraph and a slick cap")
	Fleet.update_fields(g,0.4,false)
	check(Fleet.slow(g)<1.0,"Mature ink slows ships")
	g.enemy_fields.clear()
	var ghost := g.spawn_enemy("ghost_schooner",Vector2(65,0))
	var wraith := g.spawn_enemy("lantern_wraith",Vector2(60,0))
	Fleet.support(g,wraith,0.016)
	check(wraith.escort_at==ghost.p and ghost.escort_buff_until>g.elapsed,"Lantern Wraith grants a visible reload tether")
	var shark := g.spawn_enemy("ironback_shark",Vector2(60,0))
	shark.dir = Vector2.RIGHT
	var hp: float = shark.hp
	g.hit_enemy(shark,20.0,shark.p+Vector2.RIGHT*70.0)
	check(is_equal_approx(shark.hp,hp-11.0),"Ironback absorbs frontal damage")
	hp = shark.hp
	g.hit_enemy(shark,20.0,shark.p+Vector2.UP*70.0)
	check(is_equal_approx(shark.hp,hp-20.0),"Ironback flanks take full damage")
	check(cast(g,"wake_eel",Vector2(90,0),Vector2.ZERO).phase=="ram" and g.enemy_fields[0].kind=="wake","Wake Eel drops a finite trail")
	g.enemy_fields.clear()
	g.player = Vector2(70,0)
	cast(g,"undertow_buoy",Vector2.ZERO,g.player)
	Fleet.update_fields(g,0.15,false)
	Fleet.update_fields(g,0.1,false)
	check(g.player.x<70.0,"Undertow Buoy pulls a ship inside its warning")
	g.shots.clear()
	cast(g,"breakwater_cutter",Vector2(130,0),g.player)
	check(g.shots.size()==3 and g.shots[0].push>0.0 and g.shots[0].end==145.0,"Breakwater fires three short-range pushing shots")
	g.invincible = 0.0
	before = g.hull
	cast(g,"abyss_eye",Vector2(0,90),g.player)
	check(g.hull<before,"Abyss Eye hits on its telegraphed line")
	g.free()

func test_sheets():
	for kind in Catalog.ENEMIES:
		if kind in Catalog.BOSS_IDS:
			continue
		var size := EnemyArt.cell_size(kind)
		var normal := EnemyArt.sheet(kind,false)
		var elite := EnemyArt.sheet(kind,true)
		check(normal!=null and elite!=null and normal!=elite,"Normal and elite atlases exist for "+kind)
		if normal!=null and elite!=null:
			check(normal.get_size()==Vector2(size*5,size*10) and elite.get_size()==normal.get_size(),"Sheet contains all frames and facings for "+kind)

