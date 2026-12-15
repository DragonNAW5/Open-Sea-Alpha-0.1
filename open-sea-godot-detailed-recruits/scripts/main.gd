extends Node

const Catalog = preload("res://scripts/catalog.gd")
const Power = preload("res://scripts/powerups.gd")
const BossArt = preload("res://scripts/boss_art.gd")
const EnemyArt = preload("res://scripts/enemy_art.gd")
const Profile = preload("res://scripts/profile.gd")
const Voyage = preload("res://scripts/voyage.gd")
const YardRoom = preload("res://scripts/yard_room.gd")
const Art = preload("res://scripts/sprite_art.gd")
const TITLE_ART = preload("res://assets/title.png")
const LUCKY_COIN_ART = preload("res://assets/lucky_coin.png")
const CREAM = Color("#fff0cf")
const GOLD = Color("#ffcf75")
const TEAL = Color("#8ce7cf")
const MUTED = Color("#aec9d8")
const DARK = Color("#081b32")
const CARD = Color("#102d49")
const STROKE = Color("#365b75")
const RED = Color("#ff8a78")
const ROMANS = ["","I","II","III","IV"]
const SLOTS_PER_DECK := 4
const DEV_PASSWORD_HASH := "a68c7b472d7819d11beac74c547450bd0a2047f3f7dc46190bd817aa6f069e2f"
const DEV_POINT_GRANT := 500

var profile = Profile.new()
var game
var ui: Control
var palette: Theme
var overlay: Control
var hud: Control
var hp_bar: ProgressBar
var xp_bar: ProgressBar
var hud_clock: Label
var hud_status: Label
var hp_label: Label
var xp_label: Label
var hud_tip: Label
var card_label: Label
var boss_bar: ProgressBar
var boss_label: Label
var vessel_label: Label
var burst_label: Label
var screen := ""
var yard_tab := "Vessel"
var yard_vessel_view := "Mounts"
var yard_slot_page := 0
var yard_scroll: ScrollContainer
var archive_tab := "Cards"
var archive_search := ""
var archive_type := "All"
var archive_class := "All"
var archive_tier := 0
var archive_sort := "Name"
var archive_selection := ""
var shown_tier := 0
var archive_list: VBoxContainer
var archive_detail: VBoxContainer
var archive_count: Label
var sound_player: AudioStreamPlayer
var sound_bank: Dictionary = {}
var top_action: Button
var dev_mode_unlocked := false

func _ready():
	palette = build_theme()
	var canvas := CanvasLayer.new()
	add_child(canvas)
	ui = Control.new()
	canvas.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.theme = palette
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sound_player = AudioStreamPlayer.new()
	add_child(sound_player)
	for item in ["click","fire","hit","pickup","level","boss"]:
		sound_bank[item] = tone(item)
	get_tree().set_auto_accept_quit(false)
	show_title()

func _notification(what):
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_inside_tree():
		if is_instance_valid(game):
			game.checkpoint()
		profile.flush()
		get_tree().quit()

func build_theme() -> Theme:
	var theme = Theme.new()
	theme.default_font_size = 17
	for node_type in ["Button","OptionButton","CheckButton","LineEdit","Label"]:
		theme.set_color("font_color",node_type,CREAM)
		theme.set_color("font_hover_color",node_type,CREAM)
		theme.set_color("font_pressed_color",node_type,GOLD)
	theme.set_color("font_disabled_color","Button",Color("#7d9ab0"))
	theme.set_color("font_placeholder_color","LineEdit",MUTED)
	for node_type in ["Button","OptionButton","LineEdit"]:
		theme.set_stylebox("normal",node_type,box(CARD,STROKE,1,12,7))
		theme.set_stylebox("hover",node_type,box(Color("#1d4460"),TEAL,1,12,7))
		theme.set_stylebox("pressed",node_type,box(Color("#1b3850"),GOLD,1,12,7))
		theme.set_stylebox("focus",node_type,box(Color.TRANSPARENT,GOLD,2,0,0))
		theme.set_stylebox("disabled",node_type,box(Color("#102437"),Color("#2a4259"),1,12,7))
	theme.set_stylebox("panel","PopupMenu",box(DARK,STROKE,1,4,4))
	theme.set_stylebox("hover","PopupMenu",box(CARD,TEAL,1,5,3))
	theme.set_color("font_color","PopupMenu",CREAM)
	return theme

func box(color: Color,border: Color,width: int,pad_x: int,pad_y: int) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(width)
	style.content_margin_left = pad_x
	style.content_margin_right = pad_x
	style.content_margin_top = pad_y
	style.content_margin_bottom = pad_y
	return style

func clear_children(node: Node):
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()

func clear_screen(screen_id: String, keep_overlay := false):
	if keep_overlay and is_instance_valid(overlay):
		for child in ui.get_children():
			if child!=overlay:
				ui.remove_child(child)
				child.queue_free()
	else:
		clear_children(ui)
		overlay = null
	screen = screen_id

func clear_overlay():
	if is_instance_valid(overlay):
		ui.remove_child(overlay)
		overlay.queue_free()
	overlay = null

func fill(parent: Control,color: Color,block := false) -> ColorRect:
	var node = ColorRect.new()
	parent.add_child(node)
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	node.color = color
	node.mouse_filter = Control.MOUSE_FILTER_STOP if block else Control.MOUSE_FILTER_IGNORE
	return node

func column(parent: Node,gap := 9) -> VBoxContainer:
	var node = VBoxContainer.new()
	parent.add_child(node)
	node.add_theme_constant_override("separation",gap)
	return node

func row(parent: Node,gap := 10) -> HBoxContainer:
	var node = HBoxContainer.new()
	parent.add_child(node)
	node.add_theme_constant_override("separation",gap)
	return node

func wide(node: Control):
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func tall(node: Control):
	node.size_flags_vertical = Control.SIZE_EXPAND_FILL

func label(parent: Node,caption: String,size := 17,color := CREAM,wrap_text := false) -> Label:
	var node = Label.new()
	node.text = caption
	node.add_theme_font_size_override("font_size",size)
	node.add_theme_color_override("font_color",color)
	if wrap_text:
		node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(node)
	return node

func action(parent: Node,caption: String,callback: Callable,primary := false,disabled := false) -> Button:
	var button = Button.new()
	button.text = caption
	button.custom_minimum_size.y = 38
	button.disabled = disabled
	if primary:
		button.add_theme_stylebox_override("normal",box(GOLD,Color("#ffe1a3"),1,14,8))
		button.add_theme_stylebox_override("hover",box(Color("#ffe1a3"),CREAM,1,14,8))
		button.add_theme_color_override("font_color",DARK)
		button.add_theme_color_override("font_hover_color",DARK)
		button.add_theme_color_override("font_focus_color",DARK)
	button.pressed.connect(func():
		play("click")
		callback.call()
	)
	parent.add_child(button)
	if primary and not disabled and is_instance_valid(overlay) and overlay.is_ancestor_of(button) and not overlay.has_meta("has_primary_focus"):
		overlay.set_meta("has_primary_focus",true)
		focus_action.call_deferred(button)
	return button

func focus_action(button: Control):
	if is_instance_valid(button) and button.is_inside_tree() and button.is_visible_in_tree():
		button.grab_focus()

func panel(parent: Node,color := CARD,pad_x := 17,pad_y := 15) -> PanelContainer:
	var item = PanelContainer.new()
	item.add_theme_stylebox_override("panel",box(color,STROKE,1,pad_x,pad_y))
	parent.add_child(item)
	return item

func inset(parent: Control,left: float,top: float,right: float,bottom: float) -> Control:
	var control = Control.new()
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(control)
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	control.offset_left = left
	control.offset_top = top
	control.offset_right = -right
	control.offset_bottom = -bottom
	return control

func span(parent: Control,left: float,top: float,right: float,bottom: float) -> Control:
	var block = Control.new()
	block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(block)
	block.anchor_left = left
	block.anchor_top = top
	block.anchor_right = right
	block.anchor_bottom = bottom
	return block

