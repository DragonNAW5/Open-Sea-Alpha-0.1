extends RefCounted
# All encounter state lives in the voyage dictionaries so checkpoints preserve attacks.
const Catalog = preload("res://scripts/catalog.gd")
const M = 13.0
const HALF = Catalog.BOSS_ARENA_HALF
const WAVE_SPEED := 235.0
const WAVE_LIMIT := 390.0
const WAVE_GAP_SPACING := TAU / 4.0
const WAVE_GAP_HALF := deg_to_rad(24.0)
const WAVE_WIDTH := 7.0
const MOVES = {
	"clack":["Snip Snip","Throw","Bounce"], "gulp":["Motorboat","Eater","Fireball"],
	"ink":["Ink Layer","Ship Throw","Thrasher"], "baron":["Kamehameha","It's a Bird?","Pinwheel"]}
const WIND = {"Snip Snip":0.85,"Throw":0.8,"Bounce":0.9,"Motorboat":0.65,"Eater":0.55,"Fireball":1.0,"Ink Layer":1.0,"Ship Throw":1.2,"Thrasher":0.9,"Kamehameha":3.0,"It's a Bird?":0.8,"Pinwheel":0.85}
static func bound(p: Vector2, center: Vector2, radius: float) -> Vector2:
	var inset = HALF-Vector2.ONE*minf(radius,HALF.y-10.0)
	return p.clamp(center-inset,center+inset)

static func setup(g, e: Dictionary):
	e.arena = g.player
	e.p = bound(e.p,e.arena,e.r*0.65)
	e.move = ""
	e.attack_index = 0
	e.phase = "pursue"
	e.cd = 1.25
	e.t = 0.0
	e.grabbed = false
	e.air = 0.0
	e.hit = false

static func active(g) -> Dictionary:
	for e in g.enemies:
		if e.boss and e.hp>0 and e.has("arena"):
			return e
	return {}

static func constrain(g):
	var e = active(g)
	if e.is_empty(): return
	var p = bound(g.player,e.arena,g.body_radius)
	if not p.is_equal_approx(g.player):
		if e.kind=="ouroboros": g.hurt(e.damage*0.65)
		g.player = p
		g.motion *= 0.25

static func direction(a: Vector2,b: Vector2) -> Vector2:
	var d = a.direction_to(b)
	return Vector2.RIGHT if d.is_zero_approx() else d

static func start(g,e: Dictionary, forced: String = ""):
	var moves: Array = MOVES[e.kind]
	e.move = forced if not forced.is_empty() else moves[int(e.attack_index)%moves.size()]
	e.attack_index += 1
	e.phase = "wind"
	e.t = WIND[e.move]
	e.aim = g.player
	e.dir = direction(e.p,g.player)
	e.hit = false
	e.grabbed = false
	e.count = 0
	e.air = 0.0
	e.wall_hit = false
	match String(e.move):
		"Fireball": e.aim = bound(g.player+g.motion*0.65,e.arena,10.0)
		"Ink Layer":
			var side: Vector2 = e.dir.orthogonal()*M*10.0
			var fore: Vector2 = e.dir*M*10.0
			e.targets = [bound(e.aim-side,e.arena,20),bound(e.aim+side,e.arena,20),bound(e.aim-fore,e.arena,20),bound(e.aim+fore,e.arena,20)]
		"Ship Throw":
			e.aim = bound(g.player+g.motion*0.45,e.arena,20)
		"Snip Snip":
			e.dir = Vector2.RIGHT if g.player.x>=e.p.x else Vector2.LEFT
	g.announce(String(e.move),1.8)

static func done(e: Dictionary):
	if e.phase in ["wind","airborne"]:
		e.anim_release = 0.46
	e.phase = "pursue"
	e.cd = 2.2
	e.grabbed = false
	e.air = 0.0
	e.t = 0.0

