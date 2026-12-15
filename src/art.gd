extends RefCounted

const Inventory = preload("res://inventory.gd")
const ASPHALT = preload("res://artwork/asphalt.png")
const GRASS = preload("res://artwork/grass.png")
const BOARDS = preload("res://artwork/boards.png")
const TILES = preload("res://artwork/tiles.png")
const SURVIVOR = preload("res://artwork/survivor.png")
const SURVIVOR_RESTING = preload("res://artwork/survivor_resting.png")
const ZOMBIE = preload("res://artwork/zombie.png")
const ZOMBIE_BODY = preload("res://artwork/zombie_body.png")
const SOFA = preload("res://artwork/sofa.png")
const BED = preload("res://artwork/bed.png")
const PLANTER = preload("res://artwork/planter.png")
const CRATE = preload("res://artwork/crate.png")
const CABINET = preload("res://artwork/cabinet.png")
const FRIDGE = preload("res://artwork/refrigerator.png")
const SINK = preload("res://artwork/sink.png")
const CROWBAR = preload("res://artwork/crowbar.png")
const BLOOD_STAIN_ATLAS = preload("res://artwork/blood_stains.png")
const ITEM_ICONS := [
	preload("res://artwork/soda.png"),
	preload("res://artwork/sandwich.png"),
	preload("res://artwork/sausages.png"),
	preload("res://artwork/cheese.png"),
	preload("res://artwork/milk.png"),
	preload("res://artwork/analog_watch.png"),
	preload("res://artwork/digital_watch.png"),
	CROWBAR,
]

const INK := Color("#0e1415")
const PANEL := Color("#171f20")
const FRAME := Color("#354347")
const FAINT := Color("#283639")
const PAPER := Color("#e9e4d5")
const MUTED := Color("#a1afab")
const YELLOW := Color("#edbd73")
const ORANGE := Color("#e88762")
const GREEN := Color("#8ac5aa")
const RED := Color("#db6d59")

var canvas: Node2D
var font := ThemeDB.fallback_font
var shadow := GradientTexture2D.new()


func _init() -> void:
	var falloff := Gradient.new()
	falloff.colors = PackedColorArray([Color.BLACK, Color(0.0, 0.0, 0.0, 0.62), Color(0.0, 0.0, 0.0, 0.0)])
	falloff.offsets = PackedFloat32Array([0.0, 0.46, 1.0])
	shadow.gradient = falloff
	shadow.fill = GradientTexture2D.FILL_RADIAL
	shadow.fill_from = Vector2(0.5, 0.5)
	shadow.fill_to = Vector2(1.0, 0.5)


func render_interface(game, layer: Node2D) -> void:
	canvas = layer
	if game.menu.visible:
		return
	if game.round_state != game.RoundState.RUNNING:
		_end_screen(game)
		return
	var inventory = game.inventory
	var mouse: Vector2 = game.get_local_mouse_position()
	if inventory.visible:
		_box(game.VIEW_AREA, Color(INK, 0.53))
		if inventory.page == Inventory.Page.CHARACTER:
			_character(game, mouse)
		else:
			_inventory(game, mouse)
		if game.notice_left > 0.0:
			_world_tip(game.notice)
	else:
		var context: String = game.interaction_prompt()
		if not context.is_empty():
			_world_tip(context)
	_hud(game, mouse)


func _hud(game, mouse: Vector2) -> void:
	var health: float = float(game.player_health) / game.MAX_HEALTH
	var stamina: float = game.stamina / game.MAX_STAMINA
	_meter(Rect2(24, 24, 154, 8), health, GREEN if health > 0.32 else RED)
	_meter(Rect2(24, 41, 154, 8), stamina, Color("#b6cc86") if game.stamina >= game.SWING_COST else ORANGE)
	var watch: String = game.watch_readout()
	if not watch.is_empty():
		var width := _text_width(watch, 19) + 24.0
		_box(Rect2(1176 - width, 24, width, 33), Color(INK, 0.84))
		_right(Vector2(1164, 47), watch, 19, PAPER)
	var page: int = game.inventory.page
	_button(Inventory.CHARACTER_BUTTON, "Персонаж", Inventory.CHARACTER_BUTTON.has_point(mouse), page == Inventory.Page.CHARACTER)
	_button(Inventory.EQUIPMENT_BUTTON, "Экипировка", Inventory.EQUIPMENT_BUTTON.has_point(mouse), page == Inventory.Page.EQUIPMENT)
	_button(Inventory.PACK_BUTTON, "Инвентарь", Inventory.PACK_BUTTON.has_point(mouse), page == Inventory.Page.PACK)


