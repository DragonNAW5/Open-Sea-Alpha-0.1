extends RefCounted
const Catalog = preload("res://scripts/catalog.gd")
const M = 13.0
const HALF = Catalog.BOSS_ARENA_HALF
const SERPENT_HALF := HALF-Vector2(50.0,100.0)
const SERPENT_ROWS := 6
const SERPENT_ROW_WIDTH := SERPENT_HALF.x*2.0
const SERPENT_ROW_STEP := SERPENT_HALF.y*2.0/(SERPENT_ROWS-1)
const EYE_SWEEP_RANGE := 430.0
const WORLDBREAKER_RANGE := 330.0
const MOVES = {
	"dutchman":["Dead Man's Broadside","Lightning Fleet","All Hands on Deck"],
	"ironjaw":["Sharknado","Full Metal Charge","Braces Off"],
	"cthulu":["Tentacle Tap","The Stare","Bad Breath","Personal Space","Eye Contact","Uninvited Guests","Worldbreaker","Gaze of Madness","The End of Days"]}
static func bound(p: Vector2,center: Vector2,margin: float) -> Vector2:
	var h = HALF-Vector2.ONE*margin
	return p.clamp(center-h,center+h)
static func dir(a: Vector2,b: Vector2) -> Vector2:
	var v = a.direction_to(b)
	return Vector2.RIGHT if v.is_zero_approx() else v
static func create(g,e: Dictionary,k: String,p: Vector2,t: float,r: float,extra: Dictionary = {}):
	var h = {"kind":k,"owner":e.id,"p":p,"t":t,"duration":t,"radius":r,"damage":e.damage,"hit":false,"new":true}
	h.merge(extra,true)
	g.boss_hazards.append(h)
static func summon(g,e: Dictionary,kind: String,p: Vector2):
	var minion: Dictionary = g.spawn_enemy(kind,bound(p,e.arena,25),g.rng.randf()<0.08)
	minion.summoned_by = e.id
	if g.mode=="Gauntlet": minion.damage *= 1.0+0.10*(g.boss_count+1)
static func reset(e: Dictionary):
	if e.phase=="wind":
		e.anim_release = 0.46
	e.phase="pursue"
	e.cd=2.0
	e.t=0.0
	e.hit=false
static func next_move(g,e: Dictionary):
	var moves: Array = MOVES[e.kind]
	var index = int(e.attack_index)
	if e.kind=="cthulu":
		var phase = 0 if e.hp/e.max>0.75 else (1 if e.hp/e.max>0.50 else 2)
		if int(e.get("last_phase",-1))!=phase: index=0
		e.last_phase=phase
		e.move=moves[phase*3+index%3]
	else: e.move=moves[index%moves.size()]
	e.attack_index=index+1
	e.aim=g.player
	e.dir=dir(e.p,g.player)
	e.t=0.85
	e.phase="wind"
	e.count=0
	e.hit=false
	g.announce(e.move,1.5)
static func regular(g,e: Dictionary,dt: float):
	var delta: Vector2 = g.player-e.p
	var move_time: float = dt*g.enemy_move_multiplier(e)
	var config: Dictionary = Catalog.ENEMIES[e.kind]
	var speed: float = config.speed
	if config.attack=="contact":
		e.dir=dir(e.p,g.player)
		e.p+=e.dir*speed*move_time
		if delta.length()<e.r+g.body_radius: g.hurt(e.damage)
		return
	if not e.has("orbit"): e.orbit=0.0
	if e.phase=="ram":
		var prev: Vector2 = e.p
		e.p=g.move_object(e.p,e.dir*286.0*move_time,e.r*0.65)
		if not e.hit and g.segment_hit(prev,e.p,g.player,e.r+g.body_radius):
			e.hit=true
			g.hurt(e.damage)
		e.t-=dt
		if e.t<=0: e.phase="pursue"; e.orbit=0.0; e.strike_at=g.elapsed-0.19
	elif e.phase=="wind":
		e.t-=dt
		if e.t<=0: e.phase="ram"; e.t=0.85; e.hit=false
	else:
		var radial: Vector2 = dir(g.player,e.p)
		var distance = delta.length()
		if distance>130.0: e.dir=dir(e.p,g.player)
		else:
			e.dir=(radial.orthogonal()+radial*clampf((100.0-distance)/45.0,-1,1)).normalized()
			e.orbit+=speed/100.0*move_time
		e.p=g.move_object(e.p,e.dir*speed*move_time,e.r*0.65)
		if e.orbit>=TAU:
			e.phase="wind"
			e.t=config.wind
			e.dir=dir(e.p,g.player)
