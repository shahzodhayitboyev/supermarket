extends Node
# Firebase (Email/Google Auth + Firestore) REST mijozi.
# Internet bo'lmasa barcha so'rovlar navbatda (user://fb_state.json) turadi va
# internet yonganida o'zi yuboriladi.

signal state_changed
signal notice(msg: String)
signal auth_lost

const STATE_FILE := "user://fb_state.json"
const MAX_CLAN := 10
const R_DONE := 0
const R_LATER := 1   # internet yo'q / vaqtincha xato - keyinroq qayta uriniladi
const R_DROP := 2    # bajarib bo'lmaydi - navbatdan olib tashlanadi
const R_NOW := 3     # darhol qayta urinish

var uid := ""
var id_token := ""
var refresh_token := ""
var token_exp := 0.0
var clan_id := ""
var clan_name := ""
var clan_pushed := 0      # klan ballariga qo'shgan hissamiz (oxirgi yuborilgan)
var queue: Array = []
var online := false
var last_error := ""
var login_name := ""
var email := ""
const ADMIN_EMAIL := "hayitboyevshax@gmail.com"

var _busy := false
var _retry_t := 2.0
var _backoff := 5.0
var _sync_t := 20.0
var _cache := {"players": [], "clans": []}

func _ready() -> void:
	_load_state()
	request_profile_sync()

# ------------------------------------------------ Holat
func _load_state() -> void:
	if not FileAccess.file_exists(STATE_FILE):
		return
	var f := FileAccess.open(STATE_FILE, FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		return
	if int(d.get("v", 1)) < 2:
		return   # eski anonim sessiya - login talab qilinadi
	uid = str(d.get("uid", ""))
	refresh_token = str(d.get("refresh", ""))
	login_name = str(d.get("login_name", ""))
	email = str(d.get("email", ""))
	clan_id = str(d.get("clan_id", ""))
	clan_name = str(d.get("clan_name", ""))
	clan_pushed = int(d.get("clan_pushed", 0))
	var q = d.get("queue", [])
	if typeof(q) == TYPE_ARRAY:
		queue = q

func _save_state() -> void:
	var f := FileAccess.open(STATE_FILE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"v": 2, "login_name": login_name, "email": email, "uid": uid, "refresh": refresh_token, "clan_id": clan_id,
			"clan_name": clan_name, "clan_pushed": clan_pushed, "queue": queue}))

func _process(delta: float) -> void:
	_sync_t -= delta
	if _sync_t <= 0.0:
		_sync_t = 20.0
		if Prog.dirty:
			request_profile_sync()
	if queue.is_empty() or _busy or refresh_token == "":
		return
	_retry_t -= delta
	if _retry_t <= 0.0:
		_retry_t = _backoff
		_run_queue()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_state()

# ------------------------------------------------ Ommaviy API (UI shuni chaqiradi)
func request_profile_sync() -> void:
	if not _has_op("profile"):
		queue.append({"t": "profile"})
	_kick()

func create_clan(nm: String) -> void:
	var n := nm.strip_edges()
	if n.length() < 2 or n.length() > 20:
		notice.emit("Klan nomi 2-20 belgi bo'lsin.")
		return
	if clan_id != "":
		notice.emit("Siz allaqachon klandasiz. Avval chiqing.")
		return
	if _has_op("create_clan") or _has_op("join_clan"):
		notice.emit("Avval oldingi so'rov bajarilsin (yoki bekor qiling).")
		return
	queue.append({"t": "create_clan", "name": n, "code": _gen_code()})
	_kick()
	notice.emit("So'rov navbatga qo'yildi. Internet bo'lsa darhol bajariladi.")
	state_changed.emit()