func render_world(game, layer: Node2D) -> void:
	canvas = layer
	_surface(GRASS, game.PLAY_AREA, Color("#a8aba3"))
	var visible := Rect2(game.camera_origin, game.VIEW_AREA.size).grow(25)
	_block_ground(game, visible)
	if game.settings.values.details:
		_street_detail()
	for i in range(game.house_bounds.size()):
		var house: Rect2 = game.house_bounds[i]
		if visible.intersects(house.grow(35)):
			_house_floor(house, game.kitchen_floors[i], i % 3)

	_shelter(game)
	_draw_blood_stains(game.blood_stains, visible.grow(4))
	for rect in game.yard_objects:
		if visible.intersects(rect):
			_planter(rect)
	for furniture in game.furniture:
		if visible.intersects(furniture):
			_crate(furniture)
	for place in game.rest_places:
		if visible.intersects(place.rect):
			_rest_furniture(place, place == game.nearby or place == game.resting_at)
	for fixture in game.containers:
		if visible.intersects(fixture.rect):
			_kitchen_fixture(fixture, fixture == game.nearby)
	for sink in game.sinks:
		if visible.intersects(sink.rect):
			_kitchen_sink(sink.rect, sink == game.nearby)
	for wall in game.walls:
		if visible.intersects(wall):
			_wall(wall)
	for opening in game.openings:
		if not visible.intersects(opening.rect.grow(32)):
			continue
		if opening.is_window:
			_window(opening, opening == game.nearby)
		else:
			_door(opening)
	for zombie in game.zombies:
		if zombie.health == 0 and visible.has_point(zombie.position):
			_actor(zombie.position, zombie.facing, 0.0, ZOMBIE_BODY, Vector2(50, 25), Color.WHITE, true)
			if zombie.has_loot():
				var center: Vector2 = zombie.position + Vector2(0, -21)
				_box(Rect2(center - Vector2(3, 3), Vector2(6, 6)), GREEN if zombie == game.nearby else MUTED)
	for zombie in game.zombies:
		if zombie.health > 0 and visible.has_point(zombie.position):
			var tint := Color("#f4ad96") if zombie.hit_flash > 0.0 else Color.WHITE
			_actor(zombie.position, zombie.facing, zombie.stride, ZOMBIE, Vector2(34, 31), tint)
			if zombie.alert > 0.0:
				canvas.draw_circle(zombie.position + Vector2(0, -24), 2.7, ORANGE, true, -1, true)
	_player(game)
	_impact(game)
	_outline(game.PLAY_AREA, Color("#56605a"))


func _draw_blood_stains(stains: PackedVector4Array, visible: Rect2) -> void:
	var tile := float(BLOOD_STAIN_ATLAS.get_height())
	var variations := roundi(BLOOD_STAIN_ATLAS.get_width() / tile)
	for stain in stains:
		var center := Vector2(stain.x, stain.y)
		if not visible.has_point(center):
			continue
		var frame := posmod(hash(stain), variations)
		var size := Vector2.ONE * stain.w
		canvas.draw_set_transform(center, stain.z)
		canvas.draw_texture_rect_region(BLOOD_STAIN_ATLAS, Rect2(-size * 0.5, size), Rect2(frame * tile, 0, tile, tile))
	canvas.draw_set_transform(Vector2.ZERO)


