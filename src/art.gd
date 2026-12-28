extends RefCounted
const Video = preload("res://video.gd")
const TVArt = preload("res://tv_art.gd")
const Injuries = preload("res://injuries.gd")
const Vehicles = preload("res://vehicles.gd")
const Cooking = preload("res://cooking.gd")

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
const CABINET = preload("res://artwork/cabinet.png")
const FRIDGE = preload("res://artwork/refrigerator.png")
const SINK = preload("res://artwork/sink.png")
const CROWBAR = preload("res://artwork/crowbar.png")
const BLOOD_STAIN_ATLAS = preload("res://artwork/blood_stains.png")
const LOOT_ATLAS = preload("res://artwork/loot_atlas.png")
# Tight source regions keep handles and splinters clear of adjacent atlas cells.
const LOOT_REGIONS := {
	Inventory.Product.POT: Rect2i(12, 51, 291, 232),
	Inventory.Product.PAN: Rect2i(317, 62, 304, 213),
	Inventory.Product.POT_WATER: Rect2i(637, 51, 294, 232),
	Inventory.Product.NAILS: Rect2i(974, 38, 254, 259),
	Inventory.Product.SCRAP_WOOD: Rect2i(11, 347, 296, 262),
	Inventory.Product.LOG: Rect2i(316, 396, 312, 156),
	Inventory.Product.BOARD: Rect2i(633, 427, 305, 88),
	Inventory.Product.LONG_BRANCH: Rect2i(944, 391, 304, 155),
	Inventory.Product.SMALL_BRANCH: Rect2i(11, 700, 286, 160),
	Inventory.Product.DOOR_HINGE: Rect2i(340, 651, 257, 265),
	Inventory.Product.DOOR_HANDLE: Rect2i(630, 696, 309, 177),
	Inventory.Product.GLASS: Rect2i(953, 651, 279, 267),
	Inventory.Product.HAMMER: Rect2i(10, 956, 289, 285),
	Inventory.Product.AXE: Rect2i(313, 955, 305, 287),
	Inventory.Product.HANDSAW: Rect2i(635, 943, 307, 301),
	Inventory.Product.CROWBAR: Rect2i(951, 957, 294, 289),
}
const FOOD_ICONS = preload("res://artwork/food_icon_atlas.png")
const FOOD_ICON_TILE := 96
const FOOD_ICON_COLUMNS := 5
const ITEM_ICONS := {
	Inventory.Product.ANALOG_WATCH: preload("res://artwork/analog_watch.png"),
	Inventory.Product.DIGITAL_WATCH: preload("res://artwork/digital_watch.png"),
}

const ANATOMY := preload("res://artwork/anatomy.svg")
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
var fog_texture := GradientTexture2D.new()
var weather_offsets := PackedVector2Array()
var clothing := Clothing.new()
const FIXTURES = preload("res://artwork/fixtures.png")
const Lighting = preload("res://lighting.gd")
var loot_textures := {}
var bath: Texture2D
var toilet: Texture2D
var stove_top: Texture2D
var armchair: Texture2D
var shadow_vector := Vector2.ZERO
var sunlight := 0.0
var contact := StyleBoxFlat.new()


func _fixture_sprite(atlas: Image, region: Rect2i, size: Vector2i) -> Texture2D:
	var sprite := atlas.get_region(region)
	sprite.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(sprite)


func _init() -> void:
	# Downsample once per size rather than minifying the full atlas on every draw.
	var loot := LOOT_ATLAS.get_image()
	for product in LOOT_REGIONS:
		var region: Rect2i = LOOT_REGIONS[product]
		var textures: Array[Texture2D] = []
		for width in [20, 36, 72]:
			var size := Vector2(region.size) * (float(width) / region.size.x)
			textures.append(_fixture_sprite(loot, region, Vector2i(size.round())))
		loot_textures[product] = textures
	var atlas := FIXTURES.get_image()
	bath = _fixture_sprite(atlas, Rect2i(185, 7, 258, 620), Vector2i(60, 136))
	toilet = _fixture_sprite(atlas, Rect2i(750, 6, 380, 620), Vector2i(58, 86))
	stove_top = _fixture_sprite(atlas, Rect2i(47, 641, 532, 602), Vector2i(72, 84))
	armchair = _fixture_sprite(atlas, Rect2i(627, 634, 627, 614), Vector2i(84, 76))
	contact.bg_color = Color(0.04, 0.04, 0.03, 0.48)
	contact.shadow_color = Color(0.025, 0.035, 0.04, 0.56)
	contact.shadow_size = 10
	var falloff := Gradient.new()
	falloff.colors = PackedColorArray([Color.BLACK, Color(0.0, 0.0, 0.0, 0.62), Color(0.0, 0.0, 0.0, 0.0)])
	falloff.offsets = PackedFloat32Array([0.0, 0.46, 1.0])
	shadow.gradient = falloff
	shadow.fill = GradientTexture2D.FILL_RADIAL
	shadow.fill_from = Vector2(0.5, 0.5)
	shadow.fill_to = Vector2(1.0, 0.5)
	var mist := Gradient.new()
	mist.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.65), Color(1, 1, 1, 0)])
	mist.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
	fog_texture.gradient = mist
	fog_texture.fill = GradientTexture2D.FILL_RADIAL
	fog_texture.fill_from = Vector2(0.5, 0.5)
	fog_texture.fill_to = Vector2(1.0, 0.5)
	var weather_random := RandomNumberGenerator.new()
	weather_random.seed = 7159
	for i in range(400):
		weather_offsets.append(Vector2(weather_random.randf(), weather_random.randf()))


func render_player_panel(game, layer: Node2D) -> void:
	canvas = layer
	var bag: Inventory = game.inventory
	var mouse := layer.get_local_mouse_position()
	if bag.page in Inventory.CHARACTER_TABS:
		_character(game, mouse)
	else:
		_inventory(game, mouse)
	var frame := bag.panel_frame
	var tone := GREEN if bag.moving_panel or bag.on_header(mouse) else FRAME
	for x in range(int(frame.position.x) + 42, int(frame.end.x), 104):
		for y in [9, 13]:
			_box(Rect2(x, frame.position.y + y, 26, 2), tone)


func render_interface(game, layer: Node2D) -> void:
	canvas = layer
	if game.menu.visible:
		return
	if game.round_state != game.RoundState.RUNNING:
		if game.fall_time >= game.FALL_SECONDS:
			_end_screen(game)
		return
	var inventory = game.inventory
	var mouse: Vector2 = game.get_local_mouse_position()
	if game.placing_fence:
		var selection: int = [-1, Inventory.Product.WOOD_DOOR, Inventory.Product.WOOD_WINDOW].find(game.build_product)
		for i in range(3):
			var tab := Rect2(375 + i * 150, 584, 149, 34)
			_box(tab, Color("#365645") if selection == i else PANEL)
			_centered(tab.get_center() + Vector2(0, 5), ["1  Забор", "2  Дверь", "3  Окно"][i], 16, GREEN if selection == i else PAPER)
	if game.placing_fence and game.build_product != -1:
		_joinery_preview(game, mouse)
	elif game.placing_fence:
		var cursor: Vector2 = game._to_world(mouse)
		var edge: Rect2 = game._fence_edge(cursor)
		var snapped: bool = game.fence_gaps.has(edge)
		var reason: String = game._check_fence_edge(edge)
		var color := GREEN if reason.is_empty() else RED
		var shift: Vector2 = game.VIEW_AREA.position - game.camera_origin
		for gap: Rect2 in game.fence_gaps:
			if not game.built_fences.has(gap) and gap.get_center().distance_to(game.player_position) <= game.PIXELS_PER_METER * 3.0:
				_outline(Rect2(gap.position + shift, gap.size).grow(2.0), Color(PAPER, 0.6))
		edge.position += shift
		if not snapped:
			var cell: Rect2 = game._fence_cell(cursor)
			cell.position += shift
			for x in range(-1, 2):
				for y in range(-1, 2):
					_outline(Rect2(cell.position + Vector2(x, y) * cell.size, cell.size), Color(PAPER, 0.28))
			_box(cell, Color(color, 0.12))
			_outline(cell, Color(color, 0.8))
		_box(edge, Color(color, 0.9))
		_outline(edge, PAPER)
		var hint := "ЛКМ поставить · 4 бревна + 2 тряпки" if reason.is_empty() else reason
		var mode := "По размеру проёма" if snapped else "Наведите на проём или сторону клетки"
		_world_tip(mode + " · " + hint + " · ПКМ / Esc отмена")
	elif game.fleet.refuel != null:
		var job: Vehicles.Refuel = game.fleet.refuel
		var left := job.duration - job.elapsed
		var label := "Заправка  ·  %.1f л  ·  %d с" % [job.car.fuel - job.initial, ceili(left / game.action_rate())]
		_action_progress(label.replace(".", ","), left, job.duration, 556 if game.fleet.driver != null else 656)
	elif game.washing != null:
		var job = game.washing
		var left: float = job.duration - job.elapsed
		_action_progress("Стирка %d/%d · %s" % [job.done + 1, job.total, _wash_time(game, left)], left, job.duration)
	elif game.cook_duration > 0.0:
		var frying: bool = not game.disinfecting and Cooking.RECIPES[game.cook_recipe][1] == Inventory.Product.PAN
		var stage := "Нарезка" if game.cook_cutting else ("Жарка" if frying else "Варка")
		_action_progress("Кипячение ткани" if game.disinfecting else stage, game.cook_left, game.cook_duration)
	elif game.prep_pan != null:
		_preparation_menu(game, mouse)
	elif game.cook_stove != null:
		_cooking_menu(game, mouse)
	elif game.saw_target != null:
		_action_progress("Распил бревна", game.saw_left, game.saw_duration)
	elif game._working_with_hands():
		var job = game.hammer_job
		var left: float = job.remaining if job != null else game.item_action_left
		var duration: float = job.duration if job != null else game.item_action_duration
		var label := "Разбор" if job != null else "Разбор одежды"
		if job != null and job.product != -1:
			label = "Сборка двери" if job.product == Inventory.Product.WOOD_DOOR else "Сборка окна"
		var y := 656
		if inventory.visible and inventory.panel_frame.end.y + inventory.panel_offset.y > y:
			y = 24
		_action_progress("%s · %d с" % [label, ceili(left / game.action_rate())], left, duration, y, inventory.visible)
	elif inventory.visible:
		if game.action_item != null:
			var label := "Починка одежды"
			if game.item_action == Inventory.ItemAction.READ:
				var minutes := ceili(game.item_action_left * 60.0 / game.action_rate() / game.HOUR_DURATION - 0.000001)
				label = "Чтение · %d%% · %d:%02d" % [floori(inventory.read_fraction(game.action_item) * 100), minutes / 60, minutes % 60]
			_action_progress(label, game.item_action_left, game.item_action_duration)
		elif game.notice_left > 0.0:
			_world_tip(game.notice, game.fleet.driver != null)
	elif game.chop_tree.w > 0.0:
		_action_progress("Рубка дерева", game.chop_left, game.chop_duration)
	elif game.fleet.popup == null and not game.fleet.selected_pump.has_area():
		var context: String = game.interaction_prompt()
		if not context.is_empty():
			_world_tip(context, game.fleet.driver != null)
	_hud(game, mouse)
	if game.fleet.driver != null:
		_dashboard(game.fleet, mouse)
	if game.fleet.popup != null or game.fleet.selected_pump.has_area():
		_car_menu(game.fleet, mouse)
	# Keep the hands visible when an open panel covers the survivor.
	if game.player_panel.visible and not game.gesture.is_empty():
		var screen: Vector2 = game.player_position - game.camera_origin
		if inventory.panel_frame.grow(20).has_point(screen - inventory.panel_offset):
			var center := Vector2(600, 49)
			canvas.draw_circle(center, 44, Color(INK, 0.9))
			canvas.draw_arc(center, 44, -PI * 0.5, TAU * game.gesture_time / game.gesture_duration - PI * 0.5, 48, GREEN, 2, true)
			_hand_pose(game, center, Vector2.RIGHT, Color.WHITE, inventory.outfit(), 1.55)
	if not game.skill_level_notices.is_empty():
		_skill_level_notices(game)
	if inventory.food_pickup != null:
		_food_pickup(inventory, mouse)
		return
	if inventory.menu_stack != null:
		_item_menu(inventory, mouse, game.held_product == Inventory.Product.HANDSAW)
	if game.water_menu != null:
		_water_menu(game, mouse)
	if game.fixture_menu_target != null:
		var highlight: Rect2 = game.fixture_menu_target.rect
		highlight.position += game.VIEW_AREA.position - game.camera_origin
		_outline(highlight.grow(2.0), Color(PAPER, 0.85), 1.5)
		var rect: Rect2 = game.fixture_menu_rect
		if game.fixture_menu_target is Video:
			_tv_panel(game, game.fixture_menu_target, rect)
		_box(Rect2(rect.position + Vector2(2, 3), rect.size), Color(INK, 0.72))
		var actions: PackedStringArray = game.fixture_actions(game.fixture_menu_target)
		for i in range(actions.size()):
			var row := Rect2(rect.position + Vector2(0, i * game.FIXTURE_MENU_SIZE.y), Vector2(rect.size.x, game.FIXTURE_MENU_SIZE.y))
			_box(row, Color("#344b44") if row.has_point(mouse) else PANEL)
			_text(row.position + Vector2(12, 24), _fit_name(actions[i], 16, row.size.x - 24), 16, MUTED if i == actions.size() - 1 and game._storage_has_items(game.fixture_menu_target) else PAPER)
		_outline(rect, FRAME)


func _tv_panel(game, tv: Video, menu: Rect2) -> void:
	var broadcast: float = game.broadcast_minutes()
	var bag: Inventory = game.inventory
	var has_tapes := bag.pack_item_index(Inventory.Product.VHS) >= 0
	var frame := Rect2(154, 214, 438, 372)
	_box(frame.grow(5), Color("#101719"))
	_box(frame, Color("#44382e"))
	_outline(frame.grow(-3), Color("#997756"), 2)
	_box(frame.grow(-10), Color("#242525"))
	var screen := Rect2(180, 240, 344, 258)
	_outline(screen.grow(6), Color("#101212"), 8)
	TVArt.picture(canvas, tv, screen, broadcast)
	for i in range(23):
		_line(Vector2(545, 255 + i * 5), Vector2(570, 255 + i * 5), Color("#0b0d0c"), 2)
	for i in range(2):
		var center := Vector2(557, 402 + 40 * i)
		canvas.draw_circle(center, 15, Color("#121313"))
		canvas.draw_circle(center, 12, Color("#51504b"))
		_line(center, center + Vector2(4, -10), PAPER, 2)
	canvas.draw_circle(Vector2(557, 482), 3, GREEN if tv.power else RED)
	var label := "Телевизор · без видеомагнитофона"
	if tv.tape:
		label = Video.title(tv.tape)
	elif tv.power:
		label = "Эфирное телевидение"
	elif tv.vcr:
		label = "В рюкзаке нет VHS-кассет" if not has_tapes else "Видеомагнитофон · нет кассеты"
	_text(Vector2(178, 531), _fit_name(label, 16, 390), 16, PAPER)
	if tv.tape:
		var length := Video.duration(tv.tape)
		var state := "OFF" if not tv.power else "PLAY" if tv.playing else "END" if tv.minutes >= length else "PAUSE" if tv.minutes > 0 else "STOP"
		_text(Vector2(178, 558), "%s  %03d / %03d мин" % [state, floori(tv.minutes), length], 14, GREEN)
		_meter(Rect2(349, 548, 215, 6), tv.minutes / length, GREEN)
		var tape := Inventory.Stack.new(Inventory.Product.VHS, 1, tv.tape)
		_box(Rect2(154, 591, 438, 36), PANEL)
		var watched := floori(bag.read_fraction(tape) * 100)
		_text(Vector2(169, 615), "Просмотрено %d%%" % watched, 15, PAPER)
		_right(Vector2(579, 615), _tape_benefit(bag, tape), 14, GREEN)
	else:
		var status := "Телевизор выключен"
		if tv.power:
			var rate := str(game.SADNESS_RULES.tv_relief).trim_suffix(".0")
			status = "В эфире · грусть −%s п. п. в час" % rate if broadcast >= 0 else "Нет сигнала · вещание прекращено"
		_text(Vector2(178, 558), status, 14, GREEN if tv.power and broadcast >= 0 else MUTED)
	_box(Rect2(menu.position - Vector2(0, 30), Vector2(menu.size.x, 30)), Color("#152021"))
	_text(menu.position + Vector2(12, -10), "Видеомагнитофон" if tv.vcr else "Телевизор", 14, GREEN)
	_right(menu.position + Vector2(menu.size.x - 12, -10), "Esc · закрыть", 14, PAPER)


func _tape_benefit(bag: Inventory, tape: Inventory.Stack) -> String:
	if bag.reread_days_left(tape) > 0.0:
		return "Эффект " + bag.reread_wait(tape).to_lower()
	return "Грусть −%d п. п. за просмотр" % Inventory.sadness_relief(tape)


func _wash_time(game, seconds: float) -> String:
	var remaining := maxi(0, ceili(seconds * 3600.0 / game.action_rate() / game.HOUR_DURATION - 0.000001))
	return "%d:%02d" % [floori(remaining / 60.0), remaining % 60]


func _water_menu(game, mouse: Vector2) -> void:
	var popup = game.water_menu
	var main: Rect2 = popup.main
	var row_height: int = popup.ROW
	_box(Rect2(main.position + Vector2(2, 3), main.size), Color(INK, 0.72))
	for i in range(2):
		var row := Rect2(main.position + Vector2(0, i * row_height), Vector2(main.size.x, row_height))
		_box(row, Color("#344b44") if row.has_point(mouse) or (i == 1 and popup.expanded) else PANEL)
		_text(row.position + Vector2(12, 24), "Попить" if i == 0 else "Постирать", 16, PAPER)
		if i == 1:
			_right(row.end - Vector2(12, 12), "‹" if popup.submenu.position.x < main.position.x else "›", 20, GREEN)
	_outline(main, FRAME)
	if not popup.expanded:
		return
	var submenu: Rect2 = popup.submenu
	var header := Rect2(submenu.position, Vector2(submenu.size.x, row_height))
	_box(Rect2(submenu.position + Vector2(2, 3), submenu.size), Color(INK, 0.72))
	_box(submenu, PANEL)
	if popup.items.is_empty():
		_text(header.position + Vector2(12, 24), "Нет грязных вещей", 16, MUTED)
	else:
		var duration := 0.0
		for item: Inventory.Stack in popup.items:
			duration += item.quantity * game.wash_seconds(item)
		_box(header, Color("#426452") if header.has_point(mouse) else Color("#293e38"))
		_text(header.position + Vector2(12, 24), "Постирать всё", 16, GREEN)
		_right(header.end - Vector2(12, 12), "Игровое время · " + _wash_time(game, duration), 15, GREEN)
		for i in range(popup.scroll, mini(popup.items.size(), popup.scroll + Inventory.VISIBLE_ROWS)):
			var stack: Inventory.Stack = popup.items[i]
			var row := Rect2(header.position + Vector2(0, (i - popup.scroll + 1) * row_height), header.size)
			if row.has_point(mouse):
				_box(row, Color("#344b44"))
			_item_icon(stack, row.position + Vector2(20, 18))
			var details := "×%d" % stack.quantity if Inventory.is_fabric(stack.product) else "%d%%" % stack.dirt
			if game.inventory.equipment.has(stack):
				details = "надето · " + details
			details += "  ·  " + _wash_time(game, stack.quantity * game.wash_seconds(stack))
			var width := row.size.x - _text_width(details, 14) - 60.0
			_text(row.position + Vector2(40, 23), _fit_name(Inventory.display_name(stack), 15, width), 15, PAPER)
			_right(row.end - Vector2(12, 13), details, 14, MUTED)
		_inventory_scrollbar(Rect2(header.position + Vector2(0, row_height), submenu.size - Vector2(0, row_height)), popup.items.size(), popup.scroll)
	_outline(submenu, FRAME)


func _skill_level_notices(game) -> void:
	var area: Rect2 = game.VIEW_AREA
	var position: Vector2 = game._vision_origin() - game.camera_origin + area.position
	var bottom := maxf(position.y - 28.0, area.position.y + game.skill_level_notices.size() * 29.0 + 5.0)
	for i in range(game.skill_level_notices.size() - 1, -1, -1):
		var entry: Dictionary = game.skill_level_notices[i]
		var message: String = entry.message
		var alpha := minf(1.0, float(entry.seconds_left) / 0.4)
		var width := _text_width(message, 15) + 24.0
		var left := clampf(position.x - width * 0.5, area.position.x + 6.0, area.end.x - width - 6.0)
		var rect := Rect2(left, bottom - 25.0, width, 25.0)
		_box(Rect2(rect.position + Vector2(1, 2), rect.size), Color(INK, 0.65 * alpha))
		_box(rect, Color(PANEL, 0.95 * alpha))
		_outline(rect, Color(GREEN, 0.72 * alpha))
		_centered(rect.get_center() + Vector2(0, 5), message, 15, Color(PAPER, alpha))
		bottom -= 29.0


func _hud(game, mouse: Vector2) -> void:
	var health: float = float(game.player_health) / game.MAX_HEALTH
	var stamina: float = game.stamina / game.MAX_STAMINA
	_meter(Rect2(24, 24, 154, 8), health, GREEN if health > 0.32 else RED)
	var can_swing: bool = game.stamina >= game.SWING_COST or not Inventory.is_weapon(game.held_product)
	_meter(Rect2(24, 41, 154, 8), stamina, Color("#b6cc86") if can_swing else ORANGE)
	_needs_hud(game, game.need_level(game.hunger), game.need_level(game.thirst), game.fatigue_level(), mouse)
	if not game.injuries.active.is_empty():
		var warning := "Травмы"
		var tone := GREEN
		var bleeding := 0
		var infected := 0
		var dirty := 0
		for injury in game.injuries.active:
			bleeding += int(injury.dressing == Injuries.NONE)
			infected += int(injury.infected)
			dirty += int(injury.dressing == Inventory.Fabric.DIRTY)
		var count: int = game.injuries.active.size()
		if bleeding:
			warning = "Кровотечение"
			count = bleeding
			tone = RED
		elif infected:
			warning = "Инфекция"
			count = infected
			tone = RED
		elif dirty:
			warning = "Смените повязку"
			count = dirty
			tone = YELLOW
		var label := "%s · %d" % [warning, count] + ("" if game.lost_control() else "   [C]")
		var x := 186 if game.high_sadness() else 146
		_box(Rect2(x, 61, _text_width(label, 15) + 20, 30), Color(INK, 0.88))
		_text(Vector2(x + 10, 81), label, 15, tone)
	if game.virus_death_at >= 0.0:
		_box(Rect2(190, 19, 138, 32), Color(INK, 0.88))
		_text(Vector2(200, 41), "Вирус" if game.lost_control() else "Вирус   [C]", 16, RED)
	var watch: String = game.watch_readout()
	if not watch.is_empty():
		var width := _text_width(watch, 19) + 24.0
		_box(Rect2(1176 - width, 24, width, 33), Color(INK, 0.84))
		_right(Vector2(1164, 47), watch, 19, PAPER)
	var fps := "%d FPS" % Engine.get_frames_per_second()
	var fps_y := 64.0 if not watch.is_empty() else 24.0
	var fps_width := _text_width(fps, 15) + 20.0
	_box(Rect2(1176 - fps_width, fps_y, fps_width, 26), Color(INK, 0.84))
	_right(Vector2(1166, fps_y + 18.0), fps, 15, PAPER)
	if game.fleet.driver == null and not game.lost_control():
		_hud_toolbar(game.inventory.page if game.saw_target == null else Inventory.Page.CLOSED, mouse)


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


func _hud_icon(center: Vector2, page: int, tone: Color, scale_factor := 1.0) -> void:
	canvas.draw_set_transform(center, 0, Vector2.ONE * scale_factor)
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


func _sadness_hint(game) -> String:
	if game.lost_control():
		return "Грусть · герой бродит сам"
	var penalty := str(game.SADNESS_RULES.penalty).trim_suffix(".0")
	var reason := "Грусть выше %s%%" % str(game.SADNESS_RULES.threshold).trim_suffix(".0")
	var limit := "потеря управления через %s сут. подряд" % str(game.SADNESS_RULES.days).trim_suffix(".0")
	if game.high_sadness():
		limit = "до потери управления " + _healing_time((game.SADNESS_RULES.days - game.sadness_days) * 24.0)
	return "%s · движение, действия и заживление −%s%% · %s" % [reason, penalty, limit]