func join_clan(code: String) -> void:
	var c := code.strip_edges().to_upper()
	if c.length() < 4:
		notice.emit("Klan kodini to'g'ri yozing.")
		return
	if clan_id != "":
		notice.emit("Siz allaqachon klandasiz. Avval chiqing.")
		return
	if _has_op("create_clan") or _has_op("join_clan"):
		notice.emit("Avval oldingi so'rov bajarilsin (yoki bekor qiling).")
		return
	queue.append({"t": "join_clan", "code": c})
	_kick()
	notice.emit("So'rov navbatga qo'yildi. Internet bo'lsa darhol bajariladi.")
	state_changed.emit()

func leave_clan() -> void:
	if clan_id == "":
		return
	if not _has_op("leave_clan"):
		queue.append({"t": "leave_clan"})
	_kick()
	notice.emit("Klandan chiqish so'rovi navbatda.")
	state_changed.emit()

func cancel_clan_requests() -> void:
	var keep: Array = []
	for op in queue:
		if str(op["t"]) == "profile":
			keep.append(op)
	queue = keep
	_save_state()
	state_changed.emit()

func pending_text() -> String:
	for op in queue:
		match str(op["t"]):
			"create_clan":
				return "Klan ochish so'rovi navbatda: %s" % str(op["name"])
			"join_clan":
				return "Klanga qo'shilish so'rovi navbatda: %s" % str(op["code"])
			"leave_clan":
				return "Klandan chiqish so'rovi navbatda"
	return ""

func queue_size() -> int:
	return queue.size()

func _has_op(t: String) -> bool:
	for op in queue:
		if str(op["t"]) == t:
			return true
	return false

func _kick() -> void:
	_save_state()
	_backoff = 5.0
	_retry_t = 0.0

func _gen_code() -> String:
	var chars := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	var out := ""
	for i in range(6):
		out += chars[randi() % chars.length()]
	return out

# ------------------------------------------------ Navbatni bajarish
func _run_queue() -> void:
	_busy = true
	var guard := 0
	while not queue.is_empty() and guard < 40:
		guard += 1
		var op: Dictionary = queue[0]
		var r: int = await _exec(op)
		if r == R_LATER:
			online = false
			_backoff = minf(_backoff * 1.6, 60.0)
			state_changed.emit()
			break
		if r == R_NOW:
			continue
		online = true
		_backoff = 5.0
		if not queue.is_empty():
			queue.pop_front()
		_save_state()
		state_changed.emit()
	_busy = false

func _exec(op: Dictionary) -> int:
	last_error = ""
	if not await _ensure_auth():
		return R_LATER
	var t := str(op["t"])
	if t == "profile":
		return await _op_profile()
	if t == "create_clan":
		return await _op_create(op)
	if t == "join_clan":
		return await _op_join(op)
	if t == "leave_clan":
		return await _op_leave(op)
	return R_DROP

func _op_profile() -> int:
	Prog.dirty = false
	var sc: int = Prog.score()
	var writes: Array = [{
		"update": {"name": _dn("users/" + uid), "fields": _fields({
			"name": Net.player_name.left(16), "level": Prog.level, "xp": Prog.xp,
			"stars": snappedf(Prog.stars, 0.01), "score": sc})},
		"updateMask": {"fieldPaths": ["name", "level", "xp", "stars", "score"]}}]
	var delta := sc - clan_pushed
	if clan_id != "" and delta != 0:
		writes.append({"update": {"name": _dn("clans/" + clan_id)},
			"updateTransforms": [{"fieldPath": "score", "increment": {"integerValue": str(delta)}}],
			"currentDocument": {"exists": true}})
	var r: Dictionary = await _commit(writes)
	if r["ok"]:
		if clan_id != "":
			clan_pushed = sc
		return R_DONE
	if r["offline"]:
		Prog.dirty = true
		return R_LATER
	if clan_id != "":
		# klan o'chirilgan bo'lishi mumkin
		var g: Dictionary = await _http(HTTPClient.METHOD_GET, _base() + "/clans/" + clan_id)
		if int(g["code"]) == 404:
			clan_id = ""
			clan_name = ""
			clan_pushed = 0
			_save_state()
			state_changed.emit()
			Prog.dirty = true
			return R_NOW
	Prog.dirty = true
	_hint(r)
	return R_LATER

