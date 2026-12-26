extends SceneTree

## اختبارات منطقية سريعة تعمل بلا واجهة داخل CI:
## godot --headless --path . -s res://tests/run_tests.gd

var fails := 0
var finished := false


func check(cond: bool, test_name: String) -> void:
	if cond:
		print("PASS  ", test_name)
	else:
		fails += 1
		print("FAIL  ", test_name)


## يجمع أزرار اللعبة في العدّ: خانات العناصر (بلا حد أدنى) وخيارا الرقمين (بحد أدنى)
func _collect_buttons(node: Node, items: Array, options: Array) -> void:
	if node is Button:
		var b := node as Button
		if b.custom_minimum_size.x > 0.0:
			options.append(b)
		else:
			items.append(b)
	for c in node.get_children():
		_collect_buttons(c, items, options)


## أول نص مكتوب داخل عنصر (للمقارنة مع رقم الخيار)
func _first_label(node: Node) -> String:
	if node is Label:
		return (node as Label).text
	for c in node.get_children():
		var t := _first_label(c)
		if t != "":
			return t
	return ""


func _initialize() -> void:
	print("TESTS START")
	_watchdog()
	_run.call_deferred()


## حارس: لا يترك الاختبار معلقًا أبدًا إن وقع خطأ غير متوقع
func _watchdog() -> void:
	await create_timer(40.0).timeout
	if not finished:
		print("FAIL  watchdog timeout (an error happened mid-test)")
		quit(2)