func _needs_hud(game, hunger_level: int, thirst_level: int, fatigue_level: int, mouse: Vector2) -> void:
	var food_icon := Rect2(24, 59, 34, 34)
	var water_icon := Rect2(64, 59, 34, 34)
	var fatigue_icon := Rect2(104, 59, 34, 34)
	_need_icon(food_icon.get_center(), hunger_level, false)
	if thirst_level > 0:
		_need_icon(water_icon.get_center(), thirst_level, true)
	if fatigue_level > 0:
		var center := fatigue_icon.get_center()
		var tone := YELLOW if fatigue_level == 1 else ORANGE
		canvas.draw_circle(center, 16, Color(INK, 0.88), true, -1, true)
		canvas.draw_arc(center, 16, 0, TAU, 36, tone, 1.3, true)
		_centered(center + Vector2(0, 6), "Z", 16, tone)
		if fatigue_level == 2:
			_text(center + Vector2(5, -5), "z", 9, tone)
	var sadness_icon := Rect2(144, 59, 34, 34)
	if game.high_sadness():
		var face := sadness_icon.get_center()
		var tint := RED if game.lost_control() else Color("#bca9da")
		canvas.draw_circle(face, 16, Color(INK, 0.88), true, -1, true)
		canvas.draw_arc(face, 16, 0, TAU, 36, tint, 1.3, true)
		for side in [-1, 1]:
			canvas.draw_circle(face + Vector2(side * 5, -4), 1.8, tint, true, -1, true)
		canvas.draw_arc(face + Vector2(0, 10), 7, PI * 1.16, PI * 1.84, 16, tint, 2, true)
	var label := ""
	if game.high_sadness() and sadness_icon.has_point(mouse):
		label = _sadness_hint(game)
	elif food_icon.has_point(mouse):
		label = HUNGER_LABELS[hunger_level]
	elif thirst_level > 0 and water_icon.has_point(mouse):
		label = THIRST_LABELS[thirst_level]
	elif fatigue_level > 0 and fatigue_icon.has_point(mouse):
		label = "Лёгкая усталость" if fatigue_level == 1 else "Сильная усталость"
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


func render_terrain(game, layer: Node2D) -> void:
	canvas = layer
	var visible := Rect2(game.camera_origin, game.VIEW_AREA.size).grow(25)
	var tile := GRASS.get_size() * 2.0
	var start := (visible.position / tile).floor() * tile
	var end := (visible.end / tile).ceil() * tile
	_surface(GRASS, Rect2(start, end - start), Color("#c4c5aa"))
	game.landscape.draw_ground(canvas, visible)
	if visible.intersects(game.SETTLEMENT_AREA):
		_block_ground(game, visible)
	if visible.intersects(game.RURAL_AREA) or visible.intersects(game.HIGHWAY):
		_rural_roads(game, visible)
	if visible.intersects(game.SETTLEMENT_AREA) or visible.intersects(game.RURAL_AREA) or visible.intersects(game.HIGHWAY):
		if game.settings.values.details:
			_street_detail(game, visible)
		for path: Rect2 in game.property_walkways:
			if visible.intersects(path):
				_surface(TILES, path, Color("#a6a49a"))
		for driveway: Rect2 in game.garage_driveways:
			if visible.intersects(driveway):
				_surface(ASPHALT, driveway, Color("#a3aaa7"))
		for lot: Rect2 in game.fleet.stations:
			if visible.intersects(lot):
				_surface(ASPHALT, lot, Color("#c2bfb4"))
				for x in [50, 228, 406]:
					var p := lot.position + Vector2(x, 0)
					for dx in [-22, 22]:
						_line(p + Vector2(dx, 12), p + Vector2(dx, 267), Color("#15131138"), 8)
					for y in [44, 248]:
						var d := 1 if x != 406 else -1
						var tail := p + Vector2(0, y - d * 13)
						var head := p + Vector2(0, y + d * 13)
						_line(tail, head, Color("#d4c8a59c"), 4)
						for side in [-1, 1]:
							_line(head, head + Vector2(side * 9, -d * 10), Color("#d4c8a59c"), 4)


func render_world(game, layer: Node2D) -> void:
	canvas = layer
	var visible := Rect2(game.camera_origin, game.VIEW_AREA.size).grow(25)
	var phase := inverse_lerp(game.MORNING_HOUR, game.NIGHT_HOUR, game._hour_of_day())
	shadow_vector = Vector2(1.35 * cos(phase * PI), 0.62)
	sunlight = (1.0 - game.night_darkness()) * (1.0 - game.weather.clouds * 0.88)
	game.landscape.shadow_vector = shadow_vector
	game.landscape.sunlight = sunlight
	_weather(game, visible)
	game.landscape.draw_plants(canvas, visible, game.player_position, false, game.chop_tree, game.chop_shake())
	if visible.intersects(game.HIGHWAY.grow(110)):
		_road_sign(game.HIGHWAY.position + Vector2(105, -48), "Willow Creek", 1)
		_road_sign(game.HIGHWAY.end + Vector2(-105, 48), "Oakwood", -1)
	if visible.intersects(game.RURAL_AREA):
		for crop in game.crops:
			if visible.intersects(crop.rect.grow(70)):
				_garden(game, crop)
	for i in range(game.house_bounds.size()):
		var house: Rect2 = game.house_bounds[i]
		if visible.intersects(house.grow(35)):
			_house_floor(house, game.kitchen_floors[i], i % 3)
	for room: Rect2 in game.bathroom_floors:
		if visible.intersects(room):
			_surface(TILES, room, Color("#bccbcb"))
	for room: Rect2 in game.pantry_floors:
		if visible.intersects(room):
			_surface(BOARDS, room, Color("#9c8d78"))
	for garage: Rect2 in game.garages:
		if visible.intersects(garage):
			_box(garage.grow(3), Color("#494f4d"))
			_surface(TILES, garage, Color("#9b9c91"))
	for shop: Rect2 in game.shop_bounds:
		if visible.intersects(shop.grow(42)):
			_box(shop.grow(3), Color("#4a4c45"))
			var kind: int = game.shop_types[shop]
			var books: bool = kind == game.Shop.BOOKSTORE
			var grocery: bool = kind == game.Shop.GROCERY
			if books:
				_surface(BOARDS, shop, Color("#ac9072"))
			else:
				_surface(TILES, shop, Color("#aaa99a") if grocery else Color("#8f9188"))
			_shop_emblem(Vector2(shop.get_center().x, shop.position.y - 21), grocery, books, kind == game.Shop.VIDEO)

	if game.settings.values.details:
		for wall: Rect2 in game.walls:
			if visible.intersects(wall):
				canvas.draw_style_box(contact, wall.grow(-1.0))
		if sunlight > 0.02:
			for opening in game.openings:
				if opening.is_window and not opening.curtained and visible.grow(130).intersects(opening.rect):
					_window_light(game, opening)
	_draw_blood_stains(game.blood_stains, visible.grow(4))
	var loot_view := visible.grow(64)
	for ground in game.ground_items:
		if ground.stack == game.saw_target and ground.stack.quantity == 1:
			continue
		if loot_view.has_point(ground.position) and game.unobstructed_view(ground.position):
			_ground_item(ground.stack, ground.position, ground == game.nearby)
	for rect in game.yard_objects:
		if visible.intersects(rect):
			_planter(rect)
	for table in game.dining_tables:
		if visible.intersects(table.rect):
			_dining_table(table)
	for place in game.rest_places:
		if visible.intersects(place.rect):
			_rest_furniture(place, place == game.nearby or place == game.resting_at)
	for tv in game.televisions:
		if visible.intersects(tv.rect):
			_drop_shadow(tv.rect, 0.55)
			TVArt.cabinet(canvas, tv, game.broadcast_minutes())
			if tv == game.nearby:
				_outline(tv.rect.grow(2), GREEN)
	for fixture in game.containers:
		if visible.intersects(fixture.rect):
			_storage_fixture(fixture, fixture == game.nearby)
	for source in game.water_sources:
		if visible.intersects(source.rect):
			_water_fixture(source.rect, source.kind, source == game.nearby or (game.water_menu != null and source == game.water_menu.source), game)
	for stove in game.stoves:
		if visible.intersects(stove.rect):
			_stove(stove.rect, stove == game.nearby, stove == game.cook_stove and game.cook_duration > 0.0 and not game.cook_cutting, game.player_position)
	for wall in game.walls:
		if visible.intersects(wall):
			_wall(wall)
	for fence: Rect2 in game.property_fences:
		if visible.intersects(fence.grow(6.0)):
			_fence(fence)
	for edge: Rect2 in game.built_fences:
		if visible.intersects(edge.grow(40.0)):
			var section = game.built_fences[edge]
			_high_fence(edge, float(section.strength) / section.max_strength())
	for opening in game.openings:
		if not visible.intersects(opening.rect.grow(32)):
			continue
		if opening.is_window:
			_window(opening, opening == game.nearby or opening == game.fixture_menu_target)
		else:
			_door(opening)
	for room in game.room_lights:
		if visible.intersects(room.rect):
			_light_switch(room.rect, room.lit, room == game.nearby)
	var body_view := visible.grow(32.0)
	for zombie in game.zombies:
		if zombie == game.fallen_player and game.fall_time < game.FALL_SECONDS:
			_player_fall(zombie, game.fall_time / game.FALL_SECONDS)
			continue
		if zombie.health > 0 and zombie.prone_left <= 0.0 and zombie.fall_left <= 0.0 and zombie.rise_left <= 0.0:
			continue
		if not body_view.has_point(zombie.position) or not game.player_can_see(zombie.position):
			continue
		if zombie.fall_left > 0.0:
			_falling_zombie(zombie, 1.0 - zombie.fall_left / game.ZOMBIE_FALL_TIME)
			continue
		if zombie.rise_left > 0.0:
			_falling_zombie(zombie, zombie.rise_left / game.ZOMBIE_RISE_TIME, true)
			continue
		var ground_tint := Color("#f4ad96") if zombie.health > 0 and zombie.hit_flash > 0.0 else Color.WHITE
		_actor(zombie.position, zombie.facing, 0.0, ZOMBIE_BODY, Vector2(50, 25), ground_tint, true, zombie.visible_outfit())
		if zombie.has_loot():
			var center: Vector2 = zombie.position + Vector2(0, -21)
			_box(Rect2(center - Vector2(3, 3), Vector2(6, 6)), GREEN if zombie == game.nearby else MUTED)
	for zombie in game.zombies:
		if zombie.health <= 0 or zombie.fall_left > 0.0 or zombie.prone_left > 0.0 or zombie.rise_left > 0.0:
			continue
		var position: Vector2 = zombie.climb.position() if zombie.climb != null else zombie.position
		if not visible.has_point(position) or not game.player_can_see(position):
			continue
		var tint := Color("#f4ad96") if zombie.hit_flash > 0.0 else Color.WHITE
		if zombie.climb != null:
			_climber(zombie.climb, true, tint, zombie.visible_outfit())
		else:
			if zombie.shove_left > 0.0:
				_shove_recoil(zombie, 1.0 - zombie.shove_left / game.SHOVE_RECOIL_TIME, tint)
			else:
				_actor(zombie.position, zombie.facing, zombie.stride, ZOMBIE, Vector2(34, 31), tint, false, zombie.visible_outfit())
			if zombie.alert > 0.0:
				canvas.draw_circle(zombie.position + Vector2(0, -24), 2.7, ORANGE, true, -1, true)
	for pump: Rect2 in game.fleet.pumps:
		if visible.intersects(pump.grow(36)):
			_fuel_pump(pump, game.fleet.selected_pump == pump, game.fleet.refuel)
	for car in game.fleet.cars:
		if visible.grow(62).has_point(car.position) and (car == game.fleet.driver or game.unobstructed_view(car.position)):
			_car(game, car)
	if game.fleet.refuel != null:
		_fuel_hose(game.fleet.refuel)
	if game.round_state == game.RoundState.RUNNING and game.fleet.driver == null:
		_player(game)
	if game.fleet.refuel != null:
		_fuel_nozzle(game.fleet.refuel)
	game.landscape.draw_plants(canvas, visible, game.player_position, true, game.chop_tree, game.chop_shake())
	if game.weather.flash > 0.0:
		_box(visible, Color(0.76, 0.84, 0.95, game.weather.flash * 0.34))
	_impact(game)
	if not game.PLAY_AREA.encloses(visible):
		_outline(game.PLAY_AREA, Color("#56605a"))


func _window_light(game, opening) -> void:
	var window: Rect2 = opening.rect
	var horizontal := window.size.x > window.size.y
	var axis := Vector2.RIGHT if horizontal else Vector2.DOWN
	var normal := Vector2.DOWN if horizontal else Vector2.RIGHT
	var center := window.get_center()
	if normal.dot(opening.house.get_center() - center) < 0.0:
		normal = -normal
	var direction := shadow_vector.normalized()
	var incidence := direction.dot(normal)
	if incidence < 0.22:
		return
	var width := window.size.dot(axis) - 6.0
	var start := center + normal * (absf(window.size.dot(normal)) * 0.5 + 0.5)
	var reach := 86.0 * shadow_vector.length()
	var inverse := Vector2(1.0 / direction.x if absf(direction.x) > 0.00001 else 1e6, 1.0 / direction.y)
	var obstacles: Array = game._local_obstacles(Rect2(start, direction * reach).abs().grow(width * 0.5))
	# Two panes separated by the muntin. Stop each strip at the first solid surface.
	for side: float in [-1.0, 1.0]:
		var a := start + axis * side * 1.6
		var b := start + axis * side * width * 0.5
		var length := reach
		for obstacle: Rect2 in obstacles:
			if obstacle == window:
				continue
			length = Lighting.ray_distance(a, inverse, obstacle, length)
			length = Lighting.ray_distance(b, inverse, obstacle, length)
			length = Lighting.ray_distance((a + b) * 0.5, inverse, obstacle, length)
		if length < 1.0:
			continue
		var offset := direction * length
		var light := Color(1.0, 0.87, 0.59, sunlight * incidence * 0.38)
		var far := Color(light, light.a * (1.0 - length / reach))
		canvas.draw_polygon(PackedVector2Array([a, b, b + offset, a + offset]), PackedColorArray([light, light, far, far]))


func _weather(game, visible: Rect2) -> void:
	var conditions = game.weather
	var cloud: float = conditions.clouds
	var time: float = fposmod(game.world_time, 10000.0)
	_box(visible, Color(0.08, 0.12, 0.18, 0.15 * cloud))
	var fog: float = conditions.fog
	if fog > 0.01:
		_box(visible, Color(0.72, 0.78, 0.78, fog * 0.19))
		for i in range(7):
			var x := fposmod(i * 373.7 + time * (6.0 + i), visible.size.x + 800.0) - 400.0
			var y := fposmod(i * 147.1 + time * 2.2, visible.size.y + 280.0) - 140.0
			var size := Vector2(640.0 + 50.0 * (i % 3), 210.0)
			canvas.draw_texture_rect(fog_texture, Rect2(visible.position + Vector2(x, y) - size * 0.5, size), false, Color(0.78, 0.84, 0.83, fog * 0.36))
	var rain: float = conditions.rain
	var snow: float = conditions.snow
	var wind: float = conditions.wind
	var gust := wind * (0.72 * sin(time * 0.83) + 0.27 * sin(time * 1.93))
	var details: bool = game.settings.values.details
	if rain > 0.01:
		_box(visible, Color(0.07, 0.11, 0.16, rain * 0.08))
		var count := roundi((390.0 if details else 192.0) * rain)
		for depth in range(3):
			var drops := PackedVector2Array()
			for i in range(depth, count, 3):
				var seed_point := weather_offsets[i]
				var velocity := Vector2(wind * 3.2, 440.0 + seed_point.y * 130.0) * (0.78 + depth * 0.29)
				var drift := velocity * time + Vector2(gust, 0.0)
				var point := visible.position + (seed_point * visible.size + drift - visible.position).posmodv(visible.size)
				drops.append(point - (velocity + Vector2(wind * cos(time * 0.83), 0.0)) * (0.017 + 0.009 * seed_point.x))
				drops.append(point)
			if not drops.is_empty():
				canvas.draw_multiline(drops, Color(0.76, 0.85, 0.92, 0.16 + 0.105 * depth + rain * 0.08), 0.65 + depth * 0.27, true)
	if snow > 0.01:
		var count := roundi((340.0 if details else 150.0) * snow)
		for i in range(count):
			var seed_point := weather_offsets[i]
			var depth := 0.5 + seed_point.x * 0.95
			var phase := time * (0.7 + seed_point.y) + i
			var drift := Vector2(wind * time + gust + sin(phase) * 15.0, time * (37.0 + 10.0 * seed_point.y) + cos(phase) * 4.0)
			var point := visible.position + (seed_point * visible.size + drift * depth - visible.position).posmodv(visible.size)
			var radius := depth * (1.2 + 0.28 * sin(phase * 2.0))
			if details and depth > 1.12:
				canvas.draw_texture_rect(fog_texture, Rect2(point - Vector2.ONE * 4.0, Vector2(8, 8)), false, Color(0.9, 0.94, 1.0, 0.28))
			canvas.draw_circle(point, radius, Color(0.94, 0.97, 1.0, 0.28 + depth * 0.43), true, -1.0, true)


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


func _rural_roads(game, visible: Rect2) -> void:
	var highway: Rect2 = game.HIGHWAY
	var strip := highway.intersection(visible)
	if strip.has_area():
		# Keep the asphalt grain anchored to the road when the camera moves.
		var tile := float(ASPHALT.get_width())
		strip.position.x = highway.position.x + floorf((strip.position.x - highway.position.x) / tile) * tile
		strip.size.x = minf(highway.end.x, visible.end.x) - strip.position.x
		strip.position.y = highway.position.y
		strip.size.y = highway.size.y
		_surface(ASPHALT, strip, Color("#a3aaa7"))
		for y in [highway.position.y + 5, highway.end.y - 5]:
			_box(Rect2(strip.position.x, y, strip.size.x, 2), Color("#bcb9a7"))
		for y in [highway.get_center().y - 3, highway.get_center().y + 1]:
			_box(Rect2(strip.position.x, y, strip.size.x, 2), Color("#ba9747"))
		for x in range(ceili(strip.position.x / 224.0), floori(strip.end.x / 224.0) + 1):
			for y in [highway.position.y - 9, highway.end.y + 9]:
				_box(Rect2(x * 224, y, 6, 5), Color("#d9d7be"))
				_box(Rect2(x * 224, y + 3, 6, 2), Color("#ad532f"))
	for road: Rect2 in game.rural_roads:
		if not visible.intersects(road):
			continue
		_surface(ASPHALT, road, Color("#a89f8d"))
		var along := Vector2.RIGHT if road.size.x > road.size.y else Vector2.DOWN
		var center := road.get_center()
		var start := maxf(road.position.dot(along), visible.position.dot(along))
		var end := minf(road.end.dot(along), visible.end.dot(along))
		for i in range(floori(start / 68.0), ceili(end / 68.0)):
			var point := center + along * (i * 68 - center.dot(along))
			if road.has_point(point):
				_line(point, point + along * 26, Color("#968d72"), 2)


func _road_sign(center: Vector2, title: String, direction: int) -> void:
	var half_width := maxf(74.0, ceilf(_text_width(title, 15) * 0.5) + 30.0)
	var sign_rect := Rect2(center - Vector2(half_width, 17), Vector2(half_width * 2, 34))
	_box(Rect2(sign_rect.position + Vector2(6, 8), sign_rect.size), Color(INK, 0.43))
	for x in [-52, 52]:
		_box(Rect2(center + Vector2(x, 16), Vector2(4, 10)), Color("#99988d"))
	_box(sign_rect, Color("#214c40"))
	_outline(sign_rect.grow(-2), Color("#dfdfc5"), 1.5)
	_centered(center + Vector2(-16 * direction, 6), title, 15, PAPER)
	var tip := center + Vector2((half_width - 15) * direction, 0)
	_line(tip, tip - Vector2(23 * direction, 0), PAPER, 2.5)
	for y in [-7, 7]:
		_line(tip, tip - Vector2(8 * direction, y), PAPER, 2.5)


func _garden(game, crop) -> void:
	var center: Vector2 = crop.rect.get_center()
	var index := _food_icon_index(crop.product)
	if crop.fruit:
		var crown := Rect2(center - Vector2(61, 61), Vector2(122, 122))
		var leaves: Texture2D = game.landscape.foliage[posmod(hash(center), 3)]
		canvas.draw_texture_rect(leaves, Rect2(crown.position + shadow_vector * 21, crown.size), false, Color(0.03, 0.05, 0.04, 0.4))
		canvas.draw_circle(center, 9, Color("#553a23"))
		var opacity := lerpf(0.48, 1.0, smoothstep(15, 60, center.distance_to(game.player_position)))
		canvas.draw_texture_rect(leaves, crown, false, Color(1.0, 0.98, 0.73, opacity))
		for i in range(mini(crop.remaining, 7)):
			var offset := Vector2.from_angle(i * 2.4 + center.x) * (19 + i * 3)
			_draw_food_icon(index, center + offset, 13.0)
	else:
		var bed: Rect2 = crop.rect
		_box(bed.grow(3), Color("#4b3925"))
		_surface(GRASS, bed, Color("#a26439"))
		for i in range(3):
			_box(Rect2(bed.position + Vector2(1, 3 + i * 13), Vector2(130, 5)), Color(0.17, 0.09, 0.04, 0.55))
		for i in range(5):
			var point := center + Vector2((i - 2) * 25, (i % 2) * 8 - 4)
			var size := 36.0 if i < crop.remaining else 14.0
			canvas.draw_texture_rect(game.landscape.foliage[3], Rect2(point - Vector2.ONE * size * 0.5, Vector2.ONE * size), false)
			if i < crop.remaining:
				_draw_food_icon(index, point, 19.0)
	if game.nearby == crop and crop.remaining > 0:
		_outline(crop.rect.grow(3), GREEN)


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
			for y in range(146, int(road.end.y) - 24, 52):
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


func _street_detail(game, visible: Rect2) -> void:
	# Seed each short stretch independently so road damage stays put as the camera moves.
	var random := RandomNumberGenerator.new()
	for road: Rect2 in game.settlement_roads:
		var area := road.intersection(visible.grow(60.0))
		if not area.has_area():
			continue
		var along := Vector2.RIGHT if road.size.x > road.size.y else Vector2.DOWN
		var across := Vector2(along.y, along.x)
		var width := road.size.dot(across)
		for i in range(floori(area.position.dot(along) / 112), ceili(area.end.dot(along) / 112)):
			random.seed = hash(Vector2i(road.position) + Vector2i(along) * i)
			var start := along * (i * 112 + random.randf_range(28, 84)) + across * road.position.dot(across)
			if not road.has_point(start + across):
				continue
			var center := start + across * random.randf_range(width * 0.24, width * 0.76)
			var size := Vector2(random.randf_range(34, 78), random.randf_range(26, 62))
			canvas.draw_texture_rect(shadow, Rect2(center - size * 0.5, size), false, Color(1, 1, 1, 0.24))
			if random.randf() < 0.52:
				continue
			var direction := along.rotated(random.randf_range(-1.3, 1.3))
			var crack := PackedVector2Array([center])
			for j in range(9):
				var point := crack[-1] + direction * random.randf_range(2, 8) + direction.orthogonal() * random.randf_range(-5, 5)
				if not road.has_point(point):
					break
				crack.append(point)
			if crack.size() > 1:
				canvas.draw_polyline(crack, Color(0.04, 0.035, 0.03, 0.45), 0.85, true)
			for j in range(6):
				var edge := start + along * random.randf_range(-54, 54) + across * (width if j % 2 else 0.0)
				var radius := random.randf_range(3, 11)
				canvas.draw_texture_rect(fog_texture, Rect2(edge, Vector2.ZERO).grow(radius), false, Color(0.42, 0.36, 0.22, 0.36))


func _wall(rect: Rect2) -> void:
	_box(Rect2(rect.position + shadow_vector * 7.0, rect.size), Color(0.04, 0.06, 0.08, 0.15 + sunlight * 0.31))
	_surface(TILES, rect, Color("#777b72"))
	_surface(TILES, rect.grow(-1.5), Color("#b9b6a8"))
	_line(rect.position, Vector2(rect.end.x, rect.position.y), Color(0.96, 0.88, 0.71, 0.34), 1.1)
	_line(Vector2(rect.position.x, rect.end.y), rect.end, Color(0.08, 0.07, 0.06, 0.68), 1.8)


