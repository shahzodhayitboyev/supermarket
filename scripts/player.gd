class_name Player
extends CharacterBody3D

const SPEED := 3.3

var model: Character3D
var cam_yaw := 0.0
var cam_pitch := -0.28
var joy := Vector2.ZERO
var blocked := false
var yaw_node: Node3D
var pitch_node: Node3D
var arm: SpringArm3D
var camera: Camera3D
var carried_box: Node3D = null
var hold_point: Node3D
var rmb := false
var busy := false
var face_yaw := 0.0
var face_t := 0.0

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.28
	cap.height = 1.7
	cs.shape = cap
	cs.position.y = 0.85
	add_child(cs)
	model = Character3D.new()
	add_child(model)
	model.setup(0)
	yaw_node = Node3D.new()
	yaw_node.position.y = 1.45
	add_child(yaw_node)
	yaw_node.top_level = false
	pitch_node = Node3D.new()
	yaw_node.add_child(pitch_node)
	arm = SpringArm3D.new()
	arm.spring_length = 3.0
	arm.margin = 0.2
	arm.collision_mask = 1
	var sh := SphereShape3D.new()
	sh.radius = 0.2
	arm.shape = sh
	pitch_node.add_child(arm)
	camera = Camera3D.new()
	camera.fov = 70.0
	camera.near = 0.05
	camera.far = 60.0
	arm.add_child(camera)
	arm.add_excluded_object(get_rid())
	camera.current = true
	hold_point = Node3D.new()
	hold_point.position = Vector3(0, 1.08, 0.4)
	model.add_child(hold_point)
	_apply_cam()

func _apply_cam() -> void:
	cam_pitch = clampf(cam_pitch, -1.2, 0.35)
	yaw_node.rotation.y = cam_yaw
	pitch_node.rotation.x = cam_pitch

func look(d: Vector2) -> void:
	cam_yaw -= d.x * 0.006
	cam_pitch -= d.y * 0.005
	_apply_cam()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			rmb = event.pressed
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			arm.spring_length = clampf(arm.spring_length - 0.25, 1.5, 5.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			arm.spring_length = clampf(arm.spring_length + 0.25, 1.5, 5.0)
	elif event is InputEventMouseMotion and rmb:
		look(event.relative)

func _physics_process(delta: float) -> void:
	var dir := Vector2.ZERO
	if not blocked and not busy:
		dir = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if joy.length() > 0.05:
			dir = joy
		if Input.is_key_pressed(KEY_LEFT):
			cam_yaw += delta * 1.8
		if Input.is_key_pressed(KEY_RIGHT):
			cam_yaw -= delta * 1.8
		_apply_cam()
	var basis_y := Basis(Vector3.UP, cam_yaw)
	var wish := basis_y * Vector3(dir.x, 0, dir.y)
	var sp := SPEED * minf(1.0, dir.length())
	if wish.length() > 0.01:
		wish = wish.normalized()
		velocity.x = wish.x * sp
		velocity.z = wish.z * sp
		var target := atan2(wish.x, wish.z)
		model.rotation.y = lerp_angle(model.rotation.y, target, minf(1.0, delta * 12.0))
	else:
		velocity.x = move_toward(velocity.x, 0, 20 * delta)
		velocity.z = move_toward(velocity.z, 0, 20 * delta)
		if face_t > 0.0:
			face_t -= delta
			model.rotation.y = lerp_angle(model.rotation.y, face_yaw, minf(1.0, delta * 9.0))
	velocity.y = -2.0
	move_and_slide()
	global_position.y = 0.0
	model.carrying = carried_box != null
	model.animate(delta, Vector2(velocity.x, velocity.z).length())
	if carried_box != null:
		hold_point.position = model.hands_mid() - Vector3(0, 0.075, 0)

func face(yaw: float, secs := 1.5) -> void:
	face_yaw = yaw
	face_t = secs
