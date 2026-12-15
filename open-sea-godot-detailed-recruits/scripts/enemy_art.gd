extends RefCounted

const LARGE := ["schooner","brig","fort_ship","monster","wave_big","kraken","outpost","island_fort","port","ghost_schooner","ghost_brig","breakwater_cutter"]
const COLUMNS := [0,1,2,1,0,4,3,4]
const ROWS := 10
static var atlases: Dictionary = {}

static func cell_size(kind: String) -> int:
	return 192 if kind in LARGE else 128

static func sheet(kind: String,elite: bool) -> Texture2D:
	var key := kind+("_elite" if elite else "")
	if not atlases.has(key):
		atlases[key] = load("res://assets/enemy_sheets/"+key+".png")
	return atlases[key]

static func portrait(kind: String,elite: bool) -> AtlasTexture:
	var size := cell_size(kind)
	var result := AtlasTexture.new()
	result.atlas = sheet(kind,elite)
	result.region = Rect2(size,0,size,size)
	result.filter_clip = true
	return result

static func advance(enemy: Dictionary,delta: float):
	var previous: Vector2 = enemy.get("sprite_p",enemy.p)
	var movement: Vector2 = enemy.p-previous
	if movement.length_squared()>0.0225:
		enemy.facing = movement.normalized()
	enemy.sprite_p = enemy.p
	if enemy.pin<=0.0:
		var speed_scale: float = enemy.slow_factor if enemy.slow>0.0 else 1.0
		enemy.sprite_clock = float(enemy.get("sprite_clock",0.0))+delta*speed_scale

static func frame(enemy: Dictionary,clock: float) -> int:
	if enemy.flash>0.0:
		return 9
	var animation: float = enemy.get("sprite_clock",0.0)
	if enemy.phase=="ram" or enemy.phase=="grab":
		return 5+posmod(floori(animation*12.0),2)
	if enemy.phase=="wind":
		return 3 if enemy.t>0.27 else 4
	for gun in enemy.batteries:
		if gun.winding:
			return 3 if gun.cd>0.27 else 4
	var after: float = clock-float(enemy.get("strike_at",-5.0))
	if after<0.19:
		return 5+int(after>=0.08)
	if after<0.46:
		return 7+int(after>=0.31)
	return posmod(floori(animation*10.0),3)

static func draw_enemy(g,enemy: Dictionary,at: Vector2,span: float):
	var kind: String = enemy.kind
	var size := cell_size(kind)
	var direction: Vector2 = enemy.dir if enemy.phase in ["wind","ram","grab"] else enemy.get("facing",enemy.dir)
	var heading := posmod(roundi(direction.angle()*8.0/TAU),8)
	var region := Rect2(COLUMNS[heading]*size,frame(enemy,g.elapsed)*size,size,size)
	var draw_size := Vector2.ONE*span
	var top_left := at-draw_size*Vector2(0.5,76.0/128.0)
	if heading in [3,4,5]:
		draw_size.x = -draw_size.x
	g.draw_texture_rect_region(sheet(kind,enemy.elite),Rect2(top_left,draw_size),region)