static func tick(g,e: Dictionary,dt: float):
	if e.kind=="leviathan": leviathan(g,e,dt); return
	if e.kind=="ouroboros": serpent(g,e,dt); return
	if e.phase=="pursue":
		var buffed: bool = float(e.get("escort_buff_until",0.0))>g.elapsed
		e.cd-=dt*(1.4 if buffed else 1.0)
		e.dir=dir(e.p,g.player)
		if e.p.distance_to(g.player)>e.r+120.0: e.p=bound(e.p+e.dir*float(Catalog.ENEMIES[e.kind].speed)*dt*g.enemy_move_multiplier(e),e.arena,e.r*0.65)
		if e.cd<=0: next_move(g,e)
		return
	e.t-=dt
	if e.phase=="wind":
		if e.t<=0: execute(g,e)
		return
	if e.phase=="dash":
		var prev: Vector2 = e.p
		e.p=bound(e.p+e.dir*510.0*dt*g.enemy_move_multiplier(e),e.arena,e.r*0.65)
		if not e.hit and g.segment_hit(prev,e.p,g.player,e.r+g.body_radius):
			e.hit=true
			g.hurt(e.damage*(1.5 if e.count==2 else 0.9))
			g.motion+=e.dir*(420.0 if e.count==2 else 180.0)
		if e.t<=0:
			e.count+=1
			if e.count>=3: reset(e)
			else: e.t=0.8; e.dir=dir(e.p,g.player); e.hit=false
		return
	if e.phase=="new_attack":
		e.next_tick-=dt
		if e.next_tick<=0:
			e.next_tick=0.42 if e.hp/e.max<=0.25 and e.kind=="cthulu" else 0.7
			pulse(g,e)
		if e.t<=0: reset(e)
static func volley(g,e: Dictionary,count: int,spread: float,kind: String="energy"):
	var aim = dir(e.p,g.player)
	for i in range(count):
		var d = aim.rotated((i-(count-1)*0.5)*spread)
		create(g,e,"bolt",e.p+d*e.r*0.55,3.2,9.0,{"velocity":d*300.0,"damage":e.damage*0.62,"style":kind})
static func impact(g,e: Dictionary,p: Vector2,r: float,t: float,damage: float):
	create(g,e,"strike",bound(p,e.arena,10),t,r,{"damage":damage})
