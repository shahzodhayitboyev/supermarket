class_name GameUI
extends CanvasLayer

const C_PANEL := Color(0.07, 0.09, 0.14, 0.78)
const C_PANEL_SOLID := Color(0.09, 0.11, 0.17, 0.97)
const C_GOLD := Color(1.0, 0.85, 0.3)
const C_BLUE := Color(0.18, 0.45, 0.9)
const C_GREEN := Color(0.15, 0.65, 0.3)
const C_RED := Color(0.85, 0.25, 0.25)
const C_GREY := Color(0.35, 0.4, 0.5)

var game
var money_l: Label
var info_l: Label
var toast_l: Label
var toast_panel: PanelContainer
var prompt_l: Label            # main.gd shu yerga matn yozadi
var prompt_view: Label
var prompt_panel: PanelContainer
var carry_l: Label
var carry_panel: PanelContainer
var order_panel: PanelContainer
var pay_panel: PanelContainer
var order_body: VBoxContainer
var pay_body: VBoxContainer
var joystick: Joy
var look_index := -1
var touch_ui := false
var toast_t := 0.0
var change_sum := 0
var pay_info := {}
var change_l: Label
var menu_btn: Button
var menu_confirm_t := 0.0
var top_left: VBoxContainer
var act_btn: TouchScreenButton
var act_lbl: Label
var drop_btn: TouchScreenButton
var drop_lbl: Label
var last_prompt := ""
var rating_l: Label
var queue_l: Label
var served_l: Label
var prompt_icon: TextureRect
var act_ic: TextureRect
var drop_ic: TextureRect
var obj_panel: PanelContainer
var obj_title: Label
var obj_text: Label
var obj_t := 0.0
var waypoints: Waypoints
var help_btn: Button
var help_panel: PanelContainer
var help_body: VBoxContainer
var help_labels: Array = []
var social_btn: Button
var social_node: Control = null
var aid_btn: Button
var aid_badge: Label
var aid_node: Control = null
var admin_btn: Button
var admin_node: Control = null
var ui_root: Control
const PC_PT := Vector3(-3.55, 1.7, 1.95)
const DELIVERY_PT := Vector3(2.9, 1.3, 2.45)
const CASHIER_PT := Vector3(-2.85, 1.7, 2.55)
const COL_PC := Color(0.45, 0.75, 1.0)
const COL_DELIVERY := Color(1.0, 0.85, 0.2)
const COL_CASH := Color(0.45, 1.0, 0.55)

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
		draw_circle(c, R + 6, Color(0, 0, 0, 0.18))
		draw_circle(c, R, Color(1, 1, 1, 0.16))
		draw_arc(c, R, 0, TAU, 56, Color(1, 1, 1, 0.75), 4.0, true)
		draw_circle(c + knob, 42, Color(0, 0, 0, 0.35))
		draw_circle(c + knob, 38, Color(1, 1, 1, 0.85))
		draw_arc(c + knob, 38, 0, TAU, 40, Color(0.2, 0.3, 0.45, 0.9), 3.0, true)
	func reset() -> void:
		idx = -1
		vec = Vector2.ZERO
		knob = Vector2.ZERO
		queue_redraw()
	func handle(e: InputEvent) -> void:
		if e is InputEventScreenTouch:
			if e.pressed and idx == -1:
				var local: Vector2 = e.position - global_position
				if Rect2(Vector2.ZERO, size).has_point(local):
					idx = e.index
					_set_vec(local)
			elif not e.pressed and e.index == idx:
				reset()
		elif e is InputEventScreenDrag and e.index == idx:
			_set_vec(e.position - global_position)
	func _set_vec(local: Vector2) -> void:
		var d := local - size / 2.0
		if d.length() > R:
			d = d.normalized() * R
		knob = d
		vec = d / R
		queue_redraw()

# Dunyodagi belgilar: maqsad ko'rinmasa chetda strelka, ko'rinsa ustida belgi va masofa
class Waypoints extends Control:
	var items: Array = []
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	func _process(_d: float) -> void:
		queue_redraw()
	func _draw() -> void:
		var cam := get_viewport().get_camera_3d()
		if cam == null:
			return
		var font := ThemeDB.fallback_font
		var c := size / 2.0
		var bob := sin(Time.get_ticks_msec() / 180.0) * 4.0
		for it in items:
			var wpos: Vector3 = it["pos"]
			var col: Color = it["col"]
			var primary: bool = it["primary"]
			var dist := cam.global_position.distance_to(wpos)
			var behind := cam.is_position_behind(wpos)
			var sp := cam.unproject_position(wpos)
			var inside := (not behind) and Rect2(Vector2(30, 110), size - Vector2(60, 210)).has_point(sp)
			var txt: String = "%s  %d m" % [it["name"], int(round(dist))]
			if inside:
				if not primary and (dist < 4.0 or dist > 14.0):
					continue
				var off := bob if primary else 0.0
				var fs := 22 if primary else 16
				var base := sp + Vector2(0, off)
				var pts := PackedVector2Array([base + Vector2(0, -4), base + Vector2(-13, -26), base + Vector2(13, -26)])
				draw_colored_polygon(pts, col)
				draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[0]]), Color(0, 0, 0, 0.8), 2.0)
				var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				var tp := base + Vector2(-w / 2.0, -34)
				draw_string_outline(font, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, Color(0, 0, 0, 0.9))
				draw_string(font, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col.lightened(0.3))
			elif primary:
				var dir := sp - c
				if behind:
					dir = -dir
				if dir.length() < 1.0:
					dir = Vector2(0, 1)
				dir = dir.normalized()
				var half := Vector2(maxf(c.x - 80.0, 10.0), maxf(c.y - 110.0, 10.0))
				var k := minf(half.x / maxf(absf(dir.x), 0.001), half.y / maxf(absf(dir.y), 0.001))
				var ep := c + dir * k
				var a := dir.angle()
				var tri := PackedVector2Array([Vector2(24, 0).rotated(a) + ep, Vector2(-14, -16).rotated(a) + ep, Vector2(-14, 16).rotated(a) + ep])
				draw_colored_polygon(tri, col)
				draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color(0, 0, 0, 0.8), 2.0)
				var w2 := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
				var tp2 := ep + Vector2(-w2 / 2.0, 40)
				tp2.x = clampf(tp2.x, 8.0, size.x - w2 - 8.0)
				draw_string_outline(font, tp2, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 8, Color(0, 0, 0, 0.9))
				draw_string(font, tp2, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, col.lightened(0.3))