func stretch_content(parent: Control,content: Control):
	parent.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func show_title():
	clear_screen("title")
	var background = TextureRect.new()
	background.texture = TITLE_ART
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stretch_content(ui,background)
	var fade = TextureRect.new()
	var stops = Gradient.new()
	stops.offsets = PackedFloat32Array([0.0,0.30,0.57,1.0])
	stops.colors = PackedColorArray([Color("#071831"),Color("#071831ed"),Color("#07183165"),Color("#07183109")])
	var texture = GradientTexture2D.new()
	texture.gradient = stops
	fade.texture = texture
	fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stretch_content(ui,fade)
	var outer = inset(ui,74,57,0,15)
	var menu = column(outer,8)
	menu.custom_minimum_size.x = 328
	menu.position = Vector2.ZERO
	label(menu,"◆ ━━━━━",19,TEAL)
	var title = label(menu,"OPEN\nSEA",79,CREAM)
	title.add_theme_constant_override("line_spacing",-28)
	title.add_theme_constant_override("outline_size",8)
	title.add_theme_color_override("font_outline_color",DARK)
	var spacer = Control.new()
	spacer.custom_minimum_size.y = 9
	menu.add_child(spacer)
	top_action = action(menu,"▶  Start Voyage",open_launch,true)
	var save: Dictionary = profile.data.resume
	var resume_caption := "Continue Voyage"
	if not save.is_empty():
		var time: int = int(save.get("wave",0.0))
		resume_caption += "   %02d:%02d" % [floori(time/60.0),time%60]
	action(menu,resume_caption,resume_voyage,false,save.is_empty())
	action(menu,"Shipyard  ·  %d pts" % int(profile.data.points),show_shipyard)
	action(menu,"Compendium",show_archive)
	action(menu,"Options",func(): show_options(false))
	action(menu,"Exit",confirm_exit)
	label(menu,"↑ ↓  Navigate     Enter  Select",13,MUTED)
	focus_action.call_deferred(top_action)

func base_page(screen_id: String,heading: String,subhead: String,keep_overlay := false) -> VBoxContainer:
	clear_screen(screen_id,keep_overlay)
	fill(ui,DARK)
	var zone = inset(ui,40,24,40,26)
	var content = VBoxContainer.new()
	content.add_theme_constant_override("separation",12)
	stretch_content(zone,content)
	var top = row(content)
	var heading_block = column(top,2)
	wide(heading_block)
	label(heading_block,heading,40,CREAM)
	label(heading_block,subhead,15,MUTED)
	action(top,"←  Main Menu",show_title)
	return content

func scroller(parent: Node) -> VBoxContainer:
	var sc = ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(sc)
	wide(sc)
	tall(sc)
	var inner = column(sc,7)
	wide(inner)
	return inner

func dialog(heading: String,subhead := "",dialog_width := 510,dialog_height := 380,reuse := false) -> VBoxContainer:
	var body: VBoxContainer
	var surface: PanelContainer
	if reuse and is_instance_valid(overlay):
		body = overlay.get_meta("dialog_body")
		surface = body.get_parent() as PanelContainer
		clear_children(body)
		overlay.remove_meta("has_primary_focus")
	else:
		clear_overlay()
		overlay = Control.new()
		overlay.z_index = 10
		overlay.mouse_filter = Control.MOUSE_FILTER_STOP
		stretch_content(ui,overlay)
		fill(overlay,Color(0.025,0.067,0.13,0.82),true)
		var center := CenterContainer.new()
		stretch_content(overlay,center)
		surface = panel(center,DARK,24,20)
		body = column(surface,11)
		overlay.set_meta("dialog_body",body)
	surface.custom_minimum_size = Vector2(dialog_width,dialog_height)
	label(body,heading,33)
	if not subhead.is_empty():
		var intro = label(body,subhead,16,MUTED,true)
		intro.custom_minimum_size.x = dialog_width-52
	return body

func open_launch():
	var text = "Sail the four stretches of Open Sea. Defeat the final boss to unlock Endless."
	if not profile.data.resume.is_empty():
		text += "\nSetting sail replaces your saved voyage."
	var body = dialog("Start Voyage",text,510,320)
	action(body,"Set Sail",func(): launch("Voyage"),true)
	action(body,"Endless",func(): launch("Endless"),false,not profile.data.endless)
	action(body,"Gauntlet · 9 bosses",func(): launch("Gauntlet"))
	action(body,"Back",clear_overlay)
	top_action = body.get_child(2)

func confirm_exit():
	var body = dialog("Exit Open Sea?","Your shipyard and saved voyage will be kept.",470,245)
	action(body,"Exit",func():
		profile.flush()
		get_tree().quit()
	)
	action(body,"Back",clear_overlay,true)

func show_options(from_game: bool):
	var body = dialog("Options","",510,376)
	for item in [["Automatic broadside fire","auto_fire"],["Animated surface ripples","water"],["Sound effects","sound"]]:
		var setting: String = item[1]
		var check = CheckButton.new()
		check.text = item[0]
		check.button_pressed = profile.data.settings[setting]
		check.toggled.connect(func(value):
			profile.data.settings[setting] = value
			profile.flush()
		)
		body.add_child(check)
	var volume = row(body)
	label(volume,"Volume",15,MUTED)
	var slider = HSlider.new()
	slider.min_value = 0
	slider.max_value = 1
	slider.step = 0.05
	slider.value = profile.data.settings.volume
	slider.value_changed.connect(func(value): profile.data.settings.volume = value)
	volume.add_child(slider)
	wide(slider)
	action(body,"Dev Mode · %s" % ("On" if dev_mode_unlocked else "Locked"),open_dev_mode.bind(from_game))
	action(body,"Done",func():
		profile.flush()
		if from_game: pause_game()
		else: clear_overlay()
	,true)

func open_dev_mode(from_game: bool):
	if dev_mode_unlocked:
		show_dev_tools(from_game)
		return
	var body = dialog("Dev Mode","Enter the password to unlock tools for this session.",510,310)
	var password := labeled_ship_text(body,"Password","")
	password.secret = true
	var feedback := label(body,"",15,RED)
	var unlock := func(attempt: String):
		password.clear()
		if attempt.sha256_text()!=DEV_PASSWORD_HASH:
			feedback.text = "Incorrect password."
			password.grab_focus()
			return
		dev_mode_unlocked = true
		show_dev_tools(from_game)
	password.text_submitted.connect(unlock)
	action(body,"Unlock",func(): unlock.call(password.text),true)
	action(body,"Back",show_options.bind(from_game))
	focus_action.call_deferred(password)

func show_dev_tools(from_game: bool,status := "",status_color := TEAL):
	if not dev_mode_unlocked:
		open_dev_mode(from_game)
		return
	var body = dialog("Dev Mode","Shipyard Points: %d  ·  Endless: %s" % [
		int(profile.data.points),"Unlocked" if profile.data.endless else "Locked"],510,350)
	action(body,"Add %d Shipyard Points" % DEV_POINT_GRANT,apply_dev_progress.bind(from_game,DEV_POINT_GRANT,false))
	action(body,"Unlock Endless",apply_dev_progress.bind(from_game,0,true),false,profile.data.endless)
	label(body,status,15,status_color)
	var navigation := row(body)
	wide(action(navigation,"Back",show_options.bind(from_game),true))
	wide(action(navigation,"Lock Dev Mode",func():
		dev_mode_unlocked = false
		show_options(from_game)
	))

func apply_dev_progress(from_game: bool,point_grant: int,unlock_endless: bool):
	if not dev_mode_unlocked:
		return
	var previous_points: int = profile.data.points
	var previous_endless: bool = profile.data.endless
	profile.data.points += point_grant
	profile.data.endless = previous_endless or unlock_endless
	if not profile.flush():
		profile.data.points = previous_points
		profile.data.endless = previous_endless
		show_dev_tools(from_game,"The profile could not be saved.",RED)
		return
	if not from_game:
		show_title()
	show_dev_tools(from_game,"Progress saved.")

func tone(kind: String) -> AudioStreamWAV:
	var stream = AudioStreamWAV.new()
	stream.mix_rate = 22050
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	var duration: float = {"fire":0.075,"hit":0.13,"pickup":0.11,"level":0.31,"boss":0.38,"click":0.055}[kind]
	var frequency: float = {"fire":105.0,"hit":175.0,"pickup":612.0,"level":475.0,"boss":147.0,"click":420.0}[kind]
	var samples = int(duration*stream.mix_rate)
	var bytes = PackedByteArray()
	bytes.resize(samples*2)
	for i in range(samples):
		var t = float(i)/samples
		var step = 1.0+floor(t*3.0)*0.24 if kind in ["level","pickup"] else 1.0-t*0.24
		var signal_value = sin(TAU*i*frequency*step/stream.mix_rate)
		var envelope = (1.0-t)*minf(1.0,t*45.0)
		bytes.encode_s16(i*2,int(signal_value*envelope*4900))
	stream.data = bytes
	return stream

func play(kind: String):
	if not profile.data.settings.sound:
		return
	sound_player.stream = sound_bank.get(kind)
	sound_player.volume_db = linear_to_db(maxf(0.001,float(profile.data.settings.volume)))
	sound_player.play()

