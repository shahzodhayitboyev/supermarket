extends Node3D

const COUNTER_POS := Vector3(-2.0, 0.0, 2.55)
const CASHIER_POS := Vector3(-2.85, 0.0, 2.55)
const PC_POS := Vector3(-3.55, 0.0, 1.95)
const DELIVERY_POS := Vector3(2.9, 0.0, 2.45)

var nav := Nav.new()
var player: Player
var ui: GameUI
var money := 150000
var rating := 4.0
var rating_count := 8
var served := 0
var stock: Array = []
var queue: Array = []
var customers: Array = []
var interactables: Array = []
var orders: Array = []
var boxes: Array = []
var gondola_labels: Array = []
var spawn_t := 3.0
var save_t := 0.0
var outfit_counter := 0
var sfx_players := {}
var checkout := {}
var counter_items: Array = []
var register_label: Label3D
var best: Dictionary = {}
var handover_t := 0.0
var pending_box: Node3D = null
var pending_place := -1
var cube_slot := 0
var scan_cubes: Array = []
# --- tarmoq (ko'p o'yinchi)
var is_client := false
var net_on := false
var next_box_id := 1
var carried := {}        # host: peer_id -> {"p", "n"} (boshqa o'yinchilar qo'lidagi quti)
var remote_state := {}   # host: peer_id -> [x, z, yaw, speed]
var puppets := {}        # boshqa o'yinchilar: peer_id -> NetPuppet
var cust_puppets := {}   # client: mijoz id -> NetPuppet
var box_nodes := {}      # client: quti id -> Node3D
var client_pending := 0
var client_queue := 0
var net_t := 0.0
var snap_t := 0.0
var upgrades: Array = [0, 0, 0]   # do'kon yaxshilashlari darajasi

func _ready() -> void:
	randomize()
	net_on = Net.active
	is_client = net_on and not Net.is_host
	if Net.new_game and not is_client:
		if FileAccess.file_exists("user://save.json"):
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://save.json"))
	Net.new_game = false
	for i in range(Data.PRODUCTS.size()):
		stock.append(10)
	if not is_client:
		_load_game()
		Prog.set_stars(rating)
	_build_world()
	_build_props()
	player = Player.new()
	add_child(player)
	var start_idx := Net.my_index() if net_on else 0
	if start_idx == 0:
		player.position = Vector3(-2.2, 0.0, 1.2)
	else:
		var k := start_idx - 1
		player.position = Vector3(-1.2 + 0.6 * (k % 5), 0.0, 1.9 + 0.5 * (k / 5))
	Prog.leveled_up.connect(_on_level_up)
	player.cam_yaw = 0.0
	if net_on:
		player.model.apply_outfit(Net.my_outfit())
	player.model.action_event.connect(_on_player_event)
	ui = GameUI.new()
	add_child(ui)
	ui.setup(self)
	for n in ["beep", "cash", "error", "pop"]:
		var ap := AudioStreamPlayer.new()
		ap.stream = load("res://audio/%s.wav" % n)
		add_child(ap)
		sfx_players[n] = ap
	_build_interactables()
	_refresh_labels()
	if is_client:
		ui.toast("Xonaga qo'shildingiz! Siz omborchisiz: zakaz bering, qutilarni javonga qo'ying.", Color(0.7, 1, 0.7), 5.0)
	elif net_on:
		ui.toast("Xona ochildi! Siz kassirsiz, hamkasblar omborchi bo'lib yordam beradi.", Color(0.7, 1, 0.7), 5.0)
	else:
		ui.toast("Xush kelibsiz! Mijozlarni kuting. Javonlar to'ldirilgan.", Color(0.7, 1, 0.7), 4.0)
	if net_on:
		Net.game = self
		Net.peer_left.connect(_on_peer_left)
		Net.host_lost.connect(_on_host_lost)

func delivery_time() -> float:
	return Data.DELIVERY_TIME * (1.0 - 0.12 * float(upgrades[0]))

# XP berish: host o'zining XP sini to'g'ridan-to'g'ri oladi, boshqalarga RPC yuboradi
func _award(peer: int, n: int) -> void:
	if peer == 1 or not net_on:
		Prog.add_xp(n)
	else:
		Net.rpc_id(peer, "_cl_xp", n)

func _on_level_up(lv: int) -> void:
	if ui == null:
		return
	if not is_client:
		money += lv * 5000
		ui.toast("LEVEL UP! Daraja %d  (+%s mukofot)" % [lv, Data.money(lv * 5000)], Color(1, 0.9, 0.3), 4.0)
	else:
		ui.toast("LEVEL UP! Daraja %d" % lv, Color(1, 0.9, 0.3), 4.0)
	sfx("cash")

func _exit_tree() -> void:
	if Prog.leveled_up.is_connected(_on_level_up):
		Prog.leveled_up.disconnect(_on_level_up)

# ---------------- Klan yordami (scripts/aid.gd bilan ishlaydi)
func aid_pay(amount: int) -> void:
	money = maxi(0, money - amount)
	sfx("cash")
	_save_game()

func aid_refund(amount: int) -> void:
	money += amount
	_save_game()

func aid_reward(bonus: int, xp: int) -> void:
	money += bonus
	Prog.add_xp(xp)
	_save_game()

func aid_deliver(p: int, n: int) -> void:
	orders.append({"p": p, "n": n, "t": 3.0})
	if ui != null and ui.order_panel.visible:
		ui._refresh_order()

# ---------------- ADMIN (faqat admin email bilan kirgan akkaunt)
func admin_money(n: int) -> void:
	if not FB.is_admin() or is_client:
		return
	money = maxi(0, money + n)
	sfx("cash")
	_save_game()

