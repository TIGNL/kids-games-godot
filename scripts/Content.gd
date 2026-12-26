class_name Content
extends RefCounted

## كل محتوى التعلّم منقول من التطبيق الحالي (Compose) إلى Godot.

const WORLDS := [
	{"id": 1, "title": "الألوان", "subtitle": "تعلّمي الألوان", "color": "F44336"},
	{"id": 2, "title": "الأشكال", "subtitle": "اكتشفي الأشكال", "color": "42A5F5"},
	{"id": 3, "title": "الأرقام", "subtitle": "عدّي معي", "color": "FDD835"},
	{"id": 4, "title": "الحروف", "subtitle": "حروفي العربية", "color": "66BB6A"},
]

const NUMBER_NAMES := [
	"واحد", "اثنان", "ثلاثة", "أربعة", "خمسة",
	"ستة", "سبعة", "ثمانية", "تسعة", "عشرة",
]
const NUMBER_GLYPHS := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "10"]
const NUMBER_COLORS := [
	"EF5350", "42A5F5", "66BB6A", "FFA726", "FDD835",
	"26C6DA", "EC407A", "AB47BC", "7E57C2", "8D6E63",
]

const LETTER_ALPHABET := [
	"أ", "ب", "ت", "ث", "ج", "ح", "خ", "د", "ذ", "ر", "ز", "س", "ش",
	"ص", "ض", "ط", "ظ", "ع", "غ", "ف", "ق", "ك", "ل", "م", "ن", "ه", "و", "ي",
]
const LETTER_WORDS := [
	"أسد", "بطة", "تفاحة", "ثعلب", "جمل", "حصان", "خروف", "دب", "ذئب", "رمان",
	"زهرة", "سمكة", "شمس", "صقر", "ضفدع", "طائرة", "ظرف", "عصفور", "غزال", "فيل",
	"قمر", "كتاب", "ليمون", "موز", "نحلة", "هدهد", "وردة", "يد",
]
const LETTER_COLORS := [
	"EF5350", "42A5F5", "66BB6A", "FFA726", "FDD835",
	"26C6DA", "EC407A", "AB47BC", "7E57C2", "8D6E63",
]

## حروف متشابهة الرسم (لمشتتات تدرّب التمييز البصري)
const LETTER_GROUPS := [
	["ب", "ت", "ث"],
	["ج", "ح", "خ"],
	["د", "ذ"],
	["ر", "ز"],
	["س", "ش"],
	["ص", "ض"],
	["ط", "ظ"],
	["ع", "غ"],
	["ف", "ق"],
	["ن", "ه"],
	["و", "ي"],
	["ك", "ل", "م"],
]

## أسماء الأشكال
const SHAPES := [
	{"id": 1, "label": "الدائرة", "kind": "circle", "color": "EF5350"},
	{"id": 2, "label": "المربع", "kind": "square", "color": "42A5F5"},
	{"id": 3, "label": "المستطيل", "kind": "rectangle", "color": "66BB6A"},
	{"id": 4, "label": "المثلث", "kind": "triangle", "color": "FFA726"},
	{"id": 5, "label": "النجمة", "kind": "star", "color": "FDD835"},
	{"id": 6, "label": "القلب", "kind": "heart", "color": "EC407A"},
	{"id": 7, "label": "البيضاوي", "kind": "oval", "color": "26C6DA"},
	{"id": 8, "label": "المعين", "kind": "diamond", "color": "AB47BC"},
	{"id": 9, "label": "الهلال", "kind": "crescent", "color": "7E57C2"},
	{"id": 10, "label": "السداسي", "kind": "hexagon", "color": "8D6E63"},
]

const COLOR_ELEMENTS := [
	{"id": 1, "label": "الأحمر", "color": "F44336"},
	{"id": 2, "label": "الأزرق", "color": "42A5F5"},
	{"id": 3, "label": "الأصفر", "color": "FDD835"},
	{"id": 4, "label": "الأخضر", "color": "66BB6A"},
	{"id": 5, "label": "البرتقالي", "color": "FFA726"},
	{"id": 6, "label": "البنفسجي", "color": "AB47BC"},
	{"id": 7, "label": "الوردي", "color": "EC407A"},
	{"id": 8, "label": "البني", "color": "8D6E63"},
	{"id": 9, "label": "الأبيض", "color": "FFFFFF"},
	{"id": 10, "label": "الأسود", "color": "212121"},
]


static func world_of(world_id: int) -> Dictionary:
	var i := clampi(world_id, 1, WORLDS.size()) - 1
	return WORLDS[i]


static func world_color(world: Dictionary) -> Color:
	return Color.html(world["color"])


## لون العالم للنص فوق الخلفية الفاتحة (يُغمَّق الأصفر ونحوه للوضوح)
static func world_ink(world: Dictionary) -> Color:
	var c := world_color(world)
	return c.darkened(0.22) if c.get_luminance() > 0.7 else c


## لون النص فوق زر بلون العالم
static func world_on(world: Dictionary) -> Color:
	return Color("3E3A34") if world_color(world).get_luminance() > 0.6 else Color.WHITE


