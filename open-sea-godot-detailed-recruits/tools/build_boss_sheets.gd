extends SceneTree
## Rebuild the combat sheets from the original transparent boss portraits.
## godot --headless --path . --script res://tools/build_boss_sheets.gd
const CELL := 256
const PORTRAIT := 206
const FRAMES := 6
const ROWS := 8
const SOURCE := "res://assets/boss_art/"
const DEST := "res://assets/boss_sheets/"
const SERPENT_HEAD_CROP := Rect2i(0,60,250,235)
# Trace the head and whisker in the 512-pixel portrait. The coils and white
# opening behind the jaw stay outside the mask.
const SERPENT_HEAD_EDGE := [
	Vector2(0,181),Vector2(24,177),Vector2(26,163),Vector2(20,140),Vector2(20,119),
	Vector2(36,142),Vector2(40,141),Vector2(40,119),Vector2(39,100),Vector2(48,73),
	Vector2(52,101),Vector2(60,111),Vector2(67,103),Vector2(69,90),Vector2(79,106),
	Vector2(97,113),Vector2(114,116),Vector2(126,122),Vector2(115,104),Vector2(110,89),
	Vector2(111,64),Vector2(119,84),Vector2(135,112),Vector2(158,135),Vector2(164,135),
	Vector2(160,116),Vector2(155,103),Vector2(159,94),Vector2(165,114),Vector2(183,135),
	Vector2(181,112),Vector2(190,127),Vector2(199,138),Vector2(211,144),Vector2(222,157),
	Vector2(222,171),Vector2(236,182),Vector2(246,196),Vector2(242,214),Vector2(233,228),
	Vector2(223,231),Vector2(223,219),Vector2(228,210),Vector2(218,210),Vector2(207,213),
	Vector2(204,226),Vector2(196,231),Vector2(194,222),Vector2(192,213),Vector2(187,222),
	Vector2(193,233),Vector2(198,243),Vector2(203,244),Vector2(204,235),Vector2(209,242),
	Vector2(208,257),Vector2(202,265),Vector2(199,277),Vector2(190,281),Vector2(183,293),
	Vector2(179,287),Vector2(181,275),Vector2(175,268),Vector2(168,269),Vector2(157,261),
	Vector2(148,247),Vector2(139,236),Vector2(128,232),Vector2(118,232),Vector2(106,240),
	Vector2(111,227),Vector2(90,242),Vector2(81,248),Vector2(79,237),Vector2(65,246),
	Vector2(46,259),Vector2(20,257),Vector2(2,235),
]

# Pads are fixed across frames. Each joint is (x, y, influence width, influence height)
# in portrait coordinates. Joints move independently of the boss's world position.
const JOINTS := {
	"clack": [Vector4(-0.29,0.22,0.24,0.26), Vector4(0.29,0.22,0.24,0.26), Vector4(0.0,-0.20,0.21,0.17)],
	"gulp": [Vector4(0.28,0.08,0.20,0.34), Vector4(-0.38,0.04,0.17,0.31), Vector4(-0.26,0.24,0.19,0.19)],
	"ink": [Vector4(-0.33,0.13,0.28,0.29), Vector4(0.33,0.15,0.25,0.28), Vector4(0.0,0.35,0.23,0.19)],
	"baron": [Vector4(0.35,-0.34,0.22,0.21), Vector4(0.29,0.32,0.24,0.22), Vector4(-0.35,0.09,0.19,0.27)],
	"dutchman": [Vector4(-0.26,-0.25,0.19,0.23), Vector4(0.10,-0.23,0.27,0.23), Vector4(0.20,0.35,0.28,0.17)],
	"ironjaw": [Vector4(0.29,-0.28,0.22,0.24), Vector4(0.31,0.27,0.23,0.21), Vector4(-0.31,0.23,0.23,0.24)],
	"ouroboros": [Vector4(-0.28,-0.18,0.26,0.24), Vector4(0.20,0.25,0.22,0.20), Vector4(0.30,-0.03,0.20,0.18)],
	"cthulu": [Vector4(-0.34,0.10,0.28,0.35), Vector4(0.34,0.10,0.28,0.35), Vector4(0.0,0.23,0.21,0.25)],
}