func _op_create(op: Dictionary) -> int:
	if clan_id != "":
		notice.emit("Siz allaqachon klandasiz.")
		return R_DROP
	op["tries"] = int(op.get("tries", 0)) + 1
	if int(op["tries"]) > 6:
		notice.emit("Klan ochib bo'lmadi. Keyinroq qayta urinib ko'ring.")
		return R_DROP
	var code := str(op["code"])
	var nm := str(op["name"])
	var sc: int = Prog.score()
	var writes: Array = [
		{"update": {"name": _dn("clans/" + code), "fields": _fields({
			"name": nm, "ownerUid": uid, "ownerName": Net.player_name.left(16),
			"members": [uid], "memberCount": 1, "score": sc})},
			"currentDocument": {"exists": false}},
		{"update": {"name": _dn("users/" + uid), "fields": _fields({"clanId": code, "clanName": nm})},
			"updateMask": {"fieldPaths": ["clanId", "clanName"]}}]
	var r: Dictionary = await _commit(writes)
	if r["ok"]:
		clan_id = code
		clan_name = nm
		clan_pushed = sc
		_save_state()
		notice.emit("Klan ochildi: %s  (kod: %s)" % [nm, code])
		state_changed.emit()
		return R_DONE
	if r["offline"]:
		return R_LATER
	var c := int(r["code"])
	if c == 409 or c == 400:
		op["code"] = _gen_code()   # kod band bo'lsa yangisini olamiz
		return R_NOW
	_hint(r)
	return R_LATER

func _op_join(op: Dictionary) -> int:
	if clan_id != "":
		notice.emit("Siz allaqachon klandasiz.")
		return R_DROP
	op["tries"] = int(op.get("tries", 0)) + 1
	if int(op["tries"]) > 6:
		notice.emit("Klanga qo'shilib bo'lmadi. Qayta urinib ko'ring.")
		return R_DROP
	var code := str(op["code"])
	var g: Dictionary = await _http(HTTPClient.METHOD_GET, _base() + "/clans/" + code)
	if g["offline"]:
		return R_LATER
	if int(g["code"]) == 404:
		notice.emit("Bunday klan topilmadi: %s" % code)
		return R_DROP
	if not g["ok"]:
		_hint(g)
		return R_LATER
	var c: Dictionary = _doc(g["data"])
	var members: Array = c.get("members", [])
	var cname := str(c.get("name", ""))
	if members.has(uid):
		clan_id = code
		clan_name = cname
		clan_pushed = Prog.score()
		_save_state()
		state_changed.emit()
		return R_DONE
	if members.size() >= MAX_CLAN:
		notice.emit("Klan to'lgan (%d/%d)." % [members.size(), MAX_CLAN])
		return R_DROP
	members.append(uid)
	var sc: int = Prog.score()
	var writes: Array = [
		{"update": {"name": _dn("clans/" + code), "fields": _fields({"members": members, "memberCount": members.size()})},
			"updateMask": {"fieldPaths": ["members", "memberCount"]},
			"updateTransforms": [{"fieldPath": "score", "increment": {"integerValue": str(sc)}}],
			"currentDocument": {"updateTime": str(c["_ut"])}},
		{"update": {"name": _dn("users/" + uid), "fields": _fields({"clanId": code, "clanName": cname})},
			"updateMask": {"fieldPaths": ["clanId", "clanName"]}}]
	var r: Dictionary = await _commit(writes)
	if r["ok"]:
		clan_id = code
		clan_name = cname
		clan_pushed = sc
		_save_state()
		notice.emit("Klanga qo'shildingiz: %s" % cname)
		state_changed.emit()
		return R_DONE
	if r["offline"]:
		return R_LATER
	var rc := int(r["code"])
	if rc == 409 or rc == 400:
		return R_NOW   # shu orada boshqa odam qo'shilgan bo'lishi mumkin - qayta tekshiramiz
	_hint(r)
	return R_LATER

