class_name Games
extends RefCounted

## الألعاب السبع — مطابقة لنسخة Compose الأصلية.
## القياسات بوحدات ≈ dp (الشاشة 360×640).

const CUP_COLOR := Color("FFB74D")
const CUP_RIM := Color("FFA726")
const FIVE := 5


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
		var limit := maxf(size.y, 640.0) + 40.0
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
					draw_colored_polygon(_shape_points(str(p["shape"]), float(p["r"]) * 1.2), col)
				"glyph":
					draw_set_transform(pos, rot, Vector2.ONE)
					var gf := Ui.font()
					var gtext := str(p["text"])
					var gfs := int(p["fs"])
					var gsz := gf.get_string_size(gtext, HORIZONTAL_ALIGNMENT_LEFT, -1, gfs)
					draw_string(gf, Vector2(-gsz.x * 0.5, gsz.y * 0.36), gtext, HORIZONTAL_ALIGNMENT_LEFT, -1, gfs, col)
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
		"scene":
			return scene(world_id, element, on_done, on_mistake, fx)
		"choose":
			return choose(world_id, element, on_done, on_mistake)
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


static func _tile_number(n: int, tile_size: float) -> Button:
	var b := Button.new()
	_style_tile(b, tile_size)
	var l := Ui.label(str(n), int(tile_size * 0.55), Ui.INK_SOFT)
	_center_in(b, l)
	return b


static func _mark_correct(b: Button) -> void:
	var r := int(b.custom_minimum_size.x * 0.22)
	b.add_theme_stylebox_override("normal", Ui.flat(Color("E8F7EC"), r, 3, Ui.MINT))
	b.add_theme_stylebox_override("hover", Ui.flat(Color("E8F7EC"), r, 3, Ui.MINT))
	b.add_theme_stylebox_override("pressed", Ui.flat(Color("E8F7EC"), r, 3, Ui.MINT))


static func _mark_wrong_flash(b: Button) -> void:
	b.modulate = Color(1.0, 0.82, 0.82)
	_later(b, 0.35, func() -> void:
		if is_instance_valid(b):
			b.modulate = Color.WHITE
	)


## قصاصات الاحتفال عند الإجابة الصحيحة — من نقطة ضغط اللاعب على الشاشة
static func _burst(fx: Control, global_pos: Vector2, element: Dictionary) -> void:
	if fx == null or not is_instance_valid(fx):
		return
	var cv := ConfettiView.new()
	fx.add_child(cv)
	cv.set_anchors_preset(Control.PRESET_FULL_RECT)
	cv.burst(global_pos - fx.global_position, element)


# ============ 1) اختر الصحيح — 4 خيارات (2×2) ============

static func choose(world_id: int, element: Dictionary, on_done: Callable, on_mistake: Callable, fx: Control = null) -> Control:
	Ui.say("اضغطي على %s" % element["label"])
	var root := _column(16)
	root.add_child(Ui.label("أين %s؟" % element["label"], 24))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	root.add_child(grid)
	var answered := [false]
	for o in Content.options(world_id, element, 4, int(element["id"]) * 17 + 9):
		var opt: Dictionary = o
		var b := _tile(opt, 124)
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
			if answered[0]:
				return
			Ui.say(opt["label"])
			if int(opt["id"]) == int(element["id"]):
				answered[0] = true
				_mark_correct(b)
				Ui.sfx(b, "sparkle")
				var hit: Vector2 = press_at[0]
				if hit.x < 0.0 or hit.y < 0.0:
					hit = b.get_global_rect().get_center()
				_burst(fx, hit, element)
				_later(b, 0.8, on_done)
			else:
				on_mistake.call()
				_mark_wrong_flash(b)
		)
		grid.add_child(b)
	return root


# ============ 2) وضعها في مكانها (اسحبيها إلى الصندوق) ============