# Per move, offsets for the left/right appendages and the attack point, then
# body lean and lift. Values are scaled by the frame's action curve.
const ACTIONS := {
	"clack": [
		[Vector2(21,-13),Vector2(-21,-13),Vector2(0,-4),Vector2(0,6)],
		[Vector2(-23,-20),Vector2(-12,15),Vector2(-7,0),Vector2(-9,-5)],
		[Vector2(-14,-17),Vector2(14,-17),Vector2(0,-10),Vector2(0,-13)],
	],
	"gulp": [
		[Vector2(19,-13),Vector2(7,15),Vector2(-15,-9),Vector2(-11,4)],
		[Vector2(8,12),Vector2(4,6),Vector2(-21,14),Vector2(-9,7)],
		[Vector2(12,-8),Vector2(-5,-14),Vector2(-18,19),Vector2(5,-8)],
	],
	"ink": [
		[Vector2(-8,-12),Vector2(8,-12),Vector2(0,25),Vector2(0,-6)],
		[Vector2(-16,12),Vector2(16,-24),Vector2(0,-12),Vector2(4,-5)],
		[Vector2(-23,-15),Vector2(23,14),Vector2(8,17),Vector2(-4,0)],
	],
	"baron": [
		[Vector2(9,11),Vector2(5,-8),Vector2(-20,16),Vector2(-6,4)],
		[Vector2(-12,8),Vector2(10,24),Vector2(0,-12),Vector2(0,-13)],
		[Vector2(15,5),Vector2(10,-12),Vector2(-12,-7),Vector2(-12,2)],
	],
	"dutchman": [
		[Vector2(-14,5),Vector2(11,10),Vector2(-10,13),Vector2(6,3)],
		[Vector2(-4,-10),Vector2(7,-17),Vector2(6,19),Vector2(0,-5)],
		[Vector2(12,-13),Vector2(-8,-10),Vector2(-7,20),Vector2(4,-10)],
	],
	"ironjaw": [
		[Vector2(-10,-12),Vector2(15,8),Vector2(-8,9),Vector2(3,-9)],
		[Vector2(13,15),Vector2(13,-2),Vector2(-19,-9),Vector2(-12,4)],
		[Vector2(8,-4),Vector2(-4,10),Vector2(-15,21),Vector2(3,0)],
	],
	"ouroboros": [
		[Vector2(-4,-4),Vector2(2,9),Vector2(7,-3),Vector2(0,0)],
		[Vector2(-3,8),Vector2(3,-2),Vector2(3,5),Vector2(0,8)],
		[Vector2(-5,-4),Vector2(5,7),Vector2(5,-6),Vector2(0,-5)],
	],
	"cthulu": [
		[Vector2(-12,16),Vector2(14,-19),Vector2(0,17),Vector2(3,-4)],
		[Vector2(-8,-15),Vector2(8,-15),Vector2(0,13),Vector2(0,-10)],
		[Vector2(-22,-11),Vector2(22,-11),Vector2(0,26),Vector2(0,-7)],
	],
}
const ACCENTS := {
	"clack": Color("#fd9e73"), "gulp": Color("#ffbb52"),
	"ink": Color("#b37af1"), "baron": Color("#a8eaff"),
	"dutchman": Color("#7cfadd"), "ironjaw": Color("#e4ecff"),
	"ouroboros": Color("#acde8c"), "leviathan": Color("#96dcff"),
	"cthulu": Color("#e99aff"),
}

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(DEST)
	var selected := OS.get_cmdline_user_args()
	for file in DirAccess.get_files_at(SOURCE):
		if file.get_extension() != "png":
			continue
		var variant := file.get_basename()
		if not selected.is_empty() and variant not in selected:
			continue
		var kind := "cthulu" if variant.begins_with("cthulu") else variant
		var portrait := Image.load_from_file(SOURCE + file)
		if portrait == null or portrait.is_empty():
			printerr("Could not load ", file)
			quit(1)
			return
		portrait.convert(Image.FORMAT_RGBA8)
		if kind=="ouroboros":
			portrait = serpent_head(portrait)
		var output := build_sheet(portrait, kind, variant)
		if output.save_png(DEST + file) != OK:
			printerr("Could not write ", file)
			quit(1)
			return
		print("Built ", variant, " (", FRAMES * ROWS, " frames)")
	quit()