func _high_fence(rect: Rect2, condition: float) -> void:
	var axis := Vector2.RIGHT if rect.size.x > rect.size.y else Vector2.DOWN
	var span := rect.size.dot(axis)
	var start := rect.get_center() - axis * span * 0.5
	var finish := start + axis * span
	var shade := shadow_vector * 26.0
	if absf(axis.cross(shade)) > 0.5:
		canvas.draw_colored_polygon(PackedVector2Array([start, finish, finish + shade, start + shade]), Color(INK, 0.18 + sunlight * 0.35))
	_box(rect.grow(1.0), Color("#483426"))
	var count := maxi(1, roundi(span / 8.0))
	for i in range(count):
		var point := start + axis * span * (i + 0.5) / count
		var worn := fmod(i * 0.618 + 0.15, 1.0) > condition
		canvas.draw_circle(point, 4.9, Color("#392c21"))
		canvas.draw_circle(point, 3.9, Color("#896343") if worn else Color("#c39869").darkened(0.06 * (i % 3)))
		canvas.draw_arc(point, 2.4, 0.0, TAU, 12, Color("#79553a"), 0.8, true)
		if worn:
			_line(point, point + Vector2.from_angle(i * 2.3) * 4.0, INK, 1.3)


func _fence(rect: Rect2) -> void:
	_box(Rect2(rect.position + shadow_vector * 6.0, rect.size), Color(INK, 0.16 + sunlight * 0.32))
	_surface(BOARDS, rect, Color("#83735e"))
	var horizontal := rect.size.x > rect.size.y
	var axis := Vector2.RIGHT if horizontal else Vector2.DOWN
	var span := rect.size.dot(axis)
	var start := rect.get_center() - axis * span * 0.5
	_line(start - axis.orthogonal(), start + axis * span - axis.orthogonal(), Color("#ac987a"), 1.0)
	if span >= 10.0:
		var posts := maxi(1, ceili(span / 46.0))
		for i in range(posts + 1):
			var point := start + axis * lerpf(4.0, span - 4.0, float(i) / posts)
			_box(Rect2(point - Vector2(4, 4), Vector2(8, 8)), Color("#665744"))
			_box(Rect2(point - Vector2(3, 3), Vector2(6, 2)), Color("#9d896f"))


func _gate(door) -> void:
	var rect: Rect2 = door.rect
	var left := Vector2(rect.position.x + 2.0, rect.get_center().y)
	var right := Vector2(rect.end.x - 2.0, left.y)
	for post in [left, right]:
		_box(Rect2(post - Vector2(4, 4), Vector2(8, 8)), Color("#5f5140"))
	if door.state == door.State.BROKEN:
		_line(left + Vector2(4, -1), left + Vector2(12, -8), Color("#917a5e"), 3.0)
		_line(right + Vector2(-4, 1), right + Vector2(-10, 6), Color("#917a5e"), 3.0)
		return
	var open: bool = door.state == door.State.OPEN
	var end := left + Vector2.UP * left.distance_to(right) if open else right
	_line(left + Vector2(2, 4), end + Vector2(2, 4), Color(INK, 0.36), 6.0)
	_line(left, end, YELLOW if door.flash > 0.0 else Color("#a18a6c"), 5.0)
	_line(left + Vector2(-1, -1), end + Vector2(-1, -1), Color("#c0a888"), 1.0)
	_box(Rect2(end - Vector2(2, 2), Vector2(4, 4)), Color("#4b4d45"))


func _door(door) -> void:
	if door.is_gate:
		_gate(door)
		return
	if door.is_garage:
		_garage_door(door)
		return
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


func _garage_door(door) -> void:
	var rect: Rect2 = door.rect
	var shade := Color("#aab6b4") if door.flash <= 0.0 else YELLOW
	_box(Rect2(rect.position, Vector2(4, rect.size.y)), Color("#656b68"))
	_box(Rect2(Vector2(rect.end.x - 4, rect.position.y), Vector2(4, rect.size.y)), Color("#656b68"))
	if door.state == door.State.BROKEN:
		for i in range(3):
			var scrap := rect.position + Vector2(8 + i * (rect.size.x - 18) / 3.0, 4 + (i % 2) * 4)
			_line(scrap, scrap + Vector2(7, -5), shade.darkened(0.3), 3)
		return
	var lift: float = smoothstep(0.0, 1.0, door.garage_lift)
	var panel := Rect2(rect.position + Vector2(4, -28.0 * lift), Vector2(rect.size.x - 8, lerpf(13.0, 31.0, lift)))
	_box(Rect2(panel.position + Vector2(0, 3), panel.size), Color(INK, 0.4))
	_box(panel, Color(shade, lerpf(1.0, 0.8, lift)))
	_outline(panel, Color("#5d6866"))
	for i in range(1, 4):
		var y := panel.position.y + panel.size.y * i / 4.0
		_line(Vector2(panel.position.x + 1, y), Vector2(panel.end.x - 1, y), Color("#737f7d"))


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
	if opening.curtained:
		_box(Rect2(-half + 4, -6, half * 2 - 8, 12), Color("#c7b998"))
		for fold in range(ceili((half * 2.0 - 11.0) / 6.0)):
			var x := -half + 5.0 + fold * 6.0
			_line(Vector2(x, -5), Vector2(x + 1, 5), Color("#9d9075"), 1.3)
	canvas.draw_set_transform(Vector2.ZERO)


func _light_switch(rect: Rect2, lit: bool, highlighted: bool) -> void:
	_box(rect, Color("#323630"))
	_box(rect.grow(-1), Color("#bdb6a1"))
	var lever := Rect2(rect.get_center() + Vector2(-2, -3 if lit else 0), Vector2(4, 3))
	_box(lever, Color("#f5d899") if lit else Color("#686c62"))
	if highlighted:
		_outline(rect.grow(1), GREEN)


func _crack_count(opening) -> int:
	var remaining: float = float(opening.strength) / opening.max_strength()
	return clampi(ceili((1.0 - remaining) * 3.0), 0, 3)


func _shop_emblem(point: Vector2, grocery: bool, books: bool, video: bool) -> void:
	var bronze := Color("#b09b76")
	var ivory := Color("#e0d3b3")
	canvas.draw_circle(point + Vector2(0, 1.5), 19, Color("#393b34"), true, -1, true)
	canvas.draw_circle(point, 18, bronze, true, -1, true)
	var background := Color("#374e40") if grocery else Color("#54473d")
	canvas.draw_circle(point, 16, Color("#293e56") if books else background, true, -1, true)
	canvas.draw_arc(point, 15.4, 0.0, TAU, 36, Color(bronze, 0.62), 0.8, true)
	canvas.draw_set_transform(point)
	if video:
		_box(Rect2(-12, -7, 24, 14), ivory)
		_box(Rect2(-10, -5, 20, 7), Color("#232b31"))
		for x in [-6, 6]:
			canvas.draw_circle(Vector2(x, -1.5), 2.5, ivory)
		_box(Rect2(-7, 4, 14, 2), Color("#b64938"))
	elif books:
		for side in [-1, 1]:
			canvas.draw_colored_polygon(PackedVector2Array([
				Vector2(side, -5), Vector2(5 * side, -7), Vector2(10 * side, -7),
				Vector2(10 * side, 5), Vector2(5 * side, 5), Vector2(side, 7),
			]), ivory)
			for y in [-3, 0, 3]:
				_line(Vector2(3 * side, y), Vector2(8 * side, y - 1), bronze, 0.9)
			_line(Vector2(0, 9), Vector2(11 * side, 7), bronze, 1.3)
	elif grocery:
		canvas.draw_arc(Vector2(0, -1), 6.0, PI, TAU, 16, ivory, 1.5, true)
		canvas.draw_circle(Vector2(-4, -3), 3.1, Color("#c98563"), true, -1, true)
		canvas.draw_colored_polygon(PackedVector2Array([
			Vector2(0, -1), Vector2(3, -7), Vector2(8, -9), Vector2(7, -4), Vector2(3, -1),
		]), Color("#a6b88b"))
		canvas.draw_colored_polygon(PackedVector2Array([
			Vector2(-10, 0), Vector2(10, 0), Vector2(7, 8), Vector2(-7, 8),
		]), ivory)
		_line(Vector2(-10, 0), Vector2(10, 0), ivory, 2.2)
		for x in [-4, 0, 4]:
			_line(Vector2(x, 2), Vector2(x, 6), Color("#7b836c"), 1.1)
	else:
		_line(Vector2(-7, 8), Vector2(7, -7), ivory, 2.7)
		canvas.draw_polyline(PackedVector2Array([
			Vector2(3, -9), Vector2(3, -5), Vector2(6, -2), Vector2(10, -2), Vector2(12, -5),
		]), ivory, 2.0, true)
		_line(Vector2(7, 8), Vector2(-7, -6), bronze, 2.7)
		canvas.draw_colored_polygon(PackedVector2Array([
			Vector2(-12, -5), Vector2(-5, -12), Vector2(0, -8), Vector2(-8, -1),
		]), ivory)
	canvas.draw_set_transform(Vector2.ZERO)


func _storage_fixture(fixture, highlighted: bool) -> void:
	var rect: Rect2 = fixture.rect
	if fixture.bookshelf or fixture.video_shelf:
		_bookshelf(fixture, rect)
	elif fixture.house_index == -1:
		_shop_display(fixture, rect)
	elif fixture.title == "Холодильник":
		_fridge_top(rect)
	elif fixture.is_wardrobe():
		_drop_shadow(rect, 0.5)
		_surface(BOARDS, rect, Color("#695348"))
		_outline(rect, Color("#44382d"), 2.0)
		_outline(rect.grow(-3), Color("#917563"))
		var middle := rect.get_center()
		_line(Vector2(rect.position.x + 3, middle.y), Vector2(rect.end.x - 3, middle.y), Color("#4a3b31"))
	elif fixture.title == "Полка":
		_drop_shadow(rect, 0.48)
		_surface(BOARDS, rect, Color("#827566"))
		_outline(rect, Color("#444847"), 2)
		_shelf_contents(fixture, rect.grow(-2))
	else:
		_cabinet_top(rect)
	if highlighted:
		_outline(rect.grow(3), GREEN, 2)


func _shelf_contents(fixture, inside: Rect2) -> void:
	# A narrow rack can show only the front row. Ignore empty inventory slots.
	var limit := maxi(1, floori(inside.size.x / 10.0))
	var front: Array[Inventory.Stack] = []
	for stack in fixture.items:
		if stack != null and stack.quantity > 0:
			front.append(stack)
			if front.size() >= limit:
				break
	if front.is_empty():
		return
	var step := inside.size.x / front.size()
	for i in range(front.size()):
		var stack := front[i]
		var center := inside.position + Vector2(step * (i + 0.5), inside.size.y * 0.5)
		if loot_textures.has(stack.product):
			_fit_loot(stack, center, Vector2(minf(step - 1, 32), inside.size.y))
		else:
			_display_item(stack, center, minf(step, inside.size.y) / 36.0, 0.0)


func _bookshelf(fixture, rect: Rect2) -> void:
	_drop_shadow(rect, 0.55)
	_surface(BOARDS, rect, Color("#795239"))
	_outline(rect, Color("#443022"), 1.5)
	var inside := rect.grow(-4)
	_box(inside, Color("#3d2b21"))
	_line(rect.position + Vector2(2, 2), Vector2(rect.end.x - 2, rect.position.y + 2), Color("#c3966e"))
	var step := inside.size.x / Inventory.SkillLevels.VOLUMES
	var i := 0
	for stack in fixture.items:
		if stack == null:
			continue
		var center := inside.position + Vector2((i + 0.5) * step, inside.size.y * 0.5)
		_display_item(stack, center, 0.70, 0.035 if i % 2 else -0.035)
		i += 1
		if i >= Inventory.SkillLevels.VOLUMES:
			break


func _shop_display(fixture, rect: Rect2) -> void:
	var chilled: bool = fixture.title.begins_with("Холодильник")
	var produce: bool = fixture.title == "Овощной прилавок"
	var inside := rect.grow(-4)
	_drop_shadow(rect, 0.51)
	if chilled:
		_box(rect, Color("#424d4c"))
		_box(rect.grow(-1), Color("#adb8b4"))
		inside.size.y -= 3
		_box(inside, Color("#465b5d"))
		for y in range(5, int(inside.size.y), 4):
			_line(inside.position + Vector2(1, y), Vector2(inside.end.x - 1, inside.position.y + y), Color("#597073"))
	else:
		var wood := Color("#946f4c") if produce else Color("#77776b")
		_box(rect, Color("#463b2d") if produce else Color("#43473f"))
		_surface(BOARDS, rect.grow(-1), wood)
		_surface(BOARDS, inside, wood.darkened(0.44))
		_outline(inside.grow(1), wood.darkened(0.58))
		for y in range(6, int(inside.size.y), 6):
			_line(inside.position + Vector2(0, y), Vector2(inside.end.x, inside.position.y + y), wood.darkened(0.54))
		for x in [2, rect.size.x - 2]:
			for y in [2, rect.size.y - 2]:
				canvas.draw_circle(rect.position + Vector2(x, y), 0.9, Color("#bcb49f"), true, -1, true)

	var sections: int = fixture.items.size()
	while sections > 1 and fixture.items[sections - 1] == null:
		sections -= 1
	var section_width := inside.size.x / float(sections)
	for i in range(1, sections):
		var divider := inside.position + Vector2(i * section_width, 0)
		_line(divider, divider + Vector2(0, inside.size.y), Color("#a4b3b0") if chilled else Color("#867056") if produce else Color("#898a7c"), 2)
	for i in range(sections):
		var stack: Inventory.Stack = fixture.items[i]
		if stack == null:
			continue
		var center := inside.position + Vector2((i + 0.5) * section_width, inside.size.y * 0.5)
		if loot_textures.has(stack.product):
			_fit_loot(stack, center, Vector2(minf(section_width - 3, 34), inside.size.y - 3))
			continue
		if stack.quantity > 1:
			_display_item(stack, center + Vector2(3, -5), 0.61, 0.14)
		if stack.quantity > 2:
			_display_item(stack, center + Vector2(-4, -4), 0.61, -0.19)
		_display_item(stack, center + Vector2(0, 4 if stack.quantity > 1 else 0), 0.69, 0.0)

	if chilled:
		_box(inside, Color("#b9dfdf33"))
		_outline(inside, Color("#b6c9c6"))
		_line(inside.position + Vector2(2, 2), Vector2(inside.end.x - 2, inside.position.y + 2), Color("#dcece6a0"), 1.3)
		for i in range(sections):
			var x := inside.position.x + (i + 0.5) * section_width
			canvas.draw_colored_polygon(PackedVector2Array([
				Vector2(x + 4, inside.position.y + 3), Vector2(x + 8, inside.position.y + 3),
				Vector2(x - 1, inside.end.y - 5), Vector2(x - 4, inside.end.y - 5),
			]), Color("#e3faf22c"))
		var vent := Rect2(inside.position.x + 1, inside.end.y + 2, inside.size.x - 2, 3)
		_box(vent, Color("#465352"))
		for x in range(3, int(vent.size.x), 4):
			_line(vent.position + Vector2(x, 0), vent.position + Vector2(x, 2), Color("#7d8b88"))


func _display_item(stack: Inventory.Stack, point: Vector2, scale_factor: float, angle: float) -> void:
	canvas.draw_set_transform(point, angle, Vector2.ONE * scale_factor)
	_item_icon(stack, Vector2.ZERO)
	canvas.draw_set_transform(Vector2.ZERO)


func _nearest_burner(rect: Rect2, player: Vector2) -> Vector2:
	var offset := player - rect.get_center()
	return rect.position + rect.size * Vector2(0.26 if offset.x <= 0 else 0.74, 0.39 if offset.y < 0 else 0.74)


func _stove(rect: Rect2, highlighted: bool, heating: bool, player: Vector2) -> void:
	_prop(stove_top, rect)
	if heating:
		var burner := _nearest_burner(rect, player)
		for radius in [0.07, 0.135]:
			canvas.draw_circle(burner, rect.size.x * radius, Color("#eb7343"), false, 1.2, true)
	if highlighted:
		_outline(rect.grow(3), GREEN, 2)


func _fridge_top(rect: Rect2) -> void:
	_prop(FRIDGE, rect, Color("#d9ded8"))


func _cabinet_top(rect: Rect2) -> void:
	_prop(CABINET, rect)


func _water_fixture(rect: Rect2, kind: int, highlighted: bool, game) -> void:
	if kind == game.WaterSource.Kind.TOILET:
		_prop(toilet, rect)
	elif kind == game.WaterSource.Kind.BATH:
		_prop(bath, rect)
	else:
		_prop(SINK, rect, Color("#c7ccc6"))
	if highlighted:
		_outline(rect.grow(3), Color(GREEN, 0.78), 2)


func _dining_table(table) -> void:
	var rect: Rect2 = table.rect
	_drop_shadow(rect, 0.52)
	_box(rect, Color("#4b3023"))
	var center := rect.get_center()
	var oak := Color("#a17650").darkened(fposmod(center.x, 7.0) * 0.025)
	for i in range(int(rect.size.y / 8)):
		var board := Rect2(rect.position + Vector2(1, 1 + i * 8), Vector2(44, minf(8, rect.size.y - i * 8 - 2)))
		_box(board, oak.lightened(0.025 * (i % 3)))
		_line(board.position, board.position + Vector2(44, 0), Color("#e1b78466"))
		_line(board.end - Vector2(44, 0.5), board.end - Vector2(0, 0.5), Color("#38231659"))
		for j in range(3):
			var grain := board.position + Vector2(posmod(i * 13 + j * 7, 22), 1 + j * 2)
			_line(grain, grain + Vector2(12 + i * 2, 0.4), Color("#522d162e"))
	_box(Rect2(center.x - 6, rect.position.y, 12, rect.size.y), Color("#725142"))
	for x in [-4, 4]:
		_line(Vector2(center.x + x, rect.position.y), Vector2(center.x + x, rect.end.y), Color("#d4b98d"))
	for at: Vector2 in table.row_centers:
		for side in [-1, 1]:
			var plate := at + Vector2(side * 14, 0)
			canvas.draw_circle(plate + Vector2(1, 1), 6, Color("#35221d99"), true, -1, true)
			canvas.draw_circle(plate, 5.5, Color("#d8d5bc"), true, -1, true)
			canvas.draw_circle(plate, 3.8, Color("#a6a894"), false, 1, true)
			var cutlery := plate + Vector2(0, side * 8)
			_line(cutlery - Vector2(5, 0), cutlery + Vector2(4, 0), Color("#c9c6b8"), 1.5)


func _dining_chair(rect: Rect2, facing: Vector2) -> void:
	_drop_shadow(rect, 0.45)
	_box(rect, Color("#503425"))
	_box(rect.grow(-2), Color("#996e49"))
	_box(rect.grow(-4), Color("#686448"))
	_outline(rect.grow(-5), Color("#a49971"), 1)
	var back := rect.get_center() - facing * 10
	_line(back - Vector2(0, 12), back + Vector2(0, 12), Color("#432919"), 5)
	_line(back - Vector2(0, 11), back + Vector2(0, 11), Color("#b78a5c"), 2.5)


func _rest_furniture(place, highlighted: bool) -> void:
	var rect: Rect2 = place.rect
	if place.dining_direction != Vector2.ZERO:
		_dining_chair(rect, place.dining_direction)
	elif place.is_chair:
		_prop(armchair, rect)
	elif place.back_at_bottom:
		_drop_shadow(rect, 0.45)
		canvas.draw_set_transform(rect.get_center(), PI)
		canvas.draw_texture_rect(SOFA, Rect2(-rect.size * 0.5, rect.size), false)
		canvas.draw_set_transform(Vector2.ZERO)
	else:
		_prop(BED if place.is_bed else SOFA, rect)
	if highlighted:
		_outline(rect.grow(3), Color(GREEN, 0.78), 2)


func _actor(position: Vector2, direction: Vector2, stride: float, sprite: Texture2D, size: Vector2,
		tint := Color.WHITE, lying := false, outfit: Clothing.Look = null) -> void:
	var sway := 0.0 if lying else sin(stride)
	var lifted := Vector2(0.1 * sin(stride * 2.0), 0.8 * sway)
	if not lying:
		canvas.draw_set_transform(position + shadow_vector * 12.0, direction.angle())
		canvas.draw_texture_rect(sprite, Rect2(-size * 0.53, size * 1.06), false, Color(0.04, 0.05, 0.07, 0.13 + sunlight * 0.33))
	canvas.draw_set_transform(position, direction.angle() + 0.035 * sway)
	var bounds := Rect2(-size * 0.5, size)
	canvas.draw_texture_rect(shadow, bounds.grow(6), false, Color(1, 1, 1, 0.76))
	if not lying and stride > 0.0:
		for foot in [-1.0, 1.0]:
			var step := Vector2(-13 + 2.9 * sway * foot, 4.3 * foot)
			canvas.draw_texture_rect(shadow, Rect2(step - Vector2(6, 3), Vector2(12, 6)), false, Color(1, 1, 1, 0.74))
	clothing.draw(canvas, sprite, Rect2(bounds.position + lifted, size), tint, outfit)
	canvas.draw_set_transform(Vector2.ZERO)


func _player(game) -> void:
	var position: Vector2 = game.player_position
	var outfit: Clothing.Look = game.inventory.outfit()
	if game.sleep_on_ground:
		_actor(position, game.player_facing, 0.0, SURVIVOR_RESTING, Vector2(54, 22), Color.WHITE, true, outfit)
		return
	if game.player_climb != null and game.player_health > 0:
		_climber(game.player_climb, false, Color.WHITE, outfit)
		return
	if game.resting_at != null and game.gesture.is_empty() and game.action_item == null:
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
	if game.cook_duration > 0.0:
		_cook_pose(game, position, facing, tint, outfit)
		return
	if game.saw_target != null:
		_saw_pose(game, position, facing, tint, outfit)
		return
	if game.hammer_job != null or (game.attack_left > 0.0 and game.swing_weapon == Inventory.Product.HAMMER):
		_hammer_pose(game, position, facing, tint, outfit)
		return
	if game.chop_tree.w > 0.0:
		_chop_pose(game, position, facing, tint, outfit)
		return
	if game.unarmed_left > 0.0 and not game.stomping:
		_shove_pose(game, position, facing, tint, outfit)
		return
	if game.fleet.refuel != null or game.action_item != null or game.washing != null or not game.gesture.is_empty() and game.attack_left <= 0 and game.unarmed_left <= 0:
		_hand_pose(game, position, facing, tint, outfit)
		return
	var size := Vector2(31, 32)
	if game.player_stride > 0 and game.limp:
		var phase: float = game.player_stride
		var load_leg := maxf(0, sin(phase))
		canvas.draw_set_transform(position, facing.angle())
		_draw_boot(Vector2(-14 + 5 * sin(phase), -5), Color("#292924"))
		_draw_boot(Vector2(-14 - 1.6 * sin(phase), 6), Color("#37332c"))
		canvas.draw_set_transform(Vector2.ZERO)
		position += Vector2(-2.4 * load_leg, -3.2 * load_leg).rotated(facing.angle())
		facing = facing.rotated(-0.13 * load_leg)
	elif game.idle_seconds > 0.0:
		var inhale := 0.5 - 0.5 * cos(TAU * game.idle_seconds / 4.2)
		size += Vector2(0.8, 1.7) * inhale
		position += facing * (0.8 * inhale)
	_actor(position, facing, game.player_stride, SURVIVOR, size, tint, false, outfit)
	if game.unarmed_left > 0.0:
		_stomp_pose(game, position, facing)
	var angle := facing.angle() - 0.24
	if game.attack_left > 0.0:
		var progress: float = 1.0 - game.attack_left / game.attack_duration
		angle = game.swing_direction.angle() + lerpf(-1.05, 1.0, progress)
		canvas.draw_arc(position, reach * (43.0 / 70.0), angle - 0.22, angle + 0.42, 14, Color(PAPER, 0.35 * (1.0 - progress)), 1.2, true)
	if game.held_product == Inventory.Product.HANDSAW:
		canvas.draw_set_transform(position, facing.angle())
		_handsaw(Vector2(13, 12), 0.65)
		canvas.draw_set_transform(Vector2.ZERO)
	elif game.integrity > 0 or game.attack_left > 0.0:
		canvas.draw_set_transform(position, angle)
		_weapon(game.held_product, Vector2(13, 12), game.integrity <= game.LOW_INTEGRITY, 0.5)
		canvas.draw_set_transform(Vector2.ZERO)


