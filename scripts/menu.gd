extends Control
# Asosiy menyu: foydalanuvchi bergan dizayn rasmi + ustiga ko'rinmas tugmalar.

const IMG := Vector2(1672, 941)
const RECTS := {
	"davom": Rect2(107, 397, 460, 98),
	"yangi": Rect2(107, 514, 460, 88),
	"sozlama": Rect2(107, 622, 460, 76),
	"stat": Rect2(107, 710, 460, 76),
	"chiqish": Rect2(107, 797, 460, 77),
}

var bg: TextureRect
var art: TextureRect
var hits := {}
var overlay: Control
var new_game := false
var soc_btn: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tex: Texture2D = load("res://assets/ui/menu.jpg")
	bg = TextureRect.new()
	bg.texture = tex
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.modulate = Color(0.3, 0.3, 0.3)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	art = TextureRect.new()
	art.texture = tex
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art)
	for k in RECTS.keys():
		hits[k] = _hit_button(k)
	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)
	soc_btn = _button("Reyting va Klan", _open_social, 24)
	soc_btn.custom_minimum_size = Vector2(300, 64)
	var sbn := StyleBoxFlat.new()
	sbn.bg_color = Color(0.85, 0.6, 0.1, 0.95)
	sbn.set_corner_radius_all(18)
	sbn.set_content_margin_all(10)
	soc_btn.add_theme_stylebox_override("normal", sbn)
	var sbh := sbn.duplicate() as StyleBoxFlat
	sbh.bg_color = Color(1.0, 0.72, 0.2, 1.0)
	soc_btn.add_theme_stylebox_override("hover", sbh)
	soc_btn.add_theme_stylebox_override("pressed", sbh)
	soc_btn.add_theme_color_override("font_color", Color(0.1, 0.07, 0.0))
	add_child(soc_btn)
	soc_btn.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 24)
	resized.connect(_layout)
	_layout()
	FB.auth_lost.connect(_show_login)
	if not FB.logged_in():
		_show_login()
	if Net.notice != "":
		var n: String = Net.notice
		Net.notice = ""
		_message(n)

func _layout() -> void:
	var vs := size
	var s := minf(vs.x / IMG.x, vs.y / IMG.y)
	var sz := IMG * s
	var off := (vs - sz) / 2.0
	art.position = off
	art.size = sz
	for k in hits.keys():
		var r: Rect2 = RECTS[k]
		var b: Button = hits[k]
		b.position = off + r.position * s
		b.size = r.size * s

func _hit_button(key: String) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	var empty := StyleBoxEmpty.new()
	var hov := StyleBoxFlat.new()
	hov.bg_color = Color(1, 1, 1, 0.10)
	hov.set_corner_radius_all(22)
	var prs := StyleBoxFlat.new()
	prs.bg_color = Color(1, 1, 1, 0.22)
	prs.set_corner_radius_all(22)
	b.add_theme_stylebox_override("normal", empty)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", prs)
	b.add_theme_stylebox_override("focus", empty)
	b.add_theme_stylebox_override("disabled", empty)
	b.pressed.connect(_on_hit.bind(key))
	add_child(b)
	return b

func _show_login() -> void:
	close_popup()
	var lg := Login.new()
	lg.done.connect(close_popup)
	overlay.add_child(lg)

func _on_hit(key: String) -> void:
	if (key == "davom" or key == "yangi") and not FB.logged_in():
		_show_login()
		return
	match key:
		"davom":
			new_game = false
			_choose_mode()
		"yangi":
			new_game = true
			_choose_mode()
		"sozlama":
			_settings()
		"stat":
			_stats()
		"chiqish":
			get_tree().quit()

# ------------------------------------------------ Oyna yordamchilari
func _label(t: String, sz := 20, col := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func _button(t: String, cb: Callable, sz := 22) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(0, 56)
	b.add_theme_font_size_override("font_size", sz)
	b.pressed.connect(cb)
	return b

func close_popup() -> void:
	for c in overlay.get_children():
		overlay.remove_child(c)
		c.queue_free()

func open_popup(title: String) -> VBoxContainer:
	close_popup()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(cc)
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.08, 0.12, 0.97)
	sb.set_corner_radius_all(18)
	sb.set_content_margin_all(22)
	sb.border_color = Color(1.0, 0.8, 0.2)
	sb.set_border_width_all(2)
	p.add_theme_stylebox_override("panel", sb)
	cc.add_child(p)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(560, 0)
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	v.add_child(_label(title, 30, Color(1.0, 0.85, 0.25)))
	return v

