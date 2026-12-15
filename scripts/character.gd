class_name Character3D
extends Node3D
# Casual man modeli: kiyim varianti + to'liq dasturiy animatsiya (modelda tayyor animatsiya yo'q).
#
# Animatsiya 3 qatlamdan iborat:
#  1) Yurish/yugurish sikli (oyoq, tizza, tovon, tos, tana buralishi, qo'l tebranishi,
#     oyoq yerga tegishi uchun tos balandligi avtomatik hisoblanadi)
#  2) Holat: ikki qo'lda quti, bir qo'lda savat/paket, o'tirib olish
#  3) Harakat (action): javondan olish, tovarni kassaga qo'yish, skanerlash, pul uzatish, qo'l silkitish...
#     Harakatlar kalit kadrlar (keyframe) bilan yoziladi va yurish ustiga yumshoq aralashadi.
#
# Barcha burchaklar "E" matritsalari orqali beriladi: suyakning global holati =
# ota-suyak o'zgarishi * E * dam olish holati. Shuning uchun ular modelning o'qlarida mantiqiy:
#  X - o'ng/chap o'qi (oldinga-orqaga burilish), Y - vertikal (buralish), Z - old-orqa o'q.

signal action_event(ev: String)

var skel: Skeleton3D
var meshes: Array = []
var bones := {}
var rest_gb := {}     # suyak idx -> global dam olish bazisi
var rest_pb := {}     # suyak idx -> ota-suyakning global dam olish bazisi
var rest_lq := {}     # suyak idx -> lokal dam olish kvaternioni
var hips_rest_origin := Vector3.ZERO
var len_thigh := 0.46
var len_shank := 0.45
var ankle_h := 0.126
var up_leg_y := 1.0245
var outfit_index := -1

# yurish holati
var phase := 0.0
var moving := 0.0
var run_k := 0.0
var turn_w := 0.0
var last_yaw := 0.0
var speed_now := 0.0
var idle_t := 0.0

# tashqaridan beriladigan holatlar
var carrying := false      # ikki qo'lda quti (o'yinchi)
var hang_left := false     # chap qo'lda savat yoki paket
var crouch_k := 0.0        # o'tirish (harakat orqali boshqariladi)

# harakat (action) qatlami
var act := ""
var act_t := 0.0
var act_dur := 1.0
var act_w := 0.0
var act_hold := false
var act_fired := {}
var act_arg := {}
var act_ending := false

# qo'ldagi narsalar
var item_node: MeshInstance3D
var carry_node: Node3D
var carry_kind := "none"
var carry_colors: Array = []
var _carry_content: Node3D

const CHAR_SCALE := 0.9   # odamlar biroz kichikroq
var cull_offscreen := false   # true bo'lsa: ko'rinmaganda chizilmaydi va animatsiya siyrak hisoblanadi
var _cull_t := 0.0
var _skip_n := 0
var _skip_dt := 0.0
var hidden_now := false
const CULL_DIST := 12.0
const CULL_ANGLE := 1.48   # ~85 daraja: kamera oldidan shundan chetda bo'lsa ko'rinmaydi
const FINGERS := ["Index", "Middle", "Ring", "Pinky"]
const BONE_NAMES := ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head",
	"LeftArm", "LeftForeArm", "LeftHand", "RightArm", "RightForeArm", "RightHand",
	"LeftUpLeg", "LeftLeg", "LeftFoot", "RightUpLeg", "RightLeg", "RightFoot",
	"LeftHandIndex1", "LeftHandIndex2", "LeftHandIndex3", "LeftHandMiddle1", "LeftHandMiddle2", "LeftHandMiddle3",
	"LeftHandRing1", "LeftHandRing2", "LeftHandRing3", "LeftHandPinky1", "LeftHandPinky2", "LeftHandPinky3",
	"RightHandIndex1", "RightHandIndex2", "RightHandIndex3", "RightHandMiddle1", "RightHandMiddle2", "RightHandMiddle3",
	"RightHandRing1", "RightHandRing2", "RightHandRing3", "RightHandPinky1", "RightHandPinky2", "RightHandPinky3"]

