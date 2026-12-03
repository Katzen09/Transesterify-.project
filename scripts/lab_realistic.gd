extends RefCounted
# Builds the realistic biodiesel lab: 2 mixers, 2 reactors, 2 settling tanks, wash basin, vacuum dryer.
# Room is an industrial workshop with decor, posters, plants, bulletin board.

const Items := preload("res://scripts/items.gd")


static func build_realistic(root: Node3D) -> Dictionary:
	var st := {}
	_room(root)
	_decor(root)
	# Stations spaced along the back wall (north): x from -9 to +9, MORE spacing to avoid overlap
	st["filter"]    = _filter(root, -9.0)
	st["titration"] = _titration(root, -7.0)
	st["mixer1"]    = _mixer(root, -5.0, "1")
	st["mixer2"]    = _mixer(root, -3.0, "2")
	st["reactor1"]  = _reactor(root, -0.8, "1")
	st["reactor2"]  = _reactor(root,  1.5, "2")
	st["settling1"] = _settling(root,  3.8, "1")
	st["settling2"] = _settling(root,  6.0, "2")
	# Wash + dryer on east side, perpendicular
	st["wash"]   = _wash(root)
	st["dryer"]  = _dryer(root)
	st["locker"] = _locker(root)
	st["eyewash"] = _eyewash(root)
	st["spawns"]  = _storage(root)
	return st


