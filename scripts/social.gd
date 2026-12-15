class_name Social
extends Control
# Reyting va Klan oynasi: profil (lvl, yulduz), o'yinchilar/klanlar reytingi, klan ochish/qo'shilish.
# Internet bo'lmasa so'rovlar navbatga tushadi va internet yonganida bajariladi.

signal closed

const GOLD := Color(1.0, 0.85, 0.25)
const GREY := Color(0.7, 0.75, 0.85)

var in_game := false
var tab := "profil"
var sub := "players"
var content: VBoxContainer
var status_l: Label
var msg_l: Label
var scroll: ScrollContainer
var tab_btns := {}
var name_edit: LineEdit
var code_edit: LineEdit
var _gen := 0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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
	sb.set_content_margin_all(18)
	sb.border_color = GOLD
	sb.set_border_width_all(2)
	p.add_theme_stylebox_override("panel", sb)
	cc.add_child(p)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(minf(680.0, get_viewport_rect().size.x - 60.0), 0)
	box.add_theme_constant_override("separation", 8)
	p.add_child(box)
	var top := HBoxContainer.new()
	var title := _label("Reyting va Klan", 30, GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var cb := _button("Yopish", _close, 20)
	cb.custom_minimum_size = Vector2(120, 48)
	top.add_child(cb)
	box.add_child(top)
	status_l = _label("", 16, GREY)
	box.add_child(status_l)
	msg_l = _label("", 18, Color(1, 0.8, 0.5))
	msg_l.visible = false
	box.add_child(msg_l)
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 8)
	for k in [["profil", "Profil"], ["reyting", "Reyting"], ["klan", "Klan"]]:
		var b := _button(k[1], _show_tab.bind(k[0]), 20)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 48)
		trow.add_child(b)
		tab_btns[k[0]] = b
	box.add_child(trow)
	scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, minf(420.0, get_viewport_rect().size.y - 260.0))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 8)
	scroll.add_child(content)
	box.add_child(scroll)
	FB.state_changed.connect(_on_fb_changed)
	FB.notice.connect(_on_notice)
	Prog.changed.connect(_on_prog_changed)
	_update_status()
	_show_tab("profil")
	FB.refresh_me()

func _exit_tree() -> void:
	if FB.state_changed.is_connected(_on_fb_changed):
		FB.state_changed.disconnect(_on_fb_changed)
	if FB.notice.is_connected(_on_notice):
		FB.notice.disconnect(_on_notice)
	if Prog.changed.is_connected(_on_prog_changed):
		Prog.changed.disconnect(_on_prog_changed)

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
	b.custom_minimum_size = Vector2(0, 52)
	b.add_theme_font_size_override("font_size", sz)
	b.pressed.connect(cb)
	return b

func _row(rank: int, title: String, right: String, mine: bool) -> Control:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.32, 0.18, 0.95) if mine else Color(0.12, 0.14, 0.2, 0.95)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(8)
	p.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	if rank > 0:
		var a := _label("#%d" % rank, 22, GOLD)
		a.custom_minimum_size = Vector2(56, 0)
		h.add_child(a)
	var b := _label(title, 22)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(b)
	var c := _label(right, 18, Color(0.75, 0.9, 1.0))
	c.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(c)
	return p

func _clear() -> void:
	for c in content.get_children():
		content.remove_child(c)
		c.queue_free()
	name_edit = null
	code_edit = null

func _close() -> void:
	closed.emit()
	queue_free()

func _alive(g: int) -> bool:
	return is_inside_tree() and g == _gen

# ------------------------------------------------ holat
func _update_status() -> void:
	var t := "Internet: bor" if FB.online else "Internet: yo'q (so'rovlar navbatda turadi)"
	var n := FB.queue_size()
	if n > 0:
		t += "   |   Navbatda: %d ta" % n
	if FB.last_error != "":
		t += "\n" + FB.last_error
	status_l.text = t
	status_l.add_theme_color_override("font_color", Color(0.6, 1, 0.7) if FB.online else Color(1, 0.75, 0.5))

