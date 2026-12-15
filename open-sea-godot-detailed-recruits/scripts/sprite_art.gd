extends RefCounted

const OBJECT_ATLAS = preload("res://assets/card_objects.png")
const STAT_ATLAS = preload("res://assets/card_stats.png")
const EFFECT_ATLAS = preload("res://assets/card_effects.png")
const ENEMY_ATLAS = preload("res://assets/enemy_facings.png")
const PROGRESSION_ATLAS = preload("res://assets/card_progression.png")
const PICKUP_ATLAS = preload("res://assets/card_pickups.png")
const EQUIPMENT_ATLAS = preload("res://assets/yard_equipment.png")

const RECRUIT_DRINK = preload("res://assets/recruits_drink_hd.png")
const RECRUIT_CARDS = preload("res://assets/recruits_cards_hd.png")
# Some silhouettes cross the nominal grid divisions. Each strip uses its own crop.
const RECRUIT_DRINK_REGIONS := [Rect2(15,10,490,482),Rect2(505,10,538,482),Rect2(1044,10,488,482)]
const RECRUIT_CARD_REGIONS := [Rect2(14,10,491,482),Rect2(507,10,519,482),Rect2(1027,10,498,482)]
const CREW_HEAD_REGIONS := [Rect2(68,21,354,302),Rect2(609,19,318,300),Rect2(1090,19,351,302)]

const PICKUP_REGIONS = {
	"pickup_range":Rect2(0,0,627,627), "sea_legs":Rect2(627,0,627,627),
	"repair_crate":Rect2(0,627,627,627), "xp_cache":Rect2(627,627,627,627)
}
const EQUIPMENT_REGIONS = {
	"tesla":Rect2(260,12,360,425), "lightning":Rect2(1070,12,492,413),
	"storm_born":Rect2(1070,12,492,413),
	"yard_sloop":Rect2(210,449,508,421), "yard_captain":Rect2(1068,449,456,424)
}
const PROGRESSION_REGIONS = {
	"medallion":Rect2(295,80,560,540), "burst":Rect2(1250,85,735,515)
}
const OBJECT_REGIONS = {
	"flame":Rect2(0,125,341,324), "boomerang":Rect2(341,125,341,324), "arms":Rect2(682,125,342,324),
	"buoy":Rect2(0,549,341,405), "planks":Rect2(341,549,341,405), "explosive":Rect2(682,549,342,405),
	"stun_harpoon":Rect2(0,1019,341,419), "chain":Rect2(341,1019,341,419), "magazine":Rect2(682,1019,342,419)
}
const STAT_ORDER = ["rate","size","speed","turn","hull","iron","repair","point_blank"]
const EFFECT_ORDER = ["firewheel","screen","rolling","jet","blast","smoke","pin","snare","glint","muzzle","burn","impact"]
const ENEMY_TYPES = ["row","fish","sail","schooner","bubble","brig","fort_ship","monster",
	"wave","trap","outpost","island_fort","port","clack","gulp","ink","baron"]
const ENEMY_FRAME = 64
const DIRECTIONS = 8
const ENEMY_ORIGIN = Vector2(32,38)

static func image_source(id: String) -> Texture2D:
	if PICKUP_REGIONS.has(id):
		return PICKUP_ATLAS
	if EQUIPMENT_REGIONS.has(id):
		return EQUIPMENT_ATLAS
	if PROGRESSION_REGIONS.has(id):
		return PROGRESSION_ATLAS
	if OBJECT_REGIONS.has(id):
		return OBJECT_ATLAS
	if id in STAT_ORDER or id=="round":
		return STAT_ATLAS
	return EFFECT_ATLAS

static func icon_region(id: String) -> Rect2:
	if PICKUP_REGIONS.has(id):
		return PICKUP_REGIONS[id]
	if EQUIPMENT_REGIONS.has(id):
		return EQUIPMENT_REGIONS[id]
	if PROGRESSION_REGIONS.has(id):
		return PROGRESSION_REGIONS[id]
	if OBJECT_REGIONS.has(id):
		return OBJECT_REGIONS[id]
	if id=="round":
		return Rect2(497,122,251,254)
	var index = STAT_ORDER.find(id)
	if index >= 0:
		var stat_cell = Vector2(443.5,443.5)
		return Rect2(Vector2(index%4,floori(index/4.0))*stat_cell,stat_cell)
	if id=="jet":
		return Rect2(1164,87,333,212)
	if id=="burn":
		return Rect2(812,704,239,287)
	index = EFFECT_ORDER.find(id)
	assert(index >= 0,"Missing sprite: "+id)
	var cell = Vector2(384,341)
	return Rect2(Vector2(index%4,floori(index/4.0))*cell,cell)

static func icon(id: String) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = image_source(id)
	texture.region = icon_region(id)
	texture.filter_clip = true
	return texture

static func paint(canvas: CanvasItem, id: String, center: Vector2, dimensions: Vector2, tint := Color.WHITE):
	var source := icon_region(id)
	var aspect := source.size.x/source.size.y
	var widths := Vector2(minf(dimensions.x,dimensions.y*aspect),minf(dimensions.y,dimensions.x/aspect))
	canvas.draw_texture_rect_region(image_source(id),Rect2(center-widths/2.0,widths),source,tint)

static func recruit_texture(pose: String) -> Texture2D:
	return RECRUIT_DRINK if pose=="drink" else RECRUIT_CARDS

static func recruit_region(portrait: int, pose: String, raised := false) -> Rect2:
	var regions := RECRUIT_DRINK_REGIONS if pose=="drink" else RECRUIT_CARD_REGIONS
	var region: Rect2 = regions[portrait]
	region.position.y += 512.0 if raised else 0.0
	return region

static func recruit_icon(portrait: int, pose: String) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = recruit_texture(pose)
	texture.region = recruit_region(portrait,pose)
	texture.filter_clip = true
	return texture

static func crew_head_region(portrait: int) -> Rect2:
	return CREW_HEAD_REGIONS[portrait]

static func enemy_row(kind: String) -> int:
	if kind.begins_with("wave_"):
		kind = "wave"
	elif kind=="kraken":
		kind = "trap"
	elif kind=="school":
		kind = "fish"
	var row := ENEMY_TYPES.find(kind)
	assert(row >= 0,"Missing directional sprite: "+kind)
	return row

static func enemy_region(kind: String, direction: Vector2, attacking: bool) -> Rect2:
	# Each frame is a complete upright pose. The heading only selects the cell.
	var facing := posmod(roundi(direction.angle()*DIRECTIONS/TAU),DIRECTIONS)
	var frame := Vector2(facing,enemy_row(kind)*2+int(attacking))*ENEMY_FRAME
	return Rect2(frame,Vector2.ONE*ENEMY_FRAME)

static func paint_enemy(canvas: CanvasItem, kind: String, at: Vector2, direction: Vector2, span: float, attacking: bool, tint := Color.WHITE):
	var corner := at-ENEMY_ORIGIN*(span/ENEMY_FRAME)
	canvas.draw_texture_rect_region(ENEMY_ATLAS,Rect2(corner,Vector2.ONE*span),enemy_region(kind,direction,attacking),tint)