static func execute(g,e: Dictionary):
	match String(e.move):
		"Dead Man's Broadside":
			volley(g,e,5,0.14)
			for i in range(3): impact(g,e,g.player+g.motion*(0.45+i*0.2),48.0,1.0+i*0.35,e.damage)
			e.phase="new_attack";e.t=0.8;e.next_tick=0.65
		"Lightning Fleet":
			e.phase="new_attack";e.t=3.0;e.next_tick=0.0
		"All Hands on Deck":
			var crew := ["ghost_schooner","spirit","spirit","spirit","lantern_wraith","spirit","spirit","spirit"]
			for i in range(crew.size()): summon(g,e,crew[i],e.p+Vector2.from_angle(i*TAU/crew.size())*e.r*1.25)
			reset(e)
		"Sharknado":
			for i in range(3): create(g,e,"tornado",e.p+Vector2.from_angle(i*TAU/3.0)*150.0,10.0,35.0,{"next":0.5+i*0.3,"damage":e.damage*0.65})
			reset(e)
		"Full Metal Charge": e.phase="dash";e.t=0.8;e.dir=dir(e.p,g.player)
		"Braces Off":
			e.phase="new_attack";e.t=2.0;e.next_tick=0.0
		"Tentacle Tap": impact(g,e,g.player,36.0,0.9,e.damage*0.45);reset(e)
		"The Stare":
			for i in range(3): create(g,e,"eye",e.p+Vector2.from_angle(i*TAU/3.0)*e.r,7.0,16.0,{"damage":e.damage*0.4,"hp":15.0})
			reset(e)
		"Bad Breath":
			for i in range(7): create(g,e,"bubble",e.p,3.0+i*0.12,23.0,{"velocity":e.dir.rotated((i-3)*0.24)*100.0,"damage":e.damage*0.45})
			reset(e)
		"Personal Space":
			for i in range(6): create(g,e,"tentacle",bound(g.player+Vector2.from_angle(i*TAU/6.0)*180.0,e.arena,25),3.0+i*0.45,35.0,{"damage":e.damage*0.85})
			reset(e)
		"Eye Contact": create(g,e,"sweep",e.p,3.5,25.0,{"angle":e.dir.angle()-1.3,"damage":e.damage*0.9});reset(e)
		"Uninvited Guests":
			for i in range(3): create(g,e,"portal",bound(e.p+Vector2.from_angle(i*TAU/3.0)*190.0,e.arena,25),8.0,30.0,{"next":1.0,"hp":35.0})
			reset(e)
		"Worldbreaker":
			for i in range(4): create(g,e,"cross",e.arena,1.3+i*0.2,25.0,{"angle":i*PI/4.0,"damage":e.damage*1.45})
			reset(e)
		"Gaze of Madness","The End of Days": e.phase="new_attack";e.t=8.0 if e.move=="The End of Days" else 4.0;e.next_tick=0.0
static func pulse(g,e: Dictionary):
	match String(e.move):
		"Dead Man's Broadside": volley(g,e,5,0.14)
		"Lightning Fleet":
			var origin: Vector2=e.p
			for enemy in g.enemies:
				if enemy.kind=="spirit" and enemy.hp>0 and origin.distance_to(enemy.p)<240.0:
					create(g,e,"arc",origin,0.35,12.0,{"target":enemy.p,"damage":0.0})
					origin=enemy.p
					break
			if origin.distance_to(g.player)<260.0: create(g,e,"arc",origin,0.55,22.0,{"target":g.player,"damage":e.damage*0.9})
		"Braces Off": volley(g,e,5+e.count*2,0.17+0.04*e.count,"iron");e.count+=1
		"Gaze of Madness": create(g,e,"gaze",e.p,0.8,42.0,{"target":g.player,"damage":e.damage*1.3})
		"The End of Days":
			for i in range(3): impact(g,e,g.player+Vector2.from_angle(g.rng.randf()*TAU)*g.rng.randf_range(0,140),45.0,0.85,e.damage*1.1)
static func leviathan(g,e: Dictionary,dt: float):
	if not e.has("cycle"): e.cycle=0.0;e.p=e.arena+Vector2(0,-160);e.next_tick=0.0
	e.cycle=fposmod(e.cycle+dt,20.0)
	var t: float=e.cycle
	e.move="Undertow" if t<8.0 else ("The Maw" if t<13.0 else "Waterworks")
	e.phase="whirlpool"
	var radius: float=140.0+minf(t,8.0)*24.0
	e.whirl_radius=radius
	if t<13.0:
		var dist: float=g.player.distance_to(e.p)
		if dist<radius+100.0 and dist>0.01:
			var pull=(1.0-clampf(dist/(radius+100.0),0,1))*(420.0 if t>=8.0 else 230.0)
			g.player=g.move_object(g.player,dir(g.player,e.p)*pull*dt,g.body_radius*0.73)
		if dist<48.0:
			g.hurt(e.damage*1.4)
			g.player=bound(e.p+dir(e.p,g.player)*radius*0.85,e.arena,g.body_radius)
			g.motion=dir(e.p,g.player)*420.0
	else:
		e.next_tick-=dt
		if e.next_tick<=0:
			e.next_tick=0.8
			for i in range(3): impact(g,e,g.player+g.motion*0.4+Vector2.from_angle(i*TAU/3.0+t)*85.0,50.0,1.1,e.damage)
