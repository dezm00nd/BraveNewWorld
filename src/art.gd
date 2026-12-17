extends RefCounted

const Inventory = preload("res://inventory.gd")
const Clothing = preload("res://clothing.gd")
const SkillLevels = preload("res://skill_levels.gd")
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
const NEED_COLORS := [GREEN, YELLOW, ORANGE, RED]
const HUNGER_LABELS := ["Сыт", "Слегка голоден", "Голоден", "Умираю с голода"]
const THIRST_LABELS := ["", "Лёгкая жажда", "Сильная жажда", "Умираю от жажды"]
const HUD_BUTTONS := [
	[Inventory.CHARACTER_BUTTON, Inventory.Page.CHARACTER, "Персонаж · C"],
	[Inventory.EQUIPMENT_BUTTON, Inventory.Page.EQUIPMENT, "Экипировка · I"],
	[Inventory.PACK_BUTTON, Inventory.Page.PACK, "Инвентарь · B"],
]

var canvas: Node2D
var font := ThemeDB.fallback_font
var shadow := GradientTexture2D.new()
var clothing := Clothing.new()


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
		if game.clothing_target != null:
			var action := "Починка одежды" if game.clothing_action == Inventory.ItemAction.REPAIR else "Разбор одежды"
			_world_tip("%s · %d с · Esc — отменить" % [action, ceili(game.clothing_action_left)])
		elif game.notice_left > 0.0:
			_world_tip(game.notice)
	else:
		var context: String = game.interaction_prompt()
		if not context.is_empty():
			_world_tip(context)
	_hud(game, mouse)
	if inventory.menu_stack != null:
		_item_menu(inventory, mouse)
	if game.window_menu_target != null:
		var rect: Rect2 = game.window_menu_rect
		var hovered := rect.has_point(mouse)
		_box(Rect2(rect.position + Vector2(2, 3), rect.size), Color(INK, 0.72))
		_box(rect, Color("#344b44") if hovered else PANEL)
		_outline(rect, FRAME)
		_text(rect.position + Vector2(12, 24), game.window_action(game.window_menu_target), 16, PAPER)


func _hud(game, mouse: Vector2) -> void:
	var health: float = float(game.player_health) / game.MAX_HEALTH
	var stamina: float = game.stamina / game.MAX_STAMINA
	_meter(Rect2(24, 24, 154, 8), health, GREEN if health > 0.32 else RED)
	_meter(Rect2(24, 41, 154, 8), stamina, Color("#b6cc86") if game.stamina >= game.SWING_COST else ORANGE)
	_needs_hud(game.need_level(game.hunger), game.need_level(game.thirst), mouse)
	var watch: String = game.watch_readout()
	if not watch.is_empty():
		var width := _text_width(watch, 19) + 24.0
		_box(Rect2(1176 - width, 24, width, 33), Color(INK, 0.84))
		_right(Vector2(1164, 47), watch, 19, PAPER)
	_hud_toolbar(game.inventory.page, mouse)


func _hud_toolbar(page: int, mouse: Vector2) -> void:
	var tooltip := ""
	for button in HUD_BUTTONS:
		var rect: Rect2 = button[0]
		var target: int = button[1]
		var hovered := rect.has_point(mouse)
		var selected := target == page
		var fill := Color("#35554b") if selected else (Color("#2b3a3b") if hovered else Color(PANEL, 0.92))
		_box(rect, fill)
		if selected:
			_box(Rect2(rect.position + Vector2(7, rect.size.y - 3), Vector2(rect.size.x - 14, 2)), GREEN)
		_hud_icon(rect.get_center(), target, PAPER if selected or hovered else Color("#c8d0c8"))
		if hovered:
			tooltip = button[2]
	var strip := Inventory.CHARACTER_BUTTON.merge(Inventory.PACK_BUTTON)
	_outline(strip, FRAME)
	for rect in [Inventory.EQUIPMENT_BUTTON, Inventory.PACK_BUTTON]:
		_line(rect.position, rect.position + Vector2(0, rect.size.y), FRAME)
	if not tooltip.is_empty():
		var width := _text_width(tooltip, 14) + 16.0
		_box(Rect2(strip.end.x - width, strip.position.y - 30, width, 24), Color(INK, 0.94))
		_text(Vector2(strip.end.x - width + 8, strip.position.y - 13), tooltip, 14, PAPER)