func _op_leave(op: Dictionary) -> int:
	if clan_id == "":
		return R_DONE
	op["tries"] = int(op.get("tries", 0)) + 1
	if int(op["tries"]) > 6:
		return R_DROP
	var g: Dictionary = await _http(HTTPClient.METHOD_GET, _base() + "/clans/" + clan_id)
	if g["offline"]:
		return R_LATER
	var writes: Array = []
	if int(g["code"]) == 404:
		pass
	elif g["ok"]:
		var c: Dictionary = _doc(g["data"])
		var members: Array = c.get("members", [])
		members.erase(uid)
		if members.is_empty():
			writes.append({"delete": _dn("clans/" + clan_id), "currentDocument": {"updateTime": str(c["_ut"])}})
		else:
			var f := {"members": members, "memberCount": members.size()}
			var paths: Array = ["members", "memberCount"]
			if str(c.get("ownerUid", "")) == uid:
				f["ownerUid"] = members[0]
				paths.append("ownerUid")
			writes.append({"update": {"name": _dn("clans/" + clan_id), "fields": _fields(f)},
				"updateMask": {"fieldPaths": paths},
				"updateTransforms": [{"fieldPath": "score", "increment": {"integerValue": str(-clan_pushed)}}],
				"currentDocument": {"updateTime": str(c["_ut"])}})
	else:
		_hint(g)
		return R_LATER
	writes.append({"update": {"name": _dn("users/" + uid), "fields": _fields({"clanId": "", "clanName": ""})},
		"updateMask": {"fieldPaths": ["clanId", "clanName"]}})
	var r: Dictionary = await _commit(writes)
	if r["ok"]:
		clan_id = ""
		clan_name = ""
		clan_pushed = 0
		_save_state()
		notice.emit("Klandan chiqdingiz.")
		state_changed.emit()
		return R_DONE
	if r["offline"]:
		return R_LATER
	var rc := int(r["code"])
	if rc == 409 or rc == 400:
		return R_NOW
	_hint(r)
	return R_LATER

# ------------------------------------------------ O'qish (reyting, a'zolar)
func fetch_top_players() -> Dictionary:
	last_error = ""
	if not await _ensure_auth():
		return {"ok": false, "offline": true, "rows": _cache["players"]}
	var q := {"structuredQuery": {"from": [{"collectionId": "users"}],
		"orderBy": [{"field": {"fieldPath": "score"}, "direction": "DESCENDING"}], "limit": 50}}
	var r: Dictionary = await _http(HTTPClient.METHOD_POST, _base() + ":runQuery", q)
	if not r["ok"]:
		if not r["offline"]:
			_hint(r)
		return {"ok": false, "offline": true, "rows": _cache["players"]}
	var rows: Array = _rows_from_query(r["data"], "player")
	_cache["players"] = rows
	return {"ok": true, "offline": false, "rows": rows}

func fetch_top_clans() -> Dictionary:
	last_error = ""
	if not await _ensure_auth():
		return {"ok": false, "offline": true, "rows": _cache["clans"]}
	var q := {"structuredQuery": {"from": [{"collectionId": "clans"}],
		"orderBy": [{"field": {"fieldPath": "score"}, "direction": "DESCENDING"}], "limit": 30}}
	var r: Dictionary = await _http(HTTPClient.METHOD_POST, _base() + ":runQuery", q)
	if not r["ok"]:
		if not r["offline"]:
			_hint(r)
		return {"ok": false, "offline": true, "rows": _cache["clans"]}
	var rows: Array = _rows_from_query(r["data"], "clan")
	_cache["clans"] = rows
	return {"ok": true, "offline": false, "rows": rows}

