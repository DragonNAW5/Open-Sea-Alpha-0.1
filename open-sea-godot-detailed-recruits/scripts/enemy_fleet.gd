extends RefCounted
const Catalog = preload("res://scripts/catalog.gd")

const SPECIAL_RANGES := {"dive":150.0,"ink":218.0,"wake":142.0,"undertow":148.0,"gaze":225.0,"broadside":145.0}
const INK_RADIUS := 6.0*Catalog.METRE
const WAKE_RADIUS := 17.0
const PULL_RADIUS := 112.0
const DIVE_RADIUS := 26.0
const GAZE_LENGTH := 225.0
const GAZE_WIDTH := 17.0
const WARN := Color("#ffc270")
const TEAL := Color("#98f5e2")

static func support(g,e: Dictionary,dt: float):
	var nearest: Dictionary = {}
	var distance := 260.0*260.0
	for candidate in g.enemies:
		if candidate.hp<=0.0 or candidate.kind not in ["ghost_schooner","ghost_brig","dutchman"]:
			continue
		var squared: float = e.p.distance_squared_to(candidate.p)
		if squared<distance:
			distance = squared
			nearest = candidate
	var destination: Vector2 = g.player
	e.erase("escort_at")
	if not nearest.is_empty():
		destination = nearest.p
		e.escort_at = destination
		nearest.escort_buff_until = g.elapsed+0.13
	var relative: Vector2 = destination-e.p
	if relative.length_squared()>3600.0:
		e.dir = relative.normalized()
		e.p += e.dir*float(Catalog.ENEMIES[e.kind].speed)*dt*g.enemy_move_multiplier(e)

static func release(g,e: Dictionary,attack: String) -> bool:
	match attack:
		"dive":
			e.p = e.aim
			g.effects.append({"kind":"blast","p":e.aim,"radius":DIVE_RADIUS,"t":0.35})
			if g.player.distance_to(e.aim)<DIVE_RADIUS+g.body_radius*0.65:
				g.hurt(e.damage)
		"ink":
			if g.enemy_fields.filter(func(f): return f.kind=="ink").size()<2:
				g.enemy_fields.append({"kind":"ink","p":e.aim,"end":e.aim,"delay":0.27,"t":3.7,"radius":INK_RADIUS,"damage":e.damage})
		"wake":
			var point: Vector2 = e.p
			var tip: Vector2 = point+e.dir*132.0
			if g.enemy_fields.filter(func(f): return f.kind=="wake").size()<2:
				g.enemy_fields.append({"kind":"wake","p":point,"end":tip,"delay":0.42,"t":1.55,"radius":WAKE_RADIUS,"damage":0.0})
			e.phase = "ram"
			e.t = 0.51
			e.hit = false
		"undertow":
			if g.enemy_fields.filter(func(f): return f.kind=="pull").size()<2:
				g.enemy_fields.append({"kind":"pull","p":e.p,"end":e.p,"delay":0.11,"t":1.05,"radius":PULL_RADIUS,"damage":0.0})
			e.cd = 3.4
		"gaze":
			var tip: Vector2 = e.p+e.dir*GAZE_LENGTH
			g.add_lightning(e.p,tip,1,0.75)
			if g.segment_hit(e.p,tip,g.player,GAZE_WIDTH+g.body_radius*0.65) and g.sight(e.p,g.player):
				g.hurt(e.damage)
			e.cd = 2.25
		_:
			return false
	return true

static func touches(g,field: Dictionary) -> bool:
	if field.kind=="wake":
		return g.segment_hit(field.p,field.end,g.player,field.radius+g.body_radius*0.55)
	return g.player.distance_to(field.p)<field.radius+g.body_radius*0.45

static func update_fields(g,dt: float,frozen: bool):
	if frozen:
		return
	for field in g.enemy_fields:
		if field.delay>0.0:
			field.delay -= dt
			if field.delay<=0.0 and field.damage>0.0 and touches(g,field):
				g.hurt(field.damage)
			continue
		field.t -= dt
		if field.kind=="pull" and touches(g,field) and g.shield_time<=0.0:
			var delta: Vector2 = field.p-g.player
			var strength: float = 145.0*clampf(delta.length()/50.0,0.0,1.0)*g.crowd_control_multiplier()
			g.player = g.move_object(g.player,delta.normalized()*strength*dt,g.body_radius*0.73)
	g.enemy_fields = g.enemy_fields.filter(func(f): return f.t>0.0)

static func slow(g) -> float:
	for field in g.enemy_fields:
		if field.delay<=0.0 and field.kind in ["wake","ink"] and touches(g,field):
			return 1.0-0.29*g.crowd_control_multiplier()
	return 1.0

static func draw_fields(g):
	for field in g.enemy_fields:
		var opacity := minf(field.t,0.7)
		var color := Color("#ad83df") if field.kind=="ink" else Color("#76dcea")
		if field.kind=="wake":
			g.draw_line(field.p,field.end,Color(color,opacity*0.4),field.radius*2.0,true)
			g.draw_line(field.p,field.end,Color(color,opacity*0.9),3.0,true)
		else:
			g.draw_circle(field.p,field.radius,Color(color,opacity*0.24))
			g.draw_arc(field.p,field.radius,0.0,TAU,54,Color(color,opacity),2.5,true)
			if field.kind=="pull":
				g.draw_arc(field.p,field.radius*clampf(field.t,0.15,0.9),0.0,TAU,44,Color(color,opacity),1.75,true)

static func draw_warning(g,e: Dictionary,attack: String) -> bool:
	var origin: Vector2 = e.p
	var aim: Vector2 = e.aim
	var radius := 0.0
	match attack:
		"dive":
			radius = DIVE_RADIUS
			g.draw_circle(aim,radius,Color(0.03,0.09,0.17,0.65))
		"ink":
			radius = INK_RADIUS
			g.draw_circle(aim,radius,Color(0.46,0.2,0.62,0.20))
		"undertow":
			aim = origin
			radius = PULL_RADIUS
			g.draw_arc(aim,radius*0.68,0.0,TAU,40,Color(TEAL,0.6),1.75,true)
		"wake":
			g.draw_line(origin,origin+e.dir*132.0,Color(TEAL,0.52),WAKE_RADIUS*2.0,true)
			return true
		"gaze":
			g.draw_line(origin,origin+e.dir*GAZE_LENGTH,Color(WARN,0.37),GAZE_WIDTH*2.0,true)
			g.draw_line(origin,origin+e.dir*GAZE_LENGTH,WARN,2.0,true)
			return true
		"broadside":
			for i in [-1,0,1]:
				var axis: Vector2 = e.dir.rotated(i*0.12)
				g.draw_line(origin,origin+axis*SPECIAL_RANGES.broadside,Color(WARN,0.55),2.0,true)
			return true
		_:
			return false
	g.draw_arc(aim,radius,0.0,TAU,48,WARN,2.75,true)
	return true

