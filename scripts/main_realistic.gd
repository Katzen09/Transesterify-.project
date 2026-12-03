extends Node3D
# Transesterify! REALISTIC 2-stage process with heat control, 3× washing, pH meter, vacuum dry.
# Steps: Filter → Titrate → Stage1 → Settle1 → Stage2 → Settle2 → Wash×3 (pH7) → Vacuum dry

const Items := preload("res://scripts/items.gd")
const Lab := preload("res://scripts/lab_realistic.gd")
const PlayerScript := preload("res://scripts/player.gd")
const SAVE_PATH := "user://transesterify.cfg"

const STEP_NAMES := [
	"Filter oil", "Test FFA", "Stage 1 mix", "Stage 1 react", "Settle & drain glycerin",
	"Stage 2 mix", "Stage 2 react", "Settle again", "Wash biodiesel (3×)", "Vacuum dry"
]
const STEP_STATION := [
	"filter", "titration", "mixer1", "reactor1", "settling1",
	"mixer2", "reactor2", "settling2", "wash", "dryer"
]
const REQS := {
	"filter": ["gloves"], "titration": ["goggles", "gloves"],
	"mixer1": ["goggles", "gloves", "mask", "apron"], "reactor1": ["goggles", "mask"],
	"settling1": [], "mixer2": ["goggles", "gloves", "mask"], "reactor2": ["goggles", "mask"],
	"settling2": [], "wash": ["gloves", "shoes", "goggles"], "dryer": ["goggles", "gloves"],
}
const HAZARD := {
	"filter": 1, "titration": 1, "mixer1": 2, "reactor1": 2, "settling1": 0,
	"mixer2": 2, "reactor2": 2, "settling2": 0, "wash": 2, "dryer": 1,
}

var st := {}
var player
var started := false
var tutorial_done := false

# Batch state
var step := 0
var quality := 100
var max_stage := 0
var minor_count := 0
var serious_count := 0
var ruined := false
var needs_rinse := false
var batches_done := 0
var busy := false

# Process tracking
var ffa := 1.0
var mix1_meth := false
var mix1_cat := false
var r1_oil := false
var r1_meth := false
var mix2_meth := false
var mix2_cat := false
var r2_oil := false
var r2_meth := false
var wash_count := 0
var ph_level := 11.0
var heat_level := 0.0  # 0..1 for heater control
var dry_progress := 0.0

# Timers & effects
var caption_time := 0.0
var result_time := 0.0
var blur_time := 0.0
var alarm_time := 0.0

var stream_pivot: Node3D
var stream_mesh: MeshInstance3D
var stream_mat: StandardMaterial3D
var marker: MeshInstance3D

# Glow hints for next station
var glow_orbs: Array = []
var glow_time := 0.0

# Selling system
var batches_on_shelf := 0
var money_earned := 0
var shelf_jars: Array = []
var sell_label: Label3D
var money_label: Label

# UI labels
var prompt_label: Label
var warn_label: Label
var caption_label: Label
var target_label: Label
var ppe_label: Label
var steps_label: Label
var hold_label: Label
var result_label: Label
var status_label: Label  # Shows pH, wash count, temp
var fx_rect: ColorRect
var goggle_frame: Panel
var mask_panel: Panel
var title_root: Control


func _ready() -> void:
	randomize()
	_load_save()
	_setup_environment()
	st = Lab.build_realistic(self)
	player = PlayerScript.new()
	add_child(player)
	player.position = Vector3(0, 0.1, 4.5)
	player.frozen = true
	_build_ui()
	_build_fx()
	_build_glow_hints()
	_build_sell_shelf()
	_ensure_start_items()
	# Decorations
	_spawn("duck", Vector3(2.0, 0.3, 2.5))
	_spawn("stool", Vector3(-3.5, 0.35, 1.0))
	_spawn("stool", Vector3(4.5, 0.35, 2.0))
	_spawn("cardbox", Vector3(-4.0, 0.2, 3.5))
	_spawn("cardbox", Vector3(5.5, 0.2, -0.5))


func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.12, 0.14, 0.13)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.94, 0.85)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -25, 0)
	sun.light_energy = 0.4
	add_child(sun)


func _build_fx() -> void:
	stream_pivot = Node3D.new()
	add_child(stream_pivot)
	stream_mesh = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.012
	cm.bottom_radius = 0.012
	cm.height = 1.0
	cm.radial_segments = 6
	stream_mesh.mesh = cm
	stream_mesh.rotation_degrees.x = 90
	stream_mat = Items.mat(Color(0.9, 0.7, 0.2), 0.9)
	stream_mesh.material_override = stream_mat
	stream_pivot.add_child(stream_mesh)
	stream_pivot.visible = false

	marker = MeshInstance3D.new()
	var mm := CylinderMesh.new()
	mm.top_radius = 0.0
	mm.bottom_radius = 0.14
	mm.height = 0.3
	mm.radial_segments = 4
	marker.mesh = mm
	marker.rotation_degrees.x = 180
	marker.material_override = Items.mat(Color(1.0, 0.85, 0.2), 1.0, 1.5)
	marker.visible = false
	add_child(marker)


