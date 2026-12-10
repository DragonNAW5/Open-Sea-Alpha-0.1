extends Control

const Art = preload("res://scripts/sprite_art.gd")
const ROOMS = preload("res://assets/yard_rooms.png")
const TAVERN_SEAT_X := [0.203,0.502,0.806]
const REGIONS = {
	"Vessel": Rect2(0,0,836,470), "Training": Rect2(0,0,836,470),
	"Global": Rect2(836,0,836,470), "Recruit": Rect2(0,471,836,470),
	"Captain": Rect2(836,471,836,470)
}
const CAPTAIN_COATS = {
	"balanced": Color("#fcffff"), "navigator": Color("#7dfde0"),
	"gunner": Color("#ff856e"), "quartermaster": Color("#ffe184"), "scholar": Color("#e49cfa")
}
const CAPTAIN_SHADER = preload("res://scripts/captain_coat.gdshader")
const DOCK_WATER_SHADER = preload("res://scripts/dock_waterline.gdshader")
const WATER_SURFACE := 0.852
const SLOOP_WATERLINE := 0.868
const BASE_SLOOP_SPAN := 0.93

var room := "Vessel"
var anchors_on_stage: Array = []
var actors: Array = []
var tavern_recruits: Array = []
var time := 0.0
var tip: Panel
var tip_text: Label
var tip_owner: Control
var tip_copy := ""
var tip_at := Vector2.ZERO
var ship_slots := 4
var stage := Rect2()
var captain_portrait: TextureRect
var dock_sloop: Sprite2D
var waterline_shader: ShaderMaterial
var dock_board: PanelContainer
var dock_crew: Node2D

func _ready():
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	custom_minimum_size.y = 288.0
	resized.connect(layout_stage)
	if room in ["Vessel","Training"]:
		dock_sloop = Sprite2D.new()
		dock_sloop.texture = Art.icon("yard_sloop")
		waterline_shader = ShaderMaterial.new()
		waterline_shader.shader = DOCK_WATER_SHADER
		dock_sloop.material = waterline_shader
		add_child(dock_sloop)
		dock_crew = Node2D.new()
		dock_crew.draw.connect(draw_dock_crew)
		add_child(dock_crew)
	layout_stage()

func attach(control: Control, position_ratio: Vector2, on_deck := false):
	if control.get_parent() == null:
		add_child(control)
	anchors_on_stage.append({"control":control,"at":position_ratio,"deck":on_deck})
	place(anchors_on_stage.back())

func attach_dock_board(board: PanelContainer):
	dock_board = board
	dock_board.draw.connect(draw_board_grain)
	layout_board()

func layout_board():
	if is_instance_valid(dock_board):
		dock_board.position = mark(Vector2(0.034,0.105))
		dock_board.size.x = clampf(stage.size.x*0.232,172.0,225.0)

func draw_board_grain():
	var panel_size := dock_board.size
	for plank_y in range(25,floori(panel_size.y)-8,24):
		dock_board.draw_line(Vector2(4,plank_y),Vector2(panel_size.x-4,plank_y),Color("#21171380"))
		dock_board.draw_line(Vector2(4,plank_y+1),Vector2(panel_size.x-4,plank_y+1),Color("#bb835036"))
	for corner in [Vector2(6,7),Vector2(panel_size.x-7,7),
			Vector2(6,panel_size.y-7),Vector2(panel_size.x-7,panel_size.y-7)]:
		dock_board.draw_rect(Rect2(corner-Vector2(2,2),Vector2(4,4)),Color("#b27d49"))
		dock_board.draw_rect(Rect2(corner-Vector2(1,2),Vector2(2,1)),Color("#e7bf7e"))

func clear_deck_markers():
	var room_markers: Array = []
	for marker in anchors_on_stage:
		if not marker.deck:
			room_markers.append(marker)
			continue
		var control: Control = marker.control
		hide_tip(control)
		remove_child(control)
		control.queue_free()
	anchors_on_stage = room_markers
	actors.clear()

func attach_crew(at: Vector2, members: Array):
	for index in range(members.size()):
		var member: Dictionary = members[index]
		var portrait: int = member.get("portrait",posmod(int(member.id)-1,TAVERN_SEAT_X.size()))
		actors.append({"at":at,"offset":Vector2((index-0.5*(members.size()-1))*33.0,-23.0),
			"portrait":portrait})

func attach_tavern_recruit(target: Button, seat: int, portrait: int, pose: String):
	var recruit := {"target":target,"seat":seat,"portrait":portrait,"pose":pose}
	tavern_recruits.append(recruit)
	layout_tavern_recruit(recruit)

func layout_tavern_recruit(recruit: Dictionary):
	var target: Button = recruit.target
	var rect := tavern_portrait_rect(recruit.seat,Art.recruit_region(recruit.portrait,recruit.pose))
	target.position = rect.position+Vector2(rect.size.x*0.04,0.0)
	target.size = rect.size*Vector2(0.92,1.0)