func _block_ground(game, visible: Rect2) -> void:
	var bounds: Rect2 = game.PLAY_AREA
	_surface(ASPHALT, Rect2(57, bounds.position.y, 130, bounds.size.y), Color("#b8bcb9"))
	_surface(TILES, Rect2(190, bounds.position.y, 38, bounds.size.y), Color("#7f8581"))
	_box(Rect2(223, bounds.position.y, 5, bounds.size.y), Color("#797e75"))
	for row in range(game.HOUSE_ROWS):
		var road := Rect2(230, 686 + row * float(game.LOT_SPACING.y), bounds.end.x - 230, 86)
		if visible.intersects(road):
			_surface(ASPHALT, road, Color("#bdc1bf"))
			_box(Rect2(road.position, Vector2(road.size.x, 4)), Color("#73796f"))
			for x in range(278, int(road.end.x) - 24, 52):
				if x >= visible.position.x - 24 and x < visible.end.x:
					_box(Rect2(x, road.position.y + 43, 23, 2), Color("#7a7969"))
	for column in range(game.HOUSE_COLUMNS - 1):
		var road := Rect2(871 + column * float(game.LOT_SPACING.x), bounds.position.y, 106, bounds.size.y)
		if visible.intersects(road):
			_surface(ASPHALT, road, Color("#b5bbb9"))
			_box(Rect2(road.position, Vector2(4, road.size.y)), Color("#6b726a"))
			_box(Rect2(road.end.x - 4, road.position.y, 4, road.size.y), Color("#6b726a"))
			for y in range(146, int(bounds.end.y) - 24, 52):
				if y >= visible.position.y - 24 and y < visible.end.y:
					_box(Rect2(road.get_center().x, y, 2, 21), Color("#7a7969"))
	if visible.position.x < 230:
		for y in range(208, 351, 47):
			_line(Vector2(66, y), Vector2(90, y + 10), Color(0.19, 0.20, 0.19, 0.55), 2)
		for y in range(146, int(bounds.end.y) - 24, 49):
			_box(Rect2(118, y, 3, 22), Color("#7a7969"))


func _house_floor(house: Rect2, kitchen: Rect2, palette: int) -> void:
	_box(Rect2(house.position + Vector2(6, 8), house.size).grow(3), Color(0.04, 0.05, 0.04, 0.33))
	_surface(BOARDS, house, [Color("#c6c4b9"), Color("#b5b0a6"), Color("#b3b9b0")][palette])
	if kitchen.has_area():
		_surface(TILES, kitchen, Color("#898f87"))


func _planter(rect: Rect2) -> void:
	if rect.size.x >= rect.size.y:
		_prop(PLANTER, rect, Color("#d9ddd0"))
	else:
		_drop_shadow(rect, 0.45)
		canvas.draw_set_transform(rect.get_center(), PI * 0.5)
		var rotated := Vector2(rect.size.y, rect.size.x)
		canvas.draw_texture_rect(PLANTER, Rect2(-rotated * 0.5, rotated), false, Color("#d9ddd0"))
		canvas.draw_set_transform(Vector2.ZERO)


func _street_detail() -> void:
	for center in [Vector2(259, 195), Vector2(289, 257), Vector2(315, 533), Vector2(820, 470),
		Vector2(445, 620), Vector2(580, 678), Vector2(329, 691), Vector2(813, 292),
		Vector2(1011, 685), Vector2(1174, 1033), Vector2(1489, 992), Vector2(1331, 440)]:
		canvas.draw_texture_rect(shadow, Rect2(center - Vector2(22, 11), Vector2(44, 22)), false, Color(1, 1, 1, 0.24))
	_prop(CRATE, Rect2(262, 630, 31, 54), Color("#a9a99b"))


func _shelter(game) -> void:
	var rect: Rect2 = game.SHELTER
	_box(rect, Color(0.19, 0.34, 0.27, 0.30))
	var stocked: bool = game.inventory.has_required_food()
	_outline(rect, GREEN if stocked else Color("#597d6b"), 2)
	_box(Rect2(rect.position + Vector2(0, -23), Vector2(rect.size.x, 23)), Color("#243730"))
	_centered(Vector2(rect.get_center().x, rect.position.y - 7), "УКРЫТИЕ", 12, GREEN)
	var center := rect.get_center()
	_line(center + Vector2(-18, 4), center + Vector2(0, -12), Color("#547362"), 2)
	_line(center + Vector2(0, -12), center + Vector2(18, 4), Color("#547362"), 2)
	_box(Rect2(center - Vector2(11, -3), Vector2(22, 14)), Color("#547362"))


func _wall(rect: Rect2) -> void:
	_box(Rect2(rect.position + Vector2(3, 4), rect.size), Color(0.08, 0.09, 0.08, 0.42))
	_surface(TILES, rect, Color("#777b72"))
	_surface(TILES, rect.grow(-1.5), Color("#a3a49b"))