func fetch_clan_members(cid: String) -> Dictionary:
	if not await _ensure_auth():
		return {"ok": false, "offline": true, "rows": []}
	var q := {"structuredQuery": {"from": [{"collectionId": "users"}],
		"where": {"fieldFilter": {"field": {"fieldPath": "clanId"}, "op": "EQUAL", "value": {"stringValue": cid}}},
		"limit": 20}}
	var r: Dictionary = await _http(HTTPClient.METHOD_POST, _base() + ":runQuery", q)
	if not r["ok"]:
		return {"ok": false, "offline": true, "rows": []}
	var rows: Array = _rows_from_query(r["data"], "player")
	rows.sort_custom(func(a, b): return int(a["score"]) > int(b["score"]))
	return {"ok": true, "offline": false, "rows": rows}

# Ilova qayta o'rnatilgan bo'lsa ham klan holatini serverdan tiklaydi
func refresh_me() -> void:
	if not logged_in():
		return
	var authed: bool = await _ensure_auth()
	if not authed:
		return
	var g: Dictionary = await _http(HTTPClient.METHOD_GET, _base() + "/users/" + uid)
	if not g["ok"]:
		return
	var d: Dictionary = _doc(g["data"])
	Prog.adopt(int(d.get("level", 1)), int(d.get("xp", 0)))
	for op in queue:
		if str(op["t"]) != "profile":
			return
	var cid := str(d.get("clanId", ""))
	if cid != clan_id:
		clan_id = cid
		clan_name = str(d.get("clanName", ""))
		clan_pushed = int(d.get("score", 0)) if cid != "" else 0
		_save_state()
		state_changed.emit()

func _rows_from_query(data, kind: String) -> Array:
	var rows: Array = []
	if typeof(data) != TYPE_ARRAY:
		return rows
	for e in data:
		if typeof(e) != TYPE_DICTIONARY or not e.has("document"):
			continue
		var d: Dictionary = _doc(e["document"])
		if kind == "player":
			rows.append({"uid": str(d["_id"]), "name": str(d.get("name", "?")), "level": int(d.get("level", 1)),
				"stars": float(d.get("stars", 0.0)), "score": int(d.get("score", 0)), "clanName": str(d.get("clanName", ""))})
		else:
			rows.append({"id": str(d["_id"]), "name": str(d.get("name", "?")), "count": int(d.get("memberCount", 1)),
				"score": int(d.get("score", 0)), "owner": str(d.get("ownerName", ""))})
	return rows

# ------------------------------------------------ Auth (majburiy login)
func logged_in() -> bool:
	return refresh_token != "" and uid != ""

# Admin: faqat shu email bilan kirgan akkaunt
func is_admin() -> bool:
	return logged_in() and email.strip_edges().to_lower() == ADMIN_EMAIL

func _email_of(id: String) -> String:
	var t := id.strip_edges().to_lower()
	return t if t.contains("@") else t + "@supermarketuz.app"

func _valid_username(t: String) -> bool:
	if t.contains("@"):
		return t.length() >= 5
	if t.length() < 3 or t.length() > 20:
		return false
	for ch in t:
		if not ("abcdefghijklmnopqrstuvwxyz0123456789_.".contains(ch)):
			return false
	return true

# username/email + parol. register=true bo'lsa yangi akkaunt ochiladi. Xato matnini qaytaradi ("" = muvaffaqiyat)
func sign_in(id: String, pw: String, register: bool) -> String:
	var t := id.strip_edges().to_lower()
	if not _valid_username(t):
		return "Username 3-20 belgi: lotin harf, raqam, _ yoki . (yoki email yozing)."
	if pw.length() < 6:
		return "Parol kamida 6 belgi bo'lsin."
	var url := "https://identitytoolkit.googleapis.com/v1/accounts:%s?key=%s" % ["signUp" if register else "signInWithPassword", FBConfig.API_KEY]
	var r: Dictionary = await _http(HTTPClient.METHOD_POST, url, {"email": _email_of(t), "password": pw, "returnSecureToken": true}, false)
	var shown := t.get_slice("@", 0)
	return await _finish_login(r, shown, register)

