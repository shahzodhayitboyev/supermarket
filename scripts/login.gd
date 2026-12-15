class_name Login
extends Control
# Majburiy kirish oynasi: username/email + parol (kirish yoki ro'yxatdan o'tish) yoki Google.

signal done

var user_edit: LineEdit
var pass_edit: LineEdit
var msg_l: Label
var btns: Array = []
var _busy := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.85)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cc)
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.08, 0.12, 0.98)
	sb.set_corner_radius_all(18)
	sb.set_content_margin_all(22)
	sb.border_color = Color(1.0, 0.8, 0.2)
	sb.set_border_width_all(2)
	p.add_theme_stylebox_override("panel", sb)
	cc.add_child(p)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(minf(560.0, get_viewport_rect().size.x - 60.0), 0)
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	v.add_child(_label("Kirish", 32, Color(1.0, 0.85, 0.25)))
	v.add_child(_label("O'ynash uchun akkaunt kerak (level, reyting va klan shu akkauntda saqlanadi).", 17, Color(0.8, 0.85, 0.95)))
	user_edit = _edit("Username yoki email", false)
	v.add_child(user_edit)
	pass_edit = _edit("Parol (kamida 6 belgi)", true)
	v.add_child(pass_edit)
	msg_l = _label("", 18, Color(1, 0.6, 0.5))
	v.add_child(msg_l)
	var b1 := _button("Kirish", _on_login, 22)
	var b2 := _button("Ro'yxatdan o'tish", _on_register, 22)
	var b3 := _button("Google bilan kirish", _on_google, 22)
	btns = [b1, b2, b3]
	for b in btns:
		v.add_child(b)

func _label(t: String, sz := 20, col := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func _edit(ph: String, secret: bool) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = ph
	e.secret = secret
	e.custom_minimum_size = Vector2(0, 54)
	e.add_theme_font_size_override("font_size", 22)
	return e

func _button(t: String, cb: Callable, sz := 22) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(0, 56)
	b.add_theme_font_size_override("font_size", sz)
	b.pressed.connect(cb)
	return b

func _set_busy(on: bool, text := "") -> void:
	_busy = on
	for b in btns:
		b.disabled = on
	if text != "":
		msg_l.text = text
		msg_l.add_theme_color_override("font_color", Color(0.8, 0.9, 1.0))

func _finish(err: String) -> void:
	if not is_inside_tree():
		return
	_set_busy(false)
	if err == "":
		done.emit()
		queue_free()
	else:
		msg_l.text = err
		msg_l.add_theme_color_override("font_color", Color(1, 0.6, 0.5))

func _on_login() -> void:
	if _busy:
		return
	_set_busy(true, "Kirilmoqda...")
	var e: String = await FB.sign_in(user_edit.text, pass_edit.text, false)
	_finish(e)

func _on_register() -> void:
	if _busy:
		return
	_set_busy(true, "Akkaunt ochilmoqda...")
	var e: String = await FB.sign_in(user_edit.text, pass_edit.text, true)
	_finish(e)

func _on_google() -> void:
	if _busy:
		return
	_set_busy(true, "Brauzer ochiladi. Google akkauntini tanlang, so'ng ilovaga qayting...")
	var e: String = await FB.sign_in_google()
	_finish(e)