func admin_stock(p: int, q: int) -> void:
	if not FB.is_admin() or is_client or p < 0 or p >= stock.size():
		return
	stock[p] = maxi(0, stock[p] + q)
	_refresh_labels()
	sfx("pop")
	_save_game()

func admin_boxes(p: int, n: int) -> void:
	if not FB.is_admin() or is_client:
		return
	aid_deliver(p, n)

func buy_upgrade(i: int) -> void:
	if is_client:
		Net.rpc_id(1, "_srv_upgrade", i)
		return
	_do_upgrade(1, i)

func net_upgrade(peer: int, i: int) -> void:
	_do_upgrade(peer, i)

func _do_upgrade(peer: int, i: int) -> void:
	if i < 0 or i >= Data.UPGRADES.size():
		return
	var lv: int = int(upgrades[i])
	if lv >= int(Data.UPGRADES[i]["max"]):
		_toast_peer(peer, "Bu yaxshilash maksimal darajada!", Color(1, 0.8, 0.4))
		return
	var cost := Data.upgrade_cost(i, lv)
	if money < cost:
		_toast_peer(peer, "Pul yetmaydi! Kerak: %s" % Data.money(cost), Color(1, 0.5, 0.4))
		sfx("error")
		return
	money -= cost
	upgrades[i] = lv + 1
	sfx("cash")
	_toast_all("%s yaxshilandi: %d-daraja" % [Data.UPGRADES[i]["name"], lv + 1], Color(0.6, 1, 0.8), 3.5)
	_award(peer, 25)
	_save_game()
	if ui.order_panel.visible:
		ui._refresh_order()

func sfx(n: String) -> void:
	if sfx_players.has(n):
		sfx_players[n].play()

# ------------------------------------------------ Dunyo
func _build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.75, 0.95)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 1, 1)
	env.ambient_light_energy = 0.5
	# Ranglar oqarib ketmasligi uchun: yorug'lik kamaytirildi, to'yinganlik/kontrast oshirildi
	env.adjustment_enabled = true
	env.adjustment_brightness = 0.96
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 1.3
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60, 30, 0)
	sun.light_energy = 0.4
	add_child(sun)
	# Yengil grafika: 6 ta emas, 4 ta chiroq
	for x in [-1.8, 1.8]:
		for z in [-1.3, 1.3]:
			var ol := OmniLight3D.new()
			ol.position = Vector3(x, 2.4, z)
			ol.omni_range = 6.5
			ol.light_energy = 0.7
			add_child(ol)
	var scn: PackedScene = load("res://models/supermarket/scene.gltf")
	if scn:
		var shop := scn.instantiate()
		add_child(shop)
		# Uzoqdagi mayda buyumlar (mahsulot, savat va h.k.) chizilmaydi; katta devor/pol doim chiziladi
		for mi in shop.find_children("*", "MeshInstance3D", true, false):
			var m: MeshInstance3D = mi
			if m.get_aabb().size.length() < 3.0:
				m.visibility_range_end = 9.0
	# Qattiq jismlar
	_box_body(Vector3(0, -0.5, 0), Vector3(14, 1.0, 14))
	_box_body(Vector3(-4.15, 1.5, 0), Vector3(0.3, 3, 8))
	_box_body(Vector3(3.95, 1.5, 0), Vector3(0.3, 3, 8))
	_box_body(Vector3(0, 1.5, -3.9), Vector3(8.4, 3, 0.3))
	_box_body(Vector3(-2.9, 1.5, 3.3), Vector3(3.2, 3, 0.3))
	_box_body(Vector3(2.7, 1.5, 3.3), Vector3(3.2, 3, 0.3))
	_box_body(Vector3(-0.07, 1.5, 3.15), Vector3(2.7, 3, 0.2))
	for p in Data.PRODUCTS:
		_box_body(Vector3(p["gx"], 0.6, p["gz"]), Vector3(0.7, 1.2, 1.55))
	_box_body(Vector3(0.2, 0.55, -2.68), Vector3(5.6, 1.1, 0.65))
	_box_body(Vector3(COUNTER_POS.x, 0.5, COUNTER_POS.z + 0.15), Vector3(0.7, 1.0, 1.2))
	_box_body(Vector3(PC_POS.x - 0.1, 0.4, PC_POS.z), Vector3(0.7, 0.8, 1.3))

func _box_body(center: Vector3, size: Vector3) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	sb.add_child(cs)
	sb.position = center
	add_child(sb)
	return sb