func serpent_head(source: Image) -> Image:
	var result := Image.create_empty(250,250,false,Image.FORMAT_RGBA8)
	var outline := PackedVector2Array(SERPENT_HEAD_EDGE)
	for y in range(SERPENT_HEAD_CROP.size.y):
		for x in range(SERPENT_HEAD_CROP.size.x):
			var at := SERPENT_HEAD_CROP.position+Vector2i(x,y)
			if Geometry2D.is_point_in_polygon(Vector2(at)+Vector2(0.5,0.5),outline):
				result.set_pixel(x,y+7,source.get_pixelv(at))
	return result

func build_sheet(portrait: Image, kind: String, variant: String) -> Image:
	portrait.resize(PORTRAIT, PORTRAIT, Image.INTERPOLATE_LANCZOS)
	var sheet := Image.create_empty(CELL * FRAMES, CELL * ROWS, false, Image.FORMAT_RGBA8)
	var joints: Array = JOINTS.get(kind, [])
	var weights := PackedVector3Array()
	var turns := PackedFloat32Array()
	weights.resize(CELL * CELL)
	turns.resize(CELL * CELL)
	for y in range(CELL):
		for x in range(CELL):
			var index := y * CELL + x
			var point := (Vector2(x,y) - Vector2.ONE * CELL / 2.0) / PORTRAIT
			if joints.is_empty():
				turns[index] = clampf(1.16 - point.length() * 1.85, 0.0, 1.0)
			else:
				weights[index] = Vector3(joint_weight(point,joints[0]),joint_weight(point,joints[1]),joint_weight(point,joints[2]))
	for row in range(ROWS):
		for column in range(FRAMES):
			var pose := frame_pose(kind, variant, row, column)
			var frame := raster_pose(portrait, weights, turns, pose)
			paint_sparks(frame, kind, variant, row, column)
			sheet.blit_rect(frame,Rect2i(0,0,CELL,CELL),Vector2i(column * CELL,row * CELL))
	return sheet

func joint_weight(point: Vector2, joint: Vector4) -> float:
	var distance := (point - Vector2(joint.x,joint.y)) / Vector2(joint.z,joint.w)
	return exp(-distance.length_squared() * 1.9)

