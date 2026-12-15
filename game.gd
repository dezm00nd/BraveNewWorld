extends Node2D

const Art = preload("res://art.gd")
const BluntSkill = preload("res://blunt_skill.gd")
const Inventory = preload("res://inventory.gd")
const ProfileFile = preload("res://profile_file.gd")
const Settings = preload("res://game_settings.gd")
const RunSave = preload("res://run_save.gd")
const HouseLayout = preload("res://house_layout.gd")

const VIEW_AREA := Rect2(0, 0, 1200, 800)
const END_BUTTON := Rect2(460, 478, 280, 44)
const CALENDAR_DAY_SECONDS := 86400
const EARLIEST_CALENDAR_START := -62135596800 # 0001-01-01
const LATEST_CALENDAR_START := 253402214400 # 9999-12-31
const MONTH_DAYS := [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
var HOUSE := GameData.rectangle("map.house")
var HOUSE_COLUMNS := GameData.integer("map.columns")
var HOUSE_ROWS := GameData.integer("map.rows")
var LOT_SPACING := Vector2(GameData.read("map.lot_spacing")[0], GameData.read("map.lot_spacing")[1]).clamp(Vector2(100, 100), Vector2(1500, 1500))
var SHELTER := GameData.rectangle("map.shelter")
var PLAY_AREA := _map_bounds()
var AUTOSAVE_SECONDS := GameData.number("session.autosave")
var OPEN_CHANCE := GameData.number("doors.open_chance")
var INTERACT_RANGE := GameData.number("player.interact_range")
var MAX_INTEGRITY := GameData.integer("weapon.durability")
var LOW_INTEGRITY := roundi(MAX_INTEGRITY * GameData.number("weapon.low_durability") / 100.0)
var MAX_HEALTH := GameData.integer("player.health")
var PLAYER_RADIUS := GameData.number("player.radius")
var ZOMBIE_RADIUS := GameData.number("zombie.radius")
var ZOMBIE_HEALTH := GameData.integer("zombie.health")
var ATTACK_RANGE := GameData.number("weapon.range")
var ATTACK_TIME := GameData.number("weapon.cooldown")
var WALK_SPEED := GameData.number("player.walk_speed")
var RUN_SPEED := GameData.number("player.run_speed")
var MAX_STAMINA := GameData.number("player.stamina")
var RUN_DRAIN := GameData.number("player.run_drain")
var SWING_COST := GameData.number("weapon.stamina_cost")
var STAMINA_TO_RESUME_RUN := minf(MAX_STAMINA, GameData.number("player.run_resume"))
var WALK_RECOVERY := GameData.number("player.walk_recovery")
var STAND_RECOVERY := GameData.number("player.stand_recovery")
var SOFA_RECOVERY := GameData.number("player.sofa_recovery")
var BED_RECOVERY := GameData.number("player.bed_recovery")
var GRID_STEP := GameData.integer("map.grid_step")
var OBSTACLE_BUCKET := GameData.integer("map.bucket_size")
var HUNGER_PER_SECOND := GameData.number("survival.hunger_rate")
var THIRST_PER_SECOND := GameData.number("survival.thirst_rate")
var DAY_DURATION := GameData.number("night.day_seconds")
var HOUR_DURATION := DAY_DURATION / 24.0
var MORNING_HOUR := GameData.number("night.morning_hour")
var NIGHT_HOUR := GameData.number("night.night_hour")
var START_TIME := GameData.number("night.start_hour") * HOUR_DURATION
var DEFAULT_CALENDAR_START := _configured_calendar_start()
var MONTHLY_TEMPERATURES: Array = GameData.read("night.monthly_temperatures")
var NIGHT_SPAWN_RATE := GameData.number("night.spawn_multiplier")
var SLEEP_SPEED := GameData.number("night.sleep_speed")
var SLEEP_STEP := GameData.number("night.sleep_step")
var MIN_SPAWN_DISTANCE := GameData.number("zombie.spawn_distance_m") * GameData.number("map.pixels_per_meter")
var DRAWER_WATCH_CHANCE := GameData.number("loot.drawer_watch_chance")
var ZOMBIE_WATCH_CHANCE := GameData.number("loot.zombie_watch_chance")
var DIGITAL_WATCH_CHANCE := GameData.number("loot.digital_chance")
var WALK_STEP := GameData.number("player.walk_stride")
var RUN_STEP := GameData.number("player.run_stride")
var ZOMBIE_STEP := GameData.number("zombie.stride")
var DOOR_HIT_INTERVAL := GameData.number("zombie.door_interval")
var NOISE_MEMORY := GameData.number("zombie.noise_memory")
var CROWBAR_DAMAGE := GameData.integer("weapon.damage")
var CROWBAR_DOOR_DAMAGE := GameData.integer("weapon.door_damage")
var ZOMBIE_RULES := GameData.section("zombie")
var DOOR_RULES := GameData.section("doors")
var WEAPON_RULES := GameData.section("weapon")

enum RoundState { RUNNING, ESCAPED, DEAD }

class Opening:
	enum State { SHUT, OPEN, JAMMED, BROKEN, CLOSED }
	var rect: Rect2
	var house: Rect2
	var state := State.SHUT
	var is_window: bool
	var interior := false
	var strength: int
	var flash := 0.0

	func _init(bounds: Rect2, window: bool, building := Rect2(), inside := false) -> void:
		rect = bounds
		house = building
		is_window = window
		strength = max_strength()
		interior = inside
		if interior:
			state = State.OPEN

	func can_break() -> bool:
		return state in [State.SHUT, State.JAMMED, State.CLOSED]

	func can_climb() -> bool:
		return is_window and state in [State.OPEN, State.BROKEN]

	func max_strength() -> int:
		return GameData.integer("doors.window_strength" if is_window else "doors.strength")

	func unlocked_from(position: Vector2) -> bool:
		return interior or state == State.CLOSED or house.has_point(position)


class KitchenStorage:
	var rect: Rect2
	var title: String
	var items: Array[Inventory.Stack] = []

	func _init(bounds: Rect2, name: String, products: Array[Inventory.Stack]) -> void:
		rect = bounds
		title = name
		items.assign(products)
		items.resize(Inventory.STORAGE_SIZE)


class RestPlace:
	var rect: Rect2
	var is_bed: bool

	func _init(bounds: Rect2, bed: bool) -> void:
		rect = bounds
		is_bed = bed


class Sink:
	var rect: Rect2

	func _init(bounds: Rect2) -> void:
		rect = bounds


class Zombie:
	var position: Vector2
	var facing := Vector2.DOWN
	var max_health: int
	var health: int
	var alert := 0.0
	var target: Vector2
	var hit_flash := 0.0
	var stagger_left := 0.0
	var stride := 0.0
	var repath := 0.0
	var speed: float
	var waypoint := 0
	var path := PackedVector2Array()
	var loot: Array[Inventory.Stack] = []
	var heard_player := false
	var breach: Opening
	var door_hit_left := 0.0
	var step_distance := 0.0
	var roams_alone := false
	var group_id := 0
	var group_offset := Vector2.ZERO
	var wander_target: Vector2
	var wander_left := 0.0
	var blocked := false
	var voice_left := 0.0
	var growling := false

	func _init(start: Vector2, walk_speed: float, starting_health := 0) -> void:
		position = start
		target = start
		wander_target = start
		speed = walk_speed
		max_health = starting_health if starting_health > 0 else GameData.integer("zombie.health")
		health = max_health

	func has_loot() -> bool:
		return health == 0 and loot.count(null) < loot.size()


var rng := RandomNumberGenerator.new()
var art := Art.new()
var blunt_skill := BluntSkill.new()
var inventory := Inventory.new()
var settings := Settings.new()
var run_save := RunSave.new()
var has_session := false
var settings_dirty := false
var autosave_left := AUTOSAVE_SECONDS
var round_state := RoundState.RUNNING
var openings: Array[Opening] = []
var containers: Array[KitchenStorage] = []
var rest_places: Array[RestPlace] = []
var sinks: Array[Sink] = []
var interactables: Array[RefCounted] = []
var zombies: Array[Zombie] = []
const ZOMBIE_BUCKET_SIZE := 96.0
var zombie_buckets := {}
var zombie_group_leaders := {}
var next_zombie_group := 1
var zombie_group_left := 0.0
var house_offsets := PackedVector2Array()
var house_bounds: Array[Rect2] = []
var kitchen_floors: Array[Rect2] = []
var layout_seed := -1
var window_rects := {}
var walls: Array[Rect2] = []
var furniture: Array[Rect2] = []
var yard_objects: Array[Rect2] = []
var obstacles: Array[Rect2] = []
var obstacle_buckets := {}
var navigation := AStarGrid2D.new()
var breach_navigation := AStarGrid2D.new()

var player_position := Vector2.ZERO
var camera_origin := PLAY_AREA.position
var player_facing := Vector2.RIGHT
var player_health := MAX_HEALTH
var stamina := MAX_STAMINA
var sprint_exhausted := false
var resting_at: RestPlace
var rest_exit_position := Vector2.ZERO
var hunger := 0.0
var thirst := 0.0
var deprivation_damage := 0.0
var death_reason := ""
var spawn_left := 0.0
var world_time := START_TIME
var calendar_start := DEFAULT_CALENDAR_START
var sleep_until := -1.0
var alarm_at := -1.0
var player_flash := 0.0
var player_stride := 0.0
var player_step_distance := 0.0
var integrity := MAX_INTEGRITY
var mouse_aim := false
var attack_left := 0.0
var swing_direction := Vector2.RIGHT
var impact_position := Vector2.ZERO
var impact_left := 0.0
var notice := ""
var notice_left := 0.0
var nearby: RefCounted
const DESIGN_SIZE := Vector2(1200, 800)
const BLOOD_STAIN_LIMIT := 2048
const BLOOD_STAIN_MAX_SIZE := 56.0
var blood_stains := PackedVector4Array()

@onready var world: Node2D = $MapClip/World
@onready var interface: Node2D = $Interface
@onready var menu: Control = $MainMenu
@onready var alarm_editor: Control = $WatchAlarm
@onready var game_audio: Node = $GameAudio
@onready var night_shade: ColorRect = $NightShade
@onready var night_material := night_shade.material as ShaderMaterial


func _ready() -> void:
	ProfileFile.migrate_legacy([Settings.SAVE_PATH, BluntSkill.SAVE_PATH, RunSave.SAVE_PATH])
	rng.randomize()
	blunt_skill.load_progress()
	settings.load_settings()
	_apply_settings()
	get_window().size_changed.connect(_refresh_render_resolution)
	get_tree().set_auto_accept_quit(false)
	world.draw.connect(_draw_world)
	interface.draw.connect(_draw_interface)
	menu.continue_requested.connect(_continue_game)
	menu.new_game_requested.connect(_new_game)
	menu.quit_requested.connect(_quit_game)
	menu.settings_changed.connect(_on_settings_changed)
	menu.settings_closed.connect(_save_settings)
	menu.sound_preview_requested.connect(func(): game_audio.play("click"))
	menu.sync_settings(settings.values)
	alarm_editor.alarm_changed.connect(_set_alarm)
	_restart()
	has_session = run_save.load_run(self) or blunt_skill.level > 1 or blunt_skill.points > 0
	menu.show_home(has_session)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		_quit_game()


func _open_menu() -> void:
	inventory.close()
	alarm_editor.hide()
	mouse_aim = false
	menu.show_home(has_session)
	game_audio.play("click")
	if _save_current_run() != OK:
		menu.set_status("Не удалось сохранить вылазку.")
	interface.queue_redraw()


func _continue_game() -> void:
	if has_session:
		game_audio.play("click")
		menu.hide()
		_update_view()


func _new_game() -> void:
	if blunt_skill.reset_progress() != OK:
		menu.set_status("Не удалось сбросить прогресс.")
		return
	has_session = true
	_continue_game()
	_start_fresh_run()


func _start_fresh_run() -> void:
	_restart()
	if _save_current_run() != OK:
		_show_notice("Не удалось сохранить вылазку.", 3.0)


func _save_current_run() -> Error:
	autosave_left = AUTOSAVE_SECONDS
	return run_save.save_run(self) if has_session else OK


func _quit_game() -> void:
	var run_error := _save_current_run()
	var settings_error := _save_settings()
	if run_error != OK or settings_error != OK:
		menu.show_home(has_session)
		menu.set_status("Не удалось сохранить данные. Повтори выход.")
		interface.queue_redraw()
		return
	get_tree().quit()


func _on_settings_changed(values: Dictionary) -> void:
	var old_interval: float = settings.values.spawn_seconds
	var old_fullscreen: bool = settings.values.fullscreen
	var old_resolution: String = settings.values.resolution
	settings.set_values(values)
	spawn_left *= settings.values.spawn_seconds / old_interval
	settings_dirty = true
	_apply_settings(old_fullscreen != settings.values.fullscreen or old_resolution != settings.values.resolution)
	world.queue_redraw()


func _apply_settings(update_display := true) -> void:
	game_audio.set_mix(settings.values)
	if not update_display:
		return
	var window := get_window()
	var has_display := DisplayServer.get_name() != "headless"
	if has_display:
		var mode := Window.MODE_FULLSCREEN if settings.values.fullscreen else Window.MODE_WINDOWED
		if window.mode != mode:
			window.mode = mode
	_refresh_render_resolution()
	if has_display and not settings.values.fullscreen:
		var work_area := DisplayServer.screen_get_usable_rect(window.current_screen)
		if work_area.has_area():
			var requested := Vector2(window.content_scale_size)
			var fit := Vector2(work_area.size - Vector2i(32, 64)) / requested
			window.size = Vector2i((requested * clampf(minf(fit.x, fit.y), 0.1, 1.0)).floor())
			window.position = work_area.position + (work_area.size - window.size) / 2


func _refresh_render_resolution() -> void:
	var window := get_window()
	var monitor := DisplayServer.screen_get_size(window.current_screen)
	var resolution := Settings.resolve_resolution(settings.values.resolution, monitor)
	menu.set_auto_resolution(Settings.resolve_resolution("auto", monitor))
	if window.content_scale_size != resolution:
		window.content_scale_size = resolution
	var dimensions := Vector2(resolution)
	var fit := dimensions / DESIGN_SIZE
	var factor := minf(fit.x, fit.y)
	scale = Vector2.ONE * factor
	position = (dimensions - DESIGN_SIZE * factor) * 0.5


func _save_settings() -> Error:
	if not settings_dirty:
		return OK
	var saved := settings.save_settings()
	if saved == OK:
		settings_dirty = false
	else:
		menu.set_status("Не удалось сохранить настройки.")
	return saved


func _restart() -> void:
	round_state = RoundState.RUNNING
	blood_stains.clear()
	player_position = SHELTER.get_center()
	player_facing = Vector2.RIGHT
	player_health = MAX_HEALTH
	stamina = MAX_STAMINA
	sprint_exhausted = false
	resting_at = null
	hunger = 0.0
	thirst = 0.0
	deprivation_damage = 0.0
	death_reason = ""
	world_time = START_TIME
	calendar_start = DEFAULT_CALENDAR_START
	sleep_until = -1.0
	alarm_at = -1.0
	alarm_editor.hide()
	spawn_left = _next_spawn_delay()
	player_flash = 0.0
	player_stride = 0.0
	player_step_distance = 0.0
	integrity = MAX_INTEGRITY
	inventory.reset()
	mouse_aim = false
	attack_left = 0.0
	impact_left = 0.0
	if Inventory.required_food_count() > 0:
		_show_notice("Обыщи кухни и принеси в укрытие все виды еды.", 4.0)
	else:
		_show_notice("Обыщи район и найди припасы.", 4.0)
	_setup_houses(rng.randi())
	_stock_drawer_loot()
	zombies.clear()
	zombie_buckets.clear()
	zombie_group_leaders.clear()
	next_zombie_group = 1
	zombie_group_left = 0.0
	_update_obstacles()
	_spawn_zombies(int(ZOMBIE_RULES.start_random))
	nearby = _nearest_interaction()
	_update_view()


func _map_bounds() -> Rect2:
	var requested := GameData.rectangle("map.play_area")
	var far_house := Rect2(HOUSE.position + Vector2(HOUSE_COLUMNS - 1, HOUSE_ROWS - 1) * LOT_SPACING, HOUSE.size)
	var bounds := requested.merge(far_house.grow(90.0)).merge(SHELTER.grow(25.0))
	var limit := GameData.number("map.grid_step") * 600.0
	bounds.size = bounds.size.clamp(VIEW_AREA.size, Vector2.ONE * limit)
	return bounds


func _setup_houses(seed_value: int) -> void:
	layout_seed = seed_value
	var layout_rng := RandomNumberGenerator.new()
	layout_rng.seed = seed_value
	walls.clear()
	furniture.clear()
	openings.clear()
	containers.clear()
	rest_places.clear()
	sinks.clear()
	interactables.clear()
	house_offsets.clear()
	house_bounds.clear()
	kitchen_floors.clear()
	window_rects.clear()
	yard_objects.clear()
	for row in range(HOUSE_ROWS):
		for column in range(HOUSE_COLUMNS):
			var offset := Vector2(column, row) * LOT_SPACING
			var slot := Rect2(HOUSE.position + offset, HOUSE.size)
			if PLAY_AREA.encloses(slot):
				var plan := _legacy_house(offset, slot) if seed_value == -1 else HouseLayout.generate(slot, layout_rng)
				house_offsets.append(offset)
				_add_house(plan, (row + column) % 2 == 1)
	interactables.append_array(openings)
	interactables.append_array(containers)
	interactables.append_array(rest_places)
	interactables.append_array(sinks)


func _legacy_house(offset: Vector2, house: Rect2) -> Dictionary:
	var plan := {"house": house, "kitchen": Rect2(house.position + Vector2(235, 14), house.size - Vector2(249, 28))}
	for field in ["walls", "doors", "windows", "furniture", "yard", "storage"]:
		var entries := GameData.rectangles("house." + field)
		for i in range(entries.size()):
			entries[i].position += offset
		plan[field] = entries
	for field in ["sink", "sofa", "bed"]:
		var rect := GameData.rectangle("house." + field)
		rect.position += offset
		plan[field] = rect
	return plan


func _add_house(plan: Dictionary, alternate: bool) -> void:
	var house: Rect2 = plan.house
	house_bounds.append(house)
	kitchen_floors.append(plan.kitchen)
	yard_objects.append_array(plan.yard)
	walls.append_array(plan.walls)
	furniture.append_array(plan.furniture)
	rest_places.append(RestPlace.new(plan.sofa, false))
	rest_places.append(RestPlace.new(plan.bed, true))
	sinks.append(Sink.new(plan.sink))
	for i in range(plan.doors.size()):
		openings.append(Opening.new(plan.doors[i], false, house, i == 1))
	for window: Rect2 in plan.windows:
		openings.append(Opening.new(window, true, house))
		window_rects[window] = true
	var soda := _food_stack(Inventory.Product.SODA)
	var sandwich := _food_stack(Inventory.Product.SANDWICH)
	var fridge: Array[Inventory.Stack] = [
		_food_stack(Inventory.Product.SAUSAGES),
		_food_stack(Inventory.Product.CHEESE),
		_food_stack(Inventory.Product.MILK),
	]
	var supplies := [[sandwich if alternate else soda], fridge, [soda if alternate else sandwich]]
	for i in range(plan.storage.size()):
		var label := "Холодильник" if i == 1 else "Кухонный ящик"
		var products: Array[Inventory.Stack] = []
		products.assign(supplies[i])
		containers.append(KitchenStorage.new(plan.storage[i], label, products))


func _food_stack(product: int) -> Inventory.Stack:
	var food := Inventory.item(product)
	if not _roll_item_loot(product):
		return null
	return Inventory.Stack.new(product, rng.randi_range(mini(food.loot_min, food.loot_max), maxi(food.loot_min, food.loot_max)))


func _roll_item_loot(product: int) -> bool:
	var chance := float(Inventory.item(product).loot_chance)
	return chance >= 100.0 or (chance > 0.0 and rng.randf() * 100.0 < chance)


func _stock_drawer_loot() -> void:
	var drawers: Array[KitchenStorage] = []
	for fixture in containers:
		if fixture.title == "Кухонный ящик" and fixture.items.has(null):
			drawers.append(fixture)
	var watch_drawers := drawers.duplicate()
	for product in [Inventory.Product.ANALOG_WATCH, Inventory.Product.DIGITAL_WATCH]:
		if not watch_drawers.is_empty() and _roll_item_loot(product):
			var drawer: KitchenStorage = watch_drawers.pop_at(rng.randi_range(0, watch_drawers.size() - 1))
			drawer.items[drawer.items.find(null)] = Inventory.Stack.new(product, 1)
	for drawer in watch_drawers:
		if rng.randf() < DRAWER_WATCH_CHANCE:
			drawer.items[drawer.items.find(null)] = _roll_watch()
	for drawer in drawers:
		var spare_slot := drawer.items.find(null)
		if spare_slot >= 0 and _roll_item_loot(Inventory.Product.CROWBAR):
			drawer.items[spare_slot] = Inventory.Stack.new(Inventory.Product.CROWBAR, 1)


func _roll_watch() -> Inventory.Stack:
	var product := Inventory.Product.DIGITAL_WATCH if rng.randf() < DIGITAL_WATCH_CHANCE else Inventory.Product.ANALOG_WATCH
	return Inventory.Stack.new(product, 1) if _roll_item_loot(product) else null


func _stock_zombie_loot(zombie: Zombie) -> void:
	if rng.randf() < ZOMBIE_WATCH_CHANCE:
		var watch := _roll_watch()
		if watch != null:
			zombie.loot.resize(Inventory.STORAGE_SIZE)
			zombie.loot[0] = watch


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE or event.keycode == KEY_ESCAPE:
			if menu.visible:
				menu.handle_escape()
			elif alarm_editor.visible:
				alarm_editor.hide()
			elif inventory.visible:
				inventory.close()
			else:
				_open_menu()
			return
	if menu.visible or alarm_editor.visible:
		return
	if event is InputEventMouseMotion:
		var local_event := make_input_local(event) as InputEventMouseMotion
		mouse_aim = not inventory.visible and VIEW_AREA.has_point(local_event.position)
	if event is InputEventMouseButton:
		var local_event := make_input_local(event) as InputEventMouseButton
		match local_event.button_index:
			MOUSE_BUTTON_LEFT:
				_mouse_button(local_event)
			MOUSE_BUTTON_RIGHT:
				if local_event.pressed and round_state == RoundState.RUNNING and inventory.visible:
					_use_pack_item(local_event.position)
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if local_event.pressed and inventory.page in [Inventory.Page.PACK, Inventory.Page.EQUIPMENT] and inventory.list_rect(Inventory.Side.PACK).has_point(local_event.position):
					inventory.scroll_pack(-2 if local_event.button_index == MOUSE_BUTTON_WHEEL_UP else 2)
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_R or (round_state != RoundState.RUNNING and event.keycode == KEY_ENTER):
			_start_fresh_run()
		elif round_state == RoundState.RUNNING:
			if event.physical_keycode == KEY_B:
				_toggle_player_page(Inventory.Page.PACK)
			elif event.physical_keycode == KEY_C:
				_toggle_player_page(Inventory.Page.CHARACTER)
			elif event.physical_keycode == KEY_I:
				_toggle_player_page(Inventory.Page.EQUIPMENT)
			elif event.physical_keycode == KEY_E:
				_interact()
			elif event.physical_keycode == KEY_F and not inventory.visible:
				_toggle_sleep()
			elif event.physical_keycode == KEY_SPACE and not inventory.visible:
				_attack(player_facing)


func _mouse_button(event: InputEventMouseButton) -> void:
	var mouse := event.position
	if event.pressed and round_state != RoundState.RUNNING and END_BUTTON.has_point(mouse):
		_start_fresh_run()
	elif round_state == RoundState.RUNNING:
		if event.pressed and Inventory.PACK_BUTTON.has_point(mouse):
			_toggle_player_page(Inventory.Page.PACK)
		elif event.pressed and Inventory.EQUIPMENT_BUTTON.has_point(mouse):
			_toggle_player_page(Inventory.Page.EQUIPMENT)
		elif event.pressed and Inventory.CHARACTER_BUTTON.has_point(mouse):
			_toggle_player_page(Inventory.Page.CHARACTER)
		elif inventory.visible:
			if event.pressed:
				if Inventory.CLOSE_BUTTON.has_point(mouse):
					inventory.close()
				elif inventory.page == Inventory.Page.EQUIPMENT and inventory.has_watch(true) and Inventory.ALARM_BUTTON.has_point(mouse):
					_open_alarm_editor()
				else:
					inventory.start_drag(mouse)
			else:
				match inventory.drop(mouse):
					Inventory.Drop.TOO_HEAVY:
						_show_notice("Эта стопка не помещается по весу.", 2.4)
					Inventory.Drop.PARTIAL:
						_show_notice("Часть стопки осталась в контейнере.", 2.4)
		elif event.pressed and VIEW_AREA.has_point(mouse):
			mouse_aim = true
			_attack(_standing_position().direction_to(_to_world(mouse)))


func _toggle_player_page(page: int) -> void:
	if sleep_until >= 0.0:
		_wake_up()
	mouse_aim = false
	inventory.toggle(page)


func _use_pack_item(position: Vector2) -> void:
	if inventory.drag_side != Inventory.Side.NONE:
		return
	var index := inventory.slot_at(Inventory.Side.PACK, position)
	if index < 0:
		return
	var product := inventory.pack[index].product
	if product == Inventory.Product.CROWBAR:
		if integrity > 0:
			_show_notice("Запасная монтировка заменяет сломанную.", 2.0)
			return
		inventory.take_one_from_pack(index)
		integrity = MAX_INTEGRITY
		_show_notice("Запасная монтировка взята в руки.", 2.0)
		return
	if not Inventory.is_food(product):
		return
	inventory.take_one_from_pack(index)
	var food := Inventory.item(product)
	hunger = maxf(0.0, hunger - float(food.food))
	thirst = maxf(0.0, thirst - float(food.water))
	if food.drink:
		game_audio.play_at("consume", player_position, "Master", 1.0, -7.0)
	var action := "Выпито" if food.drink else "Съедено"
	_show_notice("%s · %s" % [action, food.name], 2.0)


func _physics_process(delta: float) -> void:
	if menu.visible:
		return
	if round_state != RoundState.RUNNING:
		interface.queue_redraw()
		return

	var direction := Vector2.ZERO if inventory.visible else _movement_input()
	if sleep_until >= 0.0 and direction != Vector2.ZERO:
		_stand_up()
	if sleep_until >= 0.0:
		_advance_sleep(delta)
	else:
		_simulate(delta, direction, Input.is_physical_key_pressed(KEY_SHIFT))

	if round_state == RoundState.RUNNING and SHELTER.has_point(player_position) and inventory.has_required_food():
		inventory.close()
		round_state = RoundState.ESCAPED
	autosave_left -= delta
	if autosave_left <= 0.0 or round_state != RoundState.RUNNING:
		if _save_current_run() != OK:
			_show_notice("Не удалось сохранить вылазку.", 3.0)
	nearby = _nearest_interaction()
	_update_view()


func _simulate(delta: float, direction: Vector2, wants_to_run: bool) -> void:
	attack_left = maxf(0.0, attack_left - delta)
	impact_left = maxf(0.0, impact_left - delta)
	notice_left = maxf(0.0, notice_left - delta)
	player_flash = maxf(0.0, player_flash - delta)
	_update_needs(delta)
	if round_state == RoundState.DEAD:
		world_time += delta
		return
	_advance_spawns(delta)
	world_time += delta
	_check_alarm()
	for opening in openings:
		opening.flash = maxf(0.0, opening.flash - delta)

	_move_player(direction, wants_to_run, delta)
	if resting_at == null:
		camera_origin = _camera_position()
		var aim := player_position.direction_to(_to_world(get_local_mouse_position())) if mouse_aim else direction
		if aim != Vector2.ZERO:
			player_facing = aim

	_index_zombies()
	zombie_group_left -= delta
	if zombie_group_left <= 0.0:
		_refresh_zombie_groups()
		zombie_group_left = ZOMBIE_RULES.group_refresh
	for zombie in zombies:
		if zombie.health > 0:
			_update_zombie(zombie, delta)
			if round_state == RoundState.DEAD:
				break


func _advance_sleep(delta: float) -> void:
	var remaining := minf(delta * SLEEP_SPEED, sleep_until - world_time)
	while remaining > 0.0001 and sleep_until >= 0.0 and round_state == RoundState.RUNNING:
		var step := minf(remaining, SLEEP_STEP)
		if inventory.has_watch(true) and alarm_at > world_time:
			step = minf(step, alarm_at - world_time)
		_simulate(step, Vector2.ZERO, false)
		remaining -= step
	if sleep_until >= 0.0 and sleep_until - world_time < 0.0001:
		world_time = sleep_until
		_wake_up("Наступило утро.")


func _move_player(direction: Vector2, wants_to_run: bool, delta: float) -> void:
	if direction != Vector2.ZERO:
		_stand_up()
	if stamina >= STAMINA_TO_RESUME_RUN:
		sprint_exhausted = false
	var running := wants_to_run and direction != Vector2.ZERO and not sprint_exhausted and stamina > 0.0
	var previous := player_position
	if direction != Vector2.ZERO:
		var speed := RUN_SPEED if running else WALK_SPEED
		player_position = _move(previous, direction * speed * delta, PLAYER_RADIUS)
	var moved := player_position.distance_squared_to(previous) > 0.0001
	if running and moved:
		_spend_stamina(RUN_DRAIN * delta)
	elif attack_left <= 0.0:
		var rate := WALK_RECOVERY if moved else STAND_RECOVERY
		if resting_at != null:
			rate = BED_RECOVERY if resting_at.is_bed else SOFA_RECOVERY
		stamina = minf(MAX_STAMINA, stamina + rate * delta)
	if moved:
		player_stride += delta * (19.0 if running else 13.0)
		player_step_distance += previous.distance_to(player_position)
		var interval := RUN_STEP if running else WALK_STEP
		while player_step_distance >= interval:
			player_step_distance -= interval
			game_audio.play_step(false, player_position, running)
			_emit_player_noise(player_position, GameData.number("player.run_noise" if running else "player.walk_noise"))
	else:
		player_stride = 0.0


func _spend_stamina(amount: float) -> void:
	stamina = maxf(0.0, stamina - amount)
	if stamina == 0.0:
		sprint_exhausted = true


func _update_needs(delta: float) -> void:
	hunger = minf(100.0, hunger + HUNGER_PER_SECOND * delta)
	thirst = minf(100.0, thirst + THIRST_PER_SECOND * delta)
	var critical := int(hunger >= 100.0) + int(thirst >= 100.0)
	if critical == 0:
		deprivation_damage = 0.0
		return
	deprivation_damage += GameData.number("survival.deprivation_damage") * critical * delta
	var damage := floori(deprivation_damage)
	deprivation_damage -= damage
	player_health = maxi(0, player_health - damage)
	if player_health == 0:
		death_reason = "Герой погиб от обезвоживания." if thirst >= 100.0 else "Герой погиб от голода."
		round_state = RoundState.DEAD
		_stand_up()
		inventory.close()
		alarm_editor.hide()


func _next_spawn_delay() -> float:
	var interval: float = settings.values.spawn_seconds
	var jitter: float = ZOMBIE_RULES.spawn_jitter
	return rng.randf_range(interval * (1.0 - jitter), interval * (1.0 + jitter))


func _advance_spawns(delta: float) -> void:
	spawn_left -= delta * (NIGHT_SPAWN_RATE if is_night() else 1.0)
	if spawn_left <= 0.0:
		spawn_left = _next_spawn_delay() if _spawn_zombies(int(ZOMBIE_RULES.spawn_wave)) > 0 else float(ZOMBIE_RULES.spawn_retry)


func _spawn_zombies(count: int) -> int:
	var starting_count := zombies.size()
	var loners := 0
	for i in range(count):
		loners += int(rng.randf() < float(ZOMBIE_RULES.solo_share))
	for i in range(loners):
		if not _spawn_zombie(Vector2.INF, true):
			return zombies.size() - starting_count
	while zombies.size() - starting_count < count:
		if not _spawn_zombie():
			break
		var leader := zombies.back() as Zombie
		var remaining := count - (zombies.size() - starting_count)
		var followers := mini(remaining, rng.randi_range(1, mini(4, int(ZOMBIE_RULES.group_limit) - 1)))
		for i in range(followers):
			if not _spawn_zombie(leader.position):
				break
			var member := zombies.back() as Zombie
			_join_zombie_group(leader, member)
	return zombies.size() - starting_count


func _spawn_zombie(near_position := Vector2.INF, solitary := false) -> bool:
	var bounds := PLAY_AREA.grow(-ZOMBIE_RADIUS)
	var spawn_spacing: float = ZOMBIE_RULES.spawn_spacing
	for attempt in range(int(ZOMBIE_RULES.spawn_attempts)):
		var position := Vector2(rng.randf_range(bounds.position.x, bounds.end.x), rng.randf_range(bounds.position.y, bounds.end.y))
		if near_position != Vector2.INF:
			var offset := _zombie_random_range(26.0, minf(90.0, ZOMBIE_RULES.group_join_distance))
			position = near_position + Vector2.from_angle(rng.randf_range(0.0, TAU)) * offset
			if not bounds.has_point(position) or not _clear_path(near_position, position):
				continue
		if position.distance_squared_to(player_position) < MIN_SPAWN_DISTANCE * MIN_SPAWN_DISTANCE:
			continue
		if SHELTER.grow(ZOMBIE_RULES.shelter_margin).has_point(position) or not _can_stand(position, ZOMBIE_RADIUS):
			continue
		if _inside_house(position):
			continue
		if zombies.any(func(zombie: Zombie) -> bool: return zombie.health > 0 and zombie.position.distance_squared_to(position) < spawn_spacing * spawn_spacing):
			continue
		var speed := _zombie_random_range(ZOMBIE_RULES.speed_min, ZOMBIE_RULES.speed_max)
		var zombie := Zombie.new(position, speed, _roll_combat_stat(ZOMBIE_HEALTH, ZOMBIE_RULES.health_deviation))
		zombie.facing = Vector2.from_angle(rng.randf_range(0.0, TAU))
		zombie.roams_alone = solitary
		zombie.voice_left = rng.randf_range(1.0, float(ZOMBIE_RULES.moan_max))
		zombies.append(zombie)
		return true
	return false


func _zombie_random_range(low: float, high: float) -> float:
	return rng.randf_range(minf(low, high), maxf(low, high))


func _roll_combat_stat(mean: int, deviation_percent: float) -> int:
	if deviation_percent == 0.0:
		return mean
	return maxi(1, roundi(rng.randfn(float(mean), mean * deviation_percent / 100.0)))


func _inside_house(position: Vector2) -> bool:
	for house in house_bounds:
		if house.has_point(position):
			return true
	return false


func _join_zombie_group(leader: Zombie, member: Zombie) -> void:
	if leader.group_id == 0:
		leader.group_id = next_zombie_group
		next_zombie_group += 1
		zombie_group_leaders[leader.group_id] = leader
	member.group_id = leader.group_id
	var radius := maxf(ZOMBIE_RULES.spacing, 22.0)
	member.group_offset = Vector2.from_angle(rng.randf_range(0.0, TAU)) * rng.randf_range(radius * 1.2, radius * 2.6)
	member.repath = 0.0


func _index_zombies() -> void:
	zombie_buckets.clear()
	for zombie in zombies:
		if zombie.health > 0:
			var cell := Vector2i((zombie.position / ZOMBIE_BUCKET_SIZE).floor())
			if not zombie_buckets.has(cell):
				zombie_buckets[cell] = []
			zombie_buckets[cell].append(zombie)


func _zombies_near(position: Vector2, radius: float) -> Array[Zombie]:
	var found: Array[Zombie] = []
	var first := Vector2i(((position - Vector2.ONE * radius) / ZOMBIE_BUCKET_SIZE).floor())
	var last := Vector2i(((position + Vector2.ONE * radius) / ZOMBIE_BUCKET_SIZE).floor())
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			for zombie: Zombie in zombie_buckets.get(Vector2i(x, y), []):
				if zombie.health > 0 and zombie.position.distance_squared_to(position) < radius * radius:
					found.append(zombie)
	return found


func _rebuild_zombie_group_leaders() -> Dictionary:
	var previous := zombie_group_leaders
	zombie_group_leaders = {}
	var groups := {}
	for zombie in zombies:
		if zombie.health > 0 and zombie.group_id > 0:
			if not zombie_group_leaders.has(zombie.group_id):
				var leader := previous.get(zombie.group_id) as Zombie
				zombie_group_leaders[zombie.group_id] = leader if leader != null and leader.health > 0 else zombie
			groups[zombie.group_id] = groups.get(zombie.group_id, 0) + 1
	return groups


func _refresh_zombie_groups() -> void:
	var groups := _rebuild_zombie_group_leaders()
	for zombie in zombies:
		if zombie.health <= 0 or zombie.roams_alone or zombie.alert > 0.0 or zombie.group_id != 0:
			continue
		for other in _zombies_near(zombie.position, ZOMBIE_RULES.group_join_distance):
			if other == zombie or other.roams_alone or other.alert > 0.0 or groups.get(other.group_id, 0) >= int(ZOMBIE_RULES.group_limit):
				continue
			if not _clear_path(zombie.position, other.position):
				continue
			_join_zombie_group(other, zombie)
			groups[zombie.group_id] = groups.get(zombie.group_id, 1) + 1
			break


func _wander_zombie_goal(zombie: Zombie, leader: Zombie, delta: float) -> Vector2:
	if leader != null:
		var formation := leader.position + zombie.group_offset
		return formation if _can_stand(formation, ZOMBIE_RADIUS) else leader.position
	zombie.wander_left -= delta
	if zombie.wander_left <= 0.0 or zombie.position.distance_squared_to(zombie.wander_target) < 122.0:
		var bounds := PLAY_AREA.grow(-ZOMBIE_RADIUS)
		var radius: float = ZOMBIE_RULES.wander_distance
		zombie.wander_left = rng.randf_range(7.0, 13.0)
		zombie.wander_target = zombie.position
		zombie.repath = 0.0
		for i in range(12):
			var point := zombie.position + Vector2.from_angle(rng.randf_range(0.0, TAU)) * rng.randf_range(radius * 0.35, radius)
			if bounds.has_point(point) and not SHELTER.grow(24.0).has_point(point) and not _inside_house(point) and _can_stand(point, ZOMBIE_RADIUS):
				zombie.wander_target = point
				break
	return zombie.wander_target


func _update_zombie_voice(zombie: Zombie, delta: float, pursuing: bool) -> void:
	if zombie.growling != pursuing:
		zombie.growling = pursuing
		zombie.voice_left = rng.randf_range(0.16, 0.7) if pursuing else _zombie_random_range(ZOMBIE_RULES.moan_min, ZOMBIE_RULES.moan_max)
	zombie.voice_left -= delta
	if zombie.voice_left <= 0.0:
		game_audio.play_zombie_voice(zombie.position, pursuing)
		if pursuing:
			zombie.voice_left = _zombie_random_range(ZOMBIE_RULES.growl_min, ZOMBIE_RULES.growl_max)
		else:
			zombie.voice_left = _zombie_random_range(ZOMBIE_RULES.moan_min, ZOMBIE_RULES.moan_max)


func _movement_input() -> Vector2:
	var left := Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)
	var right := Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)
	var up := Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)
	var down := Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)
	return Vector2(int(right) - int(left), int(down) - int(up)).normalized()