func tavern_portrait_rect(seat: int, source: Rect2) -> Rect2:
	var tabletop := mark(Vector2(TAVERN_SEAT_X[seat],0.619))
	var tall := minf(stage.size.y*0.452,stage.size.x*0.257/source.size.aspect())
	var span := Vector2(tall*source.size.aspect(),tall)
	return Rect2(tabletop-span*Vector2(0.5,1.0),span)

func attach_captain(kind: String):
	captain_portrait = TextureRect.new()
	captain_portrait.texture = Art.icon("yard_captain")
	captain_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	captain_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	captain_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dye := ShaderMaterial.new()
	dye.shader = CAPTAIN_SHADER
	dye.set_shader_parameter("coat_tint",CAPTAIN_COATS[kind])
	captain_portrait.material = dye
	add_child(captain_portrait)
	layout_captain()

func layout_captain():
	if not is_instance_valid(captain_portrait):
		return
	var portrait_height := stage.size.y*0.44
	var aspect := captain_portrait.texture.get_size().aspect()
	captain_portrait.size=Vector2(portrait_height*aspect,portrait_height)
	var elbows := mark(Vector2(0.501,0.752))
	captain_portrait.position=elbows-captain_portrait.size*Vector2(0.5,1.0)

func inspect_on_hover(button: Button, copy: String, position_ratio: Vector2):
	button.mouse_entered.connect(show_tip.bind(button,copy,position_ratio))
	button.focus_entered.connect(show_tip.bind(button,copy,position_ratio))
	button.mouse_exited.connect(hide_tip.bind(button))
	button.focus_exited.connect(hide_tip.bind(button))

func show_tip(source: Control, copy: String, position_ratio: Vector2):
	if tip == null:
		tip = Panel.new()
		tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var card := StyleBoxFlat.new()
		card.bg_color = Color("#fffdf4")
		card.set_border_width_all(2)
		card.border_color = Color("#44303b")
		card.set_corner_radius_all(7)
		tip.add_theme_stylebox_override("panel",card)
		add_child(tip)
		tip.z_index = 5
		tip_text = Label.new()
		tip_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tip_text.add_theme_font_size_override("font_size",14)
		tip_text.add_theme_color_override("font_color",Color("#182b37"))
		tip.add_child(tip_text)
	tip_owner = source
	tip_at = position_ratio
	tip_copy = copy
	tip.show()
	position_tip()

func hide_tip(source: Control):
	if tip_owner==source and is_instance_valid(tip):
		tip.hide()

