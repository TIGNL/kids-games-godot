extends Control

## الواجهة الكاملة: خريطة أفقية (من اليمين إلى اليسار) للمستويات، شاشة المستوى، والاحتفال.
## القياسات بوحدات ≈ dp (الشاشة الأفقية 640×360).

const GAME_SEQUENCE := ["choose", "drag", "complete", "balloons", "bubbles", "memory", "count"]
const GAME_TITLES := {
	"choose": "اختر الصحيح",
	"drag": "وضعها في مكانها",
	"complete": "أين اختفى؟",
	"balloons": "البالونات",
	"bubbles": "فقاعات الصابون",
	"memory": "ذاكرة البطاقات",
	"count": "عدّ واختر العدد",
}
const MAP_OFFSETS := [0.0, 24.0, 36.0, 24.0, 0.0, -24.0, -36.0, -24.0]
const NODE_SIZE := 84.0
const NODE_STEP := 104.0
const MAP_SIDE := 36.0
const WORLD_GAP := 40.0
const EMPTY_WORLD_W := 190.0


class PathLine extends Control:
	var points: Array = []
	var line_color := Color("E6DCCF")

	func _draw() -> void:
		for i in range(points.size() - 1):
			draw_line(points[i], points[i + 1], line_color, 12.0, true)


## حلقة تقدّم حول المستوى الذي تلعبه: قوس يمتلئ بعدد الألعاب المنجزة
class Ring extends Control:
	var frac := 0.0
	var ring_color := Color.WHITE
	var back_color := Color("E6DCCF")

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 4.0
		if r <= 0.0:
			return
		draw_arc(c, r, 0.0, TAU, 48, back_color, 4.0, true)
		if frac > 0.0:
			draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * clampf(frac, 0.0, 1.0), 48, ring_color, 4.0, true)


## حلقة صغيرة تمتلئ أثناء الضغط المطوّل على زر الإعدادات
class HoldRing extends Control:
	var frac := 0.0
	var ring_color := Color("6FBF8B")

	func set_frac(v: float) -> void:
		frac = v
		queue_redraw()

	func _draw() -> void:
		if frac <= 0.0:
			return
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 3.0
		if r <= 0.0:
			return
		draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * clampf(frac, 0.0, 1.0), 40, ring_color, 3.0, true)


## تدرّج شفاف إلى لون الخلفية عند حافة القائمة
class FadeEdge extends Control:
	var bottom_color := Color("FBF6EF")

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w <= 0.0 or h <= 0.0:
			return
		# أفقية: معتمة عند اليسار (حيث يستمر المسار) وتتلاشى نحو اليمين
		var clear := Color(bottom_color.r, bottom_color.g, bottom_color.b, 0.0)
		draw_polygon(
			PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)]),
			PackedColorArray([bottom_color, clear, clear, bottom_color])
		)


## مساحة الشمس/القمر في أقصى يسار الشريط العلوي: قرص متحرك بلا إطار يُرسم،
## والنقر عليه ينبض وينطق اسمه — بنفس سلوكه القديم في الخريطة
class SkyBadge extends Control:
	const PULSE := 0.7

	var t := 0.0
	var _pulse := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		set_process(true)

	func _process(delta: float) -> void:
		t += delta
		_pulse = maxf(0.0, _pulse - delta)
		queue_redraw()

	func _night() -> bool:
		var h := int(Time.get_time_dict_from_system()["hour"])
		return h < 6 or h >= 18

	func _gui_input(ev: InputEvent) -> void:
		var down := false
		if ev is InputEventScreenTouch:
			down = (ev as InputEventScreenTouch).pressed
		elif ev is InputEventMouseButton:
			var mb := ev as InputEventMouseButton
			down = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
		if not down:
			return
		_pulse = PULSE
		Ui.say("القمر" if _night() else "الشمس")
		Ui.sfx(self, "sparkle", 1.15)

	func _draw() -> void:
		var c := size * 0.5
		if c.x <= 1.0:
			return
		var boost := _pulse / PULSE
		if _night():
			draw_circle(c, 12.0 + boost * 1.5, Color("F4EBD0"))
			draw_circle(c + Vector2(5, -3), 10.0 + boost * 1.5, Color("FBF6EF"))
			for i in 4:
				var a := t * 0.12 + i * TAU / 4.0
				var sp := c + Vector2(cos(a), sin(a)) * (16.0 + 2.0 * sin(t + i))
				draw_circle(sp, 1.2 + 0.8 * absf(sin(t * 2.0 + i)), Color("F2E3A0"))
		else:
			var rot := t * 0.25 + boost * 1.4
			for i in 8:
				var a := rot + i * TAU / 8.0
				var p1 := c + Vector2(cos(a), sin(a)) * (14.0 + boost * 1.5)
				var p2 := c + Vector2(cos(a), sin(a)) * (18.0 + boost * 3.5)
				draw_line(p1, p2, Color("F7C948"), 2.5, true)
			draw_circle(c, 11.0 + boost * 1.5, Color("FFD86B"))
			draw_circle(c + Vector2(-4, -4), 4.0, Color("FFE9A8"))


var _progress := ConfigFile.new()
var _screen: Control = null

var _world := 1
var _level := 0
var _element: Dictionary = {}
var _mistakes := 0
var _game_index := 0
var _game_area: Control = null
var _title_label: Label = null
var _segments: HBoxContainer = null
var _fx: Control = null
var _pause_layer: Control = null
var _celebration: Control = null
var _in_level := false
var _sequence: Array = []
var _map_scroll := -1
var _session_start := 0
var _unlock_count := -1
var _folded := true
var _world_offsets: Array = []
var _open_sections: Dictionary = {}
var _pin_layer: Control = null
var _in_settings := false
var _preview_layer: Control = null
var _settings_scroll := 0
var _restoring_scroll := false
var _idle_timer: Timer = null
var _map_root: Control = null
var _map_scroll_control: ScrollContainer = null
var _map_control: Control = null
var _map_fold: Button = null
var _map_ring = null
var _map_resume: Button = null
var _map_nodes: Array = []
var _map_layout := Callable()
var _fade_edge: Control = null
var _current_node_x := -1.0
var _last_target := ""
var _map_scroll_token := 0
var _map_armed := false
var _load_failed := false
var _echo_mode := false
var _resume_fade_token := 0
var _toast_node: Control = null
var _pending_import: Dictionary = {}
var _session_stamp := ""
var _session_secs := 0
var _session_games := 0
var _build_token := 0
var _idle_count := 0
var _levels_info: Label = null
var _levels_steps: Array = []
var _settings_scroll_control: ScrollContainer = null
var _settings_note := ""
# الشريط العلوي للخريطة: مربع العالم وشريط تقدّمه ومربع الشمس/القمر
var _map_world := 1
var _world_btn: Button = null
var _world_btn_label: Label = null
var _wbar: Control = null
var _wfill: Panel = null
var _wcount: Label = null
var _sky: Control = null
# رأس شاشة اللعبة: زرّا الإيقاف وإعادة اللعبة
var _level_back: Button = null
var _level_replay: Button = null


func _ready() -> void:
	Engine.max_fps = 60
	_load_progress()
	_migrate_pin()
	_apply_settings()
	_session_stamp = Time.get_datetime_string_from_system(false, true)
	_session_start = Time.get_ticks_msec()
	_show_map()


## يحمّل التقدّم، وإن تلف الملف الأساسي يعود إلى النسخة الاحتياطية
func _load_progress() -> void:
	var has_main := FileAccess.file_exists("user://progress.cfg")
	var has_bak := FileAccess.file_exists("user://progress.cfg.bak")
	if not has_main and not has_bak:
		return
	var err := _progress.load("user://progress.cfg")
	if err == OK:
		return
	if has_bak:
		_progress = ConfigFile.new()
		var bak_err := _progress.load("user://progress.cfg.bak")
		# يثبّت المستعاد فورًا حتى لا يستبدله أول حفظ بالملف التالف
		if bak_err == OK:
			_progress.save("user://progress.cfg")
			return
	_load_failed = true


## يحفظ مع نسخة أمان من آخر ملف سليم
func _save_progress() -> void:
	var path := "user://progress.cfg"
	if FileAccess.file_exists(path):
		var src := FileAccess.open(path, FileAccess.READ)
		var dst := FileAccess.open(path + ".bak", FileAccess.WRITE)
		if src != null and dst != null:
			dst.store_buffer(src.get_buffer(src.get_length()))
		if src != null:
			src.close()
		if dst != null:
			dst.close()
	var err := _progress.save(path)
	if err != OK:
		push_error("save failed: %d" % err)
		if is_inside_tree():
			_toast("تعذّر حفظ التقدّم")


## يطبق الإعدادات المحفوظة على الجلسة (بعد التحميل أو الاستيراد)
func _apply_settings() -> void:
	Ui.speech_volume = int(_progress.get_value("settings", "speech", 90))
	Ui.sfx_volume = clampf(float(_progress.get_value("settings", "sfx", 100)) / 100.0, 0.0, 1.0)
	Ui.speech_rate = clampf(float(_progress.get_value("settings", "rate", 100)) / 100.0, 0.5, 2.0)
	Ui.child_name = str(_progress.get_value("child", "name", ""))
	Ui.voice_choice = str(_progress.get_value("settings", "voice", ""))
	Ui.repeat_speech = bool(_progress.get_value("settings", "repeat", false))
	_echo_mode = bool(_progress.get_value("settings", "echo", false))
	_unlock_count = int(_progress.get_value("debug", "unlock_count", -1))
	_folded = bool(_progress.get_value("ui", "folded", true))
	_last_target = str(_progress.get_value("ui", "target", ""))
	_map_scroll = int(_progress.get_value("ui", "map_scroll_x", -1))
	_open_sections.clear()
	for s in str(_progress.get_value("ui", "sections", "")).split(",", false):
		if s != "":
			_open_sections[s] = true


## يضيف وقت هذه الجلسة إلى الإحصاءات حتى يراها الوالدان في الملخص
func _bank_time() -> void:
	Ui.flush_diag()
	var now := Time.get_ticks_msec()
	var secs := int((now - _session_start) / 1000)
	_session_start = now
	if secs <= 0:
		return
	_session_secs += secs
	var total := int(_progress.get_value("stats", "seconds", 0)) + secs
	_progress.set_value("stats", "seconds", total)
	_progress.set_value("sessions", _session_stamp, "%d|%d" % [int(_session_secs / 60), _session_games])
	# إجمالي اليوم مستقل حتى لا تتأثر به حذف الجلسات القديمة
	var keys := _progress.get_section_keys("sessions")
	if keys.size() > 12:
		keys.sort()
		for i in range(keys.size() - 12):
			_progress.erase_section_key("sessions", keys[i])
	_save_progress()


## أي لمسة جديدة تقطع النطق السابق، وزر الرجوع يفتح الإيقاف بدل الخروج المفاجئ
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		if _idle_timer != null and is_instance_valid(_idle_timer):
			_idle_timer.start()
		Ui.stop_speech()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		if _idle_timer != null and is_instance_valid(_idle_timer):
			_idle_timer.start()
		Ui.stop_speech()
	elif event is InputEventScreenDrag:
		if _idle_timer != null and is_instance_valid(_idle_timer):
			_idle_timer.start()
	elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc := (event as InputEventKey).keycode
		# لوحة المفاتيح الفيزيائية للوحة الرمز
		if _pin_layer != null and is_instance_valid(_pin_layer):
			if kc >= KEY_0 and kc <= KEY_9:
				var press: Callable = _pin_layer.get_meta("press", Callable())
				if press.is_valid():
					press.call(str(kc - KEY_0))
				return
			elif kc == KEY_BACKSPACE:
				var del_fn: Callable = _pin_layer.get_meta("del", Callable())
				if del_fn.is_valid():
					del_fn.call()
				return
		if kc == KEY_ESCAPE:
			_on_back()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_on_back()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		_progress.set_value("child", "name", Ui.child_name)
		_bank_time()
		Ui.stop_speech()
		Ui.flush_diag()


func _on_back() -> void:
	if _pin_layer != null and is_instance_valid(_pin_layer):
		_finish_pin()
		return
	if _preview_layer != null and is_instance_valid(_preview_layer):
		_close_preview()
		return
	if _celebration != null and is_instance_valid(_celebration):
		_celebration.queue_free()
		_celebration = null
		_show_map()
		return
	if _pause_layer != null and is_instance_valid(_pause_layer):
		_close_pause()
		return
	if _in_settings:
		_show_map()
		return
	if _in_level:
		_show_pause()
		return
	# الخروج من التطبيق يحتاج ضغطة ثانية
	if _map_armed:
		get_tree().quit()
		return
	_map_armed = true
	_toast("اضغطي مرة أخرى للخروج")
	get_tree().create_timer(2.0).timeout.connect(func() -> void: _map_armed = false)


# ============ التقدّم ============

func _stars_for(world_id: int, level_no: int) -> int:
	return int(_progress.get_value("stars", "w%d_l%d" % [world_id, level_no], 0))


func _save_stars(world_id: int, level_no: int, stars: int) -> void:
	var key := "w%d_l%d" % [world_id, level_no]
	if stars > int(_progress.get_value("stars", key, 0)):
		_progress.set_value("stars", key, stars)
		_save_progress()


## يحفظ موضع اللعبة داخل المستوى حتى تُكمل من حيث توقفت
func _save_resume(index: int) -> void:
	_progress.set_value("resume", "w%d_l%d" % [_world, _level + 1], index)
	_progress.set_value("resume", "last", "w%d_l%d" % [_world, _level + 1])
	_save_progress()


func _resume_index(world_id: int, level_no: int) -> int:
	return int(_progress.get_value("resume", "w%d_l%d" % [world_id, level_no], 0))


func _global_index(world_id: int, level: int) -> int:
	var g := 0
	for w in range(1, world_id):
		g += Content.elements_for(w).size()
	return g + level