func _interact() -> void:
	if inventory.visible:
		inventory.close()
		return
	if resting_at != null:
		_stand_up()
		return
	nearby = _nearest_interaction()
	if nearby is KitchenStorage:
		mouse_aim = false
		inventory.open(nearby.title, nearby.items)
	elif nearby is Zombie:
		mouse_aim = false
		inventory.open("Тело зомби", nearby.loot)
	elif nearby is Opening:
		_use_opening(nearby)
	elif nearby is RestPlace:
		_start_rest(nearby)
	elif nearby is Sink:
		_drink_water(nearby)


func _drink_water(sink: Sink) -> void:
	if thirst <= 0.0:
		_show_notice("Жажды нет.", 1.2)
		return
	thirst = maxf(0.0, thirst - GameData.number("survival.sink_water"))
	game_audio.play_at("water", sink.rect.get_center(), "Master", 1.0, -10.0)
	_emit_player_noise(sink.rect.get_center(), GameData.number("survival.sink_noise"))
	_show_notice("Ты напился из раковины.", 1.7)


func _start_rest(place: RestPlace) -> void:
	var contact := _nearest_point(place.rect, player_position)
	var exit_point := contact + contact.direction_to(player_position) * (PLAYER_RADIUS + 5.0)
	rest_exit_position = exit_point if _can_stand(exit_point, PLAYER_RADIUS) else player_position
	resting_at = place
	player_position = place.rect.get_center()
	player_stride = 0.0
	mouse_aim = false
	notice_left = 0.0
	_update_view()