func _hud_icon(center: Vector2, page: int, tone: Color) -> void:
	canvas.draw_set_transform(center)
	match page:
		Inventory.Page.CHARACTER:
			canvas.draw_arc(Vector2(0, -5), 3.4, 0.0, TAU, 20, tone, 1.7, true)
			canvas.draw_polyline(PackedVector2Array([
				Vector2(-8, 8), Vector2(-8, 5), Vector2(-6, 2), Vector2(-3, 1),
				Vector2(3, 1), Vector2(6, 2), Vector2(8, 5), Vector2(8, 8), Vector2(-8, 8),
			]), tone, 1.7, true)
		Inventory.Page.EQUIPMENT:
			canvas.draw_polyline(PackedVector2Array([
				Vector2(-4, -8), Vector2(-10, -5), Vector2(-8, 0), Vector2(-5, -1),
				Vector2(-5, 8), Vector2(5, 8), Vector2(5, -1), Vector2(8, 0),
				Vector2(10, -5), Vector2(4, -8), Vector2(2, -6), Vector2(-2, -6), Vector2(-4, -8),
			]), tone, 1.7, true)
		Inventory.Page.PACK:
			canvas.draw_arc(Vector2(0, -6), 3, PI, TAU, 12, tone, 1.7, true)
			canvas.draw_polyline(PackedVector2Array([
				Vector2(-4, -6), Vector2(4, -6), Vector2(7, -3), Vector2(7, 7),
				Vector2(5, 9), Vector2(-5, 9), Vector2(-7, 7), Vector2(-7, -3), Vector2(-4, -6),
			]), tone, 1.7, true)
			canvas.draw_rect(Rect2(-4, 1, 8, 5), tone, false, 1.35, true)
	canvas.draw_set_transform(Vector2.ZERO)


func _needs_hud(hunger_level: int, thirst_level: int, mouse: Vector2) -> void:
	var food_icon := Rect2(24, 59, 34, 34)
	var water_icon := Rect2(64, 59, 34, 34)
	_need_icon(food_icon.get_center(), hunger_level, false)
	if thirst_level > 0:
		_need_icon(water_icon.get_center(), thirst_level, true)
	var label := ""
	if food_icon.has_point(mouse):
		label = HUNGER_LABELS[hunger_level]
	elif thirst_level > 0 and water_icon.has_point(mouse):
		label = THIRST_LABELS[thirst_level]
	if not label.is_empty():
		_box(Rect2(24, 99, _text_width(label, 15) + 16, 25), Color(INK, 0.92))
		_text(Vector2(32, 117), label, 15, PAPER)


func _need_icon(center: Vector2, level: int, water: bool) -> void:
	var tone: Color = NEED_COLORS[level]
	canvas.draw_circle(center, 16.0, Color(INK, 0.88), true, -1.0, true)
	canvas.draw_arc(center, 16.0, 0.0, TAU, 36, Color(tone, 0.72), 1.3, true)
	var symbol := center + Vector2(0, -3)
	if water:
		var drop := PackedVector2Array([
			symbol + Vector2(0, -9), symbol + Vector2(4, -3), symbol + Vector2(6, 1),
			symbol + Vector2(5, 5), symbol + Vector2(2, 7), symbol + Vector2(-2, 7),
			symbol + Vector2(-5, 5), symbol + Vector2(-6, 1), symbol + Vector2(-4, -3),
		])
		canvas.draw_colored_polygon(drop, tone)
		canvas.draw_arc(symbol + Vector2(0, 1), 3.5, 1.9, 3.0, 8, Color(INK, 0.66), 1.2, true)
	else:
		canvas.draw_arc(symbol + Vector2(3, 0), 6.3, 0.0, TAU, 24, tone, 1.8, true)
		canvas.draw_arc(symbol + Vector2(3, 0), 3.3, 0.0, TAU, 16, Color(tone, 0.62), 1.1, true)
		for x in [-11, -9, -7]:
			canvas.draw_line(symbol + Vector2(x, -7), symbol + Vector2(x, -2), tone, 1.15, true)
		canvas.draw_line(symbol + Vector2(-11, -2), symbol + Vector2(-7, -2), tone, 1.2, true)
		canvas.draw_line(symbol + Vector2(-9, -2), symbol + Vector2(-9, 7), tone, 1.4, true)
	for i in range(level):
		var dot := center + Vector2((i - (level - 1) * 0.5) * 5.5, 10.0)
		canvas.draw_circle(dot, 1.6, tone, true, -1.0, true)