# ------------------------------------------------------------------ yaratish
func setup(outfit: int) -> void:
	scale = Vector3.ONE * CHAR_SCALE
	var scn: PackedScene = load("res://models/man.glb")
	var inst := scn.instantiate()
	add_child(inst)
	var sk := inst.find_children("*", "Skeleton3D", true, false)
	if sk.size() > 0:
		skel = sk[0]
	for n in inst.find_children("*", "MeshInstance3D", true, false):
		meshes.append(n)
	if skel:
		_map_bones()
	apply_outfit(outfit)
	item_node = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.1, 0.1, 0.1)
	item_node.mesh = bm
	item_node.visible = false
	add_child(item_node)
	carry_node = Node3D.new()
	carry_node.visible = false
	add_child(carry_node)
	idle_t = randf() * 10.0
	last_yaw = rotation.y

func _map_bones() -> void:
	for i in range(skel.get_bone_count()):
		var nm: String = skel.get_bone_name(i)
		for b in BONE_NAMES:
			if nm.begins_with(b + "_"):
				var rest := nm.substr(b.length() + 1)
				if rest.is_valid_int():
					bones[b] = i
	for k in bones.keys():
		var i: int = bones[k]
		var p := skel.get_bone_parent(i)
		rest_gb[i] = skel.get_bone_global_rest(i).basis
		rest_pb[i] = skel.get_bone_global_rest(p).basis if p >= 0 else Basis()
		rest_lq[i] = skel.get_bone_rest(i).basis.get_rotation_quaternion()
	if bones.has("Hips"):
		hips_rest_origin = skel.get_bone_rest(bones["Hips"]).origin
	if bones.has("LeftUpLeg") and bones.has("LeftLeg") and bones.has("LeftFoot"):
		var a := skel.get_bone_global_rest(bones["LeftUpLeg"]).origin
		var b := skel.get_bone_global_rest(bones["LeftLeg"]).origin
		var c := skel.get_bone_global_rest(bones["LeftFoot"]).origin
		len_thigh = a.distance_to(b)
		len_shank = b.distance_to(c)
		ankle_h = c.y
		up_leg_y = a.y

func apply_outfit(idx: int) -> void:
	outfit_index = idx
	var o: Dictionary = Data.OUTFITS[idx % Data.OUTFITS.size()]
	for mi in meshes:
		var mesh: Mesh = mi.mesh
		if mesh == null:
			continue
		for s in range(mesh.get_surface_count()):
			var base: Material = mi.get_active_material(s)
			if base == null or not (base is BaseMaterial3D):
				continue
			var nm: String = base.resource_name
			var m: BaseMaterial3D = base.duplicate()
			var changed := true
			if nm.find("Outfit_Top") >= 0:
				m.albedo_texture = null
				m.albedo_color = o["top"]
			elif nm.find("Outfit_Bottom") >= 0:
				m.albedo_texture = null
				m.albedo_color = o["bottom"]
			elif nm.find("Footwear") >= 0:
				m.albedo_color = o["shoes"]
			elif nm.find("Hair") >= 0:
				m.albedo_texture = null
				m.albedo_color = o["hair"]
			elif nm.find("Wolf3D_Skin") >= 0:
				m.albedo_color = o["skin"]
			elif nm.find("Glasses") >= 0:
				mi.visible = o["glasses"]
				changed = false
			else:
				changed = false
			if changed:
				mi.set_surface_override_material(s, m)

# ------------------------------------------------------------------ yordamchilar
static func _rx(a: float) -> Basis:
	return Basis(Vector3.RIGHT, a)

static func _ry(a: float) -> Basis:
	return Basis(Vector3.UP, a)

static func _rz(a: float) -> Basis:
	return Basis(Vector3.BACK, a)

static func _bump(x: float, c: float, w: float) -> float:
	var d := fposmod(x - c + PI, TAU) - PI
	return exp(-(d / w) * (d / w))

static func _sm(t: float) -> float:
	var x := clampf(t, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)

# kalit kadrlar: [[u, qiymat], ...]  (oraliqda yumshoq o'tish)
static func _kf(u: float, keys: Array) -> float:
	if u <= keys[0][0]:
		return keys[0][1]
	for i in range(1, keys.size()):
		if u <= keys[i][0]:
			var a: Array = keys[i - 1]
			var b: Array = keys[i]
			var t := (u - float(a[0])) / maxf(0.0001, float(b[0]) - float(a[0]))
			return lerpf(float(a[1]), float(b[1]), _sm(t))
	return keys[keys.size() - 1][1]

