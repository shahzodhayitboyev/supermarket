class_name GameUI
extends CanvasLayer

var game
var money_l: Label
var info_l: Label
var toast_l: Label
var prompt_l: Label
var carry_l: Label
var order_panel: PanelContainer
var pay_panel: PanelContainer
var order_body: VBoxContainer
var pay_body: VBoxContainer
var joystick: Joy
var look_index := -1
var touch_ui := false
var touch_nodes: Array = []
var toast_t := 0.0
var change_sum := 0
var pay_info := {}
var change_l: Label
var menu_btn: Button
var menu_confirm_t := 0.0

class Joy extends Control:
	var idx := -1
	var vec := Vector2.ZERO
	var knob := Vector2.ZERO
	const R := 90.0
	func _init() -> void:
		custom_minimum_size = Vector2(240, 240)
		size = Vector2(240, 240)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var c := size / 2.0
		draw_circle(c, R, Color(1, 1, 1, 0.12))
		draw_arc(c, R, 0, TAU, 48, Color(1, 1, 1, 0.45), 3.0)
		draw_circle(c + knob, 38, Color(1, 1, 1, 0.45))
	func handle(e: InputEvent) -> void:
		if e is InputEventScreenTouch:
			if e.pressed and idx == -1:
				var local: Vector2 = e.position - global_position
				if Rect2(Vector2.ZERO, size).has_point(local):
					idx = e.index
					_set_vec(local)
			elif not e.pressed and e.index == idx:
				idx = -1
				vec = Vector2.ZERO
				knob = Vector2.ZERO
				queue_redraw()
		elif e is InputEventScreenDrag and e.index == idx:
			_set_vec(e.position - global_position)
	func _set_vec(local: Vector2) -> void:
		var d := local - size / 2.0
		if d.length() > R:
			d = d.normalized() * R
		knob = d
		vec = d / R
		queue_redraw()

func setup(g) -> void:
	game = g
	layer = 10
	touch_ui = DisplayServer.is_touchscreen_available()
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	# HUD
	var hud := PanelContainer.new()
	hud.position = Vector2(12, 12)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud)
	var hv := VBoxContainer.new()
	hud.add_child(hv)
	money_l = _label("", 26)
	hv.add_child(money_l)
	info_l = _label("", 18)
	hv.add_child(info_l)
	hv.add_child(_label("WASD - yurish | E - amal | G - tashlash | O'ng tugma - kamera", 14))
	toast_l = _label("", 26)
	toast_l.size = Vector2(600, 40)
	toast_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toast_l)
	prompt_l = _label("", 26)
	prompt_l.size = Vector2(700, 40)
	prompt_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(prompt_l)
	carry_l = _label("", 20)
	carry_l.size = Vector2(320, 30)
	carry_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(carry_l)
	# Panels
	order_panel = _make_panel(root)
	order_body = order_panel.get_child(0) as VBoxContainer
	pay_panel = _make_panel(root)
	pay_body = pay_panel.get_child(0) as VBoxContainer
	menu_btn = _btn("Menyu", _on_menu_btn, 18)
	menu_btn.custom_minimum_size = Vector2(130, 44)
	root.add_child(menu_btn)
	_build_touch(root)
	get_viewport().size_changed.connect(_layout)
	_layout()

func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	toast_l.position = Vector2(vs.x / 2.0 - 300, 90)
	prompt_l.position = Vector2(vs.x / 2.0 - 350, vs.y - 150)
	carry_l.position = Vector2(vs.x - 335, 14)
	menu_btn.position = Vector2(vs.x - 145, 56)
	if joystick != null:
		joystick.position = Vector2(30, vs.y - 270)

func _label(t: String, sz: int) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _make_panel(root: Control) -> PanelContainer:
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cc)
	var p := PanelContainer.new()
	p.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.1, 0.16, 0.96)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(18)
	sb.border_color = Color(0.4, 0.7, 1.0)
	sb.set_border_width_all(2)
	p.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	cc.add_child(p)
	return p