func _mat(c: Color, rough := 0.7, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

func _mesh_box(size: Vector3, pos: Vector3, mat: Material, parent: Node = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	(parent if parent != null else self).add_child(mi)
	return mi

func _floor_ring(pos: Vector3, col: Color) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.32
	cm.bottom_radius = 0.32
	cm.height = 0.01
	cm.radial_segments = 24
	cm.rings = 1
	mi.mesh = cm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(col.r, col.g, col.b, 0.55)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = m
	mi.position = pos
	add_child(mi)

func _label3d(text: String, pos: Vector3, size := 48, billboard := true) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.0025
	l.outline_size = 12
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.visibility_range_end = 5.0
	l.position = pos
	if billboard:
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = false
	add_child(l)
	return l

func _build_props() -> void:
	# Kassa peshtaxtasi
	var c := COUNTER_POS
	_mesh_box(Vector3(0.7, 0.95, 1.2), Vector3(c.x, 0.475, c.z + 0.15), _mat(Color(0.2, 0.25, 0.35), 0.5))
	_mesh_box(Vector3(0.74, 0.05, 1.24), Vector3(c.x, 0.97, c.z + 0.15), _mat(Color(0.85, 0.85, 0.88), 0.3, 0.3))
	# Kassa apparati va monitor
	_mesh_box(Vector3(0.28, 0.12, 0.3), Vector3(c.x - 0.18, 1.04, c.z + 0.6), _mat(Color(0.1, 0.1, 0.12)))
	var scr := _mesh_box(Vector3(0.3, 0.2, 0.03), Vector3(c.x - 0.18, 1.2, c.z + 0.6), _mat(Color(0.1, 0.5, 0.35), 0.2))
	scr.rotation_degrees = Vector3(0, 90, -10)
	register_label = _label3d("KASSA\n0 so'm", Vector3(c.x - 0.3, 1.55, c.z + 0.6), 40)
	register_label.modulate = Color(0.6, 1, 0.7)
	# Kompyuter stoli
	var pc := PC_POS
	_mesh_box(Vector3(0.7, 0.05, 1.3), Vector3(pc.x - 0.1, 0.8, pc.z), _mat(Color(0.5, 0.35, 0.2)))
	for dz in [-0.55, 0.55]:
		_mesh_box(Vector3(0.6, 0.78, 0.06), Vector3(pc.x - 0.1, 0.39, pc.z + dz), _mat(Color(0.4, 0.28, 0.16)))
	var mon := _mesh_box(Vector3(0.04, 0.38, 0.6), Vector3(pc.x - 0.25, 1.08, pc.z), _mat(Color(0.05, 0.1, 0.2), 0.2))
	mon.rotation_degrees = Vector3(0, 0, 0)
	var sm := _mat(Color(0.2, 0.55, 1.0), 0.2)
	sm.emission_enabled = true
	sm.emission = Color(0.1, 0.35, 0.8)
	_mesh_box(Vector3(0.01, 0.32, 0.52), Vector3(pc.x - 0.225, 1.08, pc.z), sm)
	_label3d("ZAKAZ KOMPYUTERI", Vector3(pc.x, 1.6, pc.z), 40)
	# Pol belgilari: qayerda turib amal qilish kerakligi ko'rinadi
	_floor_ring(Vector3(-3.0, 0.02, 1.95), Color(0.3, 0.6, 1.0))
	_floor_ring(Vector3(CASHIER_POS.x, 0.02, CASHIER_POS.z), Color(0.3, 0.9, 0.4))
	# Yetkazib berish zonasi
	_mesh_box(Vector3(1.4, 0.02, 1.1), Vector3(DELIVERY_POS.x, 0.01, DELIVERY_POS.z), _mat(Color(0.95, 0.8, 0.1), 0.9))
	_label3d("YETKAZIB BERISH", Vector3(DELIVERY_POS.x, 1.2, DELIVERY_POS.z + 0.5), 40)
	# Javon yozuvlari
	for i in range(Data.PRODUCTS.size()):
		var p: Dictionary = Data.PRODUCTS[i]
		var l := _label3d("", Vector3(p["gx"], 1.45, p["gz"]), 44)
		gondola_labels.append(l)
	# Ko'rgazma figurasi (yuborgan "shirt" modeli)
	var fscn: PackedScene = load("res://models/figure.glb")
	if fscn:
		var f := fscn.instantiate()
		f.position = Vector3(-3.6, 0.95, 3.0)
		f.rotation_degrees = Vector3(0, 150, 0)
		f.scale = Vector3(0.95, 0.95, 0.95)
		add_child(f)
		var fm := StandardMaterial3D.new()
		fm.albedo_texture = load("res://models/figure_tex.png")
		fm.uv1_scale = Vector3(15.9056, 16.0028, 1.0)
		fm.uv1_offset = Vector3(3.55641e-05, 2.00272e-05, 0.0)
		fm.cull_mode = BaseMaterial3D.CULL_DISABLED
		fm.roughness = 0.9
		for mi in f.find_children("*", "MeshInstance3D", true, false):
			mi.material_override = fm
		_box_body(Vector3(-3.6, 0.95, 3.0), Vector3(0.6, 1.9, 0.5))
		_label3d("Ko'rgazma", Vector3(-3.6, 2.15, 3.0), 36)

func _refresh_labels() -> void:
	for i in range(Data.PRODUCTS.size()):
		var p: Dictionary = Data.PRODUCTS[i]
		var l: Label3D = gondola_labels[i]
		l.text = "%s\n%d ta - %s" % [p["name"], stock[i], Data.money(p["price"])]
		l.modulate = Color(1, 0.3, 0.25) if stock[i] <= 0 else (Color(1, 0.85, 0.2) if stock[i] <= 3 else Color(0.55, 1, 0.6))

# ------------------------------------------------ Interaktivlar
func _add_inter(pos: Vector3, r: float, prompt: Callable, act: Callable) -> void:
	interactables.append({"pos": pos, "r": r, "prompt": prompt, "act": act})

func _build_interactables() -> void:
	for i in range(Data.PRODUCTS.size()):
		var p: Dictionary = Data.PRODUCTS[i]
		_add_inter(Vector3(p["gx"], 0, p["gz"]), 1.9, _prompt_gondola.bind(i), _place_box.bind(i))
	_add_inter(Vector3(-3.0, 0, 1.95), 1.5, _prompt_pc, _act_pc)
	_add_inter(CASHIER_POS, 1.5, _prompt_cashier, _act_cashier)

func _prompt_gondola(idx: int) -> String:
	if player.carried_box != null:
		var info: Dictionary = player.carried_box.get_meta("info")
		if info["p"] == idx:
			return "[E] Javonga qo'yish: %s x%d" % [Data.PRODUCTS[idx]["name"], info["n"]]
	return ""

func _prompt_pc() -> String:
	if player.carried_box != null:
		return ""
	return "[E] Kompyuter - zakaz berish"

func _act_pc() -> void:
	ui.open_order()

func _prompt_cashier() -> String:
	if checkout.is_empty():
		return ""
	if checkout["phase"] == "unload" or checkout["phase"] == "handover":
		return ""
	if checkout["phase"] == "scan":
		return "[E] Skanerlash (%d/%d)" % [checkout["scanned"], checkout["items"].size()]
	return "[E] To'lovni ochish"

func _act_cashier() -> void:
	if checkout.is_empty():
		return
	if checkout["phase"] == "unload" or checkout["phase"] == "handover":
		return
	player.face(PI / 2.0)
	if checkout["phase"] == "scan":
		_scan()
	else:
		_open_pay()

func _find_best() -> void:
	best = {}
	var pp := player.global_position
	var bd := 1e9
	for it in interactables:
		var d: float = Vector2(pp.x - it["pos"].x, pp.z - it["pos"].z).length()
		if d < it["r"] and d < bd:
			var t: String = it["prompt"].call()
			if t != "":
				bd = d
				best = {"text": t, "act": it["act"]}
	if player.carried_box == null:
		for b in boxes:
			var node: Node3D = b
			var d2 := Vector2(pp.x - node.global_position.x, pp.z - node.global_position.z).length()
			if d2 < 1.3 and d2 < bd:
				bd = d2
				var info: Dictionary = node.get_meta("info")
				best = {"text": "[E] Qutini olish: %s x%d" % [Data.PRODUCTS[info["p"]]["name"], info["n"]], "act": _pick_box.bind(node)}

# ------------------------------------------------ Qutilar / zakaz
func _make_box_node(p: int, n: int) -> Node3D:
	var box := Node3D.new()
	box.set_meta("info", {"p": p, "n": n})
	_mesh_box(Vector3(0.5, 0.35, 0.4), Vector3(0, 0.175, 0), _mat(Color(0.7, 0.52, 0.3), 0.9), box)
	_mesh_box(Vector3(0.52, 0.04, 0.12), Vector3(0, 0.355, 0), _mat(Data.PRODUCTS[p]["color"], 0.9), box)
	var l := Label3D.new()
	l.text = "%s x%d" % [Data.PRODUCTS[p]["name"], n]
	l.font_size = 40
	l.pixel_size = 0.0025
	l.outline_size = 10
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.visibility_range_end = 4.0
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = Vector3(0, 0.5, 0)
	box.add_child(l)
	return box

func _spawn_box(p: int, n: int, pos: Vector3) -> void:
	var box := _make_box_node(p, n)
	box.set_meta("id", next_box_id)
	next_box_id += 1
	add_child(box)
	box.position = pos
	boxes.append(box)

func _pick_box(box: Node3D) -> void:
	if player.carried_box != null or player.busy:
		return
	pending_box = box
	player.busy = true
	player.face(atan2(box.global_position.x - player.global_position.x, box.global_position.z - player.global_position.z), 1.2)
	player.model.play("lift", 1.0)

func _attach_box(box: Node3D) -> void:
	boxes.erase(box)
	box.get_parent().remove_child(box)
	player.hold_point.add_child(box)
	box.position = Vector3(0, -0.1, 0)
	box.rotation = Vector3.ZERO
	player.carried_box = box
	sfx("pop")

func _on_player_event(ev: String) -> void:
	if ev == "grab" and pending_box != null:
		if is_instance_valid(pending_box) and pending_box.get_parent() != null and player.carried_box == null:
			if is_client:
				Net.rpc_id(1, "_srv_pick", int(pending_box.get_meta("id", -1)))
			else:
				_attach_box(pending_box)
		pending_box = null
	elif ev == "release" and pending_place >= 0:
		_finish_place(pending_place)
		pending_place = -1
	elif ev == "done_lift" or ev == "done_place":
		player.busy = false
	elif ev == "grab" and not scan_cubes.is_empty():
		for old in scan_cubes:
			if is_instance_valid(old):
				old.queue_free()
		scan_cubes.clear()
	elif ev == "scan":
		sfx("beep")

func _drop_box() -> void:
	var box: Node3D = player.carried_box
	if box == null:
		return
	if is_client:
		Net.rpc_id(1, "_srv_drop")
		return
	player.hold_point.remove_child(box)
	add_child(box)
	var fwd := player.model.global_transform.basis.z
	fwd.y = 0
	box.global_position = player.global_position + fwd.normalized() * 0.8
	box.global_position.y = 0.0
	box.rotation = Vector3.ZERO
	boxes.append(box)
	player.carried_box = null
	sfx("pop")

func _place_box(i: int) -> void:
	var box: Node3D = player.carried_box
	if box == null or player.busy:
		return
	var info: Dictionary = box.get_meta("info")
	if info["p"] != i:
		ui.toast("Bu javon boshqa mahsulot uchun!", Color(1, 0.5, 0.4))
		sfx("error")
		return
	var gp := Vector3(Data.PRODUCTS[i]["gx"], 0, Data.PRODUCTS[i]["gz"])
	player.face(atan2(gp.x - player.global_position.x, gp.z - player.global_position.z), 1.2)
	player.busy = true
	pending_place = i
	player.model.play("place", 0.9)

func _finish_place(i: int) -> void:
	var box: Node3D = player.carried_box
	if box == null:
		return
	if is_client:
		Net.rpc_id(1, "_srv_place", i)
		return
	var info: Dictionary = box.get_meta("info")
	stock[i] += info["n"]
	player.carried_box = null
	box.queue_free()
	_refresh_labels()
	sfx("pop")
	_award(1, 4)
	ui.toast("%s javonga qo'yildi (+%d)" % [Data.PRODUCTS[i]["name"], info["n"]], Color(0.7, 1, 0.7))

func place_order(p: int, n: int) -> void:
	if is_client:
		Net.rpc_id(1, "_srv_order", p, n)
		return
	var cost: int = Data.PRODUCTS[p]["cost"] * Data.BOX_SIZE * n
	if money < cost:
		ui.toast("Pul yetmaydi!", Color(1, 0.5, 0.4))
		sfx("error")
		ui.offer_aid(p, n)
		return
	money -= cost
	orders.append({"p": p, "n": n, "t": delivery_time()})
	sfx("cash")
	ui.toast("Buyurtma qabul qilindi: %s x%d quti" % [Data.PRODUCTS[p]["name"], n], Color(0.7, 0.9, 1))
	ui._refresh_order()

func queue_len() -> int:
	return client_queue if is_client else queue.size()

func pending_orders() -> int:
	if is_client:
		return client_pending
	var s := 0
	for o in orders:
		s += o["n"]
	return s

func _process_orders(delta: float) -> void:
	for o in orders.duplicate():
		o["t"] -= delta
		if o["t"] <= 0.0:
			orders.erase(o)
			for k in range(o["n"]):
				var slot := boxes.size() % 6
				var pos := Vector3(DELIVERY_POS.x - 0.45 + (slot % 3) * 0.45, 0, DELIVERY_POS.z - 0.25 + (slot / 3) * 0.5)
				_spawn_box(o["p"], Data.BOX_SIZE, pos)
			_toast_all("Yetkazildi: %s! Sariq zonaga qarang." % Data.PRODUCTS[o["p"]]["name"], Color(1, 0.9, 0.4), 4.0)
			sfx("cash")
			if ui.order_panel.visible:
				ui._refresh_order()

# ------------------------------------------------ Mijozlar
func slot_pos(i: int) -> Vector3:
	return Vector3(-1.25 + 0.65 * i, 0, 2.55)

func take_from_shelf(p: int, q: int) -> int:
	var n := mini(q, stock[p])
	stock[p] -= n
	_refresh_labels()
	return n

func rate(d: int) -> void:
	rating = clampf(rating + d * 0.15, 1.0, 5.0)
	if not is_client:
		Prog.set_stars(rating)

func customer_gone(c: Customer) -> void:
	customers.erase(c)
	queue.erase(c)

func _spawn_customer() -> void:
	var c := Customer.new()
	add_child(c)
	c.setup(self, outfit_counter)
	outfit_counter += 1
	customers.append(c)

# ------------------------------------------------ Kassa
func _start_checkout(c: Customer) -> void:
	var items: Array = []
	var total := 0
	var lines: Array = []
	for p in c.cart.keys():
		var q: int = c.cart[p]
		for k in range(q):
			items.append(p)
		var sub: int = q * Data.PRODUCTS[p]["price"]
		total += sub
		lines.append("%s x%d = %s" % [Data.PRODUCTS[p]["name"], q, Data.money(sub)])
	checkout = {"cust": c, "items": items, "scanned": 0, "total": total, "phase": "unload", "is_cash": c.pay_cash, "given": 0, "lines": lines, "mistake": false, "running": 0, "placed": 0}
	checkout["given"] = _cash_given(total)
	c.say("Salom! Hisoblab bering.", 3.0)
	c.begin_unload(items)
	register_label.text = "KASSA\nMijoz tovarlarni qo'yyapti..."
	ui.toast("Mijoz keldi! Tovarlarni qo'ygach [E] bilan skanerlang.", Color(0.7, 0.9, 1), 3.0)

# mijoz tovarni peshtaxtaga qo'ydi
func counter_item_placed(p: int) -> void:
	if checkout.is_empty():
		return
	var i: int = checkout["placed"]
	checkout["placed"] = i + 1
	var cube := _mesh_box(Vector3(0.15, 0.15, 0.15), Vector3(-1.72 - (i % 3) * 0.13, 1.07, 2.38 + (i / 3) * 0.2), _mat(Data.PRODUCTS[p]["color"], 0.6))
	counter_items.append(cube)
	sfx("pop")

func unload_done() -> void:
	if checkout.is_empty():
		return
	checkout["phase"] = "scan"
	register_label.text = "KASSA\nSkanerlang: 0/%d" % checkout["items"].size()

func _cash_given(total: int) -> int:
	var cands: Array = []
	for u in [1000, 5000, 10000, 50000, 100000]:
		var v: int = int(ceil(total / float(u))) * u
		if not cands.has(v):
			cands.append(v)
	return cands[randi() % cands.size()]

func _scan() -> void:
	var idx: int = checkout["scanned"]
	var p: int = checkout["items"][idx]
	# oldingi, hali tortib olinmagan tovarni yo'q qilamiz
	for old in scan_cubes:
		if is_instance_valid(old):
			old.queue_free()
	scan_cubes.clear()
	if idx < counter_items.size():
		scan_cubes.append(counter_items[idx])
	player.model.play("scan", 0.95, {"color": Data.PRODUCTS[p]["color"], "size": Vector3(0.12, 0.12, 0.12)})
	checkout["scanned"] = idx + 1
	_award(1, 1)
	checkout["running"] += Data.PRODUCTS[p]["price"]
	register_label.text = "KASSA\n%s\n(%d/%d)" % [Data.money(checkout["running"]), checkout["scanned"], checkout["items"].size()]
	if checkout["scanned"] >= checkout["items"].size():
		checkout["phase"] = "pay"
		_open_pay()

func _open_pay() -> void:
	if checkout.is_empty():
		return
	checkout["cust"].start_pay(checkout["is_cash"])
	ui.open_payment({"total": checkout["total"], "lines": checkout["lines"], "is_cash": checkout["is_cash"], "given": checkout["given"]})

func pay_card() -> void:
	if randf() < 0.08:
		ui.toast("Karta rad etildi! Mijoz naqd beradi.", Color(1, 0.6, 0.4), 3.0)
		sfx("error")
		checkout["is_cash"] = true
		checkout["given"] = _cash_given(checkout["total"])
		checkout["cust"].say("Karta ishlamadi, naqd beraman", 3.0)
		_open_pay()
		return
	_finish(checkout["total"], true)

func pay_cash(change: int) -> void:
	var expected: int = checkout["given"] - checkout["total"]
	if change < expected:
		sfx("error")
		ui.toast("Qaytim kam! Mijoz norozi.", Color(1, 0.5, 0.4))
		checkout["cust"].say("Qaytim kam-ku!", 2.5)
		if not checkout["mistake"]:
			checkout["mistake"] = true
			rate(-1)
		return
	var net: int = checkout["given"] - change
	if change > expected:
		ui.toast("Ortiqcha qaytim berdingiz! (-%s)" % Data.money(change - expected), Color(1, 0.7, 0.3), 3.0)
	_finish(net, change == expected)

func _finish(income: int, clean: bool) -> void:
	var c: Customer = checkout["cust"]
	money += income
	if income > 0 and int(upgrades[2]) > 0:
		money += int(income * 0.08 * float(upgrades[2]))
	served += 1
	var happy: bool = clean and not checkout["mistake"]
	_award(1, 10 if happy else 3)
	if happy:
		rate(1)
		c.say("Rahmat!", 2.5)
	else:
		c.say("Xayr...", 2.5)
	sfx("cash")
	ui.close_payment()
	player.face(PI / 2.0)
	var cash: bool = checkout["is_cash"]
	player.model.play("give", 0.9, {"color": Color(0.4, 0.8, 0.45) if cash else Color(0.25, 0.45, 0.9), "size": Vector3(0.12, 0.01, 0.06) if cash else Vector3(0.085, 0.008, 0.055)})
	c.finish_checkout(cash)
	checkout["phase"] = "handover"
	checkout["happy"] = happy
	handover_t = 1.15
	register_label.text = "KASSA\n0 so'm"
	_save_game()

func _end_handover() -> void:
	var c: Customer = checkout["cust"]
	queue.erase(c)
	if is_instance_valid(c):
		if checkout["happy"]:
			c.leave_happy()
		else:
			c.leave()
	for cube in counter_items:
		if is_instance_valid(cube):
			cube.queue_free()
	counter_items.clear()
	checkout = {}

# ------------------------------------------------ Asosiy sikl
func _process(delta: float) -> void:
	if player == null:
		return
	if is_client:
		_client_process(delta)
		return
	_process_orders(delta)
	spawn_t -= delta
	if spawn_t <= 0.0:
		spawn_t = randf_range(9.0, 16.0) * (1.0 - 0.1 * float(upgrades[1]))
		if customers.size() < 7 + int(upgrades[1]):
			_spawn_customer()
	if not checkout.is_empty() and checkout["phase"] == "handover":
		handover_t -= delta
		if handover_t <= 0.0:
			_end_handover()
	if checkout.is_empty() and queue.size() > 0:
		var h: Customer = queue[0]
		if is_instance_valid(h) and h.state == "queue" and h.global_position.distance_to(slot_pos(0)) < 0.12:
			_start_checkout(h)
	_find_best()
	ui.prompt_l.text = best["text"] if not best.is_empty() and not ui.is_blocking() else ""
	ui.update_hud()
	_handle_input()
	save_t += delta
	if save_t > 20.0:
		save_t = 0.0
		_save_game()
	if net_on:
		_host_net_tick(delta)

func _handle_input() -> void:
	if not ui.is_blocking():
		if Input.is_action_just_pressed("interact") and not best.is_empty():
			best["act"].call()
		elif Input.is_action_just_pressed("drop"):
			_drop_box()
	elif Input.is_key_pressed(KEY_ESCAPE):
		ui.close_order()
		ui.close_payment()
		ui.close_aid()
		ui.close_admin()

# ------------------------------------------------ Saqlash
func _save_game() -> void:
	if is_client:
		return
	var f := FileAccess.open("user://save.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"money": money, "stock": stock, "rating": rating, "served": served, "up": upgrades}))

func _load_game() -> void:
	if not FileAccess.file_exists("user://save.json"):
		return
	var f := FileAccess.open("user://save.json", FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) == TYPE_DICTIONARY:
		money = int(d.get("money", money))
		rating = float(d.get("rating", rating))
		served = int(d.get("served", 0))
		var up = d.get("up", [])
		if typeof(up) == TYPE_ARRAY and up.size() == upgrades.size():
			for ui_i in range(up.size()):
				upgrades[ui_i] = int(up[ui_i])
		var s = d.get("stock", [])
		if typeof(s) == TYPE_ARRAY and s.size() == stock.size():
			for i in range(s.size()):
				stock[i] = int(s[i])

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()

# ================================================ KO'P O'YINCHI (tarmoq)
func _toast_all(msg: String, col := Color.WHITE, secs := 2.5) -> void:
	ui.toast(msg, col, secs)
	if net_on and not is_client and Net.players.size() > 1:
		Net.rpc("_cl_toast", msg, col, secs)

func _toast_peer(peer: int, msg: String, col := Color.WHITE, secs := 2.5) -> void:
	if peer == 1:
		ui.toast(msg, col, secs)
	else:
		Net.rpc_id(peer, "_cl_toast", msg, col, secs)

func exit_to_menu() -> void:
	if not is_client:
		_save_game()
	FB.request_profile_sync()
	Net.leave()
	get_tree().change_scene_to_file("res://scenes/menu.tscn")

func _on_host_lost() -> void:
	Net.notice = "Xona egasi o'yindan chiqib ketdi."
	get_tree().change_scene_to_file("res://scenes/menu.tscn")

func _on_peer_left(id: int) -> void:
	remote_state.erase(id)
	carried.erase(id)
	if puppets.has(id):
		var pp = puppets[id]
		puppets.erase(id)
		if is_instance_valid(pp):
			pp.queue_free()
	ui.toast("Hamkasb chiqib ketdi.", Color(1, 0.8, 0.5), 3.0)

# ---------------- HOST: so'rovlarni qayta ishlash
func net_player_state(id: int, a: Array) -> void:
	if a.size() < 4 or not Net.players.has(id):
		return
	remote_state[id] = a

func net_pick(peer: int, id: int) -> void:
	if carried.has(peer):
		return
	var st = remote_state.get(peer)
	for b in boxes:
		if is_instance_valid(b) and int(b.get_meta("id", -1)) == id:
			if st != null and Vector2(float(st[0]) - b.global_position.x, float(st[1]) - b.global_position.z).length() > 3.2:
				return
			var info: Dictionary = b.get_meta("info")
			carried[peer] = {"p": int(info["p"]), "n": int(info["n"])}
			boxes.erase(b)
			b.queue_free()
			sfx("pop")
			return

func net_place(peer: int, idx: int) -> void:
	if not carried.has(peer) or idx < 0 or idx >= Data.PRODUCTS.size():
		return
	var c: Dictionary = carried[peer]
	if int(c["p"]) != idx:
		_toast_peer(peer, "Bu javon boshqa mahsulot uchun!", Color(1, 0.5, 0.4))
		return
	stock[idx] += int(c["n"])
	carried.erase(peer)
	_award(peer, 4)
	_refresh_labels()
	sfx("pop")
	_toast_peer(peer, "%s javonga qo'yildi (+%d)" % [Data.PRODUCTS[idx]["name"], int(c["n"])], Color(0.7, 1, 0.7))
	if ui.order_panel.visible:
		ui._refresh_order()

func net_drop(peer: int) -> void:
	if not carried.has(peer):
		return
	var c: Dictionary = carried[peer]
	var st = remote_state.get(peer)
	var pos := Vector3(-2.2, 0.0, 1.6)
	if st != null:
		var yaw := float(st[2])
		pos = Vector3(float(st[0]) + sin(yaw) * 0.8, 0.0, float(st[1]) + cos(yaw) * 0.8)
	carried.erase(peer)
	_spawn_box(int(c["p"]), int(c["n"]), pos)
	sfx("pop")

func net_order(peer: int, p: int, n: int) -> void:
	if p < 0 or p >= Data.PRODUCTS.size() or n < 1 or n > 5:
		return
	var cost: int = Data.PRODUCTS[p]["cost"] * Data.BOX_SIZE * n
	if money < cost:
		_toast_peer(peer, "Pul yetmaydi!", Color(1, 0.5, 0.4))
		return
	money -= cost
	orders.append({"p": p, "n": n, "t": delivery_time()})
	sfx("cash")
	_toast_peer(peer, "Buyurtma qabul qilindi: %s x%d quti" % [Data.PRODUCTS[p]["name"], n], Color(0.7, 0.9, 1))
	if ui.order_panel.visible:
		ui._refresh_order()

# ---------------- HOST: holatni tarqatish
func _host_net_tick(delta: float) -> void:
	_net_sync_puppets(remote_state)
	snap_t -= delta
	if snap_t <= 0.0:
		snap_t = 0.08
		if Net.players.size() > 1:
			Net.rpc("_cl_snapshot", _net_build_snapshot())

func _net_build_snapshot() -> Dictionary:
	var cs: Array = []
	for c in customers:
		if not is_instance_valid(c):
			continue
		var cc: Customer = c
		cs.append([cc.get_instance_id(), cc.global_position.x, cc.global_position.z, cc.model.rotation.y,
			cc.speed if cc.is_moving else 0.0, cc.model.outfit_index, cc.model.carry_kind, cc.model.carry_colors,
			cc.bubble.text if cc.bubble.visible else ""])
	var bx: Array = []
	for b in boxes:
		if is_instance_valid(b):
			var info: Dictionary = b.get_meta("info")
			bx.append([int(b.get_meta("id", -1)), int(info["p"]), int(info["n"]), b.position.x, b.position.z])
	var hp := -1
	var hn := 0
	if player.carried_box != null:
		var hi: Dictionary = player.carried_box.get_meta("info")
		hp = int(hi["p"])
		hn = int(hi["n"])
	var pl := {}
	pl[1] = [player.global_position.x, player.global_position.z, player.model.rotation.y,
		Vector2(player.velocity.x, player.velocity.z).length(), hp, hn]
	for id in remote_state.keys():
		var st: Array = remote_state[id]
		var cr: Dictionary = carried.get(id, {})
		pl[id] = [st[0], st[1], st[2], st[3], int(cr.get("p", -1)), int(cr.get("n", 0))]
	return {"m": money, "r": rating, "sv": served, "st": stock, "up": upgrades, "q": queue.size(), "po": pending_orders(),
		"rg": register_label.text, "cs": cs, "bx": bx, "pl": pl}

# ---------------- CLIENT
func _client_process(delta: float) -> void:
	_find_best()
	ui.prompt_l.text = best["text"] if not best.is_empty() and not ui.is_blocking() else ""
	ui.update_hud()
	_handle_input()
	net_t -= delta
	if net_t <= 0.0:
		net_t = 0.066
		Net.rpc_id(1, "_srv_pstate", [player.global_position.x, player.global_position.z, player.model.rotation.y,
			Vector2(player.velocity.x, player.velocity.z).length()])

func net_apply_snapshot(s: Dictionary) -> void:
	if not is_client or player == null or ui == null:
		return
	var dirty := false
	var m: int = int(s["m"])
	if m != money:
		dirty = true
	money = m
	rating = float(s["r"])
	served = int(s["sv"])
	var st: Array = s["st"]
	var sc := false
	for i in range(mini(st.size(), stock.size())):
		if stock[i] != int(st[i]):
			stock[i] = int(st[i])
			sc = true
	if sc:
		_refresh_labels()
		dirty = true
	var up = s.get("up", upgrades)
	if typeof(up) == TYPE_ARRAY and up.size() == upgrades.size():
		for ui_i in range(up.size()):
			if int(up[ui_i]) != int(upgrades[ui_i]):
				upgrades[ui_i] = int(up[ui_i])
				dirty = true
	var po := int(s["po"])
	if po != client_pending:
		dirty = true
	client_pending = po
	client_queue = int(s["q"])
	register_label.text = str(s["rg"])
	_net_apply_boxes(s["bx"])
	_net_apply_customers(s["cs"])
	var pl: Dictionary = s["pl"]
	var me := Net.my_id()
	if pl.has(me):
		var mine: Array = pl[me]
		_net_sync_own_carry(int(mine[4]), int(mine[5]))
	var others := {}
	for k in pl.keys():
		if int(k) != me:
			others[int(k)] = pl[k]
	_net_sync_puppets(others)
	if dirty and ui.order_panel.visible:
		ui._refresh_order()

func _net_apply_boxes(arr: Array) -> void:
	var seen := {}
	for e in arr:
		var id := int(e[0])
		seen[id] = true
		if not box_nodes.has(id) or not is_instance_valid(box_nodes[id]):
			var b := _make_box_node(int(e[1]), int(e[2]))
			b.set_meta("id", id)
			add_child(b)
			b.position = Vector3(float(e[3]), 0.0, float(e[4]))
			boxes.append(b)
			box_nodes[id] = b
	for id in box_nodes.keys():
		if not seen.has(id):
			var nb = box_nodes[id]
			box_nodes.erase(id)
			if is_instance_valid(nb):
				boxes.erase(nb)
				nb.queue_free()

func _net_apply_customers(arr: Array) -> void:
	var seen := {}
	for e in arr:
		var id := int(e[0])
		seen[id] = true
		var pp = cust_puppets.get(id)
		if pp == null or not is_instance_valid(pp):
			pp = NetPuppet.new()
			add_child(pp)
			pp.init(int(e[5]))
			cust_puppets[id] = pp
		pp.set_target(float(e[1]), float(e[2]), float(e[3]), float(e[4]))
		var kind := str(e[6])
		var cols: Array = e[7]
		var sig := kind + str(cols.size())
		if sig != pp.carry_sig:
			pp.carry_sig = sig
			pp.model.show_carry(kind, cols.duplicate())
		pp.set_bubble(str(e[8]))
	for id in cust_puppets.keys():
		if not seen.has(id):
			var old = cust_puppets[id]
			cust_puppets.erase(id)
			if is_instance_valid(old):
				old.queue_free()

func _net_sync_own_carry(cp: int, cn: int) -> void:
	if cp >= 0 and player.carried_box == null:
		var b := _make_box_node(cp, cn)
		player.hold_point.add_child(b)
		b.position = Vector3(0, -0.1, 0)
		player.carried_box = b
		sfx("pop")
	elif cp < 0 and player.carried_box != null:
		player.carried_box.queue_free()
		player.carried_box = null

# Boshqa o'yinchilar (host ham, client ham): data = {peer_id: [x, z, yaw, speed, (cp, cn)]}
func _net_sync_puppets(data: Dictionary) -> void:
	var me := Net.my_id()
	var seen := {}
	for k in data.keys():
		var id := int(k)
		if id == me:
			continue
		var e: Array = data[k]
		if e.size() < 4:
			continue
		seen[id] = true
		var pp = puppets.get(id)
		if pp == null or not is_instance_valid(pp):
			pp = NetPuppet.new()
			add_child(pp)
			var info: Dictionary = Net.players.get(id, {"name": "O'yinchi", "outfit": 1})
			pp.init(int(info["outfit"]), str(info["name"]))
			puppets[id] = pp
		pp.set_target(float(e[0]), float(e[1]), float(e[2]), float(e[3]))
		var cp := int(e[4]) if e.size() > 4 else int(carried.get(id, {}).get("p", -1))
		var cn := int(e[5]) if e.size() > 5 else int(carried.get(id, {}).get("n", 0))
		var want := "%d_%d" % [cp, cn] if cp >= 0 else ""
		if want != pp.carry_sig:
			pp.carry_sig = want
			pp.set_held(_make_box_node(cp, cn) if cp >= 0 else null)
	for id in puppets.keys():
		if not seen.has(id):
			var old = puppets[id]
			puppets.erase(id)
			if is_instance_valid(old):
				old.queue_free()