func resume_voyage():
	if not profile.data.resume.is_empty():
		launch(profile.data.resume.get("mode","Voyage"),profile.data.resume.duplicate(true))

func launch(mode: String,resume: Dictionary = {}):
	if not profile.mounted().any(func(module):return module.type in Catalog.WEAPONS) and resume.is_empty():
		var body = dialog("Mount a weapon","Visit the Shipyard and fit a cannon, harpoon, mortar, or Tesla Tower before you sail.",480,245)
		action(body,"Shipyard",show_shipyard,true)
		action(body,"Back",clear_overlay)
		return
	remove_game()
	clear_screen("game")
	game = Voyage.new()
	add_child(game)
	game.changed.connect(update_hud)
	game.draft_requested.connect(show_draft)
	game.fusion_requested.connect(show_fusion)
	game.result_ready.connect(show_result)
	game.sound.connect(play)
	build_hud()
	game.initialize(profile,mode,resume)
	game.checkpoint()
	update_hud()

func remove_game():
	if is_instance_valid(game):
		remove_child(game)
		game.queue_free()
	game = null

func bar(parent: Node,color: Color) -> ProgressBar:
	var progress = ProgressBar.new()
	progress.show_percentage = false
	progress.custom_minimum_size.y = 9
	progress.add_theme_stylebox_override("background",box(DARK,STROKE,1,0,0))
	progress.add_theme_stylebox_override("fill",box(color,color,0,0,0))
	parent.add_child(progress)
	return progress

func build_hud():
	hud = Control.new()
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stretch_content(ui,hud)
	var left = panel(span(hud,0.014,0.018,0.255,0.018),Color("#081b32ec"),12,8)
	left.anchor_right = 1.0
	var status = column(left,4)
	hp_label = label(status,"",15,CREAM)
	hp_bar = bar(status,RED)
	xp_label = label(status,"",14,TEAL)
	xp_bar = bar(status,TEAL)
	card_label = label(status,"",12,MUTED,true)
	var center = span(hud,0.31,0.018,0.69,0.018)
	var mid = column(center,4)
	mid.anchor_right = 1
	hud_clock = label(mid,"",26,CREAM)
	hud_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_status = label(mid,"",14,GOLD)
	hud_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vessel_label = label(mid,"",13,MUTED)
	vessel_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vessel_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	burst_label = label(mid,"",14,TEAL)
	burst_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var on_right = span(hud,0.80,0.020,0.988,0.02)
	var nav = row(on_right,6)
	nav.anchor_right = 1
	wide(action(nav,"Pause  [Esc]",pause_game))
	var bottom = span(hud,0.20,0.90,0.80,0.90)
	var info = column(bottom)
	info.anchor_right = 1
	boss_label = label(info,"",14,GOLD)
	boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_bar = bar(info,GOLD)
	hud_tip = label(info,"",13,CREAM)
	hud_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func update_hud():
	if not is_instance_valid(game) or not is_instance_valid(hp_bar):
		return
	hp_bar.max_value = game.max_hull()
	hp_bar.value = game.hull
	hp_label.text = "Hull   %d / %d" % [ceili(game.hull),int(game.max_hull())]
	xp_bar.max_value = game.requirement
	xp_bar.value = game.xp
	xp_label.text = "Level %d   ·   %s / %s XP" % [game.level,short_number(game.xp),short_number(game.requirement)]
	var held: PackedStringArray = []
	for id in game.cards:
		var rank: int = game.cards[id]
		held.append(Catalog.CARD_NAMES.get(id,id)+(" "+ROMANS[rank] if id in Catalog.OBJECTS else " ×%d"%rank if rank>1 else ""))
	card_label.text = "  ·  ".join(held)
	card_label.visible = not held.is_empty()
	hud_clock.text = "%s   %s" % [game.mode,game.stamp()]
	hud_status.text = "%d kills  ·  %d pts" % [game.killed,game.payout()]
	if game.clock_time>0:
		hud_status.text += "   CLOCK %.1fs" % game.clock_time
	if game.shield_time>0:
		hud_status.text += "   SHIELD %.1fs" % game.shield_time
	if game.bullet_time>0:
		hud_status.text += "   BULLET %.1fs" % game.bullet_time
	var identity: Dictionary = game.yard_bonuses.get("captain",{})
	vessel_label.text = "%s  ·  %s" % [identity.get("vessel","The Sloop"),identity.get("name","Captain")]
	burst_label.visible = game.rank("burst")>0
	if game.burst_time>0.0:
		burst_label.text = "Coup De Burst   %.1f s" % game.burst_time
	elif game.burst_wait>0.0:
		burst_label.text = "Coup De Burst   %.1f s cooldown" % game.burst_wait
	else:
		burst_label.text = "Coup De Burst ready   [Space]"
	hud_tip.text = game.notice if game.notice_time>0 else "A / D  Steer   ·   W / S  Throttle   ·   J  Fire   ·   Esc  Pause"
	var has_boss := false
	for enemy in game.enemies:
		if enemy.boss and enemy.hp>0:
			has_boss = true
			boss_label.text = ("%d/9 · " % (game.boss_count+1) if game.mode=="Gauntlet" else "")+Catalog.ENEMIES[enemy.kind].name
			boss_bar.max_value = enemy.max
			boss_bar.value = enemy.hp
			break
	boss_bar.visible = has_boss
	boss_label.visible = has_boss

func short_number(value: float) -> String:
	if value>=1000000:
		return String.num_scientific(value)
	if is_equal_approx(value,round(value)):
		return str(int(value))
	return "%.1f"%value

func illustrated_icon(parent: Node, texture: Texture2D, dimensions: Vector2) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = texture
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	picture.custom_minimum_size = dimensions
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(picture)
	return picture

func show_draft(choices: Array):
	var show_reroll: bool = game.global_level("lucky_coin")>0
	var body = dialog("Choose a card","Level %d   ·   %d pick%s available" % [game.level,game.draft_count,"s" if game.draft_count!=1 else ""],900,518 if show_reroll else 468)
	var picks = row(body,10)
	for i in range(choices.size()):
		var id: String = choices[i]
		var tile = panel(picks,CARD,13,12)
		tile.custom_minimum_size.x = 250
		wide(tile)
		var cell = column(tile,7)
		var object = id in Catalog.OBJECTS
		var rank: int = game.rank(id)+1
		label(cell,("OBJECT  /  TIER "+ROMANS[rank]) if object else "STAT",13,TEAL)
		var artwork = panel(cell,DARK,5,6)
		illustrated_icon(artwork,Art.icon(id),Vector2(147,121))
		label(cell,Catalog.CARD_NAMES[id],21)
		var pitch = label(cell,Catalog.CARD_TEXT[id],15,MUTED,true)
		pitch.custom_minimum_size = Vector2(214,65)
		var spec = label(cell,Catalog.tier_stats(id,rank) if object else "Picks this voyage: %d" % (rank-1),14,GOLD,true)
		spec.custom_minimum_size.y = 45
		var spacer := Control.new()
		cell.add_child(spacer)
		tall(spacer)
		action(cell,"Pick  [%d]" % (i+1),func():
			clear_overlay()
			game.choose_card(id)
		,true)
	if show_reroll:
		var footer := row(body,10)
		illustrated_icon(footer,LUCKY_COIN_ART,Vector2(30,30))
		var feedback := label(footer,"%d reroll%s left this voyage" % [game.lucky_rerolls,"" if game.lucky_rerolls==1 else "s"],15,GOLD)
		wide(feedback)
		action(footer,"Reroll Cards",func():
			if not game.reroll_draft():
				feedback.text = "Reroll unavailable. Your coin was kept."
		,false,game.lucky_rerolls<=0)

func show_fusion(recipes: Array):
	var body = dialog("Fusion","Combine the listed Objects into one card for this voyage.",660,320)
	for id in recipes:
		var ingredients: PackedStringArray = []
		for source in Catalog.RECIPES[id]:
			ingredients.append(Catalog.CARD_NAMES[source]+" "+ROMANS[Catalog.RECIPES[id][source]])
		var recipe = row(body,12)
		illustrated_icon(recipe,Art.icon(id),Vector2(65,63))
		var description = column(recipe,4)
		wide(description)
		action(description,Catalog.CARD_NAMES[id]+"  ·  "+" + ".join(ingredients),func():
			clear_overlay()
			game.fuse(id)
		,true)
		label(description,Catalog.CARD_TEXT[id],13,MUTED,true)
	action(body,"Discard Pickup",func():
		clear_overlay()
		game.discard_fusion()
	)