func _door(door) -> void:
	var rect: Rect2 = door.rect
	var vertical := rect.size.y > rect.size.x
	var pivot := rect.get_center()
	var half := maxf(rect.size.x, rect.size.y) * 0.5
	canvas.draw_set_transform(pivot, PI * 0.5 if vertical else 0.0)
	_box(Rect2(-half, -6, half * 2.0, 12), Color("#393831"))
	for x in [-half, half - 3]:
		_box(Rect2(x, -8, 3, 16), Color("#b1a189"))
	if door.state == door.State.OPEN:
		var inward: Vector2 = door.house.get_center() - pivot
		var side := 1.0 if door.interior else signf(inward.dot(Vector2.LEFT if vertical else Vector2.DOWN))
		_line(Vector2(-half + 3, 0), Vector2(-half + 3, side * 31.0), Color("#7b8f6f"), 5)
		_line(Vector2(-half + 5, side * 2.0), Vector2(-half + 5, side * 30.0), Color("#a1ae86"))
	elif door.state == door.State.BROKEN:
		for i in range(5):
			var chip := Vector2(-half + 7 + i * 9, (i * 13) % 25 - 12)
			_line(chip, chip + Vector2(6, 3 if i % 2 == 0 else -4), Color("#b18866"), 3)
	else:
		var tone := YELLOW if door.flash > 0.0 else Color("#ae7953")
		_box(Rect2(-half + 3, -5, half * 2.0 - 6, 10), tone)
		_line(Vector2(-half + 4, -3), Vector2(half - 4, -3), Color("#c79973"))
		_box(Rect2(half - 12, -2, 4, 4), RED if door.state == door.State.JAMMED else PAPER)
		for crack in range(3 - int(door.strength)):
			var x := -10.0 + crack * 9.0
			_line(Vector2(x, -4), Vector2(x + 5, 3), Color("#50352b"), 2)
	canvas.draw_set_transform(Vector2.ZERO)


func _window(opening, highlighted: bool) -> void:
	var rect: Rect2 = opening.rect
	var vertical := rect.size.y > rect.size.x
	var half := maxf(rect.size.x, rect.size.y) * 0.5
	var open: bool = opening.state == opening.State.OPEN
	canvas.draw_set_transform(rect.get_center(), PI * 0.5 if vertical else 0.0)
	_box(Rect2(-half, -7, half * 2, 14), Color("#303f41"))
	var trim := GREEN if highlighted else Color("#768b89")
	_box(Rect2(-half, -7, 4, 14), trim)
	_box(Rect2(half - 4, -7, 4, 14), trim)
	if open:
		var inward: Vector2 = opening.house.get_center() - rect.get_center()
		var side := signf(inward.dot(Vector2.LEFT if vertical else Vector2.DOWN))
		_line(Vector2(-half + 4, 0), Vector2(-half + 4, side * 23), trim, 3)
		_line(Vector2(half - 4, 0), Vector2(half - 4, side * 23), trim, 3)
		_line(Vector2(-half + 4, side * 23), Vector2(half - 4, side * 23), trim, 2)
		_line(Vector2(-half + 4, 5), Vector2(half - 4, 5), Color("#526a69"), 2)
	elif opening.state == opening.State.BROKEN:
		for i in range(6):
			var x := -half + 5.0 + (i + 0.5) * (half * 2.0 - 10.0) / 6.0
			var y := 4.0 if i % 2 == 0 else -3.0
			canvas.draw_colored_polygon(PackedVector2Array([Vector2(x - 2, y), Vector2(x + 3, y - 2), Vector2(x + 1, y + 3)]), Color("#a9c3b5"))
	else:
		_box(Rect2(-half + 4, -4, half * 2 - 8, 8), Color("#618785"))
		_line(Vector2(-half + 7, -3), Vector2(half - 7, -3), Color("#a9c3b5"), 1)
		_box(Rect2(-1, -5, 2, 10), trim)
		if opening.state == opening.State.JAMMED:
			_box(Rect2(-3, -2, 6, 4), RED)
	canvas.draw_set_transform(Vector2.ZERO)


func _crate(rect: Rect2) -> void:
	_prop(CRATE, rect, Color("#cfccbe"))


func _kitchen_fixture(fixture, highlighted: bool) -> void:
	var rect: Rect2 = fixture.rect
	if fixture.title == "Холодильник":
		_fridge_top(rect)
	else:
		_cabinet_top(rect)
	if highlighted:
		_outline(rect.grow(3), GREEN, 2)