func render_world(game, layer: Node2D) -> void:
	canvas = layer
	var visible := Rect2(game.camera_origin, game.VIEW_AREA.size).grow(25)
	var tile := GRASS.get_size()
	var start := (visible.position / tile).floor() * tile
	var end := (visible.end / tile).ceil() * tile
	_surface(GRASS, Rect2(start, end - start), Color("#a8aba3"))
	game.landscape.draw_ground(canvas, visible)
	if visible.intersects(game.SETTLEMENT_AREA):
		_surface(GRASS, game.SETTLEMENT_AREA, Color("#a8aba3"))
		_block_ground(game, visible)
		if game.settings.values.details:
			_street_detail()
	game.landscape.draw_plants(canvas, visible, game.player_position, false)
	for i in range(game.house_bounds.size()):
		var house: Rect2 = game.house_bounds[i]
		if visible.intersects(house.grow(35)):
			_house_floor(house, game.kitchen_floors[i], i % 3)

	_shelter(game)
	_draw_blood_stains(game.blood_stains, visible.grow(4))
	for ground in game.ground_items:
		if visible.has_point(ground.position):
			canvas.draw_circle(ground.position, 13.0, Color(INK, 0.72), true, -1.0, true)
			if ground == game.nearby:
				canvas.draw_circle(ground.position, 15.0, GREEN, false, 1.3, true)
			_item_icon(ground.stack, ground.position)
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
			_window(opening, opening == game.nearby or opening == game.window_menu_target)
		else:
			_door(opening)
	for zombie in game.zombies:
		if not visible.grow(32).has_point(zombie.position):
			continue
		if zombie.fall_left > 0.0:
			_falling_zombie(zombie, 1.0 - zombie.fall_left / game.ZOMBIE_FALL_TIME)
			continue
		if zombie.rise_left > 0.0:
			_falling_zombie(zombie, zombie.rise_left / game.ZOMBIE_RISE_TIME, true)
			continue
		if zombie.health > 0 and zombie.prone_left <= 0.0:
			continue
		var ground_tint := Color("#f4ad96") if zombie.health > 0 and zombie.hit_flash > 0.0 else Color.WHITE
		_actor(zombie.position, zombie.facing, 0.0, ZOMBIE_BODY, Vector2(50, 25), ground_tint, true, zombie.visible_outfit(), zombie.visible_shoes())
		if zombie.has_loot():
			var center: Vector2 = zombie.position + Vector2(0, -21)
			_box(Rect2(center - Vector2(3, 3), Vector2(6, 6)), GREEN if zombie == game.nearby else MUTED)
	for zombie in game.zombies:
		if zombie.health <= 0 or zombie.fall_left > 0.0 or zombie.prone_left > 0.0 or zombie.rise_left > 0.0:
			continue
		var tint := Color("#f4ad96") if zombie.hit_flash > 0.0 else Color.WHITE
		if zombie.climb != null:
			if visible.has_point(zombie.climb.position()):
				_climber(zombie.climb, true, tint, zombie.visible_outfit(), zombie.visible_shoes())
		elif visible.has_point(zombie.position):
			if zombie.shove_left > 0.0:
				_shove_recoil(zombie, 1.0 - zombie.shove_left / game.SHOVE_RECOIL_TIME, tint)
			else:
				_actor(zombie.position, zombie.facing, zombie.stride, ZOMBIE, Vector2(34, 31), tint, false, zombie.visible_outfit(), zombie.visible_shoes())
			if zombie.alert > 0.0:
				canvas.draw_circle(zombie.position + Vector2(0, -24), 2.7, ORANGE, true, -1, true)
	_player(game)
	game.landscape.draw_plants(canvas, visible, game.player_position, true)
	_impact(game)
	if not game.PLAY_AREA.encloses(visible):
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
	var bounds: Rect2 = game.SETTLEMENT_AREA
	_surface(ASPHALT, game.settlement_roads[0], Color("#b8bcb9"))
	_surface(TILES, Rect2(190, bounds.position.y, 38, bounds.size.y), Color("#7f8581"))
	_box(Rect2(223, bounds.position.y, 5, bounds.size.y), Color("#797e75"))
	for row in range(game.HOUSE_ROWS):
		var road: Rect2 = game.settlement_roads[1 + row]
		if visible.intersects(road):
			_surface(ASPHALT, road, Color("#bdc1bf"))
			_box(Rect2(road.position, Vector2(road.size.x, 4)), Color("#73796f"))
			for x in range(278, int(road.end.x) - 24, 52):
				if x >= visible.position.x - 24 and x < visible.end.x:
					_box(Rect2(x, road.position.y + 43, 23, 2), Color("#7a7969"))
	for column in range(game.HOUSE_COLUMNS - 1):
		var road: Rect2 = game.settlement_roads[1 + game.HOUSE_ROWS + column]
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
		for crack in range(_crack_count(door)):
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
		for crack in range(_crack_count(opening)):
			var x := -half * 0.53 + crack * half * 0.53
			_line(Vector2(x, -4), Vector2(x + 4, 0), Color("#c6d6c9"))
			_line(Vector2(x + 4, 0), Vector2(x + 2, 4), Color("#c6d6c9"))
		_box(Rect2(-1, -5, 2, 10), trim)
		if opening.state == opening.State.JAMMED:
			_box(Rect2(-3, -2, 6, 4), RED)
	canvas.draw_set_transform(Vector2.ZERO)