static func tick(g,e: Dictionary,dt: float):
	if not e.has("arena"): setup(g,e)
	if e.phase=="pursue":
		e.cd -= dt
		var toward = direction(e.p,g.player)
		if e.cd<=0 and (e.p.distance_to(g.player)<M*37.0 or e.kind=="clack"):
			start(g,e)
			return
		var speed: float = float(Catalog.ENEMIES[e.kind].speed)*g.enemy_move_multiplier(e)
		var axis: Vector2 = toward
		if e.kind=="clack": axis = Vector2(0,signf(toward.y))
		if e.p.distance_to(g.player)>e.r+M*7.0:
			e.p = bound(e.p+axis*speed*dt,e.arena,e.r*0.65)
		else:
			e.p = bound(e.p+toward.orthogonal()*speed*0.35*dt,e.arena,e.r*0.65) if e.kind!="clack" else e.p
		e.dir = axis if not axis.is_zero_approx() else toward
		return
	e.t -= dt*(g.enemy_move_multiplier(e) if e.phase=="airborne" else 1.0)
	if e.phase=="wind":
		if e.t<=0: execute(g,e)
		return
	match String(e.phase):
		"dash": dash(g,e,dt)
		"peck": peck(g,e)
		"airborne":
			var fraction = clampf(1.0-e.t/float(e.air_duration),0,1)
			e.air = sin(PI*fraction)*120.0
			var origin: Vector2 = e.jump_origin
			e.p = origin.lerp(e.aim,fraction)
			if e.t<=0: land(g,e)
		"thrash": thrash(g,e,dt)
		_:
			if e.t<=0: done(e)

static func hit(g,e: Dictionary,mult: float, bypass: bool = false):
	g.hurt(float(e.damage)*mult,bypass)

static func stun(g,secs: float):
	if g.shield_time<=0: g.stun = maxf(g.stun,secs*g.crowd_control_multiplier())

static func push(g,dir: Vector2,power: float):
	if g.shield_time<=0: g.motion += dir*power*g.crowd_control_multiplier()

static func hazard(g,e: Dictionary,kind: String,p: Vector2,t: float,r: float,extra: Dictionary = {}):
	var h = {"kind":kind,"p":p,"t":t,"duration":t,"radius":r,"owner":e.id,"damage":e.damage,"hit":false}
	h.merge(extra,true)
	g.boss_hazards.append(h)

static func execute(g,e: Dictionary):
	match String(e.move):
		"Snip Snip","Throw","Motorboat","Pinwheel":
			e.phase = "dash"
			e.t = 1.6 if e.move=="Pinwheel" else 1.05
			if e.move=="Motorboat": e.dir = direction(e.p,g.player)
		"Bounce","It's a Bird?":
			e.phase = "airborne"
			e.air_duration = 3.0
			e.t = e.air_duration
			e.jump_origin = e.p
			e.aim = bound(g.player,e.arena,e.r*0.65)
		"Eater":
			e.phase = "peck"
			e.t = 0.0
		"Fireball":
			hazard(g,e,"fireball",e.p,0.85,22.0,{"origin":e.p,"target":e.aim,"damage":e.damage*0.85})
			done(e)
		"Ink Layer":
			for target in e.targets:
				hazard(g,e,"ink_ball",e.p,0.8,22.0,{"origin":e.p,"target":target,"damage":e.damage*0.65})
			done(e)
		"Ship Throw":
			var chosen: Dictionary = {}
			var dist = INF
			for item in g.terrain:
				var d: float = item.p.distance_to(e.p)
				if d<dist and d<M*35.0 and item.art=="wreck":
					chosen = item
					dist = d
			if not chosen.is_empty(): g.destroy_boss_terrain(chosen)
			hazard(g,e,"wreck",e.p,1.1,M*6.0,{"origin":e.p,"target":e.aim,"damage":e.damage*1.4,"payload":"wreck" if not chosen.is_empty() else "keg"})
			done(e)
		"Thrasher":
			e.phase = "thrash"
			e.t = 3.0
			e.next_throw = 0.0
		"Kamehameha":
			var origin: Vector2 = e.p+e.dir*e.r*0.55
			hazard(g,e,"beam",origin,0.7,88.0,{"target":origin+e.dir*1600.0,"damage":e.damage*1.8})
			hazard(g,e,"smoke",origin,3.5,40.0)
			done(e)