static func drag(world_id: int, element: Dictionary, on_done: Callable, on_mistake: Callable, fx: Control = null) -> Control:
	Ui.say("اسحبي %s إلى الصندوق" % element["label"])
	var item_color := Color.html(str(element["color"]))
	var border_color := item_color
	if item_color.r > 0.93 and item_color.g > 0.93 and item_color.b > 0.93:
		border_color = Color("D9D2C7")
	var root := _column(10)
	root.add_child(Ui.label("اسحبي %s إلى الصندوق" % element["label"], 24))

	var board := Control.new()
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(board)

	# صندوق الهدف: إطاره بلون العنصر المطلوب، والعنصر يظهر بداخله بشفافية 10%
	var target := Panel.new()
	target.mouse_filter = Control.MOUSE_FILTER_IGNORE
	target.add_theme_stylebox_override("panel", Ui.flat(Color.WHITE, 28, 3, border_color))
	board.add_child(target)
	var target_center := CenterContainer.new()
	target_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	target_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	target.add_child(target_center)
	var silhouette := Ui.element_view(element, 92)
	silhouette.modulate = Color(1, 1, 1, 0.10)
	silhouette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	target_center.add_child(silhouette)

	# البلاطتان: العنصر الصحيح + مشتّت واحد
	var tiles: Array = Content.distractors(world_id, int(element["id"]), 1, int(element["id"]) * 31 + 3)
	tiles.append(element)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(element["id"]) * 7 + 13
	for i in range(tiles.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = tiles[i]
		tiles[i] = tiles[j]
		tiles[j] = tmp

	var state := {"locked": false, "dragging": false, "active": -1, "returning": -1}
	var home: Array = [Vector2.ZERO, Vector2.ZERO]
	var tile_nodes: Array = []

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
		tc.add_child(Ui.element_view(el, 92))
		board.add_child(tile)
		tile_nodes.append(tile)

		var idx := ti
		var tile_element: Dictionary = el
		tile.gui_input.connect(func(ev: InputEvent) -> void:
			if state["locked"] or int(state["returning"]) == idx:
				return
			if ev is InputEventScreenTouch:
				var touch := ev as InputEventScreenTouch
				if touch.pressed:
					state["dragging"] = true
					state["active"] = idx
					tile.move_to_front()
					Ui.say(tile_element["label"])
				elif int(state["active"]) == idx:
					state["dragging"] = false
					state["active"] = -1
					var cur := tile.get_global_rect().get_center()
					var tgt := target.get_global_rect().get_center()
					var half: float = target.size.x * 0.62
					var inside: bool = absf(cur.x - tgt.x) < half and absf(cur.y - tgt.y) < half
					var right: bool = int(tile_element["id"]) == int(element["id"])
					if inside and right:
						# مغناطيس سلس: تنطبق البلاطة على الخانة بحركة ناعمة كعودتها
						state["locked"] = true
						state["returning"] = idx
						silhouette.modulate = Color(1, 1, 1, 1)
						var tint := Color(item_color.r, item_color.g, item_color.b, 0.2)
						target.add_theme_stylebox_override("panel", Ui.flat(tint, 28, 3, border_color))
						Ui.sfx(tile, "sparkle")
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
								on_mistake.call()
						)
			elif ev is InputEventScreenDrag and state["dragging"] and int(state["active"]) == idx:
				tile.position += (ev as InputEventScreenDrag).relative
		)

	var layout := func() -> void:
		var w := board.size.x
		var h := board.size.y
		if w <= 0.0 or h <= 0.0:
			return
		var s: float = minf(minf((w - 16.0) / 2.0, (h - 140.0) / 2.0), 170.0)
		s = maxf(s, 72.0)
		var cx := w * 0.5
		target.position = Vector2(cx - s * 0.5, 0.0)
		target.size = Vector2(s, s)
		home[0] = Vector2(cx - 8.0 - s, s + 16.0)
		home[1] = Vector2(cx + 8.0, s + 16.0)
		for i in 2:
			var t: Panel = tile_nodes[i]
			t.size = Vector2(s, s)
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
	var root := _column(6)
	var prompt := Ui.label("انظري أين %s؟" % element["label"], 24)
	root.add_child(prompt)

	# العرضة العلوية: يرى الطفل العنصر قبل التمويه ثم تختفي
	var top_holder := Control.new()
	top_holder.custom_minimum_size = Vector2(0, 104)
	top_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_holder)
	var top_center := CenterContainer.new()
	top_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	top_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_holder.add_child(top_center)
	top_center.add_child(Ui.element_view(element, 92))

	var arena := Control.new()
	arena.custom_minimum_size = Vector2(0, 230)
	arena.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	arena.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(arena)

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
		"slots": [0, 1, 2],
		"shuffling": true,
		"revealed": -1,
		"cups": cups,
		"visuals": visuals,
		"element_holder": element_holder,
		"fx": fx,
		# وضع الكأس1 أثناء الرفع/الكشف — يقرأه layout حتى لا يقفز
		"cup1_y": [0.0],
		"cup1_rot": [0.0],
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
		for cid2 in 3:
			var cb: Button = cups[cid2]
			var slot: int = slots.find(cid2)
			cb.size = Vector2(slot_w, 150.0)
			cb.pivot_offset = Vector2(slot_w * 0.5, 75.0)
			var y := 0.0
			var rot := 0.0
			if cid2 == 1:
				y = float(cy[0])
				rot = float(cr[0])
			cb.position = Vector2(slot * slot_w, y)
			cb.rotation = rot
		var eslot: int = slots.find(1)
		element_holder.position = Vector2(eslot * slot_w, 0.0)
		element_holder.size = Vector2(slot_w, 150.0)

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
	arena.resized.connect(layout)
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
	await scene_tree.create_timer(1.3).timeout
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
	cy[0] = -118.0
	cr[0] = deg_to_rad(-8.0)
	var lift := cup1.create_tween()
	lift.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	lift.tween_property(cup1, "position", Vector2(cup1.position.x, -118.0), 0.45)
	lift.parallel().tween_property(cup1, "rotation", deg_to_rad(-8.0), 0.45)
	await scene_tree.create_timer(1.1).timeout
	if not is_instance_valid(arena):
		return

	# ٣) الخلط: تبادل الخانات مع انزلاق ناعم تُتبعه العين — لا قفز مفاجئ
	var slide: Callable = st["slide"]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(element["id"]) * 13 + 3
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
		await scene_tree.create_timer(0.58).timeout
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
		b.modulate = Color(1.0, 0.82, 0.82)
		_later(b, 0.35, func() -> void:
			if is_instance_valid(b):
				b.modulate = Color.WHITE
		)
		return
	prompt.text = "هل هو هنا؟"
	var vis: CupView = st["visuals"][cup_id]
	vis.border_color = Color("66BB6A")
	vis.edge_width = 4.0
	vis.queue_redraw()
	# رفع الكأس كاملاً ليظهر العنصر تحته بوضوح
	var cy: Array = st["cup1_y"]
	var cr: Array = st["cup1_rot"]
	cy[0] = -118.0
	cr[0] = deg_to_rad(-8.0)
	var reveal := b.create_tween()
	reveal.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	reveal.tween_property(b, "position", Vector2(b.position.x, -118.0), 0.45)
	reveal.parallel().tween_property(b, "rotation", deg_to_rad(-8.0), 0.45)
	Ui.sfx(b, "sparkle")
	var fxv: Control = st.get("fx", null)
	var eh: Control = st["element_holder"]
	_burst(fxv, eh.get_global_rect().get_center(), element)
	Ui.say("أحسنتِ! %s" % element["label"])
	_later(b, 0.85, on_done)