func _crack_count(opening) -> int:
	var remaining: float = float(opening.strength) / opening.max_strength()
	return clampi(ceili((1.0 - remaining) * 3.0), 0, 3)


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
	if place.back_at_bottom:
		_drop_shadow(rect, 0.45)
		canvas.draw_set_transform(rect.get_center(), PI)
		canvas.draw_texture_rect(SOFA, Rect2(-rect.size * 0.5, rect.size), false)
		canvas.draw_set_transform(Vector2.ZERO)
	else:
		_prop(BED if place.is_bed else SOFA, rect)
	if highlighted:
		_outline(rect.grow(3), Color(GREEN, 0.78), 2)


func _actor(position: Vector2, direction: Vector2, stride: float, sprite: Texture2D, size: Vector2,
		tint := Color.WHITE, lying := false, outfit := Vector4i(-1, -1, 0, 0), footwear := -1) -> void:
	var sway := 0.0 if lying else sin(stride)
	var lifted := Vector2(0.1 * sin(stride * 2.0), 0.8 * sway)
	canvas.draw_set_transform(position, direction.angle() + 0.035 * sway)
	var bounds := Rect2(-size * 0.5, size)
	_drop_shadow(bounds.grow(2), 0.55)
	if not lying and stride > 0.0:
		for foot in [-1.0, 1.0]:
			var step := Vector2(-13 + 2.9 * sway * foot, 4.3 * foot)
			canvas.draw_texture_rect(shadow, Rect2(step - Vector2(6, 3), Vector2(12, 6)), false, Color(1, 1, 1, 0.74))
	clothing.draw(canvas, sprite, Rect2(bounds.position + lifted, size), tint, outfit, footwear)
	canvas.draw_set_transform(Vector2.ZERO)


func _player(game) -> void:
	var position: Vector2 = game.player_position
	var outfit: Vector4i = game.inventory.outfit()
	if game.player_climb != null and game.player_health > 0:
		_climber(game.player_climb, false, Color.WHITE, outfit)
		return
	if game.resting_at != null:
		_resting_player(position, game.resting_at, outfit)
		return
	var facing: Vector2 = game.player_facing
	var reach: float = game.ATTACK_RANGE
	if game.integrity > 0 and game.mouse_aim:
		var aim_point := position + facing * (reach * 0.6)
		_line(position + facing * (reach / 3.5), aim_point, Color(PAPER, 0.27))
		canvas.draw_circle(aim_point, 1.5, Color(PAPER, 0.46), false, 1.0, true)
	var tint := Color("#ffad94") if game.player_flash > 0.48 else Color.WHITE
	if game.player_health == 0:
		_actor(position, facing, 0.0, SURVIVOR_RESTING, Vector2(54, 22), tint, true, outfit)
		return
	if game.unarmed_left > 0.0 and not game.stomping:
		_shove_pose(game, position, facing, tint, outfit)
		return
	_actor(position, facing, game.player_stride, SURVIVOR, Vector2(31, 32), tint, false, outfit)
	if game.unarmed_left > 0.0:
		_stomp_pose(game, position, facing)
	var angle := facing.angle() - 0.24
	if game.attack_left > 0.0:
		var progress: float = 1.0 - game.attack_left / game.ATTACK_TIME
		angle = game.swing_direction.angle() + lerpf(-1.05, 1.0, progress)
		canvas.draw_arc(position, reach * (43.0 / 70.0), angle - 0.22, angle + 0.42, 14, Color(PAPER, 0.35 * (1.0 - progress)), 1.2, true)
	if game.integrity > 0 or game.attack_left > 0.0:
		canvas.draw_set_transform(position, angle)
		_crowbar(Vector2(13, 12), game.integrity <= game.LOW_INTEGRITY, 0.5)
		canvas.draw_set_transform(Vector2.ZERO)


func _stomp_pose(game, position: Vector2, facing: Vector2) -> void:
	var time: float = 1.0 - game.unarmed_left / game.UNARMED_TIME
	var reach := sin(PI * smoothstep(0.0, 0.83, time))
	var foot: Vector2 = position.lerp(game.stomp_contact, reach)
	var size := Vector2(12, 6) * reach
	canvas.draw_set_transform(foot, facing.angle())
	_box(Rect2(-size * 0.5, size), Color("#2b301f"))
	canvas.draw_set_transform(Vector2.ZERO)