# Ekran markazidagi nishon nuqta
class Cross extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		resized.connect(queue_redraw)
	func _draw() -> void:
		var c := size / 2.0
		draw_circle(c, 5.0, Color(0, 0, 0, 0.45))
		draw_circle(c, 3.0, Color(1, 1, 1, 0.95))

func setup(g) -> void:
	game = g
	layer = 10
	touch_ui = DisplayServer.is_touchscreen_available()
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	ui_root = root
	waypoints = Waypoints.new()
	root.add_child(waypoints)
	root.add_child(Cross.new())
	# Chap yuqori: hamyon + reyting + qo'ldagi quti
	top_left = VBoxContainer.new()
	top_left.add_theme_constant_override("separation", 8)
	top_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_left)
	var hud := _pill(C_PANEL, 14, 10)
	top_left.add_child(hud)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 2)
	hud.add_child(hv)
	var mrow := HBoxContainer.new()
	mrow.add_theme_constant_override("separation", 8)
	mrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mrow.add_child(_ticon("coin", 28, C_GOLD))
	money_l = _label("", 28)
	money_l.add_theme_color_override("font_color", C_GOLD)
	mrow.add_child(money_l)
	hv.add_child(mrow)
	var irow := HBoxContainer.new()
	irow.add_theme_constant_override("separation", 6)
	irow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hv.add_child(irow)
	var stats := [["star", Color(1, 0.85, 0.25)], ["people", Color(0.6, 0.85, 1.0)], ["check", Color(0.55, 1.0, 0.6)]]
	var stat_labels: Array = []
	for i in range(3):
		irow.add_child(_ticon(stats[i][0], 20, stats[i][1]))
		var sl := _label("", 17)
		sl.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0))
		irow.add_child(sl)
		if i < 2:
			var gap := Control.new()
			gap.custom_minimum_size = Vector2(8, 0)
			gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			irow.add_child(gap)
		stat_labels.append(sl)
	rating_l = stat_labels[0]
	queue_l = stat_labels[1]
	served_l = stat_labels[2]
	info_l = _label("", 15)
	info_l.add_theme_color_override("font_color", Color(0.7, 0.85, 1.0))
	hv.add_child(info_l)
	if not touch_ui:
		var hint := _label("WASD - yurish | E - amal | G - tashlash | Tab - sichqoncha bilan qarash", 13)
		hint.add_theme_color_override("font_color", Color(0.75, 0.8, 0.9))
		hv.add_child(hint)
	obj_panel = _pill(Color(0.08, 0.1, 0.18, 0.88), 14, 8, C_GOLD)
	top_left.add_child(obj_panel)
	var ov := VBoxContainer.new()
	ov.add_theme_constant_override("separation", 2)
	obj_panel.add_child(ov)
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 6)
	trow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trow.add_child(_ticon("flag", 18, C_GOLD))
	obj_title = _label("VAZIFA", 15)
	obj_title.add_theme_color_override("font_color", C_GOLD)
	trow.add_child(obj_title)
	ov.add_child(trow)
	obj_text = _label("", 17)
	obj_text.custom_minimum_size = Vector2(300, 0)
	obj_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ov.add_child(obj_text)
	carry_panel = _pill(Color(0.45, 0.25, 0.05, 0.85), 12, 6)
	carry_panel.visible = false
	top_left.add_child(carry_panel)
	var crow := HBoxContainer.new()
	crow.add_theme_constant_override("separation", 8)
	crow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crow.add_child(_ticon("box", 24, Color(1, 0.9, 0.6)))
	carry_l = _label("", 18)
	crow.add_child(carry_l)
	carry_panel.add_child(crow)
	# Xabar (tepada, o'rtada)
	toast_panel = _pill(Color(0.05, 0.07, 0.12, 0.85), 16, 10)
	toast_panel.visible = false
	root.add_child(toast_panel)
	toast_l = _label("", 22)
	toast_l.custom_minimum_size = Vector2(480, 0)
	toast_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_panel.add_child(toast_l)
	# "Amal" ko'rsatmasi (pastda, o'rtada)
	prompt_l = _label("", 22)
	prompt_l.visible = false
	root.add_child(prompt_l)
	prompt_panel = _pill(Color(0.1, 0.45, 0.2, 0.92), 18, 10, Color(1, 1, 1, 0.9))
	prompt_panel.visible = false
	root.add_child(prompt_panel)
	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 10)
	prow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_icon = _ticon("hand", 30)
	prompt_icon.visible = touch_ui
	prow.add_child(prompt_icon)
	prompt_view = _label("", 24)
	prompt_view.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prow.add_child(prompt_view)
	prompt_panel.add_child(prow)
	# Panellar
	order_panel = _make_panel(root)
	order_body = order_panel.get_child(0).get_child(0) as VBoxContainer
	pay_panel = _make_panel(root)
	pay_body = pay_panel.get_child(0).get_child(0) as VBoxContainer
	menu_btn = _icon_btn("menu", _on_menu_btn, C_GREY, "Menyu")
	menu_btn.custom_minimum_size = Vector2(54, 46)
	root.add_child(menu_btn)
	help_btn = _icon_btn("help", open_help, C_BLUE, "Yordam")
	help_btn.custom_minimum_size = Vector2(54, 46)
	root.add_child(help_btn)
	social_btn = _icon_btn("people", open_social, C_GREEN, "Reyting va klan")
	social_btn.custom_minimum_size = Vector2(54, 46)
	root.add_child(social_btn)
	aid_btn = _icon_btn("hand", func(): open_aid("help"), Color(0.8, 0.5, 0.08), "Klan yordami")
	aid_btn.custom_minimum_size = Vector2(54, 46)
	aid_btn.visible = not game.is_client
	root.add_child(aid_btn)
	admin_btn = _icon_btn("star", open_admin, Color(0.6, 0.15, 0.7), "Admin paneli")
	admin_btn.custom_minimum_size = Vector2(54, 46)
	admin_btn.visible = false
	root.add_child(admin_btn)
	aid_badge = Label.new()
	aid_badge.visible = false
	aid_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	aid_badge.add_theme_font_size_override("font_size", 14)
	aid_badge.add_theme_color_override("font_color", Color.WHITE)
	aid_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color(0.9, 0.15, 0.15)
	bsb.set_corner_radius_all(11)
	bsb.content_margin_left = 6
	bsb.content_margin_right = 6
	aid_badge.add_theme_stylebox_override("normal", bsb)
	aid_badge.custom_minimum_size = Vector2(22, 22)
	aid_badge.position = Vector2(34, -8)
	aid_btn.add_child(aid_badge)
	Aid.bind(game)
	Aid.changed.connect(_on_aid_changed)
	Aid.notice.connect(_on_aid_notice)
	Aid.incoming.connect(_on_aid_incoming)
	Aid.receipt_ready.connect(_on_aid_receipt)
	help_panel = _make_panel(root)
	help_body = help_panel.get_child(0).get_child(0) as VBoxContainer
	_build_help()
	_build_touch(root)
	get_viewport().size_changed.connect(_layout)
	_layout()
	if not FileAccess.file_exists("user://help_seen"):
		open_help()

