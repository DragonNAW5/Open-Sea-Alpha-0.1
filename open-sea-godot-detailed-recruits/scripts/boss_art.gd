extends RefCounted
const Combat = preload("res://scripts/boss_combat.gd")
const NewBoss = preload("res://scripts/new_bosses.gd")
const CELL := 256.0
const FRAMES := 6
const DEFEAT_TIME := 0.78
const SIDE_ON := ["gulp","baron","dutchman","ironjaw"]
const SPECIAL_MOVES := {
	"leviathan":["Undertow","The Maw","Waterworks"],
	"ouroboros":["The Serpent's Game","Beneath the Surface"],
}
const TEXTURES = {
	"clack":preload("res://assets/boss_art/clack.png"), "gulp":preload("res://assets/boss_art/gulp.png"),
	"ink":preload("res://assets/boss_art/ink.png"), "baron":preload("res://assets/boss_art/baron.png"),
	"dutchman":preload("res://assets/boss_art/dutchman.png"), "ironjaw":preload("res://assets/boss_art/ironjaw.png"),
	"ouroboros":preload("res://assets/boss_art/ouroboros.png"), "leviathan":preload("res://assets/boss_art/leviathan.png"),
	"cthulu":preload("res://assets/boss_art/cthulu.png"), "cthulu_annoyance":preload("res://assets/boss_art/cthulu_annoyance.png"),
	"cthulu_danger":preload("res://assets/boss_art/cthulu_danger.png"), "cthulu_enraged":preload("res://assets/boss_art/cthulu_enraged.png")}
static var sheets: Dictionary = {}

static func texture(kind: String) -> Texture2D:
	return TEXTURES.get(kind)

static func variant(e: Dictionary) -> String:
	if e.kind!="cthulu": return e.kind
	var ratio: float = e.hp/e.max
	if ratio<=0.25: return "cthulu_enraged"
	if ratio<=0.5: return "cthulu_danger"
	if ratio<=0.75: return "cthulu_annoyance"
	return "cthulu"

static func sheet(id: String) -> Texture2D:
	if not sheets.has(id):
		sheets[id] = load("res://assets/boss_sheets/%s.png" % id)
	return sheets[id]

static func attack_row(e: Dictionary) -> int:
	var moves: Array = Combat.MOVES.get(e.kind,NewBoss.MOVES.get(e.kind,SPECIAL_MOVES.get(e.kind,[])))
	return 2+maxi(0,moves.find(e.get("move","")))%3

static func row(e: Dictionary) -> int:
	if e.phase=="wind": return 1
	if e.phase!="pursue" or e.get("anim_release",0.0)>0.0: return attack_row(e)
	if not e.get("move","").is_empty() and e.cd>1.3: return 5
	return 0

static func advance(e: Dictionary,dt: float):
	e.anim_release = maxf(0.0,e.get("anim_release",0.0)-dt)
	var current := row(e)
	# These fields travel with encounter state in a saved voyage.
	e.anim_age = float(e.get("anim_age",0.0))+dt if e.get("anim_row",-1)==current else 0.0
	e.anim_row = current
	if absf(e.dir.x)>0.18:
		e.anim_right = e.dir.x>0.0

static func frame(e: Dictionary,current: int) -> int:
	var age: float = e.get("anim_age",0.0)
	match current:
		0: return posmod(floori(age*7.0),FRAMES)
		1:
			var duration: float = Combat.WIND.get(e.move,0.85)
			return clampi(floori((1.0-e.t/duration)*FRAMES),0,FRAMES-1)
		5: return mini(FRAMES-1,floori(age*12.0))
		_:
			if e.phase=="peck":
				return clampi(floori((0.57-e.t)*12.0),0,FRAMES-1)
			if e.phase=="pursue":
				return clampi(floori((0.46-e.get("anim_release",0.0))*14.0),0,FRAMES-1)
			return posmod(floori(age*12.0),FRAMES)

