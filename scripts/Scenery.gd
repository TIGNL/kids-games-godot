class_name Scenery
extends Control

## ديكور حيّ لخريطة المستويات الأفقية: شمس عند البداية، غيوم تعبر السماء،
## شجرة عند النهاية، وزهور على حافتي الطريق. كل عنصر قابل للمس فينبض ويتكلم.

const PULSE := 0.7

var t := 0.0
var _sun := 0.0
var _clouds: Array = []
var _tree := 0.0
var _flowers: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)


func _process(delta: float) -> void:
	t += delta
	_sun = maxf(0.0, _sun - delta)
	_tree = maxf(0.0, _tree - delta)
	for i in _clouds.size():
		_clouds[i] = maxf(0.0, float(_clouds[i]) - delta)
	for i in _flowers.size():
		_flowers[i] = maxf(0.0, float(_flowers[i]) - delta)
	_ensure()
	queue_redraw()


func _ensure() -> void:
	while _clouds.size() < 3:
		_clouds.append(0.0)
	var count := _flower_count()
	while _flowers.size() < count:
		_flowers.append(0.0)


# ============ المواقع (مشتركة بين الرسم واللمس) ============

## الشمس في أعلى يمين الخريطة (بداية الرحلة)
func _sun_pos() -> Vector2:
	var y := clampf(size.y * 0.27, 60.0, 92.0)
	return Vector2(maxf(64.0, size.x - 46.0), y)


## الغيوم موزّعة على عرض الخريطة في شريط السماء العلوي
func _cloud_pos(i: int) -> Vector2:
	var drift := sin(t * 0.5 + i * 2.1) * 14.0
	var fracs := [0.16, 0.48, 0.78]
	var ys := [0.24, 0.40, 0.22]
	var x := size.x * float(fracs[i % 3]) + drift
	var y := clampf(size.y * float(ys[i % 3]), 60.0, 112.0)
	return Vector2(clampf(x, 26.0, maxf(26.0, size.x - 26.0)), y)


## الشجرة عند نهاية الرحلة (أقصى اليسار) على الحافة السفلية
func _tree_pos() -> Vector2:
	return Vector2(26.0, size.y - 2.0)


## زهرة كل ~190 نقطة على امتداد الخريطة
func _flower_count() -> int:
	return maxi(2, int(size.x / 190.0))


## الزهور تتناوب بين الحافة السفلية والحافة العلوية (أسفل شريط العناوين)
func _flower_pos(i: int) -> Vector2:
	var n := _flower_count()
	var x := 70.0 + i * 190.0
	if n > 1:
		x = minf(x, maxf(70.0, size.x - 30.0))
	var y := size.y - 18.0 if i % 2 == 0 else 56.0
	return Vector2(x, y)


# ============ اللمس ============

## معرّف العنصر تحت النقطة: 0 الشمس، 1..3 الغيوم، 4 الشجرة، 5+ الزهور؛ أو -1
func hit_test(pos: Vector2) -> int:
	if pos.distance_to(_sun_pos()) < 34.0:
		return 0
	for i in 3:
		if pos.distance_to(_cloud_pos(i)) < 34.0:
			return 1 + i
	if pos.distance_to(_tree_pos() + Vector2(0, -50)) < 48.0:
		return 4
	for i in _flower_count():
		if pos.distance_to(_flower_pos(i)) < 20.0:
			return 5 + i
	return -1


func react(id: int) -> bool:
	if id < 0:
		return false
	_ensure()
	match id:
		0:
			_sun = PULSE
			Ui.say("القمر" if _night() else "الشمس")
			Ui.sfx(self, "sparkle", 1.15)
		1, 2, 3:
			_clouds[id - 1] = PULSE
			Ui.say("السحابة")
			Ui.sfx(self, "pop", 1.3)
		4:
			_tree = PULSE
			Ui.say("الشجرة")
			Ui.sfx(self, "pop", 0.9)
		_:
			var fi := id - 5
			if fi < _flowers.size():
				_flowers[fi] = PULSE
			# اسم اللون يعلّم لونًا إضافيًا بلا شاشة
			var cname := "الوردية" if fi % 2 == 0 else "البنفسجية"
			Ui.say("الزهرة %s" % cname)
			Ui.sfx(self, "sparkle", 1.35)
	return true