static func dash(g,e: Dictionary,dt: float):
	var d: Vector2 = e.dir
	if e.move=="Throw" and not e.grabbed:
		d = direction(e.p,g.player).rotated(sin(e.t*12.0)*0.6)
	elif e.move=="Pinwheel" and not e.grabbed:
		var aim = direction(e.p,g.player)
		d = d.rotated(clampf(angle_difference(d.angle(),aim.angle()),-dt*2.0,dt*2.0))
	var speed = 510.0 if e.move=="Motorboat" else (440.0 if e.move=="Pinwheel" else 360.0)
	var previous: Vector2 = e.p
	var wanted: Vector2 = previous+d*speed*dt*g.enemy_move_multiplier(e)
	e.p = bound(wanted,e.arena,e.r*0.65)
	e.dir = d
	if e.move=="Snip Snip":
		for item in g.terrain.duplicate():
			if g.segment_hit(previous,e.p,item.p,e.r*0.75+item.r): g.destroy_boss_terrain(item)
	if not e.hit and g.segment_hit(previous,e.p,g.player,e.r*0.78+g.body_radius):
		e.hit = true
		if e.move in ["Throw","Pinwheel"]:
			hit(g,e,0.35)
			e.grabbed = g.shield_time<=0
			if e.grabbed:
				e.dir = direction(e.arena,g.player)
		else:
			hit(g,e,1.1)
			push(g,d,280.0)
	if e.grabbed:
		if g.shield_time>0:
			e.grabbed = false
		else:
			var carry: Vector2 = e.p+e.dir*(e.r*0.8+g.body_radius)
			var limited = bound(carry,e.arena,g.body_radius)
			g.player = limited
			g.motion = Vector2.ZERO
			stun(g,0.22)
			if e.move=="Throw":
				var destination = far_wall(g.player,e.arena,g.body_radius)
				hazard(g,e,"throw_ship",g.player,0.7,g.body_radius,{"origin":g.player,"target":destination,"damage":e.damage*1.25})
				done(e)
				return
			if not limited.is_equal_approx(carry) and not e.wall_hit:
				e.wall_hit = true
				hit(g,e,1.6,true)
				stun(g,0.8)
				done(e)
				return
	if e.t<=0 or not wanted.is_equal_approx(e.p):
		if e.move=="Motorboat" and e.count<2:
			e.count += 1
			e.t = 1.0
			e.dir = direction(e.p,g.player)
			e.hit = false
		else: done(e)

static func far_wall(p: Vector2,center: Vector2,r: float) -> Vector2:
	var farthest = p
	for d in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
		var target = bound(p+d*2000.0,center,r)
		if target.distance_squared_to(p)>farthest.distance_squared_to(p): farthest = target
	return farthest

static func peck(g,e: Dictionary):
	if e.t>0: return
	if e.count>=3:
		done(e)
		return
	e.dir = direction(e.p,g.player)
	e.p = bound(e.p.move_toward(g.player,M*8.0*g.enemy_move_multiplier(e)),e.arena,e.r*0.65)
	var tip: Vector2 = e.p+e.dir*e.r*0.75
	hazard(g,e,"flash",tip,0.22,M*4.0)
	if tip.distance_to(g.player)<M*4.0+g.body_radius:
		hit(g,e,0.65)
		stun(g,0.15)
	e.count += 1
	e.t = 0.57

static func land(g,e: Dictionary):
	e.p = e.aim
	var radius: float = e.r+M*4.0
	hazard(g,e,"flash",e.p,0.5,radius)
	if g.player.distance_to(e.p)<radius+g.body_radius*0.5:
		hit(g,e,1.4)
		stun(g,1.1 if e.move=="It's a Bird?" else 2.0)
	var gap := wave_bearing(e.p,e.arena)
	for i in range(3):
		var delay := 0.28+i*0.38
		var duration := delay+(WAVE_LIMIT-radius)/WAVE_SPEED
		hazard(g,e,"wave",e.p,duration,radius,{"delay":delay,"gap_angle":gap,"damage":0.0 if e.move=="It's a Bird?" else e.damage*0.45,"push":300.0})
	done(e)

static func wave_bearing(center: Vector2, arena: Vector2) -> float:
	# One lane always points back into the arena when a boss lands near a wall.
	return direction(center,arena).angle()

static func wave_hits(offset: Vector2, body_radius: float, inner: float, outer: float, gap: float) -> bool:
	var distance := offset.length()
	var reach := body_radius+WAVE_WIDTH*0.5
	if distance+reach<inner or distance-reach>outer:
		return false
	var from_gap := wrapf(offset.angle()-gap,-WAVE_GAP_SPACING*0.5,WAVE_GAP_SPACING*0.5)
	if absf(from_gap)>=WAVE_GAP_HALF:
		return true
	# A ship can graze the end of a crest even with its center inside a gap.
	var edge := Vector2.from_angle(offset.angle()-from_gap+signf(from_gap if from_gap!=0.0 else 1.0)*WAVE_GAP_HALF)
	var nearest := edge*clampf(offset.dot(edge),inner,outer)
	return offset.distance_squared_to(nearest)<=reach*reach

