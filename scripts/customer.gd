class_name Customer
extends Node3D

var game
var model: Character3D
var path: Array = []
var speed := 1.5
var state := "enter"
var plan: Array = []
var plan_i := 0
var cart := {}
var wait := 0.0
var cur_node := "F"
var bubble: Label3D
var bubble_t := 0.0
var pay_cash := true
var missed := 0
var face_to := 0.0
var is_moving := false
var patience := 0.0
var in_queue := false
var cur_p := -1
var pick_left := 0
var unload_items: Array = []

func setup(g, outfit: int) -> void:
	game = g
	model = Character3D.new()
	add_child(model)
	model.setup(outfit)
	model.cull_offscreen = true
	speed = randf_range(1.25, 1.7)
	var ids := [0, 1, 2, 3, 4, 5, 6, 7]
	ids.shuffle()
	var n := randi_range(1, 3)
	for i in range(n):
		plan.append({"p": ids[i], "q": randi_range(1, 2)})
	pay_cash = randf() < 0.6
	model.show_carry("basket", [])
	model.action_event.connect(_on_event)
	face_to = PI
	bubble = Label3D.new()
	bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bubble.font_size = 40
	bubble.pixel_size = 0.005
	bubble.outline_size = 12
	bubble.position = Vector3(0, 2.1, 0)
	bubble.no_depth_test = true
	bubble.visible = false
	add_child(bubble)
	global_position = Vector3(1.0, 0, 4.6)
	path = [Vector3(1.0, 0, 3.0), game.nav.pos["F"]]
	cur_node = "F"
	state = "enter"

func say(t: String, secs := 2.5) -> void:
	bubble.text = t
	bubble.visible = true
	bubble_t = secs

func go_to_node(id: String) -> void:
	for p in game.nav.route(cur_node, id):
		path.append(p)
	cur_node = id

func next_target() -> void:
	if plan_i >= plan.size():
		_finish_shopping()
		return
	var p: int = plan[plan_i]["p"]
	var prod: Dictionary = Data.PRODUCTS[p]
	var nid: String = game.nav.node_for(prod["sx"], prod["gz"])
	go_to_node(nid)
	path.append(Vector3(prod["sx"], 0, prod["gz"]))
	state = "to_shelf"

func _finish_shopping() -> void:
	if cart.is_empty():
		say("Hech narsa yo'q ekan...", 3.0)
		model.show_carry("none")
		leave()
		game.rate(-1)
		return
	if game.queue.size() >= 4:
		state = "wait_queue"
		wait = 1.0
		patience = 0.0
		return
	join_queue()

func join_queue() -> void:
	go_to_node("F")
	path.append(Vector3(1.0, 0, 2.55))
	var idx: int = game.queue.size()
	game.queue.append(self)
	in_queue = true
	path.append(game.slot_pos(idx))
	state = "to_queue"
	face_to = -PI / 2.0

func leave() -> void:
	if state == "leave":
		return
	state = "leave"
	var from := global_position
	path.clear()
	if in_queue or from.z > 2.3:
		path.append(Vector3(-0.85, 0, 3.0))
		path.append(Vector3(-0.85, 0, 4.8))
	else:
		go_to_node("F")
		path.append(Vector3(1.0, 0, 3.0))
		path.append(Vector3(1.0, 0, 4.8))