func _total_levels() -> int:
	var n := 0
	for w in range(1, Content.WORLDS.size() + 1):
		n += Content.elements_for(w).size()
	return n


## الموضع الذي سيكمل منه الطفل: آخر موضع محفوظ إن لم يكتمل، وإلا أول مستوى ناقص
func _current_target() -> Vector2i:
	var last := str(_progress.get_value("resume", "last", ""))
	if last != "":
		var parts := last.split("_")
		if parts.size() == 2:
			var w := int(parts[0].substr(1))
			var l := int(parts[1].substr(1)) - 1
			if w >= 1 and w <= Content.WORLDS.size():
				var els := Content.elements_for(w)
				if l >= 0 and l < els.size() and _stars_for(w, l + 1) == 0:
					if _unlock_count < 0 or _global_index(w, l) < _unlock_count:
						return Vector2i(w, l)
	var g := 0
	for w in range(1, Content.WORLDS.size() + 1):
		for i in Content.elements_for(w).size():
			if _stars_for(w, i + 1) == 0:
				if _unlock_count >= 0 and g >= _unlock_count:
					return Vector2i(-1, -1)
				return Vector2i(w, i)
			g += 1
	return Vector2i(-1, -1)


## طي/فتح المستويات المنجزة (الفتح يحتاج رمز الوالدين)
func _set_folded(v: bool) -> void:
	_folded = v
	_progress.set_value("ui", "folded", v)
	_save_progress()
	_show_map()


# ============ تخصيص الألعاب ============

func _game_order() -> Array:
	var out: Array = []
	for id in str(_progress.get_value("games", "order", "")).split(",", false):
		if id != "" and id in GAME_SEQUENCE and not out.has(id):
			out.append(id)
	for id in GAME_SEQUENCE:
		if not out.has(id):
			out.append(id)
	return out


func _disabled_games() -> Array:
	var out: Array = []
	for id in str(_progress.get_value("games", "off", "")).split(",", false):
		if id != "":
			out.append(id)
	return out


func _game_enabled(id: String) -> bool:
	return not _disabled_games().has(id)


func _game_sequence() -> Array:
	var out: Array = []
	for id in _game_order():
		if _game_enabled(id):
			out.append(id)
	if out.is_empty():
		out = GAME_SEQUENCE.duplicate()
	return out


# ============ الشاشات ============

func _set_screen(node: Control) -> void:
	if node == _screen:
		return
	# لا يستمر نطق الشاشة السابقة فوق الجديدة
	Ui.stop_speech()
	if _screen != null:
		remove_child(_screen)
		# شاشة الخريطة تبقى في الذاكرة وتُعاد للاستخدام
		if _screen != _map_root:
			_screen.queue_free()
	_screen = node
	node.layout_direction = Control.LAYOUT_DIRECTION_RTL
	node.modulate.a = 0.0
	add_child(node)
	Ui.spring_buttons(node)
	# انتقال هادئ بين الشاشات بدل القفز الفوري
	var tw := node.create_tween()
	tw.tween_property(node, "modulate:a", 1.0, 0.25)


func _show_map() -> void:
	_pending_import = {}
	_bank_time()
	Ui.trace("map")
	if _in_settings:
		# يحفظ الاسم حتى لو خرج الوالد من الإعدادات بلا مغادرة الحقل
		_progress.set_value("child", "name", Ui.child_name)
		_save_progress()
	_in_level = false
	_in_settings = false
	_close_pause()
	if _celebration != null and is_instance_valid(_celebration):
		_celebration.queue_free()
	_celebration = null
	if _map_root == null or not is_instance_valid(_map_root):
		_build_map()
	else:
		_refresh_map()
		# الخريطة خارج الشاشة الآن: نعيد التوزيع يدويًا لتصحيح موضع المستوى الجديد
		if _map_layout.is_valid():
			_map_layout.call()
		# عودة من مستوى: الخريطة تتبع المستوى الجديد إن تغيّر
		var now := _current_target()
		var nk := "%d_%d" % [now.x, now.y]
		if nk != _last_target:
			_last_target = nk
			_map_scroll_token += 1
			_settle_initial_scroll.call_deferred(_current_node_x, true, _map_scroll_token)
	_set_screen(_map_root)


## يبني الخريطة مرة واحدة فقط، ثم تُحدَّث في مكانها وتُعاد للاستخدام
func _build_map() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(_background())

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	root.add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	margin.add_child(col)

	# الشريط العلوي: من اليمين مربعا الإعدادات وعنوان العالم، ثم شريط تقدّم
	# العالم فوق زر الطي في الوسط، ثم مساحة الشمس/القمر في أقصى اليسار
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 8)
	col.add_child(title_row)

	# زر الإعدادات (للوالدين): ضغطة مطوّلة ثم رمز
	var gear := Ui.button("", Color.WHITE, Ui.INK_SOFT, 20)
	gear.custom_minimum_size = Vector2(40, 40)
	gear.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gear.add_theme_stylebox_override("normal", Ui.flat(Color.WHITE, 20))
	gear.add_theme_stylebox_override("hover", Ui.flat(Color("F5EFE6"), 20))
	gear.add_theme_stylebox_override("pressed", Ui.flat(Color("EFE8DE"), 20))
	title_row.add_child(gear)
	var gear_center := CenterContainer.new()
	gear_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	gear_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gear.add_child(gear_center)
	gear_center.add_child(DrawnIcon.new("settings", Ui.INK_SOFT, 18.0))
	var hold := Timer.new()
	hold.one_shot = true
	hold.wait_time = 0.9
	gear.add_child(hold)
	hold.timeout.connect(func() -> void: _ask_pin(_show_settings))
	# حلقة تمتلئ أثناء الضغط المطوّل حتى يُعرف أن الزر يستجيب
	var hold_ring := HoldRing.new()
	hold_ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	hold_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gear.add_child(hold_ring)
	var hold_tw: Array = [null]
	gear.button_down.connect(func() -> void:
		hold.start()
		var tw := hold_ring.create_tween()
		hold_tw[0] = tw
		tw.tween_method(hold_ring.set_frac, 0.0, 1.0, hold.wait_time)
	)
	gear.button_up.connect(func() -> void:
		hold.stop()
		if hold_tw[0] != null:
			(hold_tw[0] as Tween).kill()
			hold_tw[0] = null
		hold_ring.set_frac(0.0)
	)

	# مربع عنوان العالم الحالي: خلفية بلون العالم ونص أبيض، بالنقر يلفّ العوالم
	var world_btn := Ui.button("", Color.WHITE, Color.WHITE, 13)
	world_btn.custom_minimum_size = Vector2(40, 40)
	world_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_row.add_child(world_btn)
	_world_btn = world_btn
	var wb_center := CenterContainer.new()
	wb_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	wb_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world_btn.add_child(wb_center)
	var wb_label := Ui.label(str(Content.WORLDS[0]["title"]), 13, Color.WHITE)
	wb_center.add_child(wb_label)
	_world_btn_label = wb_label
	world_btn.pressed.connect(_cycle_world)

	# الوسط: عمود فيه العدّاد في الأعلى، ثم شريط التقدّم بلا إطار، ثم زر الطي
	var mid := VBoxContainer.new()
	mid.add_theme_constant_override("separation", 3)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_row.add_child(mid)

	var wcount := Ui.label("", 13, Ui.INK_SOFT)
	wcount.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mid.add_child(wcount)
	_wcount = wcount

	var wbar := Control.new()
	wbar.custom_minimum_size = Vector2(0, 7)
	wbar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wbar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(wbar)
	_wbar = wbar
	var wbg := Panel.new()
	wbg.set_anchors_preset(Control.PRESET_FULL_RECT)
	wbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wbg.add_theme_stylebox_override("panel", Ui.flat(Color("EFE8DE"), 4))
	wbar.add_child(wbg)
	var wfill := Panel.new()
	wfill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wfill.add_theme_stylebox_override("panel", Ui.flat(Content.world_color(Content.WORLDS[0]), 4))
	wbar.add_child(wfill)
	_wfill = wfill
	wbar.resized.connect(func() -> void:
		if _wfill != null and is_instance_valid(_wfill):
			_wfill.size = Vector2(wbar.size.x * _world_ratio(_map_world), wbar.size.y)
	)

	# زر الطي: إخفاء/إظهار المنجز (بلا مصغّرات العوالم بعد انتقالها للشريط)
	var fold := Ui.button("إظهار المنجز" if _folded else "إخفاء المنجز", Color.WHITE, Ui.INK_SOFT, 13)
	fold.custom_minimum_size = Vector2(0, 30)
	fold.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for key in ["normal", "hover", "pressed"]:
		var fsb := Ui.flat(Color.WHITE if key == "normal" else (Color("FFFBF4") if key == "hover" else Color("F5EEE4")), 14, 2, Ui.LINE)
		fsb.content_margin_left = 10
		fsb.content_margin_right = 10
		fsb.content_margin_top = 4
		fsb.content_margin_bottom = 4
		fold.add_theme_stylebox_override(key, fsb)
	mid.add_child(fold)
	fold.pressed.connect(func() -> void:
		if _folded:
			_ask_pin(func() -> void: _set_folded(false))
		else:
			_set_folded(true)
	)

	# أقصى اليسار: مساحة مربعة للشمس/القمر بلا إطار يُرسم فيه القرص
	var sky := SkyBadge.new()
	sky.custom_minimum_size = Vector2(40, 40)
	sky.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_row.add_child(sky)
	_sky = sky

	# خريطة أفقية تُقرأ من اليمين إلى اليسار
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.layout_direction = Control.LAYOUT_DIRECTION_LTR
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.get_h_scroll_bar().value_changed.connect(func(v: float) -> void:
		_map_scroll = int(v)
		_update_world_marks(v)
		_update_fade_edge()
		# لا تغطي زر «أكمل» مستوى أثناء التمرير
		if _map_resume != null and is_instance_valid(_map_resume) and _map_resume.modulate.a > 0.4:
			_map_resume.modulate.a = 0.25
			_fade_resume_later()
	)
	col.add_child(scroll)

	# حافة متلاشية يسار الخريطة تدل على وجود مزيد (المسار يمتد يسارًا)
	var fade := FadeEdge.new()
	fade.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	fade.offset_right = 28
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade)
	_fade_edge = fade

	# كل العوالم في تمرير أفقي واحد
	var map := Control.new()
	map.custom_minimum_size = Vector2(640, 0)
	map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.add_child(map)

	# ديكور حيّ خلف العناصر
	var scenery := Scenery.new()
	scenery.set_anchors_preset(Control.PRESET_FULL_RECT)
	scenery.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map.add_child(scenery)

	var path := PathLine.new()
	path.set_anchors_preset(Control.PRESET_FULL_RECT)
	path.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map.add_child(path)

	var target := _current_target()
	var ring := Ring.new()
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.visible = target.x >= 1
	map.add_child(ring)

	var nodes: Array = []
	var g := 0
	var prev_done := true
	for w in range(1, Content.WORLDS.size() + 1):
		var wc := Content.world_color(Content.world_of(w))
		var els := Content.elements_for(w)
		for i in els.size():
			var el: Dictionary = els[i]
			var done := _stars_for(w, i + 1) > 0
			var unlocked := g == 0 or prev_done
			if _unlock_count >= 0:
				unlocked = g < _unlock_count
			var playable := unlocked and not done
			var visible := not (_folded and done)
			var item := _make_map_node(el, unlocked, wc, done, map)
			var b: Button = item["button"]
			b.visible = visible
			var row: HBoxContainer = null
			if done:
				row = HBoxContainer.new()
				row.alignment = BoxContainer.ALIGNMENT_CENTER
				row.add_theme_constant_override("separation", 2)
				row.mouse_filter = Control.MOUSE_FILTER_IGNORE
				row.visible = visible
				row.add_child(DrawnIcon.new("star", Ui.SUN, 16.0))
				map.add_child(row)
			nodes.append({
				"button": b, "center": item["center"], "stars": row,
				"world": w, "level": i, "done": done, "unlocked": playable,
				"visible": visible, "current": target.x == w and target.y == i,
			})
			prev_done = done
			g += 1

	var resume := Ui.button("أكمل", Content.world_color(Content.world_of(1)), Color.WHITE, 20)
	# أسفل اليسار حتى لا يغطي العقدة الحالية أو نجومها في المنتصف
	resume.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	resume.offset_left = 16
	resume.offset_right = 226
	resume.offset_top = -54
	resume.offset_bottom = -10
	resume.visible = target.x >= 1
	root.add_child(resume)
	resume.pressed.connect(func() -> void:
		var t := _current_target()
		if t.x < 1:
			return
		var sp := _map_scroll_control
		if _current_node_x < 0.0 or sp == null or not is_instance_valid(sp) or not sp.is_inside_tree():
			_start_level(t.x, t.y)
			return
		# انتقال سلس: يتسارع إن كانت الخانة بعيدة ويتباطأ عند الاقتراب
		var want := _center_scroll_x(_current_node_x)
		var dist := absf(float(want) - float(sp.scroll_horizontal))
		resume.disabled = true
		var tw := sp.create_tween()
		tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(sp, "scroll_horizontal", want, clampf(0.3 + dist / 1600.0, 0.35, 1.2))
		tw.tween_callback(func() -> void: _start_level(t.x, t.y))
	)

	var tkey := "%d_%d" % [target.x, target.y]
	var follow := tkey != _last_target
	_last_target = tkey
	_world_offsets.resize(Content.WORLDS.size())
	var placed := [false]
	var layout := func() -> void:
		var w := map.size.x
		var h := map.size.y
		if w <= 0.0 or h <= 0.0:
			return
		# مسار المستويات موسّط عموديًا في كامل ارتفاع الخريطة
		var base_cy := h * 0.5
		var cursor := w - MAP_SIDE
		var pts: Array = []
		var vi := 0
		_current_node_x = -1.0
		for wd in range(1, Content.WORLDS.size() + 1):
			var seg_right := cursor
			var placed_n := 0
			for item in nodes:
				if int(item["world"]) != wd or not bool(item["visible"]):
					continue
				var off: float = MAP_OFFSETS[vi % MAP_OFFSETS.size()]
				vi += 1
				var cx := cursor - NODE_SIZE * 0.5
				var py := base_cy + off - NODE_SIZE * 0.5
				var px := cx - NODE_SIZE * 0.5
				var b: Button = item["button"]
				b.position = Vector2(px, py)
				b.size = Vector2(NODE_SIZE, NODE_SIZE)
				var row = item["stars"]
				if row != null:
					row.position = Vector2(px, py + NODE_SIZE + 2.0)
					row.size = Vector2(NODE_SIZE, 18.0)
				pts.append(Vector2(cx, py + NODE_SIZE * 0.5))
				if bool(item["current"]):
					_current_node_x = cx
					ring.position = Vector2(px - 8.0, py - 8.0)
					ring.size = Vector2(NODE_SIZE + 16.0, NODE_SIZE + 16.0)
					_pulse_loop(ring)
					ring.queue_redraw()
				cursor -= NODE_STEP
				placed_n += 1
			if placed_n == 0:
				cursor = seg_right - EMPTY_WORLD_W
			# مركز قطاع العالم (مكانه في الخريطة) لتمرير الشريط إليه
			_world_offsets[wd - 1] = (cursor + seg_right) * 0.5
			cursor -= WORLD_GAP
		path.points = pts
		path.queue_redraw()
		if not placed[0]:
			placed[0] = true
			# نؤجل ضبط موضع البداية حتى يستقر حجم العرض (وإلا حسب على عرض صغير)
			_map_scroll_token += 1
			_settle_initial_scroll.call_deferred(_current_node_x, follow, _map_scroll_token)
		_update_fade_edge()
	map.resized.connect(layout)
	scroll.resized.connect(layout)
	layout.call_deferred()

	# النقر يبدأ المستوى، والسحب يمرّر الخريطة حتى لو بدأ فوق عنصر
	var press_node := [-1]
	var moved := [0.0]
	var node_at := func(pos: Vector2) -> int:
		for idx in nodes.size():
			var item: Dictionary = nodes[idx]
			if not bool(item["visible"]):
				continue
			var nb: Button = item["button"]
			if Rect2(nb.position, nb.size).has_point(pos):
				return idx
		return -1
	map.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventScreenTouch:
			var t := ev as InputEventScreenTouch
			if t.pressed:
				press_node[0] = node_at.call(t.position)
				moved[0] = 0.0
				if press_node[0] >= 0:
					var nb: Button = nodes[press_node[0]]["button"]
					Ui.spring(nb)
				else:
					scenery.react(scenery.hit_test(t.position))
			else:
				var released_on: int = node_at.call(t.position)
				if moved[0] < 28.0 and press_node[0] >= 0 and released_on == press_node[0]:
					var item: Dictionary = nodes[press_node[0]]
					if bool(item["unlocked"]):
						_start_level(int(item["world"]), int(item["level"]))
					elif _stars_for(int(item["world"]), int(item["level"]) + 1) > 0:
						Ui.sfx(self, "pop")
					else:
						Ui.sfx(self, "pop", 0.8)
						Ui.say("أكملي المستوى السابق أولًا")
				press_node[0] = -1
		elif ev is InputEventScreenDrag:
			moved[0] += (ev as InputEventScreenDrag).relative.length()
	)

	_map_root = root
	_map_scroll_control = scroll
	_map_control = map
	_map_fold = fold
	_map_ring = ring
	_map_resume = resume
	_map_nodes = nodes
	_map_layout = layout
	# الشريط العلوي يبدأ من عالم المستوى الحالي
	_map_world = target.x
	_refresh_map()


