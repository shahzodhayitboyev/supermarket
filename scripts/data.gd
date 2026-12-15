class_name Data
extends RefCounted

# Mahsulotlar: nom, sotuv narxi, ulgurji narx, rang, javon markazi (x, z), turish nuqtasi (x)
const PRODUCTS := [
	{"name": "Non", "price": 4000, "cost": 2500, "color": Color(0.85, 0.65, 0.35), "gx": -2.58, "gz": 0.79, "sx": -3.4},
	{"name": "Sut", "price": 12000, "cost": 8000, "color": Color(0.92, 0.95, 1.0), "gx": -2.58, "gz": -0.76, "sx": -3.4},
	{"name": "Suv", "price": 3000, "cost": 1500, "color": Color(0.45, 0.75, 0.95), "gx": -0.83, "gz": 0.79, "sx": -1.7},
	{"name": "Olma", "price": 15000, "cost": 10000, "color": Color(0.85, 0.15, 0.15), "gx": -0.83, "gz": -0.76, "sx": -1.7},
	{"name": "Sharbat", "price": 14000, "cost": 9500, "color": Color(0.98, 0.6, 0.1), "gx": 0.83, "gz": 0.79, "sx": 1.7},
	{"name": "Pechenye", "price": 9000, "cost": 6000, "color": Color(0.55, 0.33, 0.15), "gx": 0.83, "gz": -0.76, "sx": 1.7},
	{"name": "Makaron", "price": 8000, "cost": 5000, "color": Color(0.95, 0.85, 0.25), "gx": 2.58, "gz": 0.79, "sx": 3.4},
	{"name": "Shokolad", "price": 11000, "cost": 7500, "color": Color(0.35, 0.18, 0.1), "gx": 2.58, "gz": -0.76, "sx": 3.4},
]

const DENOMS := [1000, 2000, 5000, 10000, 20000, 50000, 100000]
const BOX_SIZE := 12
const DELIVERY_TIME := 8.0

# Mijoz kiyim to'plamlari: ust, past, oyoq kiyim, soch, teri
const OUTFITS := [
	{"top": Color(0.85, 0.15, 0.15), "bottom": Color(0.15, 0.2, 0.45), "shoes": Color(0.9, 0.9, 0.9), "hair": Color(0.08, 0.06, 0.05), "skin": Color(1, 1, 1), "glasses": false},
	{"top": Color(0.15, 0.55, 0.3), "bottom": Color(0.25, 0.25, 0.28), "shoes": Color(0.15, 0.15, 0.15), "hair": Color(0.35, 0.2, 0.08), "skin": Color(0.9, 0.78, 0.68), "glasses": true},
	{"top": Color(0.95, 0.8, 0.15), "bottom": Color(0.8, 0.7, 0.5), "shoes": Color(0.5, 0.3, 0.15), "hair": Color(0.85, 0.7, 0.35), "skin": Color(1, 0.92, 0.88), "glasses": false},
	{"top": Color(0.2, 0.35, 0.85), "bottom": Color(0.1, 0.1, 0.12), "shoes": Color(0.85, 0.2, 0.2), "hair": Color(0.15, 0.1, 0.08), "skin": Color(0.78, 0.62, 0.5), "glasses": false},
	{"top": Color(0.9, 0.9, 0.92), "bottom": Color(0.2, 0.3, 0.6), "shoes": Color(0.2, 0.2, 0.25), "hair": Color(0.5, 0.5, 0.5), "skin": Color(0.95, 0.82, 0.74), "glasses": true},
	{"top": Color(0.6, 0.2, 0.7), "bottom": Color(0.9, 0.9, 0.85), "shoes": Color(0.9, 0.5, 0.1), "hair": Color(0.05, 0.05, 0.05), "skin": Color(0.68, 0.5, 0.4), "glasses": false},
	{"top": Color(0.1, 0.1, 0.1), "bottom": Color(0.45, 0.35, 0.25), "shoes": Color(0.95, 0.95, 0.95), "hair": Color(0.6, 0.25, 0.1), "skin": Color(1, 0.9, 0.85), "glasses": true},
	{"top": Color(0.95, 0.5, 0.65), "bottom": Color(0.35, 0.4, 0.5), "shoes": Color(0.3, 0.3, 0.3), "hair": Color(0.2, 0.12, 0.05), "skin": Color(0.88, 0.72, 0.6), "glasses": false},
	{"top": Color(0.1, 0.7, 0.75), "bottom": Color(0.2, 0.2, 0.25), "shoes": Color(0.95, 0.95, 0.95), "hair": Color(0.3, 0.15, 0.05), "skin": Color(0.82, 0.66, 0.54), "glasses": true},
	{"top": Color(0.95, 0.55, 0.1), "bottom": Color(0.12, 0.25, 0.5), "shoes": Color(0.2, 0.2, 0.2), "hair": Color(0.08, 0.08, 0.08), "skin": Color(0.92, 0.8, 0.7), "glasses": false},
]

# Do'kon yaxshilashlari (pulga sotib olinadi, har biri 5 darajagacha)
const UPGRADES := [
	{"name": "Tez yetkazish", "desc": "Buyurtma yetkazish vaqti -12% (har daraja)", "base": 50000, "max": 5},
	{"name": "Mijozlar oqimi", "desc": "Mijozlar tezroq va ko'proq keladi", "base": 60000, "max": 5},
	{"name": "Reklama", "desc": "Har sotuvdan +8% qo'shimcha daromad", "base": 70000, "max": 5},
]

static func upgrade_cost(i: int, lv: int) -> int:
	return int(UPGRADES[i]["base"]) * (lv + 1) * (lv + 1)

static func money(v: int) -> String:
	var s := str(abs(v))
	var out := ""
	var c := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		c += 1
		if c % 3 == 0 and i > 0:
			out = " " + out
	if v < 0:
		out = "-" + out
	return out + " so'm"