static func update_wave(g,h: Dictionary,dt: float):
	# Resumed saves may contain waves from before the gaps were added.
	if not h.has("gap_angle"):
		var boss := active(g)
		h.gap_angle = wave_bearing(h.p,boss.get("arena",h.p))
	if h.radius>=WAVE_LIMIT:
		h.t = 0.0
		return
	var travel_time := dt-minf(dt,maxf(h.delay,0.0))
	h.delay = maxf(0.0,h.delay-dt)
	if travel_time<=0.0:
		return
	var previous: float = h.radius
	h.radius = minf(WAVE_LIMIT,previous+WAVE_SPEED*travel_time)
	if not h.hit and wave_hits(g.player-h.p,g.body_radius,previous,h.radius,h.gap_angle):
		h.hit = true
		if h.damage>0:
			g.hurt(h.damage)
		push(g,direction(h.p,g.player),h.push)
	if h.radius>=WAVE_LIMIT:
		h.t = 0.0

static func thrash(g,e: Dictionary,dt: float):
	e.dir = direction(e.p,g.player)
	e.p = bound(e.p+e.dir*175.0*dt*g.enemy_move_multiplier(e),e.arena,e.r*0.65)
	e.next_throw -= dt
	if e.next_throw<=0:
		e.next_throw = 0.65
		var tip: Vector2 = e.p+e.dir*(e.r+M*6.0)
		hazard(g,e,"flash",tip,0.22,M*4.0)
		if tip.distance_to(g.player)<M*4.0+g.body_radius:
			hit(g,e,0.75)
			push(g,e.dir,220.0)
		for item in g.terrain.duplicate():
			if item.p.distance_to(e.p)<e.r+M*7.0:
				g.destroy_boss_terrain(item)
				hazard(g,e,"wreck",item.p,0.65,M*4.0,{"origin":item.p,"target":g.player,"damage":e.damage*0.75,"payload":item.art})
				break
	if e.t<=0: done(e)

static func hazards(g,dt: float,frozen: bool):
	if frozen: return
	var spawned: Array = []
	for h in g.boss_hazards:
		h.t -= dt
		match String(h.kind):
			"ink_ball","wreck","fireball","throw_ship":
				var frac = clampf(1.0-float(h.t)/float(h.duration),0,1)
				var origin: Vector2 = h.origin
				h.p = origin.lerp(h.target,frac)
				if h.kind=="throw_ship" and g.shield_time<=0:
					g.player = h.p
					g.motion = Vector2.ZERO
					stun(g,0.15)
				if h.t<=0:
					if g.player.distance_to(h.target)<h.radius+g.body_radius:
						g.hurt(h.damage,h.kind=="throw_ship")
					if h.kind=="ink_ball":
						spawned.append({"kind":"slick","p":h.target,"radius":15.0*M,"t":12.0,"duration":12.0,"owner":h.owner,"damage":0.0,"hit":false})
					elif h.kind=="fireball":
						if g.player.distance_to(h.target)<h.radius+g.body_radius and g.shield_time<=0: g.boss_burn = maxf(g.boss_burn,3.0)
					elif h.kind=="wreck":
						for slick in g.boss_hazards:
							if slick.kind=="slick" and slick.p.distance_to(h.target)<slick.radius+h.radius:
								slick.kind = "burning_ink"
								slick.t = minf(slick.t,4.0)
								slick.damage = h.damage*0.2
					if h.kind in ["wreck","fireball"]:
						spawned.append({"kind":"flash","p":h.target,"radius":h.radius,"t":0.4,"duration":0.4,"owner":h.owner,"damage":0.0,"hit":false})
			"beam":
				if not h.hit and g.segment_hit(h.p,h.target,g.player,h.radius+g.body_radius*0.5):
					h.hit = true
					g.hurt(h.damage,true)
			"wave":
				update_wave(g,h,dt)
			"burning_ink":
				if g.player.distance_to(h.p)<h.radius: g.hurt(h.damage*dt,false,true)
	g.boss_hazards = g.boss_hazards.filter(func(h): return h.t>0)
	g.boss_hazards.append_array(spawned)
	if g.boss_burn>0:
		g.hurt(5.0*minf(dt,g.boss_burn)*(1.0+0.10*(g.boss_count+1) if g.mode=="Gauntlet" else 1.0),false,true)
		g.boss_burn = maxf(0,g.boss_burn-dt)

