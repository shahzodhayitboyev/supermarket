extends Node
# O'yinchi taraqqiyoti: daraja (lvl), XP va do'kon yulduzi.
# Telefonda saqlanadi, FB (Firebase) ga oflayn navbat orqali yuboriladi.

signal leveled_up(lv: int)
signal changed

const SAVE := "user://progress.json"

var level := 1
var xp := 0
var stars := 4.0       # o'z supermarketining reytingi (1..5)
var dirty := false     # Firebase ga yuborilmagan o'zgarish bor

static func xp_need(lv: int) -> int:
	return 40 + 30 * (lv - 1) + 5 * (lv - 1) * (lv - 1)

# Reyting balli: avval daraja, keyin yulduz hal qiladi (yulduz*100 < 1000)
func score() -> int:
	return level * 1000 + int(clampf(stars, 0.0, 5.0) * 100.0)

func _ready() -> void:
	_load()

func add_xp(n: int) -> void:
	if n <= 0:
		return
	xp += n
	var up := false
	while xp >= xp_need(level):
		xp -= xp_need(level)
		level += 1
		up = true
		leveled_up.emit(level)
	dirty = true
	_save()
	changed.emit()
	if up:
		FB.request_profile_sync()

# Akkauntga kirganda serverdagi level/XP telefondagidan katta bo'lsa shuni olamiz
func adopt(lv: int, x: int) -> void:
	if lv > level or (lv == level and x > xp):
		level = maxi(1, lv)
		xp = maxi(0, x)
		_save()
		changed.emit()

# ADMIN: levelni xohlagancha o'rnatish
func admin_set_level(lv: int) -> void:
	level = clampi(lv, 1, 100000)
	xp = 0
	dirty = true
	_save()
	changed.emit()
	FB.request_profile_sync()

func set_stars(s: float) -> void:
	var v := clampf(s, 1.0, 5.0)
	if absf(v - stars) < 0.001:
		return
	stars = v
	dirty = true
	_save()
	changed.emit()

func _save() -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"level": level, "xp": xp, "stars": stars}))

func _load() -> void:
	if not FileAccess.file_exists(SAVE):
		_import_old_rating()
		return
	var f := FileAccess.open(SAVE, FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) == TYPE_DICTIONARY:
		level = maxi(1, int(d.get("level", 1)))
		xp = maxi(0, int(d.get("xp", 0)))
		stars = clampf(float(d.get("stars", 4.0)), 1.0, 5.0)

# Eski saqlangan o'yin bo'lsa, undagi reytingni yulduz sifatida olamiz
func _import_old_rating() -> void:
	if not FileAccess.file_exists("user://save.json"):
		return
	var f := FileAccess.open("user://save.json", FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) == TYPE_DICTIONARY:
		stars = clampf(float(d.get("rating", 4.0)), 1.0, 5.0)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save()