# ============ 4+5) البالونات وفقاعات الصابون ============

static func _floating_game(world_id: int, element: Dictionary, on_done: Callable, on_mistake: Callable, style: String, fx: Control = null) -> Control:
	var is_balloon := style == "balloon"
	if is_balloon:
		Ui.say("انقري كل البالونات واحدة واحدة")
	else:
		Ui.say("انقري كل فقاعات %s" % element["label"])
	var world := Content.world_of(world_id)
	var world_color := Content.world_color(world)

	var root := _column(8)
	var prompt_text := "انقري كل البالونات" if is_balloon else "انقري كل فقاعات %s" % element["label"]
	root.add_child(Ui.label(prompt_text, 24))
	var counter := Ui.label("0 / 5", 30, world_color)
	root.add_child(counter)

	var box := Control.new()
	box.custom_minimum_size = Vector2(0, 340)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(box)

	var rng := RandomNumberGenerator.new()
	rng.seed = int(element["id"]) * 71 + 21
	var entries: Array = []
	var popped := [0]

	for i in FIVE:
		var xf: float = rng.randf() * (0.62 if is_balloon else 0.66) + (0.06 if is_balloon else 0.05)
		var phase: float = rng.randf() * 6.28
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		for key in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(key, StyleBoxEmpty.new())
		var visual := Control.new()
		visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(visual)

		if is_balloon:
			b.custom_minimum_size = Vector2(78, 132)
			b.size = Vector2(78, 132)
			visual.size = Vector2(78, 132)
			visual.pivot_offset = Vector2(39, 66)
			var body := Panel.new()
			body.position = Vector2.ZERO
			body.size = Vector2(78, 92)
			body.mouse_filter = Control.MOUSE_FILTER_IGNORE
			body.add_theme_stylebox_override("panel", Ui.flat(Color(world_color.r, world_color.g, world_color.b, 0.92), 46, 4, Color(1, 1, 1, 0.75)))
			visual.add_child(body)
			var bc := CenterContainer.new()
			bc.set_anchors_preset(Control.PRESET_FULL_RECT)
			bc.mouse_filter = Control.MOUSE_FILTER_IGNORE
			body.add_child(bc)
			bc.add_child(Ui.element_view(element, 46))
			var hl := Ui.circle(Color(1, 1, 1, 0.5), 14)
			hl.position = Vector2(15, 15)
			body.add_child(hl)
			var knot := Panel.new()
			knot.position = Vector2(33.5, 92)
			knot.size = Vector2(11, 11)
			knot.pivot_offset = Vector2(5.5, 5.5)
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

			var t: float = fposmod(i * 0.2 + phase * 0.05, 1.0)
			var breathe: float = 0.93 + 0.11 * sin(phase * 1.7)
			var sway: float = sin(phase) * 34.0
			visual.scale = Vector2(breathe, breathe)
			visual.rotation = deg_to_rad(sway * 0.38)
		else:
			b.custom_minimum_size = Vector2(92, 92)
			b.size = Vector2(92, 92)
			visual.size = Vector2(92, 92)
			visual.pivot_offset = Vector2(46, 46)
			var bubble := Panel.new()
			bubble.position = Vector2.ZERO
			bubble.size = Vector2(92, 92)
			bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bubble.add_theme_stylebox_override("panel", Ui.flat(Color(0.702, 0.898, 0.988, 0.35), 46, 3, Color(1, 1, 1, 0.6)))
			visual.add_child(bubble)
			var bc := CenterContainer.new()
			bc.set_anchors_preset(Control.PRESET_FULL_RECT)
			bc.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bubble.add_child(bc)
			bc.add_child(Ui.element_view(element, 52))
			var hl1 := Ui.circle(Color(1, 1, 1, 0.55), 18)
			hl1.position = Vector2(20, 16)
			bubble.add_child(hl1)
			var hl2 := Ui.circle(Color(1, 1, 1, 0.40), 8)
			hl2.position = Vector2(42, 36)
			bubble.add_child(hl2)

			var t: float = fposmod(i * 0.2 + phase * 0.05, 1.0)
			var breathe: float = 0.90 + 0.12 * sin(phase)
			visual.scale = Vector2(breathe, breathe)
			visual.rotation = deg_to_rad(sin(phase) * 14.0)

		box.add_child(b)
		var idx := i
		b.pressed.connect(func() -> void:
			if not b.visible:
				return
			b.visible = false
			popped[0] += 1
			Ui.sfx(b, "pop")
			counter.text = "%d / 5" % popped[0]
			counter.add_theme_color_override("font_color", Color("4CAF50") if popped[0] >= 5 else world_color)
			_burst(fx, b.get_global_rect().get_center(), element)
			if popped[0] >= 5:
				_later(b, 0.4, on_done)
		)
		entries.append({"button": b, "xf": xf, "phase": phase})

	var layout := func() -> void:
		var w := box.size.x
		if w <= 0.0:
			return
		for i in entries.size():
			var en: Dictionary = entries[i]
			var bt: Button = en["button"]
			var xf: float = en["xf"]
			var phase: float = en["phase"]
			var t: float = fposmod(i * 0.2 + phase * 0.05, 1.0)
			if is_balloon:
				var yfrac: float = clampf(0.74 - t * 0.66, 0.02, 0.74)
				var sway: float = sin(phase) * 34.0
				bt.position = Vector2(xf * w + sway, yfrac * 340.0)
			else:
				var yfrac: float = clampf(0.74 - t * 0.66, 0.03, 0.74)
				var wobble: float = sin(phase) * 10.0
				bt.position = Vector2(xf * w + wobble, yfrac * 340.0)
	box.resized.connect(layout)
	layout.call_deferred()
	return root


