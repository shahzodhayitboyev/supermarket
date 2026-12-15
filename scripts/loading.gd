extends Control
# Yuklanish ekrani: splash rasmi ustida animatsiyali bar va foiz (haqiqiy yuklanishga bog'langan).

const IMG := Vector2(1672, 941)
const MIN_TIME := 2.4
const PATHS := [
	"res://models/supermarket/scene.gltf",
	"res://models/man.glb",
	"res://models/figure.glb",
	"res://scenes/main.tscn",
]
const PANEL := Rect2(470, 645, 805, 127)
const TITLE := Rect2(485, 648, 667, 56)
const BAR := Rect2(485, 712, 667, 40)
const PCT := Rect2(1160, 712, 105, 40)

var bg: TextureRect
var art: TextureRect
var panel: Panel
var title_l: Label
var bar_bg: Panel
var bar_fill: Panel
var pct_l: Label
var t := 0.0
var shown := 0.0
var done := false
var scale_k := 1.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tex: Texture2D = load("res://assets/ui/splash.png")
	bg = TextureRect.new()
	bg.texture = tex
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.modulate = Color(0.3, 0.3, 0.3)
	add_child(bg)
	art = TextureRect.new()
	art.texture = tex
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(art)
	panel = Panel.new()
	panel.add_theme_stylebox_override("panel", _box(Color(0, 0, 0, 0.5), 26, Color(0, 0, 0, 0), 0))
	art.add_child(panel)
	title_l = _label()
	art.add_child(title_l)
	bar_bg = Panel.new()
	bar_bg.add_theme_stylebox_override("panel", _box(Color(0.02, 0.02, 0.02, 0.95), 20, Color(0.55, 0.55, 0.55), 3))
	art.add_child(bar_bg)
	bar_fill = Panel.new()
	bar_fill.add_theme_stylebox_override("panel", _box(Color(0.35, 0.95, 0.1), 16, Color(0.7, 1.0, 0.4), 2))
	art.add_child(bar_fill)
	pct_l = _label()
	pct_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	art.add_child(pct_l)
	for p in PATHS:
		ResourceLoader.load_threaded_request(p)
	resized.connect(_layout)
	_layout()

func _box(c: Color, r: int, bc: Color, bw: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(r)
	sb.border_color = bc
	sb.set_border_width_all(bw)
	return sb

func _label() -> Label:
	var l := Label.new()
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 8)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

func _layout() -> void:
	var vs := size
	scale_k = minf(vs.x / IMG.x, vs.y / IMG.y)
	art.size = IMG * scale_k
	art.position = (vs - art.size) / 2.0
	_place(panel, PANEL)
	_place(title_l, TITLE)
	_place(bar_bg, BAR)
	_place(pct_l, PCT)
	title_l.add_theme_font_size_override("font_size", int(44 * scale_k))
	pct_l.add_theme_font_size_override("font_size", int(38 * scale_k))
	title_l.add_theme_constant_override("outline_size", int(8 * scale_k))
	pct_l.add_theme_constant_override("outline_size", int(8 * scale_k))
	_update_bar()

func _place(c: Control, r: Rect2) -> void:
	c.position = r.position * scale_k
	c.size = r.size * scale_k

func _update_bar() -> void:
	var pad := 5.0
	var full := (BAR.size.x - pad * 2.0) * scale_k
	bar_fill.position = (BAR.position + Vector2(pad, pad)) * scale_k
	bar_fill.size = Vector2(maxf(full * shown, 0.0), (BAR.size.y - pad * 2.0) * scale_k)
	bar_fill.visible = shown > 0.01
	pct_l.text = "%d%%" % int(round(shown * 100.0))

func _process(delta: float) -> void:
	if done:
		return
	t += delta
	var real := 0.0
	var all_ok := true
	for p in PATHS:
		var prog := []
		var st := ResourceLoader.load_threaded_get_status(p, prog)
		if st == ResourceLoader.THREAD_LOAD_LOADED or st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			real += 1.0
		else:
			all_ok = false
			if prog.size() > 0:
				real += float(prog[0])
	real /= float(PATHS.size())
	var target := minf(real, clampf(t / MIN_TIME, 0.0, 1.0))
	shown = move_toward(shown, target, delta * 0.9)
	var dots := ".".repeat(int(t * 3.0) % 4)
	title_l.text = "Yuklanmoqda" + dots
	_update_bar()
	if all_ok and t >= MIN_TIME and shown >= 0.999:
		done = true
		get_tree().change_scene_to_file("res://scenes/menu.tscn")
