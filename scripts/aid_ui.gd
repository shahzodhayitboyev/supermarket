class_name AidUI
extends Control
# KLAN YORDAMI oynasi: yordam berish, so'rov yuborish, so'rovlarim, yordamchilar reytingi, cheklar.

signal closed

const GOLD := Color(1.0, 0.85, 0.25)
const GREY := Color(0.7, 0.75, 0.85)
const GREEN := Color(0.15, 0.6, 0.3)
const BLUE := Color(0.18, 0.45, 0.9)
const RED := Color(0.75, 0.22, 0.22)
const INK := Color(0.1, 0.1, 0.13)

var game
var tab := "help"
var init_p := -1
var init_n := 1
var content: VBoxContainer
var scroll: ScrollContainer
var msg_l: Label
var money_l: Label
var tab_btns := {}
var qty: Array = []
var qty_labels: Array = []
var tot_labels: Array = []
var receipt_layer: Control = null
var _gen := 0

# Chek tagidagi shtrix-kod (chek raqamidan hosil bo'ladi)
class Barcode extends Control:
	var seed_s := ""
	func _init(s: String = "") -> void:
		seed_s = s
		custom_minimum_size = Vector2(0, 46)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(seed_s)
		var x := 0.0
		while x < size.x:
			var w := float(rng.randi_range(1, 4)) * 1.6
			if x + w > size.x:
				break
			draw_rect(Rect2(x, 0, w, size.y), Color(0.08, 0.08, 0.1))
			x += w + float(rng.randi_range(1, 3)) * 1.6

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in range(Data.PRODUCTS.size()):
		qty.append(1)
	if init_p >= 0 and init_p < qty.size():
		qty[init_p] = clampi(init_n, 1, 5)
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
	sb.bg_color = Color(0.07, 0.08, 0.12, 0.98)
	sb.set_corner_radius_all(18)
	sb.set_content_margin_all(16)
	sb.border_color = GOLD
	sb.set_border_width_all(2)
	p.add_theme_stylebox_override("panel", sb)
	cc.add_child(p)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(minf(700.0, vs.x - 40.0), 0)
	box.add_theme_constant_override("separation", 8)
	p.add_child(box)
	var top := HBoxContainer.new()
	var title := _label("Klan yordami", 28, GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var cb := _button("Yopish", close, 20, RED)
	cb.custom_minimum_size = Vector2(110, 46)
	top.add_child(cb)
	box.add_child(top)
	money_l = _label("", 19, GOLD)
	box.add_child(money_l)
	msg_l = _label("", 17, Color(1, 0.8, 0.5))
	msg_l.visible = false
	box.add_child(msg_l)
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 6)
	for k in [["help", "Yordam"], ["send", "So'rash"], ["mine", "Meniki"], ["board", "Reyting"], ["receipts", "Cheklar"]]:
		var b := _button(k[1], _show_tab.bind(k[0]), 17, BLUE)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 44)
		trow.add_child(b)
		tab_btns[k[0]] = b
	box.add_child(trow)
	scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, minf(430.0, vs.y - 250.0))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 8)
	scroll.add_child(content)
	box.add_child(scroll)
	Aid.changed.connect(_on_changed)
	Aid.notice.connect(_on_notice)
	Aid.fast = true
	Aid.poll()
	_show_tab(tab)

func _exit_tree() -> void:
	Aid.fast = false
	if Aid.changed.is_connected(_on_changed):
		Aid.changed.disconnect(_on_changed)
	if Aid.notice.is_connected(_on_notice):
		Aid.notice.disconnect(_on_notice)

func close() -> void:
	if receipt_layer != null and is_instance_valid(receipt_layer):
		receipt_layer.queue_free()
		receipt_layer = null
		return
	closed.emit()
	queue_free()

# ------------------------------------------------ yordamchilar
func _label(t: String, sz := 20, col := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func _button(t: String, cb: Callable, sz := 22, col := BLUE) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(0, 50)
	b.add_theme_font_size_override("font_size", sz)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.5))
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		var s := StyleBoxFlat.new()
		var c := col
		if st == "hover":
			c = col.lightened(0.15)
		elif st == "pressed":
			c = col.darkened(0.25)
		elif st == "disabled":
			c = Color(0.3, 0.33, 0.4)
		s.bg_color = c
		s.set_corner_radius_all(12)
		s.content_margin_left = 12
		s.content_margin_right = 12
		s.content_margin_top = 6
		s.content_margin_bottom = 6
		b.add_theme_stylebox_override(st, s)
	b.pressed.connect(cb)
	return b

