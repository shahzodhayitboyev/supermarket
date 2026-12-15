class_name Player
extends CharacterBody3D

const SPEED := 3.3
const EYE_H := 1.5

var model: Character3D
var cam_yaw := 0.0
var cam_pitch := 0.0
var joy := Vector2.ZERO
var blocked := false
var yaw_node: Node3D
var pitch_node: Node3D
var camera: Camera3D
var carried_box: Node3D = null
var hold_point: Node3D
var rmb := false
var mouse_look := false
var busy := false
var face_yaw := 0.0
var face_t := 0.0
var _held_prev: Node3D = null

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.25
	cap.height = 1.6
	cs.shape = cap
	cs.position.y = 0.8
	add_child(cs)
	model = Character3D.new()
	add_child(model)
	model.setup(0)
	# Birinchi shaxs: o'z tanamiz kameraga ko'rinmaydi (2-qatlam), boshqalarga ko'rinadi
	for m in model.meshes:
		(m as MeshInstance3D).layers = 2
	yaw_node = Node3D.new()
	yaw_node.position.y = EYE_H
	add_child(yaw_node)
	pitch_node = Node3D.new()
	yaw_node.add_child(pitch_node)
	camera = Camera3D.new()
	camera.fov = 75.0
	camera.near = 0.04
	camera.far = 35.0
	camera.cull_mask = 0xFFFFD
	pitch_node.add_child(camera)
	camera.current = true
	hold_point = Node3D.new()
	hold_point.position = Vector3(0, 1.0, 0.4)
	model.add_child(hold_point)
	_apply_cam()

func _apply_cam() -> void:
	cam_pitch = clampf(cam_pitch, -1.45, 1.45)
	yaw_node.rotation.y = cam_yaw
	pitch_node.rotation.x = cam_pitch

func look(d: Vector2) -> void:
	cam_yaw -= d.x * 0.006
	cam_pitch -= d.y * 0.005
	_apply_cam()

func _set_mouse_look(on: bool) -> void:
	mouse_look = on
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			rmb = event.pressed
	elif event is InputEventMouseMotion and (rmb or mouse_look) and not blocked:
		look(event.relative)
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB:
		_set_mouse_look(not mouse_look)

func _physics_process(delta: float) -> void:
	if mouse_look and blocked:
		_set_mouse_look(false)
	var dir := Vector2.ZERO
	if not blocked and not busy:
		dir = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if joy.length() > 0.05:
			dir = joy
		if Input.is_key_pressed(KEY_LEFT):
			cam_yaw += delta * 1.8
		if Input.is_key_pressed(KEY_RIGHT):
			cam_yaw -= delta * 1.8
		if Input.is_key_pressed(KEY_UP):
			cam_pitch += delta * 1.2
		if Input.is_key_pressed(KEY_DOWN):
			cam_pitch -= delta * 1.2
		_apply_cam()
	var basis_y := Basis(Vector3.UP, cam_yaw)
	var wish := basis_y * Vector3(dir.x, 0, dir.y)
	var sp := SPEED * minf(1.0, dir.length())
	if wish.length() > 0.01:
		wish = wish.normalized()
		velocity.x = wish.x * sp
		velocity.z = wish.z * sp
	else:
		velocity.x = move_toward(velocity.x, 0, 20 * delta)
		velocity.z = move_toward(velocity.z, 0, 20 * delta)
	# Tana doim qaragan tomonga qaraydi (boshqa o'yinchilar to'g'ri ko'rishi uchun)
	if face_t > 0.0:
		face_t -= delta
		model.rotation.y = lerp_angle(model.rotation.y, face_yaw, minf(1.0, delta * 9.0))
	else:
		model.rotation.y = lerp_angle(model.rotation.y, cam_yaw + PI, minf(1.0, delta * 14.0))
	velocity.y = -2.0
	move_and_slide()
	global_position.y = 0.0
	model.carrying = carried_box != null
	model.animate(delta, Vector2(velocity.x, velocity.z).length())
	if carried_box != null:
		hold_point.position = model.hands_mid() - Vector3(0, 0.075, 0)
	_update_held_label()

# Qo'ldagi qutining yozuvi ko'z oldida turib qolmasligi uchun yashiriladi
func _update_held_label() -> void:
	if carried_box != _held_prev:
		if is_instance_valid(_held_prev):
			for c in _held_prev.get_children():
				if c is Label3D:
					c.visible = true
		_held_prev = carried_box
	if carried_box != null:
		for c in carried_box.get_children():
			if c is Label3D:
				c.visible = false

func face(yaw: float, secs := 1.5) -> void:
	face_yaw = yaw
	face_t = secs