func _finish_login(r: Dictionary, shown_name: String, set_name: bool) -> String:
	if r["offline"]:
		return "Internet yo'q. Birinchi kirish uchun internet kerak."
	if not r["ok"]:
		var m := _err_msg(r)
		if m.contains("EMAIL_EXISTS"):
			return "Bu username/email band. Boshqasini tanlang yoki 'Kirish' ni bosing."
		if m.contains("INVALID_LOGIN_CREDENTIALS") or m.contains("INVALID_PASSWORD") or m.contains("EMAIL_NOT_FOUND"):
			return "Username yoki parol noto'g'ri."
		if m.contains("WEAK_PASSWORD"):
			return "Parol juda oddiy (kamida 6 belgi)."
		if m.contains("INVALID_EMAIL"):
			return "Email noto'g'ri."
		if m.contains("OPERATION_NOT_ALLOWED") or m.contains("ADMIN_ONLY_OPERATION"):
			return "Firebase da bu kirish usuli yoqilmagan (FIREBASE_SETUP.txt)."
		if m.contains("TOO_MANY_ATTEMPTS"):
			return "Juda ko'p urinish. Biroz kuting."
		return "Xato: " + m
	var d: Dictionary = r["data"]
	var new_uid := str(d.get("localId", ""))
	if new_uid != uid:
		clan_id = ""
		clan_name = ""
		clan_pushed = 0
		queue = []
	uid = new_uid
	id_token = str(d.get("idToken", ""))
	refresh_token = str(d.get("refreshToken", ""))
	token_exp = Time.get_unix_time_from_system() + float(str(d.get("expiresIn", "3600")))
	login_name = shown_name
	email = str(d.get("email", "")).to_lower()
	if set_name or Net.player_name == "O'yinchi":
		Net.player_name = shown_name.left(16)
		Net.save_settings()
	_save_state()
	state_changed.emit()
	request_profile_sync()
	refresh_me()
	return ""

func logout() -> void:
	uid = ""
	id_token = ""
	refresh_token = ""
	token_exp = 0.0
	login_name = ""
	email = ""
	clan_id = ""
	clan_name = ""
	clan_pushed = 0
	queue = []
	_save_state()
	state_changed.emit()
	auth_lost.emit()