## نسبة إنجاز عالم (لشريط التقدّم)
func _world_ratio(w: int) -> float:
	var els := Content.elements_for(w)
	var dn := 0
	for k in els.size():
		if _stars_for(w, k + 1) > 0:
			dn += 1
	return float(dn) / maxf(1.0, float(els.size()))


## يضبط موضع الخريطة الأفقية عند أول فتح بعد أن يستقر حجم العرض
func _settle_initial_scroll(node_x: float, follow: bool, token: int) -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	await get_tree().process_frame
	if token != _map_scroll_token or _map_scroll_control == null or not is_instance_valid(_map_scroll_control) or _map_control == null or not is_instance_valid(_map_control):
		return
	var max_s := maxf(0.0, _map_control.size.x - _map_scroll_control.size.x)
	var nx := _current_node_x if _current_node_x >= 0.0 else node_x
	var want := float(_map_scroll)
	if follow and nx >= 0.0:
		want = float(_scroll_for_center(nx))
	elif want < 0.0:
		want = float(_scroll_for_center(nx)) if nx >= 0.0 else max_s
	want = clampf(want, 0.0, max_s)
	_map_scroll_control.scroll_horizontal = int(want)
	_map_scroll = int(want)
	_update_world_marks(want)
	_update_fade_edge()


## تظهر الحافة المتلاشية يسارًا فقط إذا بقي مسار أبعد يسارًا
func _update_fade_edge() -> void:
	if _fade_edge == null or not is_instance_valid(_fade_edge) or _map_control == null or not is_instance_valid(_map_control) or _map_scroll_control == null or not is_instance_valid(_map_scroll_control):
		return
	_fade_edge.visible = _map_scroll_control.scroll_horizontal > 4 and _map_control.size.x > _map_scroll_control.size.x + 4.0


## الحافة المتلاشية ملتصقة بالجانب الأيسر (لا أعلى الشاشة)
func _map_fade_edge_at_left() -> bool:
	if _fade_edge == null or not is_instance_valid(_fade_edge):
		return false
	return _fade_edge.anchor_left == 0.0 and _fade_edge.anchor_right == 0.0 and _fade_edge.anchor_top == 0.0 and _fade_edge.anchor_bottom == 1.0 and _fade_edge.offset_right > 0.0 and _fade_edge.visible


## قيمة تمرير أفقي تجعل نقطة في منتصف النافذة إن أمكن
func _scroll_for_center(center_x: float) -> int:
	if _map_scroll_control == null or not is_instance_valid(_map_scroll_control) or _map_control == null or not is_instance_valid(_map_control):
		return 0
	var view_w := _map_scroll_control.size.x
	var max_s := maxf(0.0, _map_control.size.x - view_w)
	return int(clampf(center_x - view_w * 0.5, 0.0, max_s))


## موضع تمرير يجعل خانة المستوى في منتصف الشاشة إن أمكن
func _center_scroll_x(node_x: float) -> int:
	return _scroll_for_center(node_x)


## عرض الخريطة الكلي حسب المستويات الظاهرة (العوالم تتتابع من اليمين إلى اليسار)
func _map_content_width() -> float:
	var total := MAP_SIDE * 2.0
	for wd in range(1, Content.WORLDS.size() + 1):
		var n := 0
		for item in _map_nodes:
			if int(item["world"]) == wd and bool(item["visible"]):
				n += 1
		var seg := float(n) * NODE_STEP if n > 0 else EMPTY_WORLD_W
		total += seg + WORLD_GAP
	return total


## يعيد زر «أكمل» لشفافيته بعد أن يخفته التمرير
func _fade_resume_later() -> void:
	_resume_fade_token += 1
	var token := _resume_fade_token
	get_tree().create_timer(0.7).timeout.connect(func() -> void:
		if token == _resume_fade_token and _map_resume != null and is_instance_valid(_map_resume):
			_map_resume.modulate.a = 1.0
	)


## يحدّث الشريط العلوي: عنوان العالم ولونه وشريط تقدّمه وعدّاده حسب الظاهر في الخريطة.
## يبقى العالم الحالي ما دامت عقدة منه ظاهرة، ثم ينتقل لجواره عند اختفاء آخر عقدة منه.
func _update_world_marks(v: float) -> void:
	if _world_offsets.is_empty():
		return
	if v < 0.0:
		# لم يستقر التمرير الأول بعد: يكتفي بتحديث الشريط
		_update_world_bar()
		return
	var view_w := 400.0
	if _map_scroll_control != null and is_instance_valid(_map_scroll_control):
		view_w = _map_scroll_control.size.x
	var vl := v
	var vr := v + view_w
	var cur_visible := false
	var any_visible := false
	for item in _map_nodes:
		if not bool(item["visible"]):
			continue
		var nb: Button = item["button"]
		if nb.size.x <= 0.0:
			continue
		if nb.position.x + nb.size.x <= vl or nb.position.x >= vr:
			continue
		any_visible = true
		if int(item["world"]) == _map_world:
			cur_visible = true
	if not cur_visible and any_visible:
		var mid := v + view_w * 0.5
		var best := INF
		var nearest := _map_world
		for i in _world_offsets.size():
			var w2 := i + 1
			if w2 == _map_world:
				continue
			var offv = _world_offsets[i]
			if offv == null:
				continue
			var has := false
			for item in _map_nodes:
				if int(item["world"]) != w2 or not bool(item["visible"]):
					continue
				var nb2: Button = item["button"]
				if nb2.size.x > 0.0 and nb2.position.x + nb2.size.x > vl and nb2.position.x < vr:
					has = true
					break
			if not has:
				continue
			var d := absf(mid - float(offv))
			if d < best:
				best = d
				nearest = w2
		_map_world = nearest
	_update_world_bar()


## يملأ شريط التقدّم وعدّاده ولون مربع العنوان حسب العالم الحالي
func _update_world_bar() -> void:
	if _world_btn == null or not is_instance_valid(_world_btn):
		return
	var world := Content.world_of(_map_world)
	var wc := Content.world_color(world)
	var title := str(world["title"])
	for key in ["normal", "hover", "pressed", "disabled"]:
		var base := wc
		if key == "hover":
			base = wc.lightened(0.05)
		elif key == "pressed":
			base = wc.darkened(0.1)
		elif key == "disabled":
			base = wc.darkened(0.2)
		var sb := Ui.flat(base, 20)
		# هوامش صغيرة حتى لا يتوسّع المربع فوق 40 بكسل مع النص
		sb.content_margin_left = 2
		sb.content_margin_right = 2
		sb.content_margin_top = 2
		sb.content_margin_bottom = 2
		_world_btn.add_theme_stylebox_override(key, sb)
	_world_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		_world_btn.add_theme_color_override(key, Color.WHITE)
	if _world_btn_label != null and is_instance_valid(_world_btn_label):
		_world_btn_label.text = title
		_fit_world_font(title)
	if _wcount != null and is_instance_valid(_wcount):
		var els := Content.elements_for(_map_world)
		var dn := 0
		for k in els.size():
			if _stars_for(_map_world, k + 1) > 0:
				dn += 1
		_wcount.text = "%d/%d" % [dn, els.size()]
	if _wfill != null and is_instance_valid(_wfill) and _wbar != null and is_instance_valid(_wbar):
		_wfill.size = Vector2(_wbar.size.x * _world_ratio(_map_world), _wbar.size.y)


## يصغّر خط مربع العنوان حتى يدخل اسم العالم داخل المربع
func _fit_world_font(text: String) -> void:
	if _world_btn_label == null or not is_instance_valid(_world_btn_label):
		return
	var f := Ui.font()
	var fs := 14
	while fs > 7 and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > 34.0:
		fs -= 1
	_world_btn_label.add_theme_font_size_override("font_size", fs)


## نقر مربع العنوان: يلفّ إلى العالم التالي ثم يمرّر الخريطة إليه
func _cycle_world() -> void:
	var n := Content.WORLDS.size()
	var next := (_map_world % n) + 1
	Ui.say(str(Content.world_of(next)["title"]))
	if _map_scroll_control == null or not is_instance_valid(_map_scroll_control):
		return
	if next - 1 >= _world_offsets.size():
		return
	var offv = _world_offsets[next - 1]
	if offv == null:
		return
	var tw := _map_scroll_control.create_tween()
	tw.set_trans(Tween.TRANS_CUBIC)
	tw.set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_map_scroll_control, "scroll_horizontal", _scroll_for_center(float(offv)), 0.4)


## يحفظ موضع الخريطة مع التقدّم حتى يعود إليه في التشغيل التالي
func _remember_map_scroll() -> void:
	_progress.set_value("ui", "map_scroll_x", _map_scroll)
	_progress.set_value("ui", "target", _last_target)
	_save_progress()


func _make_map_node(el: Dictionary, unlocked: bool, wc: Color, done: bool, parent: Control) -> Dictionary:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(NODE_SIZE, NODE_SIZE)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_map_node(b, unlocked, wc, done)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(center)
	_fill_map_node_center(center, el, unlocked, done)
	parent.add_child(b)
	return {"button": b, "center": center}


func _style_map_node(b: Button, unlocked: bool, wc: Color, done: bool) -> void:
	var r := int(NODE_SIZE * 0.5)
	if done:
		for key in ["normal", "hover", "pressed", "disabled"]:
			b.add_theme_stylebox_override(key, Ui.flat(Color("F6FBF6"), r, 3, Ui.MINT))
		b.disabled = true
	elif unlocked:
		b.add_theme_stylebox_override("normal", Ui.flat(Color.WHITE, r, 4, wc))
		b.add_theme_stylebox_override("hover", Ui.flat(Color("FFFBF4"), r, 4, wc))
		b.add_theme_stylebox_override("pressed", Ui.flat(Color("F5EEE4"), r, 4, wc))
		b.disabled = false
	else:
		var dim := Ui.flat(Color("F0EAE1"), r, 2, Color("DDD5CA"))
		for key in ["normal", "hover", "pressed", "disabled"]:
			b.add_theme_stylebox_override(key, dim)
		b.disabled = true