# ============ 6) ذاكرة البطاقات (معاينة سريعة) ============

static func memory(world_id: int, element: Dictionary, on_done: Callable, on_mistake: Callable, fx: Control = null) -> Control:
	Ui.say("انظري جيداً ثم ابحثي عن الزوج")
	var root := _column(16)
	var prompt := Ui.label("احفظي البطاقات", 24)
	prompt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(prompt)

	# زوج العنصر + بطاقتان تكميليتان مختلفتان تماماً
	var extras: Array = Content.distractors(world_id, int(element["id"]), 2, randi())
	var cards: Array = [element, element, extras[0], extras[1]]
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in range(cards.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = cards[i]
		cards[i] = cards[j]
		cards[j] = tmp

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	root.add_child(grid)

	var flipped: Array = [false, false, false, false]
	var matched: Array = [false, false, false, false]
	var preview: Array = [true]
	var busy: Array = [true]
	var bgs: Array = []
	var centers: Array = []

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
			center.add_child(Ui.element_view(cards[i], 84))
		else:
			center.add_child(DrawnIcon.new("star", Color("E8A23D"), 44.0))

	for ci in 4:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(124, 124)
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

		var idx := ci
		b.pressed.connect(func() -> void:
			if bool(preview[0]) or bool(busy[0]) or bool(matched[idx]) or bool(flipped[idx]):
				return
			flipped[idx] = true
			render.call(idx)
			var open: Array = []
			for k in 4:
				if bool(flipped[k]):
					open.append(k)
			if open.size() == 2:
				busy[0] = true
				var a: int = open[0]
				var c: int = open[1]
				var paired: bool = int(cards[a]["id"]) == int(cards[c]["id"])
				# القصاصات فوراً عند التطابق — بلا انتظار الكشف، بلون البطاقة المتطابقة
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
						busy[0] = false
						if int(cards[a]["id"]) == int(element["id"]):
							on_done.call()
					else:
						flipped[a] = false
						flipped[c] = false
						render.call(a)
						render.call(c)
						busy[0] = false
						on_mistake.call()
				)
		)

	for ci in 4:
		render.call(ci)

	_later(grid, 1.8, func() -> void:
		preview[0] = false
		busy[0] = false
		for ci in 4:
			render.call(ci)
		prompt.text = "أين الزوج المطابق لـ %s؟" % element["label"]
	)
	return root