func _fridge_top(rect: Rect2) -> void:
	_prop(FRIDGE, rect, Color("#d9ded8"))


func _cabinet_top(rect: Rect2) -> void:
	_prop(CABINET, rect)


func _kitchen_sink(rect: Rect2, highlighted: bool) -> void:
	_prop(SINK, rect, Color("#c7ccc6"))
	if highlighted:
		_outline(rect.grow(3), Color(GREEN, 0.78), 2)


func _rest_furniture(place, highlighted: bool) -> void:
	var rect: Rect2 = place.rect
	_prop(BED if place.is_bed else SOFA, rect)
	if highlighted:
		_outline(rect.grow(3), Color(GREEN, 0.78), 2)


func _actor(position: Vector2, direction: Vector2, stride: float, sprite: Texture2D, size: Vector2,
		tint := Color.WHITE, lying := false) -> void:
	var sway := 0.0 if lying else sin(stride)
	var lifted := Vector2(0.1 * sin(stride * 2.0), 0.8 * sway)
	canvas.draw_set_transform(position, direction.angle() + 0.035 * sway)
	var bounds := Rect2(-size * 0.5, size)
	_drop_shadow(bounds.grow(2), 0.55)
	if not lying and stride > 0.0:
		for foot in [-1.0, 1.0]:
			var step := Vector2(-13 + 2.9 * sway * foot, 4.3 * foot)
			canvas.draw_texture_rect(shadow, Rect2(step - Vector2(6, 3), Vector2(12, 6)), false, Color(1, 1, 1, 0.74))
	canvas.draw_texture_rect(sprite, Rect2(bounds.position + lifted, size), false, tint)
	canvas.draw_set_transform(Vector2.ZERO)


func _player(game) -> void:
	var position: Vector2 = game.player_position
	if game.resting_at != null:
		_resting_player(position, game.resting_at.is_bed)
		return
	var facing: Vector2 = game.player_facing
	var reach: float = game.ATTACK_RANGE
	if game.integrity > 0 and game.mouse_aim:
		var aim_point := position + facing * (reach * 0.6)
		_line(position + facing * (reach / 3.5), aim_point, Color(PAPER, 0.27))
		canvas.draw_circle(aim_point, 1.5, Color(PAPER, 0.46), false, 1.0, true)
	var tint := Color("#ffad94") if game.player_flash > 0.48 else Color.WHITE
	if game.player_health == 0:
		_actor(position, facing, 0.0, SURVIVOR_RESTING, Vector2(54, 22), tint, true)
		return
	_actor(position, facing, game.player_stride, SURVIVOR, Vector2(31, 32), tint)
	var angle := facing.angle() - 0.24
	if game.attack_left > 0.0:
		var progress: float = 1.0 - game.attack_left / game.ATTACK_TIME
		angle = game.swing_direction.angle() + lerpf(-1.05, 1.0, progress)
		canvas.draw_arc(position, reach * (43.0 / 70.0), angle - 0.22, angle + 0.42, 14, Color(PAPER, 0.35 * (1.0 - progress)), 1.2, true)
	if game.integrity > 0 or game.attack_left > 0.0:
		canvas.draw_set_transform(position, angle)
		_crowbar(Vector2(13, 12), game.integrity <= game.LOW_INTEGRITY, 0.5)
		canvas.draw_set_transform(Vector2.ZERO)


func _resting_player(position: Vector2, lying: bool) -> void:
	if lying:
		_actor(position, Vector2.UP, 0.0, SURVIVOR_RESTING, Vector2(57, 23), Color.WHITE, true)
	else:
		_actor(position, Vector2.DOWN, 0.0, SURVIVOR, Vector2(28, 26))


func _crowbar(position: Vector2, worn: bool, scale_factor := 1.0) -> void:
	var tint := Color("#a99a8b") if worn else Color("#e2d3c2")
	canvas.draw_texture_rect(CROWBAR, Rect2(position - Vector2(16, 3) * scale_factor, Vector2(35, 7) * scale_factor), false, tint)


func _impact(game) -> void:
	if game.impact_left <= 0.0:
		return
	var fade: float = game.impact_left / float(game.WEAPON_RULES.impact_flash)
	for i in range(6):
		var ray := Vector2.RIGHT.rotated(i * TAU / 6.0 + 0.3)
		var start: Vector2 = game.impact_position + ray * (16.0 - 10.0 * fade)
		_line(start, start + ray * (3.0 + 2.0 * fade), Color(PAPER, fade * 0.72), 1.2)