func _clear(box: VBoxContainer) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()

func _btn(text: String, cb: Callable, sz := 22) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 52)
	b.add_theme_font_size_override("font_size", sz)
	b.pressed.connect(cb)
	return b

func _on_menu_btn() -> void:
	if menu_confirm_t > 0.0:
		game.exit_to_menu()
		return
	menu_confirm_t = 3.0
	menu_btn.text = "Chiqasizmi?"

func is_blocking() -> bool:
	return order_panel.visible or pay_panel.visible

func toast(msg: String, col := Color.WHITE, secs := 2.5) -> void:
	toast_l.text = msg
	toast_l.add_theme_color_override("font_color", col)
	toast_t = secs

func update_hud() -> void:
	money_l.text = "Pul: " + Data.money(game.money)
	info_l.text = "Reyting: %.1f / 5   Xizmat: %d   Navbat: %d" % [game.rating, game.served, game.queue_len()]
	if game.net_on:
		info_l.text += "   Online: %d" % Net.players.size()
	if game.player.carried_box != null:
		var b: Dictionary = game.player.carried_box.get_meta("info")
		carry_l.text = "Qo'lda: %s x%d (G - tashlash)" % [Data.PRODUCTS[b["p"]]["name"], b["n"]]
	else:
		carry_l.text = ""

func _process(delta: float) -> void:
	if menu_confirm_t > 0.0:
		menu_confirm_t -= delta
		if menu_confirm_t <= 0.0:
			menu_btn.text = "Menyu"
	if toast_t > 0.0:
		toast_t -= delta
		if toast_t <= 0.0:
			toast_l.text = ""
	game.player.joy = joystick.vec if touch_ui and joystick != null else Vector2.ZERO
	game.player.blocked = is_blocking()

func _input(e: InputEvent) -> void:
	if not touch_ui or joystick == null:
		return
	joystick.handle(e)
	if is_blocking():
		return
	if e is InputEventScreenTouch:
		if e.pressed and look_index == -1 and joystick.idx != e.index:
			var vs := get_viewport().get_visible_rect().size
			if e.position.x > vs.x * 0.45 and e.position.x < vs.x - 260:
				look_index = e.index
		elif not e.pressed and e.index == look_index:
			look_index = -1
	elif e is InputEventScreenDrag and e.index == look_index:
		game.player.look(e.relative * 1.4)

func _circle_tex(col: Color, sz: int) -> ImageTexture:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c := sz / 2.0
	for y in range(sz):
		for x in range(sz):
			var d := Vector2(x + 0.5 - c, y + 0.5 - c).length()
			if d < c - 1.0:
				var a := col.a
				if d > c - 6.0:
					a = minf(1.0, col.a + 0.35)
				img.set_pixel(x, y, Color(col.r, col.g, col.b, a))
			else:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	return ImageTexture.create_from_image(img)

func _build_touch(root: Control) -> void:
	if not touch_ui:
		return
	joystick = Joy.new()
	root.add_child(joystick)
	var mk := func(action: String, label: String, pos_off: Vector2, sz: int, col: Color) -> void:
		var tb := TouchScreenButton.new()
		tb.texture_normal = _circle_tex(col, sz)
		var cs := CircleShape2D.new()
		cs.radius = sz / 2.0
		tb.shape = cs
		tb.shape_centered = true
		tb.action = action
		tb.set_meta("off", pos_off)
		root.add_child(tb)
		touch_nodes.append(tb)
		var l := _label(label, 22)
		l.set_meta("off", pos_off + Vector2(sz * 0.12, sz * 0.38))
		root.add_child(l)
		touch_nodes.append(l)
	mk.call("interact", "AMAL", Vector2(-240, -250), 170, Color(0.2, 0.7, 0.3, 0.55))
	mk.call("drop", "TASH", Vector2(-120, -140), 110, Color(0.8, 0.4, 0.2, 0.55))
	get_viewport().size_changed.connect(_place_touch)
	_place_touch()