func _fill_map_node_center(center: CenterContainer, el: Dictionary, unlocked: bool, done: bool) -> void:
	for c in center.get_children():
		center.remove_child(c)
		c.queue_free()
	if unlocked:
		var ev := Ui.element_view(el, NODE_SIZE * 0.62)
		if done:
			ev.modulate = Color(1, 1, 1, 0.35)
		center.add_child(ev)
		if done:
			# ✓ خضراء في وسط الخانة فوق العنصر
			center.add_child(Ui.circle(Ui.MINT, 30))
			center.add_child(DrawnIcon.new("check", Color.WHITE, 30.0))
	else:
		center.add_child(DrawnIcon.new("lock", Color("B3ABA0"), NODE_SIZE * 0.38))


## يحدّث كل عناصر الخريطة في مكانها بعد تغيّر التقدّم أو الطي
func _refresh_map() -> void:
	if _map_root == null or not is_instance_valid(_map_root):
		return
	var target := _current_target()
	var g := 0
	var prev_done := true
	for item in _map_nodes:
		var w: int = item["world"]
		var i: int = item["level"]
		var el: Dictionary = Content.elements_for(w)[i]
		var wc := Content.world_color(Content.world_of(w))
		var done := _stars_for(w, i + 1) > 0
		var unlocked := g == 0 or prev_done
		if _unlock_count >= 0:
			unlocked = g < _unlock_count
		var playable := unlocked and not done
		var visible := not (_folded and done)
		var current := target.x == w and target.y == i
		if bool(item["done"]) != done or bool(item["unlocked"]) != playable:
			_style_map_node(item["button"], unlocked, wc, done)
			_fill_map_node_center(item["center"], el, unlocked, done)
			_fill_star_row(item, unlocked, done)
		item["done"] = done
		item["unlocked"] = playable
		item["visible"] = visible
		item["current"] = current
		var bb: Button = item["button"]
		bb.visible = visible
		var rr = item["stars"]
		if rr != null:
			rr.visible = visible
		prev_done = done
		g += 1
	# عدد المستويات المنجزة المخفية عند الطي
	var done_n := 0
	for item in _map_nodes:
		if bool(item["done"]):
			done_n += 1
	if _folded:
		_map_fold.text = ("إظهار المنجز (%d)" % done_n) if done_n > 0 else "إظهار المنجز"
	else:
		_map_fold.text = "إخفاء المنجز"
	# الحلقة وزر الاستئناف
	_map_ring.visible = target.x >= 1
	if target.x >= 1:
		var wc2 := Content.world_color(Content.world_of(target.x))
		_map_ring.ring_color = wc2
		var rsize := maxi(1, _game_sequence().size())
		var rdone := clampi(_resume_index(target.x, target.y + 1), 0, rsize)
		_map_ring.frac = float(rdone) / float(rsize)
		_map_ring.queue_redraw()
		var el2: Dictionary = Content.elements_for(target.x)[target.y]
		_map_resume.text = "أكمل: %s" % el2["label"]
		_map_resume.add_theme_stylebox_override("normal", Ui.flat(wc2, 24))
		_map_resume.add_theme_stylebox_override("hover", Ui.flat(wc2.lightened(0.05), 24))
		_map_resume.add_theme_stylebox_override("pressed", Ui.flat(wc2.darkened(0.1), 24))
		var on_color := Content.world_on(Content.world_of(target.x))
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
			_map_resume.add_theme_color_override(key, on_color)
	_map_resume.visible = target.x >= 1
	_map_resume.disabled = false
	# الحجم ثم التوزيع
	_map_control.custom_minimum_size = Vector2(_map_content_width(), 0)
	if _map_control.is_inside_tree():
		_map_layout.call()
	_update_fade_edge()
	# الشريط العلوي يعادل العالم والعداد بعد أي تغيّر في التقدّم أو الطي
	_update_world_marks(float(_map_scroll))


func _fill_star_row(item: Dictionary, unlocked: bool, done: bool) -> void:
	var row: HBoxContainer = item["stars"]
	if row == null:
		if not done:
			return
		row = HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 2)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_map_control.add_child(row)
		item["stars"] = row
	for c in row.get_children():
		row.remove_child(c)
		c.queue_free()
	row.visible = done and bool(item["visible"])
	if not done:
		return
	row.add_child(DrawnIcon.new("star", Ui.SUN, 16.0))


func _background() -> ColorRect:
	var bg := ColorRect.new()
	bg.color = Ui.CREAM
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return bg


## شريط صغير يظهر أسفل الشاشة ثم يتلاشى (تأكيد إجراء)
func _toast(text: String) -> void:
	# رسالة واحدة فقط في كل مرة
	if _toast_node != null and is_instance_valid(_toast_node):
		_toast_node.queue_free()
	var holder := CenterContainer.new()
	holder.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	holder.offset_left = -150
	holder.offset_right = 150
	holder.offset_top = -64
	holder.offset_bottom = -18
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := Ui.flat(Color("3E3A34"), 16)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(280, 0)
	holder.add_child(p)
	var l := Ui.label(text, 14, Color.WHITE)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p.add_child(l)
	holder.modulate.a = 0.0
	_toast_node = holder
	var tw := holder.create_tween()
	tw.tween_property(holder, "modulate:a", 1.0, 0.15)
	tw.tween_interval(1.2)
	tw.tween_property(holder, "modulate:a", 0.0, 0.3)
	tw.tween_callback(holder.queue_free)


## وميض هادئ متكرر على المستوى الحالي فقط
func _pulse_loop(node: Control) -> void:
	if node.has_meta("pulse_loop"):
		return
	node.set_meta("pulse_loop", true)
	node.pivot_offset = node.size * 0.5
	var tw := node.create_tween()
	tw.set_loops()
	tw.tween_property(node, "scale", Vector2(1.06, 1.06), 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(node, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


# ============ المستوى ============

func _start_level(world_id: int, index: int) -> void:
	_map_armed = false
	_remember_map_scroll()
	_world = world_id
	_level = index
	_mistakes = 0
	_element = Content.elements_for(_world)[index]
	_sequence = _game_sequence()
	var saved := 0
	if _stars_for(_world, index + 1) == 0:
		saved = _resume_index(_world, index + 1)
	_game_index = clampi(saved, 0, _sequence.size() - 1)
	_build_token += 1
	Ui.trace("level %d/%d game %d" % [_world, index + 1, _game_index])
	# بلا تعليمة مكتوبة: لا يعيد النطق العدّاد عبارة قديمة من شاشة سابقة
	Ui.last_spoken = ""
	_in_level = true
	_build_level_screen()
	_build_game()


func _build_level_screen() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(_background())

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 8)
	root.add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	margin.add_child(col)

	# رأس مضغوط: زر الإيقاف بلون العالم يمينًا، وعنوان اللعبة وشريط التقدّم
	# في الوسط، وزر إعادة اللعبة مربّعاً بأيقونة بيضاء على اليسار
	var wc := Content.world_color(Content.world_of(_world))
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	col.add_child(top)

	var back := Ui.button("", wc, Color.WHITE, 22)
	back.custom_minimum_size = Vector2(40, 40)
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# خلفية بلون العالم بلا هوامش نص حتى يبقى المربع 40×40 تمامًا
	for key in ["normal", "hover", "pressed", "disabled"]:
		var bsb := Ui.flat(wc, 20) if key == "normal" else Ui.flat(wc.lightened(0.05) if key == "hover" else wc.darkened(0.1 if key == "pressed" else 0.2), 20)
		back.add_theme_stylebox_override(key, bsb)
	top.add_child(back)
	var pause_center := CenterContainer.new()
	pause_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(pause_center)
	pause_center.add_child(DrawnIcon.new("pause", Color.WHITE, 17.0))
	back.pressed.connect(_show_pause)
	_level_back = back

	var head := VBoxContainer.new()
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_theme_constant_override("separation", 2)
	top.add_child(head)
	_title_label = Ui.label("", 20, Ui.INK_SOFT)
	head.add_child(_title_label)
	Ui.speakable_live(_title_label, func() -> String: return _title_label.text)
	_segments = HBoxContainer.new()
	_segments.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_segments.add_theme_constant_override("separation", 4)
	_segments.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(_segments)

	# إعادة اللعبة الحالية: مربّع بنفس لون العالم وأيقونة بيضاء بدل النص
	var replay_btn := Ui.button("", wc, Color.WHITE, 22)
	replay_btn.custom_minimum_size = Vector2(40, 40)
	replay_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for key in ["normal", "hover", "pressed", "disabled"]:
		var rsb := Ui.flat(wc, 20) if key == "normal" else Ui.flat(wc.lightened(0.05) if key == "hover" else wc.darkened(0.1 if key == "pressed" else 0.2), 20)
		replay_btn.add_theme_stylebox_override(key, rsb)
	top.add_child(replay_btn)
	var replay_center := CenterContainer.new()
	replay_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	replay_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	replay_btn.add_child(replay_center)
	replay_center.add_child(DrawnIcon.new("replay", Color.WHITE, 17.0))
	replay_btn.pressed.connect(_build_game)
	_level_replay = replay_btn

	_game_area = Control.new()
	_game_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_game_area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(_game_area)

	# طبقة المؤثرات فوق كل شيء (قصاصات الاحتفال) ولا تعترض اللمس
	_fx = Control.new()
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_fx)
	_fx.set_anchors_preset(Control.PRESET_FULL_RECT)

	# إعادة التعليمة عند السكوت: كل 15 ثانية، بحد أقصى 4 مرات لكل لعبة
	var idle := Timer.new()
	idle.wait_time = 15.0
	idle.autostart = true
	root.add_child(idle)
	_idle_timer = idle
	idle.timeout.connect(func() -> void:
		if _idle_count < 4 and Ui.last_spoken != "":
			_idle_count += 1
			Ui.say(Ui.last_spoken)
	)

	_refresh_top()
	_set_screen(root)


func _refresh_top() -> void:
	if _segments == null:
		return
	for c in _segments.get_children():
		_segments.remove_child(c)
		c.queue_free()
	var world_color := Content.world_color(Content.world_of(_world))
	for i in _sequence.size():
		var seg := Panel.new()
		seg.custom_minimum_size = Vector2(0, 8)
		seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		seg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var col := Ui.LINE
		if i < _game_index:
			col = world_color
		elif i == _game_index:
			col = world_color.lightened(0.35)
		seg.add_theme_stylebox_override("panel", Ui.flat(col, 4))
		_segments.add_child(seg)


func _build_game() -> void:
	for c in _game_area.get_children():
		_game_area.remove_child(c)
		c.queue_free()
	if _game_index >= _sequence.size():
		_finish_level()
		return
	var game_id: String = _sequence[_game_index]
	_title_label.text = GAME_TITLES[game_id]
	_idle_count = 0
	if _stars_for(_world, _level + 1) == 0:
		_save_resume(_game_index)
	if _fx != null and not is_instance_valid(_fx):
		_fx = null
	var game := Games.make(game_id, _world, _element, _on_game_done, _on_mistake, _fx)
	game.set_anchors_preset(Control.PRESET_FULL_RECT)
	_game_area.add_child(game)
	Ui.spring_buttons(game)
	Ui.pop_in.call_deferred(game, 0.3, 0.7)
	_refresh_top()
	if _echo_mode:
		_show_echo()


## نمط الترديد: ينطق العنصر ثم يترك مهلة لتردده الطفلة
func _show_echo() -> void:
	var overlay := Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.layout_direction = Control.LAYOUT_DIRECTION_RTL
	var dim := ColorRect.new()
	dim.color = Color(Ui.CREAM.r, Ui.CREAM.g, Ui.CREAM.b, 0.96)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(center)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 14)
	center.add_child(col)
	col.add_child(Ui.element_view(_element, 140))
	var phrase := "رددي معي، قولي: %s" % _element["label"]
	if Ui.child_name != "":
		phrase = "رددي معي يا %s، قولي: %s" % [Ui.child_name, _element["label"]]
	col.add_child(Ui.label(phrase, 22))
	col.add_child(Ui.label(_element["label"], 30, Content.world_ink(Content.world_of(_world))))
	Ui.say(phrase)
	add_child(overlay)
	if _game_area != null and is_instance_valid(_game_area):
		_game_area.process_mode = Node.PROCESS_MODE_DISABLED
	var end := func() -> void:
		if not is_instance_valid(overlay):
			return
		if _game_area != null and is_instance_valid(_game_area):
			_game_area.process_mode = Node.PROCESS_MODE_INHERIT
		overlay.queue_free()
	var t := Timer.new()
	t.wait_time = 3.2
	t.one_shot = true
	overlay.add_child(t)
	t.timeout.connect(end)
	t.start()
	overlay.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed:
			end.call()
	)


func _on_game_done() -> void:
	Ui.hum(25)
	_game_index += 1
	_session_games += 1
	Ui.trace("game done -> %d" % _game_index)
	_progress.set_value("stats", "games", int(_progress.get_value("stats", "games", 0)) + 1)
	_save_progress()
	if _game_index < _sequence.size():
		_save_resume(_game_index)
	if _game_index >= _sequence.size():
		_build_game()
		return
	_praise_word()
	# تأخير قصير حتى لا تقطع تعليمة اللعبة التالية جملة النجاح
	_build_token += 1
	var token := _build_token
	get_tree().create_timer(1.15, false).timeout.connect(func() -> void:
		if token == _build_token and _in_level:
			_build_game()
	)


## كلمة تشجيع قصيرة تعبر الشاشة بين الألعاب
func _praise_word() -> void:
	if _fx == null or not is_instance_valid(_fx) or not _fx.is_inside_tree():
		return
	var holder := CenterContainer.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.add_child(holder)
	var l := Ui.label(Ui.praise(), 34, Content.world_ink(Content.world_of(_world)))
	holder.add_child(l)
	Ui.pop_in.call_deferred(l, 0.3, 0.55)
	var tw := l.create_tween()
	tw.tween_interval(0.75)
	tw.tween_property(l, "modulate:a", 0.0, 0.3)
	tw.tween_callback(holder.queue_free)


