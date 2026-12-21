class_name Ui
extends RefCounted

## مساعدات واجهة مشتركة: الخط العربي، الألوان، الأزرار، الأصوات، النطق.
## كل القياسات بوحدات منطقية ≈ dp (الشاشة 360×640).

const CREAM := Color("FBF6EF")
const INK := Color("3E3A34")
const INK_SOFT := Color("7A7268")
const CORAL := Color("F06A5E")
const SUN := Color("F2B94B")
const MINT := Color("6FBF8B")
const SKY := Color("6FA8DC")
const LILAC := Color("B07CC6")
const LINE := Color("EFE8DE")

static var _font: Font = null
static var _utterance := 0
static var bubble_host: Control = null
static var _bubble: Control = null


## وجه يرمش لعنصر تعلّم: جسم الشكل/الدائرة ثم عينان وابتسامة.
## لا يعترض اللمس، ولا يعيد الرسم إلا عند فتح/إغلاق العينين.
class Face extends Control:
	var tint := Color.WHITE
	var kind := ""
	var _blink := 2.0
	var _closed := false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_blink = randf_range(1.2, 3.4)
		set_process(true)

	func _process(delta: float) -> void:
		_blink -= delta
		if _blink > 0.0:
			return
		_closed = not _closed
		if _closed:
			_blink = 0.12
		else:
			_blink = randf_range(1.8, 4.2)
		queue_redraw()

	func _draw() -> void:
		var s := minf(size.x, size.y)
		if s < 10.0:
			return
		var c := size * 0.5
		var r := s * 0.44
		if kind == "rectangle":
			r = s * 0.34
		elif kind == "crescent":
			r = s * 0.4
		var edge := tint.lerp(Color("3E3A34"), 0.4)
		if kind == "":
			draw_circle(c, r, tint)
			draw_arc(c, r, 0.0, TAU, 36, edge, 2.5, true)
			draw_circle(c + Vector2(-r * 0.34, -r * 0.36), r * 0.15, Color(1, 1, 1, 0.45))
		else:
			var pts := Ui.shape_points(kind, r)
			var shifted := PackedVector2Array()
			for p in pts:
				shifted.append(c + p)
			draw_colored_polygon(shifted, tint)
			var ring := PackedVector2Array()
			for p in shifted:
				ring.append(p)
			ring.append(shifted[0])
			draw_polyline(ring, edge, 2.5, true)
			if kind != "crescent":
				draw_circle(c + Vector2(-r * 0.34, -r * 0.36), maxf(2.0, r * 0.15), Color(1, 1, 1, 0.45))
		_draw_face(c, s)

	func _draw_face(c: Vector2, s: float) -> void:
		var fr := s * 0.2
		if fr < 5.0:
			return
		var ink := Color("3E3A34") if tint.get_luminance() > 0.42 else Color.WHITE
		var openness := 0.12 if _closed else 1.0
		var eye := maxf(1.6, fr * 0.15)
		for side in [-1.0, 1.0]:
			draw_set_transform(c + Vector2(side * fr * 0.42, -fr * 0.08), 0.0, Vector2(1.0, openness))
			draw_circle(Vector2.ZERO, eye, ink)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if fr >= 8.0:
			draw_circle(c + Vector2(-fr * 0.68, fr * 0.22), fr * 0.13, Color(1.0, 0.6, 0.65, 0.45))
			draw_circle(c + Vector2(fr * 0.68, fr * 0.22), fr * 0.13, Color(1.0, 0.6, 0.65, 0.45))
		if _closed:
			draw_arc(c + Vector2(0.0, fr * 0.2), fr * 0.26, 0.4, PI - 0.4, 10, ink, 2.0, true)
		else:
			draw_arc(c + Vector2(0.0, fr * 0.16), fr * 0.34, 0.25, PI - 0.25, 12, ink, 2.0, true)


static func font() -> Font:
	if _font == null:
		_font = load("res://assets/fonts/BalooBhaijaan2.ttf")
	return _font