func _build_glow_hints() -> void:
	# One floating orb per station — glows softly to hint the next step
	var station_ids := ["filter", "titration", "mixer1", "mixer2",
		"reactor1", "reactor2", "settling1", "settling2", "wash", "dryer"]
	for sid in station_ids:
		if not sid in st:
			continue
		var sdata = st[sid]
		var body_pos := Vector3.ZERO
		if "body" in sdata and is_instance_valid(sdata["body"]):
			body_pos = sdata["body"].global_position + Vector3(0, 2.6, 0)
		else:
			continue
		var orb := OmniLight3D.new()
		orb.position = body_pos
		orb.omni_range = 2.0
		orb.light_energy = 0.0  # starts hidden
		orb.set_meta("station_id", sid)
		# Color: green for current, dim white for future
		orb.light_color = Color(0.4, 1.0, 0.5)
		add_child(orb)
		# Small floating sphere mesh as visual cue
		var sphere := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.07
		sm.height = 0.14
		sphere.mesh = sm
		sphere.position = body_pos + Vector3(0, 0.1, 0)
		sphere.material_override = Items.mat(Color(0.4, 1.0, 0.5), 0.0)  # starts invisible
		sphere.set_meta("station_id", sid)
		add_child(sphere)
		glow_orbs.append({"light": orb, "sphere": sphere, "sid": sid})


func _update_glow_hints() -> void:
	var current_station: String = STEP_STATION[step] if step < STEP_STATION.size() else ""
	for orb_data in glow_orbs:
		var sid: String = orb_data["sid"]
		var light: OmniLight3D = orb_data["light"]
		var sphere: MeshInstance3D = orb_data["sphere"]
		var idx := STEP_STATION.find(sid)
		var dist := idx - step
		var target_energy := 0.0
		var target_alpha := 0.0
		var glow_col := Color(0.4, 1.0, 0.5)
		if dist == 0:
			# Current station: bright green pulse
			target_energy = 0.8 + sin(glow_time * 3.0) * 0.3
			target_alpha = 0.75 + sin(glow_time * 3.0) * 0.2
			glow_col = Color(0.3, 1.0, 0.4)
		elif dist == 1:
			# Next station: dim hint
			target_energy = 0.15
			target_alpha = 0.25
			glow_col = Color(0.9, 0.9, 0.3)
		elif dist == 2:
			# Two away: very faint
			target_energy = 0.06
			target_alpha = 0.10
			glow_col = Color(0.6, 0.6, 0.8)
		light.light_color = glow_col
		light.light_energy = lerpf(light.light_energy, target_energy, 0.1)
		var mat := sphere.material_override as StandardMaterial3D
		mat.albedo_color = Color(glow_col.r, glow_col.g, glow_col.b, lerpf(mat.albedo_color.a, target_alpha, 0.1))
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.emission_enabled = true
		mat.emission = glow_col
		mat.emission_energy_multiplier = target_energy


func _build_sell_shelf() -> void:
	# A single-line display shelf near the exit — place finished jars here to sell
	var shelf_pos := Vector3(4.0, 0.0, 7.5)
	var shelf_body := StaticBody3D.new()
	shelf_body.position = shelf_pos
	shelf_body.set_meta("station", "sell")
	add_child(shelf_body)
	# Counter top
	Items.box(shelf_body, Vector3(4.5, 0.08, 0.5), Vector3(0, 1.08, 0), Color(0.22, 0.32, 0.38))
	Items.box(shelf_body, Vector3(4.5, 0.025, 0.52), Vector3(0, 1.1, 0), Color(0.72, 0.62, 0.42))
	# Legs
	for lx in [-2.1, 2.1]:
		Items.box(shelf_body, Vector3(0.08, 1.08, 0.08), Vector3(lx, 0.54, 0), Color(0.18, 0.28, 0.34))
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(4.5, 0.12, 0.5)
	cs.shape = bs
	cs.position = Vector3(0, 1.08, 0)
	shelf_body.add_child(cs)
	# Sign above shelf
	var lbl := Label3D.new()
	lbl.text = "BIODIESEL SALES\n$0 earned — 0 sold"
	lbl.font_size = 48
	lbl.pixel_size = 0.004
	lbl.position = shelf_pos + Vector3(0, 1.8, 0.1)
	lbl.modulate = Color(0.3, 1.0, 0.5)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(lbl)
	sell_label = lbl
	# Interaction sign on shelf
	var hint := Label3D.new()
	hint.text = "Place jar here to sell  [E]"
	hint.font_size = 32
	hint.pixel_size = 0.0025
	hint.position = shelf_pos + Vector3(0, 1.3, 0.3)
	hint.modulate = Color(1.0, 0.9, 0.5)
	hint.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(hint)