# ============ الرسم ============

func _draw() -> void:
	if size.x < 40.0 or size.y < 60.0:
		return
	_ensure()
	if _night():
		_draw_moon()
	else:
		_draw_sun()
	for i in 3:
		_draw_cloud(i)
	_draw_tree()
	for i in _flower_count():
		_draw_flower(i)


## هل الوقت ليلًا؟ (يحدد الشمس أو القمر)
func _night() -> bool:
	var h := int(Time.get_time_dict_from_system()["hour"])
	return h < 6 or h >= 18


func _draw_moon() -> void:
	var c := _sun_pos()
	var boost := _sun / PULSE
	draw_circle(c, 18.0 + boost * 2.0, Color("F4EBD0"))
	draw_circle(c + Vector2(7.0, -4.0), 15.0 + boost * 2.0, Color("FBF6EF"))
	for i in 5:
		var a := t * 0.12 + i * TAU / 5.0
		var sp := c + Vector2(cos(a), sin(a)) * (40.0 + 6.0 * sin(t + i))
		draw_circle(sp, 1.6 + 1.2 * absf(sin(t * 2.0 + i)), Color("F2E3A0"))


func _draw_sun() -> void:
	var c := _sun_pos()
	var boost := _sun / PULSE
	var rot := t * 0.25 + boost * 1.4
	for i in 8:
		var a := rot + i * TAU / 8.0
		var p1 := c + Vector2(cos(a), sin(a)) * (28.0 + boost * 2.0)
		var p2 := c + Vector2(cos(a), sin(a)) * (36.0 + boost * 9.0)
		draw_line(p1, p2, Color("F7C948"), 3.0, true)
	draw_circle(c, 20.0 + boost * 2.5, Color("FFD86B"))
	draw_circle(c + Vector2(-6, -6), 6.0, Color("FFE9A8"))


func _draw_cloud(i: int) -> void:
	var c := _cloud_pos(i)
	var boost := float(_clouds[i]) / PULSE
	var s := 1.0 + boost * 0.18
	var night := _night()
	var col := Color("C9CBD8") if night else Color("DCE9F3")
	var shade := Color("B7B9C8") if night else Color("C6D9E6")
	draw_circle(c + Vector2(0, 6) * s, 14.0 * s, shade)
	draw_circle(c, 16.0 * s, col)
	draw_circle(c + Vector2(17, 5) * s, 12.0 * s, col)
	draw_circle(c + Vector2(-17, 6) * s, 11.0 * s, col)
	draw_circle(c + Vector2(2, 9) * s, 13.0 * s, col)


func _draw_tree() -> void:
	var base := _tree_pos()
	var boost := _tree / PULSE
	var sway := sin(t * 1.1) * 3.0 + boost * sin(t * 14.0) * 9.0
	draw_circle(Vector2(base.x, base.y + 2.0), 20.0, Color(0, 0, 0, 0.05))
	draw_rect(Rect2(base.x - 5.0, base.y - 46.0, 10.0, 46.0), Color("B08968"), true)
	draw_circle(base + Vector2(sway, -64.0), 26.0, Color("8FCB81"))
	draw_circle(base + Vector2(-18.0 + sway, -50.0), 18.0, Color("7DBF70"))
	draw_circle(base + Vector2(18.0 + sway, -48.0), 17.0, Color("9BD48C"))


func _draw_flower(i: int) -> void:
	var p := _flower_pos(i)
	var boost := float(_flowers[i]) / PULSE
	var s := 1.0 + boost * 0.5
	var petal := Color("FF9EB0") if i % 2 == 0 else Color("C9A7E8")
	draw_line(p + Vector2(0, 12), p, Color("6FAF55"), 2.0)
	for k in 5:
		var a := k * TAU / 5.0 - PI * 0.5
		draw_circle(p + Vector2(cos(a), sin(a)) * 5.0 * s, 4.0 * s, petal)
	draw_circle(p, 3.0 * s, Color("FFF3C4"))