func _player_fall(body, t: float) -> void:
	var buckle := sin(PI * smoothstep(0.0, 0.52, t))
	var collapse := smoothstep(0.18, 0.73, t)
	var settle := sin(PI * smoothstep(0.72, 1.0, t))
	var center: Vector2 = body.position + body.facing * (4.5 * buckle - 2.0 * settle)
	canvas.draw_set_transform(center, body.facing.angle() + 0.24 * buckle - 0.08 * settle)
	var size := Vector2(31, 32).lerp(Vector2(50, 25), collapse) + Vector2(-5 * buckle, 2 * settle)
	var pose := Rect2(-size * 0.5, size)
	_drop_shadow(pose.grow(2), 0.5)
	var blend := smoothstep(0.27, 0.64, t)
	var outfit: Clothing.Look = body.visible_outfit()
	clothing.draw(canvas, SURVIVOR, pose, Color(Color.WHITE, 1.0 - blend), outfit)
	clothing.draw(canvas, SURVIVOR_RESTING, pose, Color(Color.WHITE, blend), outfit)
	canvas.draw_set_transform(Vector2.ZERO)


func _hand_pose(game, position: Vector2, facing: Vector2, tint: Color, outfit: Clothing.Look, zoom := 1.0) -> void:
	var action: String = game.gesture
	var elapsed: float = game.gesture_time
	var t: float = elapsed / game.gesture_duration
	var part: int = game.gesture_part
	if game.fleet.refuel != null:
		action = "refuel"
		elapsed = game.fleet.refuel.elapsed
	elif game.washing != null:
		action = "wash"
		elapsed = game.washing.elapsed
	elif game.action_item != null:
		action = "tear" if game.item_action == Inventory.ItemAction.TEAR else "stitch"
		if game.item_action == Inventory.ItemAction.READ:
			action = "read"
		elapsed = game.item_action_duration - game.item_action_left
	elif not game.gesture_direction.is_zero_approx() and zoom == 1.0:
		facing = game.gesture_direction
	var reach := smoothstep(0, 0.26, t) * (1.0 - smoothstep(0.74, 1.0, t))
	var wave := sin(elapsed * TAU * 2.0)
	var left := Vector2(10, -7)
	var right := Vector2(10, 7)
	var lean := 0.0
	var cloth := Color("#cabfa5")
	var wrap_at := Vector2.ZERO
	canvas.draw_set_transform(position, facing.angle(), Vector2.ONE * zoom)
	match action:
		"refuel":
			var grip: float = game.fleet.refuel.extension()
			lean = 2.2 * grip
			left += Vector2(8, 2) * grip
			right += Vector2(9 + sin(elapsed * 3.0), -4) * grip
			var handle: Vector2 = (game.fleet.refuel.handle() - position).rotated(-facing.angle())
			if handle.x > 0 and handle.length() <= 26:
				right = handle.limit_length(22)
				left = right + Vector2(-3, -6)
		"bite_food", "consume":
			var lift := reach * (0.88 + 0.12 * wave)
			right = Vector2(17, 9).lerp(Vector2(7, 1), lift)
			left = Vector2(13, -7).lerp(Vector2(9, -3), lift)
			lean = (-1.4 if action == "consume" else 1.4) * lift
		"wrap":
			wrap_at = [Vector2(1, 1), Vector2(11, -6), Vector2(-8, 7), Vector2(4, -2), Vector2(7, 0)][part]
			var support := wrap_at + Vector2(-2, -3)
			if part == 2:
				support = Vector2(-5, 2)
			left = left.lerp(support, reach)
			right = right.lerp(wrap_at + Vector2.from_angle(t * TAU * 3) * 5, reach)
			lean = -3.0 * reach if part == 2 else 1.5 * reach
		"tear", "stitch", "wash":
			var pull := 0.5 - 0.5 * cos(elapsed * TAU * (1.2 if action == "tear" else 2.1))
			if action == "tear":
				left = Vector2(16 - 6 * pull, -4 - 12 * pull)
				right = Vector2(left.x, -left.y)
				lean = -2 * pull
			elif action == "stitch":
				left = Vector2(14, -4)
				right = Vector2(14 - 5 * pull, 1 + 12 * pull)
			else:
				lean = 2 + 2.5 * wave
				left = Vector2(17 + 4 * wave, -5)
				right = Vector2(17 - 4 * wave, 5)
				cloth = Color("#85a6ac")
			if game.action_item != null and game.action_item.product == Inventory.Product.JEANS:
				cloth = Color("#596e86")
		"pickup":
			var bend := sin(PI * smoothstep(0, 0.98, t))
			lean = bend * 6
			right += Vector2(13, -5) * bend
			left += Vector2(3, -4) * bend
		"search":
			lean = reach * 4
			right += Vector2(9 + 4 * wave, -3 + wave * 4) * reach
			left += Vector2(8 - 4 * wave, 2) * reach
		"window", "door":
			lean = 3 * reach
			var sweep := (t - 0.5) * part * 15
			right += Vector2(12 - absf(sweep), sweep - 3) * reach
			if action == "window":
				left += Vector2(11 - absf(sweep), sweep + 3) * reach
		"dress":
			var lower := part == Inventory.LEGS_SLOT or part == Inventory.FOOTWEAR_SLOT
			var target := Vector2(-12 + 10 * t, 5) if lower else Vector2(8 - 14 * t, 8)
			lean = -4 * reach if lower else 0.0
			if part == Inventory.HEAD_SLOT:
				target = Vector2(5, 3)
			if part >= Inventory.ACCESSORY_START:
				target = Vector2(10, -4)
			right = right.lerp(target, reach)
			left = left.lerp(Vector2(target.x, -absf(target.y)), reach)
	var torso := Vector2(lean, sin(game.player_stride) * 0.8)
	var size := Vector2(31 - absf(lean), 32)
	_drop_shadow(Rect2(-size * 0.5, size), 0.54)
	clothing.draw(canvas, SURVIVOR, Rect2(torso - size * 0.5, size), tint, outfit)
	var skin := Color("#c99f7b") * tint
	var sleeve := Clothing.shirt_tone(outfit.fabric) * tint if outfit.fabric >= 0 else skin
	var length: float = Clothing.sleeve_length(outfit)
	if action == "read":
		left = Vector2(16, -9)
		right = Vector2(16, 9 - 10 * pow(maxf(0, sin(elapsed * 2.0)), 12))
		_box(Rect2(10, -10, 13, 20), Color("#764834") * tint)
		_box(Rect2(11, -9, 11, 18), PAPER * tint)
		_line(Vector2(11, 0), Vector2(22, 0), Color("#887551") * tint)
	if action in ["tear", "wash", "stitch"]:
		var edge := right if action != "stitch" else Vector2(14, 5)
		_line(left, edge, cloth.darkened(0.4), 8)
		_line(left, edge, cloth, 6)
		if action == "stitch":
			_line(edge, right, PAPER, 0.7)
			_line(right, right + Vector2(3, -4), Color("#bfcbd1"), 1.2)
		elif action == "wash":
			for i in range(6):
				var phase := fposmod(elapsed * 2.0 + i * 0.17, 1.0)
				canvas.draw_circle(Vector2(17 + phase * 8, sin(i * 7.0) * 10), 1.4 * (1 - phase), Color("#acdbe9"))
	if action == "dress" and part < Inventory.ACCESSORY_START:
		var seam := sleeve if part == Inventory.BODY_SLOT else Color("#526882")
		_line(left, right, seam.darkened(0.35), 4)
		_line(left, right, seam.lightened(0.12), 2)
	for side in [-1, 1]:
		var palm := left if side < 0 else right
		var shoulder := torso + Vector2(2, 8 * side)
		var mid := shoulder.lerp(palm, 0.5)
		var bend := sqrt(maxf(0, 100 - mid.distance_squared_to(palm)))
		var outward := Vector2(-0.4, 0.92 * side) if palm.x >= shoulder.x else Vector2(-0.1, 0.99 * side)
		var elbow := mid + outward * minf(7.0, bend)
		_work_arm(shoulder, elbow, palm, skin, sleeve, length)
		canvas.draw_circle(elbow, 2.05, sleeve.darkened(0.18) if length == 1 else skin.darkened(0.18))
		_line(elbow + Vector2(0, -0.7), palm, skin, 1.2)
		canvas.draw_circle(palm, 2.4, skin, true, -1, true)
	match action:
		"consume":
			_line(right, right + Vector2(7, 2 - 5 * reach), Color("#91b8bb"), 5)
			_line(right, right + Vector2(7, 2 - 5 * reach), PAPER, 1)
		"bite_food":
			var icon := _food_icon_index(part)
			if icon >= 0:
				_draw_food_icon(icon, right, 11.0 - 3.0 * t)
		"wrap":
			_line(wrap_at, right, PAPER, 2.0)
			canvas.draw_arc(wrap_at, 4, 0, TAU * t, 18, PAPER, 1.8, true)
		"pickup":
			if t > 0.36:
				canvas.draw_circle(right, 3.0, Color("#b4976c"))
	canvas.draw_set_transform(Vector2.ZERO)


func _hammer_pose(game, position: Vector2, facing: Vector2, tint: Color, outfit: Clothing.Look) -> void:
	var work: bool = game.hammer_job != null
	var phase: float
	var contact: Vector2
	var lift: float
	if work:
		phase = game.hammer_job.phase()
		contact = game._hammer_contact()
		lift = smoothstep(0.20, 0.78, phase) * (1.0 - smoothstep(0.78, 1.0, phase))
	else:
		var swing: float = 1.0 - game.attack_left / game.attack_duration
		phase = fposmod(swing - 0.5, 1.0)
		contact = game.hit_position
		facing = position.direction_to(contact)
		if facing.is_zero_approx():
			facing = game.swing_direction
		var windup := lerpf(0.45, 1.0, smoothstep(0.0, 0.23, swing))
		lift = windup * (1.0 - smoothstep(0.23, 0.5, swing)) + 0.45 * smoothstep(0.67, 1.0, swing)
	# Rotate the tool around the grip. At contact the flat face points forward.
	var rebound := sin(PI * clampf(phase / (0.13 if work else 0.32), 0.0, 1.0))
	var reach := clampf(position.distance_to(contact), 16.0, 34.0 if work else 38.0)
	var angle := lerpf(1.32, -1.84, lift) - rebound * 0.38
	var grip := Vector2(reach, 0) - Vector2(16, -9).rotated(1.32) * 0.7
	var palm := grip.lerp(Vector2(4, -16), lift) + Vector2(-2, -1) * rebound
	var origin := palm + Vector2(6, 0).rotated(angle)
	var lean := Vector2(3.5 - lift * 6.0 - rebound, -lift * 2.0)
	canvas.draw_set_transform(position, facing.angle())
	_drop_shadow(Rect2(-17, -14, 35, 28), 0.54)
	clothing.draw(canvas, SURVIVOR, Rect2(lean - Vector2(15.5, 16), Vector2(31, 32)), tint, outfit)
	var skin := Color("#bb9b79") * tint
	var sleeve := Clothing.shirt_tone(outfit.fabric) * tint if outfit.fabric >= 0 else skin
	var length := Clothing.sleeve_length(outfit)
	_work_arm(lean + Vector2(1, -8), palm * 0.45 + Vector2(-5 * lift, -10), palm, skin, sleeve, length)
	var support := Vector2(reach * 0.62, 10) if work else Vector2(10, 8)
	_work_arm(lean + Vector2(1, 8), Vector2(7, 14), support, skin, sleeve, length)
	canvas.draw_circle(support, 2.4, skin)
	canvas.draw_set_transform(position + origin.rotated(facing.angle()), facing.angle() + angle)
	_weapon(Inventory.Product.HAMMER, Vector2.ZERO, game.integrity <= game.LOW_INTEGRITY, 0.7)
	canvas.draw_circle(Vector2(-6, 0), 2.5, skin)
	canvas.draw_set_transform(Vector2.ZERO)


func _chop_pose(game, position: Vector2, facing: Vector2, tint: Color, outfit: Clothing.Look) -> void:
	var phase: float = game.chop_stroke_phase()
	var reach := 1.0 - smoothstep(0.0, 0.30, phase) + smoothstep(0.69, 1.0, phase)
	var windup := smoothstep(0.11, 0.62, phase) * (1.0 - smoothstep(0.69, 1.0, phase))
	var torso := Vector2(3.5 * reach - 2.8 * windup, -1.5 * windup)
	var tree: Vector4 = game.chop_tree
	var bark := maxf(0.0, position.distance_to(Vector2(tree.x, tree.y)) - tree.z)
	var blade := Vector2(4.0 - 5.0 * windup, -11.0 - 8.0 * windup).lerp(Vector2(bark, 0.0), reach)
	var angle := lerpf(-1.7, -0.14, reach)
	var axe_scale := 0.74
	var axe_origin := blade - (Vector2(17, -4) * axe_scale).rotated(angle)
	var forward_hand := axe_origin + (Vector2(-3, 1) * axe_scale).rotated(angle)
	var rear_hand := axe_origin + (Vector2(-12, 3) * axe_scale).rotated(angle)
	var facing_angle := facing.angle()

	canvas.draw_set_transform(position + torso.rotated(facing_angle), facing_angle - windup * 0.26)
	_drop_shadow(Rect2(-17, -14, 35, 28), 0.54)
	clothing.draw(canvas, SURVIVOR, Rect2(-15.5, -16, 31, 32), tint, outfit)
	canvas.draw_set_transform(position, facing_angle)
	var skin := Color("#bb9b79") * tint
	var sleeve := Clothing.shirt_tone(outfit.fabric) * tint if outfit.fabric >= 0 else skin
	var sleeve_length: float = Clothing.sleeve_length(outfit)
	for side in [-1.0, 1.0]:
		var shoulder := torso + Vector2(2, side * 8.0)
		var palm := forward_hand if side < 0.0 else rear_hand
		var elbow := shoulder.lerp(palm, 0.45) + Vector2(-4.0 * windup, side * (4.5 - reach * 2.0))
		_work_arm(shoulder, elbow, palm, skin, sleeve, sleeve_length)
	canvas.draw_set_transform(position + axe_origin.rotated(facing_angle), facing_angle + angle)
	_weapon(Inventory.Product.AXE, Vector2.ZERO, game.integrity <= game.LOW_INTEGRITY, axe_scale)
	canvas.draw_set_transform(position, facing_angle)
	for palm: Vector2 in [forward_hand, rear_hand]:
		canvas.draw_circle(palm, 2.35, skin, true, -1.0, true)
	canvas.draw_set_transform(Vector2.ZERO)


func _cook_pose(game, position: Vector2, facing: Vector2, tint: Color, outfit: Clothing.Look) -> void:
	var elapsed: float = game.cook_duration - game.cook_left
	var cutting: bool = game.cook_cutting
	var frying: bool = not game.disinfecting and Cooking.RECIPES[game.cook_recipe][1] == Inventory.Product.PAN
	var phase := elapsed * 4.8
	var stroke: float = game.game_audio.knife_stroke(elapsed) if cutting else sin(phase)
	var torso := Vector2(1.0 + stroke * 1.8, 0)
	var angle := facing.angle()
	var stove: Rect2 = game.cook_stove.rect
	var burner := _nearest_burner(stove, position)
	var skin := Color("#bb9b79") * tint
	var sleeve := Clothing.shirt_tone(outfit.fabric) * tint if outfit.fabric >= 0 else skin
	var length: float = Clothing.sleeve_length(outfit)
	var brace := Vector2(19, -7)
	var grip := Vector2(18 + stroke * 4, 7 + cos(phase) * 3)
	if not cutting:
		# Cookware stays on the burner even when the player stands back.
		var pan := burner
		var handle := pan.direction_to(position + brace.rotated(angle))
		if frying:
			_line(pan, pan + handle * 18.0, Color("#342d29"), 4)
		else:
			_line(pan - handle * 13.0, pan + handle * 13.0, Color("#484744"), 4)
		canvas.draw_circle(pan, 11, Color("#a59b86"), true, -1, true)
		canvas.draw_circle(pan, 9.5, Color("#322c25") if frying else Color("#779494"), true, -1, true)
		var ingredient := Color("#d39d62") if frying else Color("#ebe1ba")
		for i in range(5):
			var point := pan + Vector2.from_angle(i * 2.4 + phase * 0.24) * (2.0 + i)
			if game.disinfecting:
				_line(point - Vector2(2, 2), point + Vector2(2, 2), Color("#cecaba"), 3.0)
			else:
				canvas.draw_circle(point, 2.6, ingredient, true, -1, true)
		var tip := pan + Vector2.from_angle(phase) * 5.0
		var hand := position + grip.rotated(angle)
		if hand.distance_to(tip) < 34.0:
			_line(hand, tip, Color("#ae8152"), 2.2)
			canvas.draw_circle(tip, 2.5, Color("#be976e"), true, -1, true)
		else:
			_line(hand, hand + facing * 11.0, Color("#ae8152"), 2.2)
		for i in range(4):
			var age := fposmod(elapsed + i * 0.32, 1.28) / 1.28
			var steam := pan + Vector2(sin(age * 5 + i) * 6, -age * 24)
			canvas.draw_texture_rect(fog_texture, Rect2(steam, Vector2.ZERO).grow(4 + age * 6), false, Color(1, 0.97, 0.9, 0.42 * (1.0 - age)))
	canvas.draw_set_transform(position, angle)
	if cutting:
		_box(Rect2(15, -11, 18, 22), Color("#795237"))
		_box(Rect2(16, -10, 16, 20), Color("#b18b61"))
		for i in range(4):
			canvas.draw_circle(Vector2(21 + i * 2.7, -3), 2.5, Color("#a54930"), true, -1, true)
		grip = Vector2(18 + stroke * 7, 9 - stroke * 4)
		var tip := grip + Vector2(5 - stroke * 4, -14)
		_line(grip, tip, Color("#44382d"), 4.5)
		_line(grip, tip, Color("#b4c1c6"), 3.1)
		_line(grip + Vector2.RIGHT, tip + Vector2.RIGHT, Color("#fcfbef"), 1.0)
		_line(grip - Vector2(0, 2), grip + Vector2(0, 4), Color("#312923"), 3.5)
		brace.x += sin(phase) * 1.2
	_drop_shadow(Rect2(-17, -14, 35, 28), 0.54)
	clothing.draw(canvas, SURVIVOR, Rect2(Vector2(-15.5, -16) + torso, Vector2(31, 32)), tint, outfit)
	_work_arm(torso + Vector2(2, -8), Vector2(10 + stroke, -13), brace, skin, sleeve, length)
	_work_arm(torso + Vector2(2, 8), Vector2(9 + stroke * 3, 14), grip, skin, sleeve, length)
	for palm: Vector2 in [grip, brace]:
		canvas.draw_circle(palm, 2.4, skin, true, -1, true)
	canvas.draw_set_transform(Vector2.ZERO)


func _saw_pose(game, position: Vector2, facing: Vector2, tint: Color, outfit: Clothing.Look) -> void:
	var elapsed: float = game.saw_duration - game.saw_left
	var stroke: float = game.game_audio.saw_stroke_position(elapsed)
	var torso := Vector2(lerpf(-1.5, 3.5, stroke), 0.5)
	var tool := Vector2(lerpf(17.0, 31.0, stroke), 3.0)
	var grip := tool + Vector2(-13.0, 0.0)
	var brace := Vector2(26.0, -7.0)
	var angle := facing.angle()
	var log_center := position + Vector2(26.0, 5.0).rotated(angle)
	_ground_item(game.saw_target, log_center, false, angle + PI * 0.5)

	canvas.draw_set_transform(position, angle)
	_drop_shadow(Rect2(-17, -14, 35, 28), 0.54)
	clothing.draw(canvas, SURVIVOR, Rect2(Vector2(-15.5, -16) + torso, Vector2(31, 32)), tint, outfit)
	var skin := Color("#bb9b79") * tint
	var sleeve := Clothing.shirt_tone(outfit.fabric) * tint if outfit.fabric >= 0 else skin
	var sleeve_length: float = Clothing.sleeve_length(outfit)
	_work_arm(torso + Vector2(2, -8), Vector2(14, -12), brace, skin, sleeve, sleeve_length)
	_work_arm(torso + Vector2(2, 8), Vector2(lerpf(0.0, 11.0, stroke), 11.0), grip, skin, sleeve, sleeve_length)
	_handsaw(tool, 0.92)
	canvas.draw_circle(grip, 2.35, skin, true, -1.0, true)
	canvas.draw_circle(brace, 2.35, skin, true, -1.0, true)
	canvas.draw_set_transform(Vector2.ZERO)


func _work_arm(shoulder: Vector2, elbow: Vector2, palm: Vector2, skin: Color, sleeve: Color, sleeve_length: float) -> void:
	_line(shoulder, elbow, Color(INK, 0.7), 5.3)
	_line(elbow, palm, Color(INK, 0.7), 4.8)
	canvas.draw_circle(elbow, 2.6, INK)
	_line(shoulder, elbow, skin.darkened(0.24), 4.1)
	_line(elbow, palm, skin.darkened(0.12), 3.6)
	if sleeve_length > 0.0:
		_line(shoulder, shoulder.lerp(elbow, sleeve_length), sleeve.darkened(0.24), 4.1)


func _stomp_pose(game, position: Vector2, facing: Vector2) -> void:
	var time: float = 1.0 - game.unarmed_left / game.unarmed_duration
	var reach := sin(PI * smoothstep(0.0, 0.83, time))
	var foot: Vector2 = position.lerp(game.stomp_contact, reach)
	var size := Vector2(12, 6) * reach
	canvas.draw_set_transform(foot, facing.angle())
	_box(Rect2(-size * 0.5, size), Color("#2b301f"))
	canvas.draw_set_transform(Vector2.ZERO)


func _shove_pose(game, position: Vector2, facing: Vector2, tint: Color, outfit: Clothing.Look) -> void:
	var t: float = 1.0 - game.unarmed_left / game.unarmed_duration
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
		_weapon(game.held_product, torso + Vector2(-7, 12), game.integrity <= game.LOW_INTEGRITY, 0.5)
	clothing.draw(canvas, SURVIVOR, Rect2(Vector2(-15.5, -16) + torso, Vector2(31, 32)), tint, outfit)
	var skin := Color("#bb9b79")
	var sleeve := Clothing.shirt_tone(outfit.fabric) if outfit.fabric >= 0 else skin
	var sleeve_length: float = Clothing.sleeve_length(outfit)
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
	clothing.draw(canvas, ZOMBIE, Rect2(-size * 0.5 + lean, size), tint, zombie.visible_outfit())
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
	var outfit: Clothing.Look = zombie.visible_outfit()
	clothing.draw(canvas, ZOMBIE_BODY, pose, Color(1, 1, 1, blend), outfit)
	clothing.draw(canvas, ZOMBIE, pose, Color(1, 0.83 + tip * 0.17, 0.8 + tip * 0.2, 1.0 - blend), outfit)
	canvas.draw_set_transform(Vector2.ZERO)


func _climber(climb, zombie: bool, tint: Color, outfit: Clothing.Look) -> void:
	var t: float = climb.progress
	var center: Vector2 = climb.position()
	var direction: Vector2 = climb.direction
	var over_fence: bool = climb.window == null
	var crossing := sin(PI * smoothstep(0.20, 0.91, t))
	var brace := sin(PI * smoothstep(0.0, 0.31, t))
	var landing := sin(PI * smoothstep(0.75, 1.0, t))
	var angle := direction.angle() + sin(t * TAU * 2.0) * crossing * (0.13 if zombie else 0.06)
	var size := Vector2(34, 31) if zombie else Vector2(31, 32)
	size += Vector2(15, -9) * crossing if zombie and not over_fence else Vector2(7, -5) * crossing
	size += Vector2(-4, 2) * maxf(brace, landing)
	var peak_height := 3.0 if zombie else 14.0
	if over_fence:
		peak_height = 11.0 if zombie else 20.0
	var lift := peak_height * crossing
	canvas.draw_set_transform(center, angle)
	var shadow_size := size * (1.0 - lift * 0.018)
	_drop_shadow(Rect2(-shadow_size * 0.5, shadow_size), lerpf(0.52, 0.30, minf(lift / 14.0, 1.0)))
	canvas.draw_set_transform(center + Vector2(0.0, -lift), angle)
	var pose := Rect2(-size * 0.5, size)
	if zombie:
		var low := smoothstep(0.20, 0.93, crossing) * (0.35 if over_fence else 1.0)
		clothing.draw(canvas, ZOMBIE_BODY, pose, Color(tint, low * 0.94), outfit)
		clothing.draw(canvas, ZOMBIE, pose, Color(tint, 1.0 - low * 0.94), outfit)
	else:
		clothing.draw(canvas, SURVIVOR, pose, tint, outfit)
	canvas.draw_set_transform(Vector2.ZERO)