static func slow(g) -> float:
	for h in g.boss_hazards:
		if h.kind=="slick" and g.player.distance_to(h.p)<h.radius: return 1.0-0.34*g.crowd_control_multiplier()
	return 1.0

static func draw_arena(g):
	var e = active(g)
	if e.is_empty(): return
	if e.kind=="ouroboros": return
	var center: Vector2 = e.arena
	var rect = Rect2(center-HALF,HALF*2.0)
	g.draw_rect(rect,Color("#273d4a"),false,22.0)
	g.draw_rect(rect,Color("#c3ad78"),false,4.0)
	for y in range(9):
		for side in [-1,1]:
			var p = center+Vector2(side*HALF.x,-HALF.y+y*HALF.y/4.0)
			g.draw_circle(p,9,Color("#68543b"))
			g.draw_arc(p,9,0,TAU,12,Color("#efc675"),2)

static func draw_edge_warning(g,viewport: Vector2):
	var boss := active(g)
	if boss.is_empty() or boss.phase not in ["wind","dash","airborne","new_attack"]:
		return
	var offset: Vector2 = boss.p-g.player
	var edge := viewport*0.5-Vector2.ONE*29.0
	if absf(offset.x)<=edge.x and absf(offset.y)<=edge.y:
		return
	var factor := minf(edge.x/maxf(absf(offset.x),0.01),edge.y/maxf(absf(offset.y),0.01))
	var at := viewport*0.5+offset*factor
	var forward := offset.normalized()
	var side := forward.orthogonal()
	g.draw_circle(at,15.0,Color("#242134"))
	g.draw_colored_polygon(PackedVector2Array([at+forward*12.0,at-forward*7.0+side*8.0,at-forward*7.0-side*8.0]),Color("#ffba73"))

static func draw_hazards(g,under: bool):
	for h in g.boss_hazards:
		if (h.kind in ["slick","burning_ink","wave"])!=under: continue
		match String(h.kind):
			"slick","burning_ink":
				g.draw_circle(h.p,h.radius,Color(0.15,0.07,0.25,0.65) if h.kind=="slick" else Color(0.75,0.23,0.07,0.55))
				g.draw_arc(h.p,h.radius*0.8,0,TAU,48,Color("#8652a4") if h.kind=="slick" else Color("#ffb94f"),3.0)
			"wave":
				if h.delay<=0:
					var gap: float = h.get("gap_angle",0.0)
					var fade := clampf((WAVE_LIMIT-h.radius)/54.0,0.28,1.0)
					for lane in range(4):
						var start := gap+lane*WAVE_GAP_SPACING+WAVE_GAP_HALF
						var end := start+WAVE_GAP_SPACING-2.0*WAVE_GAP_HALF
						g.draw_arc(h.p,h.radius,start,end,24,Color(0.45,0.8,1.0,fade*0.45),WAVE_WIDTH+5.0,true)
						g.draw_arc(h.p,h.radius,start,end,24,Color(0.85,0.97,1.0,fade),WAVE_WIDTH,true)
			"ink_ball","wreck","fireball":
				var lift = sin(PI*clampf(1.0-float(h.t)/float(h.duration),0,1))*85.0
				var c = Color("#241333") if h.kind=="ink_ball" else (Color("#e86e26") if h.kind=="fireball" else Color("#925b33"))
				g.draw_arc(h.target,h.radius,0,TAU,24,Color("#f5a04d"),2.0)
				if h.kind=="wreck" and h.get("payload","keg")!="keg":
					g.art(h.payload,h.p+Vector2.UP*lift,Vector2(65,55))
				else:
					g.draw_circle(h.p+Vector2.UP*lift,18.0,c)
					g.draw_circle(h.p+Vector2.UP*lift+Vector2(-5,-5),6.0,c.lightened(0.45))
			"flash":
				g.draw_circle(h.p,h.radius,Color(1.0,0.57,0.18,0.18))
				g.draw_arc(h.p,h.radius,0,TAU,40,Color("#ffdb80"),4.0)
			"beam":
				g.draw_line(h.p,h.target,Color(0.23,0.55,1.0,0.5),h.radius*2.0)
				g.draw_line(h.p,h.target,Color("#75d7ff"),h.radius*1.5)
				g.draw_line(h.p,h.target,Color("#f6fcff"),h.radius*0.8)
			"smoke":
				var age = 1.0-float(h.t)/float(h.duration)
				for i in range(6):
					g.draw_circle(h.p+Vector2(sin(g.elapsed*3.5+i)*18.0,-age*110.0-i*10.0),13.0+i*3.0,Color(0.02,0.04,0.06,0.55*(1.0-age)))

