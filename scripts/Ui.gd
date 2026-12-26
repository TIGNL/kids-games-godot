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


## مفتاح تشغيل/إيقاف مرسوم: مسار يتلوّن ودائرة تنزلق بحركة قصيرة
class Switch extends Button:
	var on_color := Color("6FBF8B")
	var off_color := Color("DED7CD")
	var _x := 0.0
	var _silent := false
	var _tw: Tween = null

	func _init() -> void:
		toggle_mode = true
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(54, 32)
		mouse_filter = Control.MOUSE_FILTER_PASS
		for key in ["normal", "hover", "pressed", "focus", "disabled"]:
			add_theme_stylebox_override(key, StyleBoxEmpty.new())
		toggled.connect(_animate)
		resized.connect(queue_redraw)

	func set_on(on: bool) -> void:
		_silent = true
		button_pressed = on
		_silent = false
		_x = 1.0 if on else 0.0
		queue_redraw()

	func _animate(on: bool) -> void:
		if _silent:
			return
		# حركة واحدة فقط، تُلغى السابقة
		if _tw != null and _tw.is_valid():
			_tw.kill()
		_tw = create_tween()
		_tw.tween_method(_set_x, _x, 1.0 if on else 0.0, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	func _set_x(v: float) -> void:
		_x = v
		queue_redraw()

	func _draw() -> void:
		var h := minf(size.y * 0.62, size.x * 0.6)
		var w := size.x - 8.0
		if w <= h or h <= 4.0:
			return
		var r := h * 0.5
		var rect := Rect2(Vector2(4.0, (size.y - h) * 0.5), Vector2(w, h))
		var col := off_color.lerp(on_color, _x)
		draw_style_box(Ui.flat(col, int(r)), rect)
		var kr := r - 3.0
		var kx := rect.position.x + r + _x * (w - h)
		draw_circle(Vector2(kx + 1.0, rect.position.y + r + 2.0), kr, Color(0, 0, 0, 0.10))
		draw_circle(Vector2(kx, rect.position.y + r), kr, Color.WHITE)
		# علامة داخل المقبض حتى لا يعتمد على اللون وحده
		if _x > 0.5:
			var cc := Vector2(kx, rect.position.y + r)
			draw_line(cc + Vector2(-kr * 0.45, 0.0), cc + Vector2(-kr * 0.1, kr * 0.35), on_color, maxf(1.5, kr * 0.28), true)
			draw_line(cc + Vector2(-kr * 0.1, kr * 0.35), cc + Vector2(kr * 0.45, -kr * 0.3), on_color, maxf(1.5, kr * 0.28), true)

static var _font: Font = null
static var _utterance := 0
static var speech_volume := 90
static var speech_rate := 1.0
static var sfx_volume := 1.0
static var child_name := ""
static var repeat_speech := false
static var _diag: Array = []
static var _pending_diag: Array = []
static var _last_praise := -1
static var _voices_ready := false
static var _ar_voice := ""
static var _all_voices := 0
static var _speaking := false
static var _streams: Dictionary = {}
static var last_spoken := ""
static var voice_choice := ""
const PRAISES := ["أحسنتِ!", "ما شاء الله!", "رائعة يا بطلة!", "ممتازة!", "أنتِ نجمة!", "أبدعتِ!"]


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
	var hover := flat(color.lightened(0.05), 24)
	var pressed := flat(color.darkened(0.1), 24)
	var disabled := flat(color.darkened(0.2), 24)
	# هوامش موحّدة في كل الحالات حتى لا يقفز النص عند اللمس
	for sb in [normal, hover, pressed, disabled]:
		sb.content_margin_left = 22
		sb.content_margin_right = 22
		sb.content_margin_top = 10
		sb.content_margin_bottom = 10
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("disabled", disabled)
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
	var border := 3 if light else 0
	p.add_theme_stylebox_override("panel", flat(color, int(diameter / 2.0), border, Color("B9B0A3")))
	holder.add_child(p)
	if content != "":
		var l := label(content, int(diameter * 0.42), Color.WHITE)
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		holder.add_child(l)
	return holder


## شكل مرسوم بلونه الحقيقي (دائرة/مربع/مثلث/نجمة/قلب/هلال…) يملأ المربّع المعيّن
class ShapeView extends Control:
	var kind := "circle"
	var col := Color.WHITE

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w <= 1.0 or h <= 1.0:
			return
		var pts := Content.shape_points(kind, 100.0)
		if pts.size() < 3:
			return
		var minv: Vector2 = pts[0]
		var maxv: Vector2 = pts[0]
		for p in pts:
			minv = Vector2(minf(minv.x, p.x), minf(minv.y, p.y))
			maxv = Vector2(maxf(maxv.x, p.x), maxf(maxv.y, p.y))
		var bw := maxv.x - minv.x
		var bh := maxv.y - minv.y
		if bw <= 0.0 or bh <= 0.0:
			return
		# يملأ المربع بمساحة آمنة من الحواف ويتوسّطه
		var s := minf(w * 0.94 / bw, h * 0.94 / bh)
		var cx := (minv.x + maxv.x) * 0.5
		var cy := (minv.y + maxv.y) * 0.5
		var out := PackedVector2Array()
		for q in pts:
			out.append(Vector2((q.x - cx) * s + w * 0.5, (q.y - cy) * s + h * 0.5))
		# تثليث يدوي: الأشكال المقعرة (نجمة/قلب/هلال) لا تُرسم صحيحًا بمضلّع واحد
		var tri := Geometry2D.triangulate_polygon(out)
		if tri.is_empty():
			draw_colored_polygon(out, col)
			return
		for i in range(0, tri.size() - 2, 3):
			draw_colored_polygon(PackedVector2Array([out[tri[i]], out[tri[i + 1]], out[tri[i + 2]]]), col)


## عنصر التعلّم للعرض (كما في ElementFace الأصلي). كل شيء IGNORE للمس.
static func element_view(element: Dictionary, size: float) -> Control:
	if element.has("glyph"):
		var box := Control.new()
		box.custom_minimum_size = Vector2(size, size)
		box.size = Vector2(size, size)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var glyph := str(element["glyph"])
		var ratio := 0.62 if glyph.length() > 1 else 0.72
		var gcol := Color.html(str(element["color"]))
		# الألوان الفاتحة (أبيض، أصفر) تصعب قراءتها على الخلفية الفاتحة
		if gcol.get_luminance() > 0.8:
			gcol = gcol.darkened(0.4)
		var l := label(glyph, int(size * ratio), gcol)
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		box.add_child(l)
		return box
	if element.has("kind"):
		var sv := ShapeView.new()
		sv.kind = str(element["kind"])
		sv.col = Color.html(str(element["color"]))
		# الألوان شديدة الفتح (أبيض وأشباهه) تحتاج تغميقًا بسيطًا لتُرى على الخلفية الفاتحة
		if sv.col.get_luminance() > 0.9:
			sv.col = sv.col.darkened(0.25)
		sv.custom_minimum_size = Vector2(size, size)
		sv.size = Vector2(size, size)
		sv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sv.set_meta("shape_kind", sv.kind)
		return sv
	return circle(Color.html(str(element["color"])), size)


## يقرأ أصوات الجهاز مرة واحدة فقط — استعلام TTS في كل نطق كان يبطئ الواجهة بشدة
static func _ensure_voices() -> void:
	if _voices_ready:
		return
	_voices_ready = true
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		return
	var ar: Variant = DisplayServer.tts_get_voices_for_language("ar")
	_all_voices = DisplayServer.tts_get_voices().size()
	_ar_voice = ""
	if voice_choice != "" and ar.has(voice_choice):
		_ar_voice = voice_choice
	elif ar.size() > 0:
		_ar_voice = str(ar[0])


## ينطق النص فقط إن وُجد صوت عربي على الجهاز، مع قطع النطق السابق
static func say(text: String) -> void:
	_ensure_voices()
	if _ar_voice != "" and speech_volume > 0:
		last_spoken = text
		_utterance += 1
		_speaking = true
		DisplayServer.tts_speak(text, _ar_voice, clampi(speech_volume, 0, 100), 1.0, clampf(speech_rate, 0.5, 2.0), _utterance, true)
		if repeat_speech:
			_utterance += 1
			DisplayServer.tts_speak(text, _ar_voice, clampi(speech_volume, 0, 100), 1.0, clampf(speech_rate, 0.5, 2.0), _utterance, false)
	var line := "%s | %s | ar=%s all=%d" % [Time.get_time_string_from_system(), text, _ar_voice if _ar_voice != "" else "none", _all_voices]
	_diag.append(line)
	if _diag.size() > 100:
		_diag.pop_front()
	_write_diag(line)


## يقطع النطق الحالي فورًا (فقط إن كان هناك ما يُنطق)
static func stop_speech() -> void:
	if _speaking and _ar_voice != "":
		DisplayServer.tts_stop()
	_speaking = false


## سطر تتبّع قصير في السجل التشخيصي (الأحداث المهمة في الواجهة)
static func trace(text: String) -> void:
	var line := "%s | • %s" % [Time.get_time_string_from_system(), text]
	_diag.append(line)
	if _diag.size() > 100:
		_diag.pop_front()
	_write_diag(line)


## جملة مدح عشوائية حتى لا تتكرر نفس الكلمة مرتين وراء بعض
static func praise() -> String:
	var i := randi() % PRAISES.size()
	if PRAISES.size() > 1:
		while i == _last_praise:
			i = randi() % PRAISES.size()
	_last_praise = i
	return PRAISES[i]


## اهتزاز خفيف (لا يفعل شيئًا على الأجهزة التي لا تدعمه)
static func hum(ms: int = 10) -> void:
	Input.vibrate_handheld(clampi(ms, 1, 400))


## خط صغير تحت النص يدل أنه يُنطق عند لمسه
static func _speak_cue(node: Control) -> void:
	if node.has_meta("speak_cue"):
		return
	node.set_meta("speak_cue", true)
	var cue := Panel.new()
	cue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cue.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	cue.offset_left = -9
	cue.offset_right = 9
	cue.offset_top = -4
	cue.offset_bottom = -1
	cue.add_theme_stylebox_override("panel", flat(Color(INK.r, INK.g, INK.b, 0.22), 2))
	node.add_child(cue)


## يجعل عنصرًا يعيد نطق نصه عند اللمس
static func speakable(node: Control, text: String) -> void:
	if node == null:
		return
	node.mouse_filter = Control.MOUSE_FILTER_STOP
	_speak_cue(node)
	node.gui_input.connect(func(ev: InputEvent) -> void:
		var touched := false
		if ev is InputEventScreenTouch:
			touched = (ev as InputEventScreenTouch).pressed
		elif ev is InputEventMouseButton:
			touched = (ev as InputEventMouseButton).pressed
		if touched:
			say(text)
			spring(node)
	)


## مثل speakable لكن النص يُحدَّد وقت اللمس
static func speakable_live(node: Control, text_of: Callable) -> void:
	if node == null:
		return
	node.mouse_filter = Control.MOUSE_FILTER_STOP
	_speak_cue(node)
	node.gui_input.connect(func(ev: InputEvent) -> void:
		var touched := false
		if ev is InputEventScreenTouch:
			touched = (ev as InputEventScreenTouch).pressed
		elif ev is InputEventMouseButton:
			touched = (ev as InputEventMouseButton).pressed
		if touched:
			say(str(text_of.call()))
			spring(node)
	)


## تقرير تشخيصي عن النطق: هل يوجد صوت عربي، وآخر المحاولات والأحداث
static func diag_report() -> String:
	_ensure_voices()
	var lines: Array = []
	var has_tts := DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH)
	lines.append("tts=%s  ar_voice=%s  all=%d" % [str(has_tts), _ar_voice if _ar_voice != "" else "none", _all_voices])
	lines.append_array(_diag.slice(maxi(0, _diag.size() - 30)))
	return "\n".join(lines)