func pause_game():
	if not is_instance_valid(game) or game.ended:
		return
	game.halted = true
	game.checkpoint()
	var body = dialog("Voyage Paused","Open Sea   ·   "+game.stamp(),490,329)
	action(body,"Resume Voyage",unpause,true)
	action(body,"Options",func(): show_options(true))
	action(body,"Save & Main Menu",func():
		game.checkpoint()
		remove_game()
		show_title()
	)
	action(body,"End Voyage & Bank Points",func():
		var confirmation = dialog("Return to port?","This voyage will finish and its Shipyard Points will be banked.",535,248)
		action(confirmation,"Bank Points",func(): game.finish(false),true)
		action(confirmation,"Back",pause_game)
	)

func unpause():
	clear_overlay()
	if is_instance_valid(game):
		game.halted = false

func show_result(result: Dictionary):
	var title = "Voyage Complete" if result.win else "Back to Port"
	var body = dialog(title,"%s   ·   %s wave time   ·   Level %d" % [result.mode,result.clock,result.level],560,380)
	var breakdown = column(panel(body,CARD,15,11),5)
	label(breakdown,"%d regular kills  +  %d elites  +  %d bosses" % [result.kills,result.elites,result.bosses],16)
	label(breakdown,"%d base points  ×  %.3f bonus" % [result.subtotal,result.multiplier],15,MUTED)
	label(breakdown,"+%d Shipyard Points" % result.points,29,GOLD)
	if result.win:
		label(body,"Gauntlet conquered" if result.mode=="Gauntlet" else "Endless unlocked",16,TEAL)
	action(body,"Visit Shipyard",func():
		remove_game()
		show_shipyard()
	,true)
	action(body,"Main Menu",func():
		remove_game()
		show_title()
	)

func _input(event: InputEvent):
	if screen!="game" or not is_instance_valid(game) or game.halted or game.ended:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_SPACE:
		game.activate_burst()
		get_viewport().set_input_as_handled()

func _unhandled_key_input(event: InputEvent):
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if screen != "game" or not is_instance_valid(game):
		if event.keycode == KEY_ESCAPE:
			if is_instance_valid(overlay): clear_overlay()
			elif screen!="title": show_title()
		return
	if game.ended:
		return
	if not game.fusion_choices.is_empty():
		if event.keycode==KEY_ESCAPE:
			clear_overlay()
			game.discard_fusion()
			get_viewport().set_input_as_handled()
		return
	if game.halted and not game.offers.is_empty():
		var index = int(event.keycode)-int(KEY_1)
		if index>=0 and index<game.offers.size():
			var choice: String = game.offers[index]
			clear_overlay()
			game.choose_card(choice)
		return
	if event.keycode == KEY_ESCAPE:
		if game.halted: unpause()
		else: pause_game()
		get_viewport().set_input_as_handled()

func show_shipyard(keep_overlay := false):
	var previous_scroll := 0
	if screen=="yard" and is_instance_valid(yard_scroll):
		previous_scroll=yard_scroll.scroll_vertical
	var content = base_page("yard","Shipyard","%d Shipyard Points  ·  %d / %d slots fitted  ·  %d / %d crew aboard" % [
		profile.data.points,profile.mounted().size(),profile.data.slots,profile.data.roster.size(),profile.crew_capacity()],keep_overlay)
	yard_scroll=null
	var tabs = row(content,8)
	for tab in ["Vessel","Global","Recruit","Training","Captain"]:
		wide(action(tabs,tab,func():
			yard_scroll=null
			yard_tab=tab
			show_shipyard()
		,yard_tab==tab))
	if yard_tab=="Vessel":
		var vessel_tabs = row(content,7)
		for view in ["Mounts","Storehouse"]:
			action(vessel_tabs,view,func():
				yard_scroll=null
				yard_vessel_view=view
				show_shipyard()
			,yard_vessel_view==view)
	if yard_tab=="Vessel" and yard_vessel_view=="Storehouse":
		var body = scroller(content)
		yard_scroll=body.get_parent() as ScrollContainer
		show_storehouse(body)
		yard_scroll.set_deferred("scroll_vertical",previous_scroll)
	else:
		var stage := YardRoom.new()
		stage.room=yard_tab
		stage.ship_slots=profile.data.slots
		wide(stage)
		tall(stage)
		content.add_child(stage)
		match yard_tab:
			"Vessel","Training": show_dockyard(content,stage,yard_tab=="Training")
			"Global": show_merchant(stage)
			"Recruit": show_tavern(content,stage)
			"Captain": show_quarters(content,stage)
	var bottom = row(content)
	action(bottom,"Start Voyage",open_launch,true).custom_minimum_size.x = 160
	if keep_overlay and is_instance_valid(overlay):
		ui.move_child(overlay,-1)

func show_dockyard(content: VBoxContainer, stage, training: bool):
	var deck_count := ceili(profile.data.slots/float(SLOTS_PER_DECK))
	yard_slot_page = clampi(yard_slot_page,0,deck_count-1)
	if training:
		show_dock_board(stage,deck_count)
		show_deck_markers(stage)
	else:
		show_mount_zones(stage)

	var controls := row(content,8)
	if training:
		wide(label(controls,"Training adds 10% effectiveness per level to crew at that station type.",14,MUTED,true))
		action(controls,"Crew Roster",open_roster)
	else:
		var spacer := Control.new()
		controls.add_child(spacer)
		wide(spacer)
		var hull_cost: int = profile.hull_reinforce_price()
		var hull := action(controls,"Reinforce Hull  ·  %d pts" % hull_cost,func():
			if profile.reinforce_hull(): show_shipyard()
		,false,profile.data.points<hull_cost)
		hull.tooltip_text="Reinforcement level %d · +16 max hull and +0.5 damage reduction per level. Uses no slot." % profile.data.hull_level
		var expansion_cost: int = profile.hull_expand_price()
		var expand := action(controls,"Expand Deck  ·  %d pts" % expansion_cost,func():
			if profile.expand_deck():
				yard_slot_page=floori((profile.data.slots-1)/float(SLOTS_PER_DECK))
				show_shipyard()
		,false,profile.data.points<expansion_cost)
		expand.tooltip_text="+1 deck slot and space for +2 crew."

func show_dock_board(stage, deck_count: int):
	var board := PanelContainer.new()
	var frame := box(Color("#442a21"),Color("#9d6740"),3,9,8)
	frame.shadow_color=Color("#15202ac4")
	frame.shadow_size=3
	frame.shadow_offset=Vector2(3,3)
	board.add_theme_stylebox_override("panel",frame)
	stage.add_child(board)
	stage.attach_dock_board(board)
	var plank := column(board,5)
	var title := label(plank,"DOCKMASTER’S BOARD",12,GOLD)
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var vessel := label(plank,profile.data.captain.vessel,19)
	vessel.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	vessel.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	vessel.tooltip_text=profile.data.captain.vessel
	var list := ScrollContainer.new()
	list.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	list.custom_minimum_size.y = mini(deck_count,5)*36-4
	list.follow_focus=true
	plank.add_child(list)
	var plates := column(list,4)
	wide(plates)
	var installed := {}
	for item in profile.mounted():
		var deck := floori(float(item.slot_id)/SLOTS_PER_DECK)
		installed[deck]=installed.get(deck,0)+1
	var deck_group := ButtonGroup.new()
	for page in range(deck_count):
		var capacity := mini(SLOTS_PER_DECK,profile.data.slots-page*SLOTS_PER_DECK)
		var fitted := int(installed.get(page,0))
		var plate := action(plates,"Deck %d" % (page+1),select_deck.bind(stage,page))
		plate.alignment=HORIZONTAL_ALIGNMENT_LEFT
		plate.add_theme_font_size_override("font_size",14)
		plate.custom_minimum_size.y=32
		plate.toggle_mode=true
		plate.button_group=deck_group
		plate.set_pressed_no_signal(page==yard_slot_page)
		plate.tooltip_text="Deck %d · %d of %d slots fitted" % [page+1,fitted,capacity]
		set_brass_plate(plate,false)
		var count := label(plate,"%d / %d" % [fitted,capacity],13,Color("#2f1c13"))
		count.mouse_filter=Control.MOUSE_FILTER_IGNORE
		count.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		count.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		count.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
		count.offset_left=-56
		count.offset_right=-10
		count.offset_top=0
		count.offset_bottom=0
		if page==yard_slot_page and page>=5:
			list.ensure_control_visible.call_deferred(plate)

