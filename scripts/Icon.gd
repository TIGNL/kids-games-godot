class_name DrawnIcon
extends Control

## أيقونات مرسومة بالكود (نجمة، قلب، قفل) — لا تعتمد على رموز إيموجي.

var kind := "star"
var color := Color.WHITE


func _init(icon_kind: String = "star", icon_color: Color = Color.WHITE, icon_size: float = 20.0) -> void:
	kind = icon_kind
	color = icon_color
	custom_minimum_size = Vector2(icon_size, icon_size)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var s := minf(size.x, size.y)
	if s <= 0.0:
		return
	var c := Vector2(size.x * 0.5, size.y * 0.5)
	match kind:
		"star":
			var pts := PackedVector2Array()
			for i in 10:
				var r: float = s * 0.5 if i % 2 == 0 else s * 0.22
				var a: float = -PI * 0.5 + i * PI / 5.0
				pts.append(c + Vector2(cos(a), sin(a)) * r)
			draw_colored_polygon(pts, color)
		"heart":
			var pts := PackedVector2Array()
			for i in 40:
				var t := i * TAU / 40.0
				var x := 16.0 * pow(sin(t), 3.0)
				var y := -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
				pts.append(c + Vector2(x, y) * (s / 36.0))
			draw_colored_polygon(pts, color)
		"lock":
			var body := Rect2(c.x - s * 0.30, c.y - s * 0.04, s * 0.60, s * 0.44)
			draw_rect(body, color, true)
			draw_arc(Vector2(c.x, c.y - s * 0.06), s * 0.24, PI, TAU, 18, color, s * 0.14, true)
		"pause":
			var bw := s * 0.18
			var bh := s * 0.52
			draw_rect(Rect2(c.x - s * 0.22, c.y - bh * 0.5, bw, bh), color, true)
			draw_rect(Rect2(c.x + s * 0.04, c.y - bh * 0.5, bw, bh), color, true)
		"check":
			var p1 := c + Vector2(-s * 0.30, 0.0)
			var p2 := c + Vector2(-s * 0.10, s * 0.22)
			var p3 := c + Vector2(s * 0.30, -s * 0.22)
			draw_line(p1, p2, color, maxf(2.0, s * 0.14), true)
			draw_line(p2, p3, color, maxf(2.0, s * 0.14), true)
		"settings":
			for k in 3:
				var yy := c.y + (k - 1) * s * 0.26
				draw_line(Vector2(c.x - s * 0.38, yy), Vector2(c.x + s * 0.38, yy), color, maxf(2.0, s * 0.08), true)
				var knob_x := c.x + s * 0.18
				if k == 1:
					knob_x = c.x - s * 0.12
				elif k == 2:
					knob_x = c.x + s * 0.05
				draw_circle(Vector2(knob_x, yy), maxf(2.5, s * 0.1), color)
		"drag":
			for k in 3:
				var dy := c.y + (k - 1) * s * 0.26
				draw_line(Vector2(c.x - s * 0.35, dy), Vector2(c.x + s * 0.35, dy), color, maxf(2.0, s * 0.09), true)
		"chevron":
			var q1 := c + Vector2(-s * 0.28, -s * 0.12)
			var q2 := c + Vector2(0.0, s * 0.2)
			var q3 := c + Vector2(s * 0.28, -s * 0.12)
			draw_line(q1, q2, color, maxf(2.0, s * 0.12), true)
			draw_line(q2, q3, color, maxf(2.0, s * 0.12), true)
		"arrow":
			draw_line(c + Vector2(-s * 0.30, 0.0), c + Vector2(s * 0.24, 0.0), color, maxf(2.0, s * 0.1), true)
			draw_line(c + Vector2(s * 0.24, 0.0), c + Vector2(s * 0.02, -s * 0.2), color, maxf(2.0, s * 0.1), true)
			draw_line(c + Vector2(s * 0.24, 0.0), c + Vector2(s * 0.02, s * 0.2), color, maxf(2.0, s * 0.1), true)
		"play":
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-s * 0.16, -s * 0.26),
				c + Vector2(-s * 0.16, s * 0.26),
				c + Vector2(s * 0.3, 0.0),
			]), color)
		"home":
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-s * 0.36, s * 0.02),
				c + Vector2(0.0, -s * 0.32),
				c + Vector2(s * 0.36, s * 0.02),
			]), color)
			draw_rect(Rect2(c + Vector2(-s * 0.24, s * 0.02), Vector2(s * 0.48, s * 0.28)), color, true)
		"replay":
			draw_arc(c, s * 0.3, -PI * 0.35, PI * 1.55, 28, color, maxf(2.0, s * 0.1), true)
			var rp := c + Vector2(cos(PI * 1.55), sin(PI * 1.55)) * s * 0.3
			var rt := Vector2(-sin(PI * 1.55), cos(PI * 1.55)) * s * 0.14
			var rn := Vector2(cos(PI * 1.55), sin(PI * 1.55)) * s * 0.12
			draw_colored_polygon(PackedVector2Array([rp + rt, rp - rt * 0.2 + rn, rp - rt * 0.2 - rn]), color)
