extends Node
# KLAN YORDAMI (autoload: Aid)
# Puli yetmagan o'yinchi tovar so'rovini klandoshlariga yuboradi. Puli bor klandosh
# tovar rasmi, miqdori va summani ko'radi, to'laydi - so'ragan odamga tovar yetkaziladi,
# ikkalasiga chek chiqadi. Yordam bergan +bonus va +XP oladi.
# Ma'lumot: Firestore  clans/{KOD}/aid/{id}   (firestore.rules ga qarang)

signal changed                       # ro'yxatlar yangilandi
signal notice(msg: String)           # kichik xabar (toast)
signal incoming(req: Dictionary)     # klandoshdan yangi so'rov keldi
signal receipt_ready(rec: Dictionary)  # chek tayyor

const MAX_OPEN := 3         # bir odamning ochiq so'rovlari
const EXPIRE := 86400       # 24 soatdan keyin so'rov eskiradi
const POLL := 12.0          # tekshirish oralig'i (soniya)
const POLL_FAST := 4.0      # yordam oynasi ochiq paytda
const BONUS_PCT := 10       # yordam bergan odamga qaytadigan bonus (%)
const HELP_XP := 15
const RECEIPTS := "user://receipts.json"
const MAX_RECEIPTS := 40

var open_others: Array = []   # klandoshlarning ochiq so'rovlari
var mine: Array = []          # o'zimning ochiq / to'langan so'rovlarim
var board: Array = []         # yordamchilar reytingi
var receipts: Array = []
var fast := false
var game = null               # main.gd (do'kon egasi bo'lsa)

var _t := 3.0
var _busy := false
var _pay_busy := false
var _first := true
var _seen := {}
var _clan := ""

func _ready() -> void:
	_load_receipts()

func bind(g) -> void:
	if g.is_client:
		return
	game = g
	_first = true
	_seen.clear()
	_t = 2.0

func unbind(g) -> void:
	if game == g:
		game = null

func active() -> bool:
	return FB.logged_in() and FB.clan_id != ""

func mine_open() -> Array:
	return mine.filter(func(d): return str(d.get("status", "")) == "open")

func _process(delta: float) -> void:
	if game == null or not is_instance_valid(game) or not active():
		return
	_t -= delta
	if _t <= 0.0:
		_t = POLL_FAST if fast else POLL
		poll()

# ------------------------------------------------ yordamchilar
func _col() -> String:
	return "clans/%s/aid" % FB.clan_id

func _doc_name(id: String) -> String:
	return FB._dn(_col() + "/" + id)

func _eq(field: String, val: String) -> Dictionary:
	return {"fieldFilter": {"field": {"fieldPath": field}, "op": "EQUAL", "value": {"stringValue": val}}}

func _query(where: Dictionary, limit := 50) -> Dictionary:
	var q := {"structuredQuery": {"from": [{"collectionId": "aid"}], "where": where, "limit": limit}}
	var r: Dictionary = await FB._http(HTTPClient.METHOD_POST, FB._base() + "/clans/" + FB.clan_id + ":runQuery", q)
	if not r["ok"]:
		if not r["offline"]:
			FB._hint(r)
		return {"ok": false, "rows": []}
	var rows: Array = []
	if typeof(r["data"]) == TYPE_ARRAY:
		for e in r["data"]:
			if typeof(e) == TYPE_DICTIONARY and e.has("document"):
				rows.append(FB._doc(e["document"]))
	return {"ok": true, "rows": rows}

func _new_id() -> String:
	var chars := "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
	var out := ""
	for i in range(20):
		out += chars[randi() % chars.length()]
	return out

static func fmt_time(ts: int) -> String:
	var bias: int = int(Time.get_time_zone_from_system().get("bias", 0))
	var d := Time.get_datetime_dict_from_unix_time(ts + bias * 60)
	return "%02d.%02d.%04d %02d:%02d" % [d["day"], d["month"], d["year"], d["hour"], d["minute"]]

static func ago(ts: int) -> String:
	var s := int(Time.get_unix_time_from_system()) - ts
	if s < 60:
		return "hozirgina"
	if s < 3600:
		return "%d daqiqa oldin" % (s / 60)
	return "%d soat oldin" % (s / 3600)

func _valid_p(d: Dictionary) -> bool:
	var p := int(d.get("p", -1))
	return p >= 0 and p < Data.PRODUCTS.size() and int(d.get("n", 0)) >= 1

