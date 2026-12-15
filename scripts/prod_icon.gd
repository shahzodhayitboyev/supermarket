class_name ProdIcon
extends Control
# Mahsulot rasmi: kod bilan chiziladi (tashqi rasm fayli kerak emas).
# idx - Data.PRODUCTS dagi tartib raqami.

var idx := 0:
	set(v):
		idx = v
		queue_redraw()

var u := 1.0
var o := Vector2.ZERO

func _init(i: int = 0, sz: float = 72.0) -> void:
	idx = i
	custom_minimum_size = Vector2(sz, sz)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _p(x: float, y: float) -> Vector2:
	return o + Vector2(x, y) * u

func _rect(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(_p(x, y), Vector2(w, h) * u), c)

func _circ(x: float, y: float, r: float, c: Color) -> void:
	draw_circle(_p(x, y), r * u, c)

func _ell(cx: float, cy: float, rx: float, ry: float, c: Color, rot := 0.0) -> void:
	var pts := PackedVector2Array()
	for i in range(28):
		var a := TAU * float(i) / 28.0
		var v := Vector2(cos(a) * rx, sin(a) * ry).rotated(rot)
		pts.append(_p(cx + v.x, cy + v.y))
	draw_colored_polygon(pts, c)

func _poly(arr: Array, c: Color) -> void:
	var pts := PackedVector2Array()
	for v in arr:
		pts.append(_p(v.x, v.y))
	draw_colored_polygon(pts, c)

func _line(a: Vector2, b: Vector2, w: float, c: Color) -> void:
	draw_line(_p(a.x, a.y), _p(b.x, b.y), maxf(1.0, w * u), c, true)

func _draw() -> void:
	var s := minf(size.x, size.y)
	if s <= 0.0:
		return
	u = s / 100.0
	o = (size - Vector2(s, s)) / 2.0
	var pc := Color(0.6, 0.6, 0.6)
	if idx >= 0 and idx < Data.PRODUCTS.size():
		pc = Data.PRODUCTS[idx]["color"]
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.13, 0.17, 0.26)
	bg.set_corner_radius_all(int(16.0 * u))
	bg.border_color = pc.lerp(Color.WHITE, 0.2)
	bg.set_border_width_all(maxi(1, int(2.0 * u)))
	draw_style_box(bg, Rect2(o, Vector2(s, s)))
	_ell(50, 88, 26, 5, Color(0, 0, 0, 0.3))
	match idx:
		0:  # Non
			_ell(50, 58, 36, 24, Color(0.78, 0.5, 0.2))
			_ell(50, 54, 33, 21, Color(0.9, 0.65, 0.3))
			for k in range(3):
				_line(Vector2(34 + k * 13, 46), Vector2(42 + k * 13, 62), 3.5, Color(0.72, 0.45, 0.18))
		1:  # Sut
			_rect(30, 40, 40, 46, Color(0.95, 0.97, 1.0))
			_poly([Vector2(30, 40), Vector2(40, 24), Vector2(60, 24), Vector2(70, 40)], Color(0.75, 0.85, 0.98))
			_rect(40, 18, 20, 7, Color(0.35, 0.55, 0.9))
			_rect(30, 58, 40, 16, Color(0.3, 0.55, 0.95))
			_circ(50, 66, 5, Color.WHITE)
		2:  # Suv
			_rect(37, 34, 26, 54, Color(0.55, 0.8, 0.98))
			_rect(44, 20, 12, 15, Color(0.6, 0.84, 0.99))
			_rect(42, 13, 16, 8, Color(0.15, 0.35, 0.8))
			_rect(37, 52, 26, 18, Color(0.95, 0.98, 1.0))
			_circ(50, 61, 5, Color(0.3, 0.6, 0.95))
		3:  # Olma
			_circ(40, 58, 24, Color(0.85, 0.15, 0.15))
			_circ(60, 58, 24, Color(0.85, 0.15, 0.15))
			_circ(50, 64, 26, Color(0.85, 0.15, 0.15))
			_circ(38, 50, 6, Color(1.0, 0.6, 0.6, 0.7))
			_line(Vector2(50, 38), Vector2(53, 22), 4.0, Color(0.4, 0.25, 0.1))
			_ell(62, 27, 11, 5, Color(0.25, 0.7, 0.25), -0.5)
		4:  # Sharbat
			_rect(28, 36, 44, 50, Color(0.98, 0.6, 0.1))
			_rect(28, 36, 44, 10, Color(0.85, 0.45, 0.05))
			_line(Vector2(60, 36), Vector2(66, 16), 3.5, Color.WHITE)
			_line(Vector2(66, 16), Vector2(78, 16), 3.5, Color.WHITE)
			_circ(50, 64, 11, Color(1.0, 0.88, 0.35))
			_circ(50, 64, 7, Color(1.0, 0.65, 0.1))
		5:  # Pechenye
			_circ(50, 54, 32, Color(0.8, 0.55, 0.25))
			_circ(50, 54, 28, Color(0.92, 0.7, 0.38))
			for c in [Vector2(40, 44), Vector2(58, 42), Vector2(50, 56), Vector2(36, 62), Vector2(62, 62), Vector2(50, 70)]:
				_circ(c.x, c.y, 4.2, Color(0.3, 0.17, 0.08))
		6:  # Makaron
			_rect(28, 24, 44, 62, Color(0.95, 0.8, 0.2))
			_poly([Vector2(28, 24), Vector2(34, 18), Vector2(40, 24), Vector2(46, 18), Vector2(52, 24), Vector2(58, 18), Vector2(64, 24), Vector2(70, 18), Vector2(72, 24)], Color(0.85, 0.65, 0.1))
			_rect(34, 42, 32, 28, Color(1.0, 0.95, 0.7))
			for k in range(3):
				_line(Vector2(39 + k * 10, 48), Vector2(45 + k * 10, 64), 3.0, Color(0.85, 0.55, 0.1))
		7:  # Shokolad
			_rect(26, 26, 48, 60, Color(0.38, 0.2, 0.1))
			for r in range(4):
				for c in range(3):
					_rect(29 + c * 15.3, 41 + r * 11.0, 13, 9, Color(0.52, 0.29, 0.14))
			_rect(26, 26, 48, 12, Color(0.95, 0.75, 0.2))
			_rect(26, 31, 48, 2, Color(1.0, 0.92, 0.55))
		_:
			_circ(50, 54, 28, pc)