func set_brass_plate(button: Button, empty: bool):
	var base_color := Color("#8c6241") if empty else Color("#ad7846")
	var lip_color := Color("#cc965e") if empty else Color("#ddb575")
	var engraving := Color("#fff0cc") if empty else Color("#26170e")
	var plate := box(base_color,lip_color,2,8,4)
	plate.set_border_width(SIDE_BOTTOM,3)
	plate.set_corner_radius_all(2)
	button.add_theme_stylebox_override("normal",plate)
	button.add_theme_stylebox_override("hover",box(Color("#e3bb81"),Color("#f5d9a0"),2,8,4))
	button.add_theme_stylebox_override("hover_pressed",box(Color("#f0cc8f"),Color("#ffe1ab"),2,8,4))
	button.add_theme_stylebox_override("pressed",box(Color("#e5ba72"),Color("#ffe4a9"),2,8,4))
	button.add_theme_stylebox_override("disabled",box(Color("#604839"),Color("#967556"),1,8,4))
	for state in ["font_color","font_focus_color"]:
		button.add_theme_color_override(state,engraving)
	for state in ["font_hover_color","font_pressed_color","font_hover_pressed_color"]:
		button.add_theme_color_override(state,Color("#2f1c13"))
	button.add_theme_color_override("font_disabled_color",Color("#e0c49b"))

func select_deck(stage, page: int):
	if page==yard_slot_page:
		return
	yard_slot_page=page
	stage.clear_deck_markers()
	show_deck_markers(stage)

func show_deck_markers(stage):
	var first := yard_slot_page*SLOTS_PER_DECK
	var last := mini(first+SLOTS_PER_DECK,profile.data.slots)
	var positions := [Vector2(0.337,0.649),Vector2(0.437,0.714),Vector2(0.563,0.714),Vector2(0.663,0.649)]
	for slot_id in range(first,last):
		var module: Dictionary = profile.module_in_slot(slot_id)
		var fitted := not module.is_empty()
		var nameplate: String = "%02d  %s" % [slot_id+1,Catalog.MODULES[module.type].name if fitted else "Empty"]
		var train := Callable()
		if fitted:
			train=open_training.bind(module.type,module.id,module.level)
		var marker := action(stage,nameplate,train,false,not fitted)
		marker.add_theme_font_size_override("font_size",13)
		set_brass_plate(marker,not fitted)
		marker.custom_minimum_size = Vector2(92,30)
		var at: Vector2 = positions[slot_id-first]
		stage.attach(marker,at,true)
		if fitted:
			var copy := "%s Mk %d • %s\nCrew • %s\nTraining level %d • %d pts" % [
				Catalog.MODULES[module.type].name,module.level,module.zone,crew_summary(module.id),
				profile.training_level(module.type),profile.training_price(module.type)]
			stage.attach_crew(at,profile.crew_at(module.id))
			stage.inspect_on_hover(marker,copy,Vector2(0.60,0.08))
	var hull_post := action(stage,"Hull crew",open_training.bind("hull",Profile.HULL_POST,0))
	var at := Vector2(0.5,0.799)
	stage.attach(hull_post,at,true)
	stage.attach_crew(at,profile.crew_at(Profile.HULL_POST))
	stage.inspect_on_hover(hull_post,"Hull • Crew %s\nTraining level %d • %d pts" % [
		crew_summary(Profile.HULL_POST),profile.training_level("hull"),profile.training_price("hull")],Vector2(0.60,0.08))

func show_mount_zones(stage):
	var positions := {
		"Port":Vector2(0.51,0.52), "Starboard":Vector2(0.51,0.82),
		"Stern":Vector2(0.30,0.68), "Bow":Vector2(0.71,0.68),
		"Mast":Vector2(0.55,0.33), "Shipwheel":Vector2(0.34,0.47)
	}
	for zone in Profile.MOUNT_ZONES:
		var fitted: int = profile.modules_in_zone(zone).size()
		var marker := action(stage,"%s\n%d fitted" % [zone,fitted],open_module_zone.bind(zone))
		marker.custom_minimum_size=Vector2(104,45)
		marker.add_theme_font_size_override("font_size",14)
		marker.tooltip_text="Manage %s modules" % zone
		set_brass_plate(marker,fitted==0)
		stage.attach(marker,positions[zone],true)

func open_module_zone(zone: String, refresh := false, replace_id := 0, reserve_ids: Array = []):
	var scroll_positions: Array[int] = []
	if refresh and overlay.get_meta("module_zone","")==zone:
		for list in overlay.get_meta("module_lists",[]):
			scroll_positions.append(list.scroll_vertical)
	var free: int = profile.open_deck_slots()
	var fitted: Array = profile.modules_in_zone(zone)
	var body := dialog(zone+" Modules","%d fitted here   •   %d of %d deck slots open across the vessel   •   %d pts" % [
		fitted.size(),free,profile.data.slots,profile.data.points],920,535,refresh)
	overlay.set_meta("module_zone",zone)
	var tabs := row(body,6)
	for location in Profile.MOUNT_ZONES:
		var tab := action(tabs,location,open_module_zone.bind(location,true),false,location==zone)
		wide(tab)
		if location==zone:
			tab.add_theme_stylebox_override("disabled",box(GOLD,Color("#ffe1a3"),1,12,7))
			tab.add_theme_color_override("font_disabled_color",DARK)
	var split := row(body,12)
	tall(split)
	var fitted_panel := panel(split,CARD,10,8)
	fitted_panel.custom_minimum_size.x=342
	var fitted_body := column(fitted_panel,6)
	label(fitted_body,"Fitted Modules",19,TEAL)
	var installed := scroller(fitted_body)
	if fitted.is_empty():
		label(installed,"No modules fitted here.",15,MUTED)
	for module in fitted:
		var item := column(panel(installed,DARK,9,6),4)
		label(item,module_caption(module),16)
		var crew := label(item,"Crew  •  "+crew_summary(module.id),13,MUTED)
		crew.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		crew.tooltip_text=crew.text
		var controls := row(item,7)
		var cost: int = profile.module_upgrade_price(module)
		var upgrade := action(controls,"Upgrade • %d pts" % cost,change_module_zone.bind(
			profile.upgrade_module.bind(module),zone,replace_id,reserve_ids),false,profile.data.points<cost)
		upgrade.tooltip_text="Upgrade to Mk %d" % (module.level+1)
		action(controls,"Store",change_module_zone.bind(profile.equip.bind(module,false),zone,replace_id,reserve_ids))

	var available_panel := panel(split,CARD,10,8)
	wide(available_panel)
	var available_body := column(available_panel,6)
	label(available_body,"Available Modules",19,TEAL)
	var target := OptionButton.new()
	target.add_item("Use an open deck slot" if free>0 else "Move here or choose a module to swap")
	var replacements: Array = [{}]
	for module in fitted:
		target.add_item("Swap with "+module_caption(module))
		replacements.append(module)
		if module.id==replace_id:
			target.select(replacements.size()-1)
	available_body.add_child(target)
	var available := scroller(available_body)
	var fitting_buttons: Array[Button] = []
	var has_available := false
	for module in profile.data.inventory:
		if module.mounted and module.zone==zone:
			continue
		has_available=true
		var source: String = module.zone if module.mounted else "Storehouse"
		var fit := action(available,"%s   •   %s" % [module_caption(module),source],func():
			var replacing: Dictionary = replacements[target.selected]
			change_module_zone(profile.fit_in_zone.bind(zone,module,replacing,reserve_ids.duplicate()),zone)
		)
		fit.alignment=HORIZONTAL_ALIGNMENT_LEFT
		fit.tooltip_text=Catalog.MODULES[module.type].description
		if not module.mounted:
			fitting_buttons.append(fit)
	if not has_available:
		label(available,"Buy spare equipment in the Storehouse.",15,MUTED,true)
	var update_options := func(index: int):
		for button in fitting_buttons:
			button.disabled=index==0 and free==0
	target.item_selected.connect(update_options)
	update_options.call(target.selected)

	var crew_options: Array = [{}]
	crew_options.append_array(profile.crew_at(0))
	if crew_options.size()>1:
		var reserve := OptionButton.new()
		reserve.tooltip_text="Select up to two crew for the next fitting. Select a name again to remove it."
		reserve.add_item("Assign reserve crew on fitting")
		for member in crew_options.slice(1):
			reserve.add_item(member.name)
		reserve.item_selected.connect(func(index: int):
			if index==0:
				reserve_ids.clear()
			else:
				var member: Dictionary = crew_options[index]
				if member.id in reserve_ids:
					reserve_ids.erase(member.id)
				elif reserve_ids.size()<2:
					reserve_ids.append(member.id)
			reserve.select(0)
			update_reserve_selection(reserve,crew_options,reserve_ids)
		)
		available_body.add_child(reserve)
		update_reserve_selection(reserve,crew_options,reserve_ids)
	var footer := row(body)
	var spacer := Control.new()
	footer.add_child(spacer)
	wide(spacer)
	action(footer,"Close",clear_overlay)
	var lists := [installed.get_parent(),available.get_parent()]
	overlay.set_meta("module_lists",lists)
	for index in range(scroll_positions.size()):
		lists[index].set_deferred("scroll_vertical",scroll_positions[index])