func _shove_pose(game, position: Vector2, facing: Vector2, tint: Color, outfit: Vector4i) -> void:
	var t: float = 1.0 - game.unarmed_left / game.UNARMED_TIME
	var windup := smoothstep(0.0, 0.17, t) * (1.0 - smoothstep(0.17, game.SHOVE_CONTACT, t))
	var extension := smoothstep(0.17, game.SHOVE_CONTACT, t) * (1.0 - smoothstep(0.47, 1.0, t))
	var step := smoothstep(0.06, 0.36, t) * (1.0 - smoothstep(0.56, 1.0, t))
	var torso := Vector2(6.5 * extension - 3.5 * windup, 0)
	var reach: float = game.shove_reach
	canvas.draw_set_transform(position, facing.angle())
	_drop_shadow(Rect2(Vector2(-17, -14) + torso * 0.5, Vector2(35, 28)), 0.54)
	_draw_boot(Vector2(-13.0 - 3.0 * windup, 5.5), Color("#282a24"))
	_draw_boot(Vector2(-12.0 + 12.0 * step, -6.0), Color("#30332b"))
	if game.integrity > 0:
		_crowbar(torso + Vector2(-7, 12), game.integrity <= game.LOW_INTEGRITY, 0.5)
	clothing.draw(canvas, SURVIVOR, Rect2(Vector2(-15.5, -16) + torso, Vector2(31, 32)), tint, outfit)
	var skin := Color("#bb9b79")
	var sleeve := Clothing.shirt_tone(outfit.x) if outfit.x >= 0 else skin
	var sleeve_length: float = [1.0, 0.67, 0.36, 0.0][Clothing.wear_stage(outfit.z)]
	var arm_opacity := smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.74, 1.0, t))
	for side in [-1.0, 1.0]:
		var shoulder := torso + Vector2(3.0, side * 8.0)
		var elbow := torso + Vector2(lerpf(-1.5, 10.0, extension), side * lerpf(12.5, 7.0, extension))
		var palm := Vector2(lerpf(torso.x + 7.0 - 4.0 * windup, reach, extension), side * lerpf(9.5, 6.0, extension))
		canvas.draw_polyline(PackedVector2Array([shoulder, elbow, palm]), Color(INK, 0.72 * arm_opacity), 5.8, true)
		canvas.draw_line(shoulder, elbow, Color(skin.darkened(0.24) * tint, arm_opacity), 4.6, true)
		canvas.draw_line(elbow, palm, Color(skin.darkened(0.10) * tint, arm_opacity), 3.8, true)
		if sleeve_length > 0.0:
			canvas.draw_line(shoulder, shoulder.lerp(elbow, sleeve_length), Color(sleeve.darkened(0.24) * tint, arm_opacity), 4.6, true)
		if sleeve_length == 1.0:
			canvas.draw_line(elbow, palm, Color(sleeve.darkened(0.10) * tint, arm_opacity), 3.8, true)
		canvas.draw_circle(palm, 2.4, Color(skin * tint, arm_opacity), true, -1.0, true)
	canvas.draw_set_transform(Vector2.ZERO)


func _shove_recoil(zombie, progress: float, tint: Color) -> void:
	var direction: Vector2 = zombie.shove_direction
	var facing: Vector2 = zombie.facing
	var balance := 1.0 - smoothstep(0.15, 1.0, progress)
	var stumble := sin(TAU * progress) * balance
	var lean := direction.rotated(-facing.angle()) * (5.0 * balance)
	var size := Vector2(34, 31) + Vector2(3.0, -1.5) * balance
	canvas.draw_set_transform(zombie.position, facing.angle() + stumble * 0.17)
	_drop_shadow(Rect2(-size * 0.5, size), 0.51)
	_draw_boot(Vector2(-12.0 - 7.0 * stumble, -5.0), Color("#2d3234"))
	_draw_boot(Vector2(-13.0 + 7.0 * stumble, 6.0), Color("#292e31"))
	clothing.draw(canvas, ZOMBIE, Rect2(-size * 0.5 + lean, size), tint, zombie.visible_outfit(), zombie.visible_shoes())
	canvas.draw_set_transform(Vector2.ZERO)


func _draw_boot(point: Vector2, color: Color) -> void:
	canvas.draw_colored_polygon(PackedVector2Array([
		point + Vector2(-5, -2), point + Vector2(4, -2.5), point + Vector2(6, 0),
		point + Vector2(4, 2.5), point + Vector2(-5, 2),
	]), color)


func _falling_zombie(zombie, progress: float, rising := false) -> void:
	var upright: Vector2 = zombie.fall_facing
	var lying: Vector2 = zombie.facing
	var position: Vector2 = zombie.position if rising else zombie.fall_origin.lerp(zombie.position, smoothstep(0.0, 0.72, progress))
	var tip := smoothstep(0.06, 0.79, progress)
	var angle := lerp_angle(upright.angle(), lying.angle(), tip)
	var settle := sin(PI * smoothstep(0.72, 1.0, progress))
	var size := Vector2(34, 31).lerp(Vector2(50, 25), tip) + Vector2(2, -2) * settle
	var blend := smoothstep(0.28, 0.77, progress)
	canvas.draw_set_transform(position, angle)
	_drop_shadow(Rect2(-size * 0.5, size).grow(2), lerpf(0.48, 0.55, tip))
	var pose := Rect2(-size * 0.5 + Vector2(-2.0 * sin(PI * tip), 0), size)
	var outfit: Vector4i = zombie.visible_outfit()
	var shoes: int = zombie.visible_shoes()
	clothing.draw(canvas, ZOMBIE_BODY, pose, Color(1, 1, 1, blend), outfit, shoes)
	clothing.draw(canvas, ZOMBIE, pose, Color(1, 0.83 + tip * 0.17, 0.8 + tip * 0.2, 1.0 - blend), outfit, shoes)
	canvas.draw_set_transform(Vector2.ZERO)