func _resting_player(position: Vector2, place, outfit: Clothing.Look) -> void:
	if place.is_bed:
		_actor(position, Vector2.UP, 0.0, SURVIVOR_RESTING, Vector2(57, 23), Color.WHITE, true, outfit)
	else:
		var facing: Vector2 = place.facing()
		_actor(position, facing, 0.0, SURVIVOR, Vector2(28, 26), Color.WHITE, false, outfit)


func _weapon(product: int, position: Vector2, worn: bool, scale_factor := 1.0) -> void:
	if product == Inventory.Product.HAMMER:
		var steel := Color("#837667") if worn else Color("#89969e")
		var head := position + Vector2(10, 0) * scale_factor
		var grip := position - Vector2(14, 0) * scale_factor
		_line(grip, head, Color("#472d20"), 5.0 * scale_factor)
		_line(grip, head, Color("#bc8044"), 3.5 * scale_factor)
		_line(grip, grip + Vector2(8, 0) * scale_factor, Color("#543d2d"), 4.5 * scale_factor)
		var profile := PackedVector2Array()
		for point in [Vector2(-4, -9), Vector2(4, -9), Vector2(4, -6), Vector2(2, -5), Vector2(4, -3), Vector2(4, 5), Vector2(2, 8), Vector2(-4, 11), Vector2(-1, 5), Vector2(-4, 3), Vector2(-4, -3), Vector2(-2, -5), Vector2(-4, -6)]:
			profile.append(head + point * scale_factor)
		canvas.draw_colored_polygon(profile, steel)
		_line(profile[0], profile[1], Color("#e3e5dc"), 1.6 * scale_factor)
		_line(profile[4], profile[5], Color("#c5cdd0"), 1.2 * scale_factor)
		_line(profile[9], profile[10], Color("#39434a"), 1.3 * scale_factor)
		return
	if product == Inventory.Product.AXE:
		_line(position + Vector2(-15, 4) * scale_factor, position + Vector2(10, -1) * scale_factor, Color("#6d4730"), 5.0 * scale_factor)
		_line(position + Vector2(-15, 3) * scale_factor, position + Vector2(10, -2) * scale_factor, Color("#ae8256"), 1.5 * scale_factor)
		var steel := Color("#7d786c") if worn else Color("#78878c")
		var blade := PackedVector2Array()
		for point in [Vector2(5, -4), Vector2(6, -10), Vector2(18, -12), Vector2(17, -4), Vector2(13, 2), Vector2(5, 2)]:
			blade.append(position + point * scale_factor)
		canvas.draw_colored_polygon(blade, steel)
		canvas.draw_polyline(PackedVector2Array([blade[1], blade[2], blade[3]]), Color("#c6cfcb"), 1.6 * scale_factor, true)
		return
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


func _portion_controls(pack: Inventory, mix: int, index: int, mouse: Vector2) -> void:
	var product: int = Inventory.Product.EGGS if index == -1 else Inventory.FILLINGS[index]
	var count := Inventory.portion_count(mix, product)
	for delta: int in [-1, 1]:
		var rect := Cooking.portion_rect(index, delta)
		var enabled := Cooking.can_adjust(pack, mix, product, delta)
		_box(rect, Color("#446858") if enabled and rect.has_point(mouse) else INK)
		_outline(rect, GREEN if enabled else FRAME)
		_centered(rect.get_center() + Vector2(0, 6), "−" if delta < 0 else "+", 19, PAPER if enabled else MUTED)
	_centered(Cooking.portion_rect(index, 1).get_center() + Vector2(-38, 6), str(count), 17, PAPER)


func _preparation_menu(game, mouse: Vector2) -> void:
	var pack: Inventory = game.inventory
	var mix: int = game.cook_addition
	_box(game.VIEW_AREA, Color(INK, 0.48))
	_box(Cooking.PANEL, PANEL)
	_outline(Cooking.PANEL, FRAME)
	_box(Rect2(288, 166, 624, 3), GREEN)
	_text(Vector2(307, 205), "Сделать яичницу", 27, PAPER)
	_button(Cooking.CLOSE, "×", Cooking.CLOSE.has_point(mouse), false)
	_box(Rect2(307, 222, 585, 48), INK)
	_item_icon(Inventory.Stack.new(Inventory.Product.EGGS, 1), Vector2(334, 246))
	_text(Vector2(365, 252), "Яйца", 17, PAPER)
	var eggs := pack.available_portions(Inventory.Product.EGGS)
	_right(Vector2(753, 252), "В рюкзаке · %d шт." % eggs, 15, GREEN if eggs > 0 else YELLOW)
	_portion_controls(pack, mix, -1, mouse)
	_button(Cooking.EXPAND, "Скрыть ингредиенты" if game.prep_expanded else "Добавить ингредиенты", Cooking.EXPAND.has_point(mouse), false)
	if game.prep_expanded:
		var hint := "Для нарезки нужен нож. Наведите на продукт, чтобы увидеть запас."
		for i in range(Inventory.FILLINGS.size()):
			var product: int = Inventory.FILLINGS[i]
			var rect := Cooking.filling_rect(i)
			var available := pack.available_portions(product)
			var count := Inventory.portion_count(mix, product)
			_box(rect, Color("#35554b") if count > 0 else INK)
			_outline(rect, GREEN if count > 0 else FRAME)
			_item_icon(Inventory.Stack.new(product, 1), rect.position + Vector2(23, 26))
			_text(rect.position + Vector2(45, 21), Inventory.item(product).name, 15, PAPER if available else MUTED)
			var grams: int = Inventory.PORTION_GRAMS[product]
			_text(rect.position + Vector2(45, 41), "%d г × %d = %d г" % [grams, count, grams * count], 13, MUTED)
			_portion_controls(pack, mix, i, mouse)
			if rect.has_point(mouse):
				hint = "%s · в рюкзаке %d г   /   Доступно порций для блюда · %d" % [Inventory.item(product).name, pack.available_grams(product), mini(available, Inventory.MAX_PORTIONS)]
		_text(Vector2(307, 545), hint, 15, MUTED)
	else:
		_centered(Vector2(600, 393), "Количество порций меняется кнопками − и +.", 17, PAPER)
		_centered(Vector2(600, 423), "Для нарезки понадобится кухонный нож.", 15, MUTED)
		_text(Vector2(307, 545), _fit_name(Inventory.filling_label(mix), 15, 585), 15, PAPER)
	var dish := Inventory.Stack.new(Inventory.Product.FRIED_EGG, 1, mix)
	var fullness := String.num(Inventory.food_effects(dish).x, 1).replace(".", ",")
	_text(Vector2(307, 582), "Голод −%s%%   ·   Вес блюда %d г" % [fullness, Inventory.unit_weight(dish)], 16, GREEN)
	_right(Vector2(892, 582), "Жарка на плите · E", 15, MUTED)
	var missing := Cooking.prep_missing(pack, mix)
	_button(Cooking.CONFIRM, "Создать заготовку" if missing.is_empty() else "Нужно · " + missing, missing.is_empty() and Cooking.CONFIRM.has_point(mouse), missing.is_empty())


func _cooking_menu(game, mouse: Vector2) -> void:
	var panel := Cooking.PANEL
	_box(game.VIEW_AREA, Color(INK, 0.48))
	_box(panel, PANEL)
	_outline(panel, FRAME)
	_box(Rect2(panel.position, Vector2(panel.size.x, 3)), GREEN)
	_text(Vector2(307, 205), "Готовка на плите", 27, PAPER)
	_button(Cooking.CLOSE, "×", Cooking.CLOSE.has_point(mouse), false)
	_text(Vector2(309, 234), "Для варки наполните кастрюлю у кухонной раковины на R.", 15, MUTED)
	var selected: int = game.cook_recipe
	var addition: int = game.cook_addition
	var options := Cooking.prepared_options(game.inventory)
	for i in range(Cooking.RECIPES.size()):
		var row := Cooking.recipe_rect(i)
		var extra := addition if i == selected else 0
		if i == Cooking.EGG_RECIPE and i != selected:
			extra = options[0] if not options.is_empty() else 0
		var missing := Cooking.missing(game.inventory, i, extra)
		_box(row, Color("#35554b") if i == selected else Color("#263931") if row.has_point(mouse) else INK)
		_text(row.position + Vector2(10, 24), Cooking.label(i, 0 if i == Cooking.EGG_RECIPE else extra), 16, PAPER)
		var duration := ("%.1f с" % (game.cooking_seconds(i, extra) / game.action_rate())).replace(".", ",").replace(",0 с", " с")
		var info := duration if missing.is_empty() else "Нужно · %s" % missing
		_right(row.position + Vector2(row.size.x - 12, 24), info, 15, MUTED if missing.is_empty() else YELLOW)
	var frying: bool = Cooking.RECIPES[selected][1] == Inventory.Product.PAN
	if selected == Cooking.EGG_RECIPE:
		if options.is_empty():
			_text(Vector2(309, 545), "Рюкзак → ПКМ по сковородке → Сделать яичницу", 16, YELLOW)
		else:
			var caption := "Заготовка · " + Inventory.filling_label(addition)
			if options.size() > 1:
				caption = "%d/%d  ↻  " % [options.find(addition) + 1, options.size()] + caption
			_button(Cooking.ADDITION, _fit_name(caption, 16, 565), options.size() > 1 and Cooking.ADDITION.has_point(mouse), false)
	elif frying:
		var choice: String = Inventory.item(addition).name if addition != 0 else "без добавки"
		_button(Cooking.ADDITION, "Добавка · %s  ↻" % choice, Cooking.ADDITION.has_point(mouse), false)
	var missing := Cooking.missing(game.inventory, selected, addition)
	var ready := missing.is_empty()
	_button(Cooking.START, ("Пожарить яичницу" if selected == Cooking.EGG_RECIPE else "Начать готовку") if ready else "Нужно · %s" % missing, ready and Cooking.START.has_point(mouse), ready)
	var count: int = game.inventory.fabric_to_boil()
	var water: bool = game.inventory.pack_item_index(Inventory.Product.POT_WATER) >= 0
	var boil_label := "Прокипятить ткань · %d шт. · %s с" % [count, ("%.1f" % (game.SEWING_RULES.boil_seconds / game.action_rate())).trim_suffix(".0").replace(".", ",")]
	if count == 0:
		boil_label = "Кипячение · нужны тряпки или джинсовая ткань"
	elif not water:
		boil_label = "Кипячение · нужна кастрюля с водой"
	_button(Cooking.BOIL_FABRIC, boil_label, count > 0 and water and Cooking.BOIL_FABRIC.has_point(mouse), false)


func _action_progress(label: String, seconds_left: float, duration: float, y := 656, browsing := false) -> void:
	var rect := Rect2(426, y, 348, 64)
	_box(rect, PANEL)
	_outline(rect, FRAME)
	_text(rect.position + Vector2(14, 24), label, 16, PAPER)
	_right(Vector2(rect.end.x - 14, rect.position.y + 24), "Esc — закрыть окно" if browsing else "Esc — отменить", 14, MUTED)
	var fill := clampf(1.0 - seconds_left / duration, 0.0, 1.0)
	_meter(Rect2(rect.position + Vector2(14, 37), Vector2(rect.size.x - 28, 12)), fill, GREEN)


func _joinery_preview(game, mouse: Vector2) -> void:
	var product: int = game.build_product
	var cursor: Vector2 = game._to_world(mouse)
	for opening in game.layout_openings:
		if not game._matching_gap(opening):
			continue
		var rect: Rect2 = opening.rect
		var hover := rect.grow(8).has_point(cursor)
		rect.position += game.VIEW_AREA.position - game.camera_origin
		if not game.VIEW_AREA.intersects(rect):
			continue
		var tone := PAPER
		if hover:
			tone = GREEN if game._joinery_problem(opening).is_empty() else RED
		_box(rect, Color(tone, 0.34))
		_outline(rect, tone, 2)
	var parts := PackedStringArray()
	for material in Inventory.RECIPES[product]:
		parts.append("%s ×%d" % [Inventory.item(material).name, Inventory.RECIPES[product][material]])
	_box(Rect2(279, 621, 642, 39), PANEL)
	_centered(Vector2(600, 646), " · ".join(parts), 15, PAPER)
	var hint: String = game._recipe_problem(product)
	if hint.is_empty():
		if not game._holding_hammer() and game.inventory.pack_item_index(Inventory.Product.HAMMER) < 0:
			hint = "Нужен молоток"
		else:
			hint = "Enter изготовить · %d с" % ceili(game._joinery_duration(product) / game.action_rate())
	if game._materials({product: 1}).is_empty():
		hint += " · ЛКМ установить в проём"
	_world_tip(game.notice if game.notice_left > 0.0 else hint + " · Esc отмена")


func _world_tip(message: String, driving := false) -> void:
	var center := Vector2(600, 611 if driving else 685)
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


func _healing_time(hours: float) -> String:
	var minutes := maxi(1, ceili(hours * 60.0 - 0.000001))
	if minutes < 60:
		return "%d мин" % minutes
	var suffix := " %d мин" % (minutes % 60) if minutes % 60 else ""
	return "%d ч" % floori(minutes / 60.0) + suffix


func _injury_body(game, wounds: Injuries, mouse: Vector2) -> void:
	var colors := [Color("#99b4ad"), GREEN, YELLOW, RED]
	var states := [0, 0, 0, 0, 0]
	for injury in wounds.active:
		var state := 3 if injury.dressing == Injuries.NONE else 2 if injury.dressing == Inventory.Fabric.DIRTY or injury.infected else 1
		states[injury.zone] = maxi(states[injury.zone], state)
	var hover := Injuries.zone_at(mouse)
	var origin := Injuries.BODY_ORIGIN
	var selected: int = wounds.selected.zone if game.inventory.page == Inventory.Page.CHARACTER and wounds.selected != null else -1
	var focus: int = hover if hover >= 0 else selected
	for x in range(-3, 4):
		_box(Rect2(origin.x + x * 20, 190, 1, 281), Color("#1a2627"))
	for y in range(190, 471, 20):
		_box(Rect2(154, y, 143, 1), Color("#1a2627"))
		for x in [154, 292]:
			_box(Rect2(x, y, 5, 1), FRAME)
	var tile := Vector2(72, 280)
	var source := Vector2(ANATOMY.get_width() / states.size(), ANATOMY.get_height())
	for side in [-1, 1]:
		canvas.draw_set_transform(origin, 0, Vector2(side, 1))
		for zone in range(states.size()):
			var tone: Color = colors[states[zone]]
			if zone == focus:
				tone = tone.lightened(0.26)
			elif focus >= 0 and states[zone] == 0:
				tone = tone.darkened(0.22)
			canvas.draw_texture_rect_region(ANATOMY, Rect2(Vector2.ZERO, tile), Rect2(Vector2(zone * source.x, 0), source), tone)
	canvas.draw_set_transform(Vector2.ZERO)
	for zone in range(states.size()):
		if states[zone] == 0:
			continue
		var pin: Vector2 = origin + Injuries.ZONE_PINS[zone]
		var color: Color = colors[states[zone]]
		if selected == zone:
			canvas.draw_circle(pin, 10, PAPER, false, 1.4, true)
		canvas.draw_circle(pin, 7, INK, true, -1, true)
		_box(Rect2(pin - Vector2(4, 1), Vector2(8, 2)), color)
		_box(Rect2(pin - Vector2(1, 4), Vector2(2, 8)), color)
	if focus >= 0:
		_centered(Vector2(225, 489), game.ZOMBIE_HIT_ZONES[focus][1], 14, PAPER)
	else:
		_line(Vector2(199, 484), Vector2(251, 484), FRAME)


func _injury_summary(game, counts: Array, bottles: int) -> void:
	var sick: bool = game.virus_death_at >= 0.0
	var accent := ORANGE if sick else GREEN
	var center := Vector2(748, 330)
	for side in [-1, 1]:
		canvas.draw_set_transform(center, 0, Vector2(side, 1))
		_line(Vector2(52, 0), Vector2(226, 0), FRAME)
		canvas.draw_circle(Vector2(226, 0), 3, FRAME, true, -1, true)
	canvas.draw_set_transform(Vector2.ZERO)
	canvas.draw_circle(center, 40, accent.darkened(0.79), true, -1, true)
	canvas.draw_circle(center, 40, accent.darkened(0.4), false, 1.5, true)
	_box(Rect2(center - Vector2(18, 6), Vector2(36, 12)), accent)
	_box(Rect2(center - Vector2(6, 18), Vector2(12, 36)), accent)
	_centered(Vector2(748, 406), "Травм нет", 24, PAPER)
	_centered(Vector2(748, 435), "Перевязки не останавливают вирус." if sick else "При ранении выберите часть тела на схеме.", 16, accent if sick else MUTED)
	_text(Vector2(390, 510), "В рюкзаке · тряпки и медицинский спирт", 16, PAPER)
	_line(Vector2(390, 522), Vector2(1106, 522), FRAME)
	var names := ["Чистые", "Грязные", "Обеззараженные", "Спирт"]
	for i in range(4):
		var pos := Vector2(390 + i * 180, 534)
		var amount: int = counts[i] if i < 3 else bottles
		var item := Inventory.Stack.new(Inventory.Product.RAGS, 1, i) if i < 3 else Inventory.Stack.new(Inventory.Product.MEDICAL_ALCOHOL, 1)
		_box(Rect2(pos, Vector2(172, 56)), INK)
		_item_icon(item, pos + Vector2(21, 27))
		_text(pos + Vector2(40, 22), names[i], 14, MUTED)
		_text(pos + Vector2(40, 44), "× %d" % amount, 16, GREEN if amount else MUTED)


func _injury_panel(game, mouse: Vector2) -> void:
	var wounds: Injuries = game.injuries
	_text(Vector2(390, 220), "Повреждения · %d" % wounds.active.size(), 17, PAPER)
	for i in range(3):
		var point := Vector2(610 + i * 171, 215)
		canvas.draw_circle(point, 5, [RED, YELLOW, GREEN][i])
		_text(point + Vector2(12, 5), ["Без повязки", "Смена / инфекция", "Перевязано"][i], 14, MUTED)
	if game.virus_death_at >= 0.0:
		var hours := maxi(1, ceili((game.virus_death_at - game.world_time) / game.HOUR_DURATION))
		_text(Vector2(390, 625), "Смертельный вирус", 16, RED)
		_text(Vector2(390, 647), "До смерти ~%d д. %d ч." % [floori(hours / 24.0), hours % 24], 15, PAPER)
		var symptoms := "Усталость ×%.2f   Жажда ×%.2f   Выносливость −%d%%" % [
			game.virus_fatigue_multiplier(), game.virus_thirst_multiplier(),
			roundi(100.0 * (1.0 - game.stamina_limit() / game.MAX_STAMINA))]
		_text(Vector2(720, 647), symptoms.replace(".", ","), 14, ORANGE)
	var counts := [0, 0, 0]
	var bottles := 0
	for stack in game.inventory.pack:
		if stack.product == Inventory.Product.RAGS:
			counts[stack.variant] += stack.quantity
		elif stack.product == Inventory.Product.MEDICAL_ALCOHOL:
			bottles += stack.quantity
	if wounds.active.is_empty():
		_injury_summary(game, counts, bottles)
		return
	_box(Injuries.LIST, INK)
	for i in range(wounds.scroll, mini(wounds.scroll + Injuries.ROWS, wounds.active.size())):
		var injury := wounds.active[i]
		var row := Rect2(Injuries.LIST.position + Vector2(0, (i - wounds.scroll) * Injuries.ROW_HEIGHT), Vector2(Injuries.LIST.size.x, Injuries.ROW_HEIGHT - 2))
		_box(row, Color("#2b403b") if injury == wounds.selected else FAINT if row.has_point(mouse) else PANEL)
		var state := "Заживает · %d%%" % floori(injury.progress * 100)
		var tone := GREEN
		if injury.dressing == Injuries.NONE:
			state = "Без повязки · кровь"
			tone = RED
		elif injury.infected:
			state = "Инфекция"
			tone = RED
		elif injury.dressing == Inventory.Fabric.DIRTY:
			state = "Грязная повязка"
			tone = YELLOW
		_box(Rect2(row.position, Vector2(4, row.size.y)), tone if injury == wounds.selected else tone.darkened(0.5))
		_text(row.position + Vector2(12, 23), "%s · %s" % [game.ZOMBIE_HIT_ZONES[injury.zone][1], Injuries.NAMES[injury.kind]], 17, PAPER)
		if injury.treated:
			_right(row.position + Vector2(288, 23), "Обработано", 13, GREEN)
		_text(row.position + Vector2(12, 47), state, 15, tone)
		_right(row.end - Vector2(14, 15), "−%d ОЗ" % injury.outstanding(), 14, MUTED)
	if wounds.active.size() > Injuries.ROWS:
		_right(Vector2(694, 597), "Колесо мыши · прокрутка", 14, MUTED)
		var travel := Injuries.LIST.size.y - 34
		var offset := travel * wounds.scroll / (wounds.active.size() - Injuries.ROWS)
		_box(Rect2(690, Injuries.LIST.position.y + offset, 4, 34), GREEN)
	var current := wounds.selected
	const F = Inventory.Fabric
	var title := "%s · %s" % [game.ZOMBIE_HIT_ZONES[current.zone][1], Injuries.NAMES[current.kind]]
	_text(Vector2(720, 266), title, 20, PAPER)
	_right(Vector2(1106, 266), "%d%%" % floori(current.progress * 100), 16, GREEN)
	_meter(Rect2(720, 278, 386, 5), current.progress, GREEN)
	if current.dressing == Injuries.NONE:
		_text(Vector2(720, 307), "Без повязки · кровотечение −%s ОЗ/ч" % str(wounds.blood_loss_per_hour(current)).trim_suffix(".0"), 16, RED)
		_text(Vector2(720, 332), "Наложите повязку, чтобы остановить кровь", 15, MUTED)
	elif current.dressing == F.DIRTY:
		_text(Vector2(720, 307), "Грязная повязка · заживление остановлено", 16, YELLOW)
		_text(Vector2(720, 332), "Смените повязку, чтобы продолжить лечение", 15, MUTED)
	else:
		var changes := wounds.changes_needed(current)
		var kind := "Чистая" if current.dressing == F.CLEAN else "Дезинфицированная"
		var change := "смена через " + _healing_time(wounds.until_change(current)) if changes else "хватит до заживления"
		_text(Vector2(720, 307), kind + " · " + change, 16, GREEN)
		_text(Vector2(720, 332), "До заживления ~%s · смен осталось %d" % [_healing_time(wounds.remaining(current, current.dressing)), changes], 15, PAPER)
	var infection := "Инфекция · −%s ОЗ/ч" % str(wounds.rules.infection_damage).trim_suffix(".0")
	_text(Vector2(720, 391), infection if current.infected else "Тряпки в рюкзаке", 15, RED if current.infected else MUTED)
	var bonus := "+%s%%" % str(Inventory.item(Inventory.Product.MEDICAL_ALCOHOL).healing_bonus).trim_suffix(".0")
	var alcohol := Injuries.ALCOHOL_BUTTON
	if current.treated:
		_centered(alcohol.get_center() + Vector2(0, 5), "Спирт применён · заживление " + bonus, 15, GREEN)
	elif bottles > 0:
		_button(alcohol, "Обработать спиртом (×%d) · %s" % [bottles, bonus], alcohol.has_point(mouse), true)
	else:
		_centered(alcohol.get_center() + Vector2(0, 5), "В рюкзаке нет медицинского спирта", 14, MUTED)
	for i in range(Injuries.DRESSINGS.size()):
		var fabric: int = Injuries.DRESSINGS[i]
		var rect := Injuries.button(i)
		var enabled: bool = current.can_apply(fabric) and counts[fabric] > 0
		_box(rect, Color("#344b44") if enabled and rect.has_point(mouse) else FAINT if enabled else INK)
		_outline(rect, GREEN if enabled and rect.has_point(mouse) else FRAME)
		_item_icon(Inventory.Stack.new(Inventory.Product.RAGS, 1, fabric), rect.position + Vector2(23, 30))
		var name: String = ["Чистая", "Грязная", "Дезинфицированная"][fabric]
		_text(rect.position + Vector2(44, 25), "%s ×%d" % [name, counts[fabric]], 16, PAPER if enabled else MUTED)
		var info := "Срок %s · заживление за %s" % [_healing_time(wounds.lifetime(fabric)), _healing_time(wounds.remaining(current, fabric))]
		if fabric == F.DIRTY:
			info = "Не лечит · риск инфекции %s%%" % str(wounds.rules.infection_chance).trim_suffix(".0")
		elif fabric == F.DISINFECTED and current.infected:
			info = "Снимает инфекцию · " + _healing_time(wounds.remaining(current, fabric))
		if fabric == current.dressing:
			info = "Повязка наложена"
		_text(rect.position + Vector2(44, 48), info, 14, YELLOW if enabled and fabric == F.DIRTY else MUTED)
	if current.dressing == F.DIRTY:
		_button(Injuries.REMOVE_BUTTON, "Снять грязную повязку", Injuries.REMOVE_BUTTON.has_point(mouse), false)
	else:
		_text(Vector2(720, 627), "Срок заживления указан при своевременной смене", 14, MUTED)