# suyakka E qo'llash (ota-suyakning o'zgarishi avtomatik meros bo'ladi)
func _e(bone: String, e: Basis) -> void:
	if not bones.has(bone):
		return
	var i: int = bones[bone]
	var m: Basis = (rest_pb[i] as Basis).inverse() * e * (rest_gb[i] as Basis)
	skel.set_bone_pose_rotation(i, m.orthonormalized().get_rotation_quaternion())

func _curl(side: String, amount: float) -> void:
	for f in FINGERS:
		for j in range(1, 4):
			var nm: String = "%sHand%s%d" % [side, f, j]
			if not bones.has(nm):
				continue
			var i: int = bones[nm]
			var ang := amount * (0.95 if j == 1 else (1.25 if j == 2 else 0.85))
			var q: Quaternion = rest_lq[i]
			skel.set_bone_pose_rotation(i, q * Quaternion(Vector3.RIGHT, ang))

# qo'l kaftining modeldagi (Character3D lokal) o'rni
func hand_pos(side: String) -> Vector3:
	var nm := side + "Hand"
	if skel == null or not bones.has(nm):
		return Vector3(0, 1.0, 0.3)
	var g: Transform3D = skel.get_bone_global_pose(bones[nm])
	var p: Vector3 = g.origin + g.basis.y.normalized() * 0.075
	return global_transform.affine_inverse() * (skel.global_transform * p)

func hands_mid() -> Vector3:
	return (hand_pos("Left") + hand_pos("Right")) * 0.5

# ------------------------------------------------------------------ harakatlar
func is_acting() -> bool:
	return act != ""

func play(name: String, dur: float, arg := {}) -> void:
	act = name
	act_t = 0.0
	act_dur = maxf(0.1, dur)
	act_hold = arg.get("hold", false)
	act_arg = arg.duplicate()
	act_fired.clear()
	act_ending = false

func end_hold() -> void:
	act_hold = false
	if act != "" and act_t >= act_dur:
		act_t = act_dur
		act_ending = true

func cancel_action() -> void:
	act = ""
	act_w = 0.0
	item_node.visible = false

func set_item_color(c: Color) -> void:
	act_arg["color"] = c