# ------------------------------------------------ Serverdan yangilab turish
func poll() -> void:
	if _busy or not active() or game == null:
		return
	_busy = true
	if _clan != FB.clan_id:
		_clan = FB.clan_id
		open_others.clear()
		mine.clear()
		_seen.clear()
		_first = true
	var cid := FB.clan_id
	if not await FB._ensure_auth():
		_busy = false
		return
	var r1: Dictionary = await _query(_eq("status", "open"))
	var r2: Dictionary = await _query({"compositeFilter": {"op": "AND", "filters": [_eq("fromUid", FB.uid), _eq("status", "paid")]}}, 10)
	if cid != FB.clan_id or game == null or not is_instance_valid(game):
		_busy = false
		return
	if r1["ok"]:
		var now := int(Time.get_unix_time_from_system())
		var others: Array = []
		var my: Array = []
		for d in r1["rows"]:
			if not _valid_p(d) or now - int(d.get("createdAt", 0)) > EXPIRE:
				continue
			if str(d.get("fromUid", "")) == FB.uid:
				my.append(d)
			else:
				others.append(d)
		var fresh: Array = []
		for d in others:
			if not _seen.has(str(d["_id"])):
				_seen[str(d["_id"])] = true
				fresh.append(d)
		open_others = others
		if r2["ok"]:
			for d in r2["rows"]:
				my.append(d)
		mine = my
		if _first:
			_first = false
			if not others.is_empty():
				notice.emit("Klanda %d ta yordam so'rovi kutmoqda!" % others.size())
		else:
			for d in fresh:
				incoming.emit(d)
		changed.emit()
	if r2["ok"]:
		for d in r2["rows"]:
			await _claim(d)
	_busy = false

# Menga yordam berilgan: avval serverda "done" qilamiz (ikki marta yetkazilmasin), keyin tovarni beramiz
func _claim(d: Dictionary) -> void:
	if not _valid_p(d) or game == null or not is_instance_valid(game):
		return
	var w: Array = [{"update": {"name": _doc_name(str(d["_id"])), "fields": FB._fields({"status": "done"})},
		"updateMask": {"fieldPaths": ["status"]}, "currentDocument": {"updateTime": str(d["_ut"])}}]
	var r: Dictionary = await FB._commit(w)
	if not r["ok"] or game == null or not is_instance_valid(game):
		return
	var rec := _record(d, "receiver")
	game.aid_deliver(int(d["p"]), int(d["n"]))
	_add_receipt(rec)
	mine = mine.filter(func(x): return str(x["_id"]) != str(d["_id"]))
	receipt_ready.emit(rec)
	changed.emit()

func _record(d: Dictionary, role: String) -> Dictionary:
	var p := int(d["p"])
	var n := int(d["n"])
	var pr: Dictionary = Data.PRODUCTS[p]
	return {"id": str(d["_id"]), "no": "KY-" + str(d["_id"]).left(6).to_upper(),
		"ts": int(d.get("paidAt", Time.get_unix_time_from_system())),
		"from": str(d.get("fromName", "?")), "helper": str(d.get("helperName", "?")),
		"p": p, "pname": str(pr["name"]), "n": n, "units": n * Data.BOX_SIZE,
		"unit_cost": int(pr["cost"]), "amount": int(d.get("amount", 0)),
		"bonus": int(float(d.get("amount", 0)) * BONUS_PCT / 100.0) if role == "helper" else 0,
		"xp": HELP_XP if role == "helper" else 0, "role": role}

# ------------------------------------------------ So'rov yuborish
func request(p: int, n: int) -> void:
	if game == null or not is_instance_valid(game):
		notice.emit("Klan yordami faqat do'kon egasi uchun.")
		return
	if not active():
		notice.emit("Avval akkauntga kiring va klanga qo'shiling (Reyting va Klan).")
		return
	if p < 0 or p >= Data.PRODUCTS.size() or n < 1 or n > 5:
		return
	if mine_open().size() >= MAX_OPEN:
		notice.emit("Ochiq so'rovlar limiti: %d ta. Biri bajarilsin yoki bekor qiling." % MAX_OPEN)
		return
	if not await FB._ensure_auth():
		notice.emit("Internet yo'q. So'rov yuborilmadi.")
		return
	var pr: Dictionary = Data.PRODUCTS[p]
	var amount: int = int(pr["cost"]) * Data.BOX_SIZE * n
	var id := _new_id()
	var fields := {"fromUid": FB.uid, "fromName": Net.player_name.left(16), "p": p, "pname": str(pr["name"]), "n": n,
		"amount": amount, "status": "open", "helperUid": "", "helperName": "",
		"createdAt": int(Time.get_unix_time_from_system()), "paidAt": 0}
	var r: Dictionary = await FB._commit([{"update": {"name": _doc_name(id), "fields": FB._fields(fields)},
		"currentDocument": {"exists": false}}])
	if not r["ok"]:
		if r["offline"]:
			notice.emit("Internet yo'q. So'rov yuborilmadi.")
		else:
			FB._hint(r)
			notice.emit("So'rov yuborilmadi: " + FB.last_error)
		return
	var d: Dictionary = fields.duplicate()
	d["_id"] = id
	d["_ut"] = ""
	mine.append(d)
	notice.emit("So'rov klanga yuborildi: %s x%d quti" % [str(pr["name"]), n])
	changed.emit()
	_t = 1.5