func _update_stream(start: Vector3, end: Vector3) -> void:
	var d := start.distance_to(end)
	if d < 0.05:
		return
	var dir := (end - start).normalized()
	var up := Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
	stream_pivot.global_position = start
	stream_pivot.look_at(end, up)
	stream_mesh.position = Vector3(0, 0, -d / 2.0)
	stream_mesh.scale = Vector3(1, d, 1)


func _label(size: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _anchor(c: Control, l: float, t: float, r: float, b: float) -> void:
	c.anchor_left = l
	c.anchor_top = t
	c.anchor_right = r
	c.anchor_bottom = b
	c.offset_left = 0
	c.offset_top = 0
	c.offset_right = 0
	c.offset_bottom = 0


func _frame_panel(border: int, radius: int, c: Color) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = c
	sb.set_border_width_all(border)
	sb.set_corner_radius_all(radius)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _build_ui() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)

	fx_rect = ColorRect.new()
	_anchor(fx_rect, 0, 0, 1, 1)
	fx_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx_rect.color = Color(1, 1, 1, 0)
	ui.add_child(fx_rect)

	goggle_frame = _frame_panel(48, 180, Color(0, 0, 0, 0.4))
	_anchor(goggle_frame, 0, 0, 1, 1)
	ui.add_child(goggle_frame)

	mask_panel = Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.3, 0.32, 0.35, 0.7)
	sb.corner_radius_top_left = 120
	sb.corner_radius_top_right = 120
	mask_panel.add_theme_stylebox_override("panel", sb)
	mask_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(mask_panel, 0.3, 0.9, 0.7, 1.0)
	ui.add_child(mask_panel)

	var dot := ColorRect.new()
	dot.color = Color(1, 1, 1, 0.8)
	dot.anchor_left = 0.5
	dot.anchor_right = 0.5
	dot.anchor_top = 0.5
	dot.anchor_bottom = 0.5
	dot.offset_left = -3
	dot.offset_right = 3
	dot.offset_top = -3
	dot.offset_bottom = 3
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(dot)

	target_label = _label(20)
	_anchor(target_label, 0.3, 0.5, 0.7, 0.56)
	target_label.offset_top = 22
	target_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.add_child(target_label)

	prompt_label = _label(21, Color(1, 0.95, 0.72))
	prompt_label.position = Vector2(20, 10)
	prompt_label.size = Vector2(900, 65)
	prompt_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	ui.add_child(prompt_label)

	warn_label = _label(26, Color(1, 0.5, 0.2))
	_anchor(warn_label, 0.2, 0.3, 0.8, 0.38)
	warn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.add_child(warn_label)

	steps_label = _label(16)
	steps_label.position = Vector2(20, 100)
	ui.add_child(steps_label)

	ppe_label = _label(16)
	ppe_label.anchor_left = 1.0
	ppe_label.anchor_right = 1.0
	ppe_label.offset_left = -210
	ppe_label.offset_top = 10
	ui.add_child(ppe_label)

	status_label = _label(17, Color(0.85, 1.0, 0.95))
	status_label.anchor_left = 1.0
	status_label.anchor_right = 1.0
	status_label.offset_left = -240
	status_label.offset_top = 180
	ui.add_child(status_label)

	hold_label = _label(18, Color(0.8, 1, 0.8))
	_anchor(hold_label, 0.6, 0.93, 1.0, 1.0)
	hold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ui.add_child(hold_label)

	caption_label = _label(23, Color(1, 0.88, 0.88))
	_anchor(caption_label, 0.15, 0.72, 0.85, 0.9)
	caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	ui.add_child(caption_label)

	var help := _label(14, Color(0.9, 0.9, 0.9))
	help.text = "WASD move | Mouse look | E interact | G drop | F throw | Q gear | 1-5 item | +/- heat | Esc menu"
	help.position = Vector2(20, 695)
	ui.add_child(help)

	result_label = _label(38, Color(1, 0.95, 0.65))
	_anchor(result_label, 0.2, 0.2, 0.8, 0.5)
	result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.add_child(result_label)

	title_root = Control.new()
	_anchor(title_root, 0, 0, 1, 1)
	ui.add_child(title_root)
	var bg := ColorRect.new()
	_anchor(bg, 0, 0, 1, 1)
	bg.color = Color(0.12, 0.10, 0.08, 0.90)
	title_root.add_child(bg)
	var box := VBoxContainer.new()
	_anchor(box, 0, 0, 1, 1)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	title_root.add_child(box)
	var t := _label(68, Color(1, 0.82, 0.3))
	t.text = "Transesterify!\nRealistic 2-Stage Process"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	var btn := Button.new()
	btn.text = "Start Production"
	btn.add_theme_font_size_override("font_size", 34)
	btn.custom_minimum_size = Vector2(380, 75)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.pressed.connect(_start_game)
	box.add_child(btn)