# harakat kalit kadrlari. Qaytaradi: poza parametrlari (faqat harakatga tegishli kalitlar)
func _action_pose(name: String, u: float) -> Dictionary:
	var p := {}
	match name:
		"pick":
			# javondan olib, savatga tashlash
			p["lean"] = _kf(u, [[0, 0], [0.25, 0.22], [0.5, 0.25], [0.78, 0.18], [1, 0]])
			p["head_p"] = _kf(u, [[0, 0], [0.25, 0.1], [0.55, 0.05], [0.8, 0.35], [1, 0]])
			p["rf"] = _kf(u, [[0, 0.05], [0.27, 1.25], [0.5, 1.3], [0.68, 0.7], [0.84, 0.55], [1, 0.05]])
			p["re"] = _kf(u, [[0, 0.12], [0.27, 0.35], [0.5, 0.3], [0.68, 1.1], [0.84, 0.95], [1, 0.12]])
			p["ra"] = 0.3
			p["rc"] = _kf(u, [[0, 0], [0.55, 0], [0.84, 0.5], [1, 0]])
			p["rcurl"] = _kf(u, [[0, 0.25], [0.4, 0.25], [0.5, 1.0], [0.85, 1.0], [0.92, 0.25], [1, 0.25]])
			p["twist"] = _kf(u, [[0, 0], [0.7, 0], [0.84, 0.25], [1, 0]])
		"unload":
			# savatdan olib, kassa peshtaxtasiga qo'yish
			p["lean"] = _kf(u, [[0, 0], [0.25, 0.2], [0.55, 0.3], [0.8, 0.3], [1, 0.05]])
			p["head_p"] = _kf(u, [[0, 0], [0.3, 0.3], [0.6, 0.2], [1, 0]])
			p["rf"] = _kf(u, [[0, 0.05], [0.2, 0.7], [0.3, 0.75], [0.55, 1.3], [0.74, 1.2], [0.92, 0.4], [1, 0.05]])
			p["re"] = _kf(u, [[0, 0.12], [0.3, 1.0], [0.55, 0.3], [0.74, 0.4], [1, 0.12]])
			p["ra"] = 0.25
			p["rc"] = _kf(u, [[0, 0], [0.2, 0.55], [0.32, 0.6], [0.55, 0.0], [1, 0]])
			p["rcurl"] = _kf(u, [[0, 0.25], [0.28, 0.25], [0.34, 1.0], [0.72, 1.0], [0.8, 0.2], [1, 0.25]])
			p["twist"] = _kf(u, [[0, 0], [0.25, 0.3], [0.5, 0], [1, 0]])
		"scan":
			# kassir tovarni o'ziga tortib, skaner ustidan o'tkazadi (o'ng qo'l), chap qo'l tayanadi
			p["lean"] = _kf(u, [[0, 0], [0.25, 0.28], [0.5, 0.22], [0.8, 0.12], [1, 0]])
			p["head_p"] = _kf(u, [[0, 0], [0.3, 0.2], [0.8, 0.15], [1, 0]])
			p["rf"] = _kf(u, [[0, 0.05], [0.25, 1.2], [0.42, 1.25], [0.62, 0.95], [0.82, 0.9], [1, 0.05]])
			p["re"] = _kf(u, [[0, 0.12], [0.25, 0.25], [0.42, 0.3], [0.62, 0.6], [0.82, 0.6], [1, 0.12]])
			p["ra"] = 0.25
			p["rc"] = _kf(u, [[0, 0], [0.4, 0.0], [0.62, -0.1], [0.82, -0.55], [1, 0]])
			p["rcurl"] = _kf(u, [[0, 0.25], [0.3, 0.25], [0.42, 1.0], [0.8, 1.0], [0.9, 0.25], [1, 0.25]])
			p["lf"] = _kf(u, [[0, 0.05], [0.25, 0.7], [0.85, 0.7], [1, 0.05]])
			p["le"] = _kf(u, [[0, 0.12], [0.25, 0.5], [0.85, 0.5], [1, 0.12]])
			p["la"] = 0.2
			p["lc"] = 0.25
			p["twist"] = _kf(u, [[0, 0], [0.5, 0], [0.82, -0.2], [1, 0]])
		"give":
			# kassir naqd qaytim yoki kartani uzatadi
			p["lean"] = _kf(u, [[0, 0], [0.3, 0.3], [0.7, 0.3], [1, 0]])
			p["head_p"] = _kf(u, [[0, 0], [0.3, 0.0], [1, 0]])
			p["rf"] = _kf(u, [[0, 0.05], [0.3, 1.15], [0.72, 1.15], [1, 0.05]])
			p["re"] = _kf(u, [[0, 0.12], [0.3, 0.2], [0.72, 0.2], [1, 0.12]])
			p["ra"] = 0.15
			p["rcurl"] = _kf(u, [[0, 0.25], [0.2, 0.7], [0.65, 0.7], [0.78, 0.0], [1, 0.25]])
		"pay":
			# mijoz pulni/kartani uzatadi
			p["lean"] = _kf(u, [[0, 0], [0.6, 0.18], [1, 0.2]])
			p["rf"] = _kf(u, [[0, 0.05], [0.35, -0.2], [0.65, 0.9], [1, 1.2]])
			p["re"] = _kf(u, [[0, 0.12], [0.35, 1.2], [0.65, 0.6], [1, 0.25]])
			p["ra"] = 0.15
			p["rc"] = _kf(u, [[0, 0], [0.35, -0.2], [1, 0.0]])
			p["rcurl"] = _kf(u, [[0, 0.25], [0.35, 0.8], [1, 0.8]])
			p["head_p"] = 0.0
		"receive":
			# mijoz qaytimni / paketni oladi
			p["lean"] = _kf(u, [[0, 0.2], [0.5, 0.2], [1, 0.0]])
			p["rf"] = _kf(u, [[0, 1.2], [0.5, 1.2], [1, 0.1]])
			p["re"] = _kf(u, [[0, 0.25], [0.45, 0.3], [1, 1.0]])
			p["ra"] = 0.15
			p["rcurl"] = _kf(u, [[0, 0.0], [0.35, 0.0], [0.55, 0.9], [1, 0.25]])
		"wave":
			# qo'l silkitish (rahmat / xayr)
			var w := _kf(u, [[0, 0], [0.2, 1], [0.8, 1], [1, 0]])
			p["rf"] = lerpf(0.05, 0.5, w)
			p["ra"] = lerpf(0.3, -0.45, w)
			p["re"] = lerpf(0.12, 1.75, w) + sin(u * TAU * 3.0) * 0.3 * w
			p["rc"] = 0.0
			p["rcurl"] = 0.15
			p["head_y"] = 0.0
		"shrug":
			# yelka qisish (tovar tugagan)
			var w2 := _kf(u, [[0, 0], [0.2, 1], [0.8, 1], [1, 0]])
			p["lf"] = lerpf(0.05, 0.35, w2)
			p["rf"] = lerpf(0.05, 0.35, w2)
			p["la"] = lerpf(0.3, -0.15, w2)
			p["ra"] = lerpf(0.3, -0.15, w2)
			p["le"] = lerpf(0.12, 1.3, w2)
			p["re"] = lerpf(0.12, 1.3, w2)
			p["head_y"] = sin(u * TAU * 2.0) * 0.35 * w2
			p["head_p"] = 0.0
		"lift":
			# yerdagi qutini cho'kkalab olish va ko'tarish (o'yinchi)
			p["crouch"] = _kf(u, [[0, 0], [0.3, 1.0], [0.5, 1.0], [0.85, 0.0], [1, 0]])
			p["lean"] = _kf(u, [[0, 0], [0.3, 0.8], [0.5, 0.75], [0.85, 0.0], [1, 0]])
			p["head_p"] = _kf(u, [[0, 0], [0.3, -0.15], [0.85, 0], [1, 0]])
			var down := _kf(u, [[0, 0], [0.3, 1.0], [0.5, 1.0], [0.85, 0.0], [1, 0]])
			var cp := _kf(u, [[0, 0], [0.3, 0], [0.5, 0], [0.9, 1.0], [1, 1.0]])
			p["lf"] = lerpf(lerpf(0.05, 0.95, down), 0.35, cp)
			p["rf"] = p["lf"]
			p["le"] = lerpf(lerpf(0.12, 0.25, down), 1.0, cp)
			p["re"] = p["le"]
			p["la"] = lerpf(0.3, 0.25, maxf(down, cp))
			p["ra"] = p["la"]
		"place":
			# qutini javonga/stolga qo'yish
			p["lean"] = _kf(u, [[0, 0], [0.35, 0.22], [0.7, 0.22], [1, 0]])
			var f := _kf(u, [[0, 0.35], [0.4, 1.05], [0.65, 1.05], [1, 0.35]])
			var el := _kf(u, [[0, 1.0], [0.4, 0.25], [0.65, 0.25], [1, 1.0]])
			p["lf"] = f
			p["rf"] = f
			p["le"] = el
			p["re"] = el
			p["la"] = 0.2
			p["ra"] = 0.2
		"sit":
			p["lean"] = 0.0
	return p