func _world_tip(message: String) -> void:
	var center := Vector2(600, 685)
	var width := _text_width(message, 16) + 36
	var rect := Rect2(center - Vector2(width * 0.5, 18), Vector2(width, 36))
	_box(rect, Color("#1c2929"))
	_outline(rect, Color("#576a63"))
	_centered(center + Vector2(0, 6), message, 16, PAPER)


func _player_panel(title: String, mouse: Vector2) -> void:
	var rect := Inventory.FRAME
	_box(rect, PANEL)
	_outline(rect, FRAME)
	_box(Rect2(rect.position, Vector2(rect.size.x, 3)), GREEN)
	_text(Vector2(268, 195), title, 28, PAPER)
	_button(Inventory.CLOSE_BUTTON, "×", Inventory.CLOSE_BUTTON.has_point(mouse), false)


func _character(game, mouse: Vector2) -> void:
	_player_panel("Персонаж", mouse)
	var health: float = float(game.player_health) / game.MAX_HEALTH
	var stamina: float = game.stamina / game.MAX_STAMINA
	_character_stat("Здоровье", "%d / %d" % [game.player_health, game.MAX_HEALTH], health, 260, GREEN if health > 0.32 else RED)
	_character_stat("Голод", "%d%%" % floori(game.hunger), game.hunger * 0.01, 330, YELLOW if game.hunger < 90.0 else RED)
	_character_stat("Жажда", "%d%%" % floori(game.thirst), game.thirst * 0.01, 400, Color("#81bec9") if game.thirst < 90.0 else RED)
	_character_stat("Выносливость", "%d / %d" % [floori(game.stamina), game.MAX_STAMINA], stamina, 470, Color("#b6cc86"))
	_line(Vector2(609, 230), Vector2(609, 599), FRAME)
	_text(Vector2(634, 255), "Обращение дробящим оружием", 17, PAPER)
	_text(Vector2(634, 285), "Уровень %d / %d" % [game.blunt_skill.level, game.BluntSkill.max_level()], 15, MUTED)
	var goal: int = game.blunt_skill.next_goal()
	var progress := "%d / %d" % [game.blunt_skill.points, goal] if goal > 0 else "Максимум"
	_right(Vector2(932, 285), progress, 15, PAPER)
	_meter(Rect2(634, 299, 298, 7), float(game.blunt_skill.points) / goal if goal > 0 else 1.0, GREEN)
	var needed := Inventory.required_food_count()
	if needed > 0:
		_text(Vector2(634, 354), "Вернуться в укрытие с припасами", 16, PAPER)
		_text(Vector2(634, 383), "Виды еды в рюкзаке", 15, MUTED)
		_right(Vector2(932, 383), "%d / %d" % [game.inventory.distinct_count(), needed], 15, PAPER)


func _character_stat(label: String, value: String, fraction: float, y: float, tone: Color) -> void:
	_text(Vector2(268, y), label, 17, PAPER)
	_right(Vector2(584, y), value, 17, PAPER)
	_meter(Rect2(268, y + 13, 316, 9), clampf(fraction, 0.0, 1.0), tone)