func _place_touch() -> void:
	var vs := get_viewport().get_visible_rect().size
	for n in touch_nodes:
		var off: Vector2 = n.get_meta("off")
		var p := Vector2(vs.x + off.x, vs.y + off.y)
		if n is TouchScreenButton:
			n.position = p
		else:
			n.position = p

# ---------------- Zakaz kompyuteri ----------------
func open_order() -> void:
	order_panel.visible = true
	_refresh_order()

func close_order() -> void:
	order_panel.visible = false

func _refresh_order() -> void:
	_clear(order_body)
	order_body.add_child(_label("KOMPYUTER - Ulgurji buyurtma", 28))
	order_body.add_child(_label("Hamyon: " + Data.money(game.money) + "   |   1 quti = %d dona   |   Yetkazish: %d soniya" % [Data.BOX_SIZE, int(Data.DELIVERY_TIME)], 18))
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 6)
	order_body.add_child(grid)
	for h in ["Mahsulot", "Javonda", "Quti narxi", "", ""]:
		grid.add_child(_label(h, 16))
	for i in range(Data.PRODUCTS.size()):
		var p: Dictionary = Data.PRODUCTS[i]
		var box_cost: int = p["cost"] * Data.BOX_SIZE
		grid.add_child(_label(p["name"], 22))
		grid.add_child(_label(str(game.stock[i]) + " ta", 22))
		grid.add_child(_label(Data.money(box_cost), 20))
		grid.add_child(_btn("+1 quti", func(): game.place_order(i, 1), 20))
		grid.add_child(_btn("+3 quti", func(): game.place_order(i, 3), 20))
	order_body.add_child(_label("Yo'ldagi buyurtmalar: %d" % game.pending_orders(), 18))
	order_body.add_child(_btn("Yopish", close_order))

# ---------------- To'lov oynasi ----------------
func open_payment(info: Dictionary) -> void:
	pay_info = info
	change_sum = 0
	pay_panel.visible = true
	_build_payment()

func close_payment() -> void:
	pay_panel.visible = false

func _build_payment() -> void:
	_clear(pay_body)
	pay_body.add_child(_label("KASSA", 30))
	var lines := ""
	for l in pay_info["lines"]:
		lines += l + "\n"
	var rl := _label(lines, 20)
	pay_body.add_child(rl)
	pay_body.add_child(_label("JAMI: " + Data.money(pay_info["total"]), 30))
	if pay_info["is_cash"]:
		pay_body.add_child(_label("Mijoz naqd berdi: " + Data.money(pay_info["given"]), 26))
		pay_body.add_child(_label("Qaytimni hisoblab, pul bilan to'plang:", 18))
		change_l = _label("Qaytim: " + Data.money(change_sum), 28)
		pay_body.add_child(change_l)
		var row := HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 8)
		row.add_theme_constant_override("v_separation", 8)
		pay_body.add_child(row)
		for d in Data.DENOMS:
			var dd: int = d
			var b := _btn("+ " + str(dd), func(): _add_change(dd), 20)
			b.custom_minimum_size = Vector2(120, 52)
			row.add_child(b)
		var row2 := HBoxContainer.new()
		row2.add_theme_constant_override("separation", 10)
		pay_body.add_child(row2)
		var bc := _btn("Tozalash", func(): _clear_change())
		bc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row2.add_child(bc)
		var bo := _btn("Qaytim berish", func(): game.pay_cash(change_sum))
		bo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row2.add_child(bo)
	else:
		pay_body.add_child(_label("Mijoz karta bilan to'laydi", 24))
		pay_body.add_child(_btn("Karta terminalini ishga tushirish", func(): game.pay_card(), 24))
	pay_body.add_child(_btn("Keyinroq (oynani yopish)", close_payment, 16))

func _add_change(v: int) -> void:
	change_sum += v
	change_l.text = "Qaytim: " + Data.money(change_sum)
	game.sfx("pop")

func _clear_change() -> void:
	change_sum = 0
	change_l.text = "Qaytim: " + Data.money(change_sum)