func _standing_position() -> Vector2:
	return rest_exit_position if resting_at != null else player_position


func _stand_up() -> void:
	if resting_at != null:
		sleep_until = -1.0
		player_position = rest_exit_position
		resting_at = null


func _toggle_sleep() -> void:
	if sleep_until >= 0.0:
		_wake_up()
	elif resting_at != null and resting_at.is_bed:
		var midnight := floorf(world_time / DAY_DURATION) * DAY_DURATION
		sleep_until = midnight + MORNING_HOUR * HOUR_DURATION
		if sleep_until <= world_time:
			sleep_until += DAY_DURATION
		notice_left = 0.0


func _wake_up(message := "Ты проснулся.") -> void:
	sleep_until = -1.0
	_show_notice(message, 2.4)


func _hour_of_day() -> float:
	return fposmod(world_time, DAY_DURATION) / HOUR_DURATION


func is_night() -> bool:
	var hour := _hour_of_day()
	return hour >= NIGHT_HOUR or hour < MORNING_HOUR


func night_darkness() -> float:
	var hour := _hour_of_day()
	var twilight := GameData.number("night.twilight")
	return maxf(1.0 - smoothstep(MORNING_HOUR - twilight, MORNING_HOUR, hour), smoothstep(NIGHT_HOUR - twilight, NIGHT_HOUR, hour))


