extends Control

## شاشة البداية المؤقتة — تُثبت أن البناء والخط العربي يعملان على Actions.
## في المرحلة التالية تُستبدل بخريطة عالم الألوان.

const CREAM := Color("FBF6EF")
const INK := Color("3E3A34")
const CORAL := Color("F06A5E")

var _font: Font
var _say_id := 0


func _ready() -> void:
	_font = load("res://assets/fonts/BalooBhaijaan2.ttf")

	var bg := ColorRect.new()
	bg.color = CREAM
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 30)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(col)

	var title := Label.new()
	title.text = "ألعابي التعليمية"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.text_direction = Control.TEXT_DIRECTION_RTL
	title.add_theme_font_override("font", _font)
	title.add_theme_font_size_override("font_size", 92)
	title.add_theme_color_override("font_color", INK)
	col.add_child(title)

	var sub := Label.new()
	sub.text = "نسخة المحرك الجديد"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.text_direction = Control.TEXT_DIRECTION_RTL
	sub.add_theme_font_override("font", _font)
	sub.add_theme_font_size_override("font_size", 46)
	sub.add_theme_color_override("font_color", INK.lerp(CREAM, 0.45))
	col.add_child(sub)

	var btn := Button.new()
	btn.text = "مرحباً 👋"
	btn.custom_minimum_size = Vector2(340, 110)
	btn.add_theme_font_override("font", _font)
	btn.add_theme_font_size_override("font_size", 44)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	btn.add_theme_color_override("font_focus_color", Color.WHITE)
	var normal := StyleBoxFlat.new()
	normal.bg_color = CORAL
	normal.set_corner_radius_all(48)
	btn.add_theme_stylebox_override("normal", normal)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = CORAL.darkened(0.12)
	btn.add_theme_stylebox_override("pressed", pressed)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = CORAL.lightened(0.05)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.pressed.connect(_on_hello)
	col.add_child(btn)


func _on_hello() -> void:
	_say("أهلاً بك يا صديقتي")


func _say(text: String) -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		return
	_say_id += 1
	var voices := DisplayServer.tts_get_voices_for_language("ar")
	var voice := ""
	if voices.size() > 0:
		voice = voices[0]
	DisplayServer.tts_speak(text, voice, 80, 1.0, 1.0, 25, _say_id)