func _on_mistake() -> void:
	_mistakes += 1
	Ui.hum(20)
	_progress.set_value("stats", "mistakes", int(_progress.get_value("stats", "mistakes", 0)) + 1)
	var key := "w%d_e%d" % [_world, int(_element.get("id", 0))]
	_progress.set_value("mixups", key, int(_progress.get_value("mixups", key, 0)) + 1)
	# أي لعبة هي الأصعب؟ يُسجَّل معرّف اللعبة أيضًا
	if _game_index >= 0 and _game_index < _sequence.size():
		var gkey := "game_%s" % str(_sequence[_game_index])
		_progress.set_value("mixups", gkey, int(_progress.get_value("mixups", gkey, 0)) + 1)
	_save_progress()


# ============ الاحتفال ============

func _finish_level() -> void:
	# لا تتكرر التعليمة فوق الاحتفال
	if _idle_timer != null and is_instance_valid(_idle_timer):
		_idle_timer.stop()
	var first_time := _stars_for(_world, _level + 1) == 0
	var big := first_time
	for i in Content.elements_for(_world).size():
		if i != _level and _stars_for(_world, i + 1) == 0:
			big = false
	_save_stars(_world, _level + 1, 1)
	_progress.erase_section_key("resume", "w%d_l%d" % [_world, _level + 1])
	_progress.erase_section_key("resume", "last")
	_save_progress()
	Ui.sfx(self, "fanfare")
	_show_celebration(big)


## احتفال قصير عادي، وأكبر عند إكمال العالم كاملًا
func _show_celebration(big: bool = false) -> void:
	var world := Content.world_of(_world)
	var world_color := Content.world_color(world)
	var overlay := Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.layout_direction = Control.LAYOUT_DIRECTION_RTL
	overlay.add_child(_background())

	# قابلة للتمرير احتياطًا للشاشات القصيرة جدًا
	var scroller := ScrollContainer.new()
	scroller.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroller.mouse_filter = Control.MOUSE_FILTER_PASS
	overlay.add_child(scroller)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroller.add_child(center)

	# تخطيط أفقي: العنصر يمينًا والنص والأزرار يسارًا
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	center.add_child(row)

	var ev := Ui.element_view(_element, 104 if not big else 88)
	ev.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Ui.speakable(ev, _element["label"])
	row.add_child(ev)

	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 6)
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(col)

	var cheer := "أحسنتِ!"
	if Ui.child_name != "":
		cheer = "أحسنتِ يا %s!" % Ui.child_name
	var cheer_big := "أكملتِ عالم %s!" % world["title"]
	col.add_child(Ui.label(cheer if not big else cheer_big, 38 if not big else 30, Content.world_ink(world)))
	# ينطق نص الاحتفال نفسه لا مدحًا عامًا
	Ui.say(cheer if not big else cheer_big)
	col.add_child(DrawnIcon.new("star", Ui.SUN, 48.0 if not big else 54.0))
	if big:
		var strip := HBoxContainer.new()
		strip.alignment = BoxContainer.ALIGNMENT_CENTER
		strip.add_theme_constant_override("separation", 4)
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var els_all := Content.elements_for(_world)
		var shown := mini(els_all.size(), 10)
		for k in shown:
			strip.add_child(Ui.element_view(els_all[k], 24))
		if els_all.size() > shown:
			strip.add_child(Ui.label("+%d" % (els_all.size() - shown), 14, Ui.INK_SOFT))
		col.add_child(strip)

	# أزرار الاحتفال في صف واحد: متابعة، ثم أعيدي هذا المستوى، ثم الخريطة
	var leaving := [false]
	# التسمية تقول ما بعد الزر
	var next_label := "الخريطة"
	var pnw := _world
	var pnl := _level + 1
	if pnl >= Content.elements_for(_world).size():
		pnw = _world + 1
		pnl = 0
	if pnw <= Content.WORLDS.size() and _stars_for(pnw, pnl + 1) == 0 and not (_unlock_count >= 0 and _global_index(pnw, pnl) >= _unlock_count):
		next_label = str(Content.elements_for(pnw)[pnl]["label"])
	var buttons_row := HBoxContainer.new()
	buttons_row.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons_row.add_theme_constant_override("separation", 8)
	buttons_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(buttons_row)
	var more := _icon_button("التالي: %s" % next_label, "play", world_color, Content.world_on(world), 18)
	more.custom_minimum_size = Vector2(176, 42)
	buttons_row.add_child(more)
	more.pressed.connect(func() -> void:
		if leaving[0]:
			return
		leaving[0] = true
		overlay.queue_free()
		_celebration = null
		var nw := _world
		var nl := _level + 1
		if nl >= Content.elements_for(_world).size():
			nw = _world + 1
			nl = 0
		if nw <= Content.WORLDS.size() and _stars_for(nw, nl + 1) == 0 and not (_unlock_count >= 0 and _global_index(nw, nl) >= _unlock_count):
			_start_level(nw, nl)
		else:
			_show_map()
	)
	var replay := _icon_button("أعيدي هذا المستوى", "replay", Color.WHITE, world_color, 14)
	replay.custom_minimum_size = Vector2(162, 36)
	buttons_row.add_child(replay)
	replay.pressed.connect(func() -> void:
		if leaving[0]:
			return
		leaving[0] = true
		overlay.queue_free()
		_celebration = null
		_replay_level()
	)
	var home := _icon_button("الخريطة", "home", Color.WHITE, Ui.INK_SOFT, 14)
	home.custom_minimum_size = Vector2(104, 36)
	buttons_row.add_child(home)
	home.pressed.connect(func() -> void:
		if leaving[0]:
			return
		leaving[0] = true
		overlay.queue_free()
		_celebration = null
		_show_map()
	)
	var fx := Control.new()
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(fx)
	fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	# لمسة في أي مكان تعيد القصاصات
	overlay.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed:
			_confetti(fx, (ev as InputEventScreenTouch).position)
		elif ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			_confetti(fx, (ev as InputEventMouseButton).position)
	)
	get_tree().create_timer(0.3).timeout.connect(func() -> void: _confetti_rel(fx, Vector2(0.5, 0.83)))
	if big:
		get_tree().create_timer(0.7).timeout.connect(func() -> void: _confetti_rel(fx, Vector2(0.22, 0.85)))
		get_tree().create_timer(1.1).timeout.connect(func() -> void: _confetti_rel(fx, Vector2(0.78, 0.85)))
	add_child(overlay)
	_celebration = overlay
	Ui.spring_buttons(overlay)
	Ui.pop_in.call_deferred(center, 0.4, 0.66)


## قصاصات من موقع نسبي داخل طبقة المؤثرات (تعمل على كل أبعاد الشاشة)
func _confetti_rel(fx: Control, rel: Vector2) -> void:
	if fx == null or not is_instance_valid(fx):
		return
	_confetti(fx, fx.size * rel)


func _confetti(fx: Control, pos: Vector2) -> void:
	if fx == null or not is_instance_valid(fx):
		return
	var cv := Games.ConfettiView.new()
	fx.add_child(cv)
	cv.set_anchors_preset(Control.PRESET_FULL_RECT)
	cv.burst(pos, _element)


# ============ الإيقاف ============

## شاشة الإيقاف: متابعة أو خروج — تفتح بزر الإيقاف وزر الرجوع في أندرويد
func _show_pause() -> void:
	if _pause_layer != null and is_instance_valid(_pause_layer):
		return
	Ui.trace("pause")
	Ui.stop_speech()
	Ui.say("استراحة صغيرة")
	# وقت شاشة الإيقاف ليس وقت لعب
	_bank_time()
	get_tree().paused = true
	var overlay := Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.layout_direction = Control.LAYOUT_DIRECTION_RTL
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(0.24, 0.22, 0.2, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(center)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Ui.flat(Color.WHITE, 28))
	center.add_child(card)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	card.add_child(margin)
	# بطاقة أفقية: العنصر يمينًا والأزرار بجانبه حتى لا تفيض على 360
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	margin.add_child(row)
	var elv := Ui.element_view(_element, 80)
	elv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(elv)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(col)
	col.add_child(Ui.label("استراحة صغيرة", 22))
	var resume := _icon_button("متابعة", "play", Ui.MINT, Color.WHITE, 20)
	resume.custom_minimum_size = Vector2(196, 42)
	col.add_child(resume)
	resume.pressed.connect(_close_pause)
	# يعيد المستوى كاملًا من أول لعبة
	var replay := _icon_button("أعيدي المستوى", "replay", Color.WHITE, Ui.SKY, 15)
	replay.custom_minimum_size = Vector2(196, 34)
	col.add_child(replay)
	replay.pressed.connect(_replay_level)
	var exit := _icon_button("خروج", "arrow", Color("EFE8DE"), Ui.INK_SOFT, 18)
	exit.custom_minimum_size = Vector2(196, 38)
	col.add_child(exit)
	exit.pressed.connect(func() -> void:
		_close_pause()
		_show_map()
	)
	add_child(overlay)
	_pause_layer = overlay
	Ui.spring_buttons(overlay)
	Ui.pop_in.call_deferred(card, 0.3, 0.8)


func _close_pause() -> void:
	if _pause_layer != null and is_instance_valid(_pause_layer):
		Ui.trace("pause closed")
		_pause_layer.queue_free()
	_pause_layer = null
	get_tree().paused = false
	# لا تُحسب مدة الإيقاف لعبًا
	_session_start = Time.get_ticks_msec()


# ============ الإعدادات (للوالدين) ============

func _show_settings(keep_scroll: bool = false) -> void:
	_in_level = false
	_in_settings = true
	_bank_time()
	Ui.trace("settings")
	Ui.reset_voices()
	_remember_map_scroll()
	if not keep_scroll:
		_settings_scroll = 0
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(_background())

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	root.add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	margin.add_child(col)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	col.add_child(top)
	var back := Ui.button("", Color.WHITE, Ui.INK_SOFT, 22)
	back.custom_minimum_size = Vector2(44, 44)
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.add_theme_stylebox_override("normal", Ui.flat(Color.WHITE, 22))
	back.add_theme_stylebox_override("hover", Ui.flat(Color("F5EFE6"), 22))
	back.add_theme_stylebox_override("pressed", Ui.flat(Color("EFE8DE"), 22))
	top.add_child(back)
	var back_center := CenterContainer.new()
	back_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	back_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(back_center)
	back_center.add_child(DrawnIcon.new("arrow", Ui.INK_SOFT, 18.0))
	back.pressed.connect(_show_map)
	var title := Ui.label("الإعدادات", 24)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	if _settings_note != "":
		var note := _settings_note
		_settings_note = ""
		_toast.call_deferred(note)

	# بلا شريط تمرير ظاهر على يمين الشاشة
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.follow_focus = true
	col.add_child(scroll)
	_settings_scroll_control = scroll
	# يحفظ موضع التمرير عند إعادة بناء الصفحة نفسها فقط، ويستعيده بعد اكتمال التنسيق
	scroll.get_v_scroll_bar().value_changed.connect(func(v: float) -> void:
		if not _restoring_scroll:
			_settings_scroll = int(v)
	)
	if keep_scroll and _settings_scroll > 0:
		var target := _settings_scroll
		get_tree().create_timer(0.12).timeout.connect(func() -> void:
			if is_instance_valid(scroll):
				_restoring_scroll = true
				scroll.scroll_vertical = target
				_restoring_scroll = false
		)
	var wrap := CenterContainer.new()
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.add_child(wrap)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 10)
	inner.mouse_filter = Control.MOUSE_FILTER_PASS
	wrap.add_child(inner)
	# عرض أقصى مريح للقراءة على الشاشة العريضة مع توسّط المحتوى
	var fit_width := func() -> void:
		if not is_instance_valid(scroll) or not is_instance_valid(wrap) or not is_instance_valid(inner):
			return
		var vw := maxf(280.0, scroll.size.x)
		wrap.custom_minimum_size.x = vw
		inner.custom_minimum_size.x = minf(600.0, maxf(0.0, vw - 6.0))
	scroll.resized.connect(fit_width)
	fit_width.call_deferred()

	_section(inner, "الصوت", func(c: VBoxContainer) -> void:
			c.add_child(_slider_row("صوت النطق", float(Ui.speech_volume), func(v: float) -> void:
				Ui.speech_volume = int(v)
			, 0.0, 100.0, 5.0, func(v: float) -> void: _save_setting("speech", int(v))))
			c.add_child(_slider_row("المؤثرات", Ui.sfx_volume * 100.0, func(v: float) -> void:
				Ui.sfx_volume = clampf(v / 100.0, 0.0, 1.0)
			, 0.0, 100.0, 5.0, func(v: float) -> void: _save_setting("sfx", int(v))))
			c.add_child(_slider_row("سرعة النطق", Ui.speech_rate * 100.0, func(v: float) -> void:
				Ui.speech_rate = clampf(v / 100.0, 0.5, 2.0)
			, 50.0, 200.0, 5.0, func(v: float) -> void: _save_setting("rate", int(v))))
			var repeat_row := HBoxContainer.new()
			repeat_row.add_theme_constant_override("separation", 8)
			c.add_child(repeat_row)
			var repeat_label := Ui.label("تكرار النطق مرتين", 16)
			repeat_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			repeat_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			repeat_row.add_child(repeat_label)
			var repeat_sw := Ui.Switch.new()
			repeat_sw.set_on(Ui.repeat_speech)
			repeat_row.add_child(repeat_sw)
			repeat_sw.toggled.connect(func(on: bool) -> void:
				Ui.repeat_speech = on
				_save_setting("repeat", on)
			)
			var try_row := HBoxContainer.new()
			try_row.add_theme_constant_override("separation", 10)
			try_row.alignment = BoxContainer.ALIGNMENT_CENTER
			c.add_child(try_row)
			var try_say := Ui.button("جرّبي النطق", Ui.SKY, Color.WHITE, 17)
			try_row.add_child(try_say)
			try_say.pressed.connect(func() -> void:
				if Ui.speech_volume <= 0:
					_toast("صوت النطق مكتوم")
					return
				if not Ui.speech_ready():
					_toast("لا يوجد صوت عربي على الجهاز")
					return
				if Ui.child_name != "":
					Ui.say("مرحبًا يا %s" % Ui.child_name)
				else:
					Ui.say("مرحبًا يا بطلة")
			)
			var try_sfx := Ui.button("جرّبي الصوت", Ui.MINT, Color.WHITE, 17)
			try_row.add_child(try_sfx)
			try_sfx.pressed.connect(func() -> void: Ui.sfx(root, "pop"))
		
			# اختيار صوت النطق من الأصوات العربية المتاحة
			var voice_row := HBoxContainer.new()
			voice_row.add_theme_constant_override("separation", 8)
			c.add_child(voice_row)
			var voice_label := Ui.label("صوت النطق", 16, Ui.INK)
			voice_label.custom_minimum_size = Vector2(88, 0)
			voice_row.add_child(voice_label)
			var voices: Array = []
			if DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
				for v in DisplayServer.tts_get_voices_for_language("ar"):
					voices.append(str(v))
			if voices.size() > 0:
				var voice_pick := OptionButton.new()
				voice_pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				voice_pick.add_theme_font_override("font", Ui.font())
				voice_pick.add_theme_font_size_override("font_size", 15)
				voice_pick.add_item("الافتراضي")
				for vi in voices.size():
					voice_pick.add_item("صوت %d" % (vi + 1))
					voice_pick.set_item_tooltip(vi + 1, str(voices[vi]))
				voice_pick.get_popup().add_theme_font_override("font", Ui.font())
				voice_pick.get_popup().add_theme_font_size_override("font_size", 14)
				if Ui.voice_choice != "":
					var ix := voices.find(Ui.voice_choice)
					if ix >= 0:
						voice_pick.select(ix + 1)
				voice_pick.item_selected.connect(func(ix: int) -> void:
					Ui.set_voice("" if ix == 0 else str(voices[ix - 1]))
					_save_setting("voice", Ui.voice_choice)
				)
				voice_row.add_child(voice_pick)
			else:
				voice_row.add_child(Ui.label("لا يوجد صوت عربي على الجهاز", 14, Ui.INK_SOFT))
	)
	_section(inner, "الألعاب", _game_settings)
	_section(inner, "المستويات", _level_settings)
	_section(inner, "الوالدان", _parent_settings)
	_section(inner, "التشخيص", _diag_settings)

	# الأزرار داخل القائمة تمرّر السحب إلى التمرير مع بقاء النقر يعمل
	_pass_drags(inner)

	_set_screen(root)