# ============ 7) عدّ واختر العدد ============

static func count(world_id: int, element: Dictionary, on_done: Callable, on_mistake: Callable, fx: Control = null) -> Control:
	Ui.say("عُدي واحدة واحدة")
	var count_n: int = int(element["id"]) if world_id == 3 else ((int(element["id"]) * 7) % 9) + 2
	var root := _column(12)
	var prompt := Ui.label("كم عددهم؟", 24)
	root.add_child(prompt)

	var rows_box := VBoxContainer.new()
	rows_box.alignment = BoxContainer.ALIGNMENT_CENTER
	rows_box.add_theme_constant_override("separation", 10)
	rows_box.custom_minimum_size = Vector2(330, 0)
	rows_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rows_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(rows_box)

	var tapped: Array = []
	var show_options_box: Array = []
	var all_done := [false]

	for row_start in range(0, count_n, 5):
		var row := HBoxContainer.new()
		# 6 عناصر فأكثر: الصف الثاني يبدأ من اليسار مثل بداية الصف الأول
		row.alignment = BoxContainer.ALIGNMENT_BEGIN if count_n > 5 else BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 10)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rows_box.add_child(row)
		var row_end: int = mini(row_start + 5, count_n)
		for idx in range(row_start, row_end):
			var cell := Control.new()
			cell.custom_minimum_size = Vector2(58, 58)
			cell.size = Vector2(58, 58)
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
			badge.position = Vector2(36, 0)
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
	bottom.custom_minimum_size = Vector2(0, 104)
	bottom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bottom)
	var stack := VBoxContainer.new()
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", 8)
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
	rng_w.seed = count_n * 31 + 5
	var wrong_one: int = int(pool[rng_w.randi_range(0, pool.size() - 1)])
	var opts: Array = [count_n, wrong_one]
	var rng_o := RandomNumberGenerator.new()
	rng_o.seed = count_n * 13 + 2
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
			ob.custom_minimum_size = Vector2(156, 104)
			var sb := Ui.flat(Color.WHITE, 22)
			sb.shadow_color = Color(0, 0, 0, 0.10)
			sb.shadow_size = 5
			sb.shadow_offset = Vector2(0, 3)
			ob.add_theme_stylebox_override("normal", sb)
			ob.add_theme_stylebox_override("hover", Ui.flat(Color("FFFBF4"), 22))
			ob.add_theme_stylebox_override("pressed", Ui.flat(Color("F6F0E8"), 22))
			ob.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
			_center_in(ob, Ui.label(str(val), 46, Ui.INK_SOFT))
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
				if opt_answered[0]:
					return
				Ui.say(Content.NUMBER_NAMES[val - 1])
				if val == count_n:
					opt_answered[0] = true
					Ui.sfx(ob, "sparkle")
					var hit: Vector2 = press_at[0]
					if hit.x < 0.0 or hit.y < 0.0:
						hit = ob.get_global_rect().get_center()
					_burst(fx, hit, element)
					_later(ob, 0.35, on_done)
				else:
					on_mistake.call()
					wrong_label.visible = true
					_mark_wrong_flash(ob)
			)
			options_row.add_child(ob)
	show_options_box.append(show_options)
	return root