static func draw_warning(g,e: Dictionary):
	var boss_position: Vector2 = e.p
	if e.phase=="thrash":
		for i in range(3):
			var axis: Vector2 = e.dir.rotated((i-1)*0.55+sin(g.elapsed*8.0+i)*0.22)
			var tip: Vector2 = boss_position+axis*(e.r+M*6.0)
			g.draw_line(boss_position,boss_position.lerp(tip,0.55)+axis.orthogonal()*18.0,Color("#77518b"),13.0)
			g.draw_line(boss_position.lerp(tip,0.55)+axis.orthogonal()*18.0,tip,Color("#a575b7"),9.0)
	if e.phase=="dash":
		for i in range(3):
			var wake_position: Vector2 = boss_position-e.dir*(e.r*0.7+i*25.0)
			g.draw_arc(wake_position,e.r*0.55+i*10.0,e.dir.angle()+PI*0.55,e.dir.angle()+PI*1.45,20,Color(0.68,0.9,1.0,0.52-i*0.12),4.0)
	if e.phase not in ["wind","airborne"]: return
	var aim: Vector2 = e.aim
	var warn = Color(1.0,0.45,0.14,0.65)
	match String(e.move):
		"Kamehameha":
			var origin: Vector2 = boss_position+e.dir*e.r*0.55
			g.draw_line(origin,origin+e.dir*1600.0,Color(0.3,0.7,1.0,0.16),176.0)
			g.draw_circle(origin,18.0+35.0*(1.0-clampf(e.t/3.0,0,1)),Color("#d9f8ff"))
		"Ink Layer":
			for target in e.get("targets",[]): g.draw_arc(target,22,0,TAU,24,warn,3.0)
		"Bounce","It's a Bird?","Fireball","Ship Throw":
			var slam: bool = e.move in ["Bounce","It's a Bird?"]
			var r: float = e.r+M*4.0 if slam else (22.0 if e.move=="Fireball" else M*6.0)
			g.draw_circle(aim,r,Color(1.0,0.35,0.15,0.12))
			g.draw_arc(aim,r,0,TAU,48,warn,3.0)
			if slam:
				var gap := wave_bearing(aim,e.arena)
				for lane in range(4):
					var axis := Vector2.from_angle(gap+lane*WAVE_GAP_SPACING)
					for i in range(3):
						var at := aim+axis*(r+48.0+i*56.0)
						var wing := axis.orthogonal()*12.0
						g.draw_polyline(PackedVector2Array([at-axis*12.0+wing,at,at-axis*12.0-wing]),Color(0.45,1.0,0.9,0.68),3.0,true)
		_:
			g.draw_line(boss_position,boss_position+e.dir*360.0,warn,4.0)

static func draw_duck(g,p: Vector2,r: float,d: Vector2,attacking: bool,tint: Color):
	# Simple pixel-inspired placeholder, independent of the old pufferfish atlas.
	var head = p+Vector2(d.x*0.42,-0.65)*r
	var color = Color("#f6d34d")*tint
	g.draw_circle(p,r*0.85,Color("#b97b24")*tint)
	g.draw_circle(p+Vector2.UP*r*0.12,r*0.78,color)
	g.draw_circle(head,r*0.52,color)
	g.draw_circle(p+Vector2(-d.x*0.24,0.03)*r,r*0.43,Color("#e2aa32")*tint)
	var face = 1.0 if d.x>=0 else -1.0
	var beak = head+Vector2(face*r*0.5,r*0.12)
	g.draw_rect(Rect2(beak-Vector2(r*0.22,r*0.10),Vector2(r*0.44,r*(0.26 if attacking else 0.17))),Color("#ef8b32")*tint)
	g.draw_circle(head+Vector2(face*r*0.18,-r*0.13),r*0.075,Color("#16232a"))
	g.draw_circle(head+Vector2(face*r*0.18,-r*0.15),r*0.025,Color.WHITE)