func _pass_drags(node: Node) -> void:
	if node is BaseButton:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_PASS
	for c in node.get_children():
		_pass_drags(c)


## قسم قابل للطي: محتواه لا يُبنى إلا عند أول فتح
func _section(box: VBoxContainer, title: String, build: Callable) -> void:
	var head := Button.new()
	head.focus_mode = Control.FOCUS_NONE
	head.custom_minimum_size = Vector2(0, 46)
	head.add_theme_stylebox_override("normal", Ui.flat(Color.WHITE, 16, 2, Ui.LINE))
	head.add_theme_stylebox_override("hover", Ui.flat(Color("FFFBF4"), 16, 2, Ui.LINE))
	head.add_theme_stylebox_override("pressed", Ui.flat(Color("F5EEE4"), 16, 2, Ui.LINE))
	head.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	box.add_child(head)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(row)
	var chev := DrawnIcon.new("chevron", Ui.INK_SOFT, 16.0)
	chev.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chev.pivot_offset = Vector2(8, 8)
	row.add_child(chev)
	var l := Ui.label(title, 19, Ui.INK)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	box.add_child(content)
	var built := [false]
	var open := bool(_open_sections.get(title, false))
	if open:
		build.call(content)
		_pass_drags(content)
		built[0] = true
	content.visible = open
	chev.rotation = 0.0 if open else -PI * 0.5
	head.pressed.connect(func() -> void:
		var v := not content.visible
		if v and not built[0]:
			built[0] = true
			build.call(content)
			_pass_drags(content)
		content.visible = v
		_open_sections[title] = v
		_save_sections()
		chev.rotation = 0.0 if v else -PI * 0.5
		chev.queue_redraw()
	)


## يحفظ الأقسام المفتوحة لتبقى كذلك بعد إغلاق التطبيق
func _save_sections() -> void:
	var parts := PackedStringArray()
	for k in _open_sections:
		if bool(_open_sections[k]):
			parts.append(str(k))
	_progress.set_value("ui", "sections", ",".join(parts))
	_save_progress()


func _slider_row(title: String, value: float, cb: Callable, minv: float = 0.0, maxv: float = 100.0, step: float = 5.0, commit: Callable = Callable()) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var t := Ui.label(title, 16, Ui.INK)
	t.custom_minimum_size = Vector2(88, 0)
	row.add_child(t)
	var s := HSlider.new()
	s.min_value = minv
	s.max_value = maxv
	s.step = step
	s.value = value
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size = Vector2(0, 36)
	row.add_child(s)
	var v := Ui.label("%d" % int(value), 15, Ui.INK_SOFT)
	v.custom_minimum_size = Vector2(30, 0)
	row.add_child(v)
	s.value_changed.connect(func(x: float) -> void:
		v.text = "%d" % int(x)
		cb.call(x)
	)
	# الحفظ مرة واحدة عند إفلات الإصبع بدل كل درجة
	if commit.is_valid():
		s.drag_ended.connect(func(_changed: bool) -> void: commit.call(s.value))
	return row

func _save_setting(key: String, value: Variant) -> void:
	_progress.set_value("settings", key, value)
	_save_progress()


func _game_settings(box: VBoxContainer) -> void:
	var rows: Array = []
	var order := _game_order()
	for i in order.size():
		var id: String = order[i]
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", Ui.flat(Color.WHITE, 18, 2, Ui.LINE))
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		box.add_child(row)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		h.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(h)
		var handle := DrawnIcon.new("drag", Ui.INK_SOFT, 20.0)
		handle.custom_minimum_size = Vector2(28, 40)
		handle.mouse_filter = Control.MOUSE_FILTER_STOP
		h.add_child(handle)
		var game_name := Ui.label(GAME_TITLES[id], 17)
		game_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		game_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(game_name)
		var preview := Ui.button("", Color("EFE8DE"), Ui.INK_SOFT, 14)
		preview.custom_minimum_size = Vector2(40, 34)
		h.add_child(preview)
		var preview_center := CenterContainer.new()
		preview_center.set_anchors_preset(Control.PRESET_FULL_RECT)
		preview_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		preview.add_child(preview_center)
		preview_center.add_child(DrawnIcon.new("play", Ui.INK_SOFT, 12.0))
		preview.pressed.connect(func() -> void: _preview_game(id))
		var check := Ui.Switch.new()
		check.set_on(_game_enabled(id))
		h.add_child(check)
		check.toggled.connect(func(on: bool) -> void:
			if not _set_game_enabled(id, on):
				check.set_on(true)
				_toast("يجب إبقاء لعبة واحدة على الأقل")
		)
		rows.append({"node": row, "id": id})
		var idx := i
		handle.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventScreenTouch:
				var t := ev as InputEventScreenTouch
				if t.pressed:
					row.z_index = 20
					row.scale = Vector2(1.03, 1.03)
					row.set_meta("drag_on", false)
				else:
					var was: bool = bool(row.get_meta("drag_on", false))
					row.z_index = 0
					row.scale = Vector2.ONE
					if was:
						var y := row.get_global_rect().get_center().y
						var target := 0
						for k in rows.size():
							if k == idx:
								continue
							var other: Control = rows[k]["node"]
							if y > other.get_global_rect().get_center().y:
								target += 1
						_move_game(idx, target)
						Ui.hum(14)
						_show_settings(true)
			elif ev is InputEventScreenDrag:
				row.set_meta("drag_on", true)
				row.position.y += (ev as InputEventScreenDrag).relative.y
				# تمرير تلقائي عند وصول الصف المسحوب إلى حافة القائمة
				var sp := _settings_scroll_control
				if sp != null and is_instance_valid(sp):
					var gy := row.get_global_rect().get_center().y
					var top_y := sp.get_global_rect().position.y + 80.0
					var bottom_y := sp.get_global_rect().end.y - 80.0
					if gy < top_y:
						sp.scroll_vertical -= 8
					elif gy > bottom_y:
						sp.scroll_vertical += 8
		)


	var echo_row := HBoxContainer.new()
	echo_row.add_theme_constant_override("separation", 8)
	box.add_child(echo_row)
	var echo_label := Ui.label("نمط الترديد (نطق ثم مهلة للترديد)", 16)
	echo_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	echo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	echo_row.add_child(echo_label)
	var echo_sw := Ui.Switch.new()
	echo_sw.set_on(_echo_mode)
	echo_row.add_child(echo_sw)
	echo_sw.toggled.connect(func(on: bool) -> void:
		_echo_mode = on
		_save_setting("echo", on)
	)


func _set_game_enabled(id: String, on: bool) -> bool:
	var off := _disabled_games()
	if on:
		off.erase(id)
	else:
		var enabled := 0
		for gid in GAME_SEQUENCE:
			if not off.has(gid):
				enabled += 1
		# لا تُطفأ آخر لعبة مفتوحة
		if enabled <= 1:
			return false
		if not off.has(id):
			off.append(id)
	var parts := PackedStringArray()
	for x in off:
		parts.append(str(x))
	_progress.set_value("games", "off", ",".join(parts))
	_save_progress()
	return true


func _move_game(from: int, to: int) -> void:
	var order := _game_order()
	var id: String = order[from]
	order.remove_at(from)
	order.insert(clampi(to, 0, order.size()), id)
	var parts := PackedStringArray()
	for x in order:
		parts.append(str(x))
	_progress.set_value("games", "order", ",".join(parts))
	_save_progress()


func _level_settings(box: VBoxContainer) -> void:
	_levels_steps = []
	var total := _total_levels()
	var info := Ui.label("المفتوح: %d من %d" % [_effective_unlock_count(), total], 16, Ui.INK)
	_levels_info = info
	box.add_child(info)

	# تحكم دقيق: -عالم -5 -1 +1 +5 +عالم
	var steps := HBoxContainer.new()
	steps.add_theme_constant_override("separation", 4)
	steps.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_child(steps)
	for delta in [-total, -5, -1, 1, 5, total]:
		var d: int = delta
		var text := ("\u200E+%d" % d) if d > 0 else ("\u200E%d" % d)
		if absi(d) == total:
			text = "\u200E" + ("+" if d > 0 else "-") + "عالم"
		var step := _mini_button(text)
		step.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		steps.add_child(step)
		_levels_steps.append({"button": step, "delta": d})
		step.pressed.connect(func() -> void:
			var cur := _effective_unlock_count()
			if absi(d) == total:
				_set_unlock_count(_world_step(cur, 1 if d > 0 else -1))
			else:
				_set_unlock_count(cur + d)
		)
	_update_level_steps()

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	actions.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_child(actions)
	var open_all := Ui.button("فتح كل المستويات", Ui.SKY, Color.WHITE, 15)
	open_all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(open_all)
	_confirm(open_all, func() -> void: _set_unlock_count(_total_levels()))
	var reset_all := Ui.button("إعادة ضبط كل المستويات", Ui.CORAL, Color.WHITE, 15)
	reset_all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(reset_all)
	_confirm(reset_all, _reset_all_levels)

func _mini_button(text: String) -> Button:
	var b := Ui.button(text, Color("EFE8DE"), Ui.INK_SOFT, 13)
	for key in ["normal", "hover", "pressed"]:
		var sb := Ui.flat(Color("EFE8DE") if key == "normal" else Color("E5DCD0"), 12)
		sb.content_margin_left = 4
		sb.content_margin_right = 4
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
		b.add_theme_stylebox_override(key, sb)
	return b


## عدد المستويات المفتوحة فعليًا (تجاوز الاختبار أو التقدّم الطبيعي)
func _effective_unlock_count() -> int:
	if _unlock_count >= 0:
		return clampi(_unlock_count, 0, _total_levels())
	var n := 0
	var stop := false
	for w in range(1, Content.WORLDS.size() + 1):
		if stop:
			break
		for i in Content.elements_for(w).size():
			if _stars_for(w, i + 1) > 0:
				n += 1
			else:
				stop = true
				break
	# المستوى التالي مفتوح أيضًا
	return mini(n + 1, _total_levels())


## حدود العوالم للقفز بـ«±عالم»
func _world_step(n: int, dir: int) -> int:
	var bounds: Array = [0]
	for w in range(1, Content.WORLDS.size() + 1):
		bounds.append(int(bounds[bounds.size() - 1]) + Content.elements_for(w).size())
	if dir > 0:
		for b in bounds:
			if int(b) > n:
				return int(b)
		return _total_levels()
	for i in range(bounds.size() - 1, -1, -1):
		if int(bounds[i]) < n:
			return int(bounds[i])
	return 0

func _set_unlock_count(n: int) -> void:
	# مستوى واحد على الأقل مفتوح
	_unlock_count = clampi(n, 1, _total_levels())
	_progress.set_value("debug", "unlock_count", _unlock_count)
	_save_progress()
	# تحديث في المكان بدل إعادة بناء الصفحة
	if _levels_info != null and is_instance_valid(_levels_info):
		_levels_info.text = "المفتوح: %d من %d" % [_effective_unlock_count(), _total_levels()]
	_update_level_steps()