func _inventory(game, mouse: Vector2) -> void:
	var bag = game.inventory
	var equipment_open: bool = bag.page == Inventory.Page.EQUIPMENT
	_player_panel("Экипировка" if equipment_open else "Инвентарь", mouse)
	var pack_rect: Rect2 = bag.list_rect(Inventory.Side.PACK)
	if equipment_open:
		_text(Vector2(268, 229), "Надето", 16, MUTED)
		_equipment_rows(game, mouse)
		if bag.has_watch(true):
			_button(Inventory.ALARM_BUTTON, game.alarm_button_label(), Inventory.ALARM_BUTTON.has_point(mouse), false)
		var integrity: int = roundi(game.integrity * 10000.0 / game.MAX_INTEGRITY)
		var wear: int = roundi(game.blunt_skill.wear_per_hit() * 10000.0 / game.MAX_INTEGRITY)
		_text(Vector2(268, 631), "Прочность %s   ·   Износ %s" % [_percent(integrity), _percent(wear)], 14, MUTED)
	elif not bag.storage_title.is_empty():
		_text(Vector2(268, 229), _fit_name(bag.storage_title, 16, Inventory.LEFT_LIST.size.x), 16, MUTED)
		_item_rows(bag, Inventory.Side.STORAGE, bag.storage, 0, mouse)
	_text(Vector2(pack_rect.position.x, 229), "Рюкзак", 16, MUTED)
	_right(Vector2(pack_rect.end.x, 229), _pack_weight(bag.weight()), 16, PAPER)
	_item_rows(bag, Inventory.Side.PACK, bag.pack, bag.pack_scroll, mouse)
	if bag.pack.size() > Inventory.VISIBLE_ROWS:
		var thumb_height: float = maxf(14, pack_rect.size.y * Inventory.VISIBLE_ROWS / bag.pack.size())
		var travel: float = (pack_rect.size.y - thumb_height) * bag.pack_scroll / (bag.pack.size() - Inventory.VISIBLE_ROWS)
		_box(Rect2(pack_rect.end.x - 4, pack_rect.position.y + travel, 4, thumb_height), GREEN.darkened(0.31))
	var selected = bag.stack_at(mouse)
	if selected != null:
		_item_details(selected, pack_rect.position.x, pack_rect.size.x)
	var carried = bag.dragged_stack()
	if carried != null:
		var ghost := Rect2(mouse + Vector2(12, 12), Vector2(158, 38))
		_box(ghost, Color("#293b34"))
		_outline(ghost, GREEN)
		_item_icon(carried.product, ghost.position + Vector2(23, 19))
		var name: String = Inventory.item(carried.product).name
		_text(ghost.position + Vector2(44, 24), _fit_name(name, 14, 106), 14, PAPER)


func _item_details(stack, left: float, width: float) -> void:
	var item := Inventory.item(stack.product)
	if Inventory.is_food(stack.product):
		_text(Vector2(left, 576), "Голод −%d%%   ·   Жажда −%d%%" % [item.food, item.water], 14, GREEN)
		_text(Vector2(left, 603), "ПКМ   Выпить" if item.drink else "ПКМ   Съесть", 14, MUTED)
	elif stack.product == Inventory.Product.CROWBAR:
		_text(Vector2(left, 603), _fit_name("ПКМ   Заменить сломанную монтировку", 14, width), 14, MUTED)
	elif Inventory.is_watch(stack.product):
		_text(Vector2(left, 603), "Перетащи в слот аксессуара", 14, MUTED)


func _equipment_rows(game, mouse: Vector2) -> void:
	var bag = game.inventory
	_box(Inventory.LEFT_LIST, INK)
	for i in range(Inventory.EQUIPMENT_LABELS.size()):
		var rect: Rect2 = bag.slot_rect(Inventory.Side.EQUIPMENT, i)
		var hover := rect.has_point(mouse)
		_box(rect, Color("#263931") if hover else (PANEL if i % 2 == 0 else Color("#1c2625")))
		_text(rect.position + Vector2(8, 24), Inventory.EQUIPMENT_LABELS[i], 14, MUTED)
		var stack = bag.equipment[i]
		var name := "—"
		if i == 5:
			name = game.WEAPON_RULES.name if game.integrity > 0 else "Сломана"
		elif stack != null:
			name = Inventory.item(stack.product).name
		_right(Vector2(rect.end.x - 9, rect.position.y + 24), _fit_name(name, 14, 164), 14, PAPER)


func _item_rows(bag, side: int, items: Array, first: int, mouse: Vector2) -> void:
	var bounds: Rect2 = bag.list_rect(side)
	_box(bounds, INK)
	if items.is_empty():
		_text(bounds.position + Vector2(14, 27), "Пусто", 15, MUTED)
	for i in range(first, mini(items.size(), first + Inventory.VISIBLE_ROWS)):
		var row: Rect2 = bag.slot_rect(side, i)
		var hover := row.has_point(mouse)
		_box(row, Color("#263931") if hover else (PANEL if i % 2 == 0 else Color("#1c2625")))
		var stack = items[i]
		if stack == null:
			continue
		var item := Inventory.item(stack.product)
		var amount := "%s кг" % _kilograms(int(item.grams) * stack.quantity)
		if Inventory.is_food(stack.product):
			amount = "×%d   %s" % [stack.quantity, amount]
		_item_icon(stack.product, row.position + Vector2(26, 19))
		_text(row.position + Vector2(52, 24), _fit_name(item.name, 16, row.size.x - 74 - _text_width(amount, 14)), 16, PAPER)
		_right(Vector2(row.end.x - 12, row.position.y + 24), amount, 14, MUTED)


