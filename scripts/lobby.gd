class_name Lobby
extends Control
# Ko'p o'yinchi lobbisi: o'yinga darrov kirmaydi - avval xona ochiladi / topiladi,
# hamma yig'ilgach xona egasi "O'yinni boshlash" ni bosadi.

signal closed

var new_game := false
var box: VBoxContainer
var mode := ""
var ip_edit: LineEdit
var status_l: Label
var list_box: VBoxContainer
var players_l: Label
var rooms_sig := ""
var _t := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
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
	sb.border_color = Color(0.3, 0.9, 0.4)
	sb.set_border_width_all(2)
	p.add_theme_stylebox_override("panel", sb)
	cc.add_child(p)
	box = VBoxContainer.new()
	box.custom_minimum_size = Vector2(640, 0)
	box.add_theme_constant_override("separation", 10)
	p.add_child(box)
	Net.peers_changed.connect(_refresh_players)
	Net.join_failed.connect(_on_join_failed)
	Net.joined.connect(_on_joined)
	_show_choose()

# ------------------------------------------------ yordamchilar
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

func _reset(title: String) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	status_l = null
	players_l = null
	list_box = null
	ip_edit = null
	box.add_child(_label(title, 30, Color(0.5, 1.0, 0.6)))

func _close() -> void:
	Net.leave()
	closed.emit()
	queue_free()

# ------------------------------------------------ 1) tanlash
func _show_choose() -> void:
	mode = "choose"
	Net.leave()
	_reset("Ko'p o'yinchi (oflayn)")
	box.add_child(_label("Internet shart emas: bitta telefonda Hotspot yoqing, qolganlar shu hotspotga WiFi orqali ulansin (yoki hamma bitta WiFi tarmoqda bo'lsin).\nXona egasi - kassir, qolganlar - omborchi: zakaz berib, qutilarni javonga qo'yadi.", 18, Color(0.85, 0.9, 1)))
	box.add_child(_label("Sizning ismingiz:", 18))
	var ne := LineEdit.new()
	ne.text = Net.player_name
	ne.max_length = 16
	ne.custom_minimum_size = Vector2(0, 52)
	ne.add_theme_font_size_override("font_size", 22)
	ne.text_changed.connect(_on_name_changed)
	box.add_child(ne)
	box.add_child(_button("Xona ochish (Host)", _show_host))
	box.add_child(_button("Xonaga qo'shilish", _show_join))
	box.add_child(_button("Orqaga", _close, 18))

# ------------------------------------------------ 2) host
func _show_host() -> void:
	if not Net.host_room(Net.player_name + " xonasi"):
		_show_choose()
		var l := _label("Xona ochilmadi (port band yoki tarmoq yo'q).", 18, Color(1, 0.6, 0.5))
		box.add_child(l)
		return
	mode = "host"
	_reset("Xona ochiq")
	box.add_child(_label("Boshqa telefonlar xonani avtomatik topadi. Topilmasa, ularga shu IP manzilni yozdiring:", 18, Color(0.85, 0.9, 1)))
	var ips := Net.local_ips()
	var txt := ", ".join(ips) if ips.size() > 0 else "IP topilmadi - Hotspot yoki WiFi yoqilganini tekshiring"
	box.add_child(_label(txt, 30, Color(1.0, 0.85, 0.25)))
	players_l = _label("", 22)
	box.add_child(players_l)
	_refresh_players()
	box.add_child(_button("O'yinni boshlash", _start_pressed))
	box.add_child(_button("Xonani yopish", _show_choose, 18))

func _start_pressed() -> void:
	Net.new_game = new_game
	Net.start_game()

func _refresh_players() -> void:
	if players_l == null or not is_instance_valid(players_l):
		return
	var ids: Array = Net.players.keys()
	ids.sort()
	var t := "O'yinchilar (%d/%d):\n" % [ids.size(), Net.MAX_PLAYERS]
	for id in ids:
		var tag := "  (xona egasi)" if int(id) == 1 else ""
		t += "  - %s%s\n" % [Net.players[id]["name"], tag]
	players_l.text = t

# ------------------------------------------------ 3) qo'shilish
func _show_join() -> void:
	mode = "join"
	Net.start_browse()
	_reset("Xonaga qo'shilish")
	status_l = _label("Xonalar qidirilmoqda...", 18, Color(0.85, 0.9, 1))
	box.add_child(status_l)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 150)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_box = VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 6)
	sc.add_child(list_box)
	box.add_child(sc)
	box.add_child(_label("Xona topilmasa, host IP manzilini yozing:", 18))
	ip_edit = LineEdit.new()
	ip_edit.placeholder_text = "masalan 192.168.43.1"
	ip_edit.custom_minimum_size = Vector2(0, 52)
	ip_edit.add_theme_font_size_override("font_size", 22)
	box.add_child(ip_edit)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var b1 := _button("Ulanish", _connect_pressed)
	b1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b2 := _button("Hotspot IP", _fill_hotspot, 18)
	b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(b1)
	row.add_child(b2)
	box.add_child(row)
	box.add_child(_button("Orqaga", _show_choose, 18))
	rooms_sig = ""

func _on_name_changed(t: String) -> void:
	var n := t.strip_edges()
	Net.player_name = n if n != "" else "O'yinchi"
	Net.save_settings()

func _fill_hotspot() -> void:
	if ip_edit != null:
		ip_edit.text = "192.168.43.1"

func _connect_pressed() -> void:
	if ip_edit != null:
		_connect_ip(ip_edit.text)

func _connect_ip(ip: String) -> void:
	var t := ip.strip_edges()
	if t == "":
		if status_l != null:
			status_l.text = "IP manzilni yozing."
		return
	if status_l != null:
		status_l.text = "Ulanmoqda: %s ..." % t
	if not Net.join_room(t):
		if status_l != null:
			status_l.text = "Ulanib bo'lmadi. IP ni tekshiring."

func _on_join_failed(msg: String) -> void:
	_show_join()
	if status_l != null:
		status_l.text = msg
		status_l.add_theme_color_override("font_color", Color(1, 0.6, 0.5))

func _on_joined() -> void:
	if mode == "wait" or Net.is_host:
		return
	mode = "wait"
	Net.stop_browse()
	_reset("Xonadasiz")
	players_l = _label("", 22)
	box.add_child(players_l)
	_refresh_players()
	box.add_child(_label("Xona egasi o'yinni boshlashini kuting...", 20, Color(1.0, 0.85, 0.25)))
	box.add_child(_button("Chiqish", _show_choose, 18))

func _process(delta: float) -> void:
	if mode != "join" or list_box == null:
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.5
	var sig := ",".join(PackedStringArray(Net.rooms.keys())) + str(Net.rooms.size())
	for k in Net.rooms.keys():
		sig += str(Net.rooms[k]["count"]) + str(Net.rooms[k]["name"])
	if sig == rooms_sig:
		return
	rooms_sig = sig
	for c in list_box.get_children():
		list_box.remove_child(c)
		c.queue_free()
	if Net.rooms.is_empty():
		list_box.add_child(_label("Hozircha xona topilmadi...", 18, Color(0.7, 0.7, 0.7)))
		return
	for ip in Net.rooms.keys():
		var r: Dictionary = Net.rooms[ip]
		var b := _button("%s  -  %s  (%d/%d)" % [r["name"], r["host"], int(r["count"]), Net.MAX_PLAYERS], _connect_ip.bind(str(ip)), 20)
		list_box.add_child(b)