static func serpent(g,e: Dictionary,dt: float):
	if not e.has("sweep"):
		e.sweep=0.0;e.reset_time=0.0;e.kegs=false;e.perimeter=0.0
	var move_time: float = dt*g.enemy_move_multiplier(e)
	e.perimeter=fposmod(e.perimeter+move_time*130.0,4.0*(HALF.x+HALF.y))
	e.phase="serpent"
	if e.reset_time>0.0:
		e.reset_time-=dt;e.move="Beneath the Surface";return
	e.move="The Serpent's Game"
	if not e.kegs:
		e.kegs=true
		for i in range(5):
			var offset := Vector2(g.rng.randf_range(-SERPENT_HALF.x+75.0,SERPENT_HALF.x-75.0),g.rng.randf_range(-SERPENT_HALF.y,SERPENT_HALF.y))
			create(g,e,"keg",e.arena+offset,90.0,18.0,{"lit":false,"damage":0.0})
	e.sweep+=move_time*150.0
	var path=snake_path(e)
	if path.size()>1:
		e.dir = path[-2].direction_to(path[-1])
	e.p=path[-1]
	if e.p.distance_to(g.player)<45.0+g.body_radius:
		g.hurt(e.damage*1.4);restart_snake(g,e);return
	for i in range(1,path.size()):
		if g.segment_hit(path[i-1],path[i],g.player,29.0+g.body_radius):
			g.hurt(e.damage*0.65)
			var at=Geometry2D.get_closest_point_to_segment(g.player,path[i-1],path[i])
			g.player=bound(at+dir(at,g.player)*(30.0+g.body_radius),e.arena,g.body_radius)
	for h in g.boss_hazards:
		if h.kind=="keg" and h.get("lit",false) and h.t>0 and e.p.distance_to(h.p)<65.0:
			e.hp=maxf(0,e.hp-e.max*0.10);h.t=0.0;restart_snake(g,e);return
	if e.sweep>=SERPENT_ROWS*SERPENT_ROW_WIDTH+(SERPENT_ROWS-1)*SERPENT_ROW_STEP: restart_snake(g,e)
static func snake_path(e: Dictionary) -> PackedVector2Array:
	var result=PackedVector2Array()
	var left: Vector2=e.arena-SERPENT_HALF
	var remaining: float=e.sweep
	var p=left
	result.append(p)
	for row in range(SERPENT_ROWS):
		var d=Vector2.RIGHT if row%2==0 else Vector2.LEFT
		var length=minf(SERPENT_ROW_WIDTH,remaining)
		if length<=0: break
		p+=d*length;result.append(p);remaining-=length
		if remaining<=0 or row==SERPENT_ROWS-1: break
		length=minf(SERPENT_ROW_STEP,remaining);p+=Vector2.DOWN*length;result.append(p);remaining-=length
		if remaining<=0: break
	return result
static func restart_snake(g,e: Dictionary):
	e.sweep=0.0;e.reset_time=3.0;e.kegs=false
	for h in g.boss_hazards:
		if h.owner==e.id and h.kind=="keg": h.t=0.0
static func damage_scale(e: Dictionary) -> float:
	if e.kind=="leviathan" and float(e.get("cycle",0.0))>=13.0: return 0.0
	if e.kind=="ouroboros": return 0.20
	return 1.0
static func shots(g):
	for shot in g.shots:
		if shot.from_enemy or shot.t<=0: continue
		for h in g.boss_hazards:
			if h.t<=0 or not h.get("new",false): continue
			if h.kind in ["keg","eye","portal"] and shot.p.distance_to(h.p)<h.radius+shot.r+12.0:
				var wheel: bool = shot.kind=="wheel"
				if wheel:
					var id: int = shot.get("wheel_id",0)
					var contacts: Dictionary = h.get("wheel_contacts",{})
					if contacts.has(id):
						continue
					contacts[id] = true
					h.wheel_contacts = contacts
				if h.kind=="keg":
					if not h.lit: h.lit=true;h.t=2.0;h.duration=2.0
				else:
					h.hp-=shot.damage
					if h.hp<=0: h.t=0.0
				if not wheel:
					shot.t=0.0
					break