## سجل التشخيص يُجمع في الذاكرة ويُكتب للقرص دفعة واحدة (أخف على الحركة)
static func _write_diag(line: String) -> void:
	_pending_diag.append(line)
	if _pending_diag.size() >= 30:
		flush_diag()


## يكتب الأسطر المعلّقة في السجل مرة واحدة
static func flush_diag() -> void:
	if _pending_diag.is_empty():
		return
	var path := "user://diag.log"
	var f: FileAccess = null
	if FileAccess.file_exists(path):
		f = FileAccess.open(path, FileAccess.READ_WRITE)
		if f != null and f.get_length() > 30000:
			f.close()
			f = FileAccess.open(path, FileAccess.WRITE)
	else:
		f = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		_pending_diag.clear()
		return
	f.seek_end()
	for line in _pending_diag:
		f.store_line(str(line))
	f.close()
	_pending_diag.clear()


## يمسح سجل التشخيص القديم ويبدأ نظيفًا
static func clear_diag() -> void:
	_diag.clear()
	_pending_diag.clear()
	var f := FileAccess.open("user://diag.log", FileAccess.WRITE)
	if f != null:
		f.close()


## يعيد فحص الأصوات عند فتح الإعدادات (قد يُثبَّت صوت عربي جديد أثناء التشغيل)
static func reset_voices() -> void:
	_voices_ready = false
	_ar_voice = ""