func _process(delta: float) -> void:
	if bubble_t > 0.0:
		bubble_t -= delta
		if bubble_t <= 0.0:
			bubble.visible = false
	is_moving = false
	if state == "queue" and path.is_empty():
		var idx: int = game.queue.find(self)
		if idx >= 0:
			var tp: Vector3 = game.slot_pos(idx)
			if global_position.distance_to(tp) > 0.05:
				path = [tp]
	if not path.is_empty():
		var tgt: Vector3 = path[0]
		var d := tgt - global_position
		d.y = 0
		var step := speed * delta
		if d.length() <= step:
			global_position = Vector3(tgt.x, 0, tgt.z)
			path.pop_front()
		else:
			global_position += d.normalized() * step
			model.rotation.y = lerp_angle(model.rotation.y, atan2(d.x, d.z), minf(1.0, delta * 10.0))
			is_moving = true
	elif state != "leave" and state != "enter":
		model.rotation.y = lerp_angle(model.rotation.y, face_to, minf(1.0, delta * 7.0))
	model.animate(delta, speed if is_moving else 0.0)
	if path.is_empty():
		match state:
			"enter":
				next_target()
			"to_shelf":
				state = "picking"
				wait = 0.45
				cur_p = plan[plan_i]["p"]
				pick_left = plan[plan_i]["q"]
				var sx: float = Data.PRODUCTS[cur_p]["sx"]
				face_to = PI / 2.0 if sx < Data.PRODUCTS[cur_p]["gx"] else -PI / 2.0
			"picking":
				_picking(delta)
			"unloading":
				_unloading()
			"wait_queue":
				wait -= delta
				patience += delta
				if wait <= 0.0:
					wait = 1.0
					if game.queue.size() < 4:
						join_queue()
					elif patience > 20.0:
						say("Navbat uzun, ketdim!", 3.0)
						game.rate(-1)
						leave()
			"to_queue":
				state = "queue"
			"leave":
				game.customer_gone(self)
				queue_free()

# ------------------------------------------------ olish / kassa harakatlari
func _picking(delta: float) -> void:
	if model.is_acting():
		return
	wait -= delta
	if wait > 0.0:
		return
	if pick_left > 0:
		if game.stock[cur_p] <= 0:
			missed += 1
			say("%s tugabdi!" % Data.PRODUCTS[cur_p]["name"], 2.5)
			model.play("shrug", 1.3)
			pick_left = 0
		else:
			pick_left -= 1
			model.play("pick", 1.7, {"color": Data.PRODUCTS[cur_p]["color"]})
	else:
		plan_i += 1
		next_target()

func _unloading() -> void:
	if model.is_acting():
		return
	if unload_items.size() > 0:
		cur_p = unload_items.pop_front()
		model.play("unload", 0.95, {"color": Data.PRODUCTS[cur_p]["color"], "size": Vector3(0.12, 0.12, 0.12)})
	else:
		state = "checkout"
		game.unload_done()

func _on_event(ev: String) -> void:
	if state == "picking":
		if ev == "grab":
			var got: int = game.take_from_shelf(cur_p, 1)
			if got > 0:
				cart[cur_p] = int(cart.get(cur_p, 0)) + 1
			else:
				model.act_arg.erase("color")
				missed += 1
		elif ev == "release" and model.act_arg.has("color"):
			model.carry_add(Data.PRODUCTS[cur_p]["color"])
	elif state == "unloading":
		if ev == "grab":
			model.carry_pop()
		elif ev == "release":
			game.counter_item_placed(cur_p)

func begin_unload(items: Array) -> void:
	state = "unloading"
	unload_items = items.duplicate()
	face_to = -PI / 2.0

func start_pay(is_cash: bool) -> void:
	var col := Color(0.4, 0.8, 0.45) if is_cash else Color(0.25, 0.45, 0.9)
	var sz := Vector3(0.14, 0.01, 0.07) if is_cash else Vector3(0.085, 0.008, 0.055)
	if model.act == "pay":
		model.act_arg["color"] = col
		model.act_arg["size"] = sz
		return
	model.play("pay", 1.0, {"color": col, "size": sz, "hold": true})

func finish_checkout(cash_back: bool) -> void:
	var colors: Array = []
	for p in cart.keys():
		for k in range(int(cart[p])):
			colors.append(Data.PRODUCTS[p]["color"])
	model.show_carry("bag", colors)
	var col := Color(0.4, 0.8, 0.45) if cash_back else Color(0.25, 0.45, 0.9)
	var sz := Vector3(0.12, 0.01, 0.06) if cash_back else Vector3(0.085, 0.008, 0.055)
	model.play("receive", 0.9, {"color": col, "size": sz})

func leave_happy() -> void:
	leave()
	model.play("wave", 1.5)
