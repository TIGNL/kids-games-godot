class_name Games
extends RefCounted

## الألعاب السبع — مطابقة لنسخة Compose الأصلية.
## القياسات بوحدات ≈ dp (الشاشة الأفقية 640×360).

const CUP_COLOR := Color("FFB74D")
const CUP_RIM := Color("FFA726")


## كأس زجاجي شفاف: تعبئة متدرّجة + حافة علوية + لمعة (كما في الأصل)
class CupView extends Control:
	var top_color := Color(1, 1, 1, 0.18)
	var bottom_color := Color(1, 1, 1, 0.06)
	var border_color := Color(1, 1, 1, 0.45)
	var strip_color := Color(1, 1, 1, 0.40)
	var edge_width := 3.0
	var corner_top := 56.0
	var corner_bottom := 14.0

	func _ready() -> void:
		resized.connect(queue_redraw)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 6.0 or h <= 6.0:
			return
		var inner := Rect2(Vector2(edge_width * 0.5, edge_width * 0.5), Vector2(w - edge_width, h - edge_width))
		var pts := _outline(inner)
		if pts.size() < 3:
			return
		var cols := PackedColorArray()
		for p in pts:
			cols.append(top_color.lerp(bottom_color, clampf(p.y / h, 0.0, 1.0)))
		draw_polygon(pts, cols)
		var border := _outline(inner)
		border.append(border[0])
		draw_polyline(border, border_color, edge_width, true)
		var rim_w: float = w * 0.86
		var rim := StyleBoxFlat.new()
		rim.bg_color = strip_color
		rim.corner_radius_top_left = 40
		rim.corner_radius_top_right = 40
		draw_style_box(rim, Rect2(Vector2((w - rim_w) * 0.5, 0.0), Vector2(rim_w, 16.0)))
		var gl := StyleBoxFlat.new()
		gl.bg_color = Color(1, 1, 1, 0.25)
		gl.set_corner_radius_all(5)
		draw_style_box(gl, Rect2(Vector2(20.0, h * 0.22), Vector2(10.0, h * 0.56)))

	func _outline(rect: Rect2) -> PackedVector2Array:
		var rt: float = minf(corner_top, minf(rect.size.x, rect.size.y) * 0.5)
		var rb: float = minf(corner_bottom, minf(rect.size.x, rect.size.y) * 0.5)
		var pts: Array = []
		_arc(pts, Vector2(rect.position.x + rt, rect.position.y + rt), rt, PI, PI * 1.5)
		_arc(pts, Vector2(rect.end.x - rt, rect.position.y + rt), rt, PI * 1.5, TAU)
		_arc(pts, Vector2(rect.end.x - rb, rect.end.y - rb), rb, 0.0, PI * 0.5)
		_arc(pts, Vector2(rect.position.x + rb, rect.end.y - rb), rb, PI * 0.5, PI)
		var out := PackedVector2Array()
		for p in pts:
			out.append(p)
		return out

	func _arc(pts: Array, center: Vector2, radius: float, from: float, to: float) -> void:
		for i in 9:
			var a: float = from + (to - from) * float(i) / 8.0
			pts.append(center + Vector2(cos(a), sin(a)) * radius)