func _start_game() -> void:
	started = true
	title_root.visible = false
	player.frozen = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _say(text: String, secs := 4.0) -> void:
	caption_label.text = text
	caption_time = secs


func _flash(text: String, secs := 2.5) -> void:
	result_label.text = text
	result_time = secs


func _held_kind() -> String:
	if player.held != null and is_instance_valid(player.held):
		return str(player.held.get_meta("kind"))
	return ""


func _spawn(kind: String, pos: Vector3, col := Color(1.0, 0.78, 0.1)) -> void:
	var rb := Items.make(kind, col)
	add_child(rb)
	rb.position = pos


func _replace_held(kind: String, col := Color(1.0, 0.78, 0.1)) -> void:
	var old = player.held
	player.held = null
	if is_instance_valid(old):
		old.queue_free()
	var rb := Items.make(kind, col)
	add_child(rb)
	player.pick_up(rb)


func _ensure_start_items() -> void:
	var have := {}
	for n in get_tree().get_nodes_in_group("items"):
		have[str(n.get_meta("kind"))] = true
	var sp: Dictionary = st["spawns"]
	if not have.has("oil_dirty"):
		_spawn("oil_dirty", sp["oil"])
	if not have.has("methanol"):
		_spawn("methanol", sp["methanol"])
		_spawn("methanol", sp["methanol2"])  # need 2 bottles for 2 stages
	if not have.has("catalyst"):
		_spawn("catalyst", sp["catalyst"])
		_spawn("catalyst", sp["catalyst2"])


func _clear_intermediates() -> void:
	for n in get_tree().get_nodes_in_group("items"):
		var k := str(n.get_meta("kind"))
		if k in ["oil_clean", "methoxide", "biodiesel_crude", "biodiesel_washed", "jug_empty", "flask_empty", "bottle_empty", "catalyst_empty"]:
			if n == player.held:
				player.held = null
			n.queue_free()


func _reset_batch() -> void:
	step = 0
	quality = 100
	max_stage = 0
	minor_count = 0
	serious_count = 0
	ruined = false
	mix1_meth = false
	mix1_cat = false
	r1_oil = false
	r1_meth = false
	mix2_meth = false
	mix2_cat = false
	r2_oil = false
	r2_meth = false
	wash_count = 0
	ph_level = 11.0
	heat_level = 0.0
	dry_progress = 0.0
	_ensure_start_items()
	_update_liquids()