func update_reserve_selection(reserve: OptionButton, crew_options: Array, reserve_ids: Array):
	for index in range(1,crew_options.size()):
		var member: Dictionary = crew_options[index]
		reserve.set_item_text(index,member.name+(" (selected)" if member.id in reserve_ids else ""))
	reserve.set_item_text(0,"Reserve crew selected: %d / 2" % reserve_ids.size())

func module_caption(module: Dictionary) -> String:
	return "%s Mk %d  #%d" % [Catalog.MODULES[module.type].name,module.level,module.id]

func change_module_zone(change: Callable, zone: String, replace_id := 0, reserve_ids: Array = []):
	if change.call():
		show_shipyard(true)
		open_module_zone(zone,true,replace_id,reserve_ids)

func show_merchant(stage):
	var anchors := [Vector2(0.11,0.76),Vector2(0.305,0.76),Vector2(0.50,0.76),Vector2(0.695,0.76),Vector2(0.89,0.76)]
	var icons := ["turn","medallion","xp_cache","pickup_range","lucky_coin"]
	var titles := ["Enemy Spawn","Score","XP Gain","Power-ups","Lucky Coin"]
	for index in range(Catalog.GLOBAL_UPGRADES.size()):
		var upgrade: String = Catalog.GLOBAL_UPGRADES.keys()[index]
		var coin := upgrade=="lucky_coin"
		var info: Dictionary = Catalog.GLOBAL_UPGRADES[upgrade]
		var marker := action(stage,"",open_global_upgrade.bind(upgrade))
		marker.custom_minimum_size=Vector2(121,84)
		marker.add_theme_stylebox_override("normal",box(Color(0.09,0.06,0.12,0.82),Color("#c28c57"),2,2,2))
		var inset_content := column(marker,1)
		inset_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		inset_content.mouse_filter=Control.MOUSE_FILTER_IGNORE
		var icon := illustrated_icon(inset_content,LUCKY_COIN_ART if coin else Art.icon(icons[index]),Vector2(44,46))
		icon.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		var status := "%d owned" % profile.global_level(upgrade) if coin else "Lv %d" % profile.global_level(upgrade)
		var nameplate := label(inset_content,"%s\n%s  ·  %d pts" % [titles[index],status,profile.global_price(upgrade)],13,CREAM)
		nameplate.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		nameplate.mouse_filter=Control.MOUSE_FILTER_IGNORE
		stage.attach(marker,anchors[index])
		stage.inspect_on_hover(marker,info.text,Vector2(0.60,0.31))

func open_global_upgrade(upgrade: String, refresh := false):
	var info: Dictionary = Catalog.GLOBAL_UPGRADES[upgrade]
	var cost: int = profile.global_price(upgrade)
	var rank_value: int = profile.global_level(upgrade)
	var coin := upgrade=="lucky_coin"
	var body := dialog(info.name,info.text,510,300 if coin else 265,refresh)
	label(body,"%d owned  ·  %d pts per coin" % [rank_value,cost] if coin else "Current level %d  ·  %d pts to upgrade" % [rank_value,cost],17,TEAL)
	if coin:
		label(body,"Charges refresh when you start a new voyage.",15,MUTED,true)
	action(body,"Buy Lucky Coin" if coin else "Buy Upgrade",func():
		if profile.buy_global(upgrade):
			show_shipyard(true)
			open_global_upgrade(upgrade,true)
	,true,profile.data.points<cost)
	action(body,"Leave",clear_overlay)

func show_tavern(content: VBoxContainer, stage):
	var offers: Array = profile.data.tavern_offers
	var portraits: PackedInt32Array = profile.tavern_portraits()
	var x_points := YardRoom.TAVERN_SEAT_X
	for index in range(offers.size()):
		var offer: Dictionary = offers[index]
		var inspect := open_hire_offer.bind(offer,portraits[index])
		var marker := action(stage,offer.name,inspect)
		marker.custom_minimum_size.x=121
		marker.add_theme_stylebox_override("normal",box(Color("#4c2934"),Color("#db9b65"),2,8,5))
		marker.add_theme_color_override("font_color",Catalog.CREW_RARITY[offer.rarity].color)
		stage.attach(marker,Vector2(x_points[index],0.77))
		var copy := "%s · %s\n%d pts" % [offer.rarity,Catalog.CREW_SPECIALTIES[offer.specialty],offer.cost]
		var tip_position := Vector2(clampf(x_points[index]-0.14,0.04,0.67),0.022)
		stage.inspect_on_hover(marker,copy,tip_position)
		var actor_hit := action(stage,"",inspect)
		actor_hit.custom_minimum_size=Vector2.ZERO
		actor_hit.focus_mode=Control.FOCUS_NONE
		actor_hit.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		for state in ["normal","hover","pressed"]:
			actor_hit.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		stage.attach_tavern_recruit(actor_hit,index,portraits[index],offer.pose)
		stage.inspect_on_hover(actor_hit,copy,tip_position)
	var controls := row(content,8)
	wide(label(controls,"New faces arrive after each voyage.",14,MUTED))
	action(controls,"Crew Roster",open_roster)

func open_hire_offer(offer: Dictionary, portrait := -1):
	var face := portrait
	if face<0:
		var seat: int = profile.data.tavern_offers.find(offer)
		face = profile.tavern_portraits()[seat] if seat>=0 else 0
	var badge: Dictionary = Catalog.CREW_RARITY[offer.rarity]
	var body := dialog("Recruit "+offer.name,"",570,318)
	var details := row(body,16)
	illustrated_icon(details,Art.recruit_icon(face,offer.pose),Vector2(165,155))
	var info := column(details,8)
	wide(info)
	label(info,"%s %s" % [offer.rarity,Catalog.CREW_SPECIALTIES[offer.specialty]],18,badge.color,true)
	label(info,"×%.2f base efficiency" % badge.efficiency,16,TEAL)
	label(info,"A matching specialty gives 25% more efficiency at its station.",15,MUTED,true)
	var full: bool = profile.data.roster.size()>=profile.crew_capacity()
	action(body,"Roster Full" if full else "Hire  ·  %d pts" % offer.cost,func():
		if profile.hire_from_tavern(offer.id):
			show_shipyard(true)
			var confirmation := dialog("Crew Hired",offer.name+" joined the reserve crew.",570,210,true)
			action(confirmation,"Close",clear_overlay)
	,true,full or profile.data.points<offer.cost)
	action(body,"Leave",clear_overlay)

func open_roster(refresh := false):
	var body := dialog("Crew Roster","%d / %d berths filled  ·  %d stationed" % [
		profile.data.roster.size(),profile.crew_capacity(),profile.assigned()],865,490,refresh)
	var crew := scroller(body)
	if profile.data.roster.is_empty():
		label(crew,"Meet new crew in the tavern.",16,MUTED,true)
	for member in profile.data.roster:
		crew_row(crew,member)
	action(body,"Close",clear_overlay)

func open_training(station: String, post: int, grade: int, refresh := false):
	var crew: Array = profile.crew_at(post)
	var info: Dictionary = Catalog.STATIONS[station]
	var cost: int = profile.training_price(station)
	var heading: String = info.name if grade==0 else "%s Mk %d" % [info.name,grade]
	var body := dialog(heading,"%s\nTraining improves all crew assigned to this station type." % info.bonus,530,296,refresh)
	label(body,"Training level %d  ·  %s" % [profile.training_level(station),crew_summary(post)],16,TEAL,true)
	if crew.is_empty():
		label(body,"Assign crew to gain the station bonus.",14,MUTED,true)
	action(body,"Train Crew  ·  %d pts" % cost,func():
		if profile.train_station(station):
			show_shipyard(true)
			open_training(station,post,grade,true)
	,true,profile.data.points<cost)
	action(body,"Close",clear_overlay)