func clock_label(include_day := true) -> String:
	var minute := floori(fposmod(world_time, DAY_DURATION) * 1440.0 / DAY_DURATION)
	var time := _minute_label(minute)
	if not include_day:
		return time
	var day := floori(world_time / DAY_DURATION) + 1
	return "День %d  ·  %s" % [day, time]


func watch_readout() -> String:
	if not inventory.has_watch():
		return ""
	var time := clock_label(false)
	if inventory.has_watch(true):
		var date := calendar_date()
		var date_label := "%02d.%02d.%04d" % [date.day, date.month, date.year]
		return "%s  ·  %s  ·  %+d °C" % [time, date_label, _outdoor_temperature(date.month)]
	return time


func _configured_calendar_start() -> int:
	var config: Dictionary = GameData.read("night.start_date")
	var year := int(config.year)
	var month := int(config.month)
	var day := int(config.day)
	if year >= 1 and year <= 9999 and month >= 1 and month <= MONTH_DAYS.size():
		var leap_year := year % 4 == 0 and (year % 100 != 0 or year % 400 == 0)
		var days: int = MONTH_DAYS[month - 1] + int(month == 2 and leap_year)
		if day >= 1 and day <= days:
			return Time.get_unix_time_from_datetime_dict({"year": year, "month": month, "day": day})
	return Time.get_unix_time_from_datetime_string("1992-06-01")


