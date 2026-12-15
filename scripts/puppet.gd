class_name NetPuppet
extends Node3D
# Tarmoq orqali kelgan o'yinchi yoki mijozning ko'rinishi (siljish yumshoq interpolyatsiya qilinadi).

var model: Character3D
var hold: Node3D
var held: Node3D = null
var tpos := Vector3.ZERO
var tyaw := 0.0
var spd := 0.0
var tag: Label3D
var bubble: Label3D
var bubble_t := 0.0
var carry_sig := ""
var first := true

func init(outfit: int, label := "") -> void:
	model = Character3D.new()
	add_child(model)
	model.setup(outfit)
	model.cull_offscreen = true
	hold = Node3D.new()
	model.add_child(hold)
	if label != "":
		tag = Label3D.new()
		tag.text = label
		tag.font_size = 40
		tag.pixel_size = 0.004
		tag.outline_size = 12
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.position = Vector3(0, 2.05, 0)
		tag.modulate = Color(0.6, 0.9, 1.0)
		add_child(tag)
	bubble = Label3D.new()
	bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bubble.font_size = 40
	bubble.pixel_size = 0.005
	bubble.outline_size = 12
	bubble.position = Vector3(0, 2.1, 0) if tag == null else Vector3(0, 2.4, 0)
	bubble.no_depth_test = true
	bubble.visible = false
	add_child(bubble)

func set_target(x: float, z: float, yaw: float, speed: float) -> void:
	tpos = Vector3(x, 0.0, z)
	tyaw = yaw
	spd = speed
	if first:
		first = false
		global_position = tpos
		model.rotation.y = yaw

func set_bubble(t: String) -> void:
	if t == "":
		bubble.visible = false
		return
	bubble.text = t
	bubble.visible = true

func set_held(box: Node3D) -> void:
	if held != null and is_instance_valid(held):
		held.queue_free()
	held = box
	if box != null:
		hold.add_child(box)
		box.position = Vector3(0, -0.1, 0)

func _process(delta: float) -> void:
	if model == null:
		return
	var k := minf(1.0, delta * 12.0)
	global_position = global_position.lerp(tpos, k)
	model.rotation.y = lerp_angle(model.rotation.y, tyaw, k)
	model.carrying = held != null
	model.animate(delta, spd)
	if held != null:
		hold.position = model.hands_mid() - Vector3(0, 0.075, 0)