func show_quarters(content: VBoxContainer, stage):
	var identity: Dictionary = profile.data.captain
	stage.attach_captain(identity.type)
	var vessel := action(stage,identity.vessel,open_nameplate.bind(true))
	var captain := action(stage,identity.name,open_nameplate.bind(false))
	for plate_button in [vessel,captain]:
		plate_button.add_theme_stylebox_override("normal",box(Color("#6c4729"),Color("#f4cf84"),2,12,6))
		plate_button.add_theme_stylebox_override("hover",box(Color("#8d6138"),Color("#ffe0a1"),2,12,6))
		plate_button.add_theme_font_size_override("font_size",14)
	vessel.tooltip_text="Rename vessel"
	captain.tooltip_text="Rename captain"
	stage.attach(vessel,Vector2(0.5,0.207))
	stage.attach(captain,Vector2(0.865,0.824))
	for index in range(Catalog.CAPTAINS.size()):
		var kind: String = Catalog.CAPTAINS.keys()[index]
		var outfit: Dictionary = Catalog.CAPTAINS[kind]
		var jacket := action(stage,"",func():
			profile.save_captain(identity.name,identity.vessel,kind)
			show_shipyard()
		)
		jacket.custom_minimum_size=Vector2(37,48)
		jacket.add_theme_stylebox_override("normal",box(Color.TRANSPARENT,Color("#ffd282") if kind==identity.type else Color.TRANSPARENT,2,0,0))
		jacket.add_theme_stylebox_override("hover",box(Color(1,0.86,0.55,0.15),GOLD,2,0,0))
		stage.attach(jacket,Vector2(0.716+index*0.052,0.259))
		stage.inspect_on_hover(jacket,"%s\n%s" % [outfit.name,outfit.text],Vector2(0.60,0.39))
	var selected_outfit: Dictionary = Catalog.CAPTAINS[identity.type]
	label(content,"%s  ·  %s" % [selected_outfit.name,selected_outfit.text],15,TEAL,true)

func open_nameplate(is_vessel: bool, saved := false):
	var identity: Dictionary = profile.data.captain
	var heading := "Vessel Name" if is_vessel else "Captain Name"
	var body := dialog(heading,"Name saved." if saved else "",470,220,saved)
	var field := labeled_ship_text(body,heading,identity.vessel if is_vessel else identity.name)
	var save := func():
		profile.save_captain(identity.name if is_vessel else field.text,field.text if is_vessel else identity.vessel,identity.type)
		show_shipyard(true)
		open_nameplate(is_vessel,true)
	field.text_submitted.connect(func(_value): save.call())
	action(body,"Save Name",save,true)
	action(body,"Close",clear_overlay)
	focus_action.call_deferred(field)

func show_storehouse(body: VBoxContainer):
	var split = row(body,14)
	var reserve_panel := panel(split,DARK,12,10)
	wide(reserve_panel)
	var stored = column(reserve_panel,8)
	label(stored,"Owned spares",22,TEAL)
	var found := false
	for module in profile.data.inventory:
		if not module.mounted:
			found=true
			module_row(stored,module)
	if not found:
		label(stored,"Buy a module to add it here. Store fitted modules to swap them later.",15,MUTED,true)
	var vendor_panel := panel(split,DARK,12,10)
	wide(vendor_panel)
	var shop = column(vendor_panel,8)
	label(shop,"Buy modules",22,TEAL)
	for kind in Catalog.MODULES:
		var info: Dictionary = Catalog.MODULES[kind]
		var shelf := row(panel(shop,CARD,10,7),8)
		if kind=="tesla":
			illustrated_icon(shelf,Art.icon("tesla"),Vector2(49,48))
		var cell := column(shelf,2)
		wide(cell)
		action(cell,"%s  ·  %d pts" % [info.name,info.cost],func():
			if profile.buy_module(kind): show_shipyard()
		,false,profile.data.points<info.cost)
		label(cell,info.description,13,MUTED,true)

func crew_summary(post: int) -> String:
	var members: PackedStringArray = []
	for member in profile.crew_at(post):
		members.append(member.name)
	return "Unassigned" if members.is_empty() else ", ".join(members)

func module_row(parent: Node, module: Dictionary):
	var cell := column(panel(parent,CARD,11,7),5)
	label(cell,module_caption(module),17)
	label(cell,Catalog.MODULES[module.type].description,13,MUTED,true)
	var controls := row(cell,6)
	var cost: int = profile.module_upgrade_price(module)
	action(controls,"Upgrade • %d pts" % cost,func():
		if profile.upgrade_module(module): show_shipyard()
	,false,profile.data.points<cost)
	action(controls,"Fit on Vessel",open_module_zone.bind(module.zone))
	var spacer := Control.new()
	controls.add_child(spacer)
	wide(spacer)

func crew_row(body: VBoxContainer, member: Dictionary):
	var tile = column(panel(body,CARD,12,8),4)
	var head = row(tile,8)
	var badge: Dictionary = Catalog.CREW_RARITY[member.rarity]
	var profile_line = label(head,"%s  ·  %s %s  ·  Level %d" % [member.name,member.rarity,Catalog.CREW_SPECIALTIES[member.specialty],member.level],17,badge.color)
	wide(profile_line)
	var cost: int = profile.crew_upgrade_cost(member)
	action(head,"Upgrade  ·  %d pts" % cost,func():
		if profile.upgrade_crew(member):
			show_shipyard(true)
			open_roster(true)
	,false,profile.data.points<cost)
	action(head,"Dismiss",func():
		var confirm = dialog("Dismiss "+member.name+"?","This frees a berth and any assigned post.",485,246,true)
		action(confirm,"Dismiss",func():
			profile.fire_crew(member)
			show_shipyard(true)
			open_roster(true)
		,true)
		action(confirm,"Cancel",open_roster.bind(true))
	)
	var assignment = row(tile,9)
	label(assignment,"Post",14,MUTED)
	var stations = OptionButton.new()
	var post_ids: Array = [0,Profile.HULL_POST]
	stations.add_item("Reserve")
	stations.add_item("Hull")
	for module in profile.mounted():
		stations.add_item("%s  ·  Module %d" % [Catalog.MODULES[module.type].name,module.id])
		post_ids.append(module.id)
	for index in range(1,post_ids.size()):
		if post_ids[index]!=member.post and profile.crew_at(post_ids[index]).size()>=2:
			stations.set_item_disabled(index,true)
	stations.select(maxi(0,post_ids.find(member.post)))
	stations.item_selected.connect(func(index):
		if profile.set_crew_post(member,post_ids[index]):
			show_shipyard(true)
			open_roster(true)
	)
	assignment.add_child(stations)
	var station: String = profile.post_type(member.post)
	var matched: bool = not station.is_empty() and station==member.specialty
	label(assignment,"×%.2f base  ·  %.2f effective%s" % [
		profile.crew_efficiency(member),profile.crew_efficiency(member,station) if member.post!=0 else 0.0,
		"  ·  Specialty matched" if matched else ""],14,TEAL if matched else MUTED)

func labeled_ship_text(parent: Node, title: String, value: String) -> LineEdit:
	var group = column(parent,5)
	wide(group)
	label(group,title,14,MUTED)
	var field = LineEdit.new()
	field.text = value
	field.max_length = 32
	group.add_child(field)
	return field

func filter_box(parent: Node,items: Array,current: String,change: Callable):
	var option = OptionButton.new()
	for item in items:
		option.add_item(item)
	var index = items.find(current)
	option.select(maxi(0,index))
	option.item_selected.connect(func(i):change.call(items[i]))
	parent.add_child(option)

func show_archive():
	var content = base_page("archive","Compendium","Highest voyage level   %d" % profile.data.best_level)
	var top = row(content,9)
	action(top,"Cards",func(): archive_switch("Cards"),archive_tab=="Cards")
	action(top,"Enemies",func(): archive_switch("Enemies"),archive_tab=="Enemies")
	action(top,"Power-ups",func(): archive_switch("Power-ups"),archive_tab=="Power-ups")
	var search = LineEdit.new()
	search.placeholder_text = "Find an unlocked entry"
	search.text = archive_search
	search.text_changed.connect(func(value):
		archive_search = value
		render_archive()
	)
	top.add_child(search)
	wide(search)
	var filters = row(content,9)
	if archive_tab=="Cards":
		label(filters,"Card type",13,MUTED)
		filter_box(filters,["All","Object","Stat","Fusion"],archive_type,func(value):
			archive_type=value
			if value in ["Stat","Fusion"]: archive_tier=0
			shown_tier=0
			show_archive()
		)
		if archive_type not in ["Stat","Fusion"]:
			label(filters,"Tier reached",13,MUTED)
			filter_box(filters,["Any","I","II","III","IV"],"Any" if archive_tier==0 else ROMANS[archive_tier],func(value):
				archive_tier=maxi(0,ROMANS.find(value))
				shown_tier=0
				render_archive()
			)
		label(filters,"Sort",13,MUTED)
		filter_box(filters,["Name","Highest tier","Best voyage level"],archive_sort,func(value):
			archive_sort=value
			render_archive()
		)
	elif archive_tab=="Enemies":
		label(filters,"Class",13,MUTED)
		filter_box(filters,["All","Regular","Elite","Boss"],archive_class,func(value):
			archive_class=value
			render_archive()
		)
		label(filters,"Enemy type",13,MUTED)
		filter_box(filters,["All","Ship","Sea Creature","Hazard","Fort","Undead","Undead Vessel","Abomination","Eldritch"],archive_type,func(value):
			archive_type=value
			render_archive()
		)
	archive_count = label(filters,"",13,TEAL)
	var split = row(content,14)
	tall(split)
	var left = panel(split,DARK,10,10)
	left.custom_minimum_size.x = 350
	archive_list = scroller(left)
	var right = panel(split,CARD,20,17)
	wide(right)
	archive_detail = scroller(right)
	render_archive()