## قصاصات الاحتفال: ألوانها مشتقة من لون العنصر، وقطعاها من شكله أو رمزه.
class ConfettiView extends Control:
	const GRAVITY := 820.0

	var pieces: Array = []
	var _t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	## الانطلاق من نقطة معيّنة حسب بيانات العنصر
	func burst(origin: Vector2, element: Dictionary) -> void:
		var base := Color.html(str(element.get("color", "FFFFFF")))
		var glyph := str(element.get("glyph", ""))
		var shape := str(element.get("kind", ""))
		var palette := _palette(base)
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		# أشكال القطع المتاحة، تُخلط في كل مرة حتى لا يتكرّر النمط نفسه
		var kinds: Array = ["strip", "dot"]
		if shape != "":
			kinds.append("shape")
		if glyph != "":
			kinds.append("glyph")
		for i in range(kinds.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var swap = kinds[i]
			kinds[i] = kinds[j]
			kinds[j] = swap
		for i in 7:
			var col: Color = palette[rng.randi_range(0, palette.size() - 1)]
			var kind: String = kinds[i % kinds.size()]
			var a := deg_to_rad(rng.randf_range(-172.0, -8.0))
			var piece := {
				"pos": origin + Vector2(rng.randf_range(-26.0, 26.0), rng.randf_range(-14.0, 14.0)),
				"vel": Vector2(cos(a), sin(a)) * rng.randf_range(190.0, 540.0),
				"rot": rng.randf_range(0.0, TAU),
				"spin": rng.randf_range(-11.0, 11.0),
				"col": col,
				"kind": kind,
				"shape": shape,
				"text": glyph,
				"fs": rng.randi_range(18, 30),
				"w": rng.randf_range(9.0, 16.0),
				"h": rng.randf_range(14.0, 26.0),
				"r": rng.randf_range(5.0, 10.0),
				"delay": rng.randf_range(0.0, 0.30),
			}
			# حساب الرسم الثابت مرة واحدة عند الانطلاق
			if kind == "shape":
				piece["pts"] = _shape_points(shape, float(piece["r"]) * 1.2)
			elif kind == "glyph":
				var gf := Ui.font()
				var gsz := gf.get_string_size(str(piece["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(piece["fs"]))
				piece["gx"] = gsz.x
				piece["gy"] = gsz.y
			pieces.append(piece)
		set_process(true)
		queue_redraw()

	## ألوان مشتقّة من لون العنصر: درجاته + لمسة فاتحة
	static func _palette(base: Color) -> Array:
		if base.r > 0.92 and base.g > 0.92 and base.b > 0.92:
			return [Color("D9D2C7"), Color("EFEBE4"), Color("FFFFFF"), Color("C8BFB1")]
		if base.r < 0.16 and base.g < 0.16 and base.b < 0.16:
			return [Color("212121"), Color("4A4A4A"), Color("6B6B6B"), Color("373737")]
		var out: Array = [base, base.lightened(0.3), base.darkened(0.25)]
		if base.get_luminance() < 0.72:
			out.append(Color.WHITE)
		return out

	func _process(delta: float) -> void:
		_t += delta
		# تستمر القصاصات بنوها الكامل حتى تهبط خارج الشاشة
		var limit := size.y + 80.0
		var alive := false
		for p in pieces:
			if _t < float(p["delay"]):
				alive = true
				continue
			var v: Vector2 = p["vel"]
			v.y += GRAVITY * delta
			v *= (1.0 - 1.1 * delta)
			p["vel"] = v
			var pos: Vector2 = p["pos"]
			pos += v * delta
			p["pos"] = pos
			p["rot"] = float(p["rot"]) + float(p["spin"]) * delta
			if pos.y < limit:
				alive = true
		queue_redraw()
		if not alive:
			set_process(false)
			queue_free()

	func _draw() -> void:
		for p in pieces:
			var col: Color = p["col"]
			var pos: Vector2 = p["pos"]
			var rot: float = p["rot"]
			match str(p["kind"]):
				"strip":
					draw_set_transform(pos, rot, Vector2.ONE)
					var sw: float = p["w"]
					var sh: float = p["h"]
					draw_rect(Rect2(Vector2(-sw * 0.5, -sh * 0.5), Vector2(sw, sh)), col, true)
				"dot":
					draw_set_transform(pos, rot, Vector2.ONE)
					draw_circle(Vector2.ZERO, float(p["r"]), col)
				"shape":
					draw_set_transform(pos, rot, Vector2.ONE)
					draw_colored_polygon(p["pts"], col)
				"glyph":
					draw_set_transform(pos, rot, Vector2.ONE)
					draw_string(Ui.font(), Vector2(-float(p["gx"]) * 0.5, float(p["gy"]) * 0.36), str(p["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(p["fs"]), col)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	## أشكال القطع الصغيرة (نفس أسماء Content.SHAPES)
	static func _shape_points(kind: String, r: float) -> PackedVector2Array:
		var pts: Array = []
		match kind:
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
			"hexagon":
				for i in 6:
					var t4 := -PI * 0.5 + i * TAU / 6.0
					pts.append(Vector2(cos(t4), sin(t4)) * r)
			"crescent":
				for i in 14:
					var t5 := deg_to_rad(50.0) + (i / 13.0) * deg_to_rad(260.0)
					pts.append(Vector2(cos(t5), sin(t5)) * r)
				for i in 14:
					var t6 := deg_to_rad(310.0) + (i / 13.0) * deg_to_rad(100.0)
					pts.append(Vector2(-r * 0.35, 0.0) + Vector2(cos(t6), sin(t6)) * (r * 0.9))
			"oval":
				for i in 18:
					var t7 := i * TAU / 18.0
					pts.append(Vector2(cos(t7), sin(t7) * 0.66) * r)
			_:
				for i in 16:
					var t8 := i * TAU / 16.0
					pts.append(Vector2(cos(t8), sin(t8)) * r)
		var out := PackedVector2Array()
		for q in pts:
			out.append(q)
		return out


static func make(game_id: String, world_id: int, element: Dictionary, on_done: Callable, on_mistake: Callable, fx: Control = null) -> Control:
	match game_id:
		"choose":
			return choose(world_id, element, on_done, on_mistake, fx)
		"drag":
			return drag(world_id, element, on_done, on_mistake, fx)
		"complete":
			return complete(world_id, element, on_done, on_mistake, fx)
		"balloons":
			return _floating_game(world_id, element, on_done, on_mistake, "balloon", fx)
		"bubbles":
			return _floating_game(world_id, element, on_done, on_mistake, "bubble", fx)
		"memory":
			return memory(world_id, element, on_done, on_mistake, fx)
		"count":
			return count(world_id, element, on_done, on_mistake, fx)
	return Control.new()


# ============ مساعدات ============

static func _column(sep: int = 14) -> VBoxContainer:
	var root := VBoxContainer.new()
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_theme_constant_override("separation", sep)
	return root


static func _later(node: Node, secs: float, cb: Callable) -> void:
	if node == null or not is_instance_valid(node):
		return
	if not node.is_inside_tree():
		node.tree_entered.connect(func() -> void: _start_timer(node, secs, cb), CONNECT_ONE_SHOT)
		return
	_start_timer(node, secs, cb)


static func _start_timer(node: Node, secs: float, cb: Callable) -> void:
	if not is_instance_valid(node) or not node.is_inside_tree():
		cb.call()
		return
	var t := Timer.new()
	t.one_shot = true
	t.wait_time = secs
	node.add_child(t)
	t.timeout.connect(t.queue_free)
	t.timeout.connect(cb)
	t.start()


static func _center_in(button: Button, content: Control) -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(center)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(content)


static func _style_tile(b: Button, tile_size: float) -> void:
	var r := int(tile_size * 0.22)
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(tile_size, tile_size)
	b.add_theme_stylebox_override("normal", Ui.flat(Color.WHITE, r, 2, Ui.LINE))
	b.add_theme_stylebox_override("hover", Ui.flat(Color.WHITE, r, 2, Ui.LINE))
	b.add_theme_stylebox_override("pressed", Ui.flat(Color("F6F0E8"), r, 2, Ui.LINE))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


static func _tile(element: Dictionary, tile_size: float) -> Button:
	var b := Button.new()
	_style_tile(b, tile_size)
	_center_in(b, Ui.element_view(element, tile_size * 0.62))
	return b


static func _mark_correct(b: Button) -> void:
	var r := int(b.custom_minimum_size.x * 0.22)
	b.add_theme_stylebox_override("normal", Ui.flat(Color("E8F7EC"), r, 3, Ui.MINT))
	b.add_theme_stylebox_override("hover", Ui.flat(Color("E8F7EC"), r, 3, Ui.MINT))
	b.add_theme_stylebox_override("pressed", Ui.flat(Color("E8F7EC"), r, 3, Ui.MINT))


## تلاشٍ محايد قصير بدل الوميض الأحمر (لا عقوبة ولا لون تحذيري)
static func _mark_wrong_flash(b: Button) -> void:
	var tw := b.create_tween()
	tw.tween_property(b, "modulate:a", 0.55, 0.12)
	tw.tween_property(b, "modulate:a", 1.0, 0.25)


## تلميح لطيف بدل العقوبة: تخفت المشتّتات وينبض الخيار الصحيح
static func _hint(correct: Control, others: Array = []) -> void:
	for o in others:
		var c := o as Control
		if c == null or not is_instance_valid(c) or c == correct:
			continue
		# إلغاء أي تخفيت سابق بدل تكدّس الحركات
		if c.has_meta("hint_dim"):
			var old = c.get_meta("hint_dim")
			if old is Tween and (old as Tween).is_valid():
				(old as Tween).kill()
		c.modulate.a = 1.0
		var dim := c.create_tween()
		c.set_meta("hint_dim", dim)
		dim.tween_property(c, "modulate:a", 0.35, 0.25)
		dim.tween_interval(1.1)
		dim.tween_property(c, "modulate:a", 1.0, 0.35)
	if correct == null or not is_instance_valid(correct):
		return
	if correct.has_meta("hint_pulse"):
		var oldp = correct.get_meta("hint_pulse")
		if oldp is Tween and (oldp as Tween).is_valid():
			(oldp as Tween).kill()
	correct.scale = Vector2.ONE
	correct.pivot_offset = correct.size * 0.5
	var pulse := correct.create_tween()
	correct.set_meta("hint_pulse", pulse)
	pulse.set_loops(2)
	pulse.tween_property(correct, "scale", Vector2(1.12, 1.12), 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pulse.tween_property(correct, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## قصاصات الاحتفال عند الإجابة الصحيحة — من نقطة ضغط اللاعب على الشاشة
static func _burst(fx: Control, global_pos: Vector2, element: Dictionary) -> void:
	if fx == null or not is_instance_valid(fx):
		return
	var cv := ConfettiView.new()
	fx.add_child(cv)
	cv.set_anchors_preset(Control.PRESET_FULL_RECT)
	cv.burst(global_pos - fx.global_position, element)


# ============ 1) اختر الصحيح — 4 خيارات في صف أفقي ============

static func choose(world_id: int, element: Dictionary, on_done: Callable, on_mistake: Callable, fx: Control = null) -> Control:
	Ui.say("اضغطي على %s" % element["label"])
	var root := _column(10)
	var prompt := Ui.label("أين %s؟" % element["label"], 22)
	root.add_child(prompt)
	Ui.speakable(prompt, "أين %s؟" % element["label"])
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	root.add_child(grid)
	var answered := [false]
	var wrong_lock := [false]
	var answer_label := Ui.label("", 18, Ui.INK_SOFT)
	var option_buttons: Array = []
	var correct_buttons: Array = []
	# عشوائية في كل محاولة: نفس العنصر لا يعيد نفس الترتيب
	var options := Content.options(world_id, element, 4, int(element["id"]) * 17 + 9)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in range(options.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = options[i]
		options[i] = options[j]
		options[j] = tmp
	for o in options:
		var opt: Dictionary = o
		var b := _tile(opt, 124)
		option_buttons.append(b)
		if int(opt["id"]) == int(element["id"]):
			correct_buttons.append(b)
		# نقطة اللمس الفعلية على الشاشة — منها تنطلق القصاصات
		var press_at := [Vector2(-1.0, -1.0)]
		b.gui_input.connect(func(ev: InputEvent) -> void:
			var touch := ev as InputEventScreenTouch
			if touch != null and touch.pressed:
				press_at[0] = b.get_global_transform() * touch.position
				return
			var mouse := ev as InputEventMouseButton
			if mouse != null and mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
				press_at[0] = b.get_global_transform() * mouse.position
		)
		b.pressed.connect(func() -> void:
			if answered[0] or wrong_lock[0]:
				return
			# تسمية الخيار المختار لجزء من الثانية
			answer_label.text = str(opt["label"])
			_later(b, 1.0, func() -> void:
				if is_instance_valid(answer_label) and answer_label.text == str(opt["label"]):
					answer_label.text = ""
			)
			if int(opt["id"]) == int(element["id"]):
				answered[0] = true
				_mark_correct(b)
				Ui.sfx(b, "sparkle")
				Ui.say(Content.success_line(world_id, element))
				var hit: Vector2 = press_at[0]
				if hit.x < 0.0 or hit.y < 0.0:
					hit = b.get_global_rect().get_center()
				_burst(fx, hit, element)
				for ob in option_buttons:
					var oc := ob as Control
					if oc != null and oc != b:
						var dtw := oc.create_tween()
						dtw.tween_property(oc, "modulate:a", 0.35, 0.2)
				_later(b, 0.8, on_done)
			else:
				Ui.say("هذه %s، أين %s؟" % [opt["label"], element["label"]])
				on_mistake.call()
				_mark_wrong_flash(b)
				var cb: Control = null
				if correct_buttons.size() > 0:
					cb = correct_buttons[0]
				_hint(cb, option_buttons)
				# محاولة واحدة لكل تلميح
				wrong_lock[0] = true
				_later(b, 1.9, func() -> void: wrong_lock[0] = false)
		)
		grid.add_child(b)
	root.add_child(answer_label)
	return root


# ============ 2) وضعها في مكانها (اسحبيها إلى الصندوق) ============

static func drag(world_id: int, element: Dictionary, on_done: Callable, on_mistake: Callable, fx: Control = null) -> Control:
	Ui.say("اسحبي %s إلى الصندوق" % element["label"])
	var item_color := Color.html(str(element["color"]))
	var border_color := item_color
	if item_color.r > 0.93 and item_color.g > 0.93 and item_color.b > 0.93:
		border_color = Color("D9D2C7")
	var root := _column(10)
	var prompt := Ui.label("اسحبي %s إلى الصندوق" % element["label"], 24)
	root.add_child(prompt)
	Ui.speakable(prompt, "اسحبي %s إلى الصندوق" % element["label"])

	var board := Control.new()
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(board)

	# صندوق الهدف: إطاره بلون العنصر المطلوب، والعنصر يظهر بداخله بشفافية 10%
	var target := Panel.new()
	target.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var target_normal := Ui.flat(Color.WHITE, 28, 3, border_color)
	var target_glow := Ui.flat(Color(1, 1, 1, 0.3), 28, 7, border_color)
	target.add_theme_stylebox_override("panel", target_normal)
	board.add_child(target)
	var target_center := CenterContainer.new()
	target_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	target_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	target.add_child(target_center)
	var silhouette := Ui.element_view(element, 92)
	silhouette.modulate = Color(1, 1, 1, 0.22)
	silhouette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	target_center.add_child(silhouette)

	# البلاطتان: العنصر الصحيح + مشتّت واحد
	var tiles: Array = Content.distractors(world_id, int(element["id"]), 1, int(element["id"]) * 31 + 3)
	tiles.append(element)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in range(tiles.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = tiles[i]
		tiles[i] = tiles[j]
		tiles[j] = tmp

	var state := {"locked": false, "dragging": false, "active": -1, "returning": -1, "glow": false}
	var home: Array = [Vector2.ZERO, Vector2.ZERO]
	var tile_nodes: Array = []
	var tile_contents: Array = []
	var correct_tiles: Array = []

	for ti in 2:
		var el: Dictionary = tiles[ti]
		var tile := Panel.new()
		tile.mouse_filter = Control.MOUSE_FILTER_STOP
		var sb := Ui.flat(Color.WHITE, 24)
		sb.shadow_color = Color(0, 0, 0, 0.12)
		sb.shadow_size = 6
		sb.shadow_offset = Vector2(0, 3)
		tile.add_theme_stylebox_override("panel", sb)
		var tc := CenterContainer.new()
		tc.set_anchors_preset(Control.PRESET_FULL_RECT)
		tc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(tc)
		var content := Ui.element_view(el, 92)
		tc.add_child(content)
		tile_contents.append(content)
		board.add_child(tile)
		tile_nodes.append(tile)
		if int(el["id"]) == int(element["id"]):
			correct_tiles.append(tile)

		var idx := ti
		var tile_element: Dictionary = el
		tile.gui_input.connect(func(ev: InputEvent) -> void:
			if state["locked"] or int(state["returning"]) == idx:
				return
			if ev is InputEventScreenTouch:
				var touch := ev as InputEventScreenTouch
				if touch.pressed:
					# إصبع ثانٍ لا يخطف البلاطة الأولى
					if bool(state["dragging"]):
						return
					state["dragging"] = true
					state["active"] = idx
					tile.move_to_front()
					Ui.hum(10)
					Ui.say(tile_element["label"])
					# كأنها تُرفع عن السطح: تكبير خفيف وظل أعمق
					tile.pivot_offset = tile.size * 0.5
					var lift := tile.create_tween()
					lift.tween_property(tile, "scale", Vector2(1.08, 1.08), 0.16)
					var up := Ui.flat(Color.WHITE, 24)
					up.shadow_color = Color(0, 0, 0, 0.22)
					up.shadow_size = 14
					up.shadow_offset = Vector2(0, 8)
					tile.add_theme_stylebox_override("panel", up)
				elif int(state["active"]) == idx:
					state["dragging"] = false
					state["active"] = -1
					var drop := tile.create_tween()
					drop.tween_property(tile, "scale", Vector2.ONE, 0.14)
					var down := Ui.flat(Color.WHITE, 24)
					down.shadow_color = Color(0, 0, 0, 0.12)
					down.shadow_size = 6
					down.shadow_offset = Vector2(0, 3)
					tile.add_theme_stylebox_override("panel", down)
					var cur := tile.get_global_rect().get_center()
					var tgt := target.get_global_rect().get_center()
					# حدّ لطيف للنجاح، وحدّ أضيق للحساب حتى لا تُلام الطفلة على إفلات بعيد
					var half_ok: float = target.size.x * 0.62
					var half_blame: float = target.size.x * 0.45
					var near: bool = absf(cur.x - tgt.x) < half_ok and absf(cur.y - tgt.y) < half_ok
					var inside: bool = absf(cur.x - tgt.x) < half_blame and absf(cur.y - tgt.y) < half_blame
					var right: bool = int(tile_element["id"]) == int(element["id"])
					if near and right:
						# مغناطيس سلس: تنطبق البلاطة على الخانة بحركة ناعمة كعودتها
						state["locked"] = true
						state["returning"] = idx
						silhouette.modulate = Color(1, 1, 1, 1)
						var tint := Color(item_color.r, item_color.g, item_color.b, 0.2)
						target.add_theme_stylebox_override("panel", Ui.flat(tint, 28, 3, border_color))
						Ui.sfx(tile, "sparkle")
						Ui.say(Content.success_line(world_id, element))
						_burst(fx, target.get_global_rect().get_center(), element)
						var dest := target.position + target.size * 0.5 - tile.size * 0.5
						var snap := tile.create_tween()
						snap.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
						snap.tween_property(tile, "position", dest, 0.42)
						snap.finished.connect(func() -> void:
							if int(state["returning"]) == idx:
								state["returning"] = -1
						)
						_later(tile, 0.80, on_done)
					else:
						state["glow"] = false
						target.add_theme_stylebox_override("panel", target_normal)
						var moved: float = tile.position.distance_to(home[idx])
						var blame: bool = inside or moved >= 60.0
						# عودة سلسة إلى المكان الأصلي بدل القفز
						state["returning"] = idx
						var tw := tile.create_tween()
						tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
						tw.tween_property(tile, "position", home[idx], 0.42)
						tw.finished.connect(func() -> void:
							if int(state["returning"]) == idx:
								state["returning"] = -1
							if blame:
								var ct: Control = null
								if correct_tiles.size() > 0:
									ct = correct_tiles[0]
								_hint(ct, [])
								Ui.say("أين %s؟" % element["label"])
								on_mistake.call()
						)
			elif ev is InputEventScreenDrag and state["dragging"] and int(state["active"]) == idx:
				tile.position += (ev as InputEventScreenDrag).relative
				# يتوهج إطار الهدف عند اقتراب البلاطة
				var cnow := tile.get_global_rect().get_center()
				var tnow := target.get_global_rect().get_center()
				var close: bool = absf(cnow.x - tnow.x) < target.size.x * 0.7 and absf(cnow.y - tnow.y) < target.size.x * 0.7
				if close != bool(state["glow"]):
					state["glow"] = close
					target.add_theme_stylebox_override("panel", target_glow if close else target_normal)
		)

	var layout := func() -> void:
		var w := board.size.x
		var h := board.size.y
		if w <= 0.0 or h <= 0.0:
			return
		# صف أفقي: الهدف ثم البلاطتان بجانبه (أوسع للّمس على الشاشة العرضية)
		var s: float = minf(h - 12.0, (w - 96.0) / 3.0)
		s = clampf(s, 72.0, 170.0)
		var gap: float = clampf((w - 3.0 * s) / 2.0, 12.0, 56.0)
		if 3.0 * s + 2.0 * gap > w:
			gap = maxf(8.0, (w - 3.0 * s) / 2.0)
		var start: float = maxf(0.0, (w - (3.0 * s + 2.0 * gap)) * 0.5)
		var ty: float = maxf(0.0, (h - s) * 0.5)
		target.position = Vector2(w - start - s, ty)
		target.size = Vector2(s, s)
		if is_instance_valid(silhouette):
			silhouette.pivot_offset = Vector2(46.0, 46.0)
			silhouette.scale = Vector2.ONE * clampf(s / 92.0, 0.55, 1.0)
		home[0] = Vector2(target.position.x - gap - s, ty)
		home[1] = Vector2(home[0].x - gap - s, ty)
		for i in 2:
			var t: Panel = tile_nodes[i]
			t.size = Vector2(s, s)
			var cont: Control = tile_contents[i]
			if is_instance_valid(cont):
				cont.pivot_offset = cont.size * 0.5
				cont.scale = Vector2.ONE * clampf(s / 92.0, 0.6, 1.15)
			if int(state["returning"]) == i:
				continue
			if bool(state["locked"]):
				continue
			if not (bool(state["dragging"]) and int(state["active"]) == i):
				t.position = home[i]
	board.resized.connect(layout)
	layout.call_deferred()

	root.add_child(Ui.label("اسحبيها إلى الصندوق", 18, Ui.INK_SOFT))
	return root


# ============ 3) أين اختفى؟ — الغميضة بالكؤوس الشفافة ============

static func complete(world_id: int, element: Dictionary, on_done: Callable, on_mistake: Callable, fx: Control = null) -> Control:
	Ui.say("أين %s؟ انظري جيداً" % element["label"])
	var root := _column(4)
	var prompt := Ui.label("انظري أين %s؟" % element["label"], 22)
	root.add_child(prompt)
	Ui.speakable(prompt, "انظري أين %s؟" % element["label"])

	# العرضة قبل التمويه: العنصر يمينًا والكؤوس يسارًا (تخطيط عرضي)
	var cup_h := 118.0
	var lift_y := -92.0
	var side_w := 124.0
	var stage := Control.new()
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(stage)

	# العرضة: يرى الطفل العنصر قبل التمويه ثم تختفي
	var top_holder := Control.new()
	top_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(top_holder)
	var top_center := CenterContainer.new()
	top_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	top_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_holder.add_child(top_center)
	var top_el := Ui.element_view(element, 92)
	Ui.speakable(top_el, element["label"])
	top_center.add_child(top_el)

	var arena := Control.new()
	arena.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(arena)

	# العنصر تحت الكأس الصحيح (كأس رقم 1) — يُرى من خلال الزجاج الشفاف
	var element_holder := Control.new()
	element_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arena.add_child(element_holder)
	var elem_center := CenterContainer.new()
	elem_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	elem_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	element_holder.add_child(elem_center)
	elem_center.add_child(Ui.element_view(element, 76))

	var cups: Array = []
	var visuals: Array = []
	for cup_id in 3:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		for key in ["normal", "hover", "pressed", "focus", "disabled"]:
			b.add_theme_stylebox_override(key, StyleBoxEmpty.new())
		var vis := CupView.new()
		vis.set_anchors_preset(Control.PRESET_FULL_RECT)
		vis.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vis.top_color = Color("FFD39B")
		vis.bottom_color = Color("FFB74D")
		vis.border_color = Color("F09A28")
		vis.strip_color = Color("FF9E33")
		b.add_child(vis)
		arena.add_child(b)
		cups.append(b)
		visuals.append(vis)

	var hint := Ui.label("حاولي مرة أخرى", 18, Ui.INK_SOFT)
	hint.visible = false
	root.add_child(hint)

	var st := {
		"arena": arena,
		"top_holder": top_holder,
		"prompt": prompt,
		"hint": hint,
		"element": element,
		"world": world_id,
		"slots": [0, 1, 2],
		"wrongs": [0],
		"shuffling": true,
		"revealed": -1,
		"cups": cups,
		"visuals": visuals,
		"element_holder": element_holder,
		"fx": fx,
		# وضع الكأس1 أثناء الرفع/الكشف — يقرأه layout حتى لا يقفز
		"cup1_y": [0.0],
		"cup1_rot": [0.0],
		"cup_h": cup_h,
		"lift_y": lift_y,
	}

	for cup_id in 3:
		var cid: int = cup_id
		var b: Button = cups[cup_id]
		b.pressed.connect(func() -> void:
			_shell_tap(cid, st, on_done, on_mistake)
		)

	var layout := func() -> void:
		if int(st["revealed"]) != -1:
			return
		var w: float = arena.size.x
		if w <= 0.0:
			return
		var slot_w: float = w / 3.0
		var slots: Array = st["slots"]
		var cy: Array = st["cup1_y"]
		var cr: Array = st["cup1_rot"]
		var ch: float = float(st["cup_h"])
		for cid2 in 3:
			var cb: Button = cups[cid2]
			var slot: int = slots.find(cid2)
			cb.size = Vector2(slot_w, ch)
			cb.pivot_offset = Vector2(slot_w * 0.5, ch * 0.5)
			var y := 0.0
			var rot := 0.0
			if cid2 == 1:
				y = float(cy[0])
				rot = float(cr[0])
			cb.position = Vector2(slot * slot_w, y)
			cb.rotation = rot
		var eslot: int = slots.find(1)
		element_holder.position = Vector2(eslot * slot_w, 0.0)
		element_holder.size = Vector2(slot_w, ch)

	# انزلاق الكؤوس إلى خاناتها الجديدة بحركة ناعمة — تُتبع بالعين أثناء الخلط
	var slide := func(dur: float) -> void:
		var w: float = arena.size.x
		if w <= 0.0:
			return
		var slot_w: float = w / 3.0
		var slots: Array = st["slots"]
		var cy: Array = st["cup1_y"]
		var cr: Array = st["cup1_rot"]
		cy[0] = 0.0
		cr[0] = 0.0
		for cid2 in 3:
			var cb: Button = cups[cid2]
			var dest := Vector2(slots.find(cid2) * slot_w, 0.0)
			var tw := cb.create_tween()
			tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
			tw.tween_property(cb, "position", dest, dur)
			tw.parallel().tween_property(cb, "rotation", 0.0, dur)
		var eslot: int = slots.find(1)
		var tw2 := element_holder.create_tween()
		tw2.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tw2.tween_property(element_holder, "position", Vector2(eslot * slot_w, 0.0), dur)

	st["slide"] = slide
	# تخطيط المسرح: العرضة يمينًا والكؤوس يسارًا مع مساحة رفع فوق الكؤوس
	var place_stage := func() -> void:
		var sw := stage.size.x
		var sh := stage.size.y
		if sw <= 4.0 or sh <= 4.0:
			return
		top_holder.position = Vector2(sw - side_w, 0.0)
		top_holder.size = Vector2(side_w, sh)
		var head := absf(lift_y)
		arena.position = Vector2(0.0, head)
		arena.size = Vector2(maxf(0.0, sw - side_w - 8.0), maxf(0.0, sh - head))
	stage.resized.connect(place_stage)
	arena.resized.connect(layout)
	place_stage.call_deferred()
	layout.call_deferred()
	_shell_run(st)
	return root


static func _shell_run(st: Dictionary) -> void:
	var arena: Control = st["arena"]
	if not arena.is_inside_tree():
		await arena.tree_entered
	if not is_instance_valid(arena):
		return
	var scene_tree := arena.get_tree()
	await scene_tree.create_timer(2.0, false).timeout
	if not is_instance_valid(arena):
		return

	# ١) تتلاشى العرضة العلوية — مكانها يبقى حتى لا تقفز الشاشة
	var top := st["top_holder"] as Control
	var fade := top.create_tween()
	fade.tween_property(top, "modulate", Color(1, 1, 1, 0.0), 0.40)

	var prompt: Label = st["prompt"]
	var element: Dictionary = st["element"]
	prompt.text = "أين %s؟" % element["label"]

	# ٢) يُرفع الكأس الذي تحته العنصر — ترى الطفل أي كوب يحمل الهدف
	var cup1: Button = st["cups"][1]
	var cy: Array = st["cup1_y"]
	var cr: Array = st["cup1_rot"]
	cy[0] = float(st["lift_y"])
	cr[0] = deg_to_rad(-8.0)
	var lift := cup1.create_tween()
	lift.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	lift.tween_property(cup1, "position", Vector2(cup1.position.x, float(st["lift_y"])), 0.45)
	lift.parallel().tween_property(cup1, "rotation", deg_to_rad(-8.0), 0.45)
	await scene_tree.create_timer(1.1, false).timeout
	if not is_instance_valid(arena):
		return

	# ٣) الخلط: تبادل الخانات مع انزلاق ناعم تُتبعه العين — لا قفز مفاجئ
	var slide: Callable = st["slide"]
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var slots: Array = st["slots"]
	for step in 5:
		var a := rng.randi_range(0, 2)
		var b := rng.randi_range(0, 2)
		while b == a:
			b = rng.randi_range(0, 2)
		var tmp = slots[a]
		slots[a] = slots[b]
		slots[b] = tmp
		slide.call(0.40)
		await scene_tree.create_timer(0.58, false).timeout
		if not is_instance_valid(arena):
			return
	st["shuffling"] = false


static func _shell_tap(cup_id: int, st: Dictionary, on_done: Callable, on_mistake: Callable) -> void:
	if st["shuffling"] or int(st["revealed"]) != -1:
		return
	var element: Dictionary = st["element"]
	var b: Button = st["cups"][cup_id]
	if cup_id == 1:
		st["revealed"] = cup_id
	var prompt: Label = st["prompt"]
	if cup_id != 1:
		on_mistake.call()
		(st["hint"] as Label).visible = true
		Ui.say("ليس هنا، حاولي مرة أخرى")
		st["wrongs"][0] = int(st["wrongs"][0]) + 1
		if int(st["wrongs"][0]) >= 2:
			_hint(st["cups"][1], [])
		b.modulate = Color(1.0, 0.82, 0.82)
		_later(b, 0.35, func() -> void:
			if is_instance_valid(b):
				b.modulate = Color.WHITE
		)
		return
	prompt.text = "هل هو هنا؟"
	(st["hint"] as Label).visible = false
	var vis: CupView = st["visuals"][cup_id]
	vis.border_color = Color("66BB6A")
	vis.edge_width = 4.0
	vis.queue_redraw()
	# رفع الكأس كاملاً ليظهر العنصر تحته بوضوح
	var cy: Array = st["cup1_y"]
	var cr: Array = st["cup1_rot"]
	cy[0] = float(st["lift_y"])
	cr[0] = deg_to_rad(-8.0)
	var reveal := b.create_tween()
	reveal.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	reveal.tween_property(b, "position", Vector2(b.position.x, float(st["lift_y"])), 0.45)
	reveal.parallel().tween_property(b, "rotation", deg_to_rad(-8.0), 0.45)
	Ui.sfx(b, "sparkle")
	var fxv: Control = st.get("fx", null)
	var eh: Control = st["element_holder"]
	_burst(fxv, eh.get_global_rect().get_center(), element)
	Ui.say(Content.success_line(int(st["world"]), element))
	_later(b, 0.85, on_done)


# ============ 4+5) البالونات وفقاعات الصابون ============

## بالون/فقاعة تطفو صاعدة من الأسفل وتتمايل، وتهرب عند ضغطها إن كانت خاطئة
class Floater extends Button:
	var speed := 42.0
	var sway_amp := 10.0
	var sway_speed := 1.5
	var phase := 0.0
	var base_x := 0.0
	var t := 0.0
	var age := 0.0
	var straight := false
	var on_gone: Callable = Callable()

	## هروب فوري بعد ضغطة خاطئة: سرعة قصوى ومسار مستقيم بلا تمايل
	func flee() -> void:
		speed = 340.0
		straight = true
		sway_amp = 0.0

	func _ready() -> void:
		set_process(true)

	func _process(delta: float) -> void:
		t += delta
		age += delta
		position.y -= speed * delta
		var max_x := maxf(0.0, get_parent_area_size().x - size.x)
		if straight:
			position.x = clampf(base_x, 0.0, max_x)
		else:
			position.x = clampf(base_x + sin(t * sway_speed + phase) * sway_amp, 0.0, max_x)
		# ظهور متدرّج عند دخوله من الأسفل واختفاء متدرّج عند القمة
		var a := clampf(age / 0.42, 0.0, 1.0)
		var above := position.y + size.y
		if above < 64.0:
			a = minf(a, clampf(above / 64.0, 0.0, 1.0))
		modulate.a = a
		if position.y < -size.y - 30.0:
			set_process(false)
			if on_gone.is_valid():
				on_gone.call()
			queue_free()


static func _floating_game(world_id: int, element: Dictionary, on_done: Callable, on_mistake: Callable, style: String, fx: Control = null) -> Control:
	var is_balloon := style == "balloon"
	var world := Content.world_of(world_id)
	var world_color := Content.world_color(world)
	var els := Content.elements_for(world_id)

	var root := _column(6)
	var prompt_text := "انقري بالونات %s" % element["label"] if is_balloon else "انقري فقاعات %s" % element["label"]
	Ui.say(prompt_text)
	# رأس أفقي: التعليمة والعدّاد في صف واحد لتوفير ارتفاع اللعب
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(header)
	var prompt := Ui.label(prompt_text, 22)
	prompt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(prompt)
	Ui.speakable(prompt, prompt_text)
	var counter := Ui.label("0 / 5", 26, world_color)
	counter.custom_minimum_size = Vector2(92, 0)
	header.add_child(counter)

	var box := Control.new()
	box.custom_minimum_size = Vector2(0, 120)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# تقصّ عند حدود الصندوق: يظهر البالون تدريجيًا من أسفله ويختفي عند أعلاه
	box.clip_contents = true
	root.add_child(box)

	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var popped := [0]
	var live: Array = []
	var done := [false]
	var spawn_timer := Timer.new()
	spawn_timer.wait_time = 0.9
	spawn_timer.autostart = true
	box.add_child(spawn_timer)

	var spawn := func() -> void:
		if done[0] or live.size() >= 9:
			return
		var el: Dictionary = _weighted_element(els, element, rng)
		# لا تخلو الشاشة من الهدف
		var has_target := false
		for lb in live:
			if is_instance_valid(lb) and int(lb.get_meta("element_id", -1)) == int(element["id"]):
				has_target = true
				break
		if not has_target:
			el = element
		var phase: float = rng.randf() * TAU
		var b := Floater.new()
		b.set_meta("element_id", int(el["id"]))
		b.focus_mode = Control.FOCUS_NONE
		for key in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(key, StyleBoxEmpty.new())
		b.phase = phase
		b.sway_amp = rng.randf_range(6.0, 14.0)
		b.sway_speed = rng.randf_range(1.0, 1.8)
		b.speed = rng.randf_range(70.0, 90.0)
		if is_balloon:
			b.custom_minimum_size = Vector2(78, 132)
			b.size = Vector2(78, 132)
			var visual := Control.new()
			visual.size = Vector2(78, 132)
			visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(visual)
			var body := Panel.new()
			body.size = Vector2(78, 92)
			body.mouse_filter = Control.MOUSE_FILTER_IGNORE
			body.add_theme_stylebox_override("panel", Ui.flat(Color(world_color.r, world_color.g, world_color.b, 0.92), 46, 4, Color(1, 1, 1, 0.75)))
			visual.add_child(body)
			var bc := CenterContainer.new()
			bc.set_anchors_preset(Control.PRESET_FULL_RECT)
			bc.mouse_filter = Control.MOUSE_FILTER_IGNORE
			body.add_child(bc)
			bc.add_child(Ui.element_view(el, 46))
			var hl := Ui.circle(Color(1, 1, 1, 0.5), 14)
			hl.position = Vector2(15, 15)
			body.add_child(hl)
			var knot := Panel.new()
			knot.position = Vector2(33.5, 92)
			knot.size = Vector2(11, 11)
			knot.rotation = deg_to_rad(45.0)
			knot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			knot.add_theme_stylebox_override("panel", Ui.flat(world_color, 2))
			visual.add_child(knot)
			var string := ColorRect.new()
			string.position = Vector2(38, 102)
			string.size = Vector2(2, 30)
			string.color = Color(0.741, 0.722, 0.690, 0.7)
			string.mouse_filter = Control.MOUSE_FILTER_IGNORE
			visual.add_child(string)
		else:
			b.custom_minimum_size = Vector2(92, 92)
			b.size = Vector2(92, 92)
			var visual := Control.new()
			visual.size = Vector2(92, 92)
			visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(visual)
			var bubble := Panel.new()
			bubble.size = Vector2(92, 92)
			bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bubble.add_theme_stylebox_override("panel", Ui.flat(Color(0.702, 0.898, 0.988, 0.35), 46, 3, Color(1, 1, 1, 0.6)))
			visual.add_child(bubble)
			var bc := CenterContainer.new()
			bc.set_anchors_preset(Control.PRESET_FULL_RECT)
			bc.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bubble.add_child(bc)
			bc.add_child(Ui.element_view(el, 52))
			var hl1 := Ui.circle(Color(1, 1, 1, 0.55), 18)
			hl1.position = Vector2(20, 16)
			bubble.add_child(hl1)
			var hl2 := Ui.circle(Color(1, 1, 1, 0.40), 8)
			hl2.position = Vector2(42, 36)
			bubble.add_child(hl2)
		box.add_child(b)
		var w := box.size.x
		var h := box.size.y
		if w <= 0.0:
			w = 330.0
		if h <= 0.0:
			h = 200.0
		b.base_x = rng.randf_range(2.0, maxf(2.0, w - b.size.x - 2.0))
		b.position = Vector2(b.base_x, h)
		b.modulate.a = 0.0
		live.append(b)
		var is_right := int(el["id"]) == int(element["id"])
		b.on_gone = func() -> void: live.erase(b)
		b.pressed.connect(func() -> void:
			if done[0] or bool(b.get_meta("popped", false)):
				return
			if is_right:
				b.set_meta("popped", true)
				b.mouse_filter = Control.MOUSE_FILTER_IGNORE
				popped[0] += 1
				Ui.sfx(b, "pop", 1.0 if is_balloon else 1.35)
				_burst(fx, b.get_global_rect().get_center(), element)
				counter.text = "%d / 5" % popped[0]
				counter.add_theme_color_override("font_color", Color("4CAF50") if popped[0] >= 5 else world_color)
				live.erase(b)
				b.set_process(false)
				# أثر قصير قبل الإخفاء
				var vis: Control = b.get_child(0)
				var pop_tw := vis.create_tween()
				pop_tw.tween_property(vis, "scale", vis.scale * 1.3, 0.12)
				pop_tw.parallel().tween_property(b, "modulate:a", 0.0, 0.18)
				pop_tw.tween_callback(func() -> void: b.queue_free())
				if popped[0] >= 5:
					done[0] = true
					spawn_timer.stop()
					Ui.say(Content.success_line(world_id, element))
					_later(box, 0.6, on_done)
			else:
				# خاطئ: لا تُفرقع، بل تهرب فورًا بسرعة قصوى في مسار مستقيم
				Ui.sfx(b, "pop", 0.6)
				Ui.say(str(el["label"]))
				on_mistake.call()
				b.flee()
		)
	spawn_timer.timeout.connect(spawn)
	# أول دفعة بعد معرفة الحجم الحقيقي للصندوق
	var seeded := [false]
	var seed_spawn := func() -> void:
		if seeded[0]:
			return
		seeded[0] = true
		spawn.call()
		spawn.call()
	if box.size.x > 0.0:
		seed_spawn.call()
	box.resized.connect(seed_spawn)
	return root


## اختيار عنصر لبالون: عنصر المستوى الحالي بنصف الظهور، والبقية بالتساوي
static func _weighted_element(els: Array, element: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var others: Array = []
	for e in els:
		if int(e["id"]) != int(element["id"]):
			others.append(e)
	if others.is_empty():
		return element
	if rng.randf() < 0.5:
		return element
	return others[rng.randi_range(0, others.size() - 1)]


# ============ 6) ذاكرة البطاقات (معاينة سريعة) ============

static func memory(world_id: int, element: Dictionary, on_done: Callable, on_mistake: Callable, fx: Control = null) -> Control:
	var prompt_text := "انظري جيداً ثم ابحثي عن الزوج"
	Ui.say(prompt_text)
	var root := _column(8)
	var prompt := Ui.label("احفظي البطاقات", 22)
	prompt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(prompt)
	Ui.speakable_live(prompt, func() -> String: return prompt.text)

	# زوجان فقط
	var pairs := 2
	var total_cards := pairs * 2
	var extras: Array = Content.distractors(world_id, int(element["id"]), pairs - 1, randi())
	var cards: Array = [element, element]
	for e in extras:
		cards.append(e)
		cards.append(e)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in range(cards.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = cards[i]
		cards[i] = cards[j]
		cards[j] = tmp

	var card_size := 124.0 if total_cards == 4 else 92.0
	var face_size := 84.0 if total_cards == 4 else 64.0
	# شريط ينقص خلال ثواني المعاينة
	var preview_bar := ProgressBar.new()
	preview_bar.max_value = 2.4
	preview_bar.value = 2.4
	preview_bar.show_percentage = false
	preview_bar.custom_minimum_size = Vector2(160, 8)
	preview_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	preview_bar.add_theme_stylebox_override("background", Ui.flat(Color("EFE8DE"), 4))
	preview_bar.add_theme_stylebox_override("fill", Ui.flat(Color.html(str(element["color"])), 4))
	root.add_child(preview_bar)
	preview_bar.create_tween().tween_property(preview_bar, "value", 0.0, 2.4)
	var grid := GridContainer.new()
	# 4 بطاقات في صف أفقي واحد على الشاشة العرضية
	grid.columns = total_cards if total_cards == 4 else 3
	grid.add_theme_constant_override("h_separation", 14 if total_cards == 4 else 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	root.add_child(grid)

	var flipped: Array = []
	var matched: Array = []
	for i in total_cards:
		flipped.append(false)
		matched.append(false)
	var preview := [true]
	var busy := [true]
	var bgs: Array = []
	var centers: Array = []
	var card_buttons: Array = []

	var render := func(i: int) -> void:
		var is_face: bool = bool(preview[0]) or bool(flipped[i]) or bool(matched[i])
		var bg: Panel = bgs[i]
		var center: CenterContainer = centers[i]
		if bool(matched[i]):
			bg.add_theme_stylebox_override("panel", Ui.flat(Color("DFF5E4"), 24, 4, Color("66BB6A")))
		elif is_face:
			bg.add_theme_stylebox_override("panel", Ui.flat(Color.WHITE, 24, 2, Ui.LINE))
		else:
			bg.add_theme_stylebox_override("panel", Ui.flat(Color("FFE0B2"), 24, 2, Color("F0C891")))
		for c in center.get_children():
			center.remove_child(c)
			c.queue_free()
		if is_face:
			center.add_child(Ui.element_view(cards[i], face_size))
		else:
			center.add_child(DrawnIcon.new("star", Color("E8A23D"), 44.0))

	for ci in total_cards:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(card_size, card_size)
		for key in ["normal", "hover", "pressed", "focus", "disabled"]:
			b.add_theme_stylebox_override(key, StyleBoxEmpty.new())
		var bg := Panel.new()
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(bg)
		var center := CenterContainer.new()
		center.set_anchors_preset(Control.PRESET_FULL_RECT)
		center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(center)
		grid.add_child(b)
		bgs.append(bg)
		centers.append(center)
		card_buttons.append(b)

		var idx := ci
		b.pressed.connect(func() -> void:
			if bool(preview[0]) or bool(busy[0]) or bool(matched[idx]) or bool(flipped[idx]):
				return
			flipped[idx] = true
			render.call(idx)
			Ui.sfx(b, "pop", 1.3)
			var open: Array = []
			for k in total_cards:
				if bool(flipped[k]):
					open.append(k)
			if open.size() == 2:
				busy[0] = true
				var a: int = open[0]
				var c: int = open[1]
				var paired: bool = int(cards[a]["id"]) == int(cards[c]["id"])
				if paired:
					var pair_el: Dictionary = cards[a]
					var mid: Vector2 = (bgs[a].get_global_rect().get_center() + bgs[c].get_global_rect().get_center()) * 0.5
					_burst(fx, mid, pair_el)
				_later(b, 0.65, func() -> void:
					if paired:
						matched[a] = true
						matched[c] = true
						flipped[a] = false
						flipped[c] = false
						render.call(a)
						render.call(c)
						card_buttons[a].disabled = true
						card_buttons[c].disabled = true
						busy[0] = false
						Ui.sfx(b, "sparkle", 1.2)
						if int(cards[a]["id"]) == int(element["id"]):
							Ui.say(Content.success_line(world_id, element))
							on_done.call()
					else:
						flipped[a] = false
						flipped[c] = false
						render.call(a)
						render.call(c)
						busy[0] = false
						# تلميح لطيف: وميض على موقع الزوج الأنفع
						var mate := -1
						for k in total_cards:
							if k != a and int(cards[k]["id"]) == int(cards[a]["id"]):
								mate = k
						if mate >= 0 and bool(matched[mate]):
							mate = -1
						if mate < 0:
							for k in total_cards:
								if k != c and int(cards[k]["id"]) == int(cards[c]["id"]):
									mate = k
						if mate >= 0:
							_hint(card_buttons[mate], [])
						on_mistake.call()
				)
		)

	# زر سفلي يعيد كشف البطاقات لثوانٍ (بعد خلط غير المطابق)
	var again := Ui.button("أعيدي المعاينة", Color("EFE8DE"), Ui.INK_SOFT, 15)
	again.custom_minimum_size = Vector2(170, 36)
	again.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	again.visible = false
	root.add_child(again)
	again.pressed.connect(func() -> void:
		if bool(busy[0]) or bool(preview[0]):
			return
		var open_idx: Array = []
		for k in total_cards:
			if not bool(matched[k]):
				open_idx.append(k)
		var vals: Array = []
		for k in open_idx:
			vals.append(cards[k])
		var rng2 := RandomNumberGenerator.new()
		rng2.randomize()
		for i in range(vals.size() - 1, 0, -1):
			var j := rng2.randi_range(0, i)
			var tmp = vals[i]
			vals[i] = vals[j]
			vals[j] = tmp
		for k in open_idx.size():
			cards[open_idx[k]] = vals[k]
		for k in total_cards:
			flipped[k] = false
		preview[0] = true
		busy[0] = true
		preview_bar.value = 2.4
		preview_bar.create_tween().tween_property(preview_bar, "value", 0.0, 2.0)
		for k in total_cards:
			render.call(k)
		_later(again, 2.0, func() -> void:
			preview[0] = false
			busy[0] = false
			for k in total_cards:
				render.call(k)
		)
	)

	for ci in total_cards:
		render.call(ci)

	_later(grid, 2.4, func() -> void:
		preview[0] = false
		busy[0] = false
		again.visible = true
		for ci in total_cards:
			render.call(ci)
		prompt.text = "أين الزوج المطابق لـ %s؟" % element["label"]
		Ui.say(prompt.text)
	)
	return root


# ============ 7) عدّ واختر العدد ============

static func count(world_id: int, element: Dictionary, on_done: Callable, on_mistake: Callable, fx: Control = null) -> Control:
	Ui.say("عُدي واحدة واحدة")
	var count_n: int = int(element["id"]) if world_id == 3 else ((int(element["id"]) * 7) % 9) + 2
	var root := _column(4)
	var prompt := Ui.label("كم عددهم؟", 22)
	root.add_child(prompt)
	Ui.speakable(prompt, "كم عددهم؟")

	var rows_box := VBoxContainer.new()
	rows_box.alignment = BoxContainer.ALIGNMENT_CENTER
	rows_box.add_theme_constant_override("separation", 8)
	rows_box.custom_minimum_size = Vector2(330, 0)
	rows_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rows_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(rows_box)

	var tapped: Array = []
	var show_options_box: Array = []
	var all_done := [false]
	# قفل مشترك: بعد الإجابة الصحيحة لا يُحسب أي ضغط خاطئ آخر
	var solved := [false]
	var correct_opts: Array = []

	for row_start in range(0, count_n, 5):
		var row := HBoxContainer.new()
		# 6 عناصر فأكثر: الصف الثاني يبدأ من اليسار مثل بداية الصف الأول
		row.alignment = BoxContainer.ALIGNMENT_BEGIN if count_n > 5 else BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rows_box.add_child(row)
		var row_end: int = mini(row_start + 5, count_n)
		for idx in range(row_start, row_end):
			var cell := Control.new()
			cell.custom_minimum_size = Vector2(56, 56)
			cell.size = Vector2(56, 56)
			cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(cell)

			var b := Button.new()
			b.focus_mode = Control.FOCUS_NONE
			b.set_anchors_preset(Control.PRESET_FULL_RECT)
			b.add_theme_stylebox_override("normal", Ui.flat(Color.WHITE, 14))
			b.add_theme_stylebox_override("hover", Ui.flat(Color.WHITE, 14))
			b.add_theme_stylebox_override("pressed", Ui.flat(Color("F6F0E8"), 14))
			b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
			cell.add_child(b)

			var center := CenterContainer.new()
			center.set_anchors_preset(Control.PRESET_FULL_RECT)
			center.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(center)
			if world_id == 3:
				# في عالم الأرقام: الأشياء المعدودة دوائر ملوّنة بلون الرقم
				center.add_child(Ui.circle(Color.html(str(element["color"])), 44))
			else:
				center.add_child(Ui.element_view(element, 44))

			var badge := Panel.new()
			badge.position = Vector2(34, 0)
			badge.size = Vector2(22, 22)
			badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			badge.add_theme_stylebox_override("panel", Ui.flat(Color("66BB6A"), 11))
			badge.visible = false
			var badge_label := Ui.label("", 12, Color.WHITE)
			badge_label.set_anchors_preset(Control.PRESET_FULL_RECT)
			badge.add_child(badge_label)
			cell.add_child(badge)

			var item_idx: int = idx
			b.pressed.connect(func() -> void:
				if item_idx in tapped:
					return
				tapped.append(item_idx)
				var green := Ui.flat(Color("E8F7EC"), 14)
				b.add_theme_stylebox_override("normal", green)
				b.add_theme_stylebox_override("hover", green)
				b.add_theme_stylebox_override("pressed", green)
				badge.visible = true
				badge_label.text = str(tapped.size())
				Ui.say(Content.NUMBER_NAMES[tapped.size() - 1])
				if tapped.size() >= count_n and not all_done[0]:
					all_done[0] = true
					show_options_box[0].call()
			)

	# المنطقة السفلية: تلميح ثم خيارا الرقمين
	var bottom := CenterContainer.new()
	bottom.custom_minimum_size = Vector2(0, 116)
	bottom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bottom)
	var stack := VBoxContainer.new()
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", 4)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(stack)
	var tap_hint := Ui.label("انقري على كل واحدة لتحدّيها", 18, Ui.INK_SOFT)
	stack.add_child(tap_hint)
	var options_row := HBoxContainer.new()
	options_row.alignment = BoxContainer.ALIGNMENT_CENTER
	options_row.add_theme_constant_override("separation", 14)
	options_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	options_row.visible = false
	stack.add_child(options_row)
	var wrong_label := Ui.label("عُديها مرة أخرى", 18, Ui.INK_SOFT)
	wrong_label.visible = false
	stack.add_child(wrong_label)

	var pool: Array = []
	for k in range(1, 11):
		if k != count_n:
			pool.append(k)
	var rng_w := RandomNumberGenerator.new()
	rng_w.randomize()
	var wrong_one: int = int(pool[rng_w.randi_range(0, pool.size() - 1)])
	var opts: Array = [count_n, wrong_one]
	var rng_o := RandomNumberGenerator.new()
	rng_o.randomize()
	if rng_o.randi_range(0, 1) == 1:
		opts = [wrong_one, count_n]

	var show_options := func() -> void:
		prompt.text = "اختر العدد من بين الرقمين"
		tap_hint.visible = false
		options_row.visible = true
		for o in opts:
			var val: int = int(o)
			var ob := Button.new()
			ob.focus_mode = Control.FOCUS_NONE
			ob.custom_minimum_size = Vector2(168, 94)
			var sb := Ui.flat(Color.WHITE, 22)
			sb.shadow_color = Color(0, 0, 0, 0.10)
			sb.shadow_size = 5
			sb.shadow_offset = Vector2(0, 3)
			ob.add_theme_stylebox_override("normal", sb)
			ob.add_theme_stylebox_override("hover", Ui.flat(Color("FFFBF4"), 22))
			ob.add_theme_stylebox_override("pressed", Ui.flat(Color("F6F0E8"), 22))
			ob.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
			_center_in(ob, Ui.label(str(val), 46, Ui.INK_SOFT))
			if val == count_n:
				correct_opts.append(ob)
			var opt_answered := [false]
			# نقطة اللمس الفعلية على الشاشة — منها تنطلق القصاصات
			var press_at := [Vector2(-1.0, -1.0)]
			ob.gui_input.connect(func(ev: InputEvent) -> void:
				var touch := ev as InputEventScreenTouch
				if touch != null and touch.pressed:
					press_at[0] = ob.get_global_transform() * touch.position
					return
				var mouse := ev as InputEventMouseButton
				if mouse != null and mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
					press_at[0] = ob.get_global_transform() * mouse.position
			)
			ob.pressed.connect(func() -> void:
				if solved[0] or opt_answered[0]:
					return
				if val == count_n:
					solved[0] = true
					opt_answered[0] = true
					wrong_label.visible = false
					Ui.sfx(ob, "sparkle")
					Ui.say(Content.success_line(world_id, element))
					var hit: Vector2 = press_at[0]
					if hit.x < 0.0 or hit.y < 0.0:
						hit = ob.get_global_rect().get_center()
					_burst(fx, hit, element)
					_later(ob, 0.35, on_done)
				else:
					Ui.say(Content.NUMBER_NAMES[val - 1])
					on_mistake.call()
					wrong_label.visible = true
					_mark_wrong_flash(ob)
					var co: Control = null
					if correct_opts.size() > 0:
						co = correct_opts[0]
					_hint(co, [])
					# محاولة واحدة لكل تلميح
					opt_answered[0] = true
					_later(ob, 1.9, func() -> void: opt_answered[0] = false)
			)
			options_row.add_child(ob)
	show_options_box.append(show_options)
	return root