func frame_pose(kind: String, variant: String, row: int, column: int) -> Dictionary:
	var t := float(column) / (FRAMES - 1)
	var cycle := column * TAU / FRAMES
	var oscillation := sin(cycle)
	var pose := {
		"left":Vector2(3,-4) * oscillation, "right":Vector2(-4,5) * oscillation,
		"tip":Vector2(2,4) * cos(cycle), "shift":Vector2(0,-2) * oscillation,
		"scale":Vector2(1.0 + oscillation * 0.012, 1.0 - oscillation * 0.019),
		"turn":0.12 * oscillation, "opacity":1.0,
	}
	match row:
		1:
			pose.left += Vector2(-9,-12) * t
			pose.right += Vector2(9,-12) * t
			pose.tip += Vector2(0,-8) * t
			pose.shift += Vector2(0,6) * t
			pose.scale += Vector2(0.04,-0.12) * t
			pose.turn += t * 0.65
		2, 3, 4:
			var strength: float = [0.72,1.0,0.94,0.77,0.62,0.49][column]
			if kind == "leviathan":
				pose.turn += sin(cycle) * [0.58,0.96,0.42][row - 2]
				pose.scale += Vector2.ONE * [0.02,0.075,-0.035][row - 2] * sin(cycle + 0.5)
			else:
				var action: Array = ACTIONS[kind][row - 2]
				if variant == "cthulu_danger" or variant == "cthulu_enraged":
					strength *= 1.16
				pose.left += action[0] * strength
				pose.right += action[1] * strength
				pose.tip += action[2] * strength
				pose.shift += action[3] * strength
				pose.scale += Vector2(-0.03,0.09) * strength
		5:
			pose.shift += Vector2(0,10) * (1.0 - t) * cos(t * TAU)
			pose.scale += Vector2(0.08,-0.16) * (1.0 - t)
			pose.turn -= 0.36 * (1.0 - t)
		6:
			pose.shift = Vector2(9,-5) * (1.0 - t)
			pose.scale += Vector2(0.03,-0.07) * (1.0 - t)
			pose.tip += Vector2(7,-11) * (1.0 - t)
		7:
			pose.shift += Vector2(0,34) * t
			pose.scale *= Vector2(1.0 + 0.08 * t,1.0 - 0.6 * t)
			pose.turn += t * 0.8
			pose.opacity = 1.0 - t * 0.91
	return pose

func raster_pose(portrait: Image, weights: PackedVector3Array, turns: PackedFloat32Array, pose: Dictionary) -> Image:
	var frame := Image.create_empty(CELL,CELL,false,Image.FORMAT_RGBA8)
	var shift: Vector2 = pose.shift
	var scale: Vector2 = pose.scale
	var left: Vector2 = pose.left
	var right: Vector2 = pose.right
	var tip: Vector2 = pose.tip
	var turn: float = pose.turn
	var opacity: float = pose.opacity
	for y in range(CELL):
		for x in range(CELL):
			var index := y * CELL + x
			var pixel := Vector2(x,y) - Vector2.ONE * CELL / 2.0
			var weights_at := weights[index]
			if turns[index] > 0.0:
				pixel = pixel.rotated(turn * turns[index])
			pixel -= shift + left * weights_at.x + right * weights_at.y + tip * weights_at.z
			pixel = pixel / scale + Vector2.ONE * PORTRAIT / 2.0
			var sample := Vector2i(pixel.round())
			if sample.x < 0 or sample.y < 0 or sample.x >= PORTRAIT or sample.y >= PORTRAIT:
				continue
			var color := portrait.get_pixelv(sample)
			if color.a > 0.0:
				color.a *= opacity
				frame.set_pixel(x,y,color)
	return frame

func paint_sparks(frame: Image, kind: String, variant: String, row: int, column: int) -> void:
	if row == 0 or row == 6 or kind=="ouroboros":
		return
	var color: Color = ACCENTS[kind]
	if variant == "cthulu_enraged":
		color = Color("#ff9eea")
	var spread := 64.0 + column * 5.0
	var count := 10 if row in [2,3,4,7] else 6
	for i in range(count):
		var angle := (i * 0.618033 + row * 0.13) * TAU
		var p := Vector2(128,144) + Vector2.from_angle(angle) * spread * Vector2(1.0,0.47)
		p.y -= float((i * 17) % 23) + column * 3.0
		var size := 2 + (i % 3)
		for y in range(-size,size + 1):
			for x in range(-size,size + 1):
				if absi(x) + absi(y) > size:
					continue
				var target := Vector2i(p) + Vector2i(x,y)
				var underneath := frame.get_pixelv(target)
				if underneath.a < 0.2:
					var fade := 1.0 - column / 9.0
					frame.set_pixelv(target,Color(color,fade * (0.8 if x == 0 and y == 0 else 0.43)))