static func update_hazards(g,dt: float,frozen: bool):
	if frozen: return
	for h in g.boss_hazards.duplicate():
		if not h.get("new",false) or h.t<=0: continue
		var e: Dictionary={}
		for enemy in g.enemies:
			if enemy.id==h.owner: e=enemy;break
		if e.is_empty() or e.hp<=0: h.t=0.0;continue
		# Legacy hazard loop decrements t; process impact before that happens.
		var expire: bool=h.t<=dt
		match String(h.kind):
			"bolt":
				var before: Vector2=h.p
				h.p+=h.velocity*dt
				if g.segment_hit(before,h.p,g.player,h.radius+g.body_radius): g.hurt(h.damage);h.t=0.0
			"eye":
				h.p+=dir(h.p,g.player)*72.0*dt
				if h.p.distance_to(g.player)<h.radius+g.body_radius: g.hurt(h.damage);h.t=0.0
			"bubble":
				h.p+=h.velocity*dt
				if expire and h.p.distance_to(g.player)<h.radius+g.body_radius: g.hurt(h.damage)
			"strike","tentacle":
				if expire and h.p.distance_to(g.player)<h.radius+g.body_radius: g.hurt(h.damage)
				if h.kind=="tentacle" and not expire and h.p.distance_to(g.player)<h.radius+g.body_radius:
					g.player=bound(h.p+dir(h.p,g.player)*(h.radius+g.body_radius),e.arena,g.body_radius)
			"tornado","portal":
				h.next-=dt
				if h.kind=="tornado":
					h.p=bound(h.p+dir(h.p,g.player).rotated(0.8)*95.0*dt,e.arena,35)
					if h.p.distance_to(g.player)<h.radius+g.body_radius:
						g.hurt(h.damage);g.motion+=dir(h.p,g.player)*120.0
				if h.next<=0:
					h.next=2.5
					var specialist := "ironback_shark" if h.kind=="tornado" else "abyss_eye"
					var has_specialist: bool = g.enemies.any(func(minion): return minion.kind==specialist and minion.hp>0.0)
					var kind := "shark" if h.kind=="tornado" else "spirit"
					if not has_specialist and g.rng.randf()<0.35:
						kind = specialist
					summon(g,e,kind,h.p)
			"arc","gaze":
				if expire and g.segment_hit(h.p,h.target,g.player,h.radius+g.body_radius): g.hurt(h.damage,h.kind=="gaze")
			"sweep":
				h.angle+=dt*0.85
				if g.segment_hit(h.p,h.p+Vector2.from_angle(h.angle)*EYE_SWEEP_RANGE,g.player,h.radius+g.body_radius): g.hurt(h.damage)
			"cross":
				if expire:
					var d=Vector2.from_angle(h.angle)*WORLDBREAKER_RANGE
					if g.segment_hit(h.p-d,h.p+d,g.player,h.radius+g.body_radius): g.hurt(h.damage)
			"keg":
				if h.lit and expire:
					var path=snake_path(e)
					var contact: bool=e.p.distance_to(h.p)<80.0
					for i in range(1,path.size()):
						if g.segment_hit(path[i-1],path[i],h.p,85.0): contact=true
					if contact: e.hp=maxf(0,e.hp-e.max*0.10)
					g.effects.append({"kind":"blast","p":h.p,"radius":85.0,"t":0.4})