func _item_icon(item: int, point: Vector2) -> void:
	var sprite: Texture2D = ITEM_ICONS[item]
	var size := sprite.get_size()
	size *= minf(37.0 / size.x, 27.0 / size.y)
	canvas.draw_texture_rect(sprite, Rect2(point - size * 0.5, size), false)


func _fit_name(item_name: String, font_size: int, width: float) -> String:
	if _text_width(item_name, font_size) <= width:
		return item_name
	var length := item_name.length()
	while length > 0 and _text_width(item_name.left(length) + "…", font_size) > width:
		length -= 1
	return item_name.left(length) + "…"


func _percent(hundredths: int) -> String:
	return ("%.2f" % (hundredths / 100.0)).replace(".", ",") + "%"


func _kilograms(grams: int) -> String:
	return ("%.2f" % (grams / 1000.0)).replace(".", ",")


func _pack_weight(grams: int) -> String:
	return "%s / %s кг" % [_kilograms(grams), _kilograms(Inventory.weight_limit())]





func _meter(rect: Rect2, fill: float, tone: Color) -> void:
	_box(rect, FAINT)
	if fill > 0.0:
		_box(Rect2(rect.position, Vector2(rect.size.x * fill, rect.size.y)), tone)





func _end_screen(game) -> void:
	var escaped: bool = game.round_state == game.RoundState.ESCAPED
	var tone := GREEN if escaped else RED
	_box(game.VIEW_AREA, Color(INK, 0.73))
	var modal := Rect2(405, 329, 390, 226)
	_box(modal, PANEL)
	_outline(modal, FRAME)
	_box(Rect2(modal.position, Vector2(modal.size.x, 3)), tone)
	_centered(Vector2(600, 397), "Ты выжил" if escaped else "Ты погиб", 32, PAPER)
	_centered(Vector2(600, 434), "Припасы доставлены в укрытие." if escaped else game.death_reason, 16, MUTED)
	var hovered: bool = game.END_BUTTON.has_point(game.get_local_mouse_position())
	_button(game.END_BUTTON, "Новая вылазка", hovered, true)


func _button(rect: Rect2, label_text: String, hovered: bool, primary: bool) -> void:
	var fill := Color("#304039") if primary else PANEL
	_box(rect, fill.lightened(0.12) if hovered else fill)
	_outline(rect, GREEN.darkened(0.38) if primary else FRAME)
	_centered(rect.get_center() + Vector2(0, 6), label_text, 16, PAPER)


func _text(position: Vector2, content: String, size: int, color: Color) -> void:
	canvas.draw_string(font, position, content, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _text_width(content: String, size: int) -> float:
	return font.get_string_size(content, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


func _centered(position: Vector2, content: String, size: int, color: Color) -> void:
	_text(position - Vector2(_text_width(content, size) * 0.5, 0), content, size, color)


func _right(position: Vector2, content: String, size: int, color: Color) -> void:
	_text(position - Vector2(_text_width(content, size), 0), content, size, color)


func _surface(texture: Texture2D, rect: Rect2, tint: Color) -> void:
	canvas.draw_texture_rect(texture, rect, true, tint)


func _drop_shadow(rect: Rect2, opacity: float) -> void:
	var shadow_rect := Rect2(rect.position + Vector2(2, 4), rect.size).grow(5)
	canvas.draw_texture_rect(shadow, shadow_rect, false, Color(1.0, 1.0, 1.0, opacity))


func _prop(texture: Texture2D, rect: Rect2, tint := Color.WHITE) -> void:
	_drop_shadow(rect, 0.45)
	canvas.draw_texture_rect(texture, rect, false, tint)


func _box(rect: Rect2, color: Color) -> void:
	canvas.draw_rect(rect, color)


func _outline(rect: Rect2, color: Color, width: float = 1.0) -> void:
	canvas.draw_rect(rect, color, false, width)


func _line(from: Vector2, to: Vector2, color: Color, width: float = 1.0) -> void:
	canvas.draw_line(from, to, color, width, true)