func _character(game, mouse: Vector2) -> void:
	var bag: Inventory = game.inventory
	var frame := Inventory.CHARACTER_FRAME
	_box(frame, PANEL)
	_outline(frame, FRAME)
	_box(Rect2(frame.position, Vector2(frame.size.x, 3)), GREEN)
	_box(Rect2(79, 181, 292, 317), INK)
	_line(Vector2(378, 139), Vector2(378, 645), FRAME)
	_text(Vector2(92, 168), "Персонаж", 26, PAPER)
	var temperature: float = game.body_temperature()
	_right(Vector2(365, 167), ("Тело %.1f °C" % temperature).replace(".", ","), 16, RED if temperature >= 38.0 else ORANGE if temperature >= 37.0 else MUTED)
	_button(Inventory.CHARACTER_CLOSE, "×", Inventory.CHARACTER_CLOSE.has_point(mouse), false)
	for i in range(Inventory.CHARACTER_TABS.size()):
		var tab := Inventory.tab_rect(i)
		var label: String = Inventory.TAB_NAMES[i]
		if i == 0 and not game.injuries.active.is_empty():
			label += " · %d" % game.injuries.active.size()
		var active: bool = bag.page == Inventory.CHARACTER_TABS[i]
		_box(tab, Color("#273b36") if active else FAINT if tab.has_point(mouse) else INK)
		_box(Rect2(tab.position.x, tab.end.y - 2, tab.size.x, 2), GREEN if active else FRAME)
		_centered(tab.get_center() + Vector2(0, 5), label, 16, GREEN if active else PAPER)
	_injury_body(game, game.injuries, mouse)
	var health: float = float(game.player_health) / game.MAX_HEALTH
	var stamina: float = game.stamina / game.MAX_STAMINA
	_character_stat("Здоровье", "%d / %d" % [game.player_health, game.MAX_HEALTH], health, 515, GREEN if health > 0.32 else RED)
	_character_stat("Голод", "%d%%" % floori(game.hunger), game.hunger * 0.01, 540, YELLOW if game.hunger < 90.0 else RED)
	_character_stat("Жажда", "%d%%" % floori(game.thirst), game.thirst * 0.01, 565, Color("#81bec9") if game.thirst < 90.0 else RED)
	_character_stat("Выносливость", "%d / %d" % [floori(game.stamina), floori(game.stamina_limit())], stamina, 590, Color("#b6cc86"))
	_character_stat("Усталость", "%d%%" % floori(game.fatigue), game.fatigue * 0.01, 615, ORANGE if game.fatigue_level() == 2 else YELLOW)
	var mood := "Грусть"
	if game.high_sadness():
		mood += " · " + _healing_time((game.SADNESS_RULES.days - game.sadness_days) * 24.0) + " до срыва"
	_character_stat(mood, ("%.1f%%" % game.sadness).replace(".", ","), game.sadness * 0.01, 640, ORANGE if game.high_sadness() else Color("#bca9da"))
	match bag.page:
		Inventory.Page.CHARACTER: _injury_panel(game, mouse)
		Inventory.Page.SKILLS: _skills(game)
		Inventory.Page.EQUIPMENT: _inventory(game, mouse)
	_equipment_slots(game, mouse)
	if Rect2(82, 628, 280, 26).has_point(mouse):
		var hint := _sadness_hint(game)
		_box(Rect2(84, 589, _text_width(hint, 15) + 24, 32), INK)
		_text(Vector2(96, 611), hint, 15, PAPER)


func _skills(game) -> void:
	var running = game.running_skill
	_character_skill("Бег", running, 226, 390)
	var movement_speed := ("%.2f" % running.speed_multiplier()).replace(".", ",")
	_right(Vector2(688, 226), "Скорость ×%s" % movement_speed, 15, MUTED)
	var strength = game.strength_skill
	_character_skill("Сила", strength, 316, 390)
	var reduction := roundi((1.0 - strength.overload_penalty_multiplier()) * 100.0)
	_right(Vector2(688, 316), "Штраф перегруза −%d%%" % reduction, 15, MUTED)
	var cooking = game.cooking_skill
	_character_skill("Кулинария", cooking, 406, 390)
	var cooking_speed := ("%.2f" % cooking.speed_multiplier()).replace(".", ",")
	_right(Vector2(688, 406), "Скорость готовки ×%s" % cooking_speed, 15, MUTED)
	var medicine = game.medicine_skill
	_character_skill("Медицина", medicine, 496, 390)
	var healing := ("%.2f" % medicine.healing_multiplier()).replace(".", ",")
	_right(Vector2(688, 496), "Заживление ×%s" % healing, 15, MUTED)
	if medicine.next_goal() > 0:
		var reward := ("%.3f" % (medicine.experience_per_dressing() * medicine.book_multiplier())).trim_suffix("0").replace(".", ",")
		_text(Vector2(390, 572), "+%s опыта за перевязку" % reward, 15, MUTED)
	_line(Vector2(743, 230), Vector2(743, 618), FRAME)
	var blunt = game.blunt_skill
	_character_skill("Обращение с дробящим оружием", blunt, 226)
	var edged = game.edged_skill
	_character_skill("Обращение с рубящим оружием", edged, 316)
	var sewing = game.sewing_skill
	_character_skill("Шитьё", sewing, 406)
	_text(Vector2(786, 482), "Средний ремонт +%d п. п." % sewing.mean_repair(), 15, MUTED)
	if sewing.next_goal() > 0:
		var award := ("%.2f" % (sewing.experience_per_repair() * sewing.book_multiplier())).replace(".", ",")
		_right(Vector2(1084, 503), "+%s опыта" % award, 15, MUTED)
	var woodworking = game.woodworking_skill
	_character_skill("Работа с деревом", woodworking, 527)
	var speed := ("%.2f" % woodworking.speed_multiplier()).replace(".", ",")
	_text(Vector2(786, 603), "Рубка и распил ×%s" % speed, 15, MUTED)
	if woodworking.next_goal() > 0:
		var award := ("%.2f" % (woodworking.experience_per_decimeter() * woodworking.book_multiplier())).replace(".", ",")
		_right(Vector2(1084, 630), "+%s за 10 см  ·  +%s за секцию забора" % [award, str(snappedf(4 * woodworking.book_multiplier(), 0.01))], 15, MUTED)


func _character_skill(label: String, skill: Inventory.Skill, y: float, left := 786.0) -> void:
	var goal := skill.next_goal()
	var points := skill.experience()
	var level_text := "Уровень %d / %d" % [skill.level, SkillLevels.MAX_LEVEL]
	_text(Vector2(left, y), label, 17, PAPER)
	_text(Vector2(left, y + 30), level_text, 15, MUTED)
	if goal > 0 and skill.book_multiplier() > 1.0:
		var bonus := ("×%.2f" % skill.book_multiplier()).replace(".", ",")
		_text(Vector2(left + _text_width(level_text, 15) + 10, y + 30), bonus, 15, GREEN)
	var progress := ("%.2f / %d" % [points, goal]).replace(".", ",") if goal > 0 else "Максимум"
	_right(Vector2(left + 298, y + 30), progress, 15, PAPER)
	_meter(Rect2(left, y + 44, 298, 7), points / goal if goal > 0 else 1.0, GREEN)


func _character_stat(label: String, value: String, fraction: float, y: float, tone: Color) -> void:
	_text(Vector2(92, y), label, 15, PAPER)
	_right(Vector2(358, y), value, 15, PAPER)
	_meter(Rect2(92, y + 4, 266, 4), clampf(fraction, 0.0, 1.0), tone)


func _food_pickup(bag: Inventory, mouse: Vector2) -> void:
	var choice := bag.food_pickup
	var stack := choice.stack
	var grams := Inventory.unit_weight(stack) * choice.count
	var after := bag.weight() + grams
	_box(Rect2(0, 0, 1200, 800), Color(INK, 0.61))
	_box(choice.PANEL, PANEL)
	_outline(choice.PANEL, FRAME)
	_item_icon(stack, Vector2(435, 319))
	_text(Vector2(464, 326), _fit_name(Inventory.display_name(stack), 19, 234), 19, PAPER)
	_right(Vector2(782, 325), "×%d" % stack.quantity, 16, MUTED)
	_text(Vector2(418, 363), "Количество", 15, MUTED)
	_right(Vector2(782, 363), "%d из %d" % [choice.count, choice.limit], 18, GREEN)
	_button(choice.LESS, "−", choice.LESS.has_point(mouse), false)
	_button(choice.MORE, "+", choice.MORE.has_point(mouse), false)
	var rail := Rect2(choice.SLIDER.position + Vector2(0, 13), Vector2(choice.SLIDER.size.x, 6))
	var fraction := float(choice.count - 1) / (choice.limit - 1) if choice.limit > 1 else 1.0
	_meter(rail, fraction, GREEN)
	var knob := rail.position + Vector2(rail.size.x * fraction, 3)
	canvas.draw_circle(knob, 10, INK, true, -1, true)
	canvas.draw_circle(knob, 8, PAPER if choice.sliding or choice.SLIDER.has_point(mouse) else GREEN, true, -1, true)
	_text(Vector2(418, 437), "В рюкзаке будет", 15, MUTED)
	var level := Inventory.overload_level(after)
	_right(Vector2(782, 437), _pack_weight(after), 15, NEED_COLORS[level] if level > 0 else PAPER)
	_button(choice.CANCEL, "Отмена", choice.CANCEL.has_point(mouse), false)
	var weight := "%d г" % grams if grams < 1000 else "%s кг" % _kilograms(grams)
	_button(choice.ACCEPT, "Взять · " + weight, choice.ACCEPT.has_point(mouse), true)


func _inventory(game, mouse: Vector2) -> void:
	var bag = game.inventory
	var equipment_open: bool = bag.page == Inventory.Page.EQUIPMENT
	if not equipment_open:
		_player_panel("Инвентарь", mouse)
	var pack_rect: Rect2 = bag.list_rect(Inventory.Side.PACK)
	if equipment_open:
		_text(Vector2(390, 204), "Перетащите вещь в слот. Чтобы сменить оружие, перетащите новое в руки.", 15, MUTED)
		if bag.has_watch(true):
			_button(Inventory.ALARM_BUTTON, game.alarm_button_label(), Inventory.ALARM_BUTTON.has_point(mouse), false)
		if Inventory.is_weapon(game.held_product):
			var integrity: int = roundi(game.integrity * 10000.0 / game.MAX_INTEGRITY)
			var wear: int = roundi(game.weapon_skill().wear_per_hit(game.WEAPON_RULES) * 10000.0 / game.MAX_INTEGRITY)
			_text(Vector2(390, 637), "%s · %s · износ %s" % [Inventory.item(game.held_product).name, _percent(integrity), _percent(wear)], 14, MUTED)
	elif not bag.storage_title.is_empty():
		_text(Vector2(268, 229), _fit_name(bag.storage_title, 16, 158 if bag.storage_capacity > 0 else Inventory.LEFT_LIST.size.x), 16, MUTED)
		if bag.storage_capacity > 0:
			_right(Vector2(567, 229), "%s / %s кг" % [_kilograms(bag.storage_weight()), _kilograms(bag.storage_capacity)], 15, PAPER)
		_item_rows(bag, Inventory.Side.STORAGE, bag.storage, bag.storage_scroll, mouse)
		_inventory_scrollbar(Inventory.LEFT_LIST, bag.storage.size(), bag.storage_scroll)
		if bag.has_freezer():
			_button(Inventory.FRIDGE_TAB, "Холодильник", Inventory.FRIDGE_TAB.has_point(mouse), not bag.freezer_selected)
			_button(Inventory.FREEZER_TAB, "Морозилка", Inventory.FREEZER_TAB.has_point(mouse), bag.freezer_selected)
	_text(Vector2(pack_rect.position.x, 229), "Рюкзак", 16, MUTED)
	var pack_grams: int = bag.weight()
	var load_level := Inventory.overload_level(pack_grams)
	var load_color: Color = NEED_COLORS[load_level] if load_level > 0 else PAPER
	_right(Vector2(pack_rect.end.x, 229), _pack_weight(pack_grams), 16, load_color)
	_item_rows(bag, Inventory.Side.PACK, bag.pack, bag.pack_scroll, mouse)
	_inventory_scrollbar(pack_rect, bag.pack.size(), bag.pack_scroll)
	var selected = bag.stack_at(mouse)
	if selected != null:
		if selected.product == Inventory.Product.VHS:
			_text(Vector2(pack_rect.position.x, 576), _fit_name(Inventory.display_name(selected), 14, pack_rect.size.x), 14, PAPER)
			_text(Vector2(pack_rect.position.x, 603), "VHS · %d мин · %s" % [Video.duration(selected.variant), _tape_benefit(bag, selected)], 14, GREEN)
		elif Inventory.is_leisure(selected.product):
			var info := Inventory.item(selected.product)
			var relief := Inventory.sadness_relief(selected)
			var details := "%s · %s ч · грусть −%d п. п." % [info.name, str(info.hours).trim_suffix(".0"), relief]
			var hint := "ПКМ в рюкзаке · читать"
			_text(Vector2(pack_rect.position.x, 576), details, 14, GREEN)
			var title := Inventory.display_name(selected)
			if _text_width(title, 16) > pack_rect.size.x - 135:
				hint = _fit_name(title, 14, pack_rect.size.x)
			if bag.read_fraction(selected) >= 1.0:
				hint = "ПКМ в рюкзаке · перечитать"
				if bag.reread_days_left(selected) > 0:
					hint = "Перечитать " + bag.reread_wait(selected).to_lower()
			_text(Vector2(pack_rect.position.x, 603), hint, 14, MUTED)
		elif Inventory.GUIDES.has(selected.product):
			var door: bool = selected.product == Inventory.Product.DOOR_GUIDE
			var recipe := "4 доски · 2 петли · 1 ручка · 4 гвоздя" if door else "1 стекло · 2 доски · 4 гвоздя"
			_text(Vector2(pack_rect.position.x, 576), recipe, 14, PAPER)
			var action := "G · рецепт изучен" if bag.read_fraction(selected) >= 1.0 else "ПКМ · читать"
			_text(Vector2(pack_rect.position.x, 603), action + " · Работа с деревом, ур. 2", 14, GREEN)
		elif selected.product == Inventory.Product.BOOK:
			var fraction: float = bag.read_fraction(selected)
			var bonus := ("%.2f" % (1.0 + 2 * fraction)).replace(".", ",")
			var hint := "Прочитано" if fraction >= 1.0 else "ПКМ в рюкзаке · ×3 за 24 ч чтения"
			var minimum := SkillLevels.minimum_reading_level(selected.variant)
			var locked: bool = fraction < 1.0 and not bag.meets_book_level(selected)
			if locked:
				hint = "Чтение доступно с %d-го уровня навыка" % minimum
			_text(Vector2(pack_rect.position.x, 576), "Опыт ×%s · уровни %d–%d" % [bonus, minimum, minimum + 1], 14, GREEN)
			_text(Vector2(pack_rect.position.x, 603), hint, 14, YELLOW if locked else MUTED)
		else:
			_item_details(selected, pack_rect.position.x, pack_rect.size.x, game.injuries)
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


func _protection_label(injuries: Injuries, stack: Inventory.Stack) -> String:
	var chances := injuries.protection(stack)
	var values := PackedStringArray()
	for i in range(Injuries.NAMES.size()):
		var percent := ("%.2f" % (chances[i] / 100.0)).trim_suffix("0").trim_suffix("0").trim_suffix(".")
		values.append(Injuries.NAMES[i] + " " + percent.replace(".", ",") + "%")
	return " · ".join(values)


func _item_details(stack, left: float, width: float, injuries: Injuries) -> void:
	var item := Inventory.item(stack.product)
	if Inventory.is_food(stack.product):
		if Inventory.needs_cooking(stack.product):
			_text(Vector2(left, 576), "Сырой продукт · требуется приготовление", 14, MUTED)
		else:
			var effects := Inventory.food_effects(stack)
			_text(Vector2(left, 576), "Голод −%s%%   ·   Жажда −%s%%" % [String.num(effects.x, 2).replace(".", ","), String.num(effects.y, 2).replace(".", ",")], 14, GREEN)
		if Inventory.is_sealed_bottle(stack):
			var tool := "открывашка" if stack.product == Inventory.Product.BEER else "штопор"
			_text(Vector2(left, 603), "Для открытия нужен инструмент · %s" % tool, 14, MUTED)
		elif not Inventory.needs_cooking(stack.product):
			_text(Vector2(left, 603), "ПКМ   Меню предмета", 14, MUTED)
	elif Inventory.is_weapon(stack.product):
		var maximum := int(item.durability)
		var condition := roundi(mini(stack.variant, maximum) * 10000.0 / maximum) if stack.variant > 0 else 10000
		_text(Vector2(left, 576), "%s · урон %d" % [item.type, item.damage], 14, PAPER)
		_right(Vector2(left + width, 576), _percent(condition), 14, MUTED)
		_text(Vector2(left, 603), "ПКМ   Меню предмета", 14, MUTED)
	elif stack.product == Inventory.Product.HANDSAW:
		_text(Vector2(left, 576), "Для распила брёвен", 14, PAPER)
		_text(Vector2(left, 603), "ПКМ   Взять в руки", 14, MUTED)
	elif Inventory.is_watch(stack.product):
		_text(Vector2(left, 603), "Перетащи в слот аксессуара", 14, MUTED)
	elif Inventory.is_footwear(stack.product):
		_text(Vector2(left, 576), "Урон по лежащему зомби +%d%%" % item.stomp_bonus, 14, GREEN)
		_text(Vector2(left, 603), "Загрязнение %d%%" % stack.dirt, 14, YELLOW if stack.dirt else GREEN)
	elif Inventory.is_clothing(stack.product):
		_text(Vector2(left, 574), _fit_name(Inventory.display_name(stack), 14, width), 14, GREEN)
		_text(Vector2(left, 599), "Прочность %d%%   ·   Загрязнение %d%%" % [stack.durability, stack.dirt], 14, YELLOW if stack.dirt else GREEN)
		var protection := "Защита · " + _protection_label(injuries, stack)
		_text(Vector2(left, 619), protection, 13 if _text_width(protection, 14) > width else 14, GREEN)
	elif Inventory.has_sewing_charge(stack.product):
		var label := "Прочность" if stack.product == Inventory.Product.NEEDLE else "Остаток ниток в мотке"
		_text(Vector2(left, 603), "%s · %s" % [label, _sewing_percent(stack.sewing_charge)], 14, PAPER)
	elif Inventory.is_fabric(stack.product):
		_text(Vector2(left, 576), Inventory.display_name(stack), 14, YELLOW if stack.variant == Inventory.Fabric.DIRTY else GREEN)
		var hint := "Для ремонта одежды через ПКМ"
		if stack.variant == Inventory.Fabric.DIRTY:
			hint = "ПКМ по сантехнике · Постирать"
		elif stack.variant == Inventory.Fabric.CLEAN:
			hint = "Для ремонта · на плите можно обеззаразить"
		if stack.product == Inventory.Product.RAGS:
			hint = "ПКМ · Перевязки" + ("   ·   Можно постирать" if stack.variant == Inventory.Fabric.DIRTY else "")
		_text(Vector2(left, 603), hint, 14, MUTED)
	elif Inventory.is_wood(stack.product):
		_text(Vector2(left, 576), "%s кг за штуку" % _kilograms(Inventory.unit_weight(stack)), 14, MUTED)


func _item_menu(bag, mouse: Vector2, handsaw_ready: bool) -> void:
	var rect: Rect2 = bag.menu_rect
	var actions: Array[int] = bag.menu_actions(handsaw_ready)
	_box(Rect2(rect.position + Vector2(2, 3), rect.size), Color(INK, 0.72))
	for i in range(actions.size()):
		var row := Rect2(rect.position + Vector2(0, i * Inventory.ITEM_MENU_ROW_HEIGHT), Vector2(rect.size.x, Inventory.ITEM_MENU_ROW_HEIGHT))
		var locked := actions[i] == Inventory.ItemAction.READ_LOCKED
		_box(row, Color("#344b44") if not locked and row.has_point(mouse) else PANEL)
		_text(row.position + Vector2(12, 23), bag.menu_action_label(actions[i]), 16, MUTED if locked else PAPER)
	_outline(rect, FRAME)