func _action_event_check(u: float) -> void:
	var evs := {}
	match act:
		"pick":
			evs = {"grab": 0.5, "release": 0.86}
		"unload":
			evs = {"grab": 0.3, "release": 0.72}
		"scan":
			evs = {"grab": 0.42, "scan": 0.7}
		"give":
			evs = {"release": 0.7}
		"lift":
			evs = {"grab": 0.5}
		"place":
			evs = {"release": 0.55}
	for k in evs.keys():
		if u >= float(evs[k]) and not act_fired.has(k):
			act_fired[k] = true
			action_event.emit(k)

# qo'ldagi mayda narsa ko'rinadigan oraliq (u bo'yicha)
func _item_window() -> Vector2:
	match act:
		"pick":
			return Vector2(0.5, 0.86)
		"unload":
			return Vector2(0.3, 0.72)
		"scan":
			return Vector2(0.42, 0.8)
		"give":
			return Vector2(0.2, 0.72)
		"pay":
			return Vector2(0.3, 99.0)
		"receive":
			return Vector2(0.5, 0.98)
	return Vector2(99.0, 99.0)

# ------------------------------------------------------------------ savat / paket
func show_carry(kind: String, colors: Array = []) -> void:
	carry_kind = kind
	carry_colors = colors
	hang_left = kind != "none"
	carry_node.visible = hang_left
	if _carry_content != null:
		_carry_content.queue_free()
		_carry_content = null
	for c in carry_node.get_children():
		c.queue_free()
	if kind == "none":
		return
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	var mat := StandardMaterial3D.new()
	if kind == "basket":
		bm.size = Vector3(0.3, 0.17, 0.22)
		mat.albedo_color = Color(0.9, 0.25, 0.2)
		var handle := MeshInstance3D.new()
		var hm := BoxMesh.new()
		hm.size = Vector3(0.3, 0.025, 0.025)
		handle.mesh = hm
		handle.material_override = _flat(Color(0.2, 0.2, 0.22))
		handle.position = Vector3(0, 0.2, 0)
		carry_node.add_child(handle)
		for sx in [-0.14, 0.14]:
			var post := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.02, 0.2, 0.02)
			post.mesh = pm
			post.material_override = _flat(Color(0.2, 0.2, 0.22))
			post.position = Vector3(sx, 0.1, 0)
			carry_node.add_child(post)
	else:
		bm.size = Vector3(0.26, 0.36, 0.17)
		mat.albedo_color = Color(0.78, 0.6, 0.38)
	body.mesh = bm
	body.material_override = mat
	body.position = Vector3(0, bm.size.y * 0.5 - 0.0, 0)
	carry_node.add_child(body)
	_carry_content = Node3D.new()
	carry_node.add_child(_carry_content)
	_rebuild_contents()