func restore_calendar_start(stored: Variant) -> void:
	calendar_start = DEFAULT_CALENDAR_START
	if stored is int and stored >= EARLIEST_CALENDAR_START and stored <= LATEST_CALENDAR_START and stored % CALENDAR_DAY_SECONDS == 0:
		calendar_start = stored


func calendar_date() -> Dictionary:
	var elapsed_days := floori(world_time / DAY_DURATION)
	return Time.get_date_dict_from_unix_time(mini(calendar_start + elapsed_days * CALENDAR_DAY_SECONDS, LATEST_CALENDAR_START))


func _outdoor_temperature(month: int) -> int:
	var bounds: Array = MONTHLY_TEMPERATURES[month - 1]
	var peak := GameData.number("night.temperature_peak")
	var cycle := (1.0 + cos(TAU * (_hour_of_day() - peak) / 24.0)) * 0.5
	return roundi(lerpf(float(bounds[0]), float(bounds[1]), cycle))


func _minute_label(minute: int) -> String:
	return "%02d:%02d" % [floori(minute / 60.0), minute % 60]


func _alarm_time_label() -> String:
	var minute := roundi(fposmod(alarm_at, DAY_DURATION) * 1440.0 / DAY_DURATION)
	return _minute_label(minute)


func alarm_button_label() -> String:
	return "Будильник  ·  %s" % _alarm_time_label() if alarm_at >= 0.0 else "Настроить будильник"