func cancel(d: Dictionary) -> void:
	if not active() or str(d.get("status", "")) != "open":
		return
	if not await FB._ensure_auth():
		notice.emit("Internet yo'q.")
		return
	var r: Dictionary = await FB._commit([{"delete": _doc_name(str(d["_id"]))}])
	if r["ok"]:
		mine = mine.filter(func(x): return str(x["_id"]) != str(d["_id"]))
		notice.emit("So'rov bekor qilindi.")
		changed.emit()
	elif r["offline"]:
		notice.emit("Internet yo'q.")
	else:
		notice.emit("Bekor qilib bo'lmadi (kimdir allaqachon to'lagan bo'lishi mumkin).")
		_t = 0.5

# ------------------------------------------------ Yordam berish (to'lash)
func pay(d: Dictionary) -> void:
	if _pay_busy or game == null or not is_instance_valid(game) or not active() or not _valid_p(d):
		return
	var amount: int = int(d["amount"])
	if str(d["fromUid"]) == FB.uid:
		return
	if game.money < amount:
		notice.emit("Pul yetmaydi! Kerak: %s" % Data.money(amount))
		game.sfx("error")
		return
	_pay_busy = true
	if not await FB._ensure_auth():
		_pay_busy = false
		notice.emit("Internet yo'q. Keyinroq urinib ko'ring.")
		return
	if game == null or not is_instance_valid(game):
		_pay_busy = false
		return
	var g = game
	g.aid_pay(amount)   # avval pulni yechamiz; xato bo'lsa qaytaramiz
	var now := int(Time.get_unix_time_from_system())
	var w: Array = [{"update": {"name": _doc_name(str(d["_id"])), "fields": FB._fields({
			"status": "paid", "helperUid": FB.uid, "helperName": Net.player_name.left(16), "paidAt": now})},
		"updateMask": {"fieldPaths": ["status", "helperUid", "helperName", "paidAt"]},
		"currentDocument": {"updateTime": str(d["_ut"])}}]
	var r: Dictionary = await FB._commit(w)
	_pay_busy = false
	if not r["ok"]:
		if is_instance_valid(g):
			g.aid_refund(amount)
		if r["offline"]:
			notice.emit("Internet yo'q. Pul yechilmadi.")
		else:
			notice.emit("Bu so'rovga boshqa klandosh yordam bergan yoki u bekor qilingan. Pul qaytarildi.")
			open_others = open_others.filter(func(x): return str(x["_id"]) != str(d["_id"]))
			changed.emit()
			_t = 0.5
		return
	var dd: Dictionary = d.duplicate()
	dd["status"] = "paid"
	dd["helperName"] = Net.player_name.left(16)
	dd["paidAt"] = now
	var rec := _record(dd, "helper")
	if is_instance_valid(g):
		g.aid_reward(int(rec["bonus"]), HELP_XP)
	_add_receipt(rec)
	open_others = open_others.filter(func(x): return str(x["_id"]) != str(d["_id"]))
	receipt_ready.emit(rec)
	changed.emit()

# ------------------------------------------------ Yordamchilar reytingi
func fetch_board() -> Array:
	if not active():
		return []
	if not await FB._ensure_auth():
		return board
	var where := {"fieldFilter": {"field": {"fieldPath": "status"}, "op": "IN",
		"value": {"arrayValue": {"values": [{"stringValue": "paid"}, {"stringValue": "done"}]}}}}
	var r: Dictionary = await _query(where, 100)
	if not r["ok"]:
		return board
	var agg := {}
	for d in r["rows"]:
		var k := str(d.get("helperUid", ""))
		if k == "":
			continue
		if not agg.has(k):
			agg[k] = {"uid": k, "name": str(d.get("helperName", "?")), "count": 0, "sum": 0}
		agg[k]["count"] += 1
		agg[k]["sum"] += int(d.get("amount", 0))
	var rows: Array = agg.values()
	rows.sort_custom(func(a, b): return int(a["sum"]) > int(b["sum"]))
	board = rows
	return rows

# ------------------------------------------------ Cheklar
func _add_receipt(rec: Dictionary) -> void:
	for r in receipts:
		if str(r.get("id", "")) == str(rec["id"]) and str(r.get("role", "")) == str(rec["role"]):
			return
	receipts.push_front(rec)
	while receipts.size() > MAX_RECEIPTS:
		receipts.pop_back()
	var f := FileAccess.open(RECEIPTS, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(receipts))

func _load_receipts() -> void:
	if not FileAccess.file_exists(RECEIPTS):
		return
	var f := FileAccess.open(RECEIPTS, FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) == TYPE_ARRAY:
		for r in d:
			if typeof(r) == TYPE_DICTIONARY:
				receipts.append(r)