func _update_liquids() -> void:
	# Show liquids in station vessels based on current step
	# Mixer liquids (always visible when at mixer step)
	if "liquid" in st["mixer1"] and st["mixer1"]["liquid"] != null:
		if step >= 2 and step <= 3:
			Items.set_liquid(st["mixer1"]["liquid"], 0.0, 0.6, Color(0.9, 0.7, 0.2))
		else:
			Items.set_liquid(st["mixer1"]["liquid"], 0.0, 0.0)
	
	if "liquid" in st["mixer2"] and st["mixer2"]["liquid"] != null:
		if step >= 5 and step <= 6:
			Items.set_liquid(st["mixer2"]["liquid"], 0.0, 0.6, Color(0.9, 0.7, 0.2))
		else:
			Items.set_liquid(st["mixer2"]["liquid"], 0.0, 0.0)
	
	# Reactor liquids
	if "liquid" in st["reactor1"] and st["reactor1"]["liquid"] != null:
		if step >= 3 and step <= 4:
			Items.set_liquid(st["reactor1"]["liquid"], 0.0, 0.7, Color(0.90, 0.62, 0.12))
		else:
			Items.set_liquid(st["reactor1"]["liquid"], 0.0, 0.0)
	
	if "liquid" in st["reactor2"] and st["reactor2"]["liquid"] != null:
		if step >= 6 and step <= 7:
			Items.set_liquid(st["reactor2"]["liquid"], 0.0, 0.7, Color(0.90, 0.62, 0.12))
		else:
			Items.set_liquid(st["reactor2"]["liquid"], 0.0, 0.0)
	
	# Settling tanks (biodiesel on top, glycerin on bottom)
	if "liquid" in st["settling1"] and st["settling1"]["liquid"] != null:
		if step >= 4 and step <= 5:
			Items.set_liquid(st["settling1"]["liquid"], 0.0, 0.65, Color(0.90, 0.62, 0.12))
		else:
			Items.set_liquid(st["settling1"]["liquid"], 0.0, 0.0)
	
	if "liquid2" in st["settling1"] and st["settling1"]["liquid2"] != null:
		if step >= 4 and step <= 5:
			Items.set_liquid(st["settling1"]["liquid2"], 0.0, 0.25, Color(0.24, 0.12, 0.05))
		else:
			Items.set_liquid(st["settling1"]["liquid2"], 0.0, 0.0)
	
	if "liquid" in st["settling2"] and st["settling2"]["liquid"] != null:
		if step >= 7 and step <= 8:
			Items.set_liquid(st["settling2"]["liquid"], 0.0, 0.60, Color(0.90, 0.62, 0.12))
		else:
			Items.set_liquid(st["settling2"]["liquid"], 0.0, 0.0)
	
	if "liquid2" in st["settling2"] and st["settling2"]["liquid2"] != null:
		if step >= 7 and step <= 8:
			Items.set_liquid(st["settling2"]["liquid2"], 0.0, 0.20, Color(0.24, 0.12, 0.05))
		else:
			Items.set_liquid(st["settling2"]["liquid2"], 0.0, 0.0)
	
	# Wash basin
	if "liquid" in st["wash"] and st["wash"]["liquid"] != null:
		if step == 8:
			Items.set_liquid(st["wash"]["liquid"], 0.0, 0.3, Color(0.52, 0.76, 0.96))
		else:
			Items.set_liquid(st["wash"]["liquid"], 0.0, 0.0)
	
	# Filter and titration liquids
	if "liquid" in st["filter"] and st["filter"]["liquid"] != null:
		if step == 0:
			Items.set_liquid(st["filter"]["liquid"], 0.0, 0.8, Color(0.95, 0.70, 0.15))
		else:
			Items.set_liquid(st["filter"]["liquid"], 0.0, 0.0)
	
	if "liquid" in st["titration"] and st["titration"]["liquid"] != null:
		if step == 1:
			Items.set_liquid(st["titration"]["liquid"], 0.0, 0.5, Color(0.95, 0.70, 0.15))
		else:
			Items.set_liquid(st["titration"]["liquid"], 0.0, 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if not started:
		return
	if event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_interact()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.keycode
		if k == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			return
		if player.frozen:
			return
		if k == KEY_E:
			_interact()
		elif k == KEY_G and not busy:
			player.drop(0.8)
		elif k == KEY_F and not busy:
			player.drop(6.0)
		elif k == KEY_EQUAL or k == KEY_PLUS:
			_adjust_heat(0.2)
		elif k == KEY_MINUS:
			_adjust_heat(-0.2)
		elif k == KEY_Q:
			var all_on := true
			for item in player.ppe:
				if not player.ppe[item]:
					all_on = false
			if all_on:
				player.strip_all()
			elif _looking_at_locker():
				player.equip_all()
			else:
				_say("Gear up at K3 locker.", 2.5)
		elif k >= KEY_1 and k <= KEY_5:
			var item: String = player.PPE_ITEMS[k - KEY_1]
			if player.ppe[item] or _looking_at_locker():
				player.toggle(item)
			else:
				_say("Gear up at K3 locker.", 2.5)


func _adjust_heat(delta: float) -> void:
	if step == 9 and busy:  # dryer active
		heat_level = clampf(heat_level + delta, 0.0, 1.0)
		_say("Heat: %d%%" % int(heat_level * 100), 1.5)


func _looking_at_locker() -> bool:
	var t = player.target()
	return t != null and t.has_meta("station") and t.get_meta("station") == "locker"


func _interact() -> void:
	if busy or player.frozen:
		return
	var t = player.target()
	if t == null:
		return
	if t.has_meta("item"):
		if player.held == null:
			player.pick_up(t)
		else:
			_say("Hand full. Press G.", 2.0)
		return
	if t.has_meta("station"):
		_use_station(str(t.get_meta("station")))


func _use_station(id: String) -> void:
	if id == "sell":
		_sell_jar()
		return
	if id == "locker":
		player.equip_all()
		_say("Geared up!", 2.0)
		return
	if id == "eyewash":
		_rinse()
		return
	if needs_rinse:
		_say("Rinse at eyewash first!", 3.0)
		return
	var idx := STEP_STATION.find(id)
	if idx == -1 or idx != step:
		_say("Not the current step.", 2.0)
		return
	var kind := _held_kind()
	var missing: Array = player.missing(REQS[id])
	if missing.size() > 0:
		_mishap(id, missing)
		return
	_run_step(id, kind)


func _rinse() -> void:
	if needs_rinse or blur_time > 0.0 or player.hands_burnt:
		needs_rinse = false
		player.hands_burnt = false
		player.refresh()
		blur_time = 0.0
		_say("Rinsed!", 2.5)
	else:
		_say("No rinse needed.", 2.0)


# Placeholder step logic — full implementation below
func _run_step(id: String, kind: String) -> void:
	busy = true
	match step:
		0: await _step_filter(kind)
		1: await _step_titrate(kind)
		2: await _step_mix1(kind)
		3: await _step_react1(kind)
		4: await _step_settle1()
		5: await _step_mix2(kind)
		6: await _step_react2(kind)
		7: await _step_settle2()
		8: await _step_wash(kind)
		9: await _step_dry()
	busy = false


func _step_filter(kind: String) -> void:
	if kind != "oil_dirty":
		_say("Need used oil bucket.", 2.5)
		return
	await _pour_into("filter", Color(0.3, 0.2, 0.08), 2.5)
	_replace_held("bucket_empty")
	_spawn("oil_clean", st["filter"]["out"])
	_say("Filtered! Particles removed.", 3.5)
	step = 1
	_update_liquids()


func _step_titrate(kind: String) -> void:
	if kind != "oil_clean":
		_say("Need filtered oil jug.", 2.5)
		return
	ffa = randf_range(0.4, 2.8)
	await _pour_into("titration", Color(0.95, 0.70, 0.15), 1.5)
	st["titration"]["screen"].text = "FFA %.1f%%" % ffa
	_say("FFA %.1f%%. Catalyst: %.1fg/L." % [ffa, 3.5 + ffa], 4.5)
	step = 2
	_update_liquids()


func _step_mix1(kind: String) -> void:
	if kind == "methanol" and not mix1_meth:
		await _pour_into("mixer1", Color(0.82, 0.92, 1.0), 1.8)
		_replace_held("bottle_empty")
		mix1_meth = true
		if mix1_cat:
			await _finish_mix1()
	elif kind == "catalyst" and not mix1_cat:
		await _pour_into("mixer1", Color(0.97, 0.97, 0.97), 1.8)
		_replace_held("catalyst_empty")
		mix1_cat = true
		if mix1_meth:
			await _finish_mix1()
	else:
		_say("Need methanol and catalyst.", 2.5)


func _finish_mix1() -> void:
	_say("Stirring methoxide...", 2.5)
	await _wait(2.5)
	_spawn("methoxide", st["mixer1"]["out"])
	_say("Methoxide ready for stage 1.", 3.5)
	step = 3
	_update_liquids()


func _step_react1(kind: String) -> void:
	if kind == "oil_clean" and not r1_oil:
		await _pour_into("reactor1", Color(0.95, 0.70, 0.15), 2.2)
		_replace_held("jug_empty")
		r1_oil = true
	elif kind == "methoxide" and not r1_meth:
		await _pour_into("reactor1", Color(0.95, 0.68, 0.80), 1.8)
		_replace_held("flask_empty")
		r1_meth = true
		if r1_oil:
			await _do_react1()
	elif kind == "" and r1_oil and r1_meth:
		await _do_react1()
	else:
		_say("Need oil + methoxide, then lever.", 3.0)


func _do_react1() -> void:
	_flash("STAGE 1 REACT!", 2.5)
	await _heat_react("reactor1", 3.5)
	_say("Stage 1 done! Crude biodiesel + glycerin.", 4.5)
	step = 4
	_update_liquids()


func _step_settle1() -> void:
	_say("Settling... glycerin sinking.", 5.0)
	await _wait(5.0)
	_spawn("biodiesel_crude", st["settling1"]["out"])
	_say("Glycerin drained. Crude biodiesel ready for stage 2.", 4.5)
	step = 5
	_update_liquids()


func _step_mix2(kind: String) -> void:
	if kind == "methanol" and not mix2_meth:
		await _pour_into("mixer2", Color(0.82, 0.92, 1.0), 1.8)
		_replace_held("bottle_empty")
		mix2_meth = true
		if mix2_cat:
			await _finish_mix2()
	elif kind == "catalyst" and not mix2_cat:
		await _pour_into("mixer2", Color(0.97, 0.97, 0.97), 1.8)
		_replace_held("catalyst_empty")
		mix2_cat = true
		if mix2_meth:
			await _finish_mix2()
	else:
		_say("Need fresh methanol + catalyst.", 2.5)


func _finish_mix2() -> void:
	_say("Stirring fresh methoxide...", 2.5)
	await _wait(2.5)
	_spawn("methoxide", st["mixer2"]["out"])
	_say("Methoxide ready for stage 2.", 3.5)
	step = 6
	_update_liquids()


func _step_react2(kind: String) -> void:
	if kind == "biodiesel_crude" and not r2_oil:
		await _pour_into("reactor2", Color(0.75, 0.52, 0.18), 2.2)
		_replace_held("jug_empty")
		r2_oil = true
	elif kind == "methoxide" and not r2_meth:
		await _pour_into("reactor2", Color(0.95, 0.68, 0.80), 1.8)
		_replace_held("flask_empty")
		r2_meth = true
		if r2_oil:
			await _do_react2()
	elif kind == "" and r2_oil and r2_meth:
		await _do_react2()
	else:
		_say("Need crude + methoxide, then lever.", 3.0)


func _do_react2() -> void:
	_flash("STAGE 2 REACT!", 2.5)
	await _heat_react("reactor2", 3.5)
	_say("Stage 2 done! Purer biodiesel.", 4.5)
	step = 7
	_update_liquids()


func _step_settle2() -> void:
	_say("Settling again...", 5.0)
	await _wait(5.0)
	_spawn("biodiesel_crude", st["settling2"]["out"])  # still called crude until washed
	_say("Drained. Ready to wash 3 times.", 4.0)
	step = 8
	_update_liquids()


func _step_wash(kind: String) -> void:
	if kind != "biodiesel_crude":
		_say("Need biodiesel from settling.", 2.5)
		return
	if wash_count < 3:
		await _do_wash()
		wash_count += 1
		ph_level = lerpf(11.0, 7.0, float(wash_count) / 3.0)
		_say("Wash %d/3 done. pH %.1f." % [wash_count, ph_level], 3.5)
		if wash_count >= 3 and ph_level <= 7.5:
			_say("pH neutral! Ready to dry.", 3.5)
			step = 9
			_update_liquids()
	else:
		_say("Already washed 3 times.", 2.0)


func _do_wash() -> void:
	_say("Washing with water (30%% volume)...", 3.0)
	await _wait(3.0)


func _step_dry() -> void:
	if player.held != null:
		_say("Put container down to operate dryer.", 2.5)
		return
	_say("Vacuum drying. Adjust heat with +/- keys.", 4.0)
	dry_progress = 0.0
	heat_level = 0.3
	var t := 0.0
	while dry_progress < 1.0:
		await get_tree().process_frame
		t += get_process_delta_time()
		var speed := 0.05 + heat_level * 0.15  # faster with more heat
		dry_progress += speed * get_process_delta_time()
		dry_progress = minf(dry_progress, 1.0)
	_say("Drying complete!", 3.0)
	await _wait(1.0)
	_finish_batch()


func _finish_batch() -> void:
	var rating := "Golden" if quality >= 85 else ("Okay" if quality >= 50 else "Murky")
	var k3 := "Perfect" if max_stage == 0 else ("Minor issues" if max_stage < 3 else "Unsafe")
	batches_done += 1
	result_label.text = "Batch %d done!\nBiodiesel: %s\nK3: %s" % [batches_done, rating, k3]
	result_time = 7.0
	_say("Production complete! Place jar on shelf.", 5.0)
	var col := Color(1.0, 0.78, 0.1) if rating == "Golden" else (Color(0.8, 0.6, 0.2) if rating == "Okay" else Color(0.4, 0.3, 0.2))
	_spawn("jar_full", st["dryer"]["out"], col)
	tutorial_done = true
	_save()
	_reset_batch()


func _sell_jar() -> void:
	var kind := _held_kind()
	if kind != "jar_full":
		_say("Need a biodiesel jar to sell.", 2.5)
		return
	# Place jar on shelf as decoration
	var shelf_pos := Vector3(4.0, 1.14, 7.5)
	var offset_x := -2.0 + (batches_on_shelf % 10) * 0.4
	var jar_pos := shelf_pos + Vector3(offset_x, 0, 0)
	var held_copy: RigidBody3D = player.held
	player.held = null
	if is_instance_valid(held_copy):
		held_copy.freeze = true
		held_copy.position = jar_pos
		shelf_jars.append(held_copy)
	batches_on_shelf += 1
	var price := 50  # $50 per jar
	money_earned += price
	sell_label.text = "BIODIESEL SALES\n$%d earned — %d sold" % [money_earned, batches_on_shelf]
	_say("Sold! +$%d (Total: $%d)" % [price, money_earned], 3.5)


func _heat_react(reactor_id: String, duration: float) -> void:
	var t := 0.0
	while t < duration:
		await get_tree().process_frame
		t += get_process_delta_time()


func _pour_into(id: String, color: Color, secs: float) -> void:
	var held = player.held
	if not is_instance_valid(held):
		return
	var h: float = held.get_meta("h", 0.3)
	stream_mat.albedo_color = Color(color.r, color.g, color.b, 0.9)
	var tw := create_tween()
	tw.tween_property(player.hold, "rotation_degrees:x", -72.0, 0.4)
	await tw.finished
	stream_pivot.visible = true
	
	# Animate liquid filling gradually
	var station_liquid = null
	if "liquid" in st[id]:
		station_liquid = st[id]["liquid"]
	
	var t := 0.0
	while t < secs:
		await get_tree().process_frame
		t += get_process_delta_time()
		if is_instance_valid(held):
			_update_stream(held.to_global(Vector3(0, h, 0)), st[id]["top"])
		# Gradually fill liquid in station
		if station_liquid != null:
			var fill_progress = t / secs
			Items.set_liquid(station_liquid, 0.0, fill_progress * 0.7, color)
	
	stream_pivot.visible = false
	var tw2 := create_tween()
	tw2.tween_property(player.hold, "rotation_degrees:x", 0.0, 0.3)
	await tw2.finished


func _wait(secs: float) -> void:
	await get_tree().create_timer(secs).timeout


func _mishap(id: String, missing: Array) -> void:
	var severe: bool = (HAZARD[id] >= 2 and missing.size() >= 2) or minor_count >= 3
	var stage := 2
	if severe:
		stage = 3
		serious_count += 1
		ruined = true
		quality = maxi(0, quality - 30)
		alarm_time = 3.0
		if serious_count >= 2:
			stage = 4
	else:
		minor_count += 1
		quality = maxi(0, quality - 10)
	max_stage = maxi(max_stage, stage)
	var slapstick := severe
	for item in missing:
		match item:
			"goggles":
				blur_time = 8.0
				slapstick = true
			"mask":
				player.dizzy_time = 8.0
				slapstick = true
			"gloves":
				needs_rinse = true
				player.hands_burnt = true
				player.refresh()
				slapstick = true
			"shoes":
				slapstick = true
	_say("SAFETY INCIDENT! Missing: %s" % ", ".join(missing), 5.0)
	if severe:
		player.knock_off()
	if stage == 4:
		await player.flop(2.4)
		_reset_batch()
	elif slapstick:
		player.flop()


func _process(delta: float) -> void:
	if not started:
		return
	caption_time = maxf(0.0, caption_time - delta)
	if caption_time <= 0.0:
		caption_label.text = ""
	result_time = maxf(0.0, result_time - delta)
	if result_time <= 0.0:
		result_label.text = ""
	blur_time = maxf(0.0, blur_time - delta)
	alarm_time = maxf(0.0, alarm_time - delta)

	var a := 0.0
	var c := Color(1, 1, 1)
	if alarm_time > 0.0:
		c = Color(1, 0.1, 0.1)
		a = 0.15 + 0.2 * absf(sin(Time.get_ticks_msec() / 150.0))
	elif blur_time > 0.0:
		a = minf(0.6, blur_time / 4.0)
	fx_rect.color = Color(c.r, c.g, c.b, a)
	goggle_frame.visible = player.ppe["goggles"]
	mask_panel.visible = player.ppe["mask"]

	glow_time += delta
	_update_glow_hints()
	_update_hud()


func _update_hud() -> void:
	var tgt = player.target()
	target_label.text = ""
	if tgt != null and not player.frozen:
		if tgt.has_meta("item"):
			target_label.text = Items.nice(str(tgt.get_meta("kind")))
		elif tgt.has_meta("station"):
			target_label.text = str(tgt.get_meta("station")).capitalize()

	var lines := PackedStringArray()
	lines.append("Batch %d" % (batches_done + 1))
	for i in STEP_NAMES.size():
		var mark := "[ ]"
		if i < step:
			mark = "[x]"
		elif i == step:
			mark = "[>]"
		lines.append("%s %s" % [mark, STEP_NAMES[i]])
	steps_label.text = "\n".join(lines)

	var p2 := PackedStringArray()
	p2.append("K3 GEAR")
	for i in player.PPE_ITEMS.size():
		var item: String = player.PPE_ITEMS[i]
		p2.append("%d %s: %s" % [i + 1, item.capitalize(), "ON" if player.ppe[item] else "--"])
	ppe_label.text = "\n".join(p2)

	var st_lines := PackedStringArray()
	st_lines.append("STATUS")
	if step == 1:
		st_lines.append("FFA: %.1f%%" % ffa)
	if step >= 8:
		st_lines.append("Washes: %d/3" % wash_count)
		st_lines.append("pH: %.1f" % ph_level)
	if step == 9:
		st_lines.append("Heat: %d%%" % int(heat_level * 100))
		st_lines.append("Dry: %d%%" % int(dry_progress * 100))
	status_label.text = "\n".join(st_lines)

	var hk := _held_kind()
	hold_label.text = ("Holding: %s" % Items.nice(hk)) if hk != "" else ""


func _load_save() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) == OK:
		tutorial_done = cf.get_value("game", "tutorial_done", false)


func _save() -> void:
	var cf := ConfigFile.new()
	cf.set_value("game", "tutorial_done", tutorial_done)
	cf.save(SAVE_PATH)