static func label(text: String, size: int, color: Color = INK) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func flat(color: Color, radius: int = 16, border: int = 0, border_color: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	if border > 0:
		sb.set_border_width_all(border)
		sb.border_color = border_color
	return sb


static func panel(color: Color, radius: int = 16, border: int = 0, border_color: Color = Color.TRANSPARENT) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", flat(color, radius, border, border_color))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


static func button(text: String, color: Color, text_color: Color = Color.WHITE, font_size: int = 24) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", font())
	b.add_theme_font_size_override("font_size", font_size)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		b.add_theme_color_override(key, text_color)
	var normal := flat(color, 24)
	normal.content_margin_left = 22
	normal.content_margin_right = 22
	normal.content_margin_top = 10
	normal.content_margin_bottom = 10
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", flat(color.lightened(0.05), 24))
	b.add_theme_stylebox_override("pressed", flat(color.darkened(0.1), 24))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("disabled", flat(color.darkened(0.2), 24))
	return b


## دائرة ملوّنة (لون) — عنصر «لون» للعرض فقط ولا يعترض اللمس
static func circle(color: Color, diameter: float, content: String = "") -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(diameter, diameter)
	holder.size = Vector2(diameter, diameter)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var p := Panel.new()
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var light := color.r > 0.93 and color.g > 0.93 and color.b > 0.93
	var border := 2 if light else 0
	p.add_theme_stylebox_override("panel", flat(color, int(diameter / 2.0), border, Color("D9D2C7")))
	holder.add_child(p)
	if content != "":
		var l := label(content, int(diameter * 0.42), Color.WHITE)
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		holder.add_child(l)
	return holder


## عنصر التعلّم للعرض. الأرقام والحروف كحرف أنيق، والألوان والأشكال بوجه يرمش.
static func element_view(element: Dictionary, size: float) -> Control:
	if element.has("glyph"):
		var box := Control.new()
		box.custom_minimum_size = Vector2(size, size)
		box.size = Vector2(size, size)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var glyph := str(element["glyph"])
		var ratio := 0.52 if glyph.length() > 1 else 0.72
		var l := label(glyph, int(size * ratio), Color.html(str(element["color"])))
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		box.add_child(l)
		return box
	var f := Face.new()
	f.tint = Color.html(str(element["color"]))
	if element.has("kind"):
		f.kind = str(element["kind"])
	f.custom_minimum_size = Vector2(size, size)
	f.size = Vector2(size, size)
	return f


## نقاط الأشكال العشرة (نفس أسماء عالم الأشكال)
static func shape_points(kind: String, r: float) -> PackedVector2Array:
	var pts: Array = []
	match kind:
		"square":
			pts = [Vector2(-r, -r), Vector2(r, -r), Vector2(r, r), Vector2(-r, r)]
		"rectangle":
			pts = [Vector2(-r * 1.3, -r * 0.7), Vector2(r * 1.3, -r * 0.7), Vector2(r * 1.3, r * 0.7), Vector2(-r * 1.3, r * 0.7)]
		"triangle":
			for i in 3:
				var ta := -PI * 0.5 + i * TAU / 3.0
				pts.append(Vector2(cos(ta), sin(ta)) * r)
		"star":
			for i in 10:
				var sr: float = r if i % 2 == 0 else r * 0.45
				var sa := -PI * 0.5 + i * PI / 5.0
				pts.append(Vector2(cos(sa), sin(sa)) * sr)
		"heart":
			for i in 22:
				var ht := i * TAU / 22.0
				var hx := 16.0 * pow(sin(ht), 3.0)
				var hy := -(13.0 * cos(ht) - 5.0 * cos(2.0 * ht) - 2.0 * cos(3.0 * ht) - cos(4.0 * ht))
				pts.append(Vector2(hx, hy) * (r / 16.0))
		"diamond":
			pts = [Vector2(0, -r), Vector2(r, 0), Vector2(0, r), Vector2(-r, 0)]
		"hexagon":
			for i in 6:
				var ha := -PI * 0.5 + i * TAU / 6.0
				pts.append(Vector2(cos(ha), sin(ha)) * r)
		"crescent":
			for i in 14:
				var ca := deg_to_rad(50.0) + (i / 13.0) * deg_to_rad(260.0)
				pts.append(Vector2(cos(ca), sin(ca)) * r)
			for i in 14:
				var cb := deg_to_rad(310.0) + (i / 13.0) * deg_to_rad(100.0)
				pts.append(Vector2(-r * 0.35, 0.0) + Vector2(cos(cb), sin(cb)) * (r * 0.9))
		"oval":
			for i in 18:
				var oa := i * TAU / 18.0
				pts.append(Vector2(cos(oa), sin(oa) * 0.66) * r)
		_:
			for i in 16:
				var da := i * TAU / 16.0
				pts.append(Vector2(cos(da), sin(da)) * r)
	var out := PackedVector2Array()
	for q in pts:
		out.append(q)
	return out


## ينطق النص ويظهر فقاعة الكلمة معه في الوقت نفسه
static func say(text: String) -> void:
	if bubble_host != null and is_instance_valid(bubble_host) and bubble_host.is_inside_tree() and bubble_host.size.x > 10.0:
		bubble(bubble_host, Vector2(bubble_host.size.x * 0.5, bubble_host.size.y - 28.0), text, Color("D9CEBF"))
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		return
	_utterance += 1
	var voice := ""
	var voices := DisplayServer.tts_get_voices_for_language("ar")
	if voices.size() > 0:
		voice = voices[0]
	DisplayServer.tts_speak(text, voice, 90, 1.0, 1.0, _utterance)


## فقاعة كلمة تكبر نابضة ثم تتلاشى — واحدة فقط في كل لحظة
static func bubble(parent: Control, at: Vector2, text: String, col: Color) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	if _bubble != null and is_instance_valid(_bubble):
		_bubble.queue_free()
	var fs := 20
	var tw := font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var w := tw.x + 30.0
	var h := 42.0
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", flat(Color.WHITE, 16, 2, col))
	panel.size = Vector2(w, h)
	var l := label(text, fs, INK)
	l.size = Vector2(w, h)
	panel.add_child(l)
	parent.add_child(panel)
	var px := clampf(at.x - w * 0.5, 4.0, maxf(4.0, parent.size.x - w - 4.0))
	var py := at.y - h - 26.0
	if py < 4.0:
		py = at.y + 30.0
	panel.position = Vector2(px, py)
	panel.pivot_offset = Vector2(w * 0.5, h * 0.5)
	panel.scale = Vector2(0.3, 0.3)
	var grow := panel.create_tween()
	grow.tween_property(panel, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var wait := panel.create_tween()
	wait.tween_interval(1.2)
	wait.tween_property(panel, "modulate:a", 0.0, 0.3)
	wait.tween_callback(panel.queue_free)
	_bubble = panel


## سحق وتمدد نابض عند اللمس (spring) — يلغي أي نبضة سابقة على نفس العنصر
static func spring(node: Control) -> void:
	if node == null or not is_instance_valid(node) or not node.is_inside_tree():
		return
	var old: Tween = null
	if node.has_meta("spring_tween"):
		old = node.get_meta("spring_tween") as Tween
	if old != null and old.is_valid():
		old.kill()
	node.pivot_offset = node.size * 0.5
	node.scale = Vector2(1.07, 0.88)
	var tw := node.create_tween()
	node.set_meta("spring_tween", tw)
	tw.tween_property(node, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## ظهور مرتد من حجم أصغر مع تلاشٍ تدريجي — للشاشة أو البطاقة الجديدة
static func pop_in(node: Control, secs: float = 0.32, from_scale: float = 0.5) -> void:
	if node == null or not is_instance_valid(node) or not node.is_inside_tree():
		return
	node.pivot_offset = node.size * 0.5
	node.scale = Vector2(from_scale, from_scale)
	node.modulate.a = 0.0
	var tw := node.create_tween()
	tw.tween_property(node, "scale", Vector2.ONE, secs).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(node, "modulate:a", 1.0, secs * 0.6)


## يربط كل زر في الشجرة بالنبضة عند الضغط (مرة واحدة لكل زر)
static func spring_buttons(root: Node) -> void:
	if root == null:
		return
	var b := root as Button
	if b != null and not b.has_meta("springy"):
		b.set_meta("springy", true)
		b.button_down.connect(func() -> void: spring(b))
	for c in root.get_children():
		spring_buttons(c)


static func sfx(parent: Node, sound: String, pitch: float = 1.0) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var stream: AudioStream = load("res://assets/audio/%s.wav" % sound)
	if stream == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = stream
	var final_pitch := pitch
	if is_equal_approx(pitch, 1.0) and sound == "pop":
		final_pitch = randf_range(0.9, 1.18)
	p.pitch_scale = clampf(final_pitch, 0.5, 2.0)
	parent.get_tree().root.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
