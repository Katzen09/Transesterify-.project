extends CharacterBody3D
# First-person player: mouse look, hands, carrying items (RIGHT HAND ONLY), K3 gear state, head-ragdoll flop.

const Items := preload("res://scripts/items.gd")
const SPEED := 3.8
const SENS := 0.0025
const EYE := 1.6
const PPE_ITEMS := ["goggles", "gloves", "mask", "apron", "shoes"]

# Right-hand positions
const REST_R  := Vector3( 0.28, -0.32, -0.45)
const HOLD_R  := Vector3( 0.22, -0.26, -0.52)
# Left hand stays at rest regardless of carry state
const REST_L  := Vector3(-0.28, -0.32, -0.45)

var ppe := {"goggles": false, "gloves": false, "mask": false, "apron": false, "shoes": false}
var frozen := false
var dizzy_time := 0.0
var hands_burnt := false
var held: RigidBody3D = null
var ragdoll_body: RigidBody3D = null
var cam: Camera3D
var hold: Node3D        # parented to cam, offset right of centre
var hands: Node3D

var _ray: RayCast3D
var _col: CollisionShape3D
var _pitch := 0.0
var _bob := 0.0
var _hl: Node3D
var _hr: Node3D
var _hand_mat: StandardMaterial3D


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1 | 2
	_col = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.7
	_col.shape = cap
	_col.position.y = 0.85
	add_child(_col)

	cam = Camera3D.new()
	cam.position = Vector3(0, EYE, 0)
	cam.fov = 75
	cam.near = 0.03
	add_child(cam)
	cam.current = true

	_ray = RayCast3D.new()
	_ray.target_position = Vector3(0, 0, -2.6)
	_ray.collision_mask = 1 | 2
	_ray.add_exception(self)
	cam.add_child(_ray)

	hands = Node3D.new()
	cam.add_child(hands)
	_hand_mat = Items.mat(Color(0.9, 0.72, 0.58))
	_hr = _make_hand()
	_hl = _make_hand()
	_hr.position = REST_R
	_hl.position = REST_L
	hands.add_child(_hr)
	hands.add_child(_hl)

	# Hold node sits at right-hand side so the item appears in the right hand
	hold = Node3D.new()
	hold.position = Vector3(0.22, -0.26, -0.52)
	cam.add_child(hold)
	refresh()


func _make_hand() -> Node3D:
	var h := Node3D.new()
	# Sleeve
	Items.box(h, Vector3(0.09, 0.09, 0.45), Vector3(0, 0, 0.27), Color(0.88, 0.88, 0.85))
	# Palm + fingers
	var parts: Array = []
	parts.append(Items.box(h, Vector3(0.10, 0.05, 0.11), Vector3(0, 0, -0.03), Color.WHITE))
	for i in 4:
		parts.append(Items.box(h, Vector3(0.021, 0.025, 0.07), Vector3(-0.04 + i * 0.027, 0, -0.12), Color.WHITE))
	# Thumb
	parts.append(Items.box(h, Vector3(0.03, 0.025, 0.06), Vector3(0.065, -0.005, -0.06), Color.WHITE))
	for p in parts:
		p.material_override = _hand_mat
	return h


# Update glove/skin colour. Call after PPE or burn state changes.
func refresh() -> void:
	if ppe["gloves"]:
		_hand_mat.albedo_color = Color(0.25, 0.75, 0.35)
	elif hands_burnt:
		_hand_mat.albedo_color = Color(0.85, 0.2, 0.15)
	else:
		_hand_mat.albedo_color = Color(0.9, 0.72, 0.58)


func toggle(item: String) -> void:
	ppe[item] = not ppe[item]
	refresh()


func equip_all() -> void:
	for k in ppe:
		ppe[k] = true
	refresh()


func strip_all() -> void:
	for k in ppe:
		ppe[k] = false
	refresh()


func knock_off() -> void:
	var on: Array = []
	for k in ppe:
		if ppe[k]:
			on.append(k)
	if on.size() > 0:
		ppe[on.pick_random()] = false
		refresh()


func missing(required: Array) -> Array:
	var out: Array = []
	for item in required:
		if not ppe[item]:
			out.append(item)
	return out


func target() -> Object:
	_ray.force_raycast_update()
	if _ray.is_colliding():
		return _ray.get_collider()
	return null


# ---------- Carrying (RIGHT HAND ONLY) ----------