func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	return m

func _rebuild_contents() -> void:
	if _carry_content == null:
		return
	for c in _carry_content.get_children():
		c.queue_free()
	var top := 0.2 if carry_kind == "basket" else 0.36
	for i in range(carry_colors.size()):
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.1, 0.1, 0.1)
		mi.mesh = bm
		mi.material_override = _flat(carry_colors[i])
		var col := i % 3
		var row := (i / 3) % 2
		mi.position = Vector3(-0.1 + col * 0.1, top - 0.02 + (0.0 if row == 0 else 0.0), -0.04 + row * 0.08)
		mi.rotation.y = 0.3 * float(i)
		_carry_content.add_child(mi)

func carry_add(c: Color) -> void:
	carry_colors.append(c)
	_rebuild_contents()

func carry_pop() -> void:
	if carry_colors.size() > 0:
		carry_colors.pop_back()
		_rebuild_contents()

# ------------------------------------------------------------------ asosiy animatsiya
func _update_cull(delta: float) -> void:
	_cull_t -= delta
	if _cull_t > 0.0:
		return
	_cull_t = 0.1
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var to := (global_position + Vector3(0, 0.9, 0)) - cam.global_position
	var d := to.length()
	var off := d > CULL_DIST
	if not off and d > 1.5:
		var fwd := -cam.global_transform.basis.z
		off = fwd.angle_to(to) > CULL_ANGLE
	if off != hidden_now:
		hidden_now = off
		visible = not off