func _open_alarm_editor() -> void:
	inventory.cancel_drag()
	alarm_editor.open_editor(_alarm_time_label() if alarm_at >= 0.0 else clock_label(false))


func _set_alarm(minute: int) -> void:
	if not inventory.has_watch(true):
		return
	alarm_at = -1.0
	if minute >= 0 and minute < 1440:
		var midnight := floorf(world_time / DAY_DURATION) * DAY_DURATION
		alarm_at = midnight + minute * DAY_DURATION / 1440.0
		if alarm_at <= world_time:
			alarm_at += DAY_DURATION
	alarm_editor.hide()


func _check_alarm() -> void:
	if alarm_at < 0.0 or world_time < alarm_at:
		return
	var message := "Звонит будильник  ·  %s" % _alarm_time_label()
	alarm_at = -1.0
	if inventory.has_watch(true):
		game_audio.play("alarm")
		_wake_up(message)


func _nearest_interaction() -> RefCounted:
	var closest := INTERACT_RANGE
	var nearest: RefCounted
	for target in interactables:
		if target is Opening and not target.is_window and target.state == Opening.State.BROKEN:
			continue
		var contact := _nearest_point(target.rect, player_position)
		var distance := player_position.distance_to(contact)
		if distance < closest and _clear_path(player_position, contact, target.rect):
			closest = distance
			nearest = target
	for zombie in zombies:
		var distance := player_position.distance_to(zombie.position)
		if distance < closest and zombie.has_loot() and _clear_path(player_position, zombie.position):
			closest = distance
			nearest = zombie
	return nearest


func _use_opening(opening: Opening) -> void:
	if opening.is_window:
		if opening.can_climb():
			_climb_window(opening)
		elif opening.state == Opening.State.SHUT:
			var opened := rng.randf() < OPEN_CHANCE
			opening.state = Opening.State.OPEN if opened else Opening.State.JAMMED
			game_audio.play_at("door_open" if opened else "latch", opening.rect.get_center(), "Master")
			_show_notice("Окно открыто. Нажми E, чтобы перелезть." if opened else "Окно заклинило. Его можно разбить монтировкой.", 2.0)
		return
	if opening.state == Opening.State.OPEN:
		_close_door(opening)
		return
	if not opening.can_break():
		return
	if not opening.unlocked_from(player_position) and (opening.state == Opening.State.JAMMED or rng.randf() >= OPEN_CHANCE):
		opening.state = Opening.State.JAMMED
		game_audio.play_at("latch", opening.rect.get_center(), "Master")
		_show_notice("Дверь заклинило. Её можно выбить монтировкой.", 2.0)
		return
	opening.state = Opening.State.OPEN
	_update_obstacles(opening.rect)
	game_audio.play_at("door_open", opening.rect.get_center(), "Master")
	_emit_player_noise(opening.rect.get_center(), DOOR_RULES.open_noise)
	_show_notice("Дверь открыта.", 1.2)


func _close_door(door: Opening) -> void:
	if door.rect.grow(PLAYER_RADIUS).has_point(player_position) or zombies.any(
		func(zombie: Zombie) -> bool: return zombie.health > 0 and door.rect.grow(ZOMBIE_RADIUS).has_point(zombie.position)
	):
		_show_notice("Проход занят.", 1.2)
		return
	door.state = Opening.State.CLOSED
	_update_obstacles(door.rect)
	game_audio.play_at("door_close", door.rect.get_center(), "Master")
	_emit_player_noise(door.rect.get_center(), DOOR_RULES.close_noise)
	_show_notice("Дверь закрыта.", 1.2)


func _climb_window(opening: Opening) -> void:
	var landing := _window_landing(opening, player_position, PLAYER_RADIUS)
	if _can_stand(landing, PLAYER_RADIUS):
		player_facing = opening.rect.get_center().direction_to(landing)
		player_position = landing
		_update_view()
	else:
		_show_notice("За окном нет места для приземления.", 1.5)


func _window_landing(opening: Opening, origin: Vector2, radius: float) -> Vector2:
	var center := opening.rect.get_center()
	var outward := Vector2.RIGHT if opening.rect.size.y > opening.rect.size.x else Vector2.DOWN
	var side := -1.0 if (origin - center).dot(outward) > 0.0 else 1.0
	return center + outward * side * (minf(opening.rect.size.x, opening.rect.size.y) * 0.5 + radius + float(DOOR_RULES.climb_clearance))


func interaction_prompt() -> String:
	if sleep_until >= 0.0:
		return "Сон до утра   ·   F   Проснуться"
	if notice_left > 0.0:
		return notice
	if resting_at != null:
		return "F   Спать до утра   ·   E   Встать" if resting_at.is_bed else "E   Встать с дивана"
	if nearby is RestPlace:
		return "E   Лечь на кровать" if nearby.is_bed else "E   Сесть на диван"
	if nearby is KitchenStorage:
		return "E   Обыскать · %s" % nearby.title
	if nearby is Sink:
		return "E   Напиться из раковины"
	if nearby is Zombie:
		return "E   Обыскать тело зомби"
	if nearby is Opening:
		if nearby.is_window:
			match nearby.state:
				Opening.State.OPEN:
					return "E   Перелезть через окно"
				Opening.State.BROKEN:
					return "E   Перелезть через разбитое окно"
				Opening.State.JAMMED:
					return "Окно заклинило   ·   ЛКМ   Разбить"
				_:
					return "E   Попробовать открыть окно (%d%%)   ·   ЛКМ   Разбить" % roundi(OPEN_CHANCE * 100.0)
		if nearby.state == Opening.State.OPEN:
			return "E   Закрыть дверь"
		if nearby.unlocked_from(player_position):
			return "E   Открыть дверь"
		if nearby.state == Opening.State.JAMMED:
			return "Дверь заклинило   ·   ударов до пролома: %d" % ceili(float(nearby.strength) / CROWBAR_DOOR_DAMAGE)
		return "E   Попробовать открыть дверь (%d%%)   ·   ЛКМ   Выбить" % roundi(OPEN_CHANCE * 100.0)
	return ""


func _attack(direction: Vector2) -> void:
	if round_state != RoundState.RUNNING or attack_left > 0.0:
		return
	if integrity <= 0:
		_show_notice("Оружие сломано. Уходи от зомби.", 1.8)
		return
	if stamina < SWING_COST:
		_show_notice("Не хватает выносливости для удара.", 1.4)
		return

	_stand_up()
	_spend_stamina(SWING_COST)
	game_audio.play_at("swing", player_position)
	swing_direction = direction if direction != Vector2.ZERO else player_facing
	player_facing = swing_direction
	attack_left = ATTACK_TIME
	var best_distance := ATTACK_RANGE
	var struck_zombie: Zombie
	var struck_opening: Opening

	for zombie in zombies:
		var distance := player_position.distance_to(zombie.position)
		if zombie.health > 0 and distance < best_distance and _within_swing(zombie.position) and _clear_path(player_position, zombie.position):
			best_distance = distance
			struck_zombie = zombie

	for opening in openings:
		if not opening.can_break():
			continue
		var contact := _nearest_point(opening.rect, player_position)
		var distance := player_position.distance_to(contact)
		if distance < best_distance and _within_swing(contact) and _clear_path(player_position, contact, opening.rect):
			best_distance = distance
			struck_opening = opening
			struck_zombie = null

	if struck_opening != null:
		var broken := _damage_opening(struck_opening, CROWBAR_DOOR_DAMAGE)
		if broken:
			_show_notice("Окно разбито. Нажми E, чтобы перелезть." if struck_opening.is_window else "Дверь выбита. Проход открыт.", 2.1)
		var noise: float = DOOR_RULES.window_noise if struck_opening.is_window else WEAPON_RULES.door_noise
		_register_impact(_nearest_point(struck_opening.rect, player_position), noise, "")
	elif struck_zombie != null:
		var previous_health := struck_zombie.health
		var damage := _roll_combat_stat(CROWBAR_DAMAGE, WEAPON_RULES.damage_deviation)
		struck_zombie.health = maxi(0, struck_zombie.health - damage)
		if struck_zombie.health < previous_health:
			_leave_blood(struck_zombie.position, swing_direction, struck_zombie.health == 0)
		if struck_zombie.health == 0:
			_stock_zombie_loot(struck_zombie)
		struck_zombie.hit_flash = WEAPON_RULES.hit_flash
		struck_zombie.stagger_left = WEAPON_RULES.stagger
		_register_impact(struck_zombie.position, WEAPON_RULES.hit_noise)
		struck_zombie.position = _move(struck_zombie.position, swing_direction * float(WEAPON_RULES.knockback), ZOMBIE_RADIUS)