func pick_up(rb: RigidBody3D) -> void:
	if held != null:
		return                       # one hand: already carrying something
	held = rb
	rb.freeze = true
	rb.collision_layer = 0
	rb.collision_mask = 0
	rb.reparent(hold, false)
	var h: float = rb.get_meta("h", 0.3)
	hold.rotation = Vector3.ZERO
	rb.position = Vector3(0, -h * 0.5, 0)
	rb.rotation = Vector3.ZERO


func drop(force := 0.8) -> void:
	if held == null:
		return
	var rb := held
	held = null
	var gt := rb.global_transform
	rb.reparent(get_parent(), false)
	rb.global_transform = gt
	rb.collision_layer = 2
	rb.collision_mask = 1 | 2 | 4
	rb.freeze = false
	rb.linear_velocity = -cam.global_transform.basis.z * force + Vector3.UP * 0.4
	rb.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))


# ---------- Movement ----------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not frozen:
		rotate_y(-event.relative.x * SENS)
		_pitch = clampf(_pitch - event.relative.y * SENS, -1.4, 1.4)
		cam.rotation.x = _pitch


func _physics_process(delta: float) -> void:
	if frozen:
		return
	var inp := Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		inp.z -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		inp.z += 1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		inp.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		inp.x += 1.0
	inp = inp.normalized()
	if dizzy_time > 0.0:
		dizzy_time -= delta
		inp = inp.rotated(Vector3.UP, sin(Time.get_ticks_msec() / 200.0) * 0.8)
	var dir := global_transform.basis * inp
	velocity.x = dir.x * SPEED
	velocity.z = dir.z * SPEED
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= 20.0 * delta
	move_and_slide()


func _process(delta: float) -> void:
	if frozen:
		return
	var moving := Vector2(velocity.x, velocity.z).length() > 0.5
	if moving:
		_bob += delta * 9.0
	var bob_y: float = sin(_bob) * 0.025 if moving else 0.0
	cam.position.y = lerpf(cam.position.y, EYE + bob_y, 0.3)
	var roll := 0.0
	if dizzy_time > 0.0:
		roll = sin(Time.get_ticks_msec() / 400.0) * 0.07
	cam.rotation.z = lerpf(cam.rotation.z, roll, 0.1)

	var holding := held != null
	var k := minf(1.0, 10.0 * delta)

	# Right hand: animates between REST and HOLD
	_hr.position = _hr.position.lerp(HOLD_R if holding else REST_R, k)
	_hr.rotation_degrees.y = lerpf(_hr.rotation_degrees.y, 18.0 if holding else 5.0, k)
	# Right-hand hold node follows the same target so the item is centred on the hand
	hold.position = hold.position.lerp(HOLD_R + Vector3(0, 0.02, -0.04), k)

	# Left hand: always at rest, never involved in carrying
	_hl.position = _hl.position.lerp(REST_L, k)
	_hl.rotation_degrees.y = lerpf(_hl.rotation_degrees.y, -5.0, k)


# Ragdoll: the camera rides a physics sphere that tumbles, then you get back up.
func flop(duration := 2.4) -> void:
	if frozen:
		return
	frozen = true
	drop(1.0)
	hands.visible = false
	_col.set_deferred("disabled", true)
	var rb := RigidBody3D.new()
	rb.collision_layer = 8
	rb.collision_mask = 1 | 2
	var c := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.25
	c.shape = s
	rb.add_child(c)
	rb.linear_damp = 0.5
	rb.angular_damp = 3.0
	get_parent().add_child(rb)
	rb.global_position = cam.global_position
	cam.reparent(rb, true)
	cam.make_current()
	rb.apply_central_impulse(Vector3(randf_range(-1.5, 1.5), 2.0, randf_range(-1.5, 1.5)))
	rb.apply_torque_impulse(Vector3(randf_range(-0.5, 0.5), randf_range(-0.3, 0.3), randf_range(-0.5, 0.5)))
	ragdoll_body = rb
	await get_tree().create_timer(duration).timeout
	var p := rb.global_position
	cam.reparent(self, false)
	cam.position = Vector3(0, EYE, 0)
	_pitch = 0.0
	cam.rotation = Vector3.ZERO
	cam.make_current()
	ragdoll_body = null
	rb.queue_free()
	hands.visible = true
	global_position = Vector3(clampf(p.x, -6.3, 6.3), 0.1, clampf(p.z, -3.4, 4.4))
	_col.set_deferred("disabled", false)
	frozen = false