func _climber(climb, zombie: bool, tint: Color, outfit: Vector4i, footwear := -1) -> void:
	var t: float = climb.progress
	var center: Vector2 = climb.position()
	var direction: Vector2 = climb.direction
	var crossing := sin(PI * smoothstep(0.20, 0.91, t))
	var brace := sin(PI * smoothstep(0.0, 0.31, t))
	var landing := sin(PI * smoothstep(0.75, 1.0, t))
	var angle := direction.angle() + sin(t * TAU * 2.0) * crossing * (0.13 if zombie else 0.06)
	var size := Vector2(34, 31) if zombie else Vector2(31, 32)
	size += Vector2(15, -9) * crossing if zombie else Vector2(7, -5) * crossing
	size += Vector2(-4, 2) * maxf(brace, landing)
	var lift := 3.0 * crossing if zombie else 14.0 * crossing
	canvas.draw_set_transform(center, angle)
	var shadow_size := size * (1.0 - lift * 0.018)
	_drop_shadow(Rect2(-shadow_size * 0.5, shadow_size), lerpf(0.52, 0.30, lift / 14.0))
	canvas.draw_set_transform(center + Vector2(0.0, -lift), angle)
	var pose := Rect2(-size * 0.5, size)
	if zombie:
		var low := smoothstep(0.20, 0.93, crossing)
		clothing.draw(canvas, ZOMBIE_BODY, pose, Color(tint, low * 0.94), outfit, footwear)
		clothing.draw(canvas, ZOMBIE, pose, Color(tint, 1.0 - low * 0.94), outfit, footwear)
	else:
		clothing.draw(canvas, SURVIVOR, pose, tint, outfit)
	canvas.draw_set_transform(Vector2.ZERO)


func _resting_player(position: Vector2, place, outfit: Vector4i) -> void:
	if place.is_bed:
		_actor(position, Vector2.UP, 0.0, SURVIVOR_RESTING, Vector2(57, 23), Color.WHITE, true, outfit)
	else:
		var facing := Vector2.UP if place.back_at_bottom else Vector2.DOWN
		_actor(position, facing, 0.0, SURVIVOR, Vector2(28, 26), Color.WHITE, false, outfit)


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
	var blunt = game.blunt_skill
	_character_skill("Обращение дробящим оружием", blunt.level, blunt.points, blunt.next_goal(), str(blunt.points), 255)
	var sewing = game.sewing_skill
	var xp: float = sewing.experience()
	_character_skill("Шитьё", sewing.level, xp, sewing.next_goal(), ("%.2f" % xp).replace(".", ","), 349)
	_text(Vector2(634, 421), "Средний ремонт +%d п. п." % sewing.mean_repair(), 15, MUTED)
	if sewing.next_goal() > 0:
		var award := ("%.2f" % sewing.experience_per_repair()).replace(".", ",")
		_right(Vector2(932, 421), "+%s опыта" % award, 15, MUTED)
	var needed := Inventory.required_food_count()
	if needed > 0:
		_text(Vector2(634, 480), "Вернуться в укрытие с припасами", 16, PAPER)
		_text(Vector2(634, 509), "Виды еды в рюкзаке", 15, MUTED)
		_right(Vector2(932, 509), "%d / %d" % [game.inventory.distinct_count(), needed], 15, PAPER)


func _character_skill(label: String, level: int, points: float, goal: int, points_text: String, y: float) -> void:
	_text(Vector2(634, y), label, 17, PAPER)
	_text(Vector2(634, y + 30), "Уровень %d / %d" % [level, SkillLevels.MAX_LEVEL], 15, MUTED)
	var progress := "%s / %d" % [points_text, goal] if goal > 0 else "Максимум"
	_right(Vector2(932, y + 30), progress, 15, PAPER)
	_meter(Rect2(634, y + 44, 298, 7), points / goal if goal > 0 else 1.0, GREEN)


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
		_item_rows(bag, Inventory.Side.STORAGE, bag.storage, bag.storage_scroll, mouse)
		_inventory_scrollbar(Inventory.LEFT_LIST, bag.storage.size(), bag.storage_scroll)
	_text(Vector2(pack_rect.position.x, 229), "Рюкзак", 16, MUTED)
	_right(Vector2(pack_rect.end.x, 229), _pack_weight(bag.weight()), 16, PAPER)
	_item_rows(bag, Inventory.Side.PACK, bag.pack, bag.pack_scroll, mouse)
	_inventory_scrollbar(pack_rect, bag.pack.size(), bag.pack_scroll)
	var selected = bag.stack_at(mouse)
	if selected != null:
		_item_details(selected, pack_rect.position.x, pack_rect.size.x)
	var carried = bag.dragged_stack()
	if carried != null:
		var ghost := Rect2(mouse + Vector2(12, 12), Vector2(158, 38))
		_box(ghost, Color("#293b34"))
		_outline(ghost, GREEN)
		_item_icon(carried, ghost.position + Vector2(23, 19))
		var name := Inventory.display_name(carried)
		_text(ghost.position + Vector2(44, 24), _fit_name(name, 14, 106), 14, PAPER)