static func _solid(root: Node, size: Vector3, pos: Vector3, c: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	Items.box(body, size, Vector3.ZERO, c)
	_shape(body, size, Vector3.ZERO)
	root.add_child(body)
	return body


static func _shape(body: Node, size: Vector3, pos: Vector3) -> void:
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	c.position = pos
	body.add_child(c)


static func _sign(root: Node, text: String, pos: Vector3, rot_y: float, size: Vector2, bg: Color, fg: Color, px := 0.004) -> void:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation_degrees.y = rot_y
	root.add_child(holder)
	Items.box(holder, Vector3(size.x, size.y, 0.03), Vector3.ZERO, bg)
	Items.tag(holder, text, Vector3(0, 0, 0.02), px, fg)


static func _checker() -> ImageTexture:
	var img := Image.create(2, 2, false, Image.FORMAT_RGB8)
	var a := Color(0.76, 0.72, 0.64)
	var b := Color(0.60, 0.56, 0.48)
	img.set_pixel(0, 0, a)
	img.set_pixel(1, 1, a)
	img.set_pixel(0, 1, b)
	img.set_pixel(1, 0, b)
	return ImageTexture.create_from_image(img)


static func _table(root: Node3D, id: String, x: float, label: String, z_pos := -5.5) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.position = Vector3(x, 0, z_pos)
	b.set_meta("station", id)
	root.add_child(b)
	# Tabletop
	Items.box(b, Vector3(1.7, 0.065, 1.2), Vector3(0, 0.88, 0), Color(0.60, 0.44, 0.28))
	# Tabletop edging
	Items.box(b, Vector3(1.72, 0.03, 0.03), Vector3(0, 0.88, 0.615), Color(0.45, 0.32, 0.20))
	Items.box(b, Vector3(1.72, 0.03, 0.03), Vector3(0, 0.88, -0.615), Color(0.45, 0.32, 0.20))
	# Legs
	for sx in [-0.78, 0.78]:
		for sz in [-0.55, 0.55]:
			Items.cyl(b, 0.040, 0.040, 0.86, Vector3(sx, 0.43, sz), Color(0.32, 0.28, 0.25))
	# Lower shelf
	Items.box(b, Vector3(1.55, 0.04, 1.1), Vector3(0, 0.22, 0), Color(0.42, 0.33, 0.25))
	_shape(b, Vector3(1.7, 0.92, 1.2), Vector3(0, 0.46, 0))
	# Sign moved HIGHER and further back to avoid overlap with 3D models
	_sign(root, label, Vector3(x, 3.1, z_pos - 1.2), 0, Vector2(1.5, 0.28), Color(0.18, 0.28, 0.35), Color.WHITE, 0.0048)
	return b


# ---------- ROOM ----------

static func _room(root: Node3D) -> void:
	# Floor — wider, longer industrial lab (made wider to fit all stations)
	var fl := _solid(root, Vector3(26, 0.2, 16), Vector3(0, -0.1, 0), Color.WHITE)
	var fm := (fl.get_child(0) as MeshInstance3D).material_override as StandardMaterial3D
	fm.albedo_texture = _checker()
	fm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	fm.uv1_scale = Vector3(13, 8, 1)
	# Yellow safety lines painted on floor
	Items.box(root, Vector3(26, 0.005, 0.12), Vector3(0, 0.0, -2.0), Color(0.95, 0.85, 0.1))
	Items.box(root, Vector3(26, 0.005, 0.12), Vector3(0, 0.0,  3.5), Color(0.95, 0.85, 0.1))
	# Ceiling
	_solid(root, Vector3(26.5, 0.2, 16.5), Vector3(0, 3.6, 0), Color(0.88, 0.86, 0.80))
	# Walls
	var wc := Color(0.68, 0.76, 0.66)
	var wc2 := Color(0.56, 0.62, 0.72)  # north wall different colour
	_solid(root, Vector3(26.5, 3.6, 0.5), Vector3(0, 1.8, -8.25), wc2)  # north (back)
	_solid(root, Vector3(26.5, 3.6, 0.5), Vector3(0, 1.8,  8.25), wc)   # south (front)
	_solid(root, Vector3(0.5, 3.6, 16.5), Vector3(-13.25, 1.8, 0), wc)  # west
	_solid(root, Vector3(0.5, 3.6, 16.5), Vector3( 13.25, 1.8, 0), wc)  # east
	# Wall dado rail
	Items.box(root, Vector3(26, 0.08, 0.06), Vector3(0, 1.0, -8.0), Color(0.45, 0.52, 0.42))
	Items.box(root, Vector3(26, 0.08, 0.06), Vector3(0, 1.0,  8.0), Color(0.45, 0.52, 0.42))
	Items.box(root, Vector3(0.06, 0.08, 16), Vector3(-13.0, 1.0, 0), Color(0.45, 0.52, 0.42))
	Items.box(root, Vector3(0.06, 0.08, 16), Vector3( 13.0, 1.0, 0), Color(0.45, 0.52, 0.42))
	# Ceiling light strip (longer room)
	for lx in [-9.0, -5.0, -1.0, 3.0, 7.0, 11.0]:
		var p := Items.box(root, Vector3(2.0, 0.065, 0.55), Vector3(lx, 3.5, 0), Color(1, 0.98, 0.88))
		p.material_override = Items.mat(Color(1, 0.98, 0.88), 1.0, 1.4)
		var o := OmniLight3D.new()
		o.position = Vector3(lx, 3.1, 0)
		o.omni_range = 11.0
		o.light_energy = 0.95
		root.add_child(o)
	# Skylights on roof (glow only)
	for lx in [-7.0, -2.0, 3.0, 8.0]:
		var sky := Items.box(root, Vector3(2.5, 0.06, 1.0), Vector3(lx, 3.52, 2.5), Color(0.75, 0.90, 1.0))
		sky.material_override = Items.mat(Color(0.75, 0.90, 1.0), 1.0, 0.6)
	# Windows south wall
	for wx in [-8.0, -4.0, 0.0, 4.0, 8.0]:
		var w := Items.box(root, Vector3(1.5, 1.1, 0.04), Vector3(wx, 2.1, 8.22), Color(0.72, 0.87, 1.0))
		w.material_override = Items.mat(Color(0.72, 0.87, 1.0), 1.0, 0.75)
		Items.box(root, Vector3(1.6, 0.06, 0.06), Vector3(wx, 2.1, 8.19), Color(0.88, 0.88, 0.88))
		Items.box(root, Vector3(0.06, 1.15, 0.06), Vector3(wx, 2.1, 8.19), Color(0.88, 0.88, 0.88))
	# Door
	Items.box(root, Vector3(1.1, 2.2, 0.06), Vector3(0, 1.1, 8.22), Color(0.42, 0.28, 0.18))
	Items.ball(root, 0.04, Vector3(0.38, 1.0, 8.17), Color(0.82, 0.70, 0.3))
	_sign(root, "EXIT ➜", Vector3(0, 2.6, 8.21), 180, Vector2(0.65, 0.22), Color(0.1, 0.55, 0.22), Color.WHITE, 0.005)
	# HVAC duct on ceiling
	Items.box(root, Vector3(26, 0.28, 0.4), Vector3(0, 3.33, -4.5), Color(0.55, 0.60, 0.65))
	Items.box(root, Vector3(26, 0.28, 0.4), Vector3(0, 3.33,  4.5), Color(0.55, 0.60, 0.65))
	for dx in [-10.0, -6.0, -2.0, 2.0, 6.0, 10.0]:
		Items.box(root, Vector3(0.35, 0.18, 0.5), Vector3(dx, 3.44, -4.5), Color(0.45, 0.50, 0.55))
		Items.box(root, Vector3(0.35, 0.18, 0.5), Vector3(dx, 3.44,  4.5), Color(0.45, 0.50, 0.55))


# ---------- DECOR ----------

static func _decor(root: Node3D) -> void:
	# Large K3 safety board — south half of west wall, away from locker
	_sign(root, "K3 SAFETY RULES\n──────────────\n1  Safety Goggles\n2  Chemical Gloves\n3  Fume Mask\n4  Lab Apron\n5  Closed Shoes\n──────────────\nGEAR UP BEFORE YOU WORK",
		Vector3(-13.0, 2.0, 5.0), 90, Vector2(1.6, 1.4), Color(0.14, 0.52, 0.22), Color.WHITE, 0.0032)
	# Process flow poster — above locker area, high up
	_sign(root, "2-STAGE TRANSESTERIFICATION\n1 Filter → 2 Titrate FFA → 3 Mix methoxide (×2)\n4 React stage 1 → 5 Settle → 6 React stage 2\n7 Settle → 8 Wash ×3 (pH 7) → 9 Vacuum dry",
		Vector3(-13.0, 2.0, 2.0), 90, Vector2(2.2, 0.75), Color(0.22, 0.28, 0.42), Color.WHITE, 0.0028)
	# No fire sign - moved higher to avoid overlap, flush with east wall
	_sign(root, "⚠  NO OPEN FLAME\nMETHANOL IS FLAMMABLE",
		Vector3(13.1, 3.0, -4.0), -90, Vector2(1.6, 0.42), Color(0.78, 0.1, 0.1), Color.WHITE, 0.0038)
	# Hazmat sign - moved lower, flush with east wall
	_sign(root, "CAUSTIC CHEMICALS\nEYE / SKIN HAZARD",
		Vector3(13.1, 1.3, -6.0), -90, Vector2(1.6, 0.36), Color(0.9, 0.5, 0.05), Color(0.1, 0.05, 0.0), 0.0036)
	# Biodiesel output shelf sign
	_sign(root, "FINISHED PRODUCT SHELF", Vector3(0, 1.75, 8.21), 180, Vector2(2.0, 0.26), Color(0.22, 0.32, 0.38), Color.WHITE, 0.0042)
	# Clock on south wall — flush with wall
	var clk := Node3D.new()
	clk.position = Vector3(-7.0, 2.6, 8.18)
	root.add_child(clk)
	Items.cyl(clk, 0.22, 0.22, 0.04, Vector3.ZERO, Color(0.9, 0.9, 0.88))
	Items.ring(clk, 0.19, 0.22, Vector3.ZERO, Vector3(90, 0, 0), Color(0.3, 0.3, 0.3))
	Items.box(clk, Vector3(0.025, 0.14, 0.03), Vector3(0, 0, 0.025), Color(0.2, 0.2, 0.2))
	Items.box(clk, Vector3(0.025, 0.10, 0.03), Vector3(0.08, 0.04, 0.025), Color(0.2, 0.2, 0.2))
	# Bulletin board with sticky notes — flush with wall
	var brd := Node3D.new()
	brd.position = Vector3(7.0, 2.1, 8.18)
	root.add_child(brd)
	Items.box(brd, Vector3(1.6, 1.1, 0.04), Vector3.ZERO, Color(0.72, 0.52, 0.28))
	# Sticky notes
	var note_cols := [Color(1.0, 0.95, 0.4), Color(0.4, 0.9, 0.95), Color(1.0, 0.65, 0.65)]
	var note_texts := ["CHECK pH\nBEFORE FINISH", "WEAR GLOVES\nALWAYS", "LOG BATCH\nDATE + FFA"]
	for i in 3:
		Items.box(brd, Vector3(0.4, 0.3, 0.02), Vector3(-0.5 + i * 0.5, 0, 0.03), note_cols[i])
		Items.tag(brd, note_texts[i], Vector3(-0.5 + i * 0.5, 0, 0.055), 0.0012, Color(0.1, 0.1, 0.1))
	# Corner plants — moved closer to walls
	for px in [-12.5, 12.5]:
		var pot := Node3D.new()
		pot.position = Vector3(px, 0, 7.5)
		root.add_child(pot)
		Items.cyl(pot, 0.18, 0.14, 0.32, Vector3(0, 0.16, 0), Color(0.72, 0.42, 0.22))
		Items.cyl(pot, 0.14, 0.14, 0.04, Vector3(0, 0.3, 0), Color(0.6, 0.35, 0.18))
		# Stems
		for j in 5:
			var ang := j * TAU / 5.0
			var s := Items.cyl(pot, 0.012, 0.012, 0.6, Vector3(cos(ang) * 0.06, 0.52, sin(ang) * 0.06), Color(0.22, 0.6, 0.18))
			s.rotation_degrees.z = 25 * sign(cos(ang + 0.3))
		Items.ball(pot, 0.14, Vector3(0, 0.75, 0), Color(0.2, 0.68, 0.22))
		Items.ball(pot, 0.10, Vector3(0.14, 0.72, 0.1), Color(0.24, 0.72, 0.2))
		Items.ball(pot, 0.10, Vector3(-0.1, 0.70, -0.12), Color(0.18, 0.60, 0.24))
	# Shelving unit on north wall (east side) for chemicals — moved closer to corner
	for y in [0.5, 1.1, 1.7, 2.3]:
		_solid(root, Vector3(3.0, 0.045, 0.6), Vector3(11.5, y, -7.5), Color(0.52, 0.42, 0.28))
	_solid(root, Vector3(0.05, 2.5, 0.65), Vector3(10.0, 1.25, -7.5), Color(0.42, 0.34, 0.24))
	_solid(root, Vector3(0.05, 2.5, 0.65), Vector3(13.0, 1.25, -7.5), Color(0.42, 0.34, 0.24))
	# Small lab items on shelves
	Items.cyl(root, 0.06, 0.06, 0.18, Vector3(10.4, 0.59, -7.5), Color(0.72, 0.88, 0.96), 0.5)
	Items.cyl(root, 0.06, 0.06, 0.18, Vector3(10.8, 0.59, -7.5), Color(0.72, 0.88, 0.96), 0.5)
	Items.box(root, Vector3(0.1, 0.12, 0.06), Vector3(11.2, 0.56, -7.5), Color(0.3, 0.3, 0.32))
	# Wall-mounted fire extinguisher east — moved closer to wall
	var fe := Node3D.new()
	fe.position = Vector3(12.9, 0, 5.5)
	root.add_child(fe)
	Items.box(fe, Vector3(0.055, 0.42, 0.22), Vector3(0.08, 1.15, 0), Color(0.28, 0.28, 0.28))
	Items.cyl(fe, 0.09, 0.09, 0.52, Vector3(0, 1.1, 0), Color(0.82, 0.12, 0.1))
	Items.cyl(fe, 0.035, 0.09, 0.08, Vector3(0, 1.4, 0), Color(0.82, 0.12, 0.1))
	Items.box(fe, Vector3(0.12, 0.03, 0.045), Vector3(0, 1.48, 0), Color(0.15, 0.15, 0.15))
	_sign(root, "FIRE EXT.", Vector3(12.9, 1.9, 5.5), -90, Vector2(0.6, 0.18), Color(0.8, 0.1, 0.1), Color.WHITE, 0.0034)
	# Drain grate on floor
	for dx in [-2.0, 2.0]:
		Items.box(root, Vector3(0.5, 0.004, 0.5), Vector3(dx, 0.001, 0), Color(0.42, 0.42, 0.42))
		for gi in 4:
			Items.box(root, Vector3(0.44, 0.005, 0.045), Vector3(dx, 0.003, -0.17 + gi * 0.11), Color(0.3, 0.3, 0.3))
	# Output shelf near exit — flush with south wall
	_solid(root, Vector3(3.5, 0.055, 0.42), Vector3(0, 1.08, 7.98), Color(0.52, 0.40, 0.26))
	_solid(root, Vector3(0.055, 0.32, 0.4), Vector3(-1.7, 0.92, 7.98), Color(0.42, 0.32, 0.20))
	_solid(root, Vector3(0.055, 0.32, 0.4), Vector3( 1.7, 0.92, 7.98), Color(0.42, 0.32, 0.20))


# ---------- STATIONS ----------

static func _filter(root: Node3D, x: float) -> Dictionary:
	var b := _table(root, "filter", x, "1  OIL FILTER")
	var steel := Color(0.62, 0.66, 0.70)
	Items.cyl(b, 0.025, 0.025, 1.3, Vector3(0.65, 1.55, -0.4), steel)
	Items.box(b, Vector3(0.75, 0.03, 0.03), Vector3(0.28, 1.56, -0.4), steel)
	Items.cyl(b, 0.30, 0.055, 0.32, Vector3(0, 1.45, -0.4), Color(0.84, 0.88, 0.92), 0.78)
	Items.cyl(b, 0.055, 0.055, 0.1, Vector3(0, 1.21, -0.4), steel)
	Items.cyl(b, 0.15, 0.15, 0.24, Vector3(0, 1.0, -0.4), Color(0.84, 0.92, 1.0), 0.32)
	var lq := Items.liquid(b, 0.14, 0.90, 0.22, Vector2(0, -0.4), Color(0.95, 0.70, 0.15))
	# Filter medium visible
	Items.cyl(b, 0.055, 0.055, 0.04, Vector3(0, 1.17, -0.4), Color(0.75, 0.68, 0.55))
	_shape(b, Vector3(0.65, 0.5, 0.55), Vector3(0, 1.4, -0.4))
	return {"body": b, "top": b.position + Vector3(0, 1.65, -0.4), "out": b.position + Vector3(0.5, 0.93, 0.15), "liquid": lq}


static func _titration(root: Node3D, x: float) -> Dictionary:
	var b := _table(root, "titration", x, "2  TITRATION / FFA TEST")
	var steel := Color(0.62, 0.66, 0.70)
	Items.cyl(b, 0.025, 0.025, 1.25, Vector3(-0.55, 1.55, -0.3), steel)
	Items.box(b, Vector3(0.45, 0.03, 0.03), Vector3(-0.33, 1.68, -0.3), steel)
	Items.cyl(b, 0.016, 0.016, 0.72, Vector3(0, 1.45, -0.3), Color(0.84, 0.92, 1.0), 0.5)
	Items.cyl(b, 0.038, 0.12, 0.22, Vector3(0, 1.0, -0.3), Color(0.84, 0.92, 1.0), 0.4)
	var lq := Items.liquid(b, 0.07, 0.92, 0.12, Vector2(0, -0.3), Color(0.95, 0.70, 0.15))
	# pH meter device
	Items.box(b, Vector3(0.3, 0.17, 0.17), Vector3(0.5, 0.98, 0.1), Color(0.2, 0.2, 0.22))
	Items.box(b, Vector3(0.22, 0.09, 0.012), Vector3(0.5, 1.00, 0.192), Color(0.3, 0.88, 0.5))
	var lbl := Items.tag(b, "FFA --", Vector3(0.5, 1.00, 0.198), 0.0012)
	Items.cyl(b, 0.012, 0.012, 0.22, Vector3(0.5, 0.78, 0.0), Color(0.6, 0.6, 0.65))
	_shape(b, Vector3(0.6, 0.8, 0.45), Vector3(-0.1, 1.3, -0.3))
	return {"body": b, "top": b.position + Vector3(0, 1.3, -0.3), "out": b.position + Vector3(0.0, 0.93, 0.4), "liquid": lq, "screen": lbl}


static func _mixer(root: Node3D, x: float, num: String) -> Dictionary:
	var id := "mixer" + num
	var b := _table(root, id, x, "METHOXIDE MIXER %s" % num)
	var steel := Color(0.62, 0.66, 0.70)
	# Hot plate on table
	Items.box(b, Vector3(0.52, 0.09, 0.52), Vector3(0, 0.945, -0.2), Color(0.28, 0.28, 0.30))
	Items.cyl(b, 0.21, 0.21, 0.015, Vector3(0, 0.994, -0.2), Color(0.18, 0.18, 0.18))
	var knob := Items.cyl(b, 0.028, 0.028, 0.03, Vector3(0.18, 0.955, 0.08), Color(0.9, 0.3, 0.2))
	knob.rotation_degrees.x = 90
	# Beaker on hotplate
	Items.cyl(b, 0.21, 0.21, 0.42, Vector3(0, 1.22, -0.2), Color(0.84, 0.92, 1.0), 0.28)
	Items.cyl(b, 0.22, 0.22, 0.03, Vector3(0, 1.00, -0.2), Color(0.60, 0.65, 0.70))
	Items.box(b, Vector3(0.12, 0.022, 0.022), Vector3(0, 1.025, -0.2), Color.WHITE)
	var lq := Items.liquid(b, 0.20, 1.01, 0.40, Vector2(0, -0.2), Color(0.82, 0.92, 1.0))
	# Safety screen sides
	Items.box(b, Vector3(1.6, 0.95, 0.03), Vector3(0, 1.4, -0.55), Color(0.78, 0.9, 1.0), 0.16)
	Items.box(b, Vector3(0.05, 0.95, 0.52), Vector3(-0.78, 1.4, -0.3), steel)
	Items.box(b, Vector3(0.05, 0.95, 0.52), Vector3( 0.78, 1.4, -0.3), steel)
	Items.box(b, Vector3(1.62, 0.055, 0.56), Vector3(0, 1.9, -0.3), steel)
	_shape(b, Vector3(0.52, 0.52, 0.52), Vector3(0, 1.22, -0.2))
	return {"body": b, "top": b.position + Vector3(0, 1.55, -0.2), "out": b.position + Vector3(0.58, 0.93, 0.2), "liquid": lq}


static func _reactor(root: Node3D, x: float, num: String) -> Dictionary:
	var id := "reactor" + num
	var b := _table(root, id, x, "REACTOR %s" % num)
	var steel := Color(0.58, 0.62, 0.68)
	# Main vessel
	Items.cyl(b, 0.44, 0.44, 1.25, Vector3(0, 1.65, -0.1), Color(0.78, 0.9, 1.0), 0.26)
	Items.cyl(b, 0.455, 0.455, 0.06, Vector3(0, 1.04, -0.1), steel)
	Items.cyl(b, 0.455, 0.455, 0.06, Vector3(0, 2.26, -0.1), steel)
	Items.cyl(b, 0.47, 0.47, 0.055, Vector3(0, 2.32, -0.1), Color(0.38, 0.42, 0.48))
	# Heating jacket
	Items.cyl(b, 0.48, 0.48, 1.0, Vector3(0, 1.65, -0.1), Color(0.42, 0.52, 0.65), 0.22)
	# Heating element glow ring
	var glow := Items.ring(b, 0.44, 0.48, Vector3(0, 1.1, -0.1), Vector3(0, 0, 0), Color(1.0, 0.4, 0.1))
	glow.material_override = Items.mat(Color(1.0, 0.4, 0.1), 0.9, 1.2)
	var lq := Items.liquid(b, 0.42, 1.03, 1.18, Vector2(0, -0.1), Color(0.95, 0.70, 0.15))
	# Input funnel
	Items.cyl(b, 0.17, 0.045, 0.24, Vector3(-0.65, 1.48, -0.1), Color(0.84, 0.88, 0.92), 0.82)
	var pipe := Items.cyl(b, 0.03, 0.03, 0.26, Vector3(-0.52, 1.32, -0.1), steel)
	pipe.rotation_degrees.z = 90
	# Pressure gauge
	var gauge := Items.cyl(b, 0.095, 0.095, 0.03, Vector3(0, 1.98, 0.36), Color(0.95, 0.95, 0.95))
	gauge.rotation_degrees.x = 90
	Items.box(b, Vector3(0.012, 0.072, 0.006), Vector3(0, 2.00, 0.368), Color(0.85, 0.1, 0.1))
	# Temperature probe
	Items.cyl(b, 0.012, 0.012, 0.35, Vector3(0.42, 1.65, -0.1), Color(0.5, 0.52, 0.55))
	Items.box(b, Vector3(0.11, 0.08, 0.06), Vector3(0.42, 2.0, -0.1), Color(0.22, 0.22, 0.24))
	var temp_lbl := Items.tag(b, "55°C", Vector3(0.42, 2.0, -0.07), 0.0010, Color(0.3, 0.9, 0.5))
	# Lever housing
	Items.box(b, Vector3(0.14, 0.24, 0.045), Vector3(0.65, 1.28, 0.22), Color(0.28, 0.28, 0.32))
	var lever := Node3D.new()
	lever.position = Vector3(0.65, 1.22, 0.26)
	lever.rotation_degrees.z = -38
	b.add_child(lever)
	Items.cyl(lever, 0.019, 0.019, 0.52, Vector3(0, 0.26, 0), steel)
	Items.ball(lever, 0.048, Vector3(0, 0.54, 0), Color(0.82, 0.12, 0.1))
	_shape(b, Vector3(0.92, 1.35, 0.92), Vector3(0, 1.65, -0.1))
	_shape(b, Vector3(0.42, 0.42, 0.42), Vector3(-0.65, 1.48, -0.1))
	_shape(b, Vector3(0.26, 0.72, 0.26), Vector3(0.65, 1.48, 0.22))
	return {"body": b, "top": b.position + Vector3(-0.65, 1.68, -0.1), "out": b.position + Vector3(0, 0.93, 0.5), "liquid": lq, "lever": lever, "temp": temp_lbl}


static func _settling(root: Node3D, x: float, num: String) -> Dictionary:
	var id := "settling" + num
	var b := _table(root, id, x, "SETTLING TANK %s" % num)
	var steel := Color(0.58, 0.62, 0.68)
	# Conical settling tank
	for sx in [-0.32, 0.32]:
		for sz in [-0.42, 0.22]:
			Items.cyl(b, 0.022, 0.022, 0.42, Vector3(sx, 1.1, sz), steel)
	Items.cyl(b, 0.37, 0.07, 0.32, Vector3(0, 1.17, -0.1), Color(0.78, 0.9, 1.0), 0.28)
	Items.cyl(b, 0.37, 0.37, 1.0, Vector3(0, 1.80, -0.1), Color(0.78, 0.9, 1.0), 0.26)
	var lq := Items.liquid(b, 0.34, 1.33, 0.95, Vector2(0, -0.1), Color(0.90, 0.62, 0.12))
	var lq2 := Items.liquid(b, 0.34, 1.33, 0.95, Vector2(0, -0.1), Color(0.24, 0.12, 0.05))
	# Bottom drain valve
	Items.cyl(b, 0.025, 0.025, 0.1, Vector3(0, 0.98, -0.1), steel)
	var valve := Items.cyl(b, 0.052, 0.052, 0.022, Vector3(0.072, 0.97, -0.1), Color(0.82, 0.14, 0.1))
	valve.rotation_degrees.z = 90
	# Level sight glass on side
	Items.box(b, Vector3(0.022, 0.75, 0.022), Vector3(0.38, 1.60, -0.1), Color(0.80, 0.90, 0.95), 0.6)
	_shape(b, Vector3(0.82, 1.42, 0.82), Vector3(0, 1.62, -0.1))
	return {"body": b, "top": b.position + Vector3(0, 2.5, -0.1), "out": b.position + Vector3(0, 0.93, 0.5), "liquid": lq, "liquid2": lq2}


static func _wash(root: Node3D) -> Dictionary:
	# Wash station on east wall, flush against it
	var b := StaticBody3D.new()
	b.position = Vector3(12.0, 0, -1.5)
	b.set_meta("station", "wash")
	root.add_child(b)
	var steel := Color(0.62, 0.66, 0.70)
	# Large stainless sink unit
	Items.box(b, Vector3(1.4, 0.14, 0.9), Vector3(0, 0.96, 0), steel)
	Items.box(b, Vector3(1.3, 0.1, 0.8), Vector3(0, 1.00, 0), Color(0.52, 0.56, 0.60))
	var lq := Items.liquid(b, 0.38, 1.02, 0.12, Vector2(0, 0), Color(0.52, 0.76, 0.96))
	# Legs
	for sx in [-0.65, 0.65]:
		for sz in [-0.4, 0.4]:
			Items.cyl(b, 0.040, 0.040, 0.9, Vector3(sx, 0.45, sz), steel)
	Items.box(b, Vector3(1.4, 0.04, 0.9), Vector3(0, 0.22, 0), Color(0.42, 0.44, 0.48))
	# Tap
	Items.cyl(b, 0.028, 0.028, 0.5, Vector3(-0.05, 1.42, -0.42), steel)
	var spout := Items.cyl(b, 0.025, 0.025, 0.32, Vector3(-0.05, 1.62, -0.26), steel)
	spout.rotation_degrees.x = 90
	# Hot/cold tap handles
	Items.cyl(b, 0.028, 0.028, 0.038, Vector3(-0.16, 1.60, -0.44), Color(0.85, 0.12, 0.1))
	Items.cyl(b, 0.028, 0.028, 0.038, Vector3( 0.06, 1.60, -0.44), Color(0.18, 0.4, 0.88))
	# pH meter probe
	Items.cyl(b, 0.012, 0.012, 0.28, Vector3(0.45, 1.18, -0.1), Color(0.6, 0.62, 0.65))
	Items.box(b, Vector3(0.14, 0.09, 0.07), Vector3(0.45, 1.00, -0.1), Color(0.22, 0.22, 0.24))
	var ph_lbl := Items.tag(b, "pH --", Vector3(0.45, 1.00, -0.065), 0.0012, Color(0.3, 0.9, 0.5))
	_shape(b, Vector3(1.4, 1.1, 0.95), Vector3(0, 0.55, 0))
	_sign(root, "WASH STATION\n3× WASH REQUIRED\npH TARGET: 7.0", Vector3(13.1, 2.2, -1.5), -90, Vector2(1.5, 0.52), Color(0.18, 0.28, 0.42), Color.WHITE, 0.0038)
	return {"body": b, "top": b.position + Vector3(0, 1.3, 0.1), "out": b.position + Vector3(0, 0.93, 0.5), "liquid": lq, "ph_label": ph_lbl}


static func _dryer(root: Node3D) -> Dictionary:
	# Vacuum dryer + heat station — flush against east wall
	var b := StaticBody3D.new()
	b.position = Vector3(12.0, 0, 1.8)
	b.set_meta("station", "dryer")
	root.add_child(b)
	var steel := Color(0.60, 0.64, 0.70)
	var dark := Color(0.22, 0.22, 0.25)
	# Main cabinet
	Items.box(b, Vector3(1.4, 1.5, 0.75), Vector3(0, 0.75, 0), Color(0.30, 0.32, 0.35))
	# Door glass view
	Items.box(b, Vector3(0.6, 0.6, 0.02), Vector3(0, 0.90, 0.38), Color(0.75, 0.88, 0.95), 0.4)
	Items.box(b, Vector3(0.62, 0.02, 0.02), Vector3(0, 0.78, 0.38), steel)
	Items.box(b, Vector3(0.62, 0.02, 0.02), Vector3(0, 1.22, 0.38), steel)
	Items.box(b, Vector3(0.02, 0.44, 0.02), Vector3(-0.31, 1.00, 0.38), steel)
	Items.box(b, Vector3(0.02, 0.44, 0.02), Vector3( 0.31, 1.00, 0.38), steel)
	# Door handle
	Items.box(b, Vector3(0.08, 0.28, 0.04), Vector3(0.4, 0.90, 0.40), Color(0.65, 0.68, 0.70))
	# Control panel on top
	Items.box(b, Vector3(1.4, 0.18, 0.75), Vector3(0, 1.59, 0), dark)
	# Heat knob
	Items.cyl(b, 0.038, 0.038, 0.03, Vector3(-0.4, 1.70, 0.3), Color(0.85, 0.3, 0.1))
	Items.cyl(b, 0.012, 0.012, 0.045, Vector3(-0.4, 1.73, 0.3), Color(0.3, 0.3, 0.3))
	# Vacuum gauge
	Items.cyl(b, 0.055, 0.055, 0.025, Vector3(-0.1, 1.70, 0.3), Color(0.90, 0.90, 0.88))
	Items.cyl(b, 0.052, 0.052, 0.015, Vector3(-0.1, 1.72, 0.3), Color(0.3, 0.3, 0.3))
	Items.box(b, Vector3(0.009, 0.044, 0.005), Vector3(-0.1, 1.72, 0.315), Color(0.85, 0.1, 0.1))
	# Temperature display
	var temp_disp := Items.box(b, Vector3(0.28, 0.1, 0.012), Vector3(0.3, 1.70, 0.335), Color(0.3, 0.88, 0.5))
	temp_disp.material_override = Items.mat(Color(0.3, 0.88, 0.5), 1.0, 0.65)
	var heat_lbl := Items.tag(b, "HEAT 30%\nDRY  0%", Vector3(0.3, 1.70, 0.342), 0.0011, Color.BLACK)
	# Vacuum pump pipe
	Items.cyl(b, 0.025, 0.025, 0.42, Vector3(0.62, 0.5, -0.08), steel)
	Items.box(b, Vector3(0.3, 0.26, 0.26), Vector3(0.62, 0.22, -0.08), dark)
	_shape(b, Vector3(1.4, 1.65, 0.78), Vector3(0, 0.825, 0))
	_sign(root, "VACUUM DRYER\n+/- KEY = HEAT\nTARGET: 100% DRY", Vector3(13.1, 2.2, 1.8), -90, Vector2(1.5, 0.52), Color(0.18, 0.28, 0.42), Color.WHITE, 0.0038)
	return {"body": b, "top": b.position + Vector3(0, 1.0, 0.0), "out": b.position + Vector3(-0.65, 0.93, 0.0), "heat_label": heat_lbl}


static func _locker(root: Node3D) -> Dictionary:
	var b := StaticBody3D.new()
	b.position = Vector3(-12.5, 0, -1.0)  # Clear of signs which are at z=2.0 and z=5.0
	b.set_meta("station", "locker")
	root.add_child(b)
	# Two-door locker
	Items.box(b, Vector3(1.1, 2.1, 0.55), Vector3(0, 1.05, 0), Color(0.82, 0.62, 0.22))
	Items.box(b, Vector3(0.03, 1.9, 0.56), Vector3(0, 1.05, 0), Color(0.6, 0.45, 0.16))
	# Door frames
	for sx in [-0.52, 0.52]:
		Items.box(b, Vector3(0.015, 1.8, 0.56), Vector3(sx, 1.05, 0), Color(0.6, 0.45, 0.16))
	# Door handles
	Items.cyl(b, 0.012, 0.012, 0.09, Vector3(-0.1, 1.05, 0.29), Color(0.80, 0.68, 0.28))
	Items.cyl(b, 0.012, 0.012, 0.09, Vector3( 0.1, 1.05, 0.29), Color(0.80, 0.68, 0.28))
	# PPE on hooks inside
	Items.box(b, Vector3(0.03, 0.08, 0.22), Vector3(0.52, 1.75, -0.18), Color(0.2, 0.72, 0.9))  # goggles
	Items.box(b, Vector3(0.022, 0.03, 0.32), Vector3(0.52, 1.74, -0.18), Color(0.1, 0.1, 0.1))
	Items.box(b, Vector3(0.05, 0.14, 0.15), Vector3(0.52, 1.5, -0.18), Color(0.32, 0.32, 0.32)) # mask
	Items.box(b, Vector3(0.04, 0.22, 0.09), Vector3(0.52, 1.25, -0.24), Color(0.28, 0.80, 0.42)) # glove L
	Items.box(b, Vector3(0.04, 0.22, 0.09), Vector3(0.52, 1.25, -0.10), Color(0.28, 0.80, 0.42)) # glove R
	Items.box(b, Vector3(0.03, 0.65, 0.40), Vector3(0.52, 1.3, 0.22), Color(0.90, 0.5, 0.15))   # apron
	Items.box(b, Vector3(0.32, 0.17, 0.14), Vector3(0.57, 0.08, -0.15), Color(0.1, 0.1, 0.1))   # shoes
	Items.box(b, Vector3(0.32, 0.17, 0.14), Vector3(0.57, 0.08, 0.1), Color(0.1, 0.1, 0.1))
	_shape(b, Vector3(1.1, 2.1, 0.55), Vector3(0, 1.05, 0))
	var l := Items.tag(b, "K3 LOCKER", Vector3(0.56, 2.05, 0), 0.0038)
	l.rotation_degrees.y = 90
	return {"body": b}


static func _eyewash(root: Node3D) -> Dictionary:
	var b := StaticBody3D.new()
	b.position = Vector3(12.5, 0, -4.0)
	b.set_meta("station", "eyewash")
	root.add_child(b)
	Items.box(b, Vector3(0.52, 1.1, 0.52), Vector3(0, 0.55, 0), Color(0.58, 0.62, 0.68))
	_shape(b, Vector3(0.52, 1.15, 0.52), Vector3(0, 0.575, 0))
	Items.cyl(b, 0.27, 0.22, 0.09, Vector3(0, 1.09, 0), Color(0.2, 0.68, 0.4))
	for sz in [-0.1, 0.1]:
		Items.cyl(b, 0.014, 0.014, 0.12, Vector3(0, 1.17, sz), Color(0.95, 0.85, 0.2))
	_sign(root, "EYEWASH\nSTATION", Vector3(13.1, 1.8, -4.0), -90, Vector2(0.72, 0.38), Color(0.1, 0.60, 0.25), Color.WHITE, 0.0038)
	return {"body": b}


static func _storage(root: Node3D) -> Dictionary:
	# Chemical storage shelves on north wall (west side) — moved closer to corner
	for y in [0.5, 1.1, 1.7]:
		_solid(root, Vector3(3.4, 0.045, 0.65), Vector3(-11.5, y, -7.5), Color(0.52, 0.42, 0.28))
	_solid(root, Vector3(0.05, 2.1, 0.68), Vector3(-13.0, 1.05, -7.5), Color(0.42, 0.34, 0.24))
	_solid(root, Vector3(0.05, 2.1, 0.68), Vector3(-10.0, 1.05, -7.5), Color(0.42, 0.34, 0.24))
	_solid(root, Vector3(0.05, 2.1, 0.0),  Vector3(-13.0, 1.05, -7.8), Color(0.42, 0.34, 0.24))
	# Used oil crate
	_solid(root, Vector3(0.72, 0.52, 0.72), Vector3(-10.5, 0.26, -4.5), Color(0.68, 0.52, 0.32))
	# Barrel
	var barrel := StaticBody3D.new()
	barrel.position = Vector3(-11.6, 0.48, -4.5)
	root.add_child(barrel)
	Items.cyl(barrel, 0.32, 0.32, 0.95, Vector3.ZERO, Color(0.20, 0.34, 0.65))
	Items.cyl(barrel, 0.33, 0.33, 0.045, Vector3(0,  0.22, 0), Color(0.14, 0.24, 0.52))
	Items.cyl(barrel, 0.33, 0.33, 0.045, Vector3(0, -0.22, 0), Color(0.14, 0.24, 0.52))
	_shape(barrel, Vector3(0.65, 0.95, 0.65), Vector3.ZERO)
	return {
		"oil":       Vector3(-10.5, 0.54, -4.5),
		"methanol":  Vector3(-11.5, 1.14, -7.5),
		"methanol2": Vector3(-11.0, 1.14, -7.5),
		"catalyst":  Vector3(-11.5, 1.74, -7.5),
		"catalyst2": Vector3(-11.0, 1.74, -7.5),
	}