## تعطيل أزرار الزيادة عند الحد
func _update_level_steps() -> void:
	var cur := _effective_unlock_count()
	for it in _levels_steps:
		var b: Button = it["button"]
		if not is_instance_valid(b):
			continue
		var d: int = it["delta"]
		var nxt := cur + d
		if absi(d) == _total_levels():
			nxt = _world_step(cur, 1 if d > 0 else -1)
		b.disabled = nxt == cur


## إعادة ضبط تقدّم المستويات كلها (يبقي الإعدادات والإحصاءات)
func _reset_all_levels() -> void:
	for w in range(1, Content.WORLDS.size() + 1):
		for l in range(1, Content.elements_for(w).size() + 1):
			_progress.set_value("stars", "w%d_l%d" % [w, l], 0)
	_progress.erase_section("resume")
	_map_scroll = -1
	_last_target = ""
	_unlock_count = -1
	_progress.set_value("debug", "unlock_count", -1)
	_progress.erase_section_key("debug", "unlock_all")
	_save_progress()
	_show_settings(true)


# ============ معاينة الألعاب ============

func _preview_game(game_id: String) -> void:
	var overlay := Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.layout_direction = Control.LAYOUT_DIRECTION_RTL
	overlay.add_child(_background())
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 12)
	overlay.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	margin.add_child(col)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	col.add_child(top)
	var close := Ui.button("", Color.WHITE, Ui.INK_SOFT, 20)
	close.custom_minimum_size = Vector2(44, 44)
	close.add_theme_stylebox_override("normal", Ui.flat(Color.WHITE, 22))
	close.add_theme_stylebox_override("hover", Ui.flat(Color("F5EFE6"), 22))
	close.add_theme_stylebox_override("pressed", Ui.flat(Color("EFE8DE"), 22))
	top.add_child(close)
	var close_center := CenterContainer.new()
	close_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	close_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	close.add_child(close_center)
	close_center.add_child(DrawnIcon.new("arrow", Ui.INK_SOFT, 18.0))
	close.pressed.connect(_close_preview)
	var t := Ui.label("معاينة: %s" % GAME_TITLES[game_id], 20, Ui.INK_SOFT)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(t)
	var area := Control.new()
	area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(area)
	var fx := Control.new()
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(fx)
	fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	var elements := Content.elements_for(_world)
	var state := {"element": elements[randi() % elements.size()]}
	add_child(overlay)
	_preview_layer = overlay
	Ui.spring_buttons(overlay)
	_preview_build(area, game_id, state, fx)


func _close_preview() -> void:
	Ui.stop_speech()
	if _preview_layer != null and is_instance_valid(_preview_layer):
		_preview_layer.queue_free()
	_preview_layer = null


func _preview_build(area: Control, game_id: String, state: Dictionary, fx: Control) -> void:
	if area == null or not is_instance_valid(area):
		return
	for c in area.get_children():
		area.remove_child(c)
		c.queue_free()
	var elements := Content.elements_for(_world)
	var el: Dictionary = state["element"]
	var on_done := func() -> void:
		Ui.hum(25)
		Ui.say(Ui.praise())
		get_tree().create_timer(0.7).timeout.connect(func() -> void:
			if not is_instance_valid(area):
				return
			state["element"] = elements[randi() % elements.size()]
			_preview_build(area, game_id, state, fx)
		)
	var on_miss := func() -> void:
		Ui.hum(15)
	var game := Games.make(game_id, _world, el, on_done, on_miss, fx)
	game.set_anchors_preset(Control.PRESET_FULL_RECT)
	area.add_child(game)
	Ui.spring_buttons(game)
	Ui.pop_in.call_deferred(game, 0.3, 0.7)


# ============ النسخ الاحتياطي والملخص ============

func _progress_dict() -> Dictionary:
	var out := {}
	for section in _progress.get_sections():
		# رمز الوالدين لا يُصدَّر أبدًا
		if str(section) == "parent":
			continue
		var d := {}
		for key in _progress.get_section_keys(section):
			d[key] = _progress.get_value(section, key)
		out[section] = d
	return out


func _export_progress() -> void:
	DisplayServer.clipboard_set(JSON.stringify(_progress_dict(), "  "))
	_progress.set_value("backup", "last_export", Time.get_datetime_string_from_system(false, true))
	_save_progress()
	Ui.sfx(self, "sparkle")
	_toast("تم تصدير التقدّم")


func _import_progress() -> void:
	# الضغطة الأولى معاينة، والثانية تطبّق
	if _pending_import.is_empty():
		var data = JSON.parse_string(DisplayServer.clipboard_get())
		if typeof(data) != TYPE_DICTIONARY:
			_settings_note = "النص غير صالح"
			_show_settings(true)
			return
		# لا معاينة لنص لا يحوي شيئًا معروفًا (كي لا يمحو التقدّم)
		var known := 0
		for sec in ["stars", "resume", "settings", "games", "child", "ui", "stats", "mixups", "sessions"]:
			if data.has(sec):
				known += 1
		if known == 0:
			_settings_note = "لا يوجد تقدّم معروف في النص"
			_show_settings(true)
			return
		_pending_import = data
		var st = data.get("stars", {})
		var se = data.get("sessions", {})
		var ch = data.get("child", {})
		var stars_n: int = st.size() if typeof(st) == TYPE_DICTIONARY else 0
		var sess_n: int = se.size() if typeof(se) == TYPE_DICTIONARY else 0
		var nm := str(ch.get("name", "")) if typeof(ch) == TYPE_DICTIONARY else ""
		_settings_note = "معاينة: %d مستوى، %d جلسة، الاسم: %s — اضغطي مرة أخرى للتطبيق" % [stars_n, sess_n, nm if nm != "" else "بلا"]
		_show_settings(true)
		get_tree().create_timer(20.0).timeout.connect(func() -> void: _pending_import = {})
		return
	var pending := _pending_import
	_pending_import = {}
	_apply_import(pending)


func _apply_import(data: Dictionary) -> void:
	# الرمز وحد اللعب لا يُستوردان ولا يُفقدان
	var keep_parent = _progress.get_value("parent", "pin_hash", null)
	var keep_limit = _progress.get_value("limit", "minutes", null)
	# أقسام معروفة فقط (والرمز لا يُستورد أبدًا)
	var allowed := ["stars", "resume", "settings", "games", "child", "ui", "backup", "stats", "mixups", "sessions"]
	var fresh := ConfigFile.new()
	for section in data:
		if not allowed.has(str(section)):
			continue
		var d = data[section]
		if typeof(d) != TYPE_DICTIONARY:
			continue
		for key in d:
			var v = d[key]
			if not (typeof(v) in [TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_BOOL]):
				continue
			if typeof(v) == TYPE_STRING and str(v).length() > 400:
				continue
			# نتائج لمستوى غير موجود تُتجاهل
			if str(section) == "stars":
				var kp := str(key).split("_")
				if kp.size() != 2 or not kp[0].begins_with("w") or not kp[1].begins_with("l"):
					continue
				var ww := int(kp[0].substr(1))
				var ll := int(kp[1].substr(1))
				if ww < 1 or ww > Content.WORLDS.size() or ll < 1 or ll > Content.elements_for(ww).size():
					continue
			fresh.set_value(str(section), str(key), v)
	if keep_parent != null:
		fresh.set_value("parent", "pin_hash", keep_parent)
	if keep_limit != null:
		fresh.set_value("limit", "minutes", keep_limit)
	fresh.set_value("backup", "last_import", Time.get_datetime_string_from_system(false, true))
	fresh.save("user://progress.cfg")
	_progress = fresh
	# سقف الفتح المحلي لا يُستورد من جهاز آخر
	_unlock_count = -1
	_apply_settings()
	# عدّادات الجلسة تبدأ من جديد بعد الاستبدال
	_session_secs = 0
	_session_games = 0
	_session_start = Time.get_ticks_msec()
	_settings_note = "تم الاستيراد"
	_show_settings(true)


## فتح نسخة احتياطية من ملف عبر حوار الملفات
func _open_progress_file() -> void:
	var picker := FileDialog.new()
	picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	picker.access = FileDialog.ACCESS_USERDATA
	picker.add_filter("*.json", "نسخة احتياطية")
	picker.size = Vector2(330, 430)
	add_child(picker)
	picker.popup_centered()
	picker.canceled.connect(picker.queue_free)
	picker.file_selected.connect(func(path: String) -> void:
		var f := FileAccess.open(path, FileAccess.READ)
		if f == null:
			_toast("تعذّر فتح الملف")
			picker.queue_free()
			return
		var data = JSON.parse_string(f.get_as_text())
		picker.queue_free()
		if typeof(data) != TYPE_DICTIONARY:
			_toast("الملف غير صالح")
			return
		_apply_import(data)
	)


func _summary_text() -> String:
	var secs := int(_progress.get_value("stats", "seconds", 0))
	var completed := 0
	var total := 0
	for w in range(1, Content.WORLDS.size() + 1):
		var n := Content.elements_for(w).size()
		total += n
		for l in range(1, n + 1):
			if _stars_for(w, l) > 0:
				completed += 1
	var lines: Array = []
	lines.append("وقت اللعب: %d دقيقة" % int(secs / 60))
	lines.append("المستويات المكتملة: %d من %d" % [completed, total])
	lines.append("الألعاب المكتملة: %d" % int(_progress.get_value("stats", "games", 0)))
	lines.append("عدد الأخطاء: %d" % int(_progress.get_value("stats", "mistakes", 0)))
	var top_key := ""
	var top_n := 0
	for key in _progress.get_section_keys("mixups"):
		if not key.begins_with("w"):
			continue
		var v := int(_progress.get_value("mixups", key, 0))
		if v > top_n:
			top_n = v
			top_key = key
	if top_key != "":
		lines.append("أكثر ما تخطئ فيه: %s (%d)" % [_element_title(top_key), top_n])
	var top_game := ""
	var top_game_n := 0
	for key in _progress.get_section_keys("mixups"):
		if not key.begins_with("game_"):
			continue
		var v := int(_progress.get_value("mixups", key, 0))
		if v > top_game_n:
			top_game_n = v
			top_game = key.substr(5)
	if top_game != "":
		lines.append("أصعب لعبة: %s (%d)" % [str(GAME_TITLES.get(top_game, top_game)), top_game_n])
	lines.append("آخر موضع: %s" % _position_title(str(_progress.get_value("resume", "last", ""))))
	var keys := _progress.get_section_keys("sessions")
	keys.sort()
	if keys.size() > 0:
		lines.append("")
		lines.append("سجل الجلسات:")
		var shown := mini(keys.size(), 10)
		if keys.size() > shown:
			lines.append("(آخر %d من %d جلسة)" % [shown, keys.size()])
		for i in range(keys.size() - 1, keys.size() - shown - 1, -1):
			var k: String = keys[i]
			var short_k := k
			if short_k.length() > 16:
				short_k = short_k.substr(0, 16)
			var parts := str(_progress.get_value("sessions", k, "0|0")).split("|")
			var mins := 0
			var gn := 0
			if parts.size() == 2:
				mins = int(parts[0])
				gn = int(parts[1])
			lines.append("• %s: %d دقيقة، %d ألعاب" % [short_k, mins, gn])
	return "\n".join(lines)


func _element_title(key: String) -> String:
	var parts := key.split("_")
	if parts.size() != 2:
		return key
	var w := int(parts[0].substr(1))
	var e := int(parts[1].substr(1))
	var els := Content.elements_for(w)
	if e >= 1 and e <= els.size():
		return "%s (%s)" % [els[e - 1]["label"], Content.world_of(w)["title"]]
	return key


# ============ الوالدان: الاسم والرمز والملخص والنسخ الاحتياطي ============