# Google bilan kirish: brauzer ochiladi, kod localhost orqali qaytadi (FIREBASE_SETUP.txt ga qarang)
func sign_in_google() -> String:
	if FBConfig.GOOGLE_CLIENT_SECRET == "":
		return "Google kirish hali sozlanmagan: FIREBASE_SETUP.txt dagi 4-qadamni bajaring."
	var srv := TCPServer.new()
	if srv.listen(FBConfig.GOOGLE_PORT, "127.0.0.1") != OK:
		return "Port band. Ilovani qayta ishga tushiring."
	var redirect := "http://localhost:%d" % FBConfig.GOOGLE_PORT
	var url := "https://accounts.google.com/o/oauth2/v2/auth?client_id=%s&redirect_uri=%s&response_type=code&scope=%s&prompt=select_account" % [
		FBConfig.GOOGLE_CLIENT_ID, redirect.uri_encode(), "openid email profile".uri_encode()]
	OS.shell_open(url)
	var code := ""
	var err_txt := ""
	var waited := 0.0
	while waited < 180.0 and code == "" and err_txt == "":
		await get_tree().create_timer(0.3).timeout
		waited += 0.3
		if not srv.is_connection_available():
			continue
		var c: StreamPeerTCP = srv.take_connection()
		await get_tree().create_timer(0.15).timeout
		c.poll()
		var req := c.get_utf8_string(c.get_available_bytes())
		var line := req.get_slice("\r\n", 0)
		if line.contains("code="):
			var q := line.get_slice(" ", 1).get_slice("?", 1)
			for kv in q.split("&"):
				if kv.begins_with("code="):
					code = kv.substr(5).uri_decode()
		elif line.contains("error="):
			err_txt = "Google kirishi bekor qilindi."
		var body := "<html><head><meta name='viewport' content='width=device-width'></head><body style='font-family:sans-serif;text-align:center;padding:40px'><h2>Tayyor!</h2><p>Supermarket ilovasiga qaytishingiz mumkin.</p></body></html>"
		c.put_data(("HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nConnection: close\r\n\r\n" + body).to_utf8_buffer())
		await get_tree().create_timer(0.1).timeout
		c.disconnect_from_host()
	srv.stop()
	if err_txt != "":
		return err_txt
	if code == "":
		return "Vaqt tugadi. Qayta urinib ko'ring."
	var tr: Dictionary = await _http(HTTPClient.METHOD_POST, "https://oauth2.googleapis.com/token",
		"code=%s&client_id=%s&client_secret=%s&redirect_uri=%s&grant_type=authorization_code" % [
			code.uri_encode(), FBConfig.GOOGLE_CLIENT_ID.uri_encode(), FBConfig.GOOGLE_CLIENT_SECRET.uri_encode(), redirect.uri_encode()], false, true)
	if tr["offline"]:
		return "Internet yo'q."
	if not tr["ok"]:
		return "Google xatosi: " + _err_msg(tr)
	var gid := str(tr["data"].get("id_token", ""))
	if gid == "":
		return "Google token olinmadi."
	var r: Dictionary = await _http(HTTPClient.METHOD_POST,
		"https://identitytoolkit.googleapis.com/v1/accounts:signInWithIdp?key=" + FBConfig.API_KEY,
		{"postBody": "id_token=%s&providerId=google.com" % gid, "requestUri": "http://localhost", "returnSecureToken": true, "returnIdpCredential": true}, false)
	var dn := str(r["data"].get("displayName", "")) if r["ok"] else ""
	if dn == "":
		dn = str(r["data"].get("email", "google")).get_slice("@", 0) if r["ok"] else ""
	return await _finish_login(r, dn, Net.player_name == "O'yinchi")

# Token yangilash (login qilingan bo'lsa)
func _ensure_auth() -> bool:
	if uid != "" and id_token != "" and Time.get_unix_time_from_system() < token_exp - 60.0:
		return true
	if refresh_token == "":
		last_error = "Akkauntga kirilmagan."
		return false
	var r: Dictionary = await _http(HTTPClient.METHOD_POST,
		"https://securetoken.googleapis.com/v1/token?key=" + FBConfig.API_KEY,
		"grant_type=refresh_token&refresh_token=" + refresh_token.uri_encode(), false, true)
	if r["ok"]:
		var d: Dictionary = r["data"]
		id_token = str(d.get("id_token", ""))
		refresh_token = str(d.get("refresh_token", refresh_token))
		uid = str(d.get("user_id", uid))
		token_exp = Time.get_unix_time_from_system() + float(str(d.get("expires_in", "3600")))
		_save_state()
		return id_token != ""
	if r["offline"]:
		online = false
		return false
	# token bekor qilingan (parol o'zgargan / akkaunt o'chirilgan) - qayta kirish kerak
	refresh_token = ""
	id_token = ""
	_save_state()
	auth_lost.emit()
	return false

# ------------------------------------------------ HTTP
func _base() -> String:
	return "https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents" % FBConfig.PROJECT_ID

func _dn(path: String) -> String:
	return "projects/%s/databases/(default)/documents/%s" % [FBConfig.PROJECT_ID, path]

func _commit(writes: Array) -> Dictionary:
	return await _http(HTTPClient.METHOD_POST, _base() + ":commit", {"writes": writes})