func _card(highlight := false) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.14, 0.2, 0.95)
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(10)
	if highlight:
		sb.border_color = GOLD
		sb.set_border_width_all(2)
	p.add_theme_stylebox_override("panel", sb)
	return p

func _clear() -> void:
	for c in content.get_children():
		content.remove_child(c)
		c.queue_free()

func _on_notice(m: String) -> void:
	msg_l.text = m
	msg_l.visible = true

func _on_changed() -> void:
	money_l.text = "Hamyon: " + Data.money(game.money)
	if tab == "help" or tab == "mine" or tab == "receipts":
		var keep := scroll.scroll_vertical
		_rebuild()
		scroll.scroll_vertical = keep

func _show_tab(t: String) -> void:
	tab = t
	for k in tab_btns.keys():
		tab_btns[k].modulate = Color(1, 0.9, 0.4) if k == t else Color.WHITE
	_rebuild()

func _rebuild() -> void:
	_gen += 1
	money_l.text = "Hamyon: " + Data.money(game.money)
	_clear()
	if tab != "receipts" and not Aid.active():
		content.add_child(_label("Klan yordami uchun akkauntga kiring va klanga qo'shiling (yuqoridagi \"Reyting va klan\" tugmasi).", 19, GREY))
		return
	match tab:
		"help":
			_build_help()
		"send":
			_build_send()
		"mine":
			_build_mine()
		"board":
			_build_board()
		"receipts":
			_build_receipts()

func _icon_card(d: Dictionary, right: Control, status := "") -> Control:
	var card := _card()
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	card.add_child(h)
	h.add_child(ProdIcon.new(int(d["p"]), 76.0))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var n := int(d["n"])
	v.add_child(_label("%s  x%d quti" % [str(d["pname"]), n], 24))
	v.add_child(_label("%d dona  |  Summa: %s" % [n * Data.BOX_SIZE, Data.money(int(d["amount"]))], 18, GOLD))
	if status != "":
		v.add_child(_label(status, 16, GREY))
	if right != null:
		h.add_child(right)
	return card

# ------------------------------------------------ 1) Yordam berish
func _build_help() -> void:
	content.add_child(_label("Klandoshlaringiz so'ragan tovarlar. To'lasangiz +%d%% bonus va +%d XP olasiz." % [Aid.BONUS_PCT, Aid.HELP_XP], 17, GREY))
	if Aid.open_others.is_empty():
		content.add_child(_label("Hozircha so'rov yo'q. Klandosh so'rasa shu yerda rasmi va narxi bilan ko'rinadi.", 19, GREY))
		return
	for d in Aid.open_others:
		var amount := int(d["amount"])
		var b: Button
		if game.money >= amount:
			b = _button("TO'LASH", func(): Aid.pay(d), 22, GREEN)
		else:
			b = _button("Pul kam", func(): pass, 18, GREEN)
			b.disabled = true
		b.custom_minimum_size = Vector2(120, 56)
		var holder := VBoxContainer.new()
		holder.alignment = BoxContainer.ALIGNMENT_CENTER
		holder.add_child(b)
		var st := "So'ragan: %s  (%s)" % [str(d["fromName"]), Aid.ago(int(d.get("createdAt", 0)))]
		content.add_child(_icon_card(d, holder, st))

# ------------------------------------------------ 2) So'rov yuborish
func _build_send() -> void:
	qty_labels.clear()
	tot_labels.clear()
	content.add_child(_label("Puli yetmagan tovarni klandoshlardan so'rang. Ular rasm va narxni ko'rib to'laydi, tovar sizga yetkaziladi.", 17, GREY))
	content.add_child(_label("Ochiq so'rovlaringiz: %d / %d" % [Aid.mine_open().size(), Aid.MAX_OPEN], 17, GOLD))
	for i in range(Data.PRODUCTS.size()):
		content.add_child(_send_row(i))
	for i in range(Data.PRODUCTS.size()):
		_refresh_row(i)