func _on_fb_changed() -> void:
	_update_status()
	var typing := (name_edit != null and is_instance_valid(name_edit) and name_edit.has_focus()) or (code_edit != null and is_instance_valid(code_edit) and code_edit.has_focus())
	if (tab == "klan" or tab == "profil") and not typing:
		_show_tab(tab)

func _on_prog_changed() -> void:
	if tab == "profil":
		_show_tab("profil")

func _on_notice(m: String) -> void:
	msg_l.text = m
	msg_l.visible = m != ""

# ------------------------------------------------ sahifalar
func _show_tab(t: String) -> void:
	tab = t
	_gen += 1
	_clear()
	for k in tab_btns.keys():
		var b: Button = tab_btns[k]
		b.modulate = Color(1, 0.9, 0.4) if k == t else Color.WHITE
	_update_status()
	if t == "profil":
		_build_profile()
	elif t == "reyting":
		_build_rank()
	else:
		_build_clan()

func _build_profile() -> void:
	var lv := Prog.level
	content.add_child(_label(Net.player_name, 32, GOLD))
	content.add_child(_label("Daraja (lvl): %d" % lv, 28))
	var pb := ProgressBar.new()
	pb.min_value = 0
	pb.max_value = Prog.xp_need(lv)
	pb.value = Prog.xp
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(0, 26)
	content.add_child(pb)
	content.add_child(_label("XP: %d / %d" % [Prog.xp, Prog.xp_need(lv)], 18, GREY))
	content.add_child(_label("Supermarket yulduzi: %.1f / 5" % Prog.stars, 24))
	content.add_child(_label("Reyting balli: %d" % Prog.score(), 22, Color(0.7, 1, 0.8)))
	if FB.clan_id != "":
		content.add_child(_label("Klan: %s   (kod: %s)" % [FB.clan_name, FB.clan_id], 22))
	else:
		content.add_child(_label("Klan: yo'q  ('Klan' sahifasidan oching yoki qo'shiling)", 20, GREY))
	content.add_child(_label("Level qanday oshadi: javonga quti qo'yish +4 XP, tovar skanerlash +1, mijozga to'g'ri xizmat +10, do'konni yaxshilash +25. Ko'p o'yinchida ham har kim o'z levelini oshiradi. Reyting: avval level, keyin supermarket yulduzi hal qiladi.", 17, GREY))

func _sub_buttons() -> void:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	var b1 := _button("O'yinchilar", _set_sub.bind("players"), 20)
	var b2 := _button("Klanlar", _set_sub.bind("clans"), 20)
	b1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b1.modulate = Color(1, 0.9, 0.4) if sub == "players" else Color.WHITE
	b2.modulate = Color(1, 0.9, 0.4) if sub == "clans" else Color.WHITE
	r.add_child(b1)
	r.add_child(b2)
	content.add_child(r)

func _set_sub(s: String) -> void:
	sub = s
	_show_tab("reyting")

func _build_rank() -> void:
	var g := _gen
	_sub_buttons()
	var wait := _label("Yuklanmoqda...", 20, GREY)
	content.add_child(wait)
	var r: Dictionary
	if sub == "players":
		r = await FB.fetch_top_players()
	else:
		r = await FB.fetch_top_clans()
	if not _alive(g):
		return
	wait.queue_free()
	_update_status()
	var rows: Array = r["rows"]
	if r["offline"]:
		var t := "Internet yo'q yoki Firebase javob bermadi."
		t += " Oxirgi saqlangan reyting ko'rsatilmoqda." if rows.size() > 0 else " Reytingni ko'rish uchun internet kerak."
		content.add_child(_label(t, 18, Color(1, 0.75, 0.5)))
	if rows.is_empty() and not r["offline"]:
		content.add_child(_label("Hozircha hech kim yo'q. Birinchi bo'ling!", 20, GREY))
	var i := 0
	for row in rows:
		i += 1
		if sub == "players":
			var extra := "Lv %d  |  %.1f yulduz" % [int(row["level"]), float(row["stars"])]
			var nm := str(row["name"])
			if str(row["clanName"]) != "":
				nm += "  [%s]" % str(row["clanName"])
			content.add_child(_row(i, nm, extra, str(row["uid"]) == FB.uid))
		else:
			var extra2 := "%d/%d a'zo  |  ball %d" % [int(row["count"]), FB.MAX_CLAN, int(row["score"])]
			content.add_child(_row(i, str(row["name"]), extra2, str(row["id"]) == FB.clan_id))