# ---------------- Uslub yordamchilari ----------------
func _box(col: Color, radius := 12, margin := 10, border := Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = margin + 4
	sb.content_margin_right = margin + 4
	sb.content_margin_top = margin
	sb.content_margin_bottom = margin
	if border.a > 0.0:
		sb.border_color = border
		sb.set_border_width_all(2)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 6
	return sb

func _pill(col: Color, radius := 14, margin := 10, border := Color(0, 0, 0, 0)) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", _box(col, radius, margin, border))
	return p

func _ticon(name: String, sz: float, col := Color.WHITE) -> TextureRect:
	var r := TextureRect.new()
	r.texture = Icons.tex(name)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(sz, sz)
	r.size = Vector2(sz, sz)
	r.modulate = col
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

func _with_icon(b: Button, name: String, sz := 24) -> Button:
	b.icon = Icons.tex(name)
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width", sz)
	b.add_theme_constant_override("h_separation", 10)
	return b

func _icon_btn(name: String, cb: Callable, col: Color, tip := "", text := "") -> Button:
	var b := _btn(text, cb, 18, col)
	_with_icon(b, name, 26)
	b.custom_minimum_size = Vector2(52, 46)
	b.tooltip_text = tip
	return b

func _label(t: String, sz: int) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _make_panel(root: Control) -> PanelContainer:
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cc)
	var p := PanelContainer.new()
	p.visible = false
	p.add_theme_stylebox_override("panel", _box(C_PANEL_SOLID, 16, 14, Color(0.4, 0.7, 1.0)))
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	p.add_child(sc)
	cc.add_child(p)
	return p

func _clear(box: VBoxContainer) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()

func _btn(text: String, cb: Callable, sz := 22, col := C_BLUE) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 50)
	b.add_theme_font_size_override("font_size", sz)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_stylebox_override("normal", _btn_box(col))
	b.add_theme_stylebox_override("hover", _btn_box(col.lightened(0.15)))
	b.add_theme_stylebox_override("pressed", _btn_box(col.darkened(0.25)))
	b.add_theme_stylebox_override("focus", _btn_box(col.lightened(0.1)))
	b.pressed.connect(cb)
	return b