static func draw_frame(g,id: String,p: Vector2,span: float,current: int,column: int,flip: bool,tint: Color):
	var size := Vector2.ONE*span*(CELL/206.0)
	var at := p-size*Vector2(0.5,0.59)
	var region := Rect2(column*CELL,current*CELL,CELL,CELL)
	if flip: size.x = -size.x
	g.draw_texture_rect_region(sheet(id),Rect2(at,size),region,tint)

static func draw_serpent_head(g,p: Vector2,span: float,row_index: int,column: int,heading: float,tint: Color):
	var atlas := sheet("ouroboros")
	var size := span*(CELL/206.0)
	var forward := Vector2.from_angle(heading)
	var down := -forward.orthogonal()
	if forward.x < -0.01:
		down = -down
	# Keep the horns upright on westbound lanes and point the snout into the vertical turns.
	var corner := p-forward*size*0.50-down*size*0.56
	var points := PackedVector2Array([
		corner,corner+forward*size,corner+(forward+down)*size,corner+down*size,
	])
	var begin := Vector2(column,row_index)*CELL/atlas.get_size()
	var frame_size := Vector2.ONE*CELL/atlas.get_size()
	var uv := PackedVector2Array([
		begin,begin+Vector2(frame_size.x,0),begin+frame_size,begin+Vector2(0,frame_size.y),
	])
	g.draw_polygon(points,PackedColorArray([tint]),uv,atlas)

static func draw_boss(g,e: Dictionary,p: Vector2,span: float,tint: Color):
	var current := row(e)
	var column := frame(e,current)
	if e.flash>0.0 and current in [0,5]:
		current = 6
		column = clampi(floori((0.10-e.flash)*60.0),0,FRAMES-1)
	if e.kind=="ouroboros":
		draw_serpent_head(g,p,span,current,column,Vector2(e.dir).angle(),tint)
		return
	var flip: bool = e.kind in SIDE_ON and e.get("anim_right",e.dir.x>0.0)
	draw_frame(g,variant(e),p,span,current,column,flip,tint)

static func defeat(e: Dictionary) -> Dictionary:
	return {
		"kind":"boss_defeat","variant":variant(e),"p":e.p+Vector2.UP*e.get("air",0.0),
		"span":e.r*3.1,"flip":e.kind in SIDE_ON and e.get("anim_right",e.dir.x>0.0),
		"heading":Vector2(e.dir).angle(),
		"t":DEFEAT_TIME,
	}

static func draw_defeat(g,effect: Dictionary):
	var column := clampi(floori((1.0-effect.t/DEFEAT_TIME)*FRAMES),0,FRAMES-1)
	if effect.variant=="ouroboros":
		draw_serpent_head(g,effect.p,effect.span,7,column,effect.get("heading",0.0),Color.WHITE)
		return
	draw_frame(g,effect.variant,effect.p,effect.span,7,column,effect.flip,Color.WHITE)

static func draw_regular(g,e: Dictionary):
	var p: Vector2 = e.p
	var d: Vector2 = e.dir
	var r: float = e.r
	if e.kind=="spirit":
		var c = Color("#62f9a0") if e.elite else Color("#61baff")
		for i in range(4): g.draw_circle(p-d*i*r*0.45,r*(1.0-i*0.15),Color(c,0.13))
		g.draw_circle(p,r,c)
		g.draw_circle(p+Vector2(-4,-3),2,Color("#09263b"))
		g.draw_circle(p+Vector2(4,-3),2,Color("#09263b"))
	else:
		var s = d.orthogonal()
		g.draw_colored_polygon(PackedVector2Array([p+d*r,p-d*r+s*r*0.45,p-d*r*0.5,p-d*r-s*r*0.45]),Color("#8496ac"))
		g.draw_colored_polygon(PackedVector2Array([p,p-d*r*0.6+s*r*0.9,p-d*r*0.5]),Color("#455a76"))
		g.draw_line(p-d*r,p-d*r*1.6,Color("#85bbd7"),2.0)