## نقاط رسم كل شكل من Content.SHAPES كمضلّع مغلق حول المركز بنصف قطر r
static func shape_points(kind: String, r: float) -> PackedVector2Array:
	var pts: Array = []
	match kind:
		"circle":
			for i in 24:
				var a := i * TAU / 24.0
				pts.append(Vector2(cos(a), sin(a)) * r)
		"square":
			pts = [Vector2(-r, -r), Vector2(r, -r), Vector2(r, r), Vector2(-r, r)]
		"rectangle":
			pts = [Vector2(-r * 1.3, -r * 0.7), Vector2(r * 1.3, -r * 0.7), Vector2(r * 1.3, r * 0.7), Vector2(-r * 1.3, r * 0.7)]
		"triangle":
			for i in 3:
				var t1 := -PI * 0.5 + i * TAU / 3.0
				pts.append(Vector2(cos(t1), sin(t1)) * r)
		"star":
			for i in 10:
				var rr: float = r if i % 2 == 0 else r * 0.45
				var t2 := -PI * 0.5 + i * PI / 5.0
				pts.append(Vector2(cos(t2), sin(t2)) * rr)
		"heart":
			for i in 22:
				var t3 := i * TAU / 22.0
				var x := 16.0 * pow(sin(t3), 3.0)
				var y := -(13.0 * cos(t3) - 5.0 * cos(2.0 * t3) - 2.0 * cos(3.0 * t3) - cos(4.0 * t3))
				pts.append(Vector2(x, y) * (r / 16.0))
		"diamond":
			pts = [Vector2(0, -r), Vector2(r, 0), Vector2(0, r), Vector2(-r, 0)]
		"oval":
			for i in 18:
				var t7 := i * TAU / 18.0
				pts.append(Vector2(cos(t7), sin(t7) * 0.66) * r)
		"crescent":
			for i in 14:
				var t5 := deg_to_rad(50.0) + (i / 13.0) * deg_to_rad(260.0)
				pts.append(Vector2(cos(t5), sin(t5)) * r)
			for i in 14:
				var t6 := deg_to_rad(310.0) + (i / 13.0) * deg_to_rad(100.0)
				pts.append(Vector2(-r * 0.35, 0.0) + Vector2(cos(t6), sin(t6)) * (r * 0.9))
		"hexagon":
			for i in 6:
				var t4 := -PI * 0.5 + i * TAU / 6.0
				pts.append(Vector2(cos(t4), sin(t4)) * r)
		_:
			for i in 16:
				var t8 := i * TAU / 16.0
				pts.append(Vector2(cos(t8), sin(t8)) * r)
	var out := PackedVector2Array()
	for q in pts:
		out.append(q)
	return out


static var _elements_cache := {}


static func elements_for(world_id: int) -> Array:
	if _elements_cache.has(world_id):
		return (_elements_cache[world_id] as Array).duplicate()
	var out: Array = []
	match world_id:
		1:
			out = COLOR_ELEMENTS.duplicate(true)
		2:
			out = SHAPES.duplicate(true)
		3:
			for i in 10:
				out.append({
					"id": i + 1,
					"label": NUMBER_NAMES[i],
					"glyph": NUMBER_GLYPHS[i],
					"color": NUMBER_COLORS[i],
				})
		_:
			for i in LETTER_ALPHABET.size():
				out.append({
					"id": i + 1,
					"label": LETTER_ALPHABET[i],
					"glyph": LETTER_ALPHABET[i],
					"word": LETTER_WORDS[i],
					"color": LETTER_COLORS[i % LETTER_COLORS.size()],
				})
	_elements_cache[world_id] = out.duplicate(true)
	return out


## عناصر مشتّتة (غير العنصر الصحيح) بترتيب ثابت لكل (عالم، عنصر، عدّاد)
static func distractors(world_id: int, element_id: int, count: int, seed_value: int) -> Array:
	var pool := []
	var mine := ""
	for e in elements_for(world_id):
		if e["id"] != element_id:
			pool.append(e)
		else:
			mine = str(e["label"])
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	# في عالم الحروف: قدّم الحروف المتشابهة الشكل لتدرّب التمييز
	if world_id == 4 and mine != "":
		var near: Array = []
		var far: Array = []
		for e in pool:
			if _same_letter_group(mine, str(e["label"])):
				near.append(e)
			else:
				far.append(e)
		pool = near + far
	return pool.slice(0, count)


static func _same_letter_group(a: String, b: String) -> bool:
	for grp in LETTER_GROUPS:
		if a in grp and b in grp:
			return true
	return false


## خيارات اللعبة: العنصر الصحيح + مشتتات، مخلوطة بترتيب ثابت
static func options(world_id: int, element: Dictionary, count: int, seed_value: int) -> Array:
	var out := distractors(world_id, element["id"], count - 1, seed_value)
	out.append(element)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7 + 3
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = out[i]
		out[i] = out[j]
		out[j] = tmp
	return out


## جملة سياقية عند النجاح: «أحسنتِ! هذا الشكل الدائرة»
static func success_line(world_id: int, element: Dictionary) -> String:
	match world_id:
		1:
			return "أحسنتِ! هذا اللون %s" % element["label"]
		2:
			return "وجدتِ %s" % element["label"]
		3:
			return "أحسنتِ! هذا الرقم %s" % element["label"]
		_:
			return "أحسنتِ! هذا الحرف %s" % element["label"]