# ============ المشهد التفاعلي — المسّي الأشياء واكتشفي الألوانها ============
# مشهد مرسوم فيه أشياء ملوّنة بوجوه: كل شيء يُلمس فينطق اسم لونه ويرتدّ نابضاً.

class SceneBackdrop extends Control:
	func _ready() -> void:
		resized.connect(queue_redraw)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 8.0 or h < 8.0:
			return
		var ground_y: float = h * 0.70
		# السماء ثم الأرض
		draw_rect(Rect2(0, 0, w, ground_y), Color("D9EEFB"), true)
		draw_rect(Rect2(0, ground_y, w, h - ground_y), Color("C7E9B8"), true)
		draw_rect(Rect2(0, ground_y, w, 3.0), Color("A9D69A"), true)
		# الشمس
		draw_circle(Vector2(w - 42.0, 40.0), 24.0, Color("FFD86B"))
		# غيوم
		for i in 2:
			var cx: float = 56.0 + float(i) * (w * 0.40)
			var cy: float = 40.0 + float(i) * 16.0
			draw_circle(Vector2(cx, cy), 15.0, Color.WHITE)
			draw_circle(Vector2(cx + 15.0, cy + 5.0), 12.0, Color.WHITE)
			draw_circle(Vector2(cx - 15.0, cy + 6.0), 11.0, Color.WHITE)
		# شجرة
		var tx: float = 42.0
		draw_rect(Rect2(tx - 5.0, ground_y - 44.0, 10.0, 44.0), Color("B08968"), true)
		draw_circle(Vector2(tx, ground_y - 58.0), 26.0, Color("8FCB81"))
		# زهور على العشب
		for i in 5:
			var fxx: float = 92.0 + float(i) * 66.0
			var fyy: float = ground_y + 20.0 + float(i % 2) * 16.0
			if fxx > w - 12.0:
				continue
			draw_circle(Vector2(fxx, fyy), 5.0, Color("FF9EB0"))


