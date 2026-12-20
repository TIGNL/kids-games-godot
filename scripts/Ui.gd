class_name Ui
extends RefCounted

## مساعدات واجهة مشتركة: الخط العربي، الألوان، الأزرار، الأصوات، النطق.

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
	return l


static func flat(color: Color, radius: int = 28, border: int = 0, border_color: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	if border > 0:
		sb.set_border_width_all(border)
		sb.border_color = border_color
	return sb


static func panel(color: Color, radius: int = 28, border: int = 0, border_color: Color = Color.TRANSPARENT) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", flat(color, radius, border, border_color))
	return p


static func button(text: String, color: Color, text_color: Color = Color.WHITE, font_size: int = 42) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", font())
	b.add_theme_font_size_override("font_size", font_size)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		b.add_theme_color_override(key, text_color)
	var normal := flat(color, 40)
	normal.content_margin_left = 36
	normal.content_margin_right = 36
	normal.content_margin_top = 16
	normal.content_margin_bottom = 16
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", flat(color.lightened(0.05), 40))
	b.add_theme_stylebox_override("pressed", flat(color.darkened(0.1), 40))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("disabled", flat(color.darkened(0.2), 40))
	return b


## دائرية ملوّنة قطرها diameter — عنصر «لون»
static func circle(color: Color, diameter: float, content: String = "") -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(diameter, diameter)
	var p := Panel.new()
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var border := 3 if color == Color.WHITE else 0
	p.add_theme_stylebox_override("panel", flat(color, int(diameter / 2.0), border, Color("D9D2C7")))
	holder.add_child(p)
	if content != "":
		var l := label(content, int(diameter * 0.42), Color.WHITE)
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(l)
	return holder


## عنصر التعلّم بحجم كبير: لون الآن، وشكل/رقم/حرف لاحقاً
static func element_view(element: Dictionary, size: float) -> Control:
	if element.has("glyph"):
		var box := Control.new()
		box.custom_minimum_size = Vector2(size, size)
		var l := label(str(element["glyph"]), int(size * 0.62), Color.html(str(element["color"])))
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		box.add_child(l)
		if element.has("word"):
			var w := label(str(element["word"]), int(size * 0.2), INK_SOFT)
			w.anchor_top = 0.82
			w.anchor_bottom = 1.12
			w.anchor_right = 1.0
			box.add_child(w)
		return box
	if element.has("kind"):
		# الأشكال: عالم لاحق
		return circle(Color.html(str(element["color"])), size)
	return circle(Color.html(str(element["color"])), size)


static func say(text: String) -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		return
	_utterance += 1
	var voice := ""
	var voices := DisplayServer.tts_get_voices_for_language("ar")
	if voices.size() > 0:
		voice = voices[0]
	DisplayServer.tts_speak(text, voice, 90, 1.0, 1.0, _utterance)


static func sfx(parent: Node, sound: String) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var stream: AudioStream = load("res://assets/audio/%s.wav" % sound)
	if stream == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = stream
	parent.get_tree().root.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