func _send_row(i: int) -> Control:
	var pr: Dictionary = Data.PRODUCTS[i]
	var card := _card(i == init_p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	card.add_child(h)
	h.add_child(ProdIcon.new(i, 60.0))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	v.add_child(_label(str(pr["name"]), 22))
	var tot := _label("", 16, GOLD)
	v.add_child(tot)
	tot_labels.append(tot)
	var minus := _button("-", _step.bind(i, -1), 24, BLUE)
	minus.custom_minimum_size = Vector2(44, 44)
	h.add_child(minus)
	var nl := _label("1", 24)
	nl.custom_minimum_size = Vector2(28, 0)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(nl)
	qty_labels.append(nl)
	var plus := _button("+", _step.bind(i, 1), 24, BLUE)
	plus.custom_minimum_size = Vector2(44, 44)
	h.add_child(plus)
	var send := _button("SO'RASH", _do_send.bind(i), 18, Color(0.8, 0.55, 0.1))
	send.custom_minimum_size = Vector2(100, 46)
	h.add_child(send)
	return card

func _step(i: int, d: int) -> void:
	qty[i] = clampi(int(qty[i]) + d, 1, 5)
	_refresh_row(i)

func _refresh_row(i: int) -> void:
	if i >= qty_labels.size() or i >= tot_labels.size():
		return
	var n := int(qty[i])
	qty_labels[i].text = str(n)
	tot_labels[i].text = "%d dona | %s" % [n * Data.BOX_SIZE, Data.money(int(Data.PRODUCTS[i]["cost"]) * Data.BOX_SIZE * n)]

func _do_send(i: int) -> void:
	Aid.request(i, int(qty[i]))

# ------------------------------------------------ 3) Mening so'rovlarim
func _build_mine() -> void:
	if Aid.mine.is_empty():
		content.add_child(_label("Sizda ochiq so'rov yo'q. \"So'rash\" bo'limidan tovar so'rang.", 19, GREY))
		return
	for d in Aid.mine:
		var st := str(d.get("status", "open"))
		var right: Control = null
		var info := ""
		if st == "open":
			info = "Klandosh to'lashini kutmoqda... (%s)" % Aid.ago(int(d.get("createdAt", 0)))
			var cb := _button("Bekor", func(): Aid.cancel(d), 18, RED)
			cb.custom_minimum_size = Vector2(100, 46)
			right = cb
		else:
			info = "To'landi: %s. Tovar yetkazilmoqda..." % str(d.get("helperName", "?"))
		content.add_child(_icon_card(d, right, info))

# ------------------------------------------------ 4) Yordamchilar reytingi
func _build_board() -> void:
	content.add_child(_label("Yuklanmoqda...", 19, GREY))
	var g := _gen
	var rows: Array = await Aid.fetch_board()
	if g != _gen or not is_inside_tree():
		return
	_clear()
	content.add_child(_label("Klandagi eng yaxshi yordamchilar", 22, GOLD))
	if rows.is_empty():
		content.add_child(_label("Hali hech kim yordam bermagan. Birinchi bo'ling!", 19, GREY))
		return
	var rank := 1
	for r in rows:
		var card := _card(str(r.get("uid", "")) == FB.uid)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		card.add_child(h)
		var rk := _label("#%d" % rank, 24, GOLD)
		rk.custom_minimum_size = Vector2(52, 0)
		h.add_child(rk)
		var nm := _label(str(r["name"]), 22)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(nm)
		var rr := _label("%d marta | %s" % [int(r["count"]), Data.money(int(r["sum"]))], 17, Color(0.75, 0.9, 1.0))
		rr.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(rr)
		content.add_child(card)
		rank += 1

# ------------------------------------------------ 5) Cheklar
func _build_receipts() -> void:
	if Aid.receipts.is_empty():
		content.add_child(_label("Hali chek yo'q. Yordam bersangiz yoki yordam olsangiz chek shu yerda saqlanadi.", 19, GREY))
		return
	for rec in Aid.receipts:
		var card := _card()
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		card.add_child(h)
		h.add_child(ProdIcon.new(int(rec.get("p", 0)), 54.0))
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		var helper: bool = str(rec.get("role", "")) == "helper"
		v.add_child(_label("%s  %s x%d quti" % [str(rec.get("no", "")), str(rec.get("pname", "")), int(rec.get("n", 0))], 19))
		v.add_child(_label("%s  |  %s" % [Aid.fmt_time(int(rec.get("ts", 0))), "Siz to'ladingiz" if helper else "Sizga yordam berildi"], 15, GREY))
		var amt := _label(("-" if helper else "") + Data.money(int(rec.get("amount", 0))), 17, GOLD if not helper else Color(1, 0.6, 0.5))
		v.add_child(amt)
		var b := _button("Chek", show_receipt.bind(rec), 18, BLUE)
		b.custom_minimum_size = Vector2(86, 46)
		h.add_child(b)
		content.add_child(card)

# ------------------------------------------------ CHEK oynasi
func _ink(t: String, sz := 18, bold := false) -> Label:
	var l := _label(t, sz, INK)
	if bold:
		l.add_theme_color_override("font_outline_color", INK)
		l.add_theme_constant_override("outline_size", 1)
	return l

func _rline(parent: Control, left: String, right: String, sz := 17, bold := false) -> void:
	var h := HBoxContainer.new()
	var a := _ink(left, sz, bold)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(a)
	var b := _ink(right, sz, bold)
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(b)
	parent.add_child(h)

func _dash(parent: Control) -> void:
	var l := _ink("- - - - - - - - - - - - - - - - - - - - - -", 14)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.clip_text = true
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)

