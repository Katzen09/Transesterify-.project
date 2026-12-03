extends RefCounted
# Detailed low-poly props (built from primitives) and small mesh helpers.

const NAMES := {
	"oil_dirty": "used oil bucket", "bucket_empty": "empty bucket",
	"oil_clean": "filtered oil jug", "jug_empty": "empty jug",
	"methanol": "methanol bottle", "bottle_empty": "empty bottle",
	"catalyst": "catalyst (NaOH) tub", "catalyst_empty": "empty tub",
	"methoxide": "methoxide flask", "flask_empty": "empty flask",
	"biodiesel_crude": "crude biodiesel jug", "jar_full": "jar of biodiesel",
	"stool": "stool", "duck": "rubber duck", "cardbox": "cardboard box",
}


static func nice(kind: String) -> String:
	return NAMES.get(kind, kind)


static func mat(c: Color, alpha := 1.0, emit := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c.r, c.g, c.b, alpha)
	m.roughness = 0.85
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	return m


static func box(parent: Node, size: Vector3, pos: Vector3, c: Color, alpha := 1.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = pos
	m.material_override = mat(c, alpha)
	parent.add_child(m)
	return m


static func cyl(parent: Node, r_top: float, r_bot: float, h: float, pos: Vector3, c: Color, alpha := 1.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = 16
	cm.rings = 1
	m.mesh = cm
	m.position = pos
	m.material_override = mat(c, alpha)
	parent.add_child(m)
	return m


static func ball(parent: Node, r: float, pos: Vector3, c: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 14
	s.rings = 8
	m.mesh = s
	m.position = pos
	m.material_override = mat(c)
	parent.add_child(m)
	return m


static func ring(parent: Node, r_in: float, r_out: float, pos: Vector3, rot_deg: Vector3, c: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = r_in
	t.outer_radius = r_out
	t.rings = 20
	t.ring_segments = 8
	m.mesh = t
	m.position = pos
	m.rotation_degrees = rot_deg
	m.material_override = mat(c)
	parent.add_child(m)
	return m


static func tag(parent: Node, text: String, pos: Vector3, px := 0.0018, c := Color.BLACK) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = 48
	l.pixel_size = px
	l.modulate = c
	l.position = pos
	parent.add_child(l)
	return l


# A liquid is a unit cylinder scaled to fill a range [lo, hi] (0..1) of a container.
static func liquid(parent: Node, r: float, base: float, h: float, xz: Vector2, c: Color) -> MeshInstance3D:
	var m := cyl(parent, r, r, 1.0, Vector3(xz.x, base, xz.y), c, 0.85)
	m.set_meta("base", base)
	m.set_meta("h", h)
	m.visible = false
	return m


static func set_liquid(m: MeshInstance3D, lo: float, hi: float, c := Color(0, 0, 0, 0)) -> void:
	if hi - lo <= 0.001:
		m.visible = false
		return
	m.visible = true
	var base: float = m.get_meta("base")
	var h: float = m.get_meta("h")
	m.scale = Vector3(1, (hi - lo) * h, 1)
	m.position.y = base + (lo + hi) * 0.5 * h
	if c.a > 0.0:
		var mm := m.material_override as StandardMaterial3D
		mm.albedo_color = Color(c.r, c.g, c.b, 0.85)


# ---------- Item bodies ----------

static func _body(kind: String, size: Vector3, h: float, mass := 1.0) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.set_meta("item", true)
	rb.set_meta("kind", kind)
	rb.set_meta("h", h)
	rb.collision_layer = 2
	rb.collision_mask = 1 | 2 | 4
	rb.mass = mass
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	pm.bounce = 0.1
	rb.physics_material_override = pm
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = size
	cs.shape = bx
	cs.position.y = size.y / 2.0
	rb.add_child(cs)
	rb.add_to_group("items")
	return rb


static func make(kind: String, col := Color(1.0, 0.78, 0.1)) -> RigidBody3D:
	var rb: RigidBody3D
	match kind:
		"oil_dirty":    rb = _bucket(true)
		"bucket_empty": rb = _bucket(false)
		"oil_clean":    rb = _jug(Color(0.95, 0.72, 0.15), "oil_clean",       true,  "OIL")
		"jug_empty":    rb = _jug(Color(0.95, 0.72, 0.15), "jug_empty",       false, "OIL")
		"biodiesel_crude": rb = _jug(Color(0.6, 0.38, 0.1), "biodiesel_crude", true,  "CRUDE")
		"methanol":     rb = _bottle(true)
		"bottle_empty": rb = _bottle(false)
		"catalyst":     rb = _tub(true)
		"catalyst_empty": rb = _tub(false)
		"methoxide":    rb = _flask(true)
		"flask_empty":  rb = _flask(false)
		"jar_full":     rb = _jar(col)
		"stool":        rb = _stool()
		"duck":         rb = _duck()
		"cardbox":      rb = _cardbox()
		_: rb = _bucket(false)
	return rb


# ------------------------------------------------------------------ bucket
static func _bucket(filled: bool) -> RigidBody3D:
	var rb := _body("oil_dirty" if filled else "bucket_empty", Vector3(0.42, 0.36, 0.42), 0.36)

	# Main body — slightly tapered
	cyl(rb, 0.21, 0.165, 0.36, Vector3(0, 0.18, 0), Color(0.22, 0.38, 0.58))
	# Rim band
	cyl(rb, 0.225, 0.225, 0.028, Vector3(0, 0.352, 0), Color(0.18, 0.30, 0.50))
	# Bottom band
	cyl(rb, 0.17, 0.17, 0.018, Vector3(0, 0.009, 0), Color(0.18, 0.30, 0.50))
	# Reinforcing rib in the middle
	cyl(rb, 0.215, 0.215, 0.018, Vector3(0, 0.185, 0), Color(0.18, 0.30, 0.50))
	# Carry handle (arc represented as two angled boxes)
	var hc := Color(0.58, 0.60, 0.65)
	var hl := box(rb, Vector3(0.028, 0.18, 0.028), Vector3(-0.14, 0.44, 0), hc)
	hl.rotation_degrees.z = 25
	var hr := box(rb, Vector3(0.028, 0.18, 0.028), Vector3( 0.14, 0.44, 0), hc)
	hr.rotation_degrees.z = -25
	box(rb, Vector3(0.32, 0.028, 0.028), Vector3(0, 0.56, 0), hc)
	# Handle attachment rings
	ring(rb, 0.014, 0.022, Vector3(-0.21, 0.355, 0), Vector3(0, 0, 90), hc)
	ring(rb, 0.014, 0.022, Vector3( 0.21, 0.355, 0), Vector3(0, 0, 90), hc)
	# Label panel + text
	box(rb, Vector3(0.22, 0.12, 0.007), Vector3(0, 0.17, 0.195), Color(0.96, 0.93, 0.82))
	tag(rb, "USED OIL", Vector3(0, 0.17, 0.202), 0.0016)
	# Small warning diamond on label
	var warn := box(rb, Vector3(0.045, 0.045, 0.004), Vector3(0, 0.235, 0.197), Color(0.9, 0.2, 0.1))
	warn.rotation_degrees.z = 45

	if filled:
		# Liquid surface with floating gunk
		cyl(rb, 0.195, 0.195, 0.014, Vector3(0, 0.302, 0), Color(0.22, 0.14, 0.05))
		# Oily chunks
		for _i in 5:
			var ang := randf_range(0, TAU)
			var dist := randf_range(0.0, 0.14)
			var sz := randf_range(0.025, 0.055)
			box(rb, Vector3(sz, 0.012, sz * 0.8),
				Vector3(cos(ang) * dist, 0.31, sin(ang) * dist),
				Color(randf_range(0.28, 0.42), randf_range(0.16, 0.26), randf_range(0.04, 0.12)))
	return rb


# ------------------------------------------------------------------ jug
static func _jug(c: Color, kind: String, filled: bool, label: String) -> RigidBody3D:
	var rb := _body(kind, Vector3(0.28, 0.42, 0.28), 0.42)
	var a := 0.65 if filled else 0.3

	# Body (rectangular-ish HDPE style — stack of boxes)
	box(rb, Vector3(0.22, 0.26, 0.20), Vector3(0, 0.13, 0), c, a)
	# Shoulder taper
	box(rb, Vector3(0.18, 0.08, 0.16), Vector3(0, 0.30, 0), c, a)
	# Neck
	cyl(rb, 0.044, 0.044, 0.055, Vector3(0, 0.37, 0), c, a)
	# Cap
	cyl(rb, 0.055, 0.055, 0.032, Vector3(0, 0.40, 0), Color(0.75, 0.15, 0.1))
	# Cap ridges
	for i in 6:
		var ang := i * TAU / 6.0
		box(rb, Vector3(0.007, 0.028, 0.012), Vector3(cos(ang) * 0.056, 0.40, sin(ang) * 0.056), Color(0.6, 0.1, 0.08))
	# Side handle
	var hcol := c.lightened(0.15)
	ring(rb, 0.038, 0.058, Vector3(0.135, 0.22, 0), Vector3(0, 0, 90), hcol)
	# Base indentation detail
	cyl(rb, 0.095, 0.095, 0.012, Vector3(0, 0.006, 0), c.darkened(0.15), a)
	# Recycle symbol corner marks
	for sx in [-0.09, 0.09]:
		box(rb, Vector3(0.02, 0.02, 0.003), Vector3(sx, 0.04, 0.102), Color(0.5, 0.5, 0.5))
	# Label
	box(rb, Vector3(0.17, 0.14, 0.006), Vector3(0, 0.14, 0.104), Color(0.96, 0.93, 0.82))
	tag(rb, label, Vector3(0, 0.14, 0.111), 0.0018)

	# Content indicator strip on side
	var strip_c := c.darkened(0.3) if filled else Color(0.4, 0.4, 0.4)
	box(rb, Vector3(0.012, 0.18 if filled else 0.02, 0.006), Vector3(-0.113, 0.13, 0.102), strip_c, 0.9)
	return rb


# ------------------------------------------------------------------ bottle
static func _bottle(filled: bool) -> RigidBody3D:
	var rb := _body("methanol" if filled else "bottle_empty", Vector3(0.20, 0.46, 0.20), 0.46)
	var glass := Color(0.72, 0.88, 0.96)

	# Base (slight flare)
	cyl(rb, 0.088, 0.096, 0.04, Vector3(0, 0.02, 0), glass, 0.38)
	# Main body
	cyl(rb, 0.088, 0.088, 0.26, Vector3(0, 0.15, 0), glass, 0.38)
	# Shoulder
	cyl(rb, 0.034, 0.088, 0.065, Vector3(0, 0.313, 0), glass, 0.38)
	# Neck
	cyl(rb, 0.034, 0.034, 0.065, Vector3(0, 0.378, 0), glass, 0.38)
	# Thread ridges on neck (3 tiny rings)
	for i in 3:
		ring(rb, 0.030, 0.038, Vector3(0, 0.355 + i * 0.016, 0), Vector3(0, 0, 0), Color(0.5, 0.65, 0.78))
	# Cap
	cyl(rb, 0.044, 0.044, 0.038, Vector3(0, 0.428, 0), Color(0.82, 0.14, 0.1))
	# Cap knurling (4 ribs)
	for i in 4:
		var ang := i * TAU / 4.0
		box(rb, Vector3(0.007, 0.034, 0.008), Vector3(cos(ang) * 0.044, 0.428, sin(ang) * 0.044), Color(0.65, 0.1, 0.08))
	# Liquid (if filled)
	if filled:
		cyl(rb, 0.078, 0.078, 0.22, Vector3(0, 0.12, 0), Color(0.82, 0.93, 1.0), 0.72)
		# Slight meniscus line
		cyl(rb, 0.080, 0.080, 0.008, Vector3(0, 0.235, 0), Color(0.6, 0.78, 0.92), 0.6)
	# Main label
	box(rb, Vector3(0.14, 0.15, 0.006), Vector3(0, 0.155, 0.090), Color(1.0, 0.86, 0.1))
	tag(rb, "METHANOL", Vector3(0, 0.145, 0.095), 0.0014)
	# Flammable triangle icon on label
	var tri := box(rb, Vector3(0.038, 0.038, 0.004), Vector3(0, 0.218, 0.093), Color(0.85, 0.1, 0.05))
	tri.rotation_degrees.z = 45
	# Back barcode strip
	box(rb, Vector3(0.10, 0.06, 0.004), Vector3(0, 0.08, -0.090), Color(0.88, 0.88, 0.88))
	for bi in 8:
		box(rb, Vector3(0.007, 0.05, 0.003), Vector3(-0.038 + bi * 0.011, 0.08, -0.093), Color(0.1, 0.1, 0.1))
	return rb


# ------------------------------------------------------------------ tub
static func _tub(filled: bool) -> RigidBody3D:
	var rb := _body("catalyst" if filled else "catalyst_empty", Vector3(0.26, 0.29, 0.26), 0.29)

	# Main body — white HDPE tub
	cyl(rb, 0.115, 0.108, 0.22, Vector3(0, 0.11, 0), Color(0.96, 0.96, 0.96), 0.7)
	# Bottom disk
	cyl(rb, 0.108, 0.108, 0.012, Vector3(0, 0.006, 0), Color(0.88, 0.88, 0.88))
	# Lid
	cyl(rb, 0.122, 0.122, 0.048, Vector3(0, 0.244, 0), Color(0.15, 0.32, 0.82))
	# Lid rim
	ring(rb, 0.112, 0.128, Vector3(0, 0.244, 0), Vector3(0, 0, 0), Color(0.1, 0.22, 0.65))
	# Lid handle
	box(rb, Vector3(0.07, 0.03, 0.028), Vector3(0, 0.274, 0), Color(0.1, 0.22, 0.65))
	# Side ridges (structural)
	for i in 3:
		ring(rb, 0.108, 0.120, Vector3(0, 0.055 + i * 0.065, 0), Vector3(0, 0, 0), Color(0.82, 0.82, 0.82))
	# Powder inside
	if filled:
		cyl(rb, 0.098, 0.098, 0.14, Vector3(0, 0.08, 0), Color(0.97, 0.97, 0.97))
		# Clump on top
		ball(rb, 0.038, Vector3(0.04, 0.165, 0.03), Color(0.95, 0.95, 0.95))
		ball(rb, 0.028, Vector3(-0.03, 0.162, -0.02), Color(0.93, 0.93, 0.93))
	# Label
	box(rb, Vector3(0.17, 0.11, 0.006), Vector3(0, 0.11, 0.117), Color(0.2, 0.40, 0.88))
	tag(rb, "NaOH\nCAUSTIC", Vector3(0, 0.11, 0.123), 0.0014, Color.WHITE)
	# Hazard diamond
	var haz := box(rb, Vector3(0.028, 0.028, 0.004), Vector3(0, 0.185, 0.118), Color(0.9, 0.3, 0.05))
	haz.rotation_degrees.z = 45
	# Back serial strip
	box(rb, Vector3(0.12, 0.04, 0.004), Vector3(0, 0.055, -0.117), Color(0.75, 0.75, 0.75))
	return rb


# ------------------------------------------------------------------ flask
static func _flask(filled: bool) -> RigidBody3D:
	var rb := _body("methoxide" if filled else "flask_empty", Vector3(0.27, 0.34, 0.27), 0.34)
	var glass := Color(0.86, 0.91, 0.96)

	# Round-bottom flask body
	ball(rb, 0.118, Vector3(0, 0.118, 0), glass)
	# Flask ball overlay (extra rim)
	ring(rb, 0.105, 0.120, Vector3(0, 0.188, 0), Vector3(0, 0, 0), glass)
	# Short shoulder
	cyl(rb, 0.038, 0.100, 0.055, Vector3(0, 0.248, 0), glass, 0.4)
	# Neck
	cyl(rb, 0.038, 0.038, 0.095, Vector3(0, 0.300, 0), glass, 0.4)
	# Ground-glass joint marks (two rings)
	ring(rb, 0.034, 0.042, Vector3(0, 0.285, 0), Vector3(0, 0, 0), Color(0.6, 0.65, 0.72))
	ring(rb, 0.034, 0.042, Vector3(0, 0.305, 0), Vector3(0, 0, 0), Color(0.6, 0.65, 0.72))
	# Stopper
	cyl(rb, 0.044, 0.044, 0.028, Vector3(0, 0.352, 0), Color(0.22, 0.17, 0.12))
	# Stopper grip lines
	for i in 4:
		var ang := i * TAU / 4.0
		box(rb, Vector3(0.007, 0.024, 0.008), Vector3(cos(ang) * 0.044, 0.352, sin(ang) * 0.044), Color(0.15, 0.1, 0.08))

	if filled:
		# Pink methoxide solution
		ball(rb, 0.108, Vector3(0, 0.118, 0), Color(0.95, 0.68, 0.80))
		cyl(rb, 0.034, 0.090, 0.050, Vector3(0, 0.248, 0), Color(0.95, 0.68, 0.80), 0.85)
		cyl(rb, 0.034, 0.034, 0.055, Vector3(0, 0.282, 0), Color(0.95, 0.68, 0.80), 0.85)

	# Graduated scale marks on body
	for i in 5:
		var yy := 0.06 + i * 0.022
		box(rb, Vector3(0.012 if i % 2 == 0 else 0.007, 0.004, 0.003),
			Vector3(0.108, yy, 0.0), Color(0.3, 0.3, 0.3))
	tag(rb, "CH₃ONa", Vector3(0, 0.08, 0.108), 0.0013)
	return rb


# ------------------------------------------------------------------ jar
static func _jar(c: Color) -> RigidBody3D:
	var rb := _body("jar_full", Vector3(0.17, 0.20, 0.17), 0.20)

	# Body — mason jar style
	cyl(rb, 0.078, 0.072, 0.14, Vector3(0, 0.07, 0), Color(0.90, 0.95, 1.0), 0.38)
	# Mouth ring (wider than body)
	cyl(rb, 0.080, 0.080, 0.018, Vector3(0, 0.146, 0), Color(0.82, 0.88, 0.95), 0.38)
	# Lid band
	cyl(rb, 0.088, 0.088, 0.024, Vector3(0, 0.168, 0), Color(0.82, 0.68, 0.18))
	# Lid flat top
	cyl(rb, 0.080, 0.080, 0.012, Vector3(0, 0.183, 0), Color(0.75, 0.62, 0.15))
	# Embossed mason-jar lines on body (5 vertical ribs)
	for i in 5:
		var ang := i * TAU / 5.0
		var rc := Color(0.80, 0.86, 0.94)
		box(rb, Vector3(0.006, 0.12, 0.006), Vector3(cos(ang) * 0.078, 0.07, sin(ang) * 0.078), rc, 0.3)
	# Liquid content
	cyl(rb, 0.070, 0.064, 0.11, Vector3(0, 0.067, 0), c, 0.92)
	# Label
	box(rb, Vector3(0.10, 0.065, 0.005), Vector3(0, 0.065, 0.079), Color(0.96, 0.93, 0.82))
	tag(rb, "B100", Vector3(0, 0.065, 0.083), 0.0012)
	return rb


# ------------------------------------------------------------------ stool
static func _stool() -> RigidBody3D:
	var rb := _body("stool", Vector3(0.5, 0.65, 0.5), 0.65, 2.0)
	var wood := Color(0.68, 0.48, 0.28)
	var dark := Color(0.32, 0.26, 0.22)

	# Seat disk
	cyl(rb, 0.255, 0.255, 0.055, Vector3(0, 0.605, 0), wood)
	# Seat beveled edge
	cyl(rb, 0.265, 0.255, 0.018, Vector3(0, 0.573, 0), wood.darkened(0.12))
	# Seat top detail groove
	ring(rb, 0.195, 0.215, Vector3(0, 0.634, 0), Vector3(0, 0, 0), wood.darkened(0.08))
	# Legs (3-legged stool)
	for i in 3:
		var ang := i * TAU / 3.0
		var lx := sin(ang) * 0.17
		var lz := cos(ang) * 0.17
		cyl(rb, 0.026, 0.026, 0.60, Vector3(lx, 0.3, lz), dark)
		# Foot cap
		cyl(rb, 0.034, 0.034, 0.018, Vector3(lx, 0.009, lz), Color(0.15, 0.12, 0.10))
	# Cross braces (between legs)
	for i in 3:
		var a1 := i * TAU / 3.0
		var a2 := (i + 1) * TAU / 3.0
		var p1 := Vector3(sin(a1) * 0.14, 0.22, cos(a1) * 0.14)
		var p2 := Vector3(sin(a2) * 0.14, 0.22, cos(a2) * 0.14)
		var mid := (p1 + p2) * 0.5
		var diff := p2 - p1
		var brace := box(rb, Vector3(diff.length(), 0.020, 0.020), mid, dark)
		brace.rotation.y = -atan2(diff.z, diff.x)
	return rb


# ------------------------------------------------------------------ duck
static func _duck() -> RigidBody3D:
	var rb := _body("duck", Vector3(0.22, 0.28, 0.26), 0.28, 0.3)
	var yel := Color(1.0, 0.86, 0.1)
	var yel_d := Color(0.90, 0.72, 0.08)

	# Body — slightly oval
	ball(rb, 0.105, Vector3(0, 0.105, 0), yel)
	# Tail bump
	ball(rb, 0.055, Vector3(0, 0.115, 0.095), yel_d)
	# Head
	ball(rb, 0.065, Vector3(0, 0.218, -0.055), yel)
	# Beak — two halves
	box(rb, Vector3(0.054, 0.018, 0.048), Vector3(0, 0.215, -0.126), Color(1.0, 0.52, 0.1))
	box(rb, Vector3(0.048, 0.012, 0.042), Vector3(0, 0.205, -0.123), Color(0.88, 0.42, 0.08))
	# Eyes
	ball(rb, 0.013, Vector3( 0.032, 0.235, -0.100), Color.BLACK)
	ball(rb, 0.013, Vector3(-0.032, 0.235, -0.100), Color.BLACK)
	# Eye glint
	ball(rb, 0.004, Vector3( 0.035, 0.238, -0.111), Color.WHITE)
	ball(rb, 0.004, Vector3(-0.035, 0.238, -0.111), Color.WHITE)
	# Wing bumps
	ball(rb, 0.065, Vector3( 0.098, 0.115, 0.01), yel_d)
	ball(rb, 0.065, Vector3(-0.098, 0.115, 0.01), yel_d)
	return rb


# ------------------------------------------------------------------ cardboard box
static func _cardbox() -> RigidBody3D:
	var rb := _body("cardbox", Vector3(0.42, 0.32, 0.42), 0.32, 1.0)
	var card := Color(0.76, 0.60, 0.40)
	var card_d := Color(0.62, 0.48, 0.30)

	# Main body
	box(rb, Vector3(0.42, 0.28, 0.42), Vector3(0, 0.14, 0), card)
	# Tape strip on top (crossed)
	box(rb, Vector3(0.42, 0.014, 0.055), Vector3(0, 0.282, 0), Color(0.88, 0.80, 0.55))
	box(rb, Vector3(0.055, 0.014, 0.42), Vector3(0, 0.282, 0), Color(0.88, 0.80, 0.55))
	# Corner reinforcement strips (fold lines)
	for sx in [-1, 1]:
		box(rb, Vector3(0.018, 0.28, 0.42), Vector3(sx * 0.201, 0.14, 0), card_d)
		box(rb, Vector3(0.42, 0.28, 0.018), Vector3(0, 0.14, sx * 0.201), card_d)
	# Side labels
	box(rb, Vector3(0.22, 0.14, 0.006), Vector3(0, 0.12, 0.213), Color(0.95, 0.90, 0.75))
	box(rb, Vector3(0.22, 0.14, 0.006), Vector3(0, 0.12, -0.213), Color(0.95, 0.90, 0.75))
	# Arrow pointing up on each face
	for sz in [0.215, -0.215]:
		var arr := box(rb, Vector3(0.055, 0.075, 0.004), Vector3(0, 0.14, sz), Color(0.3, 0.3, 0.3))
		var tip := box(rb, Vector3(0.045, 0.045, 0.004), Vector3(0, 0.198, sz), Color(0.3, 0.3, 0.3))
		tip.rotation_degrees.z = 45
	return rb