func animate(delta: float, speed: float) -> void:
	if skel == null or bones.is_empty():
		return
	if cull_offscreen:
		_update_cull(delta)
		if hidden_now:
			# ko'rinmaganda har 3-kadrda bir marta hisoblaymiz (mantiq buzilmasligi uchun to'liq to'xtatmaymiz)
			_skip_dt += delta
			_skip_n += 1
			if _skip_n < 3:
				return
			_skip_n = 0
			delta = _skip_dt
			_skip_dt = 0.0
		else:
			_skip_n = 0
			_skip_dt = 0.0
	delta = minf(delta, 0.05)
	idle_t += delta
	speed_now = lerpf(speed_now, speed, minf(1.0, delta * 10.0))
	var w_move := _sm((speed_now - 0.05) / 0.55)
	moving = lerpf(moving, w_move, minf(1.0, delta * 12.0))
	run_k = lerpf(run_k, clampf((speed_now - 2.0) / 1.4, 0.0, 1.0), minf(1.0, delta * 6.0))
	# joyida burilish (to'xtab turib aylanganda oyoqlar qadam tashlaydi)
	var dyaw := absf(angle_difference(last_yaw, rotation.y)) / maxf(delta, 0.0001)
	last_yaw = rotation.y
	turn_w = lerpf(turn_w, clampf(dyaw / 2.0, 0.0, 1.0) * (1.0 - moving), minf(1.0, delta * 8.0))
	var step_amt := maxf(moving, turn_w * 0.45)
	var cyc := lerpf(1.5, 2.4, run_k)
	var vel := maxf(speed_now, turn_w * 0.8)
	phase = fposmod(phase + vel / cyc * TAU * delta, TAU)
	var amp := lerpf(0.34, 1.0, _sm(speed_now / 1.5)) * step_amt
	var A := lerpf(0.42, 0.78, run_k) * amp
	var s := sin(phase)
	var c := cos(phase)

	# ---- harakat qatlami
	var ap := {}
	if act != "":
		if act_ending or (act_t >= act_dur and not act_hold):
			act_w = move_toward(act_w, 0.0, delta * 5.0)
			if act_w <= 0.0:
				var fin := act
				act = ""
				item_node.visible = false
				action_event.emit("done_" + fin)
		else:
			act_w = move_toward(act_w, 1.0, delta * 6.0)
			if act_t < act_dur:
				act_t += delta
			var u := clampf(act_t / act_dur, 0.0, 1.0)
			ap = _action_pose(act, u)
			_action_event_check(u)
	else:
		act_w = 0.0

	# ---- yurish pozasi
	var P := {
		"lean": 0.0, "twist": 0.0, "head_p": 0.0, "head_y": 0.0, "crouch": 0.0,
		"lf": 0.0, "la": 0.3, "le": 0.12, "lc": 0.0, "lcurl": 0.25,
		"rf": 0.05, "ra": 0.3, "re": 0.12, "rc": 0.0, "rcurl": 0.25,
	}
	var breathe := sin(idle_t * 1.7) * 0.012
	var sway := sin(idle_t * 0.9) * 0.03
	var arm_a := lerpf(0.5, 0.95, run_k) * amp
	var run_el := lerpf(0.25, 1.35, run_k)
	# qo'llar: chap qo'l o'ng oyoqqa mos (oyoqlarga qarama-qarshi)
	var lsw := -s * arm_a
	var rsw := s * arm_a
	P["lf"] = lsw + sway * (1.0 - moving)
	P["rf"] = rsw - sway * (1.0 - moving)
	P["le"] = 0.12 + (0.12 + maxf(0.0, lsw) * 0.7 + run_el * 0.35) * moving
	P["re"] = 0.12 + (0.12 + maxf(0.0, rsw) * 0.7 + run_el * 0.35) * moving
	P["la"] = 0.3 - 0.1 * run_k * moving
	P["ra"] = 0.3 - 0.1 * run_k * moving
	P["lean"] = lerpf(0.04, 0.2, run_k) * moving + breathe
	P["twist"] = 0.0
	P["head_p"] = -P["lean"] * 0.7
	# pelvis buralishi va ko'krak qarama-qarshi buralishi
	var hip_twist := -0.1 * s * amp
	var chest_twist := 0.2 * s * amp * (1.0 + run_k * 0.6)

	# ikki qo'lda quti
	if carrying:
		for sd in ["l", "r"]:
			P[sd + "f"] = lerpf(P[sd + "f"], 0.35, 1.0)
			P[sd + "e"] = 1.0
			P[sd + "a"] = 0.2
			P[sd + "c"] = 0.0
		P["lean"] = P["lean"] - 0.05
		chest_twist *= 0.3
	elif hang_left:
		# chap qo'lda savat/paket
		P["lf"] = lerpf(0.3, 0.12, 0.0) + lsw * 0.12
		P["le"] = 0.55 + maxf(0.0, lsw) * 0.1
		P["la"] = 0.12
		P["lc"] = 0.12

	# harakat qatlamini aralashtirish
	var crouch := 0.0
	var hips_extra := Vector3.ZERO
	if act_w > 0.0:
		for k in ap.keys():
			if k == "crouch":
				crouch = lerpf(0.0, float(ap[k]), act_w)
			elif P.has(k):
				P[k] = lerpf(float(P[k]), float(ap[k]), act_w)
		# harakat paytida qo'l holatlari harakatning o'zida belgilangan bo'lsa, savat ushlagan chap qo'l saqlanadi
	crouch_k = crouch

	# ---- tos va oyoqlar
	var fl := A * s
	var fr := -A * s
	var kl := _knee(phase, run_k, amp)
	var kr := _knee(phase + PI, run_k, amp)
	# o'tirish: tos fleksiyasi va tizza bukilishi
	fl = lerpf(fl, 1.2, crouch)
	fr = lerpf(fr, 1.2, crouch)
	kl = lerpf(kl, 2.3, crouch)
	kr = lerpf(kr, 2.3, crouch)
	# yerga tegib turish uchun tos balandligi (tayanch oyoq yerda)
	var lz_l := len_thigh * cos(fl) + len_shank * cos(fl - kl)
	var lz_r := len_thigh * cos(fr) + len_shank * cos(fr - kr)
	var hip_y := ankle_h + maxf(lz_l, lz_r)
	var dy := hip_y - up_leg_y
	var d_h := _ry(hip_twist)
	if bones.has("Hips"):
		var hi: int = bones["Hips"]
		skel.set_bone_pose_position(hi, hips_rest_origin + Vector3(0, dy, 0))
	_e("Hips", d_h)
	var d_ul := d_h * _rx(-fl)
	_e("LeftUpLeg", _rx(-fl))
	var d_ll := d_ul * _rx(kl)
	_e("LeftLeg", _rx(kl))
	var d_ur := d_h * _rx(-fr)
	_e("RightUpLeg", _rx(-fr))
	var d_lr := d_ur * _rx(kr)
	_e("RightLeg", _rx(kr))
	# oyoq kaftlari yerga parallel (oyoq uchi ko'tarilishi/pastga tushishi bilan)
	var tl := _ankle(phase, amp) * (1.0 - crouch)
	var tr := _ankle(phase + PI, amp) * (1.0 - crouch)
	var f_l := _ry(hip_twist) * _rx(tl)
	var f_r := _ry(hip_twist) * _rx(tr)
	_e("LeftFoot", d_ll.inverse() * f_l)
	_e("RightFoot", d_lr.inverse() * f_r)

	# ---- tana
	var lean := float(P["lean"])
	var tw := chest_twist + float(P["twist"])
	var seg := Basis()
	for nm in ["Spine", "Spine1", "Spine2"]:
		var e := _rx(lean / 3.0) * _ry(tw / 3.0)
		_e(nm, e)
		seg = seg * e
	var d_sp: Basis = d_h * seg
	_e("Head", _rx(-lean * 0.75 + float(P["head_p"])) * _ry(float(P["head_y"])))

	# ---- qo'llar
	_arm("Left", 1.0, P, d_sp)
	_arm("Right", -1.0, P, d_sp)
	_curl("Left", float(P["lcurl"]))
	_curl("Right", float(P["rcurl"]))
	_update_attachments(delta, lsw)