func _leave_blood(origin: Vector2, direction: Vector2, lethal: bool) -> void:
	if blood_stains.size() >= BLOOD_STAIN_LIMIT:
		blood_stains.remove_at(0)
	var size := BLOOD_STAIN_MAX_SIZE if lethal else 42.0
	blood_stains.append(Vector4(origin.x, origin.y, direction.angle(), size))


func _within_swing(target: Vector2) -> bool:
	var offset := target - player_position
	return offset.length_squared() < 1.0 or offset.normalized().dot(swing_direction) >= float(WEAPON_RULES.swing_cone)


func _damage_opening(opening: Opening, damage: int) -> bool:
	opening.strength = maxi(0, opening.strength - damage)
	opening.flash = DOOR_RULES.flash_seconds
	if opening.strength > 0:
		game_audio.play_at("impact" if opening.is_window else "wood_hit", opening.rect.get_center())
		return false
	opening.state = Opening.State.BROKEN
	if not opening.is_window:
		_update_obstacles(opening.rect)
	game_audio.play_at("glass_break" if opening.is_window else "door_break", opening.rect.get_center())
	return true


func _emit_player_noise(origin: Vector2, radius: float) -> void:
	var heard_groups := {}
	for zombie in zombies:
		if zombie.health > 0 and zombie.group_id > 0 and zombie.position.distance_squared_to(origin) < radius * radius:
			heard_groups[zombie.group_id] = true
	var destination := _standing_position()
	for zombie in zombies:
		if zombie.health > 0 and (heard_groups.has(zombie.group_id) or zombie.position.distance_squared_to(origin) < radius * radius):
			if not zombie.heard_player or zombie.target.distance_squared_to(destination) > GRID_STEP * GRID_STEP:
				zombie.repath = 0.0
			zombie.target = destination
			zombie.heard_player = true
			zombie.alert = NOISE_MEMORY


func _register_impact(contact: Vector2, noise_radius: float, sound := "impact") -> void:
	if not sound.is_empty():
		game_audio.play_at(sound, contact)
	var previous_integrity := integrity
	integrity = maxi(0, integrity - blunt_skill.wear_per_hit())
	var leveled_up := false
	if blunt_skill.level < BluntSkill.max_level():
		leveled_up = blunt_skill.record_hit()
		var saved := blunt_skill.save_progress()
		if saved != OK:
			push_warning("Failed to save blunt weapon skill: %s" % error_string(saved))
	impact_position = contact
	impact_left = WEAPON_RULES.impact_flash
	_emit_player_noise(contact, noise_radius)
	if integrity == 0:
		_show_notice("Оружие сломалось.", 3.0)
	elif leveled_up:
		_show_notice("Обращение дробящим оружием · уровень %d" % blunt_skill.level, 3.2)
	elif previous_integrity > LOW_INTEGRITY and integrity <= LOW_INTEGRITY:
		_show_notice("Оружие скоро сломается.", 2.2)


func _update_zombie(zombie: Zombie, delta: float) -> void:
	zombie.hit_flash = maxf(0.0, zombie.hit_flash - delta)
	zombie.stagger_left = maxf(0.0, zombie.stagger_left - delta)
	zombie.door_hit_left = maxf(0.0, zombie.door_hit_left - delta)
	var target_position := _standing_position()
	var distance := zombie.position.distance_to(target_position)
	var sees_player := distance < float(ZOMBIE_RULES.vision) and _clear_path(zombie.position, target_position, Rect2(), true)
	var was_alert := zombie.alert > 0.0
	if sees_player:
		zombie.target = target_position
		zombie.alert = maxf(ZOMBIE_RULES.sight_memory, zombie.alert - delta)
		if not was_alert:
			zombie.repath = 0.0
	else:
		zombie.alert = maxf(0.0, zombie.alert - delta)
	var pursuing := zombie.alert > 0.0
	_update_zombie_voice(zombie, delta, pursuing)
	if zombie.stagger_left > 0.0:
		zombie.stride = 0.0
		return
	if not pursuing:
		zombie.heard_player = false
		zombie.breach = null
		if was_alert:
			zombie.repath = 0.0
			zombie.wander_left = 0.0
		var leader := zombie_group_leaders.get(zombie.group_id) as Zombie
		if leader == zombie or (leader != null and leader.health <= 0):
			leader = null
		var goal := _wander_zombie_goal(zombie, leader, delta)
		var pace := zombie.speed if leader == null else leader.speed
		if leader != null and zombie.position.distance_squared_to(goal) > 2500.0:
			pace *= 1.25
		_walk_zombie(zombie, goal, pace * float(ZOMBIE_RULES.wander_speed), delta)
		return

	if sees_player and distance < PLAYER_RADIUS + ZOMBIE_RADIUS + float(ZOMBIE_RULES.attack_reach) and _clear_path(zombie.position, target_position):
		zombie.facing = zombie.position.direction_to(target_position)
		zombie.stride = 0.0
		if player_flash <= 0.0:
			game_audio.play_at("impact", player_position)
			_stand_up()
			var previous_health := player_health
			player_health = maxi(0, player_health - int(ZOMBIE_RULES.damage))
			if player_health < previous_health:
				_leave_blood(player_position, zombie.facing, player_health == 0)
			player_flash = ZOMBIE_RULES.attack_cooldown
			player_position = _move(player_position, zombie.facing * float(ZOMBIE_RULES.player_knockback), PLAYER_RADIUS)
			inventory.close()
			alarm_editor.hide()
			if player_health == 0:
				death_reason = "Зомби настигли тебя."
				round_state = RoundState.DEAD
		return

	_walk_zombie(zombie, zombie.target, zombie.speed, delta)


func _walk_zombie(zombie: Zombie, goal: Vector2, speed: float, delta: float) -> void:
	var next := goal
	zombie.repath -= delta
	if zombie.blocked or not _clear_path(zombie.position, goal):
		if zombie.repath <= 0.0:
			zombie.repath = ZOMBIE_RULES.repath_interval
			_plan_zombie_path(zombie, goal)
		if _try_breach(zombie):
			return
		while zombie.waypoint < zombie.path.size() and zombie.position.distance_to(zombie.path[zombie.waypoint]) < float(ZOMBIE_RULES.waypoint_radius):
			zombie.waypoint += 1
		if zombie.waypoint >= zombie.path.size():
			zombie.stride = 0.0
			zombie.blocked = false
			return
		next = zombie.path[zombie.waypoint]
	else:
		zombie.breach = null

	var direction := zombie.position.direction_to(next) if zombie.position.distance_squared_to(next) > 9.0 else Vector2.ZERO
	if direction != Vector2.ZERO:
		zombie.facing = direction
	var spacing := Vector2.ZERO
	for other in _zombies_near(zombie.position, ZOMBIE_RULES.spacing):
		if other != zombie:
			var gap := zombie.position.distance_to(other.position)
			spacing += other.position.direction_to(zombie.position) * (float(ZOMBIE_RULES.spacing) - gap) * float(ZOMBIE_RULES.spacing_force)
	var velocity := direction * speed + spacing.limit_length(speed * 0.65)
	var previous := zombie.position
	zombie.position = _move(zombie.position, velocity * delta, ZOMBIE_RADIUS)
	var moved := previous.distance_to(zombie.position)
	zombie.blocked = direction != Vector2.ZERO and moved < speed * delta * 0.15
	zombie.stride = zombie.stride + moved * 0.12 if moved > 0.05 else 0.0
	zombie.step_distance += moved
	if zombie.step_distance >= ZOMBIE_STEP:
		zombie.step_distance -= ZOMBIE_STEP
		game_audio.play_step(true, zombie.position)