func _build_clan() -> void:
	var g := _gen
	var pend := FB.pending_text()
	if pend != "":
		content.add_child(_label(pend, 20, Color(1, 0.85, 0.4)))
		content.add_child(_button("So'rovni bekor qilish", FB.cancel_clan_requests, 18))
	if FB.clan_id != "":
		content.add_child(_label("Klan: %s" % FB.clan_name, 30, GOLD))
		content.add_child(_label("Klan kodi: %s   (do'stlaringizga shu kodni bering - ular 'Kod bilan qo'shilish' orqali kiradi)" % FB.clan_id, 20, Color(0.7, 1, 0.8)))
		var wait := _label("A'zolar yuklanmoqda...", 18, GREY)
		content.add_child(wait)
		content.add_child(_button("Klandan chiqish", FB.leave_clan, 20))
		var r: Dictionary = await FB.fetch_clan_members(FB.clan_id)
		if not _alive(g):
			return
		var rows: Array = r["rows"]
		if r["offline"]:
			wait.text = "A'zolar ro'yxati uchun internet kerak."
		else:
			wait.text = "A'zolar: %d / %d" % [rows.size(), FB.MAX_CLAN]
		var i := 0
		for row in rows:
			i += 1
			content.add_child(_row(i, str(row["name"]), "Lv %d  |  %.1f yulduz" % [int(row["level"]), float(row["stars"])], str(row["uid"]) == FB.uid))
		return
	# klanda emas
	if pend == "":
		content.add_child(_label("Yangi klan ochish (nomi 2-20 belgi):", 18))
		name_edit = LineEdit.new()
		name_edit.placeholder_text = "Klan nomi"
		name_edit.max_length = 20
		name_edit.custom_minimum_size = Vector2(0, 50)
		name_edit.add_theme_font_size_override("font_size", 22)
		content.add_child(name_edit)
		content.add_child(_button("Klan ochish", _on_create, 20))
		content.add_child(_label("Do'stingiz klan kodi bo'lsa:", 18))
		code_edit = LineEdit.new()
		code_edit.placeholder_text = "Klan kodi (masalan K7QX2M)"
		code_edit.max_length = 8
		code_edit.custom_minimum_size = Vector2(0, 50)
		code_edit.add_theme_font_size_override("font_size", 22)
		content.add_child(code_edit)
		content.add_child(_button("Kod bilan qo'shilish", _on_join_code, 20))
	content.add_child(_label("Klanlar ro'yxati (bitta klanda 10 tagacha o'yinchi):", 18, GOLD))
	var wait2 := _label("Yuklanmoqda...", 18, GREY)
	content.add_child(wait2)
	var cr: Dictionary = await FB.fetch_top_clans()
	if not _alive(g):
		return
	wait2.queue_free()
	var crows: Array = cr["rows"]
	if cr["offline"]:
		content.add_child(_label("Internet yo'q - ro'yxat ko'rinmaydi. Klan ochsangiz yoki kod yozsangiz, so'rov navbatda turib internet yonganida bajariladi.", 17, Color(1, 0.75, 0.5)))
	var n := 0
	for row in crows:
		n += 1
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		var rw := _row(n, str(row["name"]), "%d/%d  |  ball %d" % [int(row["count"]), FB.MAX_CLAN, int(row["score"])], false)
		rw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(rw)
		if pend == "" and int(row["count"]) < FB.MAX_CLAN:
			var jb := _button("Kirish", _join_id.bind(str(row["id"])), 18)
			jb.custom_minimum_size = Vector2(100, 48)
			h.add_child(jb)
		content.add_child(h)

func _on_create() -> void:
	if name_edit != null:
		FB.create_clan(name_edit.text)

func _on_join_code() -> void:
	if code_edit != null:
		FB.join_clan(code_edit.text)

func _join_id(id: String) -> void:
	FB.join_clan(id)