func _run() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	if scene == null:
		print("FAIL  cannot load main scene")
		finished = true
		quit(1)
		return
	var app = scene.instantiate()
	root.add_child(app)
	for i in 5:
		await process_frame

	check(app._map_root != null, "map built")
	check(app._map_nodes.size() == app._total_levels(), "all levels on the map")
	check(app._map_scroll_control != null and app._map_scroll_control.scroll_vertical == 0 and app._map_scroll_control.scroll_horizontal > 0, "horizontal map starts at the right end")
	check(app._map_scroll_control != null and app._map_scroll_control.size.x > 0.0 and app._map_control != null and app._map_control.size.x > app._map_scroll_control.size.x, "map extends horizontally beyond the screen")
	check(app._map_fade_edge_at_left(), "fade edge sits at the left side when more map remains")
	check(app._sticky_label != null and app._sticky_label.text != "" and app._sticky_label.text == str(Content.WORLDS[0]["title"]), "sticky world title shows the first world on start")
	check(app._map_fold != null and app._map_fold.text == "إظهار المنجز", "fold button has no empty count")

	# بدء المستوى الأول
	app._start_level(1, 0)
	await process_frame
	check(app._in_level, "level started")
	check(int(app._element.get("id", 0)) == 1, "first element loaded")
	check(app._sequence.size() >= 1, "game sequence not empty")

	# التقدّم داخل المستوى
	var before: int = app._game_index
	app._on_game_done()
	await process_frame
	check(app._game_index == before + 1, "game index advanced")

	# الإيقاف والمتابعة (بلا انتظار إطار أثناء الإيقاف)
	app._show_pause()
	check(app._pause_layer != null, "pause screen opened")
	check(paused, "tree paused while paused")
	app._close_pause()
	check(not paused, "tree resumed after closing pause")
	await process_frame

	# رمز الوالدين (بصمة)
	app._set_pin("1234")
	check(app._pin_ok("1234"), "pin accepted")
	check(not app._pin_ok("0000"), "wrong pin rejected")

	# الاستيراد: نتيجة مستوى غير موجود تُتجاهل
	app._apply_import({"stars": {"w1_l1": 1, "w99_l1": 1}})
	await process_frame
	check(app._stars_for(1, 1) == 1, "valid star imported")
	check(app._stars_for(1, 99) == 0, "invalid star ignored")

	# v1.31: بالونات — نسبة الهدف قرب النصف
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var els: Array = Content.elements_for(1)
	var target: Dictionary = els[0]
	var hits := 0
	var trials := 1000
	for i in trials:
		if int(Games._weighted_element(els, target, rng)["id"]) == int(target["id"]):
			hits += 1
	var ratio := float(hits) / float(trials)
	check(ratio > 0.42 and ratio < 0.58, "balloon target ratio near half (%d/%d)" % [hits, trials])

	# v1.31: صعود البالون بسرعته، ظهوره واختفاؤه المتدرجان، وهروبه المستقيم السريع
	var holder := Control.new()
	holder.size = Vector2(300, 400)
	root.add_child(holder)
	var f := Games.Floater.new()
	f.size = Vector2(90, 92)
	f.base_x = 100.0
	f.position = Vector2(100.0, 380.0)
	f.speed = 80.0
	f.sway_amp = 0.0
	f.phase = 0.0
	holder.add_child(f)
	f.set_process(false)
	f._process(0.1)
	check(is_equal_approx(f.position.y, 372.0), "balloon rises by its speed")
	check(f.modulate.a < 0.5, "balloon fades in while entering")
	f.age = 1.0
	f._process(0.1)
	check(f.modulate.a > 0.95, "balloon fully visible after entering")
	f.t = 0.0
	f.sway_amp = 20.0
	f.sway_speed = 2.0
	f.flee()
	var x_before := f.position.x
	var y_before := f.position.y
	f.sway_amp = 20.0
	f._process(0.1)
	check(is_equal_approx(f.position.x, x_before), "wrong balloon flees in a straight line")
	check(f.speed >= 300.0 and y_before - f.position.y >= 30.0, "wrong balloon flees very fast at once")
	f.position.y = -50.0
	f._process(0.01)
	check(f.modulate.a < 0.8, "balloon fades out near the top")
	holder.queue_free()
	await process_frame

	# v1.31: صندوق البالونات يقصّ عند حدوده ويبدأ ببالونين فورًا
	var fg: Control = Games._floating_game(1, target, func() -> void: pass, func() -> void: pass, "balloon")
	root.add_child(fg)
	fg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await process_frame
	await process_frame
	var fbox: Control = null
	for ch in fg.get_children():
		if ch is Control and (ch as Control).clip_contents:
			fbox = ch
	check(fbox != null and fbox.clip_contents, "balloon box clips at its edges")
	var seeded := 0
	if fbox != null:
		for c in fbox.get_children():
			if c is Games.Floater:
				seeded += 1
	check(seeded >= 2, "two balloons spawn immediately on open")
	fg.queue_free()
	await process_frame

	# v34: لعبة العدّ — لا يُحسب خطأ بعد الإجابة الصحيحة (قفل مشترك للخيارات)
	var count_mistakes := [0]
	var count_root: Control = Games.count(3, Content.elements_for(3)[2], func() -> void: pass, func() -> void: count_mistakes[0] += 1)
	root.add_child(count_root)
	await process_frame
	var item_btns: Array = []
	var option_btns: Array = []
	_collect_buttons(count_root, item_btns, option_btns)
	check(item_btns.size() == 3, "count has three items to tap")
	for ib in item_btns:
		(ib as Button).emit_signal("pressed")
	await process_frame
	# الخيارات تظهر بعد اكتمال العدّ
	item_btns = []
	option_btns = []
	_collect_buttons(count_root, item_btns, option_btns)
	check(option_btns.size() == 2, "count shows two number options")
	var correct_btn: Button = null
	var wrong_btn: Button = null
	for ob in option_btns:
		if _first_label(ob as Control) == "3":
			correct_btn = ob
		else:
			wrong_btn = ob
	check(correct_btn != null and wrong_btn != null, "count options include the right number")
	if correct_btn != null and wrong_btn != null:
		correct_btn.emit_signal("pressed")
		wrong_btn.emit_signal("pressed")
		check(count_mistakes[0] == 0, "wrong option locked after the correct answer")
	count_root.queue_free()
	await process_frame

	print("FAILS: ", fails)
	finished = true
	quit(1 if fails > 0 else 0)