func _equipment_slots(game, mouse: Vector2) -> void:
	var bag: Inventory = game.inventory
	var carried := bag.dragged_stack()
	var tip := ""
	var detail := ""
	var protection := ""
	for i in range(Inventory.EQUIPMENT_LABELS.size()):
		var rect := bag.slot_rect(Inventory.Side.EQUIPMENT, i)
		var center := rect.get_center()
		var hover := rect.has_point(mouse)
		var stack := bag.equipment[i]
		var held := i == Inventory.WEAPON_SLOT
		var fits := carried != null and (Inventory.is_hand_item(carried.product) if held else Inventory.fits_slot(carried.product, i))
		var border := GREEN if fits else PAPER if hover else Color("#65756c") if stack != null or held else FRAME
		_box(rect, Color("#30433b") if hover or fits else Color("#202c2b"))
		_outline(rect, border)
		_centered(Vector2(center.x, rect.end.y + 15), Inventory.EQUIPMENT_LABELS[i], 12, PAPER if hover else MUTED)
		var condition := -1.0
		if held and Inventory.is_weapon(game.held_product):
			condition = float(game.integrity) / game.MAX_INTEGRITY
			canvas.draw_set_transform(center, -0.72)
			_weapon(game.held_product, Vector2.ZERO, condition < 0.2, 1.1 if game.held_product == Inventory.Product.AXE else 1.45)
			canvas.draw_set_transform(Vector2.ZERO)
		elif stack != null and stack.product == Inventory.Product.SHIRT:
			_hud_icon(center, Inventory.Page.EQUIPMENT, Clothing.shirt_tone(stack.variant).lightened(0.25), 1.65)
			condition = stack.durability * 0.01
		elif stack != null or held:
			var icon := Inventory.Stack.new(game.held_product, 1) if held else stack
			canvas.draw_set_transform(center, 0, Vector2.ONE * 1.45)
			_item_icon(icon, Vector2.ZERO)
			canvas.draw_set_transform(Vector2.ZERO)
			if Inventory.is_clothing(icon.product):
				condition = icon.durability * 0.01
		else:
			_line(center - Vector2(7, 0), center + Vector2(7, 0), FRAME, 2)
			_line(center - Vector2(0, 7), center + Vector2(0, 7), FRAME, 2)
		if condition >= 0:
			_meter(Rect2(rect.position.x + 4, rect.end.y - 6, 46, 3), condition, GREEN if condition > 0.3 else RED)
		if hover and carried == null:
			tip = Inventory.EQUIPMENT_LABELS[i] + " · "
			if held:
				tip += Inventory.item(game.held_product).name
				if condition >= 0:
					detail = "Прочность " + _percent(roundi(condition * 10000)) if condition > 0 else "Сломано"
			elif stack == null:
				tip += "Пусто"
			else:
				tip += Inventory.display_name(stack)
				if Inventory.is_clothing(stack.product):
					protection = "Защита · " + _protection_label(game.injuries, stack)
					detail = "Прочность %d%% · грязь %d%%" % [stack.durability, stack.dirt]
				elif Inventory.is_footwear(stack.product):
					detail = "Удар ногой +%d%% · грязь %d%%" % [Inventory.item(stack.product).stomp_bonus, stack.dirt]
	if not tip.is_empty():
		var pos := mouse + Vector2(18, 12)
		var width := maxf(_text_width(tip, 15), maxf(_text_width(detail, 14), _text_width(protection, 14))) + 24
		var box := Rect2(pos, Vector2(width, 80 if not protection.is_empty() else 36 if detail.is_empty() else 58))
		_box(box, INK)
		_outline(box, FRAME)
		_text(pos + Vector2(12, 23), tip, 15, PAPER)
		_text(pos + Vector2(12, 45), detail, 14, MUTED)
		_text(pos + Vector2(12, 67), protection, 14, GREEN)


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
		var amount := "%s кг" % _kilograms(Inventory.stack_weight(stack))
		if Inventory.has_sewing_charge(stack.product):
			amount = "%s · %s" % [_sewing_percent(stack.sewing_charge), amount]
		if Inventory.is_stackable(stack.product):
			amount = "×%d   %s" % [stack.quantity, amount]
		elif Inventory.is_clothing(stack.product):
			amount = "%d%% · %s" % [stack.durability, amount]
		var indent := 8.0 if side == Inventory.Side.STORAGE and bag.nearby_open else 0.0
		_item_icon(stack, row.position + Vector2(26 + indent, 19))
		var wearable := Inventory.is_clothing(stack.product) or Inventory.is_footwear(stack.product)
		var fabric := Inventory.is_fabric(stack.product)
		var name: String = Inventory.item(stack.product).name if fabric else Inventory.display_name(stack)
		var leisure := Inventory.is_leisure(stack.product)
		var book: bool = Inventory.GUIDES.has(stack.product) or stack.product in [Inventory.Product.BOOK, Inventory.Product.VHS] or leisure
		if stack.product == Inventory.Product.BOOK:
			name = SkillLevels.title(stack.subject)
		var label := _fit_name(name, 16, row.size.x - 74 - indent - _text_width(amount, 14))
		_text(row.position + Vector2(52 + indent, 17 if wearable or fabric or book else 24), label, 16, PAPER)
		if book:
			var fraction: float = bag.read_fraction(stack)
			var pos := row.position + Vector2(52 + indent, 32)
			var status: String
			if stack.product == Inventory.Product.VHS:
				status = "VHS · просмотрено %d%%" % floori(fraction * 100)
			elif Inventory.GUIDES.has(stack.product):
				status = "Рецепт изучен" if fraction >= 1.0 else "Инструкция · %d%%" % floori(fraction * 100)
			elif leisure:
				status = "%s · %d%%" % [Inventory.item(stack.product).name, floori(fraction * 100)]
			else:
				status = "Том %d · ур. %d–%d · %d%%" % [stack.variant, SkillLevels.minimum_reading_level(stack.variant), stack.variant * 2, floori(fraction * 100)]
			_text(pos, status, 12, GREEN if fraction >= 1.0 else MUTED)
			if fraction >= 1.0:
				var mark := row.position + Vector2(36 + indent, 28)
				canvas.draw_circle(mark, 8, Color("#173d32"))
				_line(mark + Vector2(-4, 0), mark + Vector2(-1, 3), GREEN, 2)
				_line(mark + Vector2(-1, 3), mark + Vector2(5, -4), GREEN, 2)
		elif wearable:
			_text(row.position + Vector2(52 + indent, 32), "Загрязнение %d%%" % stack.dirt, 12, YELLOW if stack.dirt else MUTED)
		elif fabric:
			var state: String = ["Чисто", "Грязно", "Дезинфицировано"][stack.variant]
			_text(row.position + Vector2(52 + indent, 32), state, 12, YELLOW if stack.variant == Inventory.Fabric.DIRTY else GREEN)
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


func _ground_item(stack: Inventory.Stack, point: Vector2, highlighted: bool, angle := INF) -> void:
	const P := Inventory.Product
	if not loot_textures.has(stack.product):
		canvas.draw_texture_rect(shadow, Rect2(point - Vector2(17, 10), Vector2(36, 26)), false, Color(INK, 0.68))
		_item_icon(stack, point)
		if highlighted:
			canvas.draw_circle(point, 16, GREEN, false, 1.2, true)
		return
	var width := 28.0
	match stack.product:
		P.LOG: width = 46.0
		P.BOARD: width = 40.0
		P.LONG_BRANCH: width = 56.0
		P.SMALL_BRANCH: width = 34.0
		P.SCRAP_WOOD, P.PAN: width = 32.0
		P.NAILS, P.DOOR_HANDLE, P.DOOR_HINGE: width = 19.0
		P.AXE, P.CROWBAR, P.HANDSAW: width = 36.0
	if Inventory.is_wood(stack.product):
		width *= clampf(pow(float(stack.variant) / 850.0, 0.27), 0.65, 1.55)
	var sawing := is_finite(angle)
	if not sawing:
		angle = deg_to_rad(float(posmod(hash([point, stack.product]), 360)))
	canvas.draw_set_transform(point, angle)
	var copies := mini(stack.quantity, 3) if not sawing and stack.product in [P.LOG, P.BOARD] else 1
	var spacing := Vector2(0.10, 0.33 if stack.product == P.LOG else 0.17) * width
	for i in range(copies):
		var offset := spacing * (i - (copies - 1) * 0.5)
		_loot_sprite(stack, offset, width, highlighted)
	canvas.draw_set_transform(Vector2.ZERO)


func _fit_loot(stack: Inventory.Stack, center: Vector2, bounds: Vector2) -> void:
	var region: Rect2i = LOOT_REGIONS[stack.product]
	var width := minf(bounds.x, bounds.y * region.size.x / region.size.y)
	_loot_sprite(stack, center, maxf(1.0, width))


func _loot_sprite(stack: Inventory.Stack, center: Vector2, width: float, highlighted := false) -> void:
	var detail := 0 if width <= 22 else 1 if width <= 40 else 2
	var texture: Texture2D = loot_textures[stack.product][detail]
	var size := texture.get_size() * (width / texture.get_width())
	var rect := Rect2(center - size * 0.5, size)
	if highlighted:
		canvas.draw_texture_rect(texture, rect.grow(1.7), false, Color(1.2, 2.4, 1.6))
	var cast := rect
	cast.position += Vector2(0.8, 1.5) * clampf(width / 26.0, 0.55, 1.6)
	canvas.draw_texture_rect(texture, cast, false, Color(0.04, 0.03, 0.02, 0.53))
	canvas.draw_texture_rect(texture, rect, false)
	if stack.product == Inventory.Product.PAN and stack.variant != 0:
		_draw_food_icon(_food_icon_index(Inventory.Product.EGGS), center - Vector2(width * 0.18, 0), width * 0.48)


func _handsaw(point: Vector2, scale_factor: float) -> void:
	var blade := PackedVector2Array()
	for corner in [Vector2(-9, -5), Vector2(19, -4), Vector2(17, 2), Vector2(-9, 5)]:
		blade.append(point + corner * scale_factor)
	canvas.draw_colored_polygon(blade, Color("#929c9a"))
	_line(blade[0], blade[1], Color("#d6d7cb"), 1.2 * scale_factor)
	var teeth := PackedVector2Array()
	for i in range(14):
		teeth.append(blade[3].lerp(blade[2], float(i) / 13.0) + Vector2.DOWN * (i % 2) * 2.0 * scale_factor)
	canvas.draw_polyline(teeth, Color("#b2b8ad"), 1.4 * scale_factor, true)
	var handle := Rect2(point + Vector2(-19, -7) * scale_factor, Vector2(11, 14) * scale_factor)
	canvas.draw_rect(handle, Color("#664639"), false, 3.0 * scale_factor)
	_line(point + Vector2(-10, -5) * scale_factor, point + Vector2(-10, 5) * scale_factor, Color("#725343"), 3.0 * scale_factor)


func _garment_icon(stack: Inventory.Stack, p: Vector2) -> void:
	const P := Inventory.Product
	var tone := Clothing.shirt_tone(stack.variant).lightened(0.1)
	var dark := tone.darkened(0.48)
	if stack.product in Inventory.HATS:
		canvas.draw_arc(p + Vector2(0, 2), 8, PI, TAU, 16, dark, 4, true)
		canvas.draw_circle(p, 8.6, tone, true, -1, true)
		if stack.product == P.CAP:
			_line(p + Vector2(0, -8), p + Vector2(2, 3), dark, 1)
			_line(p + Vector2(-8, 3), p + Vector2(8, 3), dark, 3)
			_line(p + Vector2(1, 5), p + Vector2(13, 5), tone.darkened(0.23), 3)
			canvas.draw_circle(p + Vector2(0, -9), 1.5, tone)
		else:
			for x in range(-6, 7, 3):
				_line(p + Vector2(x * 0.6, -7), p + Vector2(x, 5), dark, 0.8)
			_box(Rect2(p + Vector2(-10, 3), Vector2(20, 6)), dark)
			_box(Rect2(p + Vector2(3, 4), Vector2(4, 3)), PAPER)
		return
	var short_sleeve := stack.product == P.TSHIRT
	for side in [-1, 1]:
		var shoulder := p + Vector2(5 * side, -7)
		var cuff := p + Vector2(10 * side, -1 if short_sleeve else 9)
		_line(shoulder, cuff, dark, 6)
		_line(shoulder, cuff, tone, 4)
	_box(Rect2(p + Vector2(-7, -9), Vector2(14, 20)), dark)
	_box(Rect2(p + Vector2(-6, -9), Vector2(12, 18)), tone)
	canvas.draw_arc(p + Vector2(0, -9), 3.5, 0, PI, 10, dark, 2, true)
	match stack.product:
		P.HOODIE:
			canvas.draw_arc(p + Vector2(0, -7), 5, PI, TAU, 12, dark, 3, true)
			for x in [-2, 2]:
				_line(p + Vector2(x, -6), p + Vector2(x, 0), PAPER)
			_box(Rect2(p + Vector2(-4, 4), Vector2(8, 4)), dark)
		P.JACKET:
			_line(p + Vector2(0, -6), p + Vector2(0, 10), INK, 2)
			for x in [-4, 4]:
				_line(p + Vector2(x, -9), p + Vector2(0, -2), dark, 2)
				_box(Rect2(p + Vector2(x - 2, 3), Vector2(4, 3)), dark)
		P.SWEATER:
			for y in [-2, 3]:
				for x in [-4, 0, 4]:
					_line(p + Vector2(x - 2, y), p + Vector2(x, y + 2), PAPER)
					_line(p + Vector2(x, y + 2), p + Vector2(x + 2, y), PAPER)


func _item_icon(stack: Inventory.Stack, point: Vector2) -> void:
	const P := Inventory.Product
	if loot_textures.has(stack.product):
		_fit_loot(stack, point, Vector2(33, 28))
		return
	if stack.product in [P.PEN, P.PENCIL]:
		var pen := stack.product == P.PEN
		var axis := Vector2(0.65, -0.76)
		_line(point - axis * 13, point + axis * 13, Color("#231e19"), 5)
		_line(point - axis * 10, point + axis * 12, Color("#4288db" if pen else "#e6ac42"), 3.6)
		_line(point - axis * 10, point - axis * 13, Color("#d8dfe2" if pen else "#f1d5a0"), 2.5)
		_line(point + axis * 8, point + axis * 13, Color("#203c72" if pen else "#cd7971"), 4)
		_line(point + axis * 7, point + axis * 8, Color("#dfdcc9"), 4)
		if pen:
			_line(point + axis * 11 + Vector2(2, 1), point + axis * 3 + Vector2(2, 1), Color("#cbdce5"), 1.2)
		return
	if stack.product == P.VHS:
		var edge := Color.from_hsv(fposmod(stack.variant * 0.618, 1.0), 0.7, 0.9)
		_box(Rect2(point - Vector2(13, 9), Vector2(26, 18)), Color("#121516"))
		_outline(Rect2(point - Vector2(12, 8), Vector2(24, 16)), Color("#515756"))
		for x in [-7, 7]:
			canvas.draw_circle(point + Vector2(x, 0), 4, Color("#92938b"))
			canvas.draw_circle(point + Vector2(x, 0), 2, Color("#161c20"))
		_box(Rect2(point - Vector2(3, 4), Vector2(6, 8)), PAPER)
		_box(Rect2(point + Vector2(-10, 5), Vector2(20, 2)), edge)
		return
	if Inventory.is_leisure(stack.product):
		var cover := Color.from_hsv(fposmod(stack.variant * 0.618, 1.0), 0.57, 0.59)
		var bounds := Rect2(point - Vector2(10, 13), Vector2(20, 26))
		_box(bounds.grow(1), cover.darkened(0.55))
		_box(bounds, cover)
		if stack.product == P.COMIC:
			_box(Rect2(point + Vector2(-9, -12), Vector2(18, 5)), Color("#e4b632"))
			_line(point + Vector2(-7, -10), point + Vector2(7, -10), Color("#992f24"), 2)
			canvas.draw_colored_polygon(PackedVector2Array([
				point + Vector2(0, -5), point + Vector2(7, -5), point + Vector2(1, 1),
				point + Vector2(6, 1), point + Vector2(-5, 11), point + Vector2(-1, 4), point + Vector2(-6, 4),
			]), Color("#fce18b"))
		else:
			_line(point + Vector2(-7, -13), point + Vector2(-7, 13), cover.darkened(0.4), 2)
			_line(point + Vector2(-4, -8), point + Vector2(7, -8), PAPER, 1.6)
			_line(point + Vector2(-2, -5), point + Vector2(5, -5), PAPER)
			canvas.draw_circle(point + Vector2(3, 3), 3.5, Color("#edc383"))
			_box(Rect2(point + Vector2(-5, 5), Vector2(13, 5)), cover.darkened(0.42))
		return
	if Inventory.GUIDES.has(stack.product) or Inventory.RECIPES.has(stack.product):
		var door := stack.product in [P.DOOR_GUIDE, P.WOOD_DOOR]
		if Inventory.GUIDES.has(stack.product):
			_box(Rect2(point - Vector2(11, 13), Vector2(23, 27)), PAPER)
			_box(Rect2(point - Vector2(12, 14), Vector2(23, 26)), Color("#9a4d31") if door else Color("#296570"))
			_line(point + Vector2(-9, -10), point + Vector2(8, -10), PAPER, 2)
		var frame := Rect2(point + Vector2(-6, -7), Vector2(12, 16)) if door else Rect2(point + Vector2(-8, -6), Vector2(16, 14))
		_box(frame, Color("#704126") if door else Color("#7db6c1"))
		_outline(frame, Color("#e2bd84"), 2)
		if door:
			canvas.draw_circle(point + Vector2(3, 2), 1.4, YELLOW)
		else:
			_line(point + Vector2(0, -6), point + Vector2(0, 8), PAPER, 1)
			_line(point + Vector2(-8, 1), point + Vector2(8, 1), PAPER, 1)
		return
	if stack.product == P.BOOK:
		var cover: Color = [Color("#884438"), Color("#36627c"), Color("#387260"), Color("#754260"), Color("#966525")][stack.variant - 1]
		_box(Rect2(point - Vector2(11, 13), Vector2(22, 27)), cover.darkened(0.45))
		_box(Rect2(point - Vector2(9, 11), Vector2(19, 24)), PAPER)
		_box(Rect2(point - Vector2(10, 13), Vector2(21, 24)), cover)
		_line(point + Vector2(-7, -13), point + Vector2(-7, 11), cover.lightened(0.3), 1.5)
		_text(point + Vector2(-2, 4), str(stack.variant), 14, PAPER)
		return
	if stack.product == P.MEDICAL_ALCOHOL:
		_box(Rect2(point + Vector2(-5,-13), Vector2(10,8)), Color("#7b4927"))
		_box(Rect2(point + Vector2(-6,-14), Vector2(12,5)), Color("#ded7bf"))
		_box(Rect2(point + Vector2(-9,-7), Vector2(18,20)), Color("#75401e"))
		_box(Rect2(point + Vector2(-8,-4), Vector2(16,13)), Color("#ebe4ce"))
		_line(point + Vector2(-5,2), point + Vector2(5,2), Color("#39816e"), 3)
		_line(point + Vector2(0,-3), point + Vector2(0,7), Color("#39816e"), 3)
		_line(point + Vector2(-6,-7), point + Vector2(-6,10), Color("#ffdc9360"), 2)
		return
	if stack.product == P.FLASHLIGHT:
		_box(Rect2(point + Vector2(-12, -4), Vector2(21, 8)), Color("#67776c"))
		_box(Rect2(point + Vector2(3, -6), Vector2(9, 12)), Color("#394741"))
		_line(point + Vector2(11, -5), point + Vector2(11, 5), Color("#d3bd8c"), 2)
		return
	if stack.product == P.SHEET:
		_box(Rect2(point - Vector2(12, 8), Vector2(24, 16)), Color("#a69a82"))
		_box(Rect2(point - Vector2(12, 9), Vector2(24, 14)), Color("#d8ccb0"))
		_line(point + Vector2(-11, 2), point + Vector2(10, 2), Color("#b1a48a"))
		return
	if stack.product == P.BATTERY:
		_box(Rect2(point + Vector2(-10, -5), Vector2(20, 10)), Color("#343d38"))
		_box(Rect2(point + Vector2(-10, -5), Vector2(7, 10)), Color("#ae7544"))
		_box(Rect2(point + Vector2(-12, -2), Vector2(2, 4)), Color("#b6bcb6"))
		_line(point + Vector2(-9, -4), point + Vector2(9, -4), Color("#c3b197"))
		return
	var food_index := _food_icon_index(stack.product)
	if food_index >= 0:
		_draw_food_icon(food_index, point, 34.0)
		if stack.product >= P.BOILED_POTATO and stack.variant != 0:
			var extras := Inventory.fillings(stack.variant)
			var ingredient_index := _food_icon_index(extras[0]) if not extras.is_empty() else -1
			if ingredient_index >= 0:
				_draw_food_icon(ingredient_index, point + Vector2(9, 8), 13.0)
		return
	if stack.product in [P.BOTTLE_OPENER, P.CORKSCREW, P.KNIFE, P.SPOON, P.FORK]:
		_utensil_icon(stack, point)
		return
	if stack.product in Inventory.WARDROBE_CLOTHES and stack.product != P.BOOTS:
		_garment_icon(stack, point)
		return
	if stack.product == P.BOOTS:
		_box(Rect2(point + Vector2(-10, -11), Vector2(12, 18)), Color("#73523b"))
		_box(Rect2(point + Vector2(-11, -12), Vector2(14, 4)), Color("#ab8460"))
		_line(point + Vector2(-9, 5), point + Vector2(10, 6), Color("#785740"), 8)
		_line(point + Vector2(-11, 10), point + Vector2(12, 10), Color("#1c1513"), 3)
		for y in [-6, -3, 0]:
			_line(point + Vector2(-4, y), point + Vector2(2, y), PAPER, 1)
		return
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
				if stack.variant == Inventory.Fabric.DIRTY:
					cloth = cloth.lerp(Color("#67472e"), 0.55)
				elif stack.variant == Inventory.Fabric.DISINFECTED:
					cloth = cloth.lightened(0.38)
				canvas.draw_colored_polygon(PackedVector2Array([
					point + Vector2(-11, -6), point + Vector2(8, -8), point + Vector2(6, -3),
					point + Vector2(11, 6), point + Vector2(-7, 8), point + Vector2(-5, 2),
				]), cloth)
				if stack.variant == Inventory.Fabric.DIRTY:
					canvas.draw_circle(point - Vector2(3, 2), 3.1, Color("#513521"), true, -1, true)
					canvas.draw_circle(point + Vector2(3, 2), 1.8, Color("#69412d"), true, -1, true)
				elif stack.variant == Inventory.Fabric.DISINFECTED:
					_line(point - Vector2(4, 0), point + Vector2(4, 0), Color("#19705e"), 2.5)
					_line(point - Vector2(0, 4), point + Vector2(0, 4), Color("#19705e"), 2.5)
		return
	var sprite: Texture2D = ITEM_ICONS.get(stack.product)
	if sprite == null:
		return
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


func _food_icon_index(product: int) -> int:
	const P := Inventory.Product
	if product >= P.SODA and product <= P.MILK:
		return product - P.SODA
	if product >= P.POTATO and product <= P.WINE:
		return 5 + product - P.POTATO
	if product >= P.BOILED_POTATO and product <= P.FRIED_PORK:
		return 16 + product - P.BOILED_POTATO
	if product == P.APPLE or product == P.PEAR:
		return 22 if product == P.APPLE else 23
	return -1


func _draw_food_icon(index: int, point: Vector2, size: float) -> void:
	if index in [22, 23]:
		canvas.draw_set_transform(point, 0, Vector2.ONE * size / 32.0)
		var pear := index == 23
		var skin := Color("#b8ad44") if pear else Color("#bc402b")
		canvas.draw_circle(Vector2(1, 4), 11, skin.darkened(0.48), true, -1, true)
		canvas.draw_circle(Vector2(0, 3), 10, skin, true, -1, true)
		canvas.draw_circle(Vector2(0, -4), 6 if pear else 9, skin, true, -1, true)
		_line(Vector2(0, -7), Vector2(2, -14), Color("#61452b"), 2)
		_line(Vector2(1, -10), Vector2(-6, -13), Color("#749337"), 3)
		canvas.draw_circle(Vector2(-4, -2), 2.6, skin.lightened(0.58), true, -1, true)
		canvas.draw_set_transform(Vector2.ZERO)
		return
	var cell := Vector2(index % FOOD_ICON_COLUMNS, floori(float(index) / FOOD_ICON_COLUMNS))
	var region := Rect2(cell * FOOD_ICON_TILE, Vector2.ONE * FOOD_ICON_TILE)
	canvas.draw_texture_rect_region(FOOD_ICONS, Rect2(point - Vector2.ONE * size * 0.5, Vector2.ONE * size), region)


func _utensil_icon(stack: Inventory.Stack, point: Vector2) -> void:
	const P := Inventory.Product
	var product := stack.product
	match product:
		P.KNIFE, P.SPOON, P.FORK, P.BOTTLE_OPENER, P.CORKSCREW:
			_line(point + Vector2(-8, 8), point + Vector2(6, -6), Color("#c0c8c2"), 2.3)
			if product == P.KNIFE:
				_line(point + Vector2(0, 0), point + Vector2(8, -8), Color("#e0e5dd"), 4.4)
			elif product == P.FORK:
				for i in range(3):
					var offset := Vector2(i * 2 - 2, i * 2 - 2)
					_line(point + Vector2(3, -3) + offset, point + Vector2(8, -8) + offset, Color("#c0c8c2"), 1.2)
			elif product == P.CORKSCREW:
				_line(point + Vector2(1, -11), point + Vector2(11, -1), Color("#94724e"), 3.3)
			elif product == P.SPOON:
				canvas.draw_circle(point + Vector2(6, -6), 4.0, Color("#c0c8c2"), true, -1.0, true)
			else:
				canvas.draw_circle(point + Vector2(6, -6), 4.0, Color("#c0c8c2"), false, 1.8, true)


func _percent(hundredths: int) -> String:
	return ("%.2f" % (hundredths / 100.0)).replace(".", ",") + "%"


func _sewing_percent(tenths: int) -> String:
	return ("%.1f%%" % (tenths / 10.0)).replace(".", ",").replace(",0%", "%")


func _kilograms(grams: int) -> String:
	return ("%.2f" % (grams / 1000.0)).replace(".", ",")


func _pack_weight(grams: int) -> String:
	var percent := 100.0 * grams / Inventory.base_weight_limit()
	return "%s / %s кг · %d%%" % [_kilograms(grams), _kilograms(Inventory.weight_limit()), roundi(percent)]





func _meter(rect: Rect2, fill: float, tone: Color) -> void:
	_box(rect, FAINT)
	if fill > 0.0:
		_box(Rect2(rect.position, Vector2(rect.size.x * fill, rect.size.y)), tone)





func _end_screen(game) -> void:
	_box(game.VIEW_AREA, Color(INK, 0.73))
	var modal := Rect2(390, 270, 420, 300)
	_box(modal, PANEL)
	_outline(modal, FRAME)
	_box(Rect2(modal.position, Vector2(modal.size.x, 3)), RED)
	_centered(Vector2(600, 337), "Ты погиб", 32, PAPER)
	_centered(Vector2(600, 373), game.death_reason, 16, MUTED)
	var lived: int = game.lived_minutes()
	_centered(Vector2(600, 420), "Прожито · %d д. %d ч. %d мин." % [floori(lived / 1440.0), floori(lived % 1440 / 60.0), lived % 60], 17, PAPER)
	_centered(Vector2(600, 453), "Убито зомби · %d" % game.zombies_killed, 17, PAPER)
	_centered(Vector2(600, 480), "Превращение в зомби через %s мин." % str(game.REANIMATION_MINUTES).trim_suffix(".0"), 15, RED)
	var hovered: bool = game.END_BUTTON.has_point(game.get_local_mouse_position())
	_button(game.END_BUTTON, "Создать персонажа", hovered, true)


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
	var shadow_rect := Rect2(rect.position + shadow_vector * 5.0, rect.size).grow(9)
	canvas.draw_texture_rect(shadow, shadow_rect, false, Color(1.0, 1.0, 1.0, opacity))