func _inventory_scrollbar(rect: Rect2, count: int, offset: int) -> void:
	if count > Inventory.VISIBLE_ROWS:
		var thumb_height := maxf(14.0, rect.size.y * Inventory.VISIBLE_ROWS / count)
		var travel := (rect.size.y - thumb_height) * offset / (count - Inventory.VISIBLE_ROWS)
		_box(Rect2(rect.end.x - 4, rect.position.y + travel, 4, thumb_height), GREEN.darkened(0.31))


func _item_details(stack, left: float, width: float) -> void:
	var item := Inventory.item(stack.product)
	if Inventory.is_food(stack.product):
		_text(Vector2(left, 576), "Голод −%d%%   ·   Жажда −%d%%" % [item.food, item.water], 14, GREEN)
		_text(Vector2(left, 603), "ПКМ   Меню предмета", 14, MUTED)
	elif stack.product == Inventory.Product.CROWBAR:
		_text(Vector2(left, 603), "ПКМ   Меню предмета", 14, MUTED)
	elif Inventory.is_watch(stack.product):
		_text(Vector2(left, 603), "Перетащи в слот аксессуара", 14, MUTED)
	elif Inventory.is_footwear(stack.product):
		_text(Vector2(left, 576), "Урон по лежащему зомби +%d%%" % item.stomp_bonus, 14, GREEN)
	elif Inventory.is_clothing(stack.product):
		_text(Vector2(left, 576), _fit_name(Inventory.display_name(stack), 14, width), 14, GREEN)
		_text(Vector2(left, 603), "Прочность %d%%" % stack.durability, 14, PAPER)
	elif Inventory.has_sewing_charge(stack.product):
		var label := "Прочность" if stack.product == Inventory.Product.NEEDLE else "Остаток ниток в мотке"
		_text(Vector2(left, 603), "%s · %s" % [label, _sewing_percent(stack.sewing_charge)], 14, PAPER)
	elif Inventory.is_sewing_supply(stack.product):
		_text(Vector2(left, 603), "Для ремонта одежды через ПКМ", 14, MUTED)


func _item_menu(bag, mouse: Vector2) -> void:
	var rect: Rect2 = bag.menu_rect
	var actions: Array[int] = bag.menu_actions()
	_box(Rect2(rect.position + Vector2(2, 3), rect.size), Color(INK, 0.72))
	for i in range(actions.size()):
		var row := Rect2(rect.position + Vector2(0, i * Inventory.ITEM_MENU_ROW_HEIGHT), Vector2(rect.size.x, Inventory.ITEM_MENU_ROW_HEIGHT))
		_box(row, Color("#344b44") if row.has_point(mouse) else PANEL)
		_text(row.position + Vector2(12, 23), bag.menu_action_label(actions[i]), 16, PAPER)
	_outline(rect, FRAME)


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
			name = Inventory.display_name(stack)
			if Inventory.is_footwear(stack.product):
				name += " · +%d%%" % Inventory.item(stack.product).stomp_bonus
		var end := Vector2(rect.end.x - 9, rect.position.y + 24)
		var name_width := 164.0
		if stack != null and Inventory.is_clothing(stack.product):
			var condition := "%d%%" % stack.durability
			_right(end, condition, 14, MUTED)
			var gap := _text_width(condition, 14) + 8.0
			end.x -= gap
			name_width -= gap
		_right(end, _fit_name(name, 14, name_width), 14, PAPER)