func _http(method: int, url: String, body = null, auth := true, form := false) -> Dictionary:
	var h := HTTPRequest.new()
	h.timeout = 12.0
	add_child(h)
	var headers := PackedStringArray()
	headers.append("Content-Type: application/x-www-form-urlencoded" if form else "Content-Type: application/json")
	if auth and id_token != "":
		headers.append("Authorization: Bearer " + id_token)
	var data := ""
	if body != null:
		data = str(body) if form else JSON.stringify(body)
	var err: int = h.request(url, headers, method as HTTPClient.Method, data)
	if err != OK:
		h.queue_free()
		return {"ok": false, "code": 0, "data": {}, "offline": true}
	var res: Array = await h.request_completed
	h.queue_free()
	var result: int = res[0]
	var code: int = res[1]
	var text: String = (res[3] as PackedByteArray).get_string_from_utf8()
	var parsed = JSON.parse_string(text)
	var offline := result != HTTPRequest.RESULT_SUCCESS
	var ok := (not offline) and code >= 200 and code < 300
	if ok:
		online = true
	elif offline:
		online = false
	return {"ok": ok, "code": code, "data": parsed if parsed != null else {}, "offline": offline}

func _err_msg(r: Dictionary) -> String:
	var d = r.get("data", {})
	if typeof(d) == TYPE_DICTIONARY and d.has("error"):
		var e = d["error"]
		if typeof(e) == TYPE_DICTIONARY:
			return str(e.get("message", e.get("status", "xato")))
	return "HTTP %d" % int(r.get("code", 0))

func _hint(r: Dictionary) -> void:
	var c := int(r.get("code", 0))
	var m := _err_msg(r)
	if c == 403 or m.contains("PERMISSION_DENIED"):
		last_error = "Ruxsat yo'q: firestore.rules ni Firebase konsolida e'lon qiling."
	elif c == 404 or m.contains("NOT_FOUND"):
		last_error = "Firestore bazasi yaratilmagan (Firebase konsolida Firestore Database yarating)."
	else:
		last_error = m
	state_changed.emit()

# ------------------------------------------------ Firestore qiymatlar
static func _v(x) -> Dictionary:
	match typeof(x):
		TYPE_STRING:
			return {"stringValue": x}
		TYPE_INT:
			return {"integerValue": str(x)}
		TYPE_FLOAT:
			return {"doubleValue": x}
		TYPE_BOOL:
			return {"booleanValue": x}
		TYPE_ARRAY:
			var vals: Array = []
			for e in x:
				vals.append(_v(e))
			return {"arrayValue": {"values": vals}}
	return {"nullValue": null}

static func _fields(d: Dictionary) -> Dictionary:
	var f := {}
	for k in d.keys():
		f[k] = _v(d[k])
	return f

static func _unv(v):
	if typeof(v) != TYPE_DICTIONARY:
		return null
	if v.has("stringValue"):
		return str(v["stringValue"])
	if v.has("integerValue"):
		return int(str(v["integerValue"]))
	if v.has("doubleValue"):
		return float(v["doubleValue"])
	if v.has("booleanValue"):
		return bool(v["booleanValue"])
	if v.has("arrayValue"):
		var out: Array = []
		var av = v["arrayValue"]
		if typeof(av) == TYPE_DICTIONARY and av.has("values"):
			for e in av["values"]:
				out.append(_unv(e))
		return out
	return null

static func _doc(d) -> Dictionary:
	var out := {}
	if typeof(d) != TYPE_DICTIONARY:
		return out
	var f = d.get("fields", {})
	if typeof(f) == TYPE_DICTIONARY:
		for k in f.keys():
			out[k] = _unv(f[k])
	var nm := str(d.get("name", ""))
	out["_id"] = nm.get_slice("/", nm.get_slice_count("/") - 1)
	out["_ut"] = str(d.get("updateTime", ""))
	return out