## هل يوجد صوت عربي جاهز؟
static func speech_ready() -> bool:
	_ensure_voices()
	return _ar_voice != ""


## يختار صوت النطق من الأصوات المتاحة ("" = الافتراضي)
static func set_voice(id: String) -> void:
	voice_choice = id
	_voices_ready = false
	_ensure_voices()


## سحق وتمدد نابض عند اللمس (spring) — يلغي أي نبضة سابقة على نفس العنصر
static func spring(node: Control) -> void:
	if node == null or not is_instance_valid(node) or not node.is_inside_tree():
		return
	hum(8)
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
	node.modulate.a = 0.0
	# ننتظر استقرار الحجم حتى يكون محور التحجيم مركز العنصر لا زاويته
	var start := func() -> void:
		if not is_instance_valid(node):
			return
		node.pivot_offset = node.size * 0.5
		node.scale = Vector2(from_scale, from_scale)
		var tw := node.create_tween()
		tw.tween_property(node, "scale", Vector2.ONE, secs).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(node, "modulate:a", 1.0, secs * 0.6)
	start.call_deferred()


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


static var _sfx_pool: Array = []


static func sfx(parent: Node, sound: String, pitch: float = 1.0) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	if sfx_volume <= 0.0:
		return
	var stream: AudioStream = _streams.get(sound, null)
	if stream == null:
		stream = load("res://assets/audio/%s.wav" % sound)
		if stream == null:
			return
		_streams[sound] = stream
	# عدد صغير من القنوات يُعاد استخدامها بدل قناة جديدة لكل فرقعة
	for i in range(_sfx_pool.size() - 1, -1, -1):
		if not is_instance_valid(_sfx_pool[i]):
			_sfx_pool.remove_at(i)
	var p: AudioStreamPlayer = null
	for q in _sfx_pool:
		if is_instance_valid(q) and not (q as AudioStreamPlayer).playing:
			p = q
			break
	if p == null and _sfx_pool.size() < 8:
		p = AudioStreamPlayer.new()
		parent.get_tree().root.add_child(p)
		_sfx_pool.append(p)
	if p == null:
		return
	p.stream = stream
	p.pitch_scale = clampf(pitch, 0.5, 2.0)
	p.volume_db = linear_to_db(maxf(sfx_volume, 0.001)) if sfx_volume < 1.0 else 0.0
	p.play()
