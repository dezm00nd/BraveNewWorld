extends RefCounted

const Video = preload("res://video.gd")


static func cabinet(c: Node2D, tv: Video, broadcast: float) -> void:
	var r := tv.rect
	c.draw_rect(r, Color("#2a201c"))
	c.draw_rect(r.grow(-1), Color("#81543a"))
	c.draw_rect(r.grow(-3), Color("#262726"))
	for i in range(6):
		var p := r.position + Vector2(8 + i * 3, 4)
		c.draw_line(p, p + Vector2(0, 4), Color("#0c1011"), 1.5)
	var glass := Rect2(r.position + Vector2(5, 9), r.size - Vector2(15, 15))
	picture(c, tv, glass, broadcast)
	c.draw_line(glass.position, glass.position + Vector2(glass.size.x, 0), Color("#cedbd641"))
	c.draw_circle(r.end - Vector2(6, 12), 2, Color("#8c867b"))
	c.draw_circle(r.end - Vector2(6, 7), 1.1, Color("#97f2af") if tv.power else Color("#a22f29"))
	if tv.vcr:
		c.draw_rect(Rect2(r.end - Vector2(31, 5), Vector2(21, 3)), Color("#111414"))
		if tv.tape:
			c.draw_rect(Rect2(r.end - Vector2(28, 4), Vector2(15, 1)), Color("#dbcea2"))


static func picture(c: Node2D, tv: Video, screen: Rect2, broadcast: float) -> void:
	if not tv.power:
		c.draw_rect(screen, Color("#384141"))
		c.draw_line(screen.position, screen.end - Vector2(0, screen.size.y), Color("#9aa899"), 1)
		return
	c.draw_set_transform(screen.position, 0, screen.size / Vector2(160, 120))
	if tv.tape == 0 and broadcast >= 0:
		# All receivers share the same programme, changing every half hour.
		var slot := floori(broadcast / 30.0)
		_scene(c, 1 + posmod(hash(slot), Video.COUNT), fposmod(broadcast, 30.0))
		c.draw_rect(Rect2(141, 6, 12, 8), Color("#131925aa"))
		c.draw_rect(Rect2(143, 8, 3, 4), Color("#fbb65f"))
		c.draw_rect(Rect2(148, 8, 3, 4), Color("#f6efe4"))
	elif tv.tape == 0:
		# Empty input. A moving sync bar rolls through the static.
		var tick := Time.get_ticks_msec() / 70
		c.draw_rect(Rect2(0, 0, 160, 120), Color("#495254"))
		for i in range(160 if screen.size.x > 50 else 18):
			var x := posmod(hash(i + tick), 143)
			var y := posmod(hash(tick - i), 119)
			c.draw_rect(Rect2(x, y, 16, 1), Color("#899699") if i % 2 else Color("#242929"))
		c.draw_rect(Rect2(0, tick % 114, 160, 6), Color("#dfeaed40"))
	else:
		_scene(c, tv.tape, tv.minutes)
	if screen.size.x > 50:
		for y in range(0, 120, 2):
			c.draw_rect(Rect2(0, y, 160, 0.5), Color("#0c0f192e"))
	c.draw_set_transform(Vector2.ZERO)


static func _scene(c: Node2D, id: int, minutes: float) -> void:
	var kind := Video.genre(id)
	var shot := floori(minutes / 6.0)
	var seed_value := hash([id, shot])
	var t := minutes + id * 0.4
	var sky: Color = [Color("#342e52"), Color("#071631"), Color("#df8d64"), Color("#dbac67"), Color("#5d9eba")][kind]
	sky = sky.lerp(Color("#191d49"), posmod(seed_value, 6) * 0.08)
	c.draw_rect(Rect2(0, 0, 160, 120), sky)
	var sun := Vector2(20 + posmod(seed_value, 120), 22 + posmod(seed_value, 25))
	c.draw_circle(sun, 13, Color("#fbdb91") if kind != 1 else Color("#bf685c"))
	if kind <= 1:
		for i in range(45):
			c.draw_rect(Rect2(fposmod(i * 37 - t * 4, 159), posmod(hash(i + seed_value), 110), 1, 1), Color("#e2e7ff"))
	if kind != 1:
		for i in range(18):
			var x := fposmod(i * 10 - t * 6, 180) - 10
			var h := 20 + posmod(hash(seed_value + i), 26)
			var edge := Rect2(maxf(0, x), 88 - h, 11, h)
			if kind == 0:
				c.draw_rect(edge.intersection(Rect2(0, 0, 160, 120)), Color("#181b30"))
				if x > 0 and x < 152:
					c.draw_rect(Rect2(x + 3, 96 - h, 3, 4), Color("#ffd28c"))
			elif kind != 2 and x > 0 and x < 160:
				c.draw_colored_polygon(PackedVector2Array([Vector2(maxf(0, x - 30), 88), Vector2(x, 88 - h), Vector2(minf(160, x + 30), 88)]), Color("#844734") if kind == 3 else Color("#36556a"))
		c.draw_rect(Rect2(0, 85, 160, 35), [Color("#34344a"), Color.BLACK, Color("#245877"), Color("#b86a3d"), Color("#293f49")][kind])
		for i in range(14):
			c.draw_rect(Rect2(fposmod(i * 25 - t * 42, 148), 92 + (i % 4) * 8, 10, 1), Color("#fcd59f85"))
	var p := Vector2(25 + fposmod(t * 11, 110), 92)
	if kind == 2:
		p.y = 86 + 2 * sin(t * 3)
		c.draw_colored_polygon(PackedVector2Array([p, p + Vector2(0, -33), p + Vector2(17, -2)]), Color("#fff3cc"))
		c.draw_rect(Rect2(p - Vector2(11, 0), Vector2(29, 5)), Color("#422834"))
	elif kind in [1, 4]:
		p.y = 39 + sin(t * 0.8) * 18
		c.draw_colored_polygon(PackedVector2Array([p + Vector2(-19, -9), p + Vector2(19, 0), p + Vector2(-19, 7), p + Vector2(-12, 0)]), Color("#ede1bf"))
		c.draw_line(p, p + Vector2(-9, 11), Color("#ac5144"), 3)
	else:
		c.draw_rect(Rect2(p - Vector2(17, 3), Vector2(34, 9)), Color("#af3330") if kind == 0 else Color("#794031"))
		c.draw_rect(Rect2(p - Vector2(10, 10), Vector2(18, 7)), Color("#e2c695"))
		for x in [-11, 10]:
			c.draw_circle(p + Vector2(x, 6), 4, Color("#151522"))