func _item_rows(bag, side: int, items: Array, first: int, mouse: Vector2) -> void:
	var bounds: Rect2 = bag.list_rect(side)
	_box(bounds, INK)
	if items.is_empty():
		_text(bounds.position + Vector2(14, 27), "Пусто", 15, MUTED)
	for i in range(first, mini(items.size(), first + Inventory.VISIBLE_ROWS)):
		var row: Rect2 = bag.slot_rect(side, i)
		var hover := row.has_point(mouse)
		var group: Inventory.NearbyGroup = bag.nearby_headers.get(i) if side == Inventory.Side.STORAGE else null
		if group != null:
			_loot_group_header(bag, group, row, hover)
			continue
		_box(row, Color("#263931") if hover else (PANEL if i % 2 == 0 else Color("#1c2625")))
		var stack = items[i]
		if stack == null:
			continue
		var item := Inventory.item(stack.product)
		var amount := "%s кг" % _kilograms(int(item.grams) * stack.quantity)
		if Inventory.has_sewing_charge(stack.product):
			amount = "%s · %s" % [_sewing_percent(stack.sewing_charge), amount]
		if Inventory.is_stackable(stack.product):
			amount = "×%d   %s" % [stack.quantity, amount]
		elif Inventory.is_clothing(stack.product):
			amount = "%d%% · %s" % [stack.durability, amount]
		var indent := 8.0 if side == Inventory.Side.STORAGE and bag.nearby_open else 0.0
		_item_icon(stack, row.position + Vector2(26 + indent, 19))
		_text(row.position + Vector2(52 + indent, 24), _fit_name(Inventory.display_name(stack), 16, row.size.x - 74 - indent - _text_width(amount, 14)), 16, PAPER)
		_right(Vector2(row.end.x - 12, row.position.y + 24), amount, 14, MUTED)


func _loot_group_header(bag, group: Inventory.NearbyGroup, row: Rect2, hovered: bool) -> void:
	_box(row, Color("#3b534a") if hovered else Color("#2b3b38"))
	_line(row.position, Vector2(row.end.x, row.position.y), FRAME)
	var center := row.position + Vector2(17, 19)
	var chevron := PackedVector2Array([Vector2(-2, -4), Vector2(2, 0), Vector2(-2, 4)])
	for i in range(chevron.size()):
		chevron[i] = center + chevron[i].rotated(0.0 if bag.nearby_group_collapsed(group) else PI / 2.0)
	canvas.draw_polyline(chevron, GREEN, 1.7, true)
	_text(row.position + Vector2(32, 24), bag.nearby_group_label(group), 16, PAPER)
	_right(Vector2(row.end.x - 12, row.position.y + 24), str(group.items.size()), 14, MUTED)


func _item_icon(stack: Inventory.Stack, point: Vector2) -> void:
	if stack.product == Inventory.Product.SHIRT:
		_hud_icon(point, Inventory.Page.EQUIPMENT, Clothing.shirt_tone(stack.variant))
		return
	if stack.product == Inventory.Product.JEANS:
		var tone: Color = Clothing.DENIM_TONES[stack.variant].lightened(0.18)
		canvas.draw_colored_polygon(PackedVector2Array([
			point + Vector2(-7, -8), point + Vector2(7, -8), point + Vector2(8, 8),
			point + Vector2(2, 8), point + Vector2(0, 0), point + Vector2(-2, 8), point + Vector2(-8, 8),
		]), tone)
		return
	if Inventory.is_footwear(stack.product):
		var sneaker := stack.product == Inventory.Product.SNEAKERS
		var upper := Color("#839b8d") if sneaker else Color("#8c6550")
		var sole := Color("#dbd6bf") if sneaker else Color("#3f332c")
		canvas.draw_colored_polygon(PackedVector2Array([
			point + Vector2(-13, -6), point + Vector2(-6, -7), point + Vector2(-2, -1),
			point + Vector2(9, 0), point + Vector2(13, 3), point + Vector2(12, 6),
			point + Vector2(-13, 6),
		]), upper)
		_line(point + Vector2(-13, 6), point + Vector2(12, 6), sole, 2.4)
		return
	if Inventory.is_sewing_supply(stack.product):
		match stack.product:
			Inventory.Product.NEEDLE:
				_line(point + Vector2(-8, 8), point + Vector2(7, -7), MUTED, 1.5)
				canvas.draw_arc(point + Vector2(7, -7), 1.7, 0, TAU, 10, PAPER, 1.0, true)
			Inventory.Product.THREAD:
				_box(Rect2(point + Vector2(-6, -7), Vector2(12, 14)), Color("#99726a"))
				for y in [-4, 0, 4]:
					_line(point + Vector2(-7, y), point + Vector2(7, y), Color("#c7a99e"), 1.5)
			_:
				var cloth := Color("#718cac") if stack.product == Inventory.Product.DENIM else Color("#bbb49c")
				canvas.draw_colored_polygon(PackedVector2Array([
					point + Vector2(-11, -6), point + Vector2(8, -8), point + Vector2(6, -3),
					point + Vector2(11, 6), point + Vector2(-7, 8), point + Vector2(-5, 2),
				]), cloth)
		return
	var sprite: Texture2D = ITEM_ICONS[stack.product]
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


func _sewing_percent(tenths: int) -> String:
	return ("%.1f%%" % (tenths / 10.0)).replace(".", ",").replace(",0%", "%")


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