func position_tip():
	if is_instance_valid(tip) and tip.visible:
		var text_width := maxf(130.0,minf(248.0,stage.size.x*0.29))
		var font := tip_text.get_theme_font("font")
		var lines := PackedStringArray()
		for paragraph in tip_copy.split("\n"):
			var line := ""
			for word in paragraph.split(" ",false):
				var candidate := word if line.is_empty() else line+" "+word
				if not line.is_empty() and font.get_string_size(candidate,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x>text_width:
					lines.append(line)
					line=word
				else:
					line=candidate
			lines.append(line)
		tip_text.text="\n".join(lines)
		tip_text.position=Vector2(11,7)
		var text_height := ceilf((font.get_height(14)+3.0)*lines.size())
		tip_text.size=Vector2(text_width,text_height)
		tip.size=Vector2(text_width+22,text_height+14)
		tip.position = mark(tip_at)
		tip.position.x = clampf(tip.position.x,stage.position.x+5,stage.end.x-tip.size.x-5)
		tip.position.y = clampf(tip.position.y,stage.position.y+5,stage.end.y-tip.size.y-5)

func layout_stage():
	var backdrop_size := Vector2(minf(size.x,size.y*2.17),size.y)
	stage = Rect2((size-backdrop_size)*0.5,backdrop_size)
	for marker in anchors_on_stage:
		place(marker)
	layout_captain()
	layout_board()
	for recruit in tavern_recruits:
		layout_tavern_recruit(recruit)
	update_dock_sloop()
	position_tip()
	queue_redraw()

func mark(at: Vector2) -> Vector2:
	return stage.position+stage.size*at

func sloop_span() -> float:
	var growth := clampf(float(ship_slots-4)*0.008,0.0,0.044)
	return minf(stage.size.y*(BASE_SLOOP_SPAN+growth),stage.size.x*0.78)

func deck_center() -> Vector2:
	return mark(Vector2(0.50,WATER_SURFACE))-Vector2(0,sloop_span()*(SLOOP_WATERLINE-0.5))

func deck_angle() -> float:
	return sin(time*1.55)*0.035

func sloop_origin() -> Vector2:
	return deck_center()+Vector2(0,sin(time*1.55)*4.0)

func deck_position(at: Vector2, extra := Vector2.ZERO) -> Vector2:
	var baseline := stage.size.y*BASE_SLOOP_SPAN
	var art_scale := sloop_span()/maxf(1.0,baseline)
	var deck_point := (mark(at)-mark(Vector2(0.50,0.51)))*art_scale
	return sloop_origin()+(deck_point+extra).rotated(deck_angle())

func update_dock_sloop():
	if not is_instance_valid(dock_sloop) or sloop_span()<=0.0:
		return
	var art_scale := sloop_span()/dock_sloop.texture.get_height()
	dock_sloop.position = sloop_origin()
	dock_sloop.rotation = deck_angle()
	dock_sloop.scale = Vector2.ONE*art_scale
	var surface_y := mark(Vector2(0.50,WATER_SURFACE)).y
	waterline_shader.set_shader_parameter("waterline",(surface_y-dock_sloop.position.y)/art_scale)
	waterline_shader.set_shader_parameter("roll",dock_sloop.rotation)
	waterline_shader.set_shader_parameter("ripple_time",time)

func place(marker: Dictionary):
	var control: Control = marker.control
	control.reset_size()
	var center := deck_position(marker.at) if marker.deck else mark(marker.at)
	control.position = center-control.size*0.5

func _process(delta: float):
	time+=delta
	update_dock_sloop()
	if is_instance_valid(dock_crew):
		dock_crew.queue_redraw()
	for marker in anchors_on_stage:
		if marker.deck:
			var control: Control = marker.control
			control.position=deck_position(marker.at)-control.size*0.5
	queue_redraw()

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Color("#0c263a"))
	if stage.size.x<=0.0:
		return
	draw_texture_rect_region(ROOMS,stage,REGIONS[room])
	match room:
		"Vessel","Training":
			draw_dock_ripples()
		"Recruit":
			for recruit in tavern_recruits:
				draw_recruit(recruit.seat,recruit.portrait,recruit.pose)
		"Captain":
			for index in range(CAPTAIN_COATS.size()):
				var kind: String = CAPTAIN_COATS.keys()[index]
				draw_jacket(mark(Vector2(0.716+index*0.052,0.259)),CAPTAIN_COATS[kind])
		"Global":
			if is_instance_valid(tip) and tip.visible:
				var mouth := mark(Vector2(0.507,0.408))
				draw_colored_polygon(PackedVector2Array([mouth,tip.position+Vector2(5,tip.size.y-16),
					tip.position+Vector2(28,tip.size.y-5)]),Color("#fffdf4"))
	draw_rect(stage,Color("#466981"),false,1)

func draw_dock_ripples():
	var surface := mark(Vector2(0.50,WATER_SURFACE))
	var span := sloop_span()
	for index in range(9):
		var travel := fposmod(time*0.34+index*0.221,1.0)
		var lateral := float(index%5-2)*span*0.205
		var center := surface+Vector2(lateral+sin(float(index)*2.7)*16.0,5.0+travel*38.0)
		var reach := (10.0+float(index%3)*8.0)*lerpf(0.7,1.4,travel)
		var opacity := sin(PI*travel)*(0.40 if index%3==0 else 0.22)
		var stripe := PackedVector2Array([center+Vector2(-reach,-1),center+Vector2(-reach*0.45,1),
			center+Vector2(reach*0.36,1),center+Vector2(reach,0)])
		draw_polyline(stripe,Color(0.42,0.81,0.80,opacity),2)

func draw_dock_crew():
	for actor in actors:
		var source := Art.crew_head_region(actor.portrait)
		var span := Vector2(31.0*source.size.aspect(),31.0)
		var above_slot := deck_position(actor.at,actor.offset)
		var rect := Rect2(above_slot-span*Vector2(0.5,1.0),span)
		dock_crew.draw_texture_rect_region(Art.RECRUIT_DRINK,rect,source)

func draw_recruit(seat: int, portrait: int, pose: String):
	var beat := fposmod(time+seat*0.91,3.4)
	var source := Art.recruit_region(portrait,pose,beat>=2.35)
	var rect := tavern_portrait_rect(seat,source)
	draw_texture_rect_region(Art.recruit_texture(pose),rect,source)

func draw_jacket(at: Vector2, dye: Color):
	var color := Color("#357ca1") if dye==CAPTAIN_COATS.balanced else dye.darkened(0.30)
	var points := PackedVector2Array([Vector2(-5,-13),Vector2(-13,-9),Vector2(-18,4),Vector2(-11,7),
		Vector2(-8,2),Vector2(-8,15),Vector2(8,15),Vector2(8,2),Vector2(11,7),Vector2(18,4),
		Vector2(13,-9),Vector2(5,-13)])
	draw_set_transform(at)
	draw_colored_polygon(points,Color("#24192c"))
	draw_set_transform(at,0,Vector2(0.83,0.84))
	draw_colored_polygon(points,color)
	draw_line(Vector2(0,-9),Vector2(0,15),Color("#ffe09a"),2)
	draw_set_transform(Vector2.ZERO)