func show_receipt(rec: Dictionary) -> void:
	if receipt_layer != null and is_instance_valid(receipt_layer):
		receipt_layer.queue_free()
	var vs := get_viewport_rect().size
	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(layer)
	receipt_layer = layer
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.8)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(cc)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(minf(400.0, vs.x - 40.0), minf(vs.y - 40.0, 640.0))
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cc.add_child(sc)
	var paper := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.98, 0.97, 0.93)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(18)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 10
	paper.add_theme_stylebox_override("panel", sb)
	paper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(paper)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	paper.add_child(v)
	var helper: bool = str(rec.get("role", "")) == "helper"
	var t1 := _ink("SUPERMARKET", 26, true)
	t1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t1)
	var t2 := _ink("KLAN YORDAMI CHEKI", 18, true)
	t2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t2)
	_dash(v)
	_rline(v, "Chek:", "№ " + str(rec.get("no", "")), 17, true)
	_rline(v, "Sana:", Aid.fmt_time(int(rec.get("ts", 0))))
	_rline(v, "To'lovchi:", str(rec.get("helper", "?")))
	_rline(v, "Oluvchi:", str(rec.get("from", "?")))
	_dash(v)
	var item := HBoxContainer.new()
	item.add_theme_constant_override("separation", 10)
	item.add_child(ProdIcon.new(int(rec.get("p", 0)), 64.0))
	var iv := VBoxContainer.new()
	iv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item.add_child(iv)
	iv.add_child(_ink(str(rec.get("pname", "")), 22, true))
	iv.add_child(_ink("%d quti x %d dona" % [int(rec.get("n", 0)), Data.BOX_SIZE], 16))
	v.add_child(item)
	_rline(v, "Narx (1 dona):", Data.money(int(rec.get("unit_cost", 0))))
	_rline(v, "Jami dona:", str(int(rec.get("units", 0))))
	_dash(v)
	_rline(v, "JAMI:", Data.money(int(rec.get("amount", 0))), 22, true)
	if helper:
		_rline(v, "Rahmat bonusi:", "+" + Data.money(int(rec.get("bonus", 0))), 17)
		_rline(v, "Tajriba:", "+%d XP" % int(rec.get("xp", 0)), 17)
	else:
		_rline(v, "Holat:", "TO'LANDI", 17, true)
		_rline(v, "Yetkazish:", "sariq zonaga", 17)
	_dash(v)
	var thx := _ink("RAHMAT! KLAN BIRGA KUCHLI!", 17, true)
	thx.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(thx)
	v.add_child(Barcode.new(str(rec.get("no", "")) + str(rec.get("ts", 0))))
	var nol := _ink(str(rec.get("no", "")).replace("-", " ") + " " + str(int(rec.get("ts", 0)) % 100000), 14)
	nol.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(nol)
	var ok := _button("YOPISH", _close_receipt, 20, GREEN)
	v.add_child(ok)

func _close_receipt() -> void:
	if receipt_layer != null and is_instance_valid(receipt_layer):
		receipt_layer.queue_free()
	receipt_layer = null