class SceneProp extends Control:
	var tint := Color.WHITE
	var glyph := ""
	var kind := ""

	func _ready() -> void:
		resized.connect(queue_redraw)

	func _draw() -> void:
		var s: float = minf(size.x, size.y)
		if s < 12.0:
			return
		var r: float = s * 0.44
		var c := size * 0.5
		var ink := Color("3E3A34") if tint.get_luminance() > 0.42 else Color.WHITE
		# ظل أرضي ثم الجسم
		draw_circle(Vector2(c.x, size.y - 4.0), r * 0.78, Color(0, 0, 0, 0.10))
		if kind != "":
			var pts := Games.ConfettiView._shape_points(kind, r)
			var ring := PackedVector2Array()
			for p in pts:
				ring.append(p)
			ring.append(pts[0])
			draw_set_transform(c, 0.0, Vector2.ONE)
			draw_colored_polygon(pts, tint)
			draw_polyline(ring, tint.lerp(Color("3E3A34"), 0.35), 3.0, true)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			draw_circle(c, r, tint)
			draw_arc(c, r, 0.0, TAU, 34, tint.lerp(Color("3E3A34"), 0.35), 3.0, true)
		# لمعة
		draw_circle(c + Vector2(-r * 0.34, -r * 0.36), r * 0.20, Color(1, 1, 1, 0.5))
		if glyph != "":
			var fs := int(r * 1.15)
			var f := Ui.font()
			var tw := f.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
			draw_string(f, Vector2(c.x - tw.x * 0.5, c.y + fs * 0.34), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
			return
		# وجه: عينان وابتسامة
		var eye_y: float = c.y - r * 0.08
		var eye_r: float = r * 0.13
		draw_circle(c + Vector2(-r * 0.33, eye_y), eye_r, ink)
		draw_circle(c + Vector2(r * 0.33, eye_y), eye_r, ink)
		draw_arc(c + Vector2(0.0, r * 0.16), r * 0.36, 0.38, PI - 0.38, 14, ink, 3.0, true)


## فقاعة كلمة صغيرة فوق الشيء المُلمس — تكبر نابضة ثم تتلاشى
static func _word_bubble(parent: Control, at: Vector2, text: String, col: Color, holder: Array) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var old = holder[0]
	if old != null and is_instance_valid(old):
		(old as Control).queue_free()
	var fs := 20
	var tw := Ui.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var w := tw.x + 30.0
	var h := 42.0
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", Ui.flat(Color.WHITE, 16, 2, col))
	panel.size = Vector2(w, h)
	var l := Ui.label(text, fs, Ui.INK)
	l.position = Vector2.ZERO
	l.size = Vector2(w, h)
	panel.add_child(l)
	parent.add_child(panel)
	var local_x: float = at.x - parent.global_position.x
	var local_y: float = at.y - parent.global_position.y
	var px: float = clampf(local_x - w * 0.5, 4.0, maxf(4.0, parent.size.x - w - 4.0))
	var py: float = local_y - h - 32.0
	if py < 4.0:
		py = local_y + 36.0
	panel.position = Vector2(px, py)
	panel.pivot_offset = Vector2(w * 0.5, h * 0.5)
	panel.scale = Vector2(0.3, 0.3)
	var grow := panel.create_tween()
	grow.tween_property(panel, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_later(panel, 1.15, func() -> void:
		if not is_instance_valid(panel):
			return
		var fade := panel.create_tween()
		fade.tween_property(panel, "modulate:a", 0.0, 0.3)
		fade.tween_callback(panel.queue_free)
	)
	holder[0] = panel


static func scene(world_id: int, element: Dictionary, on_done: Callable, on_mistake: Callable, fx: Control = null) -> Control:
	Ui.say("المسّي الأشياء واكتشفي الألوانها")
	var root := _column(8)
	root.add_child(Ui.label("المسّي الأشياء واكتشفي الألوانها", 22))
	var counter := Ui.label("0 / 5", 24, Content.world_color(Content.world_of(world_id)))
	root.add_child(counter)

	var stage := Control.new()
	stage.custom_minimum_size = Vector2(0, 300)
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(stage)

	var backdrop := SceneBackdrop.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(backdrop)

	var picks: Array = Content.options(world_id, element, 5, int(element["id"]) * 41 + 7)
	var props: Array = []
	var visuals: Array = []
	for i in picks.size():
		var el: Dictionary = picks[i]
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		for key in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(key, StyleBoxEmpty.new())
		var v := SceneProp.new()
		v.tint = Color.html(str(el["color"]))
		v.glyph = str(el.get("glyph", ""))
		v.kind = str(el.get("kind", ""))
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(v)
		stage.add_child(b)
		props.append(b)
		visuals.append(v)

	var layout := func() -> void:
		var w := stage.size.x
		var h := stage.size.y
		if w <= 8.0 or h <= 8.0:
			return
		var s: float = clampf(w * 0.20, 58.0, 86.0)
		var ground_y: float = h * 0.70
		for i in props.size():
			var b: Button = props[i]
			var v: SceneProp = visuals[i]
			b.size = Vector2(s, s)
			v.size = Vector2(s, s)
			v.pivot_offset = Vector2(s * 0.5, s * 0.5)
			var t: float = 0.0 if props.size() == 1 else float(i) / float(props.size() - 1)
			var cx: float = lerp(s * 0.5 + 8.0, w - s * 0.5 - 8.0, t)
			var cy: float = ground_y - s * 0.42 + float(i % 2) * 7.0
			b.position = Vector2(cx - s * 0.5, cy - s * 0.5)
			v.position = Vector2.ZERO
	stage.resized.connect(layout)
	layout.call_deferred()

	# تمايل هادئ لكل شيء — إحساس بالحياة بلا حِمل
	for i in visuals.size():
		var v: SceneProp = visuals[i]
		var dur := 1.3 + float(i % 2) * 0.3
		var bob := v.create_tween()
		bob.set_loops()
		bob.tween_property(v, "position:y", -6.0 - float(i % 3) * 2.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		bob.tween_property(v, "position:y", 0.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	var found: Array = []
	var last_bubble := [null]
	for i in props.size():
		var idx: int = i
		var b: Button = props[i]
		var v: SceneProp = visuals[i]
		var el: Dictionary = picks[i]
		b.pressed.connect(func() -> void:
			Ui.say(Content.say_label(el))
			Ui.sfx(b, "pop")
			# ارتداد نابض: يتمدّد ثم يستقرّ بثبات
			var pop := v.create_tween()
			pop.tween_property(v, "scale", Vector2(1.24, 1.24), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			pop.tween_property(v, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
			_word_bubble(stage, b.get_global_rect().get_center(), Content.say_label(el), Color.html(str(el["color"])), last_bubble)
			if not (idx in found):
				found.append(idx)
				counter.text = "%d / %d" % [found.size(), props.size()]
				_burst(fx, b.get_global_rect().get_center(), el)
				if found.size() >= props.size():
					Ui.say("أحسنتِ!")
					Ui.sfx(stage, "sparkle")
					_later(stage, 0.8, on_done)
		)
	return root