func _message(t: String) -> void:
	var v := open_popup("Xabar")
	v.add_child(_label(t, 22))
	v.add_child(_button("Yopish", close_popup))

# ------------------------------------------------ O'yin turi
func _choose_mode() -> void:
	var v := open_popup("O'yin turi")
	if new_game:
		v.add_child(_label("Yangi o'yin: eski saqlangan natija o'chiriladi.", 18, Color(1, 0.7, 0.5)))
	elif not FileAccess.file_exists("user://save.json"):
		v.add_child(_label("Saqlangan o'yin yo'q - yangi o'yin boshlanadi.", 18, Color(0.8, 0.9, 1)))
	v.add_child(_button("Yakka o'yin", _start_solo))
	v.add_child(_button("Ko'p o'yinchi (Hotspot / WiFi)", _open_lobby))
	v.add_child(_button("Orqaga", close_popup, 18))

func _start_solo() -> void:
	Net.leave()
	Net.new_game = new_game
	get_tree().change_scene_to_file("res://scenes/main.tscn")

func _open_social() -> void:
	if not FB.logged_in():
		_show_login()
		return
	close_popup()
	var sc := Social.new()
	sc.closed.connect(close_popup)
	overlay.add_child(sc)

func _open_lobby() -> void:
	close_popup()
	var lb := Lobby.new()
	lb.new_game = new_game
	lb.closed.connect(close_popup)
	overlay.add_child(lb)

# ------------------------------------------------ Sozlamalar
func _settings() -> void:
	var v := open_popup("Sozlamalar")
	v.add_child(_label("O'yinchi ismi (ko'p o'yinchida ko'rinadi):", 18))
	var ne := LineEdit.new()
	ne.text = Net.player_name
	ne.max_length = 16
	ne.custom_minimum_size = Vector2(0, 52)
	ne.add_theme_font_size_override("font_size", 22)
	ne.text_changed.connect(_on_name_changed)
	v.add_child(ne)
	v.add_child(_label("Ovoz balandligi:", 18))
	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 1.0
	sl.step = 0.05
	sl.value = Net.volume
	sl.custom_minimum_size = Vector2(0, 36)
	sl.value_changed.connect(_on_volume_changed)
	v.add_child(sl)
	v.add_child(_label("Akkaunt: %s" % (FB.login_name if FB.login_name != "" else "-"), 18, Color(0.7, 1, 0.8)))
	v.add_child(_button("Akkauntdan chiqish", _logout, 18))
	v.add_child(_button("Saqlash va yopish", _save_settings_close))

func _logout() -> void:
	FB.logout()

func _on_name_changed(t: String) -> void:
	var n := t.strip_edges()
	Net.player_name = n if n != "" else "O'yinchi"

func _on_volume_changed(x: float) -> void:
	Net.volume = x
	Net.apply_volume()

func _save_settings_close() -> void:
	Net.save_settings()   # ism o'zgarsa Firebase ga ham yuboriladi
	close_popup()

# ------------------------------------------------ Statistika
func _stats() -> void:
	var v := open_popup("Statistika")
	v.add_child(_label("Daraja (lvl): %d   (XP %d/%d)" % [Prog.level, Prog.xp, Prog.xp_need(Prog.level)], 24, Color(0.6, 1, 0.8)))
	v.add_child(_label("Reyting balli: %d" % Prog.score(), 22))
	var money := 0
	var served := 0
	var rating := 0.0
	var found := false
	if FileAccess.file_exists("user://save.json"):
		var f := FileAccess.open("user://save.json", FileAccess.READ)
		if f != null:
			var d = JSON.parse_string(f.get_as_text())
			if typeof(d) == TYPE_DICTIONARY:
				found = true
				money = int(d.get("money", 0))
				served = int(d.get("served", 0))
				rating = float(d.get("rating", 0.0))
	if found:
		v.add_child(_label("Pul: " + Data.money(money), 24))
		v.add_child(_label("Xizmat ko'rsatilgan mijozlar: %d" % served, 24))
		v.add_child(_label("Reyting: %.1f / 5" % rating, 24))
	else:
		v.add_child(_label("Hali natijalar yo'q. O'ynashni boshlang!", 22))
	v.add_child(_button("Yopish", close_popup))