func archive_switch(tab: String):
	archive_tab = tab
	archive_search = ""
	archive_type = "All"
	archive_class = "All"
	archive_selection = ""
	shown_tier = 0
	show_archive()

func archive_entries() -> Array:
	var entries: Array = []
	var query = archive_search.to_lower().strip_edges()
	if archive_tab=="Cards":
		for id in profile.data.card_log:
			if not Catalog.CARD_NAMES.has(id):
				continue
			var record: Dictionary = profile.data.card_log[id]
			var kind = "Object" if id in Catalog.OBJECTS else ("Stat" if id in Catalog.STATS else "Fusion")
			var title: String = Catalog.CARD_NAMES.get(id,id)
			if (archive_type=="All" or archive_type==kind) and (archive_tier==0 or record.rank>=archive_tier) and (query.is_empty() or title.to_lower().contains(query)):
				entries.append({"id":id,"name":title,"type":kind,"rank":record.rank,"level":record.level})
		entries.sort_custom(func(a,b):
			if archive_sort=="Highest tier" and a.rank!=b.rank: return a.rank>b.rank
			if archive_sort=="Best voyage level" and a.level!=b.level: return a.level>b.level
			return a.name.naturalnocasecmp_to(b.name)<0
		)
	elif archive_tab=="Power-ups":
		for id in profile.data.powerup_log:
			if not Power.INFO.has(id): continue
			var title: String = Power.INFO[id][0]
			if query.is_empty() or title.to_lower().contains(query):
				entries.append({"id":id,"name":title})
		entries.sort_custom(func(a,b):return a.name.naturalnocasecmp_to(b.name)<0)
	else:
		for id in profile.data.seen:
			var elite: bool = String(id).ends_with("_elite")
			var key: String = id.trim_suffix("_elite") if elite else id
			var info: Dictionary = Catalog.ENEMIES.get(key,{})
			if info.is_empty(): continue
			var class_name_text = "Boss" if key in Catalog.BOSS_IDS else ("Elite" if elite else "Regular")
			var title: String = ("Elite " if elite else "")+info.name
			if (archive_type=="All" or archive_type==info.type) and (archive_class=="All" or archive_class==class_name_text) and (query.is_empty() or title.to_lower().contains(query)):
				entries.append({"id":id,"key":key,"name":title,"type":info.type,"class":class_name_text,"elite":elite})
		entries.sort_custom(func(a,b):return a.name.naturalnocasecmp_to(b.name)<0)
	return entries

func render_archive():
	if not is_instance_valid(archive_list) or not is_instance_valid(archive_detail):
		return
	clear_children(archive_list)
	var entries = archive_entries()
	archive_count.text = "%d unlocked" % entries.size()
	var chosen: Dictionary = {}
	for entry in entries:
		if entry.id==archive_selection:
			chosen=entry
			break
	if chosen.is_empty() and not entries.is_empty():
		chosen=entries[0]
		archive_selection=chosen.id
		shown_tier=0
	for entry in entries:
		var caption: String = entry.name
		if archive_tab=="Cards" and entry.rank>0:
			caption += "   ·   "+ROMANS[entry.rank]
		var button = action(archive_list,caption,func():
			archive_selection=entry.id
			shown_tier=0
			render_archive()
		,archive_selection==entry.id)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if archive_tab=="Cards":
			button.icon = Art.icon(entry.id)
			button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			button.add_theme_constant_override("icon_max_width",32)
	show_entry(chosen)

func show_entry(entry: Dictionary):
	clear_children(archive_detail)
	if entry.is_empty():
		label(archive_detail,"No unlocked entries match these filters.",19,MUTED,true)
		label(archive_detail,"Discover enemies and draft cards during a voyage to add them to your log.",15,MUTED,true)
		return
	if archive_tab=="Cards":
		var hero = row(archive_detail,16)
		illustrated_icon(panel(hero,DARK,8,8),Art.icon(entry.id),Vector2(136,120))
		var summary = column(hero,5)
		wide(summary)
		label(summary,entry.type.to_upper()+" CARD",13,TEAL)
		label(summary,entry.name,32,CREAM,true)
		label(summary,Catalog.CARD_TEXT[entry.id],17,MUTED,true)
		if entry.rank>0:
			var current = mini(entry.rank,shown_tier if shown_tier>0 else (archive_tier if archive_tier>0 else entry.rank))
			var tiers = row(archive_detail,5)
			for i in range(1,5):
				action(tiers,"Tier "+ROMANS[i],func():
					shown_tier=i
					show_entry(entry)
				,current==i,i>entry.rank)
			label(archive_detail,Catalog.tier_stats(entry.id,current),18,GOLD,true)
			label(archive_detail,"Highest tier reached   "+ROMANS[entry.rank],14,TEAL)
		if Catalog.RECIPES.has(entry.id):
			var names: PackedStringArray = []
			for id in Catalog.RECIPES[entry.id]:
				names.append(Catalog.CARD_NAMES[id])
			label(archive_detail,"Recipe   "+" + ".join(names),16,GOLD,true)
		label(archive_detail,"Best voyage with this card   Level %d" % entry.level,15,MUTED,true)
	elif archive_tab=="Power-ups":
		var info: Array = Power.INFO[entry.id]
		label(archive_detail,"TREASURE CHEST  •  POWER-UP",14,GOLD)
		label(archive_detail,info[0],32,CREAM,true)
		label(archive_detail,info[1],19,MUTED,true)
	else:
		var info: Dictionary = Catalog.ENEMIES[entry.key]
		var hero = row(archive_detail,16)
		if entry.class=="Boss":
			illustrated_icon(panel(hero,DARK,5,5),BossArt.texture(entry.key),Vector2(116,110))
		else:
			illustrated_icon(panel(hero,DARK,5,5),EnemyArt.portrait(entry.key,entry.elite),Vector2(116,110))
		var summary = column(hero,5)
		wide(summary)
		label(summary,entry.class.to_upper()+"  /  "+entry.type.to_upper(),13,TEAL)
		label(summary,entry.name,32,CREAM,true)
		if entry.class=="Boss":
			label(summary,"WANTED  •  "+Catalog.BOSS_POSTERS[entry.key],17,GOLD,true)
		else:
			label(summary,info.text,17,MUTED,true)
		var health = int(info.hp)*(2 if entry.elite else 1)
		var damage = int(info.damage)*(3 if entry.elite else 1)
		var stats = column(panel(archive_detail,DARK,12,10),5)
		label(stats,"%s   %d" % ["Hull per gun" if info.attack=="fort" else "Base health",health],16,GOLD)
		label(stats,"%s   %d" % ["Base damage/s" if info.attack=="grab" else "Base hit damage",damage],16,GOLD)
		label(stats,"Speed   %.1f m/s  ·  Warning  %.2f s" % [float(info.speed)/Catalog.METRE,info.wind],15,MUTED)
		if info.attack in ["gun","fort"]:
			label(stats,"Can only fire within your base attack range.",14,MUTED,true)
		if info.attack=="fort":
			label(stats,"Guns   %d  ·  Clear reward   1 regular kill + power-up" % info.guns,15,TEAL,true)
		if entry.elite:
			label(stats,"2× health · 3× damage · 10 Shipyard Points",15,TEAL,true)
		elif entry.class=="Boss":
			label(stats,"Voyage: "+("1:30" if entry.key=="clack" else ("6:00" if entry.key=="baron" else "3:00 or 4:30")),15,GOLD)
			label(stats,"100 XP  ·  100 points  ·  ×1.25 payout  ·  50% Fusion chance with a Tier IV Object",15,TEAL,true)
		else:
			label(stats,"1 Shipyard Point  ·  XP follows the wave clock",14,TEAL,true)
