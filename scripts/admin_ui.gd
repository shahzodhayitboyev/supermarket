class_name AdminUI
extends Control
# ADMIN paneli: pul, tovar, level va XP (faqat FB.is_admin() uchun)

signal closed

const GOLD := Color(1.0, 0.85, 0.25)
var game
var money_l: Label
var lv_l: Label
var amount_edit: LineEdit
var level_edit: LineEdit

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var vs := get_viewport_rect().size
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cc)
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.06, 0.13, 0.98)
	sb.set_corner_radius_all(18)
	sb.set_content_margin_all(16)
	sb.border_color = Color(0.7, 0.3, 0.85)
	sb.set_border_width_all(2)
	p.add_theme_stylebox_override("panel", sb)
	cc.add_child(p)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(minf(680.0, vs.x - 40.0), minf(vs.y - 40.0, 600.0))
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	sc.add_child(v)
	var top := HBoxContainer.new()
	var t := _label("ADMIN PANELI", 28, Color(0.85, 0.5, 1.0))
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(t)
	top.add_child(_btn("Yopish", close, Color(0.75, 0.22, 0.22), 110))
	v.add_child(top)
	money_l = _label("", 20, GOLD)
	v.add_child(money_l)
	lv_l = _label("", 18, Color(0.8, 0.9, 1))
	v.add_child(lv_l)
	# --- Pul
	v.add_child(_label("PUL", 20, GOLD))
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 6)
	for a in [100000, 1000000, 100000000]:
		var b := _btn("+" + Data.money(a), _money.bind(a), Color(0.15, 0.6, 0.3))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r1.add_child(b)
	v.add_child(r1)
	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 6)
	amount_edit = LineEdit.new()
	amount_edit.placeholder_text = "Summa (minus ham mumkin)"
	amount_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	amount_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	amount_edit.custom_minimum_size = Vector2(0, 48)
	r2.add_child(amount_edit)
	r2.add_child(_btn("Qo'shish", _money_custom, Color(0.15, 0.6, 0.3), 120))
	v.add_child(r2)
	# --- Level
	v.add_child(_label("LEVEL / XP", 20, GOLD))
	var r3 := HBoxContainer.new()
	r3.add_theme_constant_override("separation", 6)
	level_edit = LineEdit.new()
	level_edit.placeholder_text = "Yangi level"
	level_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	level_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	level_edit.custom_minimum_size = Vector2(0, 48)
	r3.add_child(level_edit)
	r3.add_child(_btn("O'rnatish", _set_level, Color(0.18, 0.45, 0.9), 120))
	v.add_child(r3)
	var r4 := HBoxContainer.new()
	r4.add_theme_constant_override("separation", 6)
	r4.add_child(_btn("+1 level", _add_level.bind(1), Color(0.18, 0.45, 0.9)))
	r4.add_child(_btn("+10 level", _add_level.bind(10), Color(0.18, 0.45, 0.9)))
	r4.add_child(_btn("+1000 XP", _add_xp.bind(1000), Color(0.18, 0.45, 0.9)))
	for b in r4.get_children():
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(r4)
	# --- Tovar
	if not game.is_client:
		v.add_child(_label("TOVAR", 20, GOLD))
		for i in range(Data.PRODUCTS.size()):
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			row.add_child(ProdIcon.new(i, 48.0))
			var nl := _label(str(Data.PRODUCTS[i]["name"]), 20)
			nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row.add_child(nl)
			row.add_child(_btn("Javon +50", _stock.bind(i, 50), Color(0.8, 0.5, 0.08), 120))
			row.add_child(_btn("+3 quti", _boxes.bind(i, 3), Color(0.15, 0.6, 0.3), 100))
			v.add_child(row)
		v.add_child(_btn("Hamma javonni +100 ga to'ldirish", _fill_all, Color(0.8, 0.5, 0.08)))
	_refresh()

func close() -> void:
	closed.emit()
	queue_free()

func _label(t: String, sz := 20, col := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func _btn(t: String, cb: Callable, col: Color, w := 0) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(w, 48)
	b.add_theme_font_size_override("font_size", 18)
	for st in ["normal", "hover", "pressed", "focus"]:
		var s := StyleBoxFlat.new()
		s.bg_color = col.lightened(0.15) if st == "hover" else (col.darkened(0.25) if st == "pressed" else col)
		s.set_corner_radius_all(12)
		s.set_content_margin_all(8)
		b.add_theme_stylebox_override(st, s)
	b.pressed.connect(cb)
	return b

func _refresh() -> void:
	money_l.text = "Hamyon: " + Data.money(game.money)
	lv_l.text = "Level %d   (XP %d / %d)" % [Prog.level, Prog.xp, Prog.xp_need(Prog.level)]

func _money(a: int) -> void:
	game.admin_money(a)
	_refresh()

func _money_custom() -> void:
	var a := int(amount_edit.text.strip_edges())
	if a != 0:
		game.admin_money(a)
		amount_edit.text = ""
	_refresh()

func _set_level() -> void:
	var lv := int(level_edit.text.strip_edges())
	if lv >= 1:
		Prog.admin_set_level(lv)
		level_edit.text = ""
	_refresh()

func _add_level(n: int) -> void:
	Prog.admin_set_level(Prog.level + n)
	_refresh()

func _add_xp(n: int) -> void:
	Prog.add_xp(n)
	_refresh()

func _stock(i: int, q: int) -> void:
	game.admin_stock(i, q)

func _boxes(i: int, n: int) -> void:
	game.admin_boxes(i, n)

func _fill_all() -> void:
	for i in range(Data.PRODUCTS.size()):
		var cur: int = int(game.stock[i])
		if cur < 100:
			game.admin_stock(i, 100 - cur)