static func draw(g,under: bool):
	for e in g.enemies:
		if not e.boss or e.hp<=0: continue
		if e.kind=="ouroboros" and under:
			var rect=Rect2(e.arena-HALF,HALF*2.0)
			g.draw_rect(rect,Color("#2b694d"),false,35.0)
			for i in range(ceili(4.0*(HALF.x+HALF.y)/80.0)):
				var t=fposmod(i*80.0+float(e.get("perimeter",0)),4.0*(HALF.x+HALF.y))
				var p: Vector2=e.arena-HALF
				if t<HALF.x*2: p+=Vector2(t,0)
				elif t<HALF.x*2+HALF.y*2: p+=Vector2(HALF.x*2,t-HALF.x*2)
				elif t<HALF.x*4+HALF.y*2: p+=Vector2(HALF.x*4+HALF.y*2-t,HALF.y*2)
				else: p+=Vector2(0,4.0*(HALF.x+HALF.y)-t)
				g.draw_circle(p,17.0,Color("#438f61"));g.draw_arc(p,15.0,0,TAU,12,Color("#c6ad60"),2.0)
			if e.has("sweep") and e.reset_time<=0:
				var path=snake_path(e)
				if path.size()>1:
					draw_serpent_body(g,path)
		if e.kind=="leviathan" and under:
			var r: float=e.get("whirl_radius",140.0)
			for i in range(8): g.draw_arc(e.p,r*(i+1)/8.0,g.elapsed*(1.8+i*0.2)+i, g.elapsed*(1.8+i*0.2)+i+4.0,60,Color(0.2,0.7,0.85,0.5),5.0)
	for h in g.boss_hazards:
		if not h.get("new",false) or under: continue
		var c=Color("#8be8d1") if h.kind in ["arc","bolt","tornado"] else Color("#c78dff")
		match String(h.kind):
			"arc","gaze": g.draw_line(h.p,h.target,Color(c,0.65),h.radius*2.0)
			"sweep": g.draw_line(h.p,h.p+Vector2.from_angle(h.angle)*EYE_SWEEP_RANGE,Color(c,0.65),h.radius*2.0)
			"cross":
				var d=Vector2.from_angle(h.angle)*WORLDBREAKER_RANGE
				g.draw_line(h.p-d,h.p+d,Color(1,0.45,0.2,0.45),h.radius*2.0)
			"strike","tentacle":
				g.draw_circle(h.p,h.radius,Color(1,0.35,0.15,0.15));g.draw_arc(h.p,h.radius,0,TAU,36,Color("#ffc36d"),3.0)
			"keg":
				g.draw_rect(Rect2(h.p-Vector2(10,12),Vector2(20,24)),Color("#b17b43"));g.draw_rect(Rect2(h.p-Vector2(10,4),Vector2(20,5)),Color("#463a32"))
				if h.lit: g.draw_circle(h.p+Vector2(0,-12),5,Color("#ffbd40"))
			_:
				g.draw_circle(h.p,h.radius,Color(c,0.4));g.draw_arc(h.p,h.radius,0,TAU,24,c,2.5)

static func draw_serpent_body(g,path: PackedVector2Array):
	g.draw_polyline(path,Color("#163d34"),62.0,true)
	g.draw_polyline(path,Color("#21634b"),50.0,true)
	for i in range(1,path.size()):
		var at := path[i-1]
		var length := at.distance_to(path[i])
		var forward := at.direction_to(path[i])
		var side := forward.orthogonal()
		for step in range(floori(length/23.0)):
			var center := at+forward*(step*23.0+10.0)
			if center.distance_squared_to(g.player)>760000.0:
				continue
			var back := center-forward*9.0
			var nose := center+forward*13.0
			var plate := PackedVector2Array([back+side*18.0,center+side*23.0,
				nose,center-side*23.0,back-side*18.0,back-forward*2.0])
			var shade := Color("#347e5d") if step%2==0 else Color("#2b7355")
			g.draw_colored_polygon(plate,shade)
			plate.append(plate[0])
			g.draw_polyline(plate,Color("#174738"),2.0,true)
			g.draw_colored_polygon(PackedVector2Array([center+side*3.0,center-forward*7.0-side*5.0,
				center+forward*9.0-side*2.0]),Color("#b09c56"))