func _prop(texture: Texture2D, rect: Rect2, tint := Color.WHITE) -> void:
	_drop_shadow(rect, 0.62)
	canvas.draw_texture_rect(texture, Rect2(rect.position + shadow_vector * 5.0, rect.size), false, Color(0.05, 0.06, 0.08, 0.21 + sunlight * 0.24))
	canvas.draw_texture_rect(texture, rect, false, tint)


func _box(rect: Rect2, color: Color) -> void:
	canvas.draw_rect(rect, color)


func _outline(rect: Rect2, color: Color, width: float = 1.0) -> void:
	canvas.draw_rect(rect, color, false, width)


func _line(from: Vector2, to: Vector2, color: Color, width: float = 1.0) -> void:
	canvas.draw_line(from, to, color, width, true)


func _instrument(center: Vector2, radius: float, ratio: float, labels: Array, lit: bool, warning := 0) -> void:
	var ink := Color("#ceffe3") if lit else Color("#e4e0ca")
	var start := deg_to_rad(140 if warning == 0 else 160)
	var sweep := 3.0 * PI - 2.0 * start
	var ticks := (labels.size() - 1) * 4
	for ring in [[3, "#080a0b"], [0, "#575957"], [-2, "#161819"], [-6, "#080b0d"], [-9, "#15191a"]]:
		canvas.draw_circle(center, radius + ring[0], Color(ring[1]), true, -1, true)
	canvas.draw_arc(center, radius - 1, PI * 1.04, PI * 1.82, 48, Color("#a3a49b"), 1.6, true)
	canvas.draw_arc(center, radius - 5, 0.25, 2.7, 40, Color("#414448"), 1.5, true)
	if lit:
		canvas.draw_circle(center, radius - 7, Color("#16664835"), true, -1, true)
	if warning != 0:
		var zone := start + (sweep * 0.8 if warning > 0 else 0.0)
		canvas.draw_arc(center, radius - 13, zone, zone + sweep * 0.2, 18, Color("#ca4433"), 5, true)
	for i in range(ticks + 1):
		var unit := Vector2.from_angle(start + sweep * i / ticks)
		var major := i % 4 == 0
		_line(center + unit * (radius - 10), center + unit * (radius - (19 if major else 14)), ink, 2.2 if major else 1.0)
		if major:
			_centered(center + unit * (radius - 28) + Vector2(0, 4), labels[i / 4], 14 if radius > 70 else 12, ink)
	var axis := Vector2.from_angle(start + sweep * clampf(ratio, 0.0, 1.0))
	var tip := center + axis * (radius - 12)
	_line(center - axis * 9, tip, Color("#ff411e46"), 6)
	_line(center - axis * 9, tip, Color("#ff522b"), 3)
	_line(center, tip, Color("#ffb581"), 1)
	canvas.draw_circle(center, 8, Color("#050606"), true, -1, true)
	canvas.draw_circle(center, 6, Color("#454747"), true, -1, true)
	canvas.draw_arc(center, 6, PI, TAU, 15, Color("#858885"), 1, true)


func _dash_switch(index: int, active: bool, mouse: Vector2) -> void:
	var rect: Rect2 = Vehicles.CONTROLS[index]
	var hover := rect.has_point(mouse)
	var lamp := Color("#88ffc1") if active else Color("#ece7d7") if hover else Color("#b3b5ad")
	var center := rect.get_center()
	_box(rect, Color("#070809"))
	_box(rect.grow(-3), Color("#414647") if hover else Color("#212526") if active else Color("#303335"))
	_line(rect.position + Vector2(3, 3), rect.position + Vector2(rect.size.x - 3, 3), Color("#656869"), 2)
	_box(Rect2(center + Vector2(-10,-33), Vector2(20, 4)), lamp if active else Color("#101213"))
	if active:
		_box(Rect2(center + Vector2(-13,-35), Vector2(26, 8)), Color("#55ff9930"))
	var p := center + Vector2(0,-13)
	match index:
		0:
			canvas.draw_arc(p, 10, -1.05, PI + 1.05, 28, lamp, 2.6, true)
			_line(p + Vector2(0,-12), p, lamp, 2.6)
		1:
			canvas.draw_polyline(PackedVector2Array([p+Vector2(-17,4), p+Vector2(-17,-2), p+Vector2(-10,-3), p+Vector2(-5,-9), p+Vector2(5,-9), p+Vector2(10,-3), p+Vector2(17,-3), p+Vector2(17,4), p+Vector2(-17,4)]), lamp, 1.7, true)
			_line(p+Vector2(11,-4), p+Vector2(17,-12), lamp, 2)
			for x in [-10,10]:
				canvas.draw_circle(p+Vector2(x,5), 3.5, lamp, true, -1, true)
		2:
			canvas.draw_arc(p + Vector2(4,0), 10, -PI/2, PI/2, 18, lamp, 2, true)
			_line(p+Vector2(4,-10), p+Vector2(4,10), lamp, 2)
			for y in [-7,-2,3,8]:
				_line(p+Vector2(0,y), p+Vector2(-13,y+3), lamp, 1.8)
	_centered(center + Vector2(0,13), ["Зажигание","Багажник","Фары"][index], 13, lamp)
	_centered(center + Vector2(0,30), ["R","T","L"][index], 12, Color("#f6c886"))


func _dashboard(fleet, mouse: Vector2) -> void:
	var car: Vehicles.Car = fleet.driver
	var hood := PackedVector2Array([Vector2(206,802),Vector2(218,706),Vector2(230,693),Vector2(375,685),Vector2(429,667),Vector2(507,658),Vector2(556,640),Vector2(580,636),Vector2(620,636),Vector2(644,640),Vector2(693,658),Vector2(771,667),Vector2(825,685),Vector2(970,693),Vector2(982,706),Vector2(994,802)])
	canvas.draw_colored_polygon(hood, Color("#141617"))
	canvas.draw_polyline(hood, Color("#08090a"), 9, true)
	canvas.draw_polyline(hood, Color("#484a49"), 3, true)
	var lit := car.running or car.lights
	var amber := Color("#ffcb79") if lit else Color("#bda87f")
	var kmh := absf(car.speed) * 3.6
	# Approximate automatic upshifts for the tachometer only.
	var revs := 0.0
	if car.running:
		var ratio := 1.0 if kmh < 22 else 1.9 if kmh < 43 else 2.8 if kmh < 68 else 3.6
		revs = 0.8 + kmh * 0.17 / ratio
	_instrument(Vector2(461,733), 60, revs / 6, ["0","1","2","3","4","5","6"], lit, 1)
	_centered(Vector2(461,760), "×1000", 11, amber)
	_centered(Vector2(461,772), "об/мин", 10, amber)
	_instrument(Vector2(600,722), 76, kmh / 100, ["0","10","20","30","40","50","60","70","80","90","100"], lit)
	_box(Rect2(576,741,48,24), Color("#060808"))
	_centered(Vector2(600,761), str(roundi(kmh)), 21, amber)
	_centered(Vector2(600,780), "км/ч", 13, PAPER)
	var fuel := car.fuel / car.tank()
	_instrument(Vector2(739,733), 60, fuel, ["E","¼","½","¾","F"], lit, -1)
	var tone := Color("#ff6d30") if fuel < 0.15 else amber
	_centered(Vector2(739,762), ("%.1f л" % car.fuel).replace(".", ","), 14, tone)
	_centered(Vector2(739,775), ("из %.1f" % car.tank()).replace(".", ","), 11, tone)
	var brake := Color("#ff503c") if car.braking else Color("#535556")
	var lamp := Vector2(507,678)
	canvas.draw_circle(lamp, 8, brake, false, 1.6, true)
	for side in [0.0, PI]:
		canvas.draw_arc(lamp, 12, side - 0.8, side + 0.8, 12, brake, 1.6, true)
	_centered(lamp + Vector2(0, 5), "!", 14, brake)
	_box(Rect2(343,703,40,80), Color("#080a0b"))
	var gear := 0 if car.speed < -0.05 else 2 if car.speed > 0.05 else 1
	for i in range(3):
		var p := Vector2(363,719 + 24 * i)
		if i == gear:
			_outline(Rect2(p - Vector2(14,11), Vector2(28,22)), amber)
		_centered(p + Vector2(0,6), ["R","N","D"][i], 16, amber if i == gear else Color("#727777"))
	_dash_switch(0, car.running, mouse)
	_dash_switch(1, fleet.trunk == car, mouse)
	_dash_switch(2, car.lights, mouse)
	var battery_color := GREEN if car.running else RED if car.charge < 20 else amber
	_centered(Vector2(294, 798), "АКБ  %d%%" % ceili(car.charge), 13, battery_color)


func _fuel_hose(job: Vehicles.Refuel) -> void:
	var p := job.pump.get_center()
	var side := job.side()
	var outlet := p + Vector2(side * 15, -17)
	var axis := Vector2.from_angle(job.nozzle_angle())
	var grip := job.tip() - axis * 24
	var bend := outlet.lerp(grip, 0.5) + Vector2(side * 17, 34 + 2 * sin(job.elapsed * 3))
	var hose := PackedVector2Array()
	for i in range(21):
		hose.append(outlet.bezier_interpolate(bend, bend - axis * 10, grip, i / 20.0))
	canvas.draw_polyline(hose, Color("#101112"), 5, true)
	canvas.draw_polyline(hose, Color("#525450"), 1.4, true)
	canvas.draw_circle(job.port(), 4, Color("#101314"), true, -1, true)
	canvas.draw_circle(job.port(), 4, Color("#b4b5aa"), false, 1, true)


func _fuel_nozzle(job: Vehicles.Refuel) -> void:
	var reach := job.extension()
	canvas.draw_set_transform(job.tip(), job.nozzle_angle())
	_line(Vector2.ZERO, Vector2(-11, 0), Color("#323634"), 5)
	_line(Vector2.ZERO, Vector2(-11, 0), Color("#e0dfcc"), 2.6)
	_line(Vector2(-10, 0), Vector2(-23, 0), Color("#102724"), 10)
	_line(Vector2(-10, 0), Vector2(-23, 0), Color("#259564"), 7)
	_line(Vector2(-11, -2), Vector2(-21, -2), Color("#89d6a1"), 1.5)
	canvas.draw_polyline(PackedVector2Array([Vector2(-11, 4), Vector2(-13, 8), Vector2(-22, 8), Vector2(-23, 4)]), Color("#202321"), 2, true)
	_line(Vector2(-13, 4), Vector2(-20, 7 - 2 * reach), Color("#b6bab5"), 1.5)
	canvas.draw_set_transform(Vector2.ZERO)


func _fuel_pump(pump: Rect2, selected: bool, job: Vehicles.Refuel) -> void:
	var p := pump.get_center()
	var base := pump.grow(6)
	_box(base, Color("#514e48"))
	_box(base.grow(-2), Color("#aaa697"))
	_outline(base, GREEN if selected else Color("#c4a14d"), 2)
	_box(Rect2(pump.position + shadow_vector * 20, pump.size), Color(0, 0, 0, 0.45 * sunlight))
	_box(pump, Color("#541d18"))
	_box(pump.grow(-2), Color("#ae3c2c"))
	_box(Rect2(p - Vector2(14, 17), Vector2(28, 34)), Color("#dfd8bf"))
	for side in [-1,1]:
		_line(p + Vector2(-12,side*21), p + Vector2(12,side*21), Color("#f79667"), 1)
		if job != null and job.pump == pump and side == job.side():
			continue
		var hose := PackedVector2Array([p + Vector2(14*side,-17),p + Vector2(19*side,-10),p + Vector2(19*side,14),p + Vector2(17*side,18),p + Vector2(13*side,16),p + Vector2(13*side,6)])
		canvas.draw_polyline(hose, Color("#222221"), 3, true)
		_line(p + Vector2(14*side,0), p + Vector2(14*side,8), Color("#315448"), 4)
	var ink := Color("#822a20")
	_box(Rect2(p - Vector2(9,11), Vector2(13,21)), ink)
	_box(Rect2(p - Vector2(7,9), Vector2(9,7)), Color("#ede7cc"))
	_line(p + Vector2(-11,10), p + Vector2(6,10), ink, 2)
	canvas.draw_polyline(PackedVector2Array([p + Vector2(3,0),p + Vector2(6,0),p + Vector2(6,6),p + Vector2(10,6),p + Vector2(10,-5),p + Vector2(6,-9)]), ink, 2, true)


func _car_menu(fleet, mouse: Vector2) -> void:
	var car: Vehicles.Car = fleet.popup
	var rect: Rect2 = fleet.menu
	var p := rect.position
	_box(Rect2(p + Vector2(4, 5), rect.size), Color(INK, 0.65))
	_box(rect, PANEL)
	_outline(rect, FRAME)
	var pump: bool = fleet.selected_pump.has_area()
	var title: String = "Бензоколонка" if pump else car.model.name
	if not pump and fleet.inspecting:
		title += "  ·  Осмотр"
	_text(p + Vector2(14, 26), title, 17, PAPER)
	_line(p + Vector2(12, 37), p + Vector2(270, 37), FRAME)
	if pump or not fleet.inspecting:
		var actions := ["Заправить автомобиль"] if pump else ["Проверить состояние", "Сесть за руль", "Открыть багажник"]
		for i in range(actions.size()):
			var row := Rect2(p + Vector2(4, 40 + i * Vehicles.ROW), Vector2(274, Vehicles.ROW))
			if row.has_point(mouse):
				_box(row, Color("#344b44"))
			_text(row.position + Vector2(10, 24), actions[i], 16, PAPER)
		return
	_right(p + Vector2(rect.size.x - 15, 26), "×", 19, MUTED)
	_line(p + Vector2(282, 12), p + Vector2(282, 405), FRAME)
	_text(p + Vector2(298, 26), "Колесо", 16, PAPER)
	_right(p + Vector2(462, 26), "Шина", 14, MUTED)
	_right(p + Vector2(567, 26), "Подвеска", 14, MUTED)
	_line(p + Vector2(296, 37), p + Vector2(590, 37), FRAME)
	for i in range(4):
		var y := 63 + i * 31
		_text(p + Vector2(298, y), Vehicles.WHEELS[i], 14, PAPER)
		_condition(p + Vector2(462, y), car.tires[i])
		_condition(p + Vector2(567, y), car.suspension[i])
	_text(p + Vector2(298, 193), "Стёкла", 17, PAPER)
	_line(p + Vector2(296, 205), p + Vector2(590, 205), FRAME)
	for i in range(car.glass.size()):
		var y := 231 + i * 32
		_text(p + Vector2(298, y), car.pane_name(i), 15, PAPER)
		if car.glass[i] == 0:
			_right(p + Vector2(582, y), "Разбито", 15, RED)
		else:
			_condition(p + Vector2(582, y), car.glass[i])
	for i in range(Vehicles.PART_NAMES.size()):
		var value := car.parts[i]
		var tone := GREEN if value >= 65 else YELLOW if value >= 35 else RED
		var at := p + Vector2(14, 54 + i * 26)
		_text(at, Vehicles.PART_NAMES[i], 15, PAPER)
		_right(at + Vector2(254, 0), "%d%%" % value, 15, tone)
		_meter(Rect2(at + Vector2(0, 6), Vector2(254, 4)), value / 100.0, tone)
	_text(p + Vector2(14, 214), "Заряд АКБ / шанс запуска", 14, MUTED)
	_right(p + Vector2(268, 214), "%d%% / %d%%" % [ceili(car.charge), roundi(car.start_chance() * 100)], 14, PAPER)
	_text(p + Vector2(14, 242), "Топливо", 15, MUTED)
	_right(p + Vector2(268, 242), ("%.1f / %.1f л" % [car.fuel, car.tank()]).replace(".", ","), 15, PAPER)
	_text(p + Vector2(14, 271), "Вместимость багажника", 14, MUTED)
	_right(p + Vector2(268, 271), ("%.2f кг" % (car.capacity() / 1000.0)).replace(".", ","), 15, PAPER)
	_line(p + Vector2(14, 283), p + Vector2(268, 283), FRAME)
	var stats := [
		["Макс. скорость", "%.1f км/ч" % (car.top_speed() * 3.6)],
		["Ускорение", "%.2f м/с²" % car.acceleration()],
		["Торможение", "%.2f м/с²" % car.braking_power()],
		["Управляемость", "%d%%" % car.handling_percent()],
		["Расход (седан ×1)", "×%.2f" % car.consumption()],
	]
	for i in range(stats.size()):
		var y := 305 + i * 24
		_text(p + Vector2(14, y), stats[i][0], 14, MUTED)
		_right(p + Vector2(268, y), stats[i][1].replace(".", ","), 15, PAPER)


func _condition(at: Vector2, value: int) -> void:
	var tone := GREEN if value >= 65 else YELLOW if value >= 35 else RED
	_right(at, "%d%%" % value, 14, tone)
	_meter(Rect2(at + Vector2(-52,4), Vector2(52,3)), value / 100.0, tone)


func _car_roof(x: float, width: float, paint: Color) -> void:
	_box(Rect2(x,-16,width,32), paint.lightened(0.09))
	_line(Vector2(x,-15), Vector2(x+width,-15), paint.lightened(0.42), 1.5)
	_line(Vector2(x,15), Vector2(x+width,15), paint.darkened(0.32), 2)


func _car_pane(rect: Rect2, quality: int) -> void:
	var p := rect.get_center()
	var half := rect.size * 0.5
	var axis := Vector2.RIGHT if half.x > half.y else Vector2.DOWN
	var span := maxf(half.x,half.y) - 1
	if quality == 0:
		_box(rect, Color("#090c0c"))
		for end in [-1,1]:
			var edge: Vector2 = p + axis * span * end
			_line(edge - axis.orthogonal(), edge - axis * end * 3, Color("#a1b8ac"), 1.3)
		return
	_box(rect, Color("#23333b"))
	_line(p - axis * span, p + axis * span, Color("#496068"), 1.6)
	if half.x >= 5 and half.y >= 5:
		_line(p - half * 0.82, p + Vector2(0, half.y * 0.85), Color("#516b76"), 2)
	if quality < 50:
		for end in [-1,1]:
			_line(p, p + Vector2(half.x * 0.8, half.y * end * 0.8), Color("#aec2bc"), 0.9)
		_line(p, p - Vector2(half.x * 0.8, -half.y * 0.4), Color("#d6dfcf"), 1.0)


func _car(game, car: Vehicles.Car) -> void:
	var paint := car.paint
	var angle := car.heading.angle()
	var trim := Color("#272928")
	var chrome := Color("#b0b2a6")
	canvas.draw_set_transform(car.position + shadow_vector * 5, angle)
	canvas.draw_texture_rect(shadow, Rect2(-68, -38, 136, 76), false, Color(0.02, 0.03, 0.04, 0.8))
	canvas.draw_set_transform(car.position, angle)
	for side in [-1, 1]:
		for x in [-30, 28]:
			_box(Rect2(x - 8, side * 21 - 3, 16, 6), trim)
		_box(Rect2(11, side * 23 - 3, 5, 6), paint.darkened(0.38))
	var body := PackedVector2Array([Vector2(-46,-18), Vector2(-41,-22), Vector2(37,-22), Vector2(45,-18),
		Vector2(47,-11), Vector2(47,11), Vector2(45,18), Vector2(37,22), Vector2(-41,22), Vector2(-46,18)])
	if car.body == Vehicles.Body.COUPE:
		body = PackedVector2Array([Vector2(-46,-14),Vector2(-36,-21),Vector2(23,-21),Vector2(40,-18),Vector2(46,-12),
			Vector2(46,12),Vector2(40,18),Vector2(23,21),Vector2(-36,21),Vector2(-46,14)])
	elif car.body in [Vehicles.Body.VAN, Vehicles.Body.PICKUP, Vehicles.Body.SUV]:
		body = PackedVector2Array([Vector2(-47,-21),Vector2(41,-22),Vector2(47,-18),Vector2(47,18),Vector2(41,22),Vector2(-47,21)])
	canvas.draw_colored_polygon(body, paint)
	body.append(body[0])
	canvas.draw_polyline(body, GREEN if game.nearby == car or game.fleet.popup == car else paint.darkened(0.53), 1.6, true)
	_box(Rect2(-48,-16,3,32), chrome.darkened(0.38))
	_box(Rect2(45,-16,3,32), chrome.darkened(0.23))
	_box(Rect2(44,-8,3,16), trim)
	_box(Rect2(-48,-5,2,10), PAPER)
	_box(Rect2(-32,-19,57,38), trim)
	for side in [-1, 1]:
		var edge: int = side * 20
		_line(Vector2(-39, edge), Vector2(37, edge), paint.lightened(0.35) if side == -1 else paint.darkened(0.3), 2)
		_line(Vector2(-36, edge * 0.79), Vector2(39, edge * 0.79), paint.darkened(0.34))
		_line(Vector2(27, edge * 0.7), Vector2(41, edge * 0.6), paint.lightened(0.24))
		_line(Vector2(-5, edge * 0.76), Vector2(-5, edge), trim, 2)
		_line(Vector2(-38, edge * 0.81), Vector2(-38, edge * 0.38), paint.lightened(0.15))
		_box(Rect2(-47, side * 13 - 4, 4, 8), Color("#ff3b28") if car.braking else Color("#872c22"))
		_box(Rect2(42, side * 12 - 4, 4, 8), Color("#fff5c7") if car.lights else chrome)
		if car.lights:
			canvas.draw_texture_rect(fog_texture, Rect2(33, side * 12 - 12, 33, 24), false, Color(1, 0.93, 0.68, 0.55))
	match car.body:
		Vehicles.Body.SEDAN:
			_car_roof(-19,30,paint)
		Vehicles.Body.COUPE:
			_car_roof(-15,20,paint)
			_box(Rect2(-41,-17,4,34), trim)
			_box(Rect2(-42,-17,2,34), paint.lightened(0.32))
		Vehicles.Body.PICKUP:
			_car_roof(-4,19,paint)
			_box(Rect2(-44,-19,38,38), paint.darkened(0.6))
			_box(Rect2(-42,-17,33,34), Color("#383938"))
			for y in range(-14,16,4):
				_line(Vector2(-41,y),Vector2(-10,y),Color("#5a5952"),1.5)
			for y in [-17,11]:
				_box(Rect2(-36,y,13,6), trim)
			_outline(Rect2(-44,-19,38,38),paint.lightened(0.35),2)
		Vehicles.Body.SUV:
			_car_roof(-33,45,paint)
			for y in [-12,12]:
				_line(Vector2(-32,y),Vector2(10,y),trim,3)
				_line(Vector2(-31,y-1),Vector2(9,y-1),chrome)
			for x in [-25,3]:
				_line(Vector2(x,-13),Vector2(x,13),trim,3)
			_box(Rect2(-50,-9,7,18),trim)
			for y in range(-8,9,3):
				_line(Vector2(-50,y),Vector2(-44,y),Color("#484848"))
		Vehicles.Body.VAN:
			_box(Rect2(-45,-19,58,38), paint)
			_car_roof(-44,67,paint)
			for y in range(-12,13,6):
				_line(Vector2(-40,y),Vector2(5,y),paint.darkened(0.16),2)
				_line(Vector2(-40,y-1),Vector2(5,y-1),paint.lightened(0.29))
			_box(Rect2(9,-7,10,14),paint.darkened(0.2))
			_outline(Rect2(9,-7,10,14),chrome)
	for i in range(car.glass.size()):
		_car_pane(Vehicles.PANES[car.body][i], car.glass[i])
	if game.fleet.trunk == car and car.body == Vehicles.Body.PICKUP:
		_box(Rect2(-54,-17,10,34),paint.darkened(0.4))
		_outline(Rect2(-54,-17,10,34),paint.lightened(0.3))
	elif game.fleet.trunk == car:
		_box(Rect2(-44,-16,12,32), INK)
		_box(Rect2(-34,-17,5,34), paint.lightened(0.25))
	canvas.draw_set_transform(Vector2.ZERO)