func _plan_zombie_path(zombie: Zombie, goal: Vector2) -> void:
	var can_breach := zombie.alert > 0.0
	var grid := breach_navigation if can_breach else navigation
	zombie.path = grid.get_point_path(_walkable_cell(zombie.position, grid), _walkable_cell(goal, grid), true)
	zombie.waypoint = 0
	zombie.breach = null
	if not can_breach:
		return
	for i in range(1, zombie.path.size()):
		var point := zombie.path[i]
		if not navigation.is_point_solid(Vector2i((point - PLAY_AREA.position) / GRID_STEP)):
			continue
		for opening in openings:
			if (opening.is_window or opening.can_break()) and opening.rect.grow(ZOMBIE_RADIUS + 1.0).has_point(point):
				zombie.breach = opening
				zombie.path = zombie.path.slice(0, i)
				return


func _try_breach(zombie: Zombie) -> bool:
	var opening := zombie.breach
	if opening == null or not (opening.can_break() or opening.can_climb()):
		return false
	var contact := _nearest_point(opening.rect, zombie.position)
	if zombie.position.distance_to(contact) > float(ZOMBIE_RULES.door_reach) or not _clear_path(zombie.position, contact, opening.rect):
		return false
	zombie.facing = zombie.position.direction_to(contact)
	zombie.stride = 0.0
	if opening.can_climb():
		var landing := _window_landing(opening, zombie.position, ZOMBIE_RADIUS)
		if not _can_stand(landing, ZOMBIE_RADIUS):
			return false
		zombie.facing = opening.rect.get_center().direction_to(landing)
		zombie.position = landing
		zombie.stagger_left = 0.35
		zombie.repath = 0.0
		zombie.blocked = false
		zombie.breach = null
		game_audio.play_step(true, landing)
		return true
	if zombie.door_hit_left <= 0.0:
		zombie.door_hit_left = DOOR_HIT_INTERVAL
		zombie.alert = maxf(zombie.alert, ZOMBIE_RULES.sight_memory)
		_damage_opening(opening, int(ZOMBIE_RULES.door_damage))
	return true


func _update_obstacles(changed := Rect2()) -> void:
	obstacles.assign(walls + furniture + yard_objects)
	for fixture in containers:
		obstacles.append(fixture.rect)
	for place in rest_places:
		obstacles.append(place.rect)
	for sink in sinks:
		obstacles.append(sink.rect)
	if changed == Rect2():
		_initialize_navigation(breach_navigation, obstacles)
	for opening in openings:
		if opening.is_window or opening.can_break():
			obstacles.append(opening.rect)
	_index_obstacles()
	if changed == Rect2():
		_initialize_navigation(navigation, obstacles)
	else:
		var dirty := _grid_cells(changed.grow(ZOMBIE_RADIUS + 1.0), navigation.region)
		for y in range(dirty.position.y, dirty.end.y):
			for x in range(dirty.position.x, dirty.end.x):
				var cell := Vector2i(x, y)
				navigation.set_point_solid(cell, not _can_stand(navigation.get_point_position(cell), ZOMBIE_RADIUS + 1.0))
	for zombie in zombies:
		zombie.repath = 0.0


func _initialize_navigation(grid: AStarGrid2D, solids: Array[Rect2]) -> void:
	grid.clear()
	grid.region = Rect2i(Vector2i.ZERO, Vector2i(PLAY_AREA.size / GRID_STEP))
	grid.cell_size = Vector2(GRID_STEP, GRID_STEP)
	grid.offset = PLAY_AREA.position + Vector2.ONE * (GRID_STEP * 0.5)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var last := grid.region.size - Vector2i.ONE
	for x in range(last.x + 1):
		grid.set_point_solid(Vector2i(x, 0))
		grid.set_point_solid(Vector2i(x, last.y))
	for y in range(last.y + 1):
		grid.set_point_solid(Vector2i(0, y))
		grid.set_point_solid(Vector2i(last.x, y))
	var radius := ZOMBIE_RADIUS + 1.0
	for obstacle in solids:
		var area := _grid_cells(obstacle.grow(radius), grid.region)
		for y in range(area.position.y, area.end.y):
			for x in range(area.position.x, area.end.x):
				var cell := Vector2i(x, y)
				var point := grid.get_point_position(cell)
				if point.distance_squared_to(_nearest_point(obstacle, point)) < radius * radius:
					grid.set_point_solid(cell)


func _grid_cells(area: Rect2, region: Rect2i) -> Rect2i:
	var first := Vector2i(((area.position - PLAY_AREA.position) / GRID_STEP).floor())
	var last := Vector2i(((area.end - PLAY_AREA.position) / GRID_STEP).floor()) + Vector2i.ONE
	return Rect2i(first, last - first).intersection(region)


func _index_obstacles() -> void:
	obstacle_buckets.clear()
	for obstacle in obstacles:
		var area := _bucket_area(obstacle)
		for y in range(area.position.y, area.end.y):
			for x in range(area.position.x, area.end.x):
				var cell := Vector2i(x, y)
				if not obstacle_buckets.has(cell):
					obstacle_buckets[cell] = []
				obstacle_buckets[cell].append(obstacle)


func _bucket_area(bounds: Rect2) -> Rect2i:
	var first := Vector2i((bounds.position / OBSTACLE_BUCKET).floor())
	var last := Vector2i((bounds.end / OBSTACLE_BUCKET).floor()) + Vector2i.ONE
	return Rect2i(first, last - first)


func _local_obstacles(bounds: Rect2) -> Array:
	var found := []
	var area := _bucket_area(bounds)
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var cell := Vector2i(x, y)
			if obstacle_buckets.has(cell):
				found.append_array(obstacle_buckets[cell])
	return found


func _walkable_cell(position: Vector2, grid: AStarGrid2D) -> Vector2i:
	var last := grid.region.end - Vector2i.ONE
	var cell := Vector2i((position - PLAY_AREA.position) / GRID_STEP).clamp(Vector2i.ZERO, last)
	if not grid.is_point_solid(cell):
		return cell
	var nearest := cell
	var best := INF
	for y in range(-2, 3):
		for x in range(-2, 3):
			var candidate := (cell + Vector2i(x, y)).clamp(Vector2i.ZERO, last)
			if not grid.is_point_solid(candidate):
				var distance := position.distance_squared_to(grid.get_point_position(candidate))
				if distance < best:
					best = distance
					nearest = candidate
	return nearest


func _move(start: Vector2, motion: Vector2, radius: float) -> Vector2:
	var position := start
	var steps := maxi(1, ceili(motion.length() / radius))
	var step := motion / steps
	for i in range(steps):
		var horizontal := position + Vector2(step.x, 0.0)
		if _can_stand(horizontal, radius):
			position = horizontal
		var vertical := position + Vector2(0.0, step.y)
		if _can_stand(vertical, radius):
			position = vertical
	return position


func _can_stand(position: Vector2, radius: float) -> bool:
	if not PLAY_AREA.grow(-radius).has_point(position):
		return false
	for obstacle in _local_obstacles(Rect2(position - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)):
		if position.distance_squared_to(_nearest_point(obstacle, position)) < radius * radius:
			return false
	return true


func _nearest_point(rect: Rect2, point: Vector2) -> Vector2:
	return point.clamp(rect.position, rect.end)


func _clear_path(from: Vector2, to: Vector2, ignored := Rect2(), through_glass := false) -> bool:
	for rect in _local_obstacles(Rect2(from.min(to), (to - from).abs())):
		if rect == ignored or (through_glass and window_rects.has(rect)):
			continue
		var top_right := Vector2(rect.end.x, rect.position.y)
		var bottom_left := Vector2(rect.position.x, rect.end.y)
		if (rect.has_point(to)
			or Geometry2D.segment_intersects_segment(from, to, rect.position, top_right) != null
			or Geometry2D.segment_intersects_segment(from, to, top_right, rect.end) != null
			or Geometry2D.segment_intersects_segment(from, to, rect.end, bottom_left) != null
			or Geometry2D.segment_intersects_segment(from, to, bottom_left, rect.position) != null):
			return false
	return true


func _show_notice(message: String, seconds: float) -> void:
	notice = message
	notice_left = seconds

func _camera_position() -> Vector2:
	return (player_position - VIEW_AREA.size * 0.5).clamp(PLAY_AREA.position, PLAY_AREA.end - VIEW_AREA.size).round()


func _to_world(screen: Vector2) -> Vector2:
	return screen - VIEW_AREA.position + camera_origin


func _update_view() -> void:
	camera_origin = _camera_position()
	world.position = -camera_origin
	game_audio.set_listener(player_position)
	var darkness := night_darkness()
	night_shade.visible = darkness > 0.0
	if night_shade.visible:
		night_material.set_shader_parameter("darkness", darkness)
		night_material.set_shader_parameter("near_darkness", GameData.number("night.dark_near"))
		night_material.set_shader_parameter("far_darkness", GameData.number("night.dark_far"))
		night_material.set_shader_parameter("observer", (player_position - camera_origin) / VIEW_AREA.size)
	world.queue_redraw()
	interface.queue_redraw()


func _draw_world() -> void:
	art.render_world(self, world)


func _draw_interface() -> void:
	art.render_interface(self, interface)