func _parent_settings(box: VBoxContainer) -> void:
	# اسم الطفلة
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	box.add_child(name_row)
	name_row.add_child(Ui.label("اسم الطفلة", 16))
	var name_edit := LineEdit.new()
	name_edit.text = Ui.child_name
	name_edit.placeholder_text = "مثال: سارة"
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_edit.add_theme_font_override("font", Ui.font())
	name_edit.add_theme_font_size_override("font_size", 16)
	name_edit.add_theme_color_override("font_color", Ui.INK)
	name_edit.add_theme_color_override("caret_color", Ui.INK)
	name_edit.add_theme_color_override("font_placeholder_color", Color("B3ABA0"))
	name_row.add_child(name_edit)
	name_edit.max_length = 12
	var save_name := func() -> void:
		_progress.set_value("child", "name", Ui.child_name)
		_save_progress()
	name_edit.text_changed.connect(func(t: String) -> void:
		Ui.child_name = t.strip_edges()
	)
	name_edit.focus_exited.connect(save_name)
	name_edit.text_submitted.connect(func(_t: String) -> void: save_name.call())

	# رمز الوالدين
	var pin_row := HBoxContainer.new()
	pin_row.add_theme_constant_override("separation", 8)
	box.add_child(pin_row)
	if _load_failed:
		var warn := Ui.label("تعذّرت استعادة التقدّم السابق — بدأ التطبيق من جديد", 14, Ui.CORAL)
		warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(warn)
	var pin_label := Ui.label("رمز الوالدين (4 أرقام)", 16)
	pin_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pin_row.add_child(pin_label)
	var change_pin := Ui.button("تغيير الرمز", Color("EFE8DE"), Ui.INK_SOFT, 15)
	pin_row.add_child(change_pin)
	change_pin.pressed.connect(func() -> void:
		var first := [""]
		_pin_pad("أدخلي الرمز الجديد", func(code: String) -> bool:
			first[0] = code
			_pin_pad.call_deferred("أعيدي الرمز الجديد", func(again: String) -> bool:
				if again != first[0]:
					Ui.say("الرمزان مختلفان")
					return false
				_set_pin(again)
				Ui.say("تم تغيير الرمز")
				_toast("تم تغيير الرمز")
				return true
			)
			return true
		)
	)

	# الملخص
	var summary := Ui.label(_summary_text(), 15, Ui.INK_SOFT)
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(summary)

	var copy_sum := Ui.button("نسخ الملخص", Ui.LILAC, Color.WHITE, 16)
	_full_width_button(box, copy_sum)
	copy_sum.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(_summary_text())
		Ui.sfx(self, "sparkle")
		_toast("تم النسخ")
	)
	var export_b := Ui.button("تصدير التقدّم", Ui.SKY, Color.WHITE, 16)
	_full_width_button(box, export_b)
	export_b.pressed.connect(_export_progress)
	var import_b := Ui.button("استيراد التقدّم", Color("EFE8DE"), Ui.INK_SOFT, 16)
	_full_width_button(box, import_b)
	import_b.pressed.connect(_import_progress)
	var file_save := Ui.button("حفظ التقدّم في ملف", Ui.SKY, Color.WHITE, 15)
	_full_width_button(box, file_save)
	file_save.pressed.connect(func() -> void:
		var f := FileAccess.open("user://backup.json", FileAccess.WRITE)
		if f == null:
			_toast("تعذّر إنشاء الملف")
			return
		f.store_string(JSON.stringify(_progress_dict(), "  "))
		f.close()
		DisplayServer.clipboard_set("user://backup.json")
		_toast("حُفظ في user://backup.json")
	)
	var file_open := Ui.button("فتح التقدّم من ملف", Color("EFE8DE"), Ui.INK_SOFT, 15)
	_full_width_button(box, file_open)
	file_open.pressed.connect(_open_progress_file)
	var stats_b := Ui.button("إعادة تعيين الإحصاءات", Color("EFE8DE"), Ui.INK_SOFT, 16)
	_full_width_button(box, stats_b)
	_confirm(stats_b, _reset_stats)
	var settings_b := Ui.button("إعادة تعيين الإعدادات فقط", Color("EFE8DE"), Ui.INK_SOFT, 16)
	_full_width_button(box, settings_b)
	_confirm(settings_b, _reset_settings)

	var last_export := str(_progress.get_value("backup", "last_export", ""))
	var last_import := str(_progress.get_value("backup", "last_import", ""))
	if last_export == "" and last_import == "":
		box.add_child(Ui.label("لا نسخة احتياطية بعد", 13, Ui.INK_SOFT))
	else:
		if last_export != "":
			var l1 := Ui.label("آخر تصدير: %s" % last_export, 13, Ui.INK_SOFT)
			l1.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			box.add_child(l1)
		if last_import != "":
			var l2 := Ui.label("آخر استيراد: %s" % last_import, 13, Ui.INK_SOFT)
			l2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			box.add_child(l2)


## زر نص + أيقونة توضيحية بجانبه
func _icon_button(text: String, icon: String, color: Color, text_color: Color, font_size: int = 20) -> Button:
	var b := Ui.button("", color, text_color, font_size)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(center)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(h)
	var ic := DrawnIcon.new(icon, text_color, float(font_size))
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	h.add_child(Ui.label(text, font_size, text_color))
	return b


## يعيد المستوى من أول لعبة دون المساس بنجمته
func _replay_level() -> void:
	_close_pause()
	_progress.erase_section_key("resume", "w%d_l%d" % [_world, _level + 1])
	_save_progress()
	_start_level(_world, _level)


func _full_width_button(box: VBoxContainer, b: Button) -> void:
	b.custom_minimum_size = Vector2(200, 40)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(b)


## شاشة التشخيص: أسطر النطق التقنية منفصلة عن ملخص الوالدين
func _diag_settings(box: VBoxContainer) -> void:
	var txt := Ui.label(Ui.diag_report(), 14, Ui.INK_SOFT)
	txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	txt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(txt)
	var copy := Ui.button("نسخ التشخيص", Color("EFE8DE"), Ui.INK_SOFT, 14)
	_full_width_button(box, copy)
	copy.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(Ui.diag_report())
		_toast("تم النسخ")
	)
	var clear := Ui.button("امسحي سجل التشخيص", Color("EFE8DE"), Ui.INK_SOFT, 14)
	_full_width_button(box, clear)
	clear.pressed.connect(func() -> void:
		Ui.clear_diag()
		_show_settings(true)
	)


## تأكيد بضغطة ثانية للإجراءات المدمّرة
func _confirm(button: Button, action: Callable) -> void:
	button.pressed.connect(func() -> void:
		var until := int(button.get_meta("armed_until", 0))
		if until != 0 and Time.get_ticks_msec() < until:
			button.set_meta("armed_until", 0)
			action.call()
			return
		button.set_meta("armed_until", Time.get_ticks_msec() + 3000)
		var old := button.text
		button.text = "متأكد؟ اضغط مرة أخرى"
		get_tree().create_timer(3.0).timeout.connect(func() -> void:
			if not is_instance_valid(button):
				return
			if int(button.get_meta("armed_until", 0)) != 0 and Time.get_ticks_msec() >= int(button.get_meta("armed_until", 0)):
				button.set_meta("armed_until", 0)
				button.text = old
		)
	)


func _reset_stats() -> void:
	for section in ["stats", "mixups", "sessions"]:
		_progress.erase_section(section)
	# يصفّر عدّادات الجلسة الحالية أيضًا حتى لا تعود الأرقام القديمة
	_session_secs = 0
	_session_games = 0
	_save_progress()
	_show_settings(true)


func _reset_settings() -> void:
	for section in ["settings", "games", "child", "limit"]:
		_progress.erase_section(section)
	Ui.speech_volume = 90
	Ui.sfx_volume = 1.0
	Ui.speech_rate = 1.0
	Ui.child_name = ""
	Ui.voice_choice = ""
	Ui.repeat_speech = false
	_save_progress()
	_show_settings(true)


# ============ حد اللعب اليومي ============

# ============ رمز الوالدين ============

func _pin_hash() -> String:
	return str(_progress.get_value("parent", "pin_hash", ""))


func _pin_ok(code: String) -> bool:
	var h := _pin_hash()
	return h == "" or code.sha256_text() == h


func _set_pin(code: String) -> void:
	if code == "":
		_progress.erase_section_key("parent", "pin_hash")
	else:
		_progress.set_value("parent", "pin_hash", code.sha256_text())
	_save_progress()


## يهاجر الرمز القديم النصي ويتجاهل بصمة تالفة حتى لا تُقفل البوابة
func _migrate_pin() -> void:
	if _progress.has_section_key("parent", "pin"):
		var old := str(_progress.get_value("parent", "pin", ""))
		if old.length() == 4:
			_progress.set_value("parent", "pin_hash", old.sha256_text())
		_progress.erase_section_key("parent", "pin")
	var h := _pin_hash()
	if h != "":
		var ok := h.length() == 64
		for ch in h:
			if not "0123456789abcdef".contains(ch):
				ok = false
		if not ok:
			_progress.erase_section_key("parent", "pin_hash")
	_save_progress()


## يطلب الرمز ثم ينفّذ ما بعد النجاح (في كل محاولة فتح)
func _ask_pin(on_ok: Callable) -> void:
	# بلا رمز مضبوط لا يوجد ما يُقفل
	if _pin_hash() == "":
		on_ok.call()
		return
	_pin_pad("للوالدين فقط", func(code: String) -> bool:
		if _pin_ok(code):
			on_ok.call()
			return true
		return false
	, true)


## لوحة أرقام من 4 خانات؛ check تعيد true إن كان الرمز مقبولًا
func _pin_pad(title: String, check: Callable, allow_forgot: bool = false) -> void:
	if _pin_layer != null and is_instance_valid(_pin_layer):
		return
	var overlay := Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.layout_direction = Control.LAYOUT_DIRECTION_RTL
	var dim := ColorRect.new()
	dim.color = Color(0.24, 0.22, 0.2, 0.4)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(center)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Ui.flat(Color.WHITE, 28))
	center.add_child(card)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	card.add_child(margin)
	# بطاقة أفقية: العنوان والخانات يمينًا واللوحة يسارًا حتى تناسب 360
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	margin.add_child(row)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	col.custom_minimum_size = Vector2(200, 0)
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(col)
	col.add_child(Ui.label(title, 20))
	var dots_row := HBoxContainer.new()
	dots_row.alignment = BoxContainer.ALIGNMENT_CENTER
	dots_row.add_theme_constant_override("separation", 10)
	col.add_child(dots_row)
	var dots: Array = []
	for i in 4:
		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(16, 16)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.add_theme_stylebox_override("panel", Ui.flat(Color("EFE8DE"), 8))
		dots_row.add_child(dot)
		dots.append(dot)
	var code := [""]
	var attempts := [0]
	var locked := [false]
	var keys: Array = []
	var lock_label := Ui.label("", 13, Ui.CORAL)
	col.add_child(lock_label)
	var refresh := func() -> void:
		for i in 4:
			var on: bool = i < str(code[0]).length()
			(dots[i] as Panel).add_theme_stylebox_override("panel", Ui.flat(Ui.SKY if on else Color("EFE8DE"), 8))
	var press := func(d: String) -> void:
		if locked[0] or str(code[0]).length() >= 4:
			return
		code[0] = str(code[0]) + d
		refresh.call()
		if str(code[0]).length() == 4:
			var ok: bool = bool(check.call(str(code[0])))
			if ok:
				_finish_pin()
			else:
				code[0] = ""
				refresh.call()
				var tw := dots_row.create_tween()
				tw.tween_property(dots_row, "modulate", Color(1.0, 0.55, 0.55), 0.1)
				tw.tween_property(dots_row, "modulate", Color.WHITE, 0.25)
				# تأخير بعد كل خمس محاولات خاطئة
				attempts[0] += 1
				if attempts[0] >= 5:
					attempts[0] = 0
					locked[0] = true
					for k in keys:
						if is_instance_valid(k):
							(k as Button).disabled = true
					var left := [10]
					lock_label.text = "انتظري %d ثانية" % left[0]
					var lt := Timer.new()
					lt.wait_time = 1.0
					overlay.add_child(lt)
					lt.timeout.connect(func() -> void:
						left[0] -= 1
						if left[0] <= 0:
							lt.stop()
							locked[0] = false
							lock_label.text = ""
							for k in keys:
								if is_instance_valid(k):
									(k as Button).disabled = false
						else:
							lock_label.text = "انتظري %d ثانية" % left[0]
					)
					lt.start()
	overlay.set_meta("press", press)
	var grid := GridContainer.new()
	grid.columns = 3
	# لوحة الأرقام تبقى بترتيبها اللاتيني 1-9
	grid.layout_direction = Control.LAYOUT_DIRECTION_LTR
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(grid)
	for k in range(1, 10):
		var key := Ui.button(str(k), Color("F6F0E8"), Ui.INK, 20)
		key.custom_minimum_size = Vector2(62, 42)
		grid.add_child(key)
		keys.append(key)
		var digit := str(k)
		key.pressed.connect(func() -> void: press.call(digit))
	var clear := Ui.button("مسح", Color("F6F0E8"), Ui.INK_SOFT, 14)
	clear.custom_minimum_size = Vector2(62, 42)
	grid.add_child(clear)
	clear.pressed.connect(func() -> void:
		code[0] = ""
		refresh.call()
	)
	var zero := Ui.button("0", Color("F6F0E8"), Ui.INK, 20)
	zero.custom_minimum_size = Vector2(62, 42)
	grid.add_child(zero)
	zero.pressed.connect(func() -> void: press.call("0"))
	var del := Ui.button("حذف", Color("F6F0E8"), Ui.INK_SOFT, 14)
	del.custom_minimum_size = Vector2(62, 42)
	grid.add_child(del)
	var del_fn := func() -> void:
		var s := str(code[0])
		if s.length() > 0:
			code[0] = s.substr(0, s.length() - 1)
			refresh.call()
	del.pressed.connect(del_fn)
	overlay.set_meta("del", del_fn)
	var cancel := Ui.button("إلغاء", Color("EFE8DE"), Ui.INK_SOFT, 15)
	cancel.custom_minimum_size = Vector2(196, 36)
	cancel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(cancel)
	cancel.pressed.connect(_finish_pin)
	if allow_forgot:
		var forgot := Ui.button("نسيت الرمز؟", Color.WHITE, Ui.INK_SOFT, 13)
		forgot.custom_minimum_size = Vector2(196, 28)
		forgot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(forgot)
		var forgot_hold := Timer.new()
		forgot_hold.one_shot = true
		forgot_hold.wait_time = 3.0
		forgot.add_child(forgot_hold)
		forgot.button_down.connect(func() -> void:
			forgot.text = "استمري بالضغط…"
			forgot_hold.start()
		)
		forgot.button_up.connect(func() -> void:
			forgot.text = "نسيت الرمز؟"
			forgot_hold.stop()
		)
		forgot_hold.timeout.connect(func() -> void:
			_set_pin("")
			Ui.say("أُزيل الرمز")
			_finish_pin()
		)
	add_child(overlay)
	_pin_layer = overlay
	Ui.spring_buttons(overlay)
	Ui.pop_in.call_deferred(card, 0.3, 0.8)


func _finish_pin() -> void:
	if _pin_layer != null and is_instance_valid(_pin_layer):
		_pin_layer.queue_free()
	_pin_layer = null


func _position_title(s: String) -> String:
	if s == "":
		return "البداية"
	var parts := s.split("_")
	if parts.size() != 2:
		return s
	var w := int(parts[0].substr(1))
	var l := int(parts[1].substr(1))
	if w < 1 or w > Content.WORLDS.size():
		return s
	return "%s — المستوى %d" % [Content.world_of(w)["title"], l]