func _knee(ph: float, run: float, amp: float) -> float:
	var K := lerpf(0.62, 1.5, run)
	var k := 0.05 + 0.2 * _bump(ph, PI * 0.5 + 0.6, 0.55) + K * _bump(ph, PI * 1.5 + 0.55, 0.85)
	return k * clampf(amp * 1.2, 0.0, 1.0)

func _ankle(ph: float, amp: float) -> float:
	var a := 0.5 * _bump(ph, PI * 1.5 - 0.1, 0.6) - 0.25 * _bump(ph, PI * 0.5, 0.5) - 0.12 * _bump(ph, 0.0, 0.7)
	return a * clampf(amp * 1.2, 0.0, 1.0)

func _arm(side: String, sgn: float, P: Dictionary, _d_sp: Basis) -> void:
	var k := "l" if side == "Left" else "r"
	var flex := float(P[k + "f"])
	var add := float(P[k + "a"])
	var cross := float(P[k + "c"])
	var elbow := float(P[k + "e"])
	var e_arm := _ry(-sgn * cross) * _rx(-flex) * _rz(-sgn * add)
	_e(side + "Arm", e_arm)
	_e(side + "ForeArm", _rx(-elbow))

# qo'ldagi narsalar va savatni qo'lga mahkamlash
func _update_attachments(delta: float, lsw: float) -> void:
	if carry_node.visible:
		var hp := hand_pos("Left")
		var swing := lsw * 0.15
		carry_node.position = hp + Vector3(0.0, -0.2 if carry_kind == "basket" else -0.3, 0.0)
		carry_node.rotation = Vector3(swing * 0.5, 0.0, sin(phase) * 0.06 * moving)
	var win := _item_window()
	var show_item := false
	if act != "" and act_arg.has("color") and act_dur > 0.0:
		var u := act_t / act_dur
		show_item = u >= win.x and u <= win.y and act_w > 0.05
	if show_item:
		item_node.visible = true
		var sz: Vector3 = act_arg.get("size", Vector3(0.1, 0.1, 0.1))
		(item_node.mesh as BoxMesh).size = sz
		item_node.material_override = _flat(act_arg["color"])
		var hp2 := hand_pos("Right")
		item_node.position = hp2 + Vector3(0, -sz.y * 0.35, sz.z * 0.1 + 0.02)
		item_node.rotation = Vector3.ZERO
	else:
		item_node.visible = false