func _btn_box(col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(12)
	sb.border_color = Color(1, 1, 1, 0.55)
	sb.set_border_width_all(2)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 4
	return sb

func _safe_insets() -> Vector2:
	# x - chap, y - o'ng (ekran kesiklari/qirralari uchun)
	var win := DisplayServer.window_get_size()
	if win.x <= 0:
		return Vector2.ZERO
	var sa := DisplayServer.get_display_safe_area()
	var k := get_viewport().get_visible_rect().size.x / float(win.x)
	var l := maxf(0.0, float(sa.position.x)) * k
	var r := maxf(0.0, float(win.x) - float(sa.position.x + sa.size.x)) * k
	return Vector2(l, r)

func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	var ins := _safe_insets()
	var side_extra := 36.0 if touch_ui else 0.0
	var ml := 16.0 + ins.x
	var mr := 16.0 + ins.y + side_extra
	top_left.position = Vector2(ml, 12)
	toast_l.custom_minimum_size.x = minf(520.0, vs.x - 320.0)
	menu_btn.position = Vector2(vs.x - mr - menu_btn.custom_minimum_size.x, 14)
	help_btn.position = Vector2(menu_btn.position.x - help_btn.custom_minimum_size.x - 10.0, 14)
	social_btn.position = Vector2(help_btn.position.x - social_btn.custom_minimum_size.x - 10.0, 14)
	aid_btn.position = Vector2(social_btn.position.x - aid_btn.custom_minimum_size.x - 10.0, 14)
	admin_btn.position = Vector2(aid_btn.position.x - admin_btn.custom_minimum_size.x - 10.0, 14)
	for hl in help_labels:
		hl.custom_minimum_size.x = minf(vs.x - 140.0, 720.0)
	for p in [order_panel, pay_panel, help_panel]:
		var sc: ScrollContainer = p.get_child(0)
		sc.custom_minimum_size = Vector2(minf(vs.x - 60.0, 820.0), minf(vs.y - 80.0, 600.0))
	if joystick != null:
		joystick.position = Vector2(ml + 14, vs.y - 262)
	_place_touch()

func _on_menu_btn() -> void:
	if menu_confirm_t > 0.0:
		game.exit_to_menu()
		return
	menu_confirm_t = 3.0
	menu_btn.text = "Chiqish?"
	menu_btn.icon = Icons.tex("exit")
	menu_btn.custom_minimum_size.x = 140
	menu_btn.add_theme_stylebox_override("normal", _btn_box(C_RED))
	menu_btn.add_theme_stylebox_override("hover", _btn_box(C_RED.lightened(0.15)))
	_layout()

func _reset_menu_btn() -> void:
	menu_btn.text = ""
	menu_btn.icon = Icons.tex("menu")
	menu_btn.custom_minimum_size.x = 54
	menu_btn.add_theme_stylebox_override("normal", _btn_box(C_GREY))
	menu_btn.add_theme_stylebox_override("hover", _btn_box(C_GREY.lightened(0.15)))
	_layout()

func is_blocking() -> bool:
	return order_panel.visible or pay_panel.visible or help_panel.visible or (social_node != null and is_instance_valid(social_node)) or (aid_node != null and is_instance_valid(aid_node)) or (admin_node != null and is_instance_valid(admin_node))

func open_social() -> void:
	if social_node != null and is_instance_valid(social_node):
		return
	var sc := Social.new()
	sc.in_game = true
	sc.closed.connect(func(): social_node = null)
	ui_root.add_child(sc)
	social_node = sc

# ---------------- Klan yordami ----------------
func open_aid(tab := "help", p := -1, n := 1, rec := {}) -> void:
	if game.is_client:
		toast("Klan yordami faqat do'kon egasi uchun (yakka o'yin yoki xona egasi).", Color(1, 0.8, 0.4), 3.5)
		return
	if aid_node != null and is_instance_valid(aid_node):
		if not rec.is_empty():
			aid_node.show_receipt(rec)
		return
	close_order()
	var a := AidUI.new()
	a.game = game
	a.tab = tab
	a.init_p = p
	a.init_n = n
	a.closed.connect(func(): aid_node = null)
	ui_root.add_child(a)
	aid_node = a
	if not rec.is_empty():
		a.show_receipt(rec)

func open_admin() -> void:
	if not FB.is_admin() or (admin_node != null and is_instance_valid(admin_node)):
		return
	var a := AdminUI.new()
	a.game = game
	a.closed.connect(func(): admin_node = null)
	ui_root.add_child(a)
	admin_node = a

func close_admin() -> void:
	if admin_node != null and is_instance_valid(admin_node):
		admin_node.close()

func close_aid() -> void:
	if aid_node != null and is_instance_valid(aid_node):
		aid_node.close()

# Pul yetmaganda: klandoshdan yordam so'rashni taklif qiladi
func offer_aid(p: int, n: int) -> void:
	if game.is_client:
		return
	if Aid.active():
		open_aid("send", p, n)
		toast("Pul yetmaydi! Klandoshlardan yordam so'rang.", Color(1, 0.85, 0.4), 3.5)
	else:
		toast("Pul yetmaydi! Klanga qo'shilsangiz, klandoshlar yordam bera oladi.", Color(1, 0.85, 0.4), 4.0)

func _on_aid_changed() -> void:
	var n: int = Aid.open_others.size()
	aid_badge.visible = n > 0
	aid_badge.text = str(n)

func _on_aid_notice(m: String) -> void:
	toast(m, Color(1, 0.88, 0.5), 3.5)

func _on_aid_incoming(d: Dictionary) -> void:
	toast("%s yordam so'radi: %s x%d quti (%s)" % [str(d.get("fromName", "?")), str(d.get("pname", "")), int(d.get("n", 0)), Data.money(int(d.get("amount", 0)))], Color(1, 0.88, 0.5), 4.5)
	game.sfx("pop")

func _on_aid_receipt(rec: Dictionary) -> void:
	game.sfx("cash")
	if str(rec.get("role", "")) == "receiver":
		toast("%s sizga yordam berdi! %s x%d quti yetkazilmoqda." % [str(rec.get("helper", "?")), str(rec.get("pname", "")), int(rec.get("n", 0))], Color(0.6, 1, 0.7), 4.5)
	open_aid("receipts", -1, 1, rec)

func _exit_tree() -> void:
	Aid.unbind(game)
	if Aid.changed.is_connected(_on_aid_changed):
		Aid.changed.disconnect(_on_aid_changed)
	if Aid.notice.is_connected(_on_aid_notice):
		Aid.notice.disconnect(_on_aid_notice)
	if Aid.incoming.is_connected(_on_aid_incoming):
		Aid.incoming.disconnect(_on_aid_incoming)
	if Aid.receipt_ready.is_connected(_on_aid_receipt):
		Aid.receipt_ready.disconnect(_on_aid_receipt)

func toast(msg: String, col := Color.WHITE, secs := 2.5) -> void:
	toast_l.text = msg
	toast_l.add_theme_color_override("font_color", col)
	toast_panel.visible = msg != ""
	toast_panel.reset_size()
	toast_t = secs

func update_hud() -> void:
	admin_btn.visible = FB.is_admin()
	money_l.text = "Pul: " + Data.money(game.money)
	rating_l.text = "%.1f / 5" % game.rating
	queue_l.text = "Navbat: %d" % game.queue_len()
	served_l.text = "Xizmat: %d" % game.served
	info_l.text = "Lv %d  (XP %d/%d)" % [Prog.level, Prog.xp, Prog.xp_need(Prog.level)]
	if game.net_on:
		info_l.text += "  |  Online: %d" % Net.players.size()
	info_l.visible = true
	if game.player.carried_box != null:
		var b: Dictionary = game.player.carried_box.get_meta("info")
		carry_l.text = "Qo'lda: %s x%d" % [Data.PRODUCTS[b["p"]]["name"], b["n"]]
		if not touch_ui:
			carry_l.text += "  (G - tashlash)"
		carry_panel.visible = true
	else:
		carry_l.text = ""
		carry_panel.visible = false

func _process(delta: float) -> void:
	var vs := get_viewport().get_visible_rect().size
	if menu_confirm_t > 0.0:
		menu_confirm_t -= delta
		if menu_confirm_t <= 0.0:
			_reset_menu_btn()
	obj_t -= delta
	if obj_t <= 0.0:
		obj_t = 0.25
		_update_objective()
	if toast_t > 0.0:
		toast_t -= delta
		if toast_t <= 0.0:
			toast_l.text = ""
			toast_panel.visible = false
	if toast_panel.visible:
		toast_panel.position = Vector2((vs.x - toast_panel.size.x) / 2.0, 14)
	# Amal ko'rsatmasi
	var t := prompt_l.text
	if touch_ui:
		t = t.replace("[E] ", "")
	if t != last_prompt:
		last_prompt = t
		prompt_view.text = t
		prompt_panel.reset_size()
	prompt_panel.visible = t != "" and not is_blocking()
	if prompt_panel.visible:
		var bottom := 24.0 if not touch_ui else 40.0
		prompt_panel.position = Vector2((vs.x - prompt_panel.size.x) / 2.0, vs.y - prompt_panel.size.y - bottom)
	# Teginish tugmalari holati
	if touch_ui and act_btn != null:
		var can := t != "" and not is_blocking()
		act_btn.modulate.a = 1.0 if can else 0.55
		act_lbl.modulate.a = 1.0 if can else 0.7
		act_ic.modulate.a = 1.0 if can else 0.7
		var carrying: bool = game.player.carried_box != null
		drop_btn.visible = carrying
		drop_lbl.visible = carrying
		drop_ic.visible = carrying
	game.player.joy = joystick.vec if touch_ui and joystick != null else Vector2.ZERO
	game.player.blocked = is_blocking()

func _over_button(pos: Vector2) -> bool:
	if act_btn == null:
		return false
	for b in [act_btn, drop_btn]:
		var tb: TouchScreenButton = b
		var rad: float = (tb.shape as CircleShape2D).radius
		if tb.visible and pos.distance_to(tb.position + Vector2(rad, rad)) < rad + 20.0:
			return true
	if pos.distance_to(help_btn.position + help_btn.size / 2.0) < 80.0:
		return true
	return pos.distance_to(menu_btn.position + menu_btn.size / 2.0) < 90.0

func _input(e: InputEvent) -> void:
	if not touch_ui or joystick == null:
		return
	if is_blocking():
		joystick.reset()
		look_index = -1
		return
	joystick.handle(e)
	if e is InputEventScreenTouch:
		if e.pressed and look_index == -1 and joystick.idx != e.index:
			var vs := get_viewport().get_visible_rect().size
			if e.position.x > vs.x * 0.3 and not _over_button(e.position):
				look_index = e.index
		elif not e.pressed and e.index == look_index:
			look_index = -1
	elif e is InputEventScreenDrag and e.index == look_index:
		game.player.look(e.relative * 1.4)

# Yumaloq tugma rasmi: gradient + oq hoshiya
func _circle_tex(col: Color, sz: int, pressed := false) -> ImageTexture:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c := sz / 2.0
	for y in range(sz):
		var k := lerpf(1.15, 0.85, float(y) / float(sz))
		if pressed:
			k *= 0.72
		for x in range(sz):
			var d := Vector2(x + 0.5 - c, y + 0.5 - c).length()
			var edge := clampf(c - d, 0.0, 1.0)
			if edge <= 0.0:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
			elif d > c - 6.0:
				img.set_pixel(x, y, Color(1, 1, 1, 0.95 * edge))
			else:
				img.set_pixel(x, y, Color(clampf(col.r * k, 0, 1), clampf(col.g * k, 0, 1), clampf(col.b * k, 0, 1), col.a * edge))
	return ImageTexture.create_from_image(img)

func _make_round_btn(root: Control, action: String, text: String, icon: String, sz: int, col: Color, font: int) -> Array:
	var tb := TouchScreenButton.new()
	tb.texture_normal = _circle_tex(col, sz)
	tb.texture_pressed = _circle_tex(col, sz, true)
	var cs := CircleShape2D.new()
	cs.radius = sz / 2.0
	tb.shape = cs
	tb.shape_centered = true
	tb.action = action
	root.add_child(tb)
	var ic := _ticon(icon, sz * 0.5)
	root.add_child(ic)
	var l := _label(text, font)
	l.size = Vector2(sz, sz - sz * 0.09)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	l.add_theme_constant_override("outline_size", 5)
	root.add_child(l)
	return [tb, l, ic]

func _build_touch(root: Control) -> void:
	if not touch_ui:
		return
	joystick = Joy.new()
	root.add_child(joystick)
	var a := _make_round_btn(root, "interact", "AMAL", "hand", 150, Color(0.15, 0.7, 0.3, 0.95), 20)
	act_btn = a[0]
	act_lbl = a[1]
	act_ic = a[2]
	var d := _make_round_btn(root, "drop", "TASHLA", "drop", 100, Color(0.95, 0.5, 0.15, 0.95), 14)
	drop_btn = d[0]
	drop_lbl = d[1]
	drop_ic = d[2]
	drop_btn.visible = false
	drop_lbl.visible = false
	drop_ic.visible = false

func _place_touch() -> void:
	if act_btn == null:
		return
	var vs := get_viewport().get_visible_rect().size
	var ins := _safe_insets()
	var right := vs.x - ins.y - 52.0
	act_btn.position = Vector2(right - 150.0, vs.y - 190.0)
	act_lbl.position = act_btn.position
	act_ic.position = act_btn.position + Vector2(37.5, 16)
	drop_btn.position = Vector2(right - 150.0 - 100.0 - 18.0, vs.y - 140.0)
	drop_lbl.position = drop_btn.position
	drop_ic.position = drop_btn.position + Vector2(25, 10)

# ---------------- Vazifa / ko'rsatmalar ----------------
func _objective() -> Dictionary:
	var pl = game.player
	if help_panel.visible:
		return {"title": "Yordam", "text": "Qo'llanmani o'qib chiqing va pastdagi Yopish tugmasini bosing."}
	if order_panel.visible:
		return {"title": "Zakaz berish", "text": "Kerakli mahsulot yonidagi '+1 quti' ni bosing (1 quti = %d dona, pul darhol yechiladi). So'ng Yopish. Qutilar sariq zonaga keladi." % Data.BOX_SIZE, "pos": DELIVERY_PT, "name": "Yetkazish zonasi", "col": COL_DELIVERY}
	if pay_panel.visible:
		if pay_info.get("is_cash", false):
			return {"title": "To'lov (naqd)", "text": "Qaytim = mijoz bergan pul - JAMI. Pul tugmalari bilan shu summani yig'ing va 'Qaytim berish' ni bosing."}
		return {"title": "To'lov (karta)", "text": "'Karta terminalini ishga tushirish' tugmasini bosing."}
	if pl.carried_box != null:
		var info: Dictionary = pl.carried_box.get_meta("info")
		var pr: Dictionary = Data.PRODUCTS[info["p"]]
		return {"title": "Javonga qo'ying", "text": "Qo'lingizdagi %s qutisini shu mahsulotning javoniga olib boring va AMAL bosing." % pr["name"], "pos": Vector3(pr["gx"], 1.7, pr["gz"]), "name": "%s javoni" % pr["name"], "col": COL_DELIVERY}
	var co: Dictionary = game.checkout
	if not co.is_empty():
		var ph: String = co["phase"]
		if ph == "unload":
			return {"title": "Mijoz keldi", "text": "Mijoz tovarlarini peshtaxtaga qo'ymoqda. Kassa yonida kuting.", "pos": CASHIER_PT, "name": "Kassa", "col": COL_CASH}
		if ph == "scan":
			return {"title": "Skanerlash", "text": "Kassa yonida turib AMAL bosing - har bosishda bitta tovar skanerlanadi (%d/%d)." % [co["scanned"], co["items"].size()], "pos": CASHIER_PT, "name": "Kassa", "col": COL_CASH}
		if ph == "pay":
			return {"title": "To'lov", "text": "Kassa yonida AMAL bosing - to'lov oynasi ochiladi.", "pos": CASHIER_PT, "name": "Kassa", "col": COL_CASH}
		return {"title": "Rahmat!", "text": "Mijozga xizmat ko'rsatilmoqda...", "pos": CASHIER_PT, "name": "Kassa", "col": COL_CASH}
	var blist: Array = game.box_nodes.values() if game.is_client else game.boxes
	var bn: Node3D = null
	var bd := 1e9
	for b in blist:
		if is_instance_valid(b) and b is Node3D:
			var d: float = (b.global_position - pl.global_position).length()
			if d < bd:
				bd = d
				bn = b
	if bn != null and bn.has_meta("info"):
		var bi: Dictionary = bn.get_meta("info")
		return {"title": "Qutini oling", "text": "Sariq zonada %s qutisi turibdi. Yaqin boring va AMAL bosib qo'lingizga oling." % Data.PRODUCTS[bi["p"]]["name"], "pos": bn.global_position + Vector3(0, 0.9, 0), "name": "%s qutisi" % Data.PRODUCTS[bi["p"]]["name"], "col": COL_DELIVERY}
	var low := 0
	var low_n := 999999
	for i in range(game.stock.size()):
		if game.stock[i] < low_n:
			low_n = game.stock[i]
			low = i
	var pend: int = game.pending_orders()
	if low_n <= 3:
		var nm: String = Data.PRODUCTS[low]["name"]
		if pend > 0:
			return {"title": "Buyurtma yo'lda", "text": "%d quti yo'lda. Taxminan %d soniyada sariq zonaga keladi." % [pend, int(game.delivery_time())], "pos": DELIVERY_PT, "name": "Yetkazish zonasi", "col": COL_DELIVERY}
		var msg := "%s tugadi! " % nm if low_n <= 0 else "%s kam qoldi (%d ta). " % [nm, low_n]
		return {"title": "Zakaz bering", "text": msg + "Kompyuterga boring va AMAL bosib zakaz bering. Bo'sh javonda mijoz norozi bo'ladi.", "pos": PC_PT, "name": "Kompyuter", "col": COL_PC}
	if not game.is_client and game.queue_len() > 0:
		return {"title": "Mijoz kutmoqda", "text": "Mijoz navbatda turibdi. Kassaga boring.", "pos": CASHIER_PT, "name": "Kassa", "col": COL_CASH}
	if game.is_client:
		return {"title": "Omborchi", "text": "Zakaz bering, qutilarni sariq zonadan olib javonlarga qo'ying. Kassirga yordam bering."}
	return {"title": "Kutish", "text": "Hammasi joyida. Mijozlar kelishini kuting. Vaqt bo'lsa kompyuterdan zaxira zakaz qiling."}

func _update_objective() -> void:
	var o := _objective()
	var ttl: String = o["title"]
	var txt: String = o["text"]
	obj_title.text = "VAZIFA: " + ttl
	obj_text.text = txt
	var items: Array = []
	var prim := Vector3(1e6, 1e6, 1e6)
	if o.has("pos"):
		prim = o["pos"]
		items.append({"pos": prim, "name": o["name"], "col": o["col"], "primary": true})
	var statics: Array = [[PC_PT, "Kompyuter", COL_PC], [DELIVERY_PT, "Yetkazish", COL_DELIVERY]]
	if not game.is_client:
		statics.append([CASHIER_PT, "Kassa", COL_CASH])
	for st in statics:
		var sp: Vector3 = st[0]
		if sp.distance_to(prim) > 0.1:
			items.append({"pos": sp, "name": st[1], "col": st[2], "primary": false})
	waypoints.items = items

# ---------------- Yordam oynasi ----------------
func _help_section(title: String, body: String, col := C_GOLD) -> void:
	var t := _label(title, 20)
	t.add_theme_color_override("font_color", col)
	help_body.add_child(t)
	var b := _label(body, 17)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size = Vector2(600, 0)
	help_body.add_child(b)
	help_labels.append(b)

func _build_help() -> void:
	var h := _label("O'YIN QO'LLANMASI", 28)
	h.add_theme_color_override("font_color", C_GOLD)
	help_body.add_child(h)
	_help_section("MAQSAD", "Supermarketni boshqaring: javonlarni to'la tuting, mijozlarga tez va to'g'ri xizmat ko'rsating, pul toping va reytingni 5 ga yaqin saqlang. Chap tepada: tanga - pulingiz, yulduz - reyting, odam - navbat, belgi - xizmat ko'rsatilganlar soni. VAZIFA doim nima qilishni aytadi, belgi (strelka) esa qayerga borishni ko'rsatadi.", Color(1, 1, 1))
	_help_section("1. ZAKAZ - KOMPYUTER (ko'k belgi)", "Javon yozuvi rangi: yashil - yetarli, sariq - kam, qizil - tugagan. Kompyuter yoniga boring, AMAL bosing va kerakli mahsulot yonidagi '+1 quti' ni bosing (1 quti = %d dona)." % Data.BOX_SIZE, COL_PC)
	_help_section("2. YETKAZISH (sariq zona)", "Zakazdan taxminan %d soniya keyin qutilar sariq zonaga keladi. Qutiga yaqin boring va AMAL bosing - quti qo'lingizga olinadi." % int(Data.DELIVERY_TIME), COL_DELIVERY)
	_help_section("3. JAVONGA QO'YISH", "Qutini o'sha mahsulotning javoniga olib boring va AMAL bosing. Boshqa mahsulot javoniga qo'yib bo'lmaydi. Qutini yerga tashlash: G (telefonda TASHLA).", Color(1, 0.7, 0.4))
	_help_section("4. KASSA (yashil belgi)", "Mijoz navbatga kelib tovarlarini peshtaxtaga qo'yadi. Kassa yonida AMAL bosib, har bir tovarni skanerlang.", COL_CASH)
	_help_section("5. TO'LOV", "Karta: terminalni ishga tushiring. Naqd: qaytim = mijoz bergan pul - JAMI. Pul tugmalari bilan shu summani yig'ib 'Qaytim berish' ni bosing. Kam yoki ortiqcha qaytim zarar yoki reyting yo'qotishiga olib keladi.", COL_CASH)
	_help_section("REYTING", "To'g'ri xizmat reytingni oshiradi. Javonlar bo'sh bo'lib mijoz hech narsa ola olmasa yoki qaytim xato bo'lsa reyting tushadi.", Color(1, 1, 1))
	if touch_ui:
		_help_section("BOSHQARUV", "Chap pastdagi doira - yurish. Ekranning o'ng tomonini surib - atrofga qarash. AMAL - harakat qilish, TASHLA - qutini tashlash (quti qo'lda bo'lganda chiqadi).", Color(1, 1, 1))
	else:
		_help_section("BOSHQARUV", "WASD - yurish. E - amal. G - qutini tashlash. O'ng tugma bosib turib sichqoncha - qarash (yoki Tab - doimiy qarash). Strelka tugmalari - qarash.", Color(1, 1, 1))
	help_body.add_child(_with_icon(_btn("Tushundim, boshlaymiz!", close_help, 22, C_GREEN), "check"))

func open_help() -> void:
	help_panel.visible = true
	var f := FileAccess.open("user://help_seen", FileAccess.WRITE)
	if f != null:
		f.store_string("1")
		f.close()

func close_help() -> void:
	help_panel.visible = false

# ---------------- Zakaz kompyuteri ----------------
func open_order() -> void:
	order_panel.visible = true
	_refresh_order()

func close_order() -> void:
	order_panel.visible = false

func _refresh_order() -> void:
	_clear(order_body)
	var ttl := _label("KOMPYUTER - Ulgurji buyurtma", 26)
	ttl.add_theme_color_override("font_color", C_GOLD)
	order_body.add_child(ttl)
	order_body.add_child(_label("Hamyon: " + Data.money(game.money) + "   |   1 quti = %d dona   |   Yetkazish: %d soniya" % [Data.BOX_SIZE, int(game.delivery_time())], 18))
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	order_body.add_child(grid)
	for h in ["Mahsulot", "Javonda", "Quti narxi", "", ""]:
		grid.add_child(_label(h, 16))
	for i in range(Data.PRODUCTS.size()):
		var p: Dictionary = Data.PRODUCTS[i]
		var box_cost: int = p["cost"] * Data.BOX_SIZE
		grid.add_child(_label(p["name"], 22))
		grid.add_child(_label(str(game.stock[i]) + " ta", 22))
		grid.add_child(_label(Data.money(box_cost), 20))
		var b1 := _btn("+1 quti", func(): game.place_order(i, 1), 18, C_GREEN)
		var b3 := _btn("+3 quti", func(): game.place_order(i, 3), 18, C_BLUE)
		b1.custom_minimum_size = Vector2(90, 42)
		b3.custom_minimum_size = Vector2(90, 42)
		grid.add_child(b1)
		grid.add_child(b3)
	order_body.add_child(_label("Yo'ldagi buyurtmalar: %d" % game.pending_orders(), 18))
	if not game.is_client:
		var ab := _with_icon(_btn("KLANDAN YORDAM SO'RASH (pul yetmasa)", func(): open_aid("send"), 18, Color(0.8, 0.5, 0.08)), "hand")
		order_body.add_child(ab)
	# ---- Do'kon yaxshilash
	var ut := _label("DO'KONNI YAXSHILASH (+25 XP)", 22)
	ut.add_theme_color_override("font_color", C_GOLD)
	order_body.add_child(ut)
	for ui_i in range(Data.UPGRADES.size()):
		var up: Dictionary = Data.UPGRADES[ui_i]
		var lv: int = int(game.upgrades[ui_i])
		var mx: int = int(up["max"])
		var urow := HBoxContainer.new()
		urow.add_theme_constant_override("separation", 10)
		var utxt := _label("%s  [%d/%d]\n%s" % [up["name"], lv, mx, up["desc"]], 17)
		utxt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		urow.add_child(utxt)
		if lv >= mx:
			urow.add_child(_label("MAKS", 18))
		else:
			var ub := _btn(Data.money(Data.upgrade_cost(ui_i, lv)), func(): game.buy_upgrade(ui_i), 16, C_GREEN)
			ub.custom_minimum_size = Vector2(150, 44)
			urow.add_child(ub)
		order_body.add_child(urow)
	order_body.add_child(_with_icon(_btn("Yopish", close_order, 22, C_RED), "close"))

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
	var kt := _label("KASSA", 28)
	kt.add_theme_color_override("font_color", C_GOLD)
	pay_body.add_child(kt)
	var lines := ""
	for l in pay_info["lines"]:
		lines += l + "\n"
	var rl := _label(lines, 20)
	pay_body.add_child(rl)
	var jm := _label("JAMI: " + Data.money(pay_info["total"]), 28)
	jm.add_theme_color_override("font_color", Color(0.6, 1, 0.65))
	pay_body.add_child(jm)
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
			var b := _btn("+ " + str(dd), func(): _add_change(dd), 20, C_BLUE)
			b.custom_minimum_size = Vector2(120, 50)
			row.add_child(b)
		var row2 := HBoxContainer.new()
		row2.add_theme_constant_override("separation", 10)
		pay_body.add_child(row2)
		var bc := _with_icon(_btn("Tozalash", func(): _clear_change(), 22, C_GREY), "trash")
		bc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row2.add_child(bc)
		var bo := _with_icon(_btn("Qaytim berish", func(): game.pay_cash(change_sum), 22, C_GREEN), "check")
		bo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row2.add_child(bo)
	else:
		pay_body.add_child(_label("Mijoz karta bilan to'laydi", 24))
		pay_body.add_child(_with_icon(_btn("Karta terminalini ishga tushirish", func(): game.pay_card(), 24, C_GREEN), "card", 30))
	pay_body.add_child(_with_icon(_btn("Keyinroq (oynani yopish)", close_payment, 16, C_GREY), "close", 18))

func _add_change(v: int) -> void:
	change_sum += v
	change_l.text = "Qaytim: " + Data.money(change_sum)
	game.sfx("pop")

func _clear_change() -> void:
	change_sum = 0
	change_l.text = "Qaytim: " + Data.money(change_sum)
