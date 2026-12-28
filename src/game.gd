extends Node2D

const Video = preload("res://video.gd")
const Art = preload("res://art.gd")
const Vehicles = preload("res://vehicles.gd")
var fleet := Vehicles.new()
const BluntSkill = preload("res://blunt_skill.gd")
const SewingSkill = preload("res://sewing_skill.gd")
const WoodworkingSkill = preload("res://woodworking_skill.gd")
const Weather = preload("res://weather.gd")
const Cooking = preload("res://cooking.gd")
const Lighting = preload("res://lighting.gd")
const MedicineSkill = preload("res://medicine_skill.gd")
const CookingSkill = preload("res://cooking_skill.gd")
const RunningSkill = preload("res://running_skill.gd")
const StrengthSkill = preload("res://strength_skill.gd")
const Injuries = preload("res://injuries.gd")
const Salvage = preload("res://salvage.gd")
const Inventory = preload("res://inventory.gd")
const ProfileFile = preload("res://profile_file.gd")
const Settings = preload("res://game_settings.gd")
const RunSave = preload("res://run_save.gd")
const HouseLayout = preload("res://house_layout.gd")
const Landscape = preload("res://landscape.gd")
const Clothing = preload("res://clothing.gd")

const VIEW_AREA := Rect2(0, 0, 1200, 800)
const END_BUTTON := Rect2(443, 496, 314, 46)
const CHOP_IMPACT_INTERVAL := 0.48
const CHOP_WINDUP_PHASE := 0.34
const FIXTURE_MENU_SIZE := Vector2(215, 36)
const CALENDAR_DAY_SECONDS := 86400
const EARLIEST_CALENDAR_START := -62135596800 # 0001-01-01
const LATEST_CALENDAR_START := 253402214400 # 9999-12-31
const MONTH_DAYS := [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
const PLAYER_VAULT_TIME := 0.58
const ZOMBIE_CRAWL_TIME := 1.08
const PLAYER_FENCE_VAULT_TIME := 0.64
const ZOMBIE_FENCE_CLIMB_TIME := 1.38
const FENCE_VAULT_REACH := 34.0
const ZOMBIE_FALL_TIME := 0.42
const ZOMBIE_RISE_TIME := 0.65
const STOMP_HEAD_RADIUS := 6.5
const SHOVE_CONTACT := 0.40
const SHOVE_RECOIL_TIME := 0.30
const FRONT_STREET_Y := 686.0
const FRONT_STREET_WIDTH := 86.0
enum Shop { GROCERY, HARDWARE, BOOKSTORE, VIDEO }
const SHOP_SIZE := Vector2(384, 256)
const HARDWARE_SMALL_GOODS := "Мелкие принадлежности"
const ZOMBIE_HIT_ZONES := [
	["torso", "Тело"], ["arms", "Руки"], ["legs", "Ноги"], ["neck", "Шея"], ["head", "Голова"],
]
var HOUSE := GameData.rectangle("map.house")
var HOUSE_COLUMNS := GameData.integer("map.columns")
var HOUSE_ROWS := GameData.integer("map.rows")
var BASE_LOT_SPACING := Vector2(GameData.read("map.lot_spacing")[0], GameData.read("map.lot_spacing")[1]).clamp(Vector2(100, 100), Vector2(1500, 1500))
var LOT_SPACING := (BASE_LOT_SPACING * sqrt(1.32)).round()
var SETTLEMENT_AREA := _settlement_bounds()
var PIXELS_PER_METER := GameData.number("map.pixels_per_meter")
var RURAL_SPACING := LOT_SPACING + Vector2(330, 190)
var HIGHWAY := Rect2(SETTLEMENT_AREA.end.x, FRONT_STREET_Y, 625.0 * PIXELS_PER_METER, FRONT_STREET_WIDTH)
var RURAL_SHIFT := HIGHWAY.end.x - SETTLEMENT_AREA.position.x
var RURAL_AREA := Rect2(SETTLEMENT_AREA.position + Vector2.RIGHT * RURAL_SHIFT,
	SETTLEMENT_AREA.size + (RURAL_SPACING - LOT_SPACING) * Vector2(HOUSE_COLUMNS, HOUSE_ROWS - 1))
var settlement_roads: Array[Rect2] = []
var rural_roads: Array[Rect2] = []
var landscape := Landscape.new(SETTLEMENT_AREA, PIXELS_PER_METER, RURAL_AREA, HIGHWAY)
var PLAY_AREA := landscape.bounds
var AUTOSAVE_SECONDS := GameData.number("session.autosave")
var OPEN_CHANCE := GameData.number("doors.open_chance")
var INTERACT_RANGE := GameData.number("player.interact_range")
var NEARBY_LOOT_RANGE := 2.0 * PIXELS_PER_METER
var MAX_INTEGRITY := GameData.integer("weapon.durability")
var LOW_INTEGRITY := roundi(MAX_INTEGRITY * GameData.number("weapon.low_durability") / 100.0)
var MAX_HEALTH := GameData.integer("player.health")
var PLAYER_RADIUS := GameData.number("player.radius")
var PLAYER_VISION_DEGREES := GameData.number("player.vision_degrees")
var PLAYER_VISION_EDGE := cos(deg_to_rad(PLAYER_VISION_DEGREES * 0.5))
var ZOMBIE_RADIUS := GameData.number("zombie.radius")
var ZOMBIE_HEALTH := GameData.integer("zombie.health")
var ATTACK_RANGE := GameData.number("weapon.range")
var ATTACK_TIME := GameData.number("weapon.cooldown")
var WALK_SPEED := GameData.number("player.walk_speed") * PIXELS_PER_METER / 32.0
var MAX_STAMINA := GameData.number("player.stamina")
var FENCE_VAULT_COST := GameData.number("player.fence_vault_cost")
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
var CLOTHING_WEAR_PER_HIT := GameData.integer("survival.clothing_wear_per_hit")
var SEWING_RULES := GameData.section("sewing")
var WOODCUTTING_RULES := GameData.section("woodcutting")
var SADNESS_RULES := GameData.section("sadness")
var FATIGUE_RULES := GameData.section("fatigue")
var OVERLOAD_RULES := GameData.section("overload")
var LOAD_SPEED_DIVISORS := [1.0, OVERLOAD_RULES.speed_100, OVERLOAD_RULES.speed_150, OVERLOAD_RULES.speed_200]
var LOAD_WALK_DRAIN := [0.0, OVERLOAD_RULES.walk_drain_100, OVERLOAD_RULES.walk_drain_150, OVERLOAD_RULES.walk_drain_200]
var LOAD_RUN_DRAIN := [1.0, OVERLOAD_RULES.run_drain_100, OVERLOAD_RULES.run_drain_150, OVERLOAD_RULES.run_drain_200]
var LOAD_FATIGUE_MULTIPLIERS := [1.0, OVERLOAD_RULES.fatigue_100, OVERLOAD_RULES.fatigue_150, OVERLOAD_RULES.fatigue_200]
var REANIMATION_MINUTES := GameData.number("zombie.player_reanimation_minutes")
var HEALTH_RECOVERY_INTERVAL := GameData.number("survival.health_recovery_minutes")
var FED_HEALTH_RECOVERY := GameData.number("survival.health_recovery_fed")
var MILD_HUNGER_HEALTH_RECOVERY := GameData.number("survival.health_recovery_mild_hunger")
var DAY_DURATION := GameData.number("night.day_seconds")
var HOUR_DURATION := DAY_DURATION / 24.0
var MORNING_HOUR := GameData.number("night.morning_hour")
var NIGHT_HOUR := GameData.number("night.night_hour")
var START_TIME := GameData.number("night.start_hour") * HOUR_DURATION
var DEFAULT_CALENDAR_START := _configured_calendar_start()
var MONTHLY_TEMPERATURES: Array = GameData.read("night.monthly_temperatures")
var weather := Weather.new(GameData.section("weather"))
var NIGHT_SPAWN_RATE := GameData.number("night.spawn_multiplier")
var LIGHT_RULES := GameData.section("lighting")
var SLEEP_SPEED := GameData.number("night.sleep_speed")
var SLEEP_STEP := GameData.number("night.sleep_step")
var MIN_SPAWN_DISTANCE := GameData.number("zombie.spawn_distance_m") * PIXELS_PER_METER
var DRAWER_WATCH_CHANCE := GameData.number("loot.drawer_watch_chance")
var ZOMBIE_WATCH_CHANCE := GameData.number("loot.zombie_watch_chance")
var DIGITAL_WATCH_CHANCE := GameData.number("loot.digital_chance")
var WALK_STEP := GameData.number("player.walk_stride")
var RUN_STEP := GameData.number("player.run_stride")
var ZOMBIE_STEP := GameData.number("zombie.stride")
var DOOR_HIT_INTERVAL := GameData.number("zombie.door_interval")
var NOISE_MEMORY := GameData.number("zombie.noise_memory")
var WEAPON_DAMAGE := GameData.integer("weapon.damage")
var WEAPON_DOOR_DAMAGE := GameData.integer("weapon.door_damage")
var ZOMBIE_PRONE_TIME := GameData.number("unarmed.prone_seconds")
var SHOVE_FALL_CHANCE := GameData.number("unarmed.fall_chance") / 100.0
var SHOVE_DISTANCE := GameData.number("unarmed.shove_distance")
var UNARMED_REACH := GameData.number("unarmed.reach")
var UNARMED_TIME := GameData.number("unarmed.cooldown")
var STOMP_DAMAGE := GameData.integer("unarmed.stomp_damage")
var STOMP_HEAD_DAMAGE := GameData.integer("unarmed.stomp_head_damage")
var ZOMBIE_RULES := GameData.section("zombie")
var ZOMBIE_HIT_RULES := GameData.section("zombie_hit")
var ZOMBIE_HIT_WEIGHTS := _zombie_hit_weights()
var DOOR_RULES := GameData.section("doors")
var WEAPON_RULES := GameData.section("weapon")

# Preserve the numeric value used for death in existing saves.
enum RoundState { RUNNING = 0, DEAD = 2 }
enum RayHit { UNCHECKED, NONE, TRANSPARENT, OPAQUE }

class Opening:
	enum State { SHUT, OPEN, JAMMED, BROKEN, CLOSED }
	var rect: Rect2
	var house: Rect2
	var state := State.SHUT
	var is_window: bool
	var interior := false
	var strength: int
	var flash := 0.0
	var is_garage := false
	var is_gate := false
	var curtained := false
	var garage_lift := 0.0

	func _init(bounds: Rect2, window: bool, building := Rect2(), inside := false, garage := false) -> void:
		rect = bounds
		house = building
		is_window = window
		is_garage = garage
		strength = max_strength()
		interior = inside
		if interior:
			state = State.OPEN

	func can_break() -> bool:
		return state in [State.SHUT, State.JAMMED, State.CLOSED]

	func can_climb() -> bool:
		return is_window and state in [State.OPEN, State.BROKEN]

	func max_strength() -> int:
		if is_garage:
			return GameData.integer("doors.garage_strength")
		return GameData.integer("doors.window_strength" if is_window else "doors.strength")

	func unlocked_from(position: Vector2) -> bool:
		return is_gate or interior or state == State.CLOSED or house.has_point(position)


class HighFence extends Opening:
	const DURABILITY := 1000

	func _init(edge: Rect2, remaining := DURABILITY) -> void:
		super(edge, false)
		strength = clampi(remaining, 1, DURABILITY)

	func max_strength() -> int:
		return DURABILITY


class Storage:
	const DRAWER_SIZE := Inventory.STORAGE_SIZE + 2
	var rect: Rect2
	var title: String
	var house_index: int
	var items: Array[Inventory.Stack] = []
	var freezer: Array[Inventory.Stack] = []
	var capacity: int
	var bookshelf := false
	var video_shelf := false

	func _init(bounds: Rect2, name: String, lot: int, products: Array[Inventory.Stack] = []) -> void:
		rect = bounds
		title = name
		house_index = lot
		items.assign(products)
		if is_drawer():
			items.resize(DRAWER_SIZE)
		else:
			items.resize(maxi(items.size(), DRAWER_SIZE * 2 if is_wardrobe() else Inventory.STORAGE_SIZE))
		match title:
			"Холодильник":
				capacity = GameData.integer("storage.fridge_grams")
				freezer.resize(Inventory.STORAGE_SIZE)
			"Кухонный шкаф":
				capacity = GameData.integer("storage.kitchen_grams")
			"Полка":
				capacity = GameData.integer("storage.shelf_grams")
			"Овощной прилавок", "Холодильник с мясом", "Холодильник с яйцами", "Холодильник с напитками":
				capacity = GameData.integer("storage.grocery_grams")
			"Кухонная утварь", "Столовые приборы", HARDWARE_SMALL_GOODS:
				capacity = GameData.integer("storage.shelf_grams")
			_:
				capacity = GameData.integer("storage.wardrobe_grams")

	func is_drawer() -> bool:
		return title == "Кухонный шкаф"

	func is_wardrobe() -> bool:
		return title == "Шкаф"


class Crop:
	var rect: Rect2
	var product: int
	var remaining: int
	var fruit: bool

	func _init(center: Vector2, kind: int, count: int) -> void:
		product = kind
		remaining = count
		fruit = kind in [Inventory.Product.APPLE, Inventory.Product.PEAR]
		var size := Vector2(16, 16) if fruit else Vector2(132, 38)
		rect = Rect2(center - size * 0.5, size)


class TreeTarget:
	var tree: Vector4

	func _init(standing_tree: Vector4) -> void:
		tree = standing_tree


class GroundItem:
	var position: Vector2
	var stack: Inventory.Stack

	func _init(point: Vector2, item: Inventory.Stack) -> void:
		position = point
		stack = item


class DiningTable:
	var rect: Rect2
	var row_centers := PackedVector2Array()

	func _init(center: Vector2, rows: int) -> void:
		var size := Vector2(46, 36 if rows == 1 else rows * 32)
		rect = Rect2(center - size * 0.5, size)
		for row in range(rows):
			row_centers.append(center + Vector2.DOWN * (row * 32 - (rows - 1) * 16))


class RestPlace:
	var rect: Rect2
	var is_bed: bool
	var back_at_bottom: bool
	var dining_direction := Vector2.ZERO
	var is_chair: bool

	func _init(bounds: Rect2, bed: bool, sofa_back_at_bottom := false, chair := false) -> void:
		rect = bounds
		is_bed = bed
		back_at_bottom = sofa_back_at_bottom
		is_chair = chair

	func facing() -> Vector2:
		if dining_direction != Vector2.ZERO:
			return dining_direction
		return Vector2.UP if is_bed or back_at_bottom else Vector2.DOWN


class WaterSource:
	enum Kind { SINK, TOILET, BATH }
	var rect: Rect2
	var kind: Kind

	func _init(bounds: Rect2, fixture_kind := Kind.SINK) -> void:
		rect = bounds
		kind = fixture_kind

	func source_name() -> String:
		match kind:
			Kind.TOILET: return "унитаза"
			Kind.BATH: return "ванны"
		return "раковины"


class WaterMenu:
	const ROW := 36
	const WIDTH := 380
	var source: WaterSource
	var main: Rect2
	var submenu: Rect2
	var expanded := false
	var scroll := 0
	var items: Array[Inventory.Stack]

	func _init(target: WaterSource, mouse: Vector2, inventory: Inventory) -> void:
		source = target
		items = inventory.washable_items()
		var size := Vector2(190, ROW * 2)
		main = Rect2((mouse + Vector2(5, 5)).clamp(VIEW_AREA.position, VIEW_AREA.end - size), size)
		var height := ROW * (1 + mini(Inventory.VISIBLE_ROWS, items.size()))
		var x := main.end.x if main.end.x + WIDTH <= VIEW_AREA.end.x else main.position.x - WIDTH
		submenu = Rect2(x, minf(main.position.y + ROW, VIEW_AREA.end.y - height), WIDTH, height)

	func hover(point: Vector2) -> void:
		if main.has_point(point):
			expanded = floori((point.y - main.position.y) / ROW) == 1

	func scroll_by(steps: int) -> void:
		scroll = clampi(scroll + steps, 0, maxi(0, items.size() - Inventory.VISIBLE_ROWS))


class Laundry:
	var source: WaterSource
	var queue: Array[Inventory.Stack] = []
	var total := 0
	var done := 0
	var duration := 0.0
	var elapsed := 0.0
	var next_finish := 0.0


class Climb:
	var window: Opening
	var origin: Vector2
	var takeoff: Vector2
	var landing: Vector2
	var direction: Vector2
	var duration: float
	var progress := 0.0

	func _init(opening: Opening, start: Vector2, approach: Vector2, finish: Vector2, facing: Vector2, seconds: float) -> void:
		window = opening
		origin = start
		takeoff = approach
		landing = finish
		direction = facing
		duration = seconds

	func advance(delta: float) -> bool:
		progress = minf(1.0, progress + delta / duration)
		return progress >= 1.0

	func position() -> Vector2:
		if progress < 0.27:
			return origin.lerp(takeoff, smoothstep(0.0, 0.27, progress))
		return takeoff.lerp(landing, smoothstep(0.27, 0.85, progress))


class Zombie:
	const WATCH_LOOT := 0
	const FOOTWEAR_LOOT := 1
	const SHIRT_LOOT := 2
	const JEANS_LOOT := 3
	const HEAD_LOOT := 4
	const WEARABLE_SLOTS := 5
	var top_product: int = Inventory.Product.SHIRT
	var _live_look: Clothing.Look

	var position: Vector2
	var outfit: Vector2i
	var clothing_condition: Vector2i
	var clothing_dirt: Vector3i
	var footwear := -1
	var facing := Vector2.DOWN
	var max_health: int
	var health: float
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
	var former_player := false
	var reanimate_at := -1.0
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
	var climb: Climb
	var fall_left := 0.0
	var fall_origin := Vector2.ZERO
	var fall_facing := Vector2.RIGHT
	var prone_left := 0.0
	var rise_left := 0.0
	var shove_left := 0.0
	var shove_direction := Vector2.ZERO

	func _init(start: Vector2, walk_speed: float, starting_health := 0) -> void:
		position = start
		outfit = Clothing.outfit(hash(start))
		var clothing_rng := RandomNumberGenerator.new()
		clothing_rng.seed = hash([start, 427])
		var pair := Inventory.Product.SNEAKERS if clothing_rng.randf() < 0.5 else Inventory.Product.DRESS_SHOES
		if clothing_rng.randf() * 100.0 < float(Inventory.item(pair).loot_chance):
			footwear = pair
		clothing_condition = Vector2i(clothing_rng.randi_range(1, 100), clothing_rng.randi_range(1, 100))
		var low := GameData.integer("sewing.zombie_dirt_min")
		var high := maxi(low, GameData.integer("sewing.zombie_dirt_max"))
		clothing_dirt = Vector3i(clothing_rng.randi_range(low, high), clothing_rng.randi_range(low, high), clothing_rng.randi_range(low, high))
		top_product = _roll_garment(clothing_rng, Inventory.NEW_TOPS, Inventory.Product.SHIRT)
		if clothing_rng.randf() * 100 < float(Inventory.item(Inventory.Product.BOOTS).zombie_chance):
			footwear = Inventory.Product.BOOTS
		stock_wearable_loot()
		var hat_type := _roll_garment(clothing_rng, Inventory.HATS, -1)
		if hat_type >= 0:
			var hat := Inventory.Stack.new(hat_type, 1, clothing_rng.randi_range(0, 7) * 4, clothing_rng.randi_range(1, 100))
			hat.dirt = clothing_rng.randi_range(low, high)
			loot[HEAD_LOOT] = hat
		target = start
		wander_target = start
		speed = walk_speed
		max_health = starting_health if starting_health > 0 else GameData.integer("zombie.health")
		health = max_health

	# Each slot has one roll. Normalize totals over 100 so no item is excluded.
	static func _roll_garment(random: RandomNumberGenerator, options: Array, fallback: int) -> int:
		var total := 0.0
		for product in options:
			total += float(Inventory.item(product).zombie_chance)
		var roll := random.randf() * maxf(100.0, total)
		for product in options:
			roll -= float(Inventory.item(product).zombie_chance)
			if roll < 0:
				return product
		return fallback

	func has_loot() -> bool:
		return health == 0 and fall_left <= 0.0 and loot.count(null) < loot.size()

	func add_clothing_loot() -> void:
		loot.resize(WEARABLE_SLOTS)
		loot[SHIRT_LOOT] = Inventory.Stack.new(top_product, 1, outfit.x, clothing_condition.x)
		loot[JEANS_LOOT] = Inventory.Stack.new(Inventory.Product.JEANS, 1, outfit.y, clothing_condition.y)
		loot[SHIRT_LOOT].dirt = clothing_dirt.x
		loot[JEANS_LOOT].dirt = clothing_dirt.y

	func add_footwear_loot() -> void:
		if footwear >= 0:
			loot.resize(WEARABLE_SLOTS)
			loot[FOOTWEAR_LOOT] = Inventory.Stack.new(footwear, 1)
			loot[FOOTWEAR_LOOT].dirt = clothing_dirt.z

	func stock_wearable_loot() -> void:
		add_clothing_loot()
		add_footwear_loot()

	func visible_outfit() -> Clothing.Look:
		if health > 0 and _live_look != null:
			return _live_look
		var look := Inventory.appearance(loot[SHIRT_LOOT], loot[JEANS_LOOT], loot[HEAD_LOOT], loot[FOOTWEAR_LOOT])
		if health > 0:
			_live_look = look
		return look

	func can_be_stomped() -> bool:
		return health > 0 and fall_left <= 0.0 and prone_left > 0.0

	func head_position() -> Vector2:
		return position + facing * 20.0


var rng := RandomNumberGenerator.new()
var art := Art.new()
var blunt_skill := BluntSkill.new()
var edged_skill := BluntSkill.new()
var sewing_skill := SewingSkill.new(SEWING_RULES)
var woodworking_skill := WoodworkingSkill.new(WOODCUTTING_RULES)
var running_skill := RunningSkill.new(GameData.section("running"))
var strength_skill := StrengthSkill.new(GameData.section("strength"))
var medicine_skill := MedicineSkill.new()
var cooking_skill := CookingSkill.new(GameData.section("cooking"))
var inventory := Inventory.new()
var settings := Settings.new()
var run_save := RunSave.new()
var has_session := false
var save_incompatible := false
var settings_dirty := false
var autosave_left := AUTOSAVE_SECONDS
var round_state := RoundState.RUNNING
# Save slots retain generation order even when a fixture disappears from the map.
var layout_openings: Array[Opening] = []
var layout_containers: Array[Storage] = []
var dismantled := {}
var removed_panels := PackedVector2Array()
# Recreated by replaying removed panels and gates when loading a world.
var fence_gaps: Dictionary[Rect2, bool] = {}
var openings: Array[Opening] = []
var containers: Array[Storage] = []
var kitchen_container_count := 0
var original_opening_count := 0
var residential_opening_count := 0
var residential_container_count := 0
var expanded_lots := true
var garages: Array[Rect2] = []
var shop_bounds: Array[Rect2] = []
var shop_types: Dictionary[Rect2, Shop] = {}
var book_orders: Dictionary[String, Array] = {}
var bookstore_shelves: Array[Array] = []
var televisions: Array[Video] = []
var pre_video_openings := 0
var pre_video_containers := 0
var pre_bookstore_openings := 0
var pre_bookstore_containers := 0
var garage_lots: Array[int] = []
var placing_fence := false
var build_product := -1
var breach_targets: Array[Opening] = []
var built_fences: Dictionary[Rect2, HighFence] = {}
var property_fences: Array[Rect2] = []
var climbable_fences := {}
var covered_windows := {}
var room_lights: Array[Lighting.Room] = []
var window_lights := {}
var light_switches_placed := false
var flashlight_on := false
var flashlight_drain_fraction := 0.0
var light_scan_left := 0.0
var property_walkways: Array[Rect2] = []
var garage_driveways: Array[Rect2] = []
var living_wardrobes: Array[Storage] = []
var ground_items: Array[GroundItem] = []
var dining_tables: Array[DiningTable] = []
var rest_places: Array[RestPlace] = []
var water_sources: Array[WaterSource] = []
var stoves: Array[Cooking.Stove] = []
var cook_stove: Cooking.Stove
var prep_pan: Inventory.Stack
var prep_expanded := false
var cook_recipe := 0
var cook_addition := 0
var cook_duration := 0.0
var cook_left := 0.0
var cook_cutting := false
var disinfecting := false
var interactables: Array[RefCounted] = []
var zombies: Array[Zombie] = []
const ZOMBIE_BUCKET_SIZE := 96.0
var zombie_buckets := {}
var zombie_group_leaders := {}
var next_zombie_group := 1
var zombie_group_left := 0.0
var house_offsets := PackedVector2Array()
var crops: Array[Crop] = []
var house_bounds: Array[Rect2] = []
var kitchen_floors: Array[Rect2] = []
var layout_seed := -1
var window_rects := {}
var walls: Array[Rect2] = []
var bathroom_floors: Array[Rect2] = []
var pantry_floors: Array[Rect2] = []
var yard_objects: Array[Rect2] = []
var obstacles: Array[Rect2] = []
var obstacle_buckets := {}
var sight_buckets := {}
var last_sight_origin := Vector2.INF
var navigation := AStarGrid2D.new()
var breach_navigation := AStarGrid2D.new()
var rural_navigation := AStarGrid2D.new()
var rural_breach_navigation := AStarGrid2D.new()

var player_position := Vector2.ZERO
var player_climb: Climb
var camera_origin := PLAY_AREA.position
var player_facing := Vector2.RIGHT
var injuries := Injuries.new(medicine_skill)
var player_health := MAX_HEALTH
var health_recovery_minutes := 0.0
var health_recovery_fraction := 0.0
var overload_damage_minutes := 0.0
var overload_damage_fraction := 0.0
var stamina := MAX_STAMINA
var fatigue := 0.0
var sadness_days := 0.0
var sadness := 0.0:
	set(value):
		sadness = clampf(value, 0.0, 100.0)
		if not high_sadness():
			sadness_days = 0.0
		injuries.healing_rate = action_rate()
var drift_direction := Vector2.ZERO
var drift_left := 0.0
var sprint_exhausted := false
var resting_at: RestPlace
var rest_exit_position := Vector2.ZERO
var hunger := 0.0
var thirst := 0.0
var deprivation_damage := 0.0
var death_reason := ""
var character_started_at := 0.0
var virus_started_at := -1.0
var virus_death_at := -1.0
var zombies_killed := 0
var spawn_left := 0.0
var world_time := START_TIME:
	set(value):
		world_time = value
		inventory.reading_day = value / DAY_DURATION
var calendar_start := DEFAULT_CALENDAR_START
var sleep_until := -1.0
var sleep_on_ground := false
var alarm_at := -1.0
var player_flash := 0.0
var player_stride := 0.0
var idle_seconds := 0.0
var limp := false
var drag_foot := false
var gesture := ""
var gesture_time := 0.0
var gesture_duration := 1.0
var gesture_part := -1
var gesture_direction := Vector2.ZERO
const FALL_SECONDS := 0.92
var fall_time := FALL_SECONDS
var fallen_player: Zombie
var player_step_distance := 0.0
var shoe_step_left := 0.0
var integrity := MAX_INTEGRITY
var held_product := Inventory.Product.CROWBAR
var mouse_aim := false
var attack_left := 0.0
var attack_duration := 0.0
var hit_surface := ""
var hit_position := Vector2.ZERO
var hit_broke_target := false
var swing_weapon := Inventory.Product.CROWBAR
var unarmed_left := 0.0
var unarmed_duration := 0.0
var stomping := false
var stomp_contact := Vector2.ZERO
var shove_pending := false
var shove_reach := 26.0
var swing_direction := Vector2.RIGHT
var impact_position := Vector2.ZERO
var impact_left := 0.0
var notice := ""
var notice_left := 0.0
var skill_level_notices: Array[Dictionary] = []
var action_item: Inventory.Stack
var action_side := Inventory.Side.NONE
var tear_storage: Array[Inventory.Stack] = []
var tear_from_nearby := false
var item_action := Inventory.ItemAction.TEAR
var item_action_left := 0.0
var item_action_duration := 0.0
var hammer_job: Salvage.Job
var saw_target: Inventory.Stack
var saw_side := Inventory.Side.NONE
var saw_left := 0.0
var saw_duration := 0.0
var chop_tree := Vector4.ZERO
var chop_duration := 0.0
var chop_left := 0.0
var chop_impact_left := 0.0
var chop_stroke_duration := 0.0
var tear_amount := 0
var opened_storage: Storage
var nearby: RefCounted
var water_menu: WaterMenu
var washing: Laundry:
	set(value):
		washing = value
		if value == null and is_node_ready():
			game_audio.hand_work("")
var fixture_menu_target: RefCounted
var fixture_menu_rect := Rect2()
const DESIGN_SIZE := Vector2(1200, 800)
const BLOOD_STAIN_LIMIT := 2048
const BLOOD_STAIN_MAX_SIZE := 56.0
var blood_stains := PackedVector4Array()

@onready var world: Node2D = $MapClip/World
@onready var terrain: Node2D = $MapClip/Terrain
@onready var surface: Node2D = $MapClip/Surface
@onready var player_panel: Node2D = $PlayerPanel
@onready var interface: Node2D = $Interface
@onready var minimap = $Minimap
@onready var menu: Control = $MainMenu
@onready var alarm_editor: Control = $WatchAlarm
@onready var game_audio: Node = $GameAudio
@onready var night_shade: ColorRect = $NightShade
@onready var night_material := night_shade.material as ShaderMaterial
@onready var occlusion: SubViewport = $Occlusion
@onready var sight_mask: Node2D = $Occlusion/SightMask
@onready var sight_fog: ColorRect = $SightFog


func _ready() -> void:
	inventory.register_skills(self)
	ProfileFile.migrate_legacy([Settings.SAVE_PATH, BluntSkill.SAVE_PATH, RunSave.SAVE_PATH])
	rng.randomize()
	blunt_skill.load_progress()
	settings.load_settings()
	_apply_settings()
	get_window().size_changed.connect(_refresh_render_resolution)
	get_tree().set_auto_accept_quit(false)
	terrain.draw.connect(func(): art.render_terrain(self, terrain))
	surface.draw.connect(func(): landscape.draw_ground(surface, Rect2(camera_origin, VIEW_AREA.size).grow(25), true))
	world.draw.connect(_draw_world)
	sight_mask.scale = Vector2(occlusion.size) / VIEW_AREA.size
	sight_fog.material.set_shader_parameter("coverage", occlusion.get_texture())
	sight_mask.draw.connect(_draw_sight_mask)
	player_panel.draw.connect(_draw_player_panel)
	interface.draw.connect(_draw_interface)
	menu.continue_requested.connect(_continue_game)
	menu.new_game_requested.connect(_new_game)
	menu.quit_requested.connect(_quit_game)
	menu.settings_changed.connect(_on_settings_changed)
	menu.settings_closed.connect(_save_settings)
	menu.sound_preview_requested.connect(func(): game_audio.play("click"))
	menu.sync_settings(settings.values)
	inventory.nearby_stack_removed.connect(_remove_nearby_stack)
	alarm_editor.alarm_changed.connect(_set_alarm)
	minimap.configure(landscape, house_bounds, garages, shop_bounds, settlement_roads, fleet.stations, PIXELS_PER_METER)
	_restart()
	has_session = run_save.load_run(self)
	save_incompatible = not has_session and run_save.exists()
	if not has_session and not save_incompatible:
		has_session = blunt_skill.level > 1 or blunt_skill.points > 0
	menu.show_home(has_session or save_incompatible)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		_quit_game()


func _open_menu() -> void:
	placing_fence = false
	fleet.refuel = null
	gesture = ""
	_clear_item_action()
	_stop_chopping()
	_stop_sawing()
	hammer_job = null
	washing = null
	_close_cooking()
	game_audio.stop_weather()
	game_audio.set_television(false)
	game_audio.set_engine(false, 0.0)
	player_panel.hide()
	inventory.close()
	_close_world_menu()
	minimap.close()
	alarm_editor.hide()
	mouse_aim = false
	menu.show_home(has_session or save_incompatible)
	game_audio.play("click")
	if _save_current_run() != OK:
		menu.set_status("Не удалось сохранить вылазку.")
	interface.queue_redraw()


func _continue_game() -> void:
	if save_incompatible:
		menu.set_status("Сохранение несовместимо с текущей версией игры.")
		return
	if has_session:
		game_audio.play("click")
		menu.hide()
		_update_view()


func _new_game() -> void:
	if blunt_skill.reset_progress() != OK:
		menu.set_status("Не удалось сбросить прогресс.")
		return
	for skill in inventory.skills.values():
		skill.reset()
	save_incompatible = false
	has_session = true
	_continue_game()
	_start_fresh_run()


func _start_fresh_run() -> void:
	_restart()
	if _save_current_run() != OK:
		_show_notice("Не удалось сохранить вылазку.", 3.0)


func _new_character() -> void:
	if round_state != RoundState.DEAD or fall_time < FALL_SECONDS:
		return
	if blunt_skill.reset_progress(false) != OK:
		_show_notice("Не удалось сохранить нового персонажа.", 3.0)
		return
	for skill in inventory.skills.values():
		skill.reset()
	_reset_character()
	if _save_current_run() != OK:
		_show_notice("Не удалось сохранить вылазку.", 3.0)
	_update_view()


func _save_current_run() -> Error:
	autosave_left = AUTOSAVE_SECONDS
	return run_save.save_run(self) if has_session else OK


func _quit_game() -> void:
	_clear_item_action()
	_stop_chopping()
	_stop_sawing()
	hammer_job = null
	washing = null
	_close_cooking()
	var run_error := _save_current_run()
	var settings_error := _save_settings()
	if run_error != OK or settings_error != OK:
		menu.show_home(has_session or save_incompatible)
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
	terrain.queue_redraw()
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
	minimap.reset()
	blood_stains.clear()
	ground_items.clear()
	world_time = START_TIME
	weather.wetness = 0.0
	weather.snow_cover = 0.0
	calendar_start = DEFAULT_CALENDAR_START
	spawn_left = _next_spawn_delay()
	_setup_houses(rng.randi())
	_stock_drawer_loot()
	_stock_wardrobe_supplies()
	_stock_axes()
	_stock_handsaws()
	_stock_batteries()
	_stock_hammers()
	_stock_wardrobe_medicine_and_clothes()
	_stock_books()
	_stock_leisure()
	_stock_guides()
	_stock_editions(Inventory.Product.VHS, Video.COUNT)
	_stock_stationery()
	zombies.clear()
	zombie_buckets.clear()
	zombie_group_leaders.clear()
	next_zombie_group = 1
	zombie_group_left = 0.0
	_update_obstacles()
	fleet.generate(self)
	_reset_character()
	_spawn_zombies(int(ZOMBIE_RULES.start_random), SETTLEMENT_AREA)
	_spawn_zombies(int(ZOMBIE_RULES.start_random), RURAL_AREA)
	_update_view()


func _reset_character() -> void:
	gesture = ""
	idle_seconds = 0.0
	limp = false
	drag_foot = false
	fallen_player = null
	fall_time = FALL_SECONDS
	round_state = RoundState.RUNNING
	character_started_at = world_time
	virus_started_at = -1.0
	virus_death_at = -1.0
	zombies_killed = 0
	skill_level_notices.clear()
	flashlight_on = false
	flashlight_drain_fraction = 0.0
	_clear_item_action()
	_stop_chopping()
	_stop_sawing()
	hammer_job = null
	washing = null
	_close_cooking()
	player_position = _random_house_spawn()
	player_climb = null
	player_facing = Vector2.RIGHT
	player_health = MAX_HEALTH
	injuries.clear()
	health_recovery_minutes = 0.0
	health_recovery_fraction = 0.0
	overload_damage_minutes = 0.0
	overload_damage_fraction = 0.0
	stamina = MAX_STAMINA
	fatigue = 0.0
	sadness = 0.0
	drift_left = 0.0
	drift_direction = Vector2.ZERO
	sprint_exhausted = false
	resting_at = null
	hunger = 0.0
	thirst = 0.0
	deprivation_damage = 0.0
	death_reason = ""
	sleep_until = -1.0
	sleep_on_ground = false
	alarm_at = -1.0
	alarm_editor.hide()
	player_flash = 0.0
	player_stride = 0.0
	player_step_distance = 0.0
	shoe_step_left = 0.0
	_select_hand_item(Inventory.Product.CROWBAR)
	inventory.reset()
	mouse_aim = false
	attack_left = 0.0
	hit_surface = ""
	unarmed_left = 0.0
	shove_pending = false
	impact_left = 0.0
	_show_notice("Обыщи район и найди припасы.", 4.0)
	inventory.equip_starting_clothes(rng.randi())
	inventory.equip_starting_footwear()
	nearby = _nearest_interaction()


func _random_house_spawn() -> Vector2:
	if house_bounds.is_empty():
		return SETTLEMENT_AREA.get_center()
	var start := rng.randi_range(0, house_bounds.size() - 1)
	var fallback := Vector2.INF
	for i in range(house_bounds.size()):
		var room := house_bounds[(start + i) % house_bounds.size()].grow(-30)
		for y in range(int(room.position.y), int(room.end.y), 24):
			for x in range(int(room.position.x), int(room.end.x), 24):
				var candidate := Vector2(x, y)
				if not _can_stand(candidate, PLAYER_RADIUS):
					continue
				if fallback == Vector2.INF:
					fallback = candidate
				if not zombies.any(func(zombie: Zombie) -> bool: return (zombie.health > 0 or zombie.reanimate_at >= 0) and zombie.position.distance_squared_to(candidate) < 96.0 ** 2):
					return candidate
	return fallback if fallback.is_finite() else house_bounds[start].get_center()


func _settlement_bounds() -> Rect2:
	var requested := GameData.rectangle("map.play_area")
	var far_house := Rect2(HOUSE.position + Vector2(HOUSE_COLUMNS - 1, HOUSE_ROWS - 1) * LOT_SPACING, HOUSE.size)
	var last_street := Rect2(230.0, FRONT_STREET_Y + (HOUSE_ROWS - 1) * LOT_SPACING.y, 1.0, FRONT_STREET_WIDTH + 24.0)
	var shopping_area := Rect2(Vector2(260.0, last_street.position.y + FRONT_STREET_WIDTH), Vector2(2350, SHOP_SIZE.y + 86.0))
	var bounds := requested.merge(far_house.grow(90.0)).merge(shopping_area)
	var limit := GameData.number("map.grid_step") * 600.0
	bounds.size = bounds.size.clamp(VIEW_AREA.size, Vector2.ONE * limit)
	return bounds


func _settlement_roads(spacing: Vector2, bounds: Rect2, shift: float) -> Array[Rect2]:
	var main_x := bounds.position.x if shift > 0 else 57.0
	var roads: Array[Rect2] = [Rect2(main_x, bounds.position.y, 130, bounds.size.y)]
	for row in range(HOUSE_ROWS):
		var start := main_x + 65.0 if shift > 0 else 230.0
		roads.append(Rect2(start, FRONT_STREET_Y + row * spacing.y, bounds.end.x - start, FRONT_STREET_WIDTH))
	for column in range(HOUSE_COLUMNS - 1):
		var end_y := roads[HOUSE_ROWS].end.y
		var street_x := shift + 871 + column * spacing.x
		if shift > 0:
			street_x += RURAL_SPACING.x - LOT_SPACING.x
		roads.append(Rect2(street_x, bounds.position.y, 106, end_y - bounds.position.y))
	return roads


func _setup_houses(seed_value: int, enlarge_lots := true, saved_garage_lots: Variant = null) -> void:
	layout_seed = seed_value
	expanded_lots = enlarge_lots
	var spacing := LOT_SPACING if expanded_lots else BASE_LOT_SPACING
	settlement_roads.assign(_settlement_roads(spacing, SETTLEMENT_AREA, 0.0))
	rural_roads.assign(_settlement_roads(RURAL_SPACING, RURAL_AREA, RURAL_SHIFT))
	settlement_roads.append_array(rural_roads)
	settlement_roads.append(HIGHWAY)
	crops.clear()
	_close_world_menu()
	landscape.populate(seed_value)
	var layout_rng := RandomNumberGenerator.new()
	layout_rng.seed = seed_value
	walls.clear()
	bathroom_floors.clear()
	pantry_floors.clear()
	dismantled.clear()
	removed_panels.clear()
	fence_gaps.clear()
	openings.clear()
	containers.clear()
	garages.clear()
	shop_bounds.clear()
	shop_types.clear()
	televisions.clear()
	garage_lots.clear()
	placing_fence = false
	built_fences.clear()
	property_fences.clear()
	climbable_fences.clear()
	covered_windows.clear()
	room_lights.clear()
	window_lights.clear()
	light_switches_placed = false
	light_scan_left = 0.0
	property_walkways.clear()
	garage_driveways.clear()
	living_wardrobes.clear()
	dining_tables.clear()
	rest_places.clear()
	water_sources.clear()
	stoves.clear()
	interactables.clear()
	house_offsets.clear()
	house_bounds.clear()
	kitchen_floors.clear()
	window_rects.clear()
	yard_objects.clear()
	var room_plans: Array[Dictionary] = []
	var house_entries: Array[Array] = []
	for row_index in range(HOUSE_ROWS * 2):
		var rural := row_index >= HOUSE_ROWS
		var row := row_index % HOUSE_ROWS
		var district := RURAL_AREA if rural else SETTLEMENT_AREA
		for column in range(HOUSE_COLUMNS):
			var offset := Vector2(column, row) * (RURAL_SPACING if rural else spacing)
			if rural:
				offset.x += RURAL_SHIFT
			var slot := Rect2(HOUSE.position + offset, HOUSE.size)
			if district.encloses(slot):
				var plan := _legacy_house(offset, slot) if seed_value == -1 else HouseLayout.generate(slot, layout_rng)
				house_offsets.append(offset)
				_add_house(plan, (row + column) % 2 == 1)
				room_plans.append(plan.rooms)
				house_entries.append([plan.doors[0], plan.doors[2]])
	original_opening_count = openings.size()
	kitchen_container_count = containers.size()
	for i in range(room_plans.size()):
		_add_house_rooms(room_plans[i], i)
	# Append dining chairs after existing seats to preserve saved rest indices.
	for i in range(house_bounds.size()):
		_add_dining_set(kitchen_floors[i], house_bounds[i], room_plans[i].pantry_floor.has_area())
	residential_opening_count = openings.size()
	residential_container_count = containers.size()
	var garage_rng := RandomNumberGenerator.new()
	garage_rng.seed = hash([seed_value, 7061])
	if saved_garage_lots is Array:
		garage_lots.assign(saved_garage_lots)
	else:
		for district in [SETTLEMENT_AREA, RURAL_AREA]:
			var lots := []
			for i in range(house_bounds.size()):
				if district.has_point(house_bounds[i].position):
					lots.append(i)
			var count := roundi(lots.size() * GameData.number("map.garage_chance") / 100.0)
			for _i in range(count):
				garage_lots.append(lots.pop_at(garage_rng.randi_range(0, lots.size() - 1)))
		garage_lots.sort()
	var garage_doors := {}
	for i in garage_lots:
		if i < house_bounds.size():
			garage_rng.seed = hash([seed_value, i, 70])
			var lot := _property_bounds(i, spacing)
			var garage := HouseLayout.garage(house_bounds[i], expanded_lots, garage_rng.randi_range(1, 3), lot.position.x + HouseLayout.GARAGE_SIDE_CLEARANCE)
			_add_garage(garage, i)
			garage_doors[i] = garage.door
	for i in range(house_bounds.size()):
		var lot := _property_bounds(i, spacing)
		var rural := RURAL_AREA.has_point(house_bounds[i].position)
		var roads := rural_roads if rural else settlement_roads
		var row := roundi(house_offsets[i].y / (RURAL_SPACING.y if rural else spacing.y))
		if rural:
			_plant_garden(lot, house_bounds[i], layout_rng)
		var entries: Array[Rect2] = []
		entries.assign(house_entries[i])
		var access := HouseLayout.property_access(lot, house_bounds[i], entries, garage_doors.get(i, Rect2()), roads[1 + row].position.y)
		property_fences.append_array(access.fences)
		for fence: Rect2 in access.fences:
			climbable_fences[fence] = true
		property_walkways.append_array(access.paths)
		for gate_rect: Rect2 in access.gates:
			var gate := Opening.new(gate_rect, false, lot)
			gate.is_gate = true
			climbable_fences[gate_rect] = true
			openings.append(gate)
		if access.driveway.has_area():
			garage_driveways.append(access.driveway)
	yard_objects = yard_objects.filter(func(rect: Rect2) -> bool:
		return not property_walkways.any(func(path: Rect2) -> bool: return rect.intersects(path))
	)
	var reserved: Array[Rect2] = []
	reserved.assign(house_bounds + garages + yard_objects + property_walkways + garage_driveways)
	for crop in crops:
		reserved.append(crop.rect.grow(44 if crop.fruit else 12))
	for i in range(house_bounds.size()):
		var lot := _property_bounds(i, spacing)
		landscape.plant_yard(lot, reserved, RURAL_AREA.has_point(house_bounds[i].position))
	fleet.stations.clear()
	fleet.pumps.clear()
	_add_shops(settlement_roads[HOUSE_ROWS].end.y)
	_add_shops(rural_roads[HOUSE_ROWS].end.y, RURAL_SHIFT)
	# Append the new stores last so existing saves retain their fixture indices.
	pre_bookstore_openings = openings.size()
	pre_bookstore_containers = containers.size()
	# Both stores and the homes draw from the same permutation for each subject.
	book_orders.clear()
	bookstore_shelves.clear()
	for key in inventory.skills:
		var volumes := range(1, Inventory.SkillLevels.VOLUMES + 1)
		for i in range(volumes.size() - 1, 0, -1):
			var j := layout_rng.randi_range(0, i)
			var swap: int = volumes[i]
			volumes[i] = volumes[j]
			volumes[j] = swap
		book_orders[key] = volumes
	for station in fleet.stations:
		_add_bookstore(Vector2(station.end.x + 66, station.position.y + 42))
	pre_video_openings = openings.size()
	pre_video_containers = containers.size()
	for station in fleet.stations:
		_add_retail_shelves(Vector2(station.end.x + SHOP_SIZE.x + 132, station.position.y + 42), Shop.VIDEO)
	layout_openings.assign(openings)
	layout_containers.assign(containers)
	_link_room_windows()
	interactables.append_array(openings)
	interactables.append_array(containers)
	interactables.append_array(televisions)
	interactables.append_array(dining_tables)
	interactables.append_array(rest_places)
	interactables.append_array(water_sources)
	interactables.append_array(stoves)
	interactables.append_array(room_lights)
	interactables.append_array(crops)


func _plant_garden(lot: Rect2, house: Rect2, random: RandomNumberGenerator) -> void:
	const P := Inventory.Product
	var vegetables := [P.POTATO, P.CABBAGE, P.CARROT, P.TOMATO, P.CUCUMBER]
	var x := house.end.x + random.randf_range(170.0, 223.0)
	if x + 130 > lot.end.x:
		return
	for i in range(random.randi_range(2, 4)):
		var kind: int = vegetables.pop_at(random.randi_range(0, vegetables.size() - 1))
		crops.append(Crop.new(Vector2(x, house.position.y + 42 + i * 69), kind, random.randi_range(2, 5)))
	for i in range(random.randi_range(1, 2)):
		var kind := P.APPLE if random.randf() < 0.5 else P.PEAR
		var fruit := Inventory.item(kind)
		var tree := Vector2(x - 68 + i * 140, house.position.y + random.randf_range(340, 382))
		var count := random.randi_range(mini(fruit.loot_min, fruit.loot_max), maxi(fruit.loot_min, fruit.loot_max))
		crops.append(Crop.new(tree, kind, count))


func _add_shop_building(origin: Vector2, kind: Shop) -> void:
	var street_edge := origin.y - 42.0
	var layout := HouseLayout.shop(origin, SHOP_SIZE)
	shop_bounds.append(layout.bounds)
	shop_types[layout.bounds] = kind
	walls.append_array(layout.walls)
	var door := Opening.new(layout.door, false, layout.bounds)
	door.state = Opening.State.CLOSED
	openings.append(door)
	for window: Rect2 in layout.windows:
		openings.append(Opening.new(window, true, layout.bounds))
		window_rects[window] = true
	var entry: Rect2 = layout.door
	property_walkways.append(Rect2(entry.position.x, street_edge, entry.size.x, origin.y - street_edge + 1.0))


func _add_retail_shelves(origin: Vector2, kind: Shop) -> Array[Storage]:
	_add_shop_building(origin, kind)
	# Keep the front middle bay clear for the entrance.
	var shelves: Array[Storage] = []
	for bay in [0, 2, 3, 4, 5, 6, 7, 8]:
		var at := origin + Vector2(19 + (bay % 3) * 126, 54 + floori(bay / 3.0) * 74)
		var shelf := Storage.new(Rect2(at, Vector2(94, 34)), "Книжный стеллаж", -1)
		shelf.bookshelf = kind == Shop.BOOKSTORE
		shelf.video_shelf = kind == Shop.VIDEO
		if shelf.video_shelf:
			shelf.title = "Видеокассеты VHS"
		else:
			shelf.items.clear()
		shelf.capacity = GameData.integer("storage.shelf_grams")
		shelves.append(shelf)
		containers.append(shelf)
	return shelves


func _add_bookstore(origin: Vector2) -> void:
	var shelves := _add_retail_shelves(origin, Shop.BOOKSTORE)
	var start := bookstore_shelves.size() * 2
	bookstore_shelves.append(shelves)
	var index := 0
	for key in inventory.skills:
		var shelf := shelves[index % shelves.size()]
		if index < shelves.size():
			shelf.title = "Книги · " + Inventory.SkillLevels.title(key)
		else:
			shelf.title = "Книжный стеллаж"
		for volume in book_orders[key].slice(start, start + 2):
			shelf.items.append(Inventory.book(key, volume))
		index += 1
	for shelf in shelves:
		shelf.items.resize(maxi(shelf.items.size(), Inventory.STORAGE_SIZE))


func _add_shops(street_edge: float, shift := 0.0) -> void:
	var grocery := Vector2(shift + 300, street_edge + 42.0)
	var hardware := grocery + Vector2(450, 0)
	fleet.add_station(Vector2(hardware.x + SHOP_SIZE.x + 66, street_edge))
	_add_shop_building(grocery, Shop.GROCERY)
	_add_shop_building(hardware, Shop.HARDWARE)
	const P := Inventory.Product
	_add_shop_fixture(grocery, Rect2(25, 82, 82, 42), "Овощной прилавок", [P.POTATO, P.CABBAGE])
	_add_shop_fixture(grocery, Rect2(148, 82, 82, 42), "Овощной прилавок", [P.CARROT])
	_add_shop_fixture(grocery, Rect2(271, 82, 82, 42), "Овощной прилавок", [P.TOMATO, P.CUCUMBER])
	_add_shop_fixture(grocery, Rect2(24, 199, 99, 38), "Холодильник с мясом", [P.CHICKEN, P.BEEF, P.PORK])
	_add_shop_fixture(grocery, Rect2(142, 199, 99, 38), "Холодильник с яйцами", [P.EGGS])
	_add_shop_fixture(grocery, Rect2(259, 199, 99, 38), "Холодильник с напитками", [P.SODA, P.BEER, P.WINE])
	_add_shop_fixture(hardware, Rect2(25, 109, 82, 44), HARDWARE_SMALL_GOODS, [P.BOTTLE_OPENER, P.CORKSCREW])
	_add_shop_fixture(hardware, Rect2(148, 109, 82, 44), "Кухонная утварь", [P.POT, P.PAN])
	_add_shop_fixture(hardware, Rect2(271, 109, 82, 44), "Столовые приборы", [P.KNIFE, P.SPOON, P.FORK])


func _add_shop_fixture(origin: Vector2, local: Rect2, title: String, products: Array) -> void:
	local.position += origin
	var items: Array[Inventory.Stack] = []
	var fixture := Storage.new(local, title, -1)
	var grams_left := fixture.capacity
	for product: int in products:
		if not _roll_item_loot(product):
			continue
		var stack := Inventory.Stack.new(product, 1)
		var grams := Inventory.unit_weight(stack)
		if grams <= grams_left:
			items.append(stack)
			grams_left -= grams
	if not items.is_empty() and Inventory.is_food(items[0].product):
		_fill_grocery_shelf(items, grams_left)
	for i in range(items.size()):
		fixture.items[i] = items[i]
	containers.append(fixture)


func _fill_grocery_shelf(items: Array[Inventory.Stack], free_grams: int) -> void:
	# One of each successful loot roll is already reserved. Split a random
	# additional weight between products without favouring the first stack.
	if items.size() == 1:
		var extra := floori(float(free_grams) / Inventory.unit_weight(items[0]))
		items[0].quantity += rng.randi_range(0, extra)
		return
	var budget := rng.randi_range(0, free_grams)
	var shares := PackedFloat64Array()
	var total := 0.0
	for _i in range(items.size()):
		var share := rng.randf_range(0.05, 1.0)
		shares.append(share)
		total += share
	var remaining := budget
	var lightest := items[0]
	for i in range(items.size()):
		var grams := Inventory.unit_weight(items[i])
		if grams < Inventory.unit_weight(lightest):
			lightest = items[i]
		var count := floori(budget * shares[i] / total / grams)
		items[i].quantity += count
		remaining -= count * grams
	# Use leftover grams from rounding to whole units.
	lightest.quantity += floori(float(remaining) / Inventory.unit_weight(lightest))


func _property_bounds(index: int, spacing: Vector2) -> Rect2:
	var offset := house_offsets[index]
	var rural := RURAL_AREA.has_point(house_bounds[index].position)
	var roads := rural_roads if rural else settlement_roads
	var district := RURAL_AREA if rural else SETTLEMENT_AREA
	if rural:
		offset.x -= RURAL_SHIFT
		spacing = RURAL_SPACING
	var row := roundi(offset.y / spacing.y)
	var column := roundi(offset.x / spacing.x)
	var side_street := 1 + HOUSE_ROWS + column
	var west := roads[side_street - 1].end.x if column > 0 else roads[0].end.x
	var east := roads[side_street].position.x if column < HOUSE_COLUMNS - 1 else district.end.x
	var north := roads[row].end.y if row > 0 else district.position.y
	var south := roads[row + 1].position.y
	var top := north + 12.0 if rural else maxf(north + 12.0, (HOUSE.position + offset).y - 62.0)
	return Rect2(west + 8.0, top, east - west - 20.0, south - 12.0 - top)


func _add_garage(plan: Dictionary, house_index: int) -> void:
	garages.append(plan.bounds)
	room_lights.append(Lighting.Room.new(plan.bounds.grow(-HouseLayout.WALL), plan.door, "Гараж"))
	walls.append_array(plan.walls)
	openings.append(Opening.new(plan.door, false, plan.bounds, false, true))
	openings.append(Opening.new(plan.window, true, plan.bounds))
	window_rects[plan.window] = true
	for shelf: Rect2 in plan.shelves:
		containers.append(Storage.new(shelf, "Полка", house_index))


func _legacy_house(offset: Vector2, house: Rect2) -> Dictionary:
	var plan := {
		"house": house,
		"kitchen": Rect2(house.position + Vector2(235, 14), house.size - Vector2(249, 28)),
		"living": Rect2(house.position + Vector2(14, 14), Vector2(207, house.size.y - 28)),
	}
	for field in ["walls", "doors", "windows", "yard", "storage"]:
		var entries := GameData.rectangles("house." + field)
		for i in range(entries.size()):
			entries[i].position += offset
		plan[field] = entries
	for field in ["sink", "sofa", "bed"]:
		var rect := GameData.rectangle("house." + field)
		rect.position += offset
		plan[field] = rect
	plan.sofa = Rect2(house.position + Vector2(14, 46), Vector2(78, 38))
	plan.rooms = HouseLayout.service_rooms(house, 221.0, false)
	return plan


func _add_dining_set(kitchen: Rect2, house: Rect2, has_pantry: bool) -> void:
	var mirrored := kitchen.get_center().x < house.get_center().x
	var offset := clampf(kitchen.size.x - 82.0, 80.0, 96.0)
	var center := Vector2(kitchen.end.x - offset if mirrored else kitchen.position.x + offset, kitchen.position.y + 91)
	var rows := 1
	# The lower end is clear in kitchens without a pantry. Keep an aisle to the rear exit.
	if not has_pantry and kitchen.size.x >= 160 and kitchen.size.y >= 300:
		rows = 3 if kitchen.size.y >= 316 and kitchen.size.x >= 168 else 2
		center = Vector2(kitchen.get_center().x, kitchen.end.y - 40 - rows * 16)
	elif kitchen.size.x >= 184 and kitchen.size.y >= 300:
		# Allow 32 px for the stove, 92 for the set and two aisles of at least 30 px.
		rows = 2
		center.x = kitchen.get_center().x + (-16 if mirrored else 16)
		center.y = kitchen.position.y + 96
	var table := DiningTable.new(center, rows)
	dining_tables.append(table)
	for at in table.row_centers:
		for side: Vector2 in [Vector2.LEFT, Vector2.RIGHT]:
			var chair := RestPlace.new(Rect2(at + side * 35 - Vector2(11, 12), Vector2(22, 24)), false, false, true)
			chair.dining_direction = -side
			rest_places.append(chair)


func _add_house(plan: Dictionary, alternate: bool) -> void:
	var house: Rect2 = plan.house
	var house_index := house_bounds.size()
	house_bounds.append(house)
	# Separate roll so adding televisions cannot change legacy house layouts.
	var has_vcr := posmod(hash([layout_seed, house_index, "vcr"]), 100) < 50
	televisions.append(Video.new(plan.rooms.tv, has_vcr))
	kitchen_floors.append(plan.kitchen)
	yard_objects.append_array(plan.yard)
	walls.append_array(plan.walls)
	rest_places.append(RestPlace.new(plan.sofa, false, plan.get("sofa_back_at_bottom", false)))
	rest_places.append(RestPlace.new(plan.bed, true))
	water_sources.append(WaterSource.new(plan.sink))
	var kitchen: Rect2 = plan.kitchen
	room_lights.append(Lighting.Room.new(plan.living, plan.doors[0], "Гостиная", plan.rooms.bath_floor))
	room_lights.append(Lighting.Room.new(kitchen, plan.doors[2], "Кухня", plan.rooms.pantry_floor))
	stoves.append(Cooking.Stove.new(plan.get("stove", Rect2(kitchen.position + Vector2(0, 50), Vector2(32, 46)))))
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
		var label := "Холодильник" if i == 1 else "Кухонный шкаф"
		var products: Array[Inventory.Stack] = []
		products.assign(supplies[i])
		containers.append(Storage.new(plan.storage[i], label, house_index, products))


func _add_house_rooms(plan: Dictionary, house_index: int) -> void:
	bathroom_floors.append(plan.bath_floor)
	room_lights.append(Lighting.Room.new(plan.bath_floor, plan.doors[0], "Санузел"))
	walls.append_array(plan.walls)
	for door: Rect2 in plan.doors:
		openings.append(Opening.new(door, false, house_bounds[house_index], true))
	water_sources.append(WaterSource.new(plan.toilet, WaterSource.Kind.TOILET))
	water_sources.append(WaterSource.new(plan.bath, WaterSource.Kind.BATH))
	rest_places.append(RestPlace.new(plan.armchair, false, false, true))
	var wardrobe := Storage.new(plan.living_wardrobe, "Шкаф", house_index)
	living_wardrobes.append(wardrobe)
	containers.append(wardrobe)
	if plan.pantry_floor.has_area():
		pantry_floors.append(plan.pantry_floor)
		room_lights.append(Lighting.Room.new(plan.pantry_floor, plan.doors[1], "Кладовка"))
		containers.append(Storage.new(plan.pantry_wardrobe, "Шкаф", house_index))


func _food_stack(product: int) -> Inventory.Stack:
	var food := Inventory.item(product)
	if not _roll_item_loot(product):
		return null
	return Inventory.Stack.new(product, rng.randi_range(mini(food.loot_min, food.loot_max), maxi(food.loot_min, food.loot_max)))


func _roll_item_loot(product: int) -> bool:
	var chance := float(Inventory.item(product).loot_chance)
	return chance >= 100.0 or (chance > 0.0 and rng.randf() * 100.0 < chance)


func _stock_drawer_loot() -> void:
	var drawers: Array[Storage] = []
	for fixture in containers:
		if fixture.is_drawer() and fixture.items.has(null):
			drawers.append(fixture)
	var watch_drawers := drawers.duplicate()
	for product in [Inventory.Product.ANALOG_WATCH, Inventory.Product.DIGITAL_WATCH]:
		if not watch_drawers.is_empty() and _roll_item_loot(product):
			var drawer: Storage = watch_drawers.pop_at(rng.randi_range(0, watch_drawers.size() - 1))
			drawer.items[drawer.items.find(null)] = Inventory.Stack.new(product, 1)
	for drawer in watch_drawers:
		if rng.randf() < DRAWER_WATCH_CHANCE:
			drawer.items[drawer.items.find(null)] = _roll_watch()
	for drawer in drawers:
		var spare_slot := drawer.items.find(null)
		if spare_slot >= 0 and _roll_item_loot(Inventory.Product.CROWBAR):
			drawer.items[spare_slot] = Inventory.Stack.new(Inventory.Product.CROWBAR, 1)


func _stock_wardrobe_supplies() -> void:
	for wardrobe in containers:
		if not wardrobe.is_wardrobe():
			continue
		for product in [Inventory.Product.NEEDLE, Inventory.Product.THREAD, Inventory.Product.FLASHLIGHT, Inventory.Product.SHEET]:
			var slot := wardrobe.items.find(null)
			if slot >= 0 and _roll_item_loot(product):
				var charge := Inventory.FULL_FLASHLIGHT_CHARGE if product == Inventory.Product.FLASHLIGHT else 0
				wardrobe.items[slot] = Inventory.Stack.new(product, 1, charge)


func _put_publication(fixture: Storage, item: Inventory.Stack) -> void:
	var slot := fixture.items.find(null)
	if slot == -1:
		fixture.items.append(item)
	else:
		fixture.items[slot] = item


func _stock_guides() -> void:
	var first := maxi(0, inventory.skills.keys().find("woodworking_skill"))
	for shelves in bookstore_shelves:
		for guide in Inventory.GUIDES:
			var copy := Inventory.Stack.new(guide, 1)
			for offset in range(shelves.size()):
				var index: int = (first + offset) % shelves.size()
				var shelf: Storage = shelves[index]
				var available := shelf.capacity
				for stack in shelf.items:
					available -= Inventory.stack_weight(stack)
				if available >= Inventory.stack_weight(copy):
					_put_publication(shelf, copy)
					break


func _stock_books() -> void:
	if book_orders.is_empty():
		return
	var slots: Array[Storage] = []
	var weight := int(Inventory.item(Inventory.Product.BOOK).grams)
	for wardrobe in containers:
		if not wardrobe.is_wardrobe() or not _roll_item_loot(Inventory.Product.BOOK):
			continue
		var free := wardrobe.capacity
		for stack in wardrobe.items:
			free -= Inventory.stack_weight(stack)
		for i in range(rng.randi_range(1, 2)):
			if free < weight:
				break
			slots.append(wardrobe)
			free -= weight

	var extras: Array[Inventory.Stack] = []
	var index := 0
	for key in book_orders:
		var order := book_orders[key]
		var exclusive := Inventory.book(key, order[4])
		if not slots.is_empty():
			_put_publication(slots.pop_at(rng.randi_range(0, slots.size() - 1)), exclusive)
		else:
			# Custom loot settings can leave no suitable wardrobe.
			var shelves := bookstore_shelves[index % bookstore_shelves.size()]
			_put_publication(shelves[index % shelves.size()], exclusive)
		# Leave one title per subject unique to each store.
		extras.append(Inventory.book(key, order[1]))
		extras.append(Inventory.book(key, order[3]))
		index += 1
	for wardrobe in slots:
		var choice := rng.randi_range(0, extras.size() - 1)
		var book := extras[choice]
		if wardrobe.items.any(func(item) -> bool: return item != null and item.product == Inventory.Product.BOOK and item.subject == book.subject and item.variant == book.variant):
			book = extras[(choice + 1) % extras.size()]
		_put_publication(wardrobe, book.copy_units(1))


func _stock_editions(product: int, total: int) -> void:
	# Reserve home finds first and divide remaining titles across both stores.
	var titles := range(1, total + 1)
	var weight := int(Inventory.item(product).grams)
	var shelves: Array[Storage] = []
	var room: Dictionary[Storage, int] = {}
	for fixture in containers:
		var store := fixture.video_shelf if product == Inventory.Product.VHS else fixture.bookshelf
		if not store and not (fixture.is_wardrobe() and _roll_item_loot(product)):
			continue
		var free := fixture.capacity
		for stack in fixture.items:
			free -= Inventory.stack_weight(stack)
		var count := maxi(0, floori(float(free) / weight))
		if store:
			shelves.append(fixture)
			room[fixture] = count
			continue
		for i in range(mini(count, rng.randi_range(1, 3))):
			if titles.size() <= bookstore_shelves.size() * 8:
				break
			var id: int = titles.pop_at(rng.randi_range(0, titles.size() - 1))
			_put_publication(fixture, Inventory.Stack.new(product, 1, id))
	while not titles.is_empty() and not shelves.is_empty():
		for shelf in shelves.duplicate():
			if titles.is_empty():
				break
			if room[shelf] == 0:
				shelves.erase(shelf)
				continue
			var id: int = titles.pop_at(rng.randi_range(0, titles.size() - 1))
			_put_publication(shelf, Inventory.Stack.new(product, 1, id))
			room[shelf] -= 1


func _stock_leisure() -> void:
	for product in [Inventory.Product.FICTION, Inventory.Product.COMIC]:
		_stock_editions(product, Inventory.Leisure.COUNT)
	# Mix the covers on display without moving any manuals or player belongings.
	for shelves in bookstore_shelves:
		for shelf in shelves:
			var slots: Array[int] = []
			for i in range(shelf.items.size()):
				var stack: Inventory.Stack = shelf.items[i]
				if stack != null and Inventory.is_leisure(stack.product):
					slots.append(i)
			for i in range(slots.size() - 1, 0, -1):
				var j := rng.randi_range(0, i)
				var swap: Inventory.Stack = shelf.items[slots[i]]
				shelf.items[slots[i]] = shelf.items[slots[j]]
				shelf.items[slots[j]] = swap


func _trim_old_bookstores() -> void:
	# Only remove surplus copies, never replenish looted shelves or touch other items.
	var copies := {}
	for fixture in containers:
		for item in fixture.items:
			if item != null and item.product == Inventory.Product.BOOK:
				var key := [item.subject, item.variant]
				copies[key] = copies.get(key, 0) + 1
	for city in range(bookstore_shelves.size()):
		for shelf in bookstore_shelves[city]:
			for i in range(shelf.items.size()):
				var item: Inventory.Stack = shelf.items[i]
				if item == null or item.product != Inventory.Product.BOOK or not book_orders.has(item.subject):
					continue
				var key := [item.subject, item.variant]
				if copies.get(key, 0) > 1 and not item.variant in book_orders[item.subject].slice(city * 2, city * 2 + 2):
					shelf.items[i] = null
					copies[key] -= 1


func _stock_wardrobe_medicine_and_clothes() -> void:
	for wardrobe in containers:
		if not wardrobe.is_wardrobe():
			continue
		_stock_single_item(wardrobe, Inventory.Product.MEDICAL_ALCOHOL)
		var available := wardrobe.capacity
		for existing in wardrobe.items:
			available -= Inventory.stack_weight(existing)
		for product in Inventory.WARDROBE_CLOTHES:
			if not _roll_item_loot(product):
				continue
			var variant := 0 if Inventory.is_footwear(product) else rng.randi_range(0, 7) * 4
			var garment := Inventory.Stack.new(product, 1, variant)
			var grams := Inventory.stack_weight(garment)
			if grams > available:
				continue
			var slot := wardrobe.items.find(null)
			if slot < 0:
				wardrobe.items.append(garment)
			else:
				wardrobe.items[slot] = garment
			available -= grams


func _stock_batteries() -> void:
	var battery := Inventory.item(Inventory.Product.BATTERY)
	for fixture in containers:
		var shop := fixture.house_index == -1 and fixture.title == HARDWARE_SMALL_GOODS
		if not shop and not fixture.is_wardrobe():
			continue
		var slot := fixture.items.find(null)
		if slot < 0:
			continue
		var chance: float = battery.shop_loot_chance if shop else battery.loot_chance
		if chance < 100.0 and (chance <= 0.0 or rng.randf() * 100.0 >= chance):
			continue
		var grams := fixture.capacity
		for stack in fixture.items:
			grams -= Inventory.stack_weight(stack)
		var count: int = battery.shop_quantity if shop else battery.wardrobe_quantity
		count = mini(count, floori(float(grams) / int(battery.grams)))
		if count > 0:
			fixture.items[slot] = Inventory.Stack.new(Inventory.Product.BATTERY, count)


func _stock_axes() -> void:
	for fixture in containers:
		if fixture.is_wardrobe() or fixture.title == "Полка":
			_stock_single_item(fixture, Inventory.Product.AXE)


func _stock_stationery() -> void:
	for fixture in containers:
		if fixture.is_wardrobe():
			_stock_single_item(fixture, Inventory.Product.PEN)
			_stock_single_item(fixture, Inventory.Product.PENCIL)


func _stock_hammers() -> void:
	for fixture in containers:
		var pantry := fixture.is_wardrobe() and not living_wardrobes.has(fixture)
		var hardware := fixture.house_index == -1 and fixture.title == HARDWARE_SMALL_GOODS
		if pantry or fixture.title == "Полка" or hardware:
			_stock_single_item(fixture, Inventory.Product.HAMMER)


func _stock_handsaws() -> void:
	for fixture in containers:
		if fixture.title == "Полка":
			_stock_single_item(fixture, Inventory.Product.HANDSAW)


func _stock_single_item(fixture: Storage, product: int) -> void:
	var grams := int(Inventory.item(product).grams)
	for stack in fixture.items:
		grams += Inventory.stack_weight(stack)
	if grams > fixture.capacity or not _roll_item_loot(product):
		return
	var item := Inventory.Stack.new(product, 1)
	var slot := fixture.items.find(null)
	if slot >= 0:
		fixture.items[slot] = item
	else:
		fixture.items.append(item)


func _move_kitchen_sewing_supplies() -> void:
	for drawer in containers:
		if not drawer.is_drawer():
			continue
		var wardrobe := living_wardrobes[drawer.house_index]
		for i in range(drawer.items.size()):
			var stack := drawer.items[i]
			if stack != null and Inventory.has_sewing_charge(stack.product):
				var slot := wardrobe.items.find(null)
				if slot >= 0:
					wardrobe.items[slot] = stack
					drawer.items[i] = null


func _roll_watch() -> Inventory.Stack:
	var product := Inventory.Product.DIGITAL_WATCH if rng.randf() < DIGITAL_WATCH_CHANCE else Inventory.Product.ANALOG_WATCH
	return Inventory.Stack.new(product, 1) if _roll_item_loot(product) else null


func _stock_zombie_loot(zombie: Zombie) -> void:
	if rng.randf() < ZOMBIE_WATCH_CHANCE:
		var watch := _roll_watch()
		if watch != null:
			zombie.loot[Zombie.WATCH_LOOT] = watch


func _tearing_clothes() -> bool:
	return action_item != null and item_action == Inventory.ItemAction.TEAR


func _working_with_hands() -> bool:
	return hammer_job != null or _tearing_clothes()


func _unhandled_input(event: InputEvent) -> void:
	if inventory.food_pickup != null:
		_food_pickup_input(event)
		interface.queue_redraw()
		return
	if placing_fence:
		if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode in [KEY_ESCAPE, KEY_G] or event.keycode == KEY_ESCAPE):
			placing_fence = false
		elif event is InputEventKey and event.pressed and not event.echo:
			match event.physical_keycode:
				KEY_1: build_product = -1
				KEY_2: build_product = Inventory.Product.WOOD_DOOR
				KEY_3: build_product = Inventory.Product.WOOD_WINDOW
				KEY_ENTER, KEY_KP_ENTER:
					if build_product != -1:
						_craft_joinery(build_product)
		elif event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_RIGHT:
				placing_fence = false
			elif event.button_index == MOUSE_BUTTON_LEFT:
				var point: Vector2 = make_input_local(event).position
				if VIEW_AREA.has_point(point):
					if build_product == -1:
						_plan_fence(_to_world(point), true)
					else:
						_install_joinery(_to_world(point))
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE or event.keycode == KEY_ESCAPE:
			if menu.visible:
				menu.handle_escape()
			elif fleet.refuel != null:
				fleet.stop_refuel(self)
			elif washing != null:
				_show_notice("Стирка отменена · готово %d из %d" % [washing.done, washing.total], 2.0)
				washing = null
			elif (cook_stove != null or prep_pan != null):
				if prep_pan != null:
					inventory.open()
				var cooking := cook_duration > 0.0
				_close_cooking()
				if cooking:
					_show_notice("Готовка отменена.", 1.8)
			elif chop_tree.w > 0.0:
				_stop_chopping()
				_show_notice("Рубка отменена.", 1.8)
			elif _working_with_hands() and minimap.visible:
				minimap.close()
			elif _working_with_hands() and inventory.visible:
				inventory.close()
			elif hammer_job != null:
				var crafting := hammer_job.product != -1
				hammer_job = null
				_show_notice("Изготовление отменено." if crafting else "Разбор отменён.", 1.8)
			elif saw_target != null:
				_stop_sawing()
				_show_notice("Распил отменён.", 1.8)
			elif action_item != null:
				var message := "Починка отменена." if item_action == Inventory.ItemAction.REPAIR else "Разбор одежды отменён."
				if item_action == Inventory.ItemAction.READ:
					message = "Чтение прервано · %d%%" % floori(inventory.read_fraction(action_item) * 100)
				_clear_item_action()
				_show_notice(message, 1.8)
			elif alarm_editor.visible:
				alarm_editor.hide()
			elif minimap.visible:
				minimap.close()
			elif fixture_menu_target != null or water_menu != null or fleet.popup != null or fleet.selected_pump.has_area():
				_close_world_menu()
			elif inventory.menu_stack != null:
				inventory.menu_stack = null
			elif inventory.visible:
				inventory.close()
			else:
				_open_menu()
			return
	if round_state == RoundState.RUNNING and lost_control():
		return
	if menu.visible or alarm_editor.visible or player_climb != null or (action_item != null and not _tearing_clothes()) or chop_tree.w > 0.0 or saw_target != null:
		return
	if sleep_on_ground or washing != null or fleet.refuel != null:
		return
	if (cook_stove != null or prep_pan != null):
		if cook_duration == 0.0 and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_cooking_click(make_input_local(event).position)
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_M:
		if minimap.visible:
			minimap.close()
		elif round_state == RoundState.RUNNING:
			inventory.close()
			_close_world_menu()
			if sleep_until >= 0.0:
				_wake_up()
			mouse_aim = false
			minimap.open(inventory.pack_item_index(Inventory.Product.PEN) >= 0, inventory.pack_item_index(Inventory.Product.PENCIL) >= 0)
		return
	if _working_with_hands() and event is InputEventKey and event.pressed:
		if event.physical_keycode not in [KEY_B, KEY_C, KEY_I]:
			return
		if not event.echo:
			minimap.close()
	if minimap.visible:
		if event is InputEventMouse:
			minimap.handle_map_input(make_input_local(event))
		return
	if fleet.selected_pump.has_area():
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT:
				fleet.select_refuel(self, make_input_local(event).position)
			else:
				_close_world_menu()
			return
		if event is InputEventKey and event.pressed:
			_close_world_menu()
	if fleet.driver != null:
		if event is InputEventKey and event.pressed and not event.echo:
			if inventory.visible:
				if event.physical_keycode in [KEY_E, KEY_T, KEY_B]:
					inventory.close()
				return
			match event.physical_keycode:
				KEY_R: fleet.control(self, 0)
				KEY_T: fleet.control(self, 1)
				KEY_L: fleet.control(self, 2)
				KEY_E: fleet.control(self, 3)
			return
		if not inventory.visible:
			if event is InputEventMouseButton and event.pressed:
				var point: Vector2 = make_input_local(event).position
				if event.button_index == MOUSE_BUTTON_RIGHT:
					fleet.open_pump_menu(self, point)
				if event.button_index == MOUSE_BUTTON_LEFT:
					for i in range(Vehicles.CONTROLS.size()):
						if Vehicles.CONTROLS[i].has_point(point):
							fleet.control(self, i)
							break
			return
	if fleet.popup != null:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			fleet.select(self, make_input_local(event).position)
			return
		if event is InputEventKey and event.pressed:
			_close_world_menu()
	if event is InputEventKey and event.pressed and not event.echo:
		inventory.menu_stack = null
	if fixture_menu_target != null or water_menu != null:
		if event is InputEventMouseMotion:
			if water_menu != null:
				water_menu.hover(make_input_local(event).position)
			interface.queue_redraw()
			return
		if event is InputEventKey and event.pressed:
			_close_world_menu()
	if event is InputEventMouseMotion:
		var local_event := make_input_local(event) as InputEventMouseMotion
		if inventory.moving_panel:
			if local_event.button_mask & MOUSE_BUTTON_MASK_LEFT:
				inventory.move_panel(local_event.position, _panel_bounds())
				player_panel.position = inventory.panel_offset
			else:
				inventory.moving_panel = false
			return
		mouse_aim = not _working_with_hands() and not inventory.visible and VIEW_AREA.has_point(local_event.position)
	if event is InputEventMouseButton:
		var local_event := make_input_local(event) as InputEventMouseButton
		var panel_point := local_event.position - inventory.panel_offset
		match local_event.button_index:
			MOUSE_BUTTON_LEFT:
				if water_menu != null:
					if local_event.pressed:
						_select_water_menu(local_event.position)
					return
				if fixture_menu_target != null:
					if local_event.pressed:
						_select_fixture_menu(local_event.position)
					return
				_mouse_button(local_event)
			MOUSE_BUTTON_RIGHT:
				if local_event.pressed and round_state == RoundState.RUNNING and not _working_with_hands():
					if inventory.visible:
						var bounds := _panel_bounds()
						bounds.position -= inventory.panel_offset
						inventory.open_item_menu(panel_point, bounds, held_product == Inventory.Product.HANDSAW)
						inventory.menu_rect.position += inventory.panel_offset
					elif sleep_until < 0.0:
						_close_world_menu()
						if not fleet.open_menu(self, local_event.position) and not _open_water_menu(local_event.position) and not _open_corpse_at(local_event.position):
							_open_fixture_menu(local_event.position)
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if water_menu != null and water_menu.expanded and local_event.pressed:
					water_menu.scroll_by(-1 if local_event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
					interface.queue_redraw()
					return
				if local_event.pressed and inventory.page == Inventory.Page.CHARACTER and inventory.panel_frame.has_point(panel_point):
					var step := -1 if local_event.button_index == MOUSE_BUTTON_WHEEL_UP else 1
					injuries.scroll = clampi(injuries.scroll + step, 0, maxi(0, injuries.active.size() - Injuries.ROWS))
				if local_event.pressed and inventory.page in [Inventory.Page.PACK, Inventory.Page.EQUIPMENT]:
					var steps := -2 if local_event.button_index == MOUSE_BUTTON_WHEEL_UP else 2
					if inventory.list_rect(Inventory.Side.PACK).has_point(panel_point):
						inventory.scroll_pack(steps)
					elif not inventory.storage_title.is_empty() and inventory.list_rect(Inventory.Side.STORAGE).has_point(panel_point):
						inventory.scroll_storage(steps)
	if event is InputEventKey and event.pressed and not event.echo:
		if round_state == RoundState.DEAD and (event.physical_keycode == KEY_R or event.keycode == KEY_ENTER):
			_new_character()
		elif round_state == RoundState.RUNNING:
			if event.physical_keycode == KEY_B:
				_toggle_player_page(Inventory.Page.PACK)
			elif event.physical_keycode == KEY_C:
				_toggle_player_page(Inventory.Page.CHARACTER)
			elif event.physical_keycode == KEY_I:
				_toggle_player_page(Inventory.Page.EQUIPMENT)
			elif event.physical_keycode == KEY_E:
				_interact()
			elif event.physical_keycode == KEY_R and not inventory.visible:
				var target := _nearest_interaction()
				if target is WaterSource and target.kind == WaterSource.Kind.SINK:
					_fill_pot()
			elif event.physical_keycode == KEY_G and sleep_until < 0.0 and attack_left <= 0.0 and unarmed_left <= 0.0:
				_close_world_menu()
				inventory.close()
				_stand_up()
				build_product = -1
				placing_fence = true
			elif event.physical_keycode == KEY_V and not inventory.visible:
				_vault_property_fence()
			elif event.physical_keycode == KEY_L and not inventory.visible:
				_toggle_flashlight()
			elif event.physical_keycode == KEY_F and not inventory.visible:
				_toggle_sleep()
			elif event.physical_keycode == KEY_SPACE and not inventory.visible:
				_shove_or_stomp(_to_world(get_local_mouse_position()), mouse_aim)


func _panel_bounds() -> Rect2:
	return get_global_transform_with_canvas().affine_inverse() * get_viewport_rect()


func _food_pickup_input(event: InputEvent) -> void:
	var choice := inventory.food_pickup
	var accept := false
	if event is InputEventKey and event.pressed:
		match event.keycode if event.keycode != KEY_NONE else event.physical_keycode:
			KEY_ESCAPE: inventory.food_pickup = null
			KEY_ENTER, KEY_KP_ENTER: accept = not event.echo
			KEY_LEFT, KEY_DOWN: choice.step(-1)
			KEY_RIGHT, KEY_UP: choice.step(1)
			KEY_HOME: choice.count = 1
			KEY_END: choice.count = choice.limit
	elif event is InputEventMouseMotion and choice.sliding:
		choice.slide(make_input_local(event).position.x)
	elif event is InputEventMouseButton:
		var point: Vector2 = make_input_local(event).position
		if event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			if choice.sliding:
				choice.slide(point.x)
				choice.sliding = false
			return
		if not event.pressed:
			return
		match event.button_index:
			MOUSE_BUTTON_RIGHT: inventory.food_pickup = null
			MOUSE_BUTTON_WHEEL_UP: choice.step(1)
			MOUSE_BUTTON_WHEEL_DOWN: choice.step(-1)
			MOUSE_BUTTON_LEFT:
				if choice.SLIDER.has_point(point):
					choice.sliding = true
					choice.slide(point.x)
				elif choice.LESS.has_point(point):
					choice.step(-1)
				elif choice.MORE.has_point(point):
					choice.step(1)
				elif choice.ACCEPT.has_point(point):
					accept = true
				elif choice.CANCEL.has_point(point):
					inventory.food_pickup = null
	if accept:
		var result := inventory.confirm_food_pickup()
		if result == Inventory.Drop.MOVED:
			_gesture("pickup", 0.72)
		elif result == Inventory.Drop.TOO_HEAVY:
			_show_notice("В рюкзаке недостаточно места.", 2.4)
		_refresh_nearby_search()


func _mouse_button(event: InputEventMouseButton) -> void:
	var mouse := event.position
	if inventory.moving_panel:
		if not event.pressed:
			inventory.moving_panel = false
		return
	if inventory.menu_stack != null:
		if event.pressed:
			_select_item_menu(mouse)
		return
	if event.pressed and round_state != RoundState.RUNNING and END_BUTTON.has_point(mouse):
		_new_character()
	elif round_state == RoundState.RUNNING:
		if fleet.driver != null and event.pressed and Vehicles.CONTROLS[1].has_point(mouse) and inventory.menu_stack == null:
			inventory.close()
		elif event.pressed and Inventory.PACK_BUTTON.has_point(mouse):
			_toggle_player_page(Inventory.Page.PACK)
		elif event.pressed and Inventory.EQUIPMENT_BUTTON.has_point(mouse):
			_toggle_player_page(Inventory.Page.EQUIPMENT)
		elif event.pressed and Inventory.CHARACTER_BUTTON.has_point(mouse):
			_toggle_player_page(Inventory.Page.CHARACTER)
		elif inventory.visible:
			mouse -= inventory.panel_offset
			if event.pressed:
				if inventory.on_header(mouse):
					inventory.cancel_drag()
					if event.double_click:
						inventory.panel_offset = Vector2.ZERO
					else:
						inventory.grab_point = mouse
						inventory.moving_panel = true
				elif inventory.page in Inventory.CHARACTER_TABS:
					_character_click(mouse)
				elif Inventory.CLOSE_BUTTON.has_point(mouse):
					inventory.close()
				elif inventory.select_storage_tab(mouse):
					interface.queue_redraw()
				elif inventory.nearby_open and inventory.toggle_nearby_group_at(mouse):
					interface.queue_redraw()
				elif not _working_with_hands():
					inventory.start_drag(mouse)
			elif not _working_with_hands():
				if inventory.drag_side == Inventory.Side.PACK and inventory.page == Inventory.Page.EQUIPMENT and inventory.slot_at(Inventory.Side.EQUIPMENT, mouse) == Inventory.WEAPON_SLOT and Inventory.is_hand_item(inventory.dragged_stack().product):
					_equip_pack_hand_item(inventory.drag_index)
					inventory.cancel_drag()
					return
				if inventory.drag_side == Inventory.Side.PACK and _panel_bounds().has_point(event.position) and not inventory.panel_frame.has_point(mouse):
					_drop_pack_item(inventory.drag_index)
					inventory.cancel_drag()
					return
				var source := inventory.drag_side
				var slot := inventory.slot_at(Inventory.Side.EQUIPMENT, mouse)
				var old_slot := inventory.drag_index
				var to_pack := inventory.list_rect(Inventory.Side.PACK).has_point(mouse)
				var result := inventory.drop(mouse)
				if result in [Inventory.Drop.MOVED, Inventory.Drop.PARTIAL]:
					if slot >= 0 or source == Inventory.Side.EQUIPMENT:
						_gesture("dress", 1.35, slot if slot >= 0 else old_slot)
					elif source == Inventory.Side.STORAGE and to_pack:
						_gesture("pickup", 0.72)
				match result:
					Inventory.Drop.TOO_HEAVY:
						_show_notice("Эта стопка не помещается по весу.", 2.4)
					Inventory.Drop.PARTIAL:
						_show_notice("Перемещена только часть стопки.", 2.4)
				_refresh_nearby_search()
		elif event.pressed and not _working_with_hands() and fleet.driver == null and VIEW_AREA.has_point(mouse):
			mouse_aim = true
			_attack(_standing_position().direction_to(_to_world(mouse)), _to_world(mouse))


func _toggle_player_page(page: int) -> void:
	if sleep_until >= 0.0:
		_wake_up()
	mouse_aim = false
	if page == Inventory.Page.CHARACTER and inventory.page in [Inventory.Page.CHARACTER, Inventory.Page.SKILLS]:
		inventory.close()
	elif page == Inventory.Page.PACK and inventory.page != Inventory.Page.PACK:
		_open_nearby_search()
		if not _working_with_hands() and inventory.storage.any(func(item): return item != null):
			_gesture("search", 1.32)
	else:
		inventory.toggle(page)


func _character_click(mouse: Vector2) -> void:
	if Inventory.CHARACTER_CLOSE.has_point(mouse):
		inventory.close()
		return
	for i in range(Inventory.CHARACTER_TABS.size()):
		if Inventory.tab_rect(i).has_point(mouse):
			var target: int = Inventory.CHARACTER_TABS[i]
			if inventory.page != target:
				inventory.toggle(target)
			return
	var zone := Injuries.zone_at(mouse)
	if zone >= 0:
		if inventory.page != Inventory.Page.CHARACTER:
			inventory.toggle(Inventory.Page.CHARACTER)
		injuries.select_zone(zone)
		return
	if inventory.page == Inventory.Page.EQUIPMENT:
		if _working_with_hands():
			return
		if inventory.has_watch(true) and Inventory.ALARM_BUTTON.has_point(mouse):
			_open_alarm_editor()
		else:
			inventory.start_drag(mouse)
		return
	for i in range(inventory.equipment.size()):
		if inventory.slot_rect(Inventory.Side.EQUIPMENT, i).has_point(mouse):
			inventory.toggle(Inventory.Page.EQUIPMENT)
			if not _working_with_hands():
				inventory.start_drag(mouse)
			return
	if inventory.page != Inventory.Page.CHARACTER:
		return
	if Injuries.LIST.has_point(mouse):
		var row := floori((mouse.y - Injuries.LIST.position.y) / Injuries.ROW_HEIGHT)
		if row < Injuries.ROWS and row + injuries.scroll < injuries.active.size():
			injuries.selected = injuries.active[row + injuries.scroll]
		return
	if injuries.selected == null or _working_with_hands():
		return
	if Injuries.ALCOHOL_BUTTON.has_point(mouse):
		_treat_selected_injury()
		return
	if Injuries.REMOVE_BUTTON.has_point(mouse) and injuries.selected.dressing == Inventory.Fabric.DIRTY:
		if injuries.remove_dirty_dressing(inventory):
			_gesture("wrap", 1.2, injuries.selected.zone)
			_show_notice("Грязная тряпка в рюкзаке · кровотечение возобновилось", 2.5)
		else:
			_show_notice("Освободите место в рюкзаке или замените повязку.", 2.5)
		return
	for i in range(Injuries.DRESSINGS.size()):
		if Injuries.button(i).has_point(mouse):
			var fabric: int = Injuries.DRESSINGS[i]
			if injuries.apply_dressing(inventory, fabric, rng):
				_gesture("wrap", 1.65, injuries.selected.zone)
				if medicine_skill.record_dressing():
					_show_skill_level("Медицина", medicine_skill.level)
				var message := "Повязка наложена"
				if injuries.selected.infected:
					message = "Инфекция · нужна дезинфицированная повязка"
				elif fabric == Inventory.Fabric.DIRTY:
					message = "Кровотечение остановлено · нужна чистая повязка"
				_show_notice(message, 2.5)
			return


func _select_item_menu(mouse: Vector2) -> void:
	if not inventory.menu_rect.has_point(mouse):
		inventory.menu_stack = null
		return
	var row := floori((mouse.y - inventory.menu_rect.position.y) / Inventory.ITEM_MENU_ROW_HEIGHT)
	var action: Inventory.ItemAction = inventory.menu_actions(held_product == Inventory.Product.HANDSAW)[row]
	if action == Inventory.ItemAction.READ_LOCKED:
		return
	var stack := inventory.menu_stack
	var side := inventory.menu_side
	inventory.menu_stack = null
	if action in [Inventory.ItemAction.TEAR, Inventory.ItemAction.REPAIR, Inventory.ItemAction.READ]:
		_start_item_action(stack, side, action)
		return
	if action == Inventory.ItemAction.SAW:
		_start_sawing(stack, side)
		return
	if action == Inventory.ItemAction.REPLACE_BATTERY:
		_replace_flashlight_battery(stack)
		return
	var index := inventory.pack.find(stack)
	if index < 0:
		return
	match action:
		Inventory.ItemAction.PREPARE_EGGS:
			inventory.close()
			prep_pan = stack
			prep_expanded = false
			cook_addition = Inventory.EGG_MIX
			mouse_aim = false
			notice_left = 0.0
		Inventory.ItemAction.CRAFT:
			_craft_joinery(Inventory.GUIDES[stack.product])
		Inventory.ItemAction.INSTALL:
			if sleep_until < 0 and fleet.driver == null:
				inventory.close()
				_stand_up()
				placing_fence = true
				build_product = stack.product
		Inventory.ItemAction.TREAT: inventory.toggle(Inventory.Page.CHARACTER)
		Inventory.ItemAction.APPLY_ALCOHOL:
			var untreated := injuries.active.filter(func(w): return not w.treated)
			if untreated.is_empty():
				_show_notice("Травм нет." if injuries.active.is_empty() else "Все травмы уже обработаны.", 2.0)
				return
			inventory.toggle(Inventory.Page.CHARACTER)
			injuries.selected = untreated[0]
			injuries.scroll = mini(injuries.active.find(injuries.selected), maxi(0, injuries.active.size() - Injuries.ROWS))
			if untreated.size() == 1:
				_treat_selected_injury()
			else:
				_show_notice("Выберите травму и нажмите «Обработать спиртом».", 3.0)
		Inventory.ItemAction.USE: _use_pack_item(index)
		Inventory.ItemAction.EAT_HALF: _use_pack_item(index, 2)
		Inventory.ItemAction.EAT_QUARTER: _use_pack_item(index, 1)
		Inventory.ItemAction.DROP: _drop_pack_item(index)
		Inventory.ItemAction.OPEN_BOTTLE: _open_pack_bottle(index)


func _treat_selected_injury() -> void:
	if injuries.selected.treated:
		return
	if injuries.apply_alcohol(inventory):
		_gesture("wrap", 1.4, injuries.selected.zone)
		_show_notice("Травма обработана спиртом.", 2.0)
	else:
		_show_notice("Нужен медицинский спирт в рюкзаке.", 2.0)


func _start_item_action(target: Inventory.Stack, side: int, action: Inventory.ItemAction) -> void:
	if action_item != null or round_state != RoundState.RUNNING or attack_left > 0.0 or unarmed_left > 0.0:
		return
	if action == Inventory.ItemAction.READ:
		if sleep_until >= 0 or not inventory.pack.has(target) or not inventory.meets_book_level(target):
			return
		var fraction := inventory.read_fraction(target)
		if fraction >= 1.0:
			if not Inventory.is_leisure(target.product) or inventory.reread_days_left(target) > 0.0:
				return
			fraction = 0.0
			inventory.leisure_progress.erase(Inventory.leisure_id(target))
			inventory.leisure_finished.erase(Inventory.leisure_id(target))
		item_action_duration = DAY_DURATION
		if Inventory.is_leisure(target.product) or Inventory.GUIDES.has(target.product):
			item_action_duration = HOUR_DURATION * float(Inventory.item(target.product).hours)
		item_action_left = item_action_duration * (1.0 - fraction)
		action_item = target
		action_side = side
		item_action = action
		return
	if action == Inventory.ItemAction.REPAIR:
		if not inventory.can_repair_garment(target, side, roundi(float(SEWING_RULES.thread_use) * 10.0)):
			var cloth := "чистая джинсовая ткань" if target.product == Inventory.Product.JEANS else "чистая тряпка"
			_show_notice("Для ремонта нужны иголка, достаточно ниток и %s." % cloth, 3.0)
			return
		item_action_left = sewing_skill.repair_time()
	else:
		var amount := _roll_fabric_yield(target.durability)
		if not inventory.can_tear_garment(target, side, amount):
			_show_notice("Ткань не помещается в рюкзак по весу.", 2.2)
			return
		tear_amount = amount
		item_action_left = float(SEWING_RULES.tear_seconds)
	action_item = target
	action_side = side
	item_action = action
	item_action_duration = item_action_left
	if action == Inventory.ItemAction.TEAR:
		# Browsing another page replaces the displayed storage, not the garment source.
		if side == Inventory.Side.STORAGE:
			tear_storage = inventory.storage
			tear_from_nearby = inventory.nearby_open
		inventory.close()
		game_audio.start_cloth_tear()
	else:
		game_audio.hand_work("stitch")


func _roll_fabric_yield(durability: int) -> int:
	var minimum := mini(SEWING_RULES.fabric_min, SEWING_RULES.fabric_max)
	var maximum := maxi(SEWING_RULES.fabric_min, SEWING_RULES.fabric_max)
	if durability == 100:
		return maximum
	var amount := minimum
	for _piece in range(minimum, maximum):
		if rng.randf() * 100.0 < durability:
			amount += 1
	return amount


func _clear_item_action() -> void:
	if action_item != null:
		if item_action == Inventory.ItemAction.TEAR:
			game_audio.stop_cloth_tear()
			tear_storage = []
			tear_from_nearby = false
		elif item_action == Inventory.ItemAction.REPAIR:
			game_audio.hand_work("")
	action_item = null
	action_side = Inventory.Side.NONE
	item_action_left = 0.0
	item_action_duration = 0.0
	tear_amount = 0


func _advance_item_action(delta: float) -> void:
	if action_item == null:
		return
	var reading_stopped := item_action == Inventory.ItemAction.READ and (sleep_until >= 0 or not inventory.pack.has(action_item))
	if (not inventory.visible and not _tearing_clothes()) or round_state != RoundState.RUNNING or reading_stopped:
		_clear_item_action()
		return
	item_action_left = maxf(0.0, item_action_left - delta)
	if item_action == Inventory.ItemAction.READ:
		var progress := 1.0 - item_action_left / item_action_duration
		var leisure := Inventory.is_leisure(action_item.product)
		if Inventory.GUIDES.has(action_item.product):
			inventory.guide_progress[action_item.product] = progress
		elif leisure:
			inventory.leisure_progress[Inventory.leisure_id(action_item)] = progress
		else:
			inventory.skills[action_item.subject].reading[action_item.variant - 1] = progress
		if item_action_left <= 0.0:
			var message := "Прочитано · %s" % Inventory.display_name(action_item)
			if Inventory.GUIDES.has(action_item.product):
				message = "Рецепт изучен · G — строительство · Работа с деревом от ур. 2"
			elif leisure:
				inventory.leisure_finished[Inventory.leisure_id(action_item)] = inventory.reading_day
				var before := sadness
				sadness -= Inventory.sadness_relief(action_item)
				var change := ("%.1f" % (before - sadness)).trim_suffix(".0").replace(".", ",")
				message = "Прочитано · грусть −%s п. п." % change if before > 0 else "Прочитано · грусть уже на нуле"
			_show_notice(message, 2.5)
			_clear_item_action()
		return
	if item_action_left > 0.0:
		return
	if item_action == Inventory.ItemAction.REPAIR:
		_finish_clothing_repair()
	else:
		var dirty := 0
		for i in range(tear_amount):
			if rng.randi_range(1, 100) <= action_item.dirt:
				dirty += 1
		if inventory.tear_garment(action_item, action_side, tear_amount, dirty, tear_storage, tear_from_nearby):
			var product := Inventory.garment_material(action_item.product)
			_show_notice("%s ×%d · грязных лоскутов %d" % [Inventory.item(product).name, tear_amount, dirty], 2.5)
			_refresh_nearby_search()
		else:
			_show_notice("Разбор одежды прерван.", 2.2)
	_clear_item_action()


func _finish_clothing_repair() -> void:
	var needle_wear := roundi(float(SEWING_RULES.needle_wear) * 10.0)
	var thread_use := roundi(float(SEWING_RULES.thread_use) * 10.0)
	var restored := maxi(1, roundi(rng.randfn(float(sewing_skill.mean_repair()), float(SEWING_RULES.repair_deviation))))
	if not inventory.repair_garment(action_item, action_side, restored, needle_wear, thread_use):
		_show_notice("Починка прервана.", 2.2)
		return
	if sewing_skill.record_repair():
		_show_skill_level("Шитьё", sewing_skill.level)
	_show_notice("Одежда починена · прочность %d%%" % action_item.durability, 2.2)


func _drop_pack_item(index: int) -> void:
	if index < 0 or index >= inventory.pack.size():
		return
	var point := _ground_drop_position()
	if not point.is_finite():
		_show_notice("Здесь нельзя положить предмет.", 1.6)
		return
	var stack := inventory.remove_pack_stack(index)
	ground_items.append(GroundItem.new(point, stack))
	_refresh_nearby_search()
	_show_notice("На земле · %s" % Inventory.display_name(stack), 1.4)


func _ground_drop_position(preferred := Vector2.INF) -> Vector2:
	var origin := _standing_position()
	var direction := player_facing
	var distances := [24.0, 41.0]
	if preferred.is_finite() and not origin.is_equal_approx(preferred):
		direction = origin.direction_to(preferred)
		distances = [clampf(origin.distance_to(preferred), 20.0, NEARBY_LOOT_RANGE - 2.0), 24.0, 41.0]
	for distance in distances:
		for step in range(8):
			var candidate: Vector2 = origin + direction.rotated(step * TAU / 8.0) * distance
			if not _can_stand(candidate, 4.0) or not _clear_path(origin, candidate):
				continue
			if not ground_items.any(func(item: GroundItem) -> bool: return item.position.distance_squared_to(candidate) < 400.0):
				return candidate
	return origin if _can_stand(origin, 4.0) else Vector2.INF


func _use_pack_item(index: int, quarters := 4) -> void:
	var stack := inventory.pack[index]
	var product := stack.product
	if Inventory.is_hand_item(product):
		_equip_pack_hand_item(index)
		return
	if not Inventory.is_food(product) or Inventory.needs_cooking(product) or Inventory.is_sealed_bottle(inventory.pack[index]):
		return
	stack = inventory.take_food(index, quarters)
	var effects := Inventory.food_effects(stack)
	var food := Inventory.item(product)
	hunger = maxf(0.0, hunger - effects.x)
	thirst = maxf(0.0, thirst - effects.y)
	_gesture("consume" if food.drink else "bite_food", 1.45, product)
	var action := "Выпито" if food.drink else "Съедено"
	_show_notice("%s · %s" % [action, Inventory.display_name(stack)], 2.0)


func _open_pack_bottle(index: int) -> void:
	var bottle := inventory.pack[index]
	if not Inventory.is_sealed_bottle(bottle):
		return
	var tool := Inventory.Product.BOTTLE_OPENER if bottle.product == Inventory.Product.BEER else Inventory.Product.CORKSCREW
	if inventory.pack_item_index(tool) < 0:
		var required := "открывашка" if tool == Inventory.Product.BOTTLE_OPENER else "штопор"
		_show_notice("Чтобы открыть бутылку, нужен инструмент · %s" % required, 2.2)
		return
	inventory.open_pack_bottle(index)
	_show_notice("Бутылка открыта.", 1.6)


func _equip_pack_hand_item(index: int) -> void:
	if attack_left > 0.0 or unarmed_left > 0.0:
		return
	var incoming := inventory.pack[index]
	var outgoing := _held_stack()
	if outgoing != null:
		var weight_change := Inventory.stack_weight(outgoing) - Inventory.stack_weight(incoming)
		if inventory.weight() + weight_change > Inventory.weight_limit():
			_show_notice("Предмет в руках не помещается в рюкзак по весу.", 2.2)
			return
	inventory.remove_pack_stack(index)
	if outgoing != null:
		inventory.take_into_pack(outgoing)
	_select_hand_item(incoming.product, incoming.variant if incoming.variant > 0 else -1)
	_gesture("pickup", 0.72)
	_show_notice("В руках · %s" % Inventory.display_name(incoming), 2.0)


func _held_stack() -> Inventory.Stack:
	if held_product == Inventory.Product.HANDSAW or integrity > 0:
		return Inventory.Stack.new(held_product, 1, integrity)
	return null


func _select_hand_item(product: int, condition := -1) -> void:
	held_product = product
	var armed := Inventory.is_weapon(product)
	WEAPON_RULES = Inventory.item(product if armed else Inventory.Product.CROWBAR)
	MAX_INTEGRITY = int(WEAPON_RULES.durability)
	LOW_INTEGRITY = roundi(MAX_INTEGRITY * float(WEAPON_RULES.low_durability) / 100.0)
	ATTACK_RANGE = float(WEAPON_RULES.range)
	ATTACK_TIME = float(WEAPON_RULES.cooldown)
	SWING_COST = float(WEAPON_RULES.stamina_cost)
	WEAPON_DAMAGE = int(WEAPON_RULES.damage)
	WEAPON_DOOR_DAMAGE = int(WEAPON_RULES.door_damage)
	integrity = clampi(MAX_INTEGRITY if condition < 0 else condition, 0, MAX_INTEGRITY) if armed else 0


func weapon_skill() -> BluntSkill:
	return edged_skill if WEAPON_RULES.type == Inventory.EDGED_WEAPON else blunt_skill


func _gesture(action: String, duration: float, part := -1, point := Vector2.INF) -> void:
	gesture = action
	idle_seconds = 0.0
	gesture_time = 0.0
	gesture_duration = duration
	gesture_part = part
	gesture_direction = player_position.direction_to(point) if point.is_finite() else Vector2.ZERO
	if action not in ["door", "window"]:
		game_audio.play_at(action, player_position, "Master", 1.0, -9.0)


func _advance_gesture(delta: float) -> void:
	var busy := (attack_left > 0 or unarmed_left > 0 or player_climb != null or sleep_until >= 0 or fleet.refuel != null
		or action_item != null or washing != null or chop_tree.w > 0 or hammer_job != null or saw_target != null or (cook_stove != null or prep_pan != null))
	if not gesture.is_empty():
		gesture_time += delta
		if gesture_time >= gesture_duration or busy:
			gesture = ""
	if busy or player_stride > 0.0 or not gesture.is_empty() or resting_at != null:
		idle_seconds = 0.0
		return
	var before := idle_seconds
	idle_seconds += delta
	if fmod(before, 4.2) < 2.1 and fmod(idle_seconds, 4.2) >= 2.1:
		game_audio.play_at("breathe", player_position, "PlayerSteps", 1.0, -24.0)


func _physics_process(delta: float) -> void:
	if menu.visible:
		return
	if round_state != RoundState.RUNNING:
		if fall_time < FALL_SECONDS:
			var before := fall_time
			fall_time = minf(FALL_SECONDS, fall_time + delta)
			if before < 0.56 and fall_time >= 0.56:
				game_audio.play_at("fall", player_position, "Impacts", 0.84, -3.0)
			world.queue_redraw()
		interface.queue_redraw()
		return

	_advance_gesture(delta * action_rate())
	_advance_skill_level_notices(delta)
	if fleet.trunk != null:
		if not inventory.visible or inventory.storage_title != "Багажник":
			fleet.trunk = null
		elif fleet.driver == null and not fleet.reachable(self, fleet.trunk):
			inventory.close()
			fleet.trunk = null
	var previous_position := player_position
	var direction := Vector2.ZERO if lost_control() or alarm_editor.visible or action_item != null or hammer_job != null or saw_target != null or minimap.visible or chop_tree.w > 0.0 or (cook_stove != null or prep_pan != null) or washing != null or sleep_on_ground or fleet.refuel != null else _movement_input()
	if sleep_until >= 0.0 and direction != Vector2.ZERO:
		_stand_up()
	if sleep_until >= 0.0:
		_advance_sleep(delta)
	else:
		_simulate(delta, direction, Input.is_physical_key_pressed(KEY_SHIFT))

	if round_state != RoundState.RUNNING:
		minimap.close()
	if inventory.page == Inventory.Page.PACK and player_position != previous_position:
		if inventory.nearby_open:
			_refresh_nearby_search()
		elif opened_storage != null and not _can_reach_fixture(opened_storage.rect):
			_open_nearby_search()
	var work := delta * action_rate()
	_advance_item_action(work)
	_advance_chopping(work)
	_advance_sawing(work)
	_advance_hammer_job(work)
	_advance_cooking(work)
	_advance_laundry(work)
	fleet.advance_refuel(self, work)
	nearby = _nearest_interaction()
	_update_view()
	autosave_left -= delta
	if autosave_left <= 0.0 or round_state != RoundState.RUNNING:
		if _save_current_run() != OK:
			_show_notice("Не удалось сохранить вылазку.", 3.0)


func _simulate(delta: float, direction: Vector2, wants_to_run: bool) -> void:
	attack_left = maxf(0.0, attack_left - delta)
	unarmed_left = maxf(0.0, unarmed_left - delta)
	impact_left = maxf(0.0, impact_left - delta)
	# The weapon crosses the aiming direction halfway through its arc.
	if not hit_surface.is_empty() and attack_left <= attack_duration * 0.5:
		game_audio.play_weapon_contact(hit_position, swing_weapon, hit_surface, hit_broke_target)
		impact_position = hit_position
		impact_left = WEAPON_RULES.impact_flash
		hit_surface = ""
	notice_left = maxf(0.0, notice_left - delta)
	player_flash = maxf(0.0, player_flash - delta)
	_drain_flashlight(delta)
	fleet.advance_power(self, delta)
	world_time += delta
	_advance_television(delta)
	weather.update(world_time, DAY_DURATION, calendar_start, layout_seed)
	weather.advance_ground(delta / HOUR_DURATION, _outdoor_temperature(weather.month), 1.0 - night_darkness())
	if virus_death_at >= 0.0 and world_time >= virus_death_at:
		world_time = virus_death_at
		_kill_player("Герой погиб от смертельного вируса.")
		return
	stamina = minf(stamina, stamina_limit())
	_recover_fatigue(delta)
	_update_needs(delta)
	if round_state == RoundState.DEAD:
		shove_pending = false
		return
	if not injuries.active.is_empty():
		var bleeding := injuries.bleeding()
		player_health = clampi(player_health + injuries.advance(delta / HOUR_DURATION), 0, MAX_HEALTH)
		if player_health == 0:
			_kill_player("Герой погиб от кровопотери." if bleeding else "Герой погиб от инфекции.")
			return
	_update_health_recovery(delta)
	var load_level := Inventory.overload_level(inventory.weight())
	_update_overload_damage(delta, load_level)
	if round_state == RoundState.DEAD:
		return
	if shove_pending and unarmed_left <= unarmed_duration * (1.0 - SHOVE_CONTACT):
		shove_pending = false
		_resolve_shove()
	_advance_spawns(delta)
	_reanimate_players()
	_check_alarm()
	for opening in openings:
		opening.flash = maxf(0.0, opening.flash - delta)
		if opening.is_garage:
			opening.garage_lift = move_toward(opening.garage_lift, 1.0 if opening.state == Opening.State.OPEN else 0.0, delta * 2.25)

	_index_zombies()
	if lost_control():
		wants_to_run = false
		direction = _drift_input(delta) if sleep_until < 0.0 and player_climb == null else Vector2.ZERO
	if fleet.driver != null:
		var stopped: bool = inventory.visible or minimap.visible or fleet.refuel != null
		fleet.advance(self, delta, Vector2.ZERO if stopped else direction, stopped or Input.is_physical_key_pressed(KEY_SPACE))
		stamina = minf(stamina_limit(), stamina + STAND_RECOVERY * delta)
	elif player_climb != null:
		if player_climb.advance(delta * action_rate()):
			if _can_stand(player_climb.landing, PLAYER_RADIUS):
				player_position = player_climb.landing
				game_audio.play_step(false, player_position)
			player_climb = null
	else:
		_move_player(Vector2.ZERO if unarmed_left > 0.0 else direction, wants_to_run, delta, load_level)
	if fleet.driver == null and resting_at == null and player_climb == null and unarmed_left <= 0.0:
		camera_origin = _camera_position()
		var aim := player_position.direction_to(_to_world(get_local_mouse_position())) if mouse_aim else direction
		if aim != Vector2.ZERO:
			player_facing = aim

	light_scan_left -= delta
	if light_scan_left <= 0.0:
		light_scan_left = float(LIGHT_RULES.scan_seconds)
		_attract_zombies_to_lights()
	zombie_group_left -= delta
	if zombie_group_left <= 0.0:
		_refresh_zombie_groups()
		zombie_group_left = ZOMBIE_RULES.group_refresh
	for zombie in zombies:
		var corpse_was_falling := zombie.health == 0.0 and zombie.fall_left > 0.0
		if _advance_zombie_posture(zombie, delta):
			if corpse_was_falling and zombie.fall_left <= 0.0:
				_refresh_nearby_search()
			continue
		if zombie.shove_left > 0.0:
			_advance_shove_recoil(zombie, delta)
			continue
		if zombie.health > 0 and zombie.position.distance_squared_to(player_position) <= (155.0 * PIXELS_PER_METER) ** 2:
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
		if sleep_on_ground:
			fatigue = 0.0
			_wake_up()
		else:
			_wake_up("Наступило утро.")


func _move_player(direction: Vector2, wants_to_run: bool, delta: float, load_level: int) -> void:
	if direction != Vector2.ZERO:
		_stand_up()
	if stamina >= minf(STAMINA_TO_RESUME_RUN, stamina_limit()):
		sprint_exhausted = false
	var running := wants_to_run and direction != Vector2.ZERO and not sprint_exhausted and stamina > 0.0
	var previous := player_position
	var terrain_speed := landscape.movement_factor(previous) if direction != Vector2.ZERO else 1.0
	if direction != Vector2.ZERO:
		var speed := WALK_SPEED * running_skill.speed_multiplier() * (2.0 if running else 1.0)
		speed *= action_rate() / float(LOAD_SPEED_DIVISORS[load_level])
		player_position = _move(previous, direction * speed * terrain_speed * delta, PLAYER_RADIUS)
	var moved := player_position.distance_squared_to(previous) > 0.0001
	var penalty_multiplier := 1.0
	if moved and load_level > 0:
		penalty_multiplier = strength_skill.overload_penalty_multiplier() * float(OVERLOAD_RULES.movement_penalty_percent) / 100.0
	if moved and (running or load_level > 0):
		var drain := float(LOAD_RUN_DRAIN[load_level] if running else LOAD_WALK_DRAIN[load_level])
		var base_drain := 1.0 if running else 0.0
		drain = lerpf(base_drain, drain, penalty_multiplier)
		_spend_stamina(RUN_DRAIN * drain * delta)
		if running and running_skill.record_running(delta):
			_show_skill_level("Бег", running_skill.level)
	elif attack_left <= 0.0:
		var rate := WALK_RECOVERY if moved else STAND_RECOVERY
		if resting_at != null:
			rate = BED_RECOVERY if resting_at.is_bed else SOFA_RECOVERY
		stamina = minf(stamina_limit(), stamina + rate * delta)
	if moved:
		limp = injuries.active.any(func(w): return ZOMBIE_HIT_ZONES[w.zone][0] == "legs")
		player_stride += delta * action_rate() * (19.0 if running else 13.0) * terrain_speed
		var traveled := previous.distance_to(player_position)
		_track_shoe_dirt(previous, traveled)
		player_step_distance += traveled
		var interval := RUN_STEP if running else WALK_STEP
		while player_step_distance >= interval:
			player_step_distance -= interval
			drag_foot = not drag_foot
			game_audio.play_step(false, player_position, running)
			if limp and drag_foot:
				game_audio.play_at("scuff", player_position, "PlayerSteps", 0.85 if running else 0.68, -16.0)
			_emit_player_noise(player_position, GameData.number("player.run_noise" if running else "player.walk_noise"))
		var fatigue_rate: float = FATIGUE_RULES.run_per_hour if running else FATIGUE_RULES.walk_per_hour
		var fatigue_multiplier := lerpf(1.0, float(LOAD_FATIGUE_MULTIPLIERS[load_level]), penalty_multiplier)
		_add_fatigue(fatigue_rate * fatigue_multiplier * delta / HOUR_DURATION)
		if strength_skill.record_loaded_movement(delta, load_level, running):
			_show_skill_level("Сила", strength_skill.level)
	else:
		player_stride = 0.0


func _spend_stamina(amount: float) -> void:
	stamina = maxf(0.0, stamina - amount)
	if stamina == 0.0:
		sprint_exhausted = true


func high_sadness() -> bool:
	return sadness > float(SADNESS_RULES.threshold)


func lost_control() -> bool:
	return high_sadness() and sadness_days >= float(SADNESS_RULES.days)


func action_rate() -> float:
	return 1.0 - float(SADNESS_RULES.penalty) * 0.01 if high_sadness() else 1.0


func broadcast_minutes() -> float:
	var elapsed := world_time - START_TIME
	return elapsed * 60.0 / HOUR_DURATION if elapsed < SADNESS_RULES.tv_days * DAY_DURATION else -1.0


func _home_television() -> Video:
	if sleep_until >= 0.0 or round_state != RoundState.RUNNING:
		return null
	# _add_house appends exactly one receiver per house, in the same order.
	# Interior walls do not block it. Garages and stores are separate buildings.
	for i in range(televisions.size()):
		var tv := televisions[i]
		if tv.power and house_bounds[i].has_point(player_position):
			return tv
	return null


func _advance_television(delta: float) -> void:
	var watching := _home_television() if not lost_control() else null
	var airtime := 0.0
	if watching != null and watching.tape == 0:
		var cutoff := START_TIME + float(SADNESS_RULES.tv_days) * DAY_DURATION
		airtime = clampf(cutoff - (world_time - delta), 0.0, delta)
		sadness -= float(SADNESS_RULES.tv_relief) * airtime / HOUR_DURATION
	# During a broadcast the hourly reduction replaces passive sadness growth.
	if airtime < delta:
		_advance_sadness(delta - airtime)
	for tv in televisions:
		if not tv.playing:
			continue
		var previous := tv.minutes
		tv.advance(delta * 60.0 / HOUR_DURATION)
		if tv == watching and inventory.watch_tape(tv.tape, previous, tv.minutes):
			var before := sadness
			sadness -= Inventory.sadness_relief(Inventory.Stack.new(Inventory.Product.VHS, 1, tv.tape))
			var change := ("%.1f" % (before - sadness)).trim_suffix(".0").replace(".", ",")
			_show_notice("Просмотр завершён · грусть −%s п. п." % change, 3.0)


func _advance_sadness(delta: float) -> void:
	if lost_control():
		if sleep_until >= 0.0 or player_climb != null:
			return
		var threshold := float(SADNESS_RULES.threshold)
		var remaining := sadness - float(SADNESS_RULES.drift_relief) * delta / HOUR_DURATION
		sadness = threshold if remaining <= threshold + 1.0e-8 else remaining
		if not lost_control():
			drift_left = 0.0
			drift_direction = Vector2.ZERO
			_show_notice("Управление восстановлено", 4.0)
		return
	var was_high := high_sadness()
	var days := delta / DAY_DURATION
	var growth := float(SADNESS_RULES.per_day)
	var before := sadness
	sadness += growth * days
	if not high_sadness():
		return
	if not was_high:
		# Only count the part of the simulation step above the threshold, including sleep.
		days = maxf(0.0, days - (float(SADNESS_RULES.threshold) - before) / growth)
		if notice_left <= 0.0:
			_show_notice("Сильная грусть · действия и заживление замедлены", 4.0)
	sadness_days += days
	if sadness_days + 1.0e-8 < float(SADNESS_RULES.days):
		return
	sadness_days = float(SADNESS_RULES.days)
	_cancel_activities()
	if fleet.driver != null:
		fleet.leave(self, true)
	drift_left = 0.0


func _drift_input(delta: float) -> Vector2:
	if resting_at != null:
		_stand_up()
	drift_left -= delta
	var probe := PLAYER_RADIUS * 0.75
	if drift_left > 0.0 and _can_stand(player_position + drift_direction * probe, PLAYER_RADIUS):
		return drift_direction
	# Try a full circle before waiting and retrying in a confined space.
	var angle := rng.randf_range(0.0, TAU)
	for i in range(16):
		var heading := Vector2.from_angle(angle + i * TAU / 16.0)
		if _can_stand(player_position + heading * probe, PLAYER_RADIUS):
			drift_direction = heading
			drift_left = rng.randf_range(1.5, 4.5)
			return heading
	drift_left = 0.4
	drift_direction = Vector2.ZERO
	return Vector2.ZERO


func _add_fatigue(amount: float) -> void:
	fatigue = minf(100.0, fatigue + amount * virus_fatigue_multiplier())
	if fatigue < 100.0 or sleep_until >= 0.0:
		return
	sleep_on_ground = true
	sleep_until = world_time + float(FATIGUE_RULES.sleep_hours) * HOUR_DURATION
	_cancel_activities()
	_show_notice("Ты заснул от усталости.", 2.4)


func _cancel_activities() -> void:
	placing_fence = false
	gesture = ""
	attack_left = 0.0
	hit_surface = ""
	unarmed_left = 0.0
	shove_pending = false
	player_stride = 0.0
	mouse_aim = false
	inventory.close()
	minimap.close()
	alarm_editor.hide()
	_close_world_menu()
	_clear_item_action()
	_stop_chopping()
	_stop_sawing()
	hammer_job = null
	washing = null
	_close_cooking()
	fleet.refuel = null


func _recover_fatigue(delta: float) -> void:
	if sleep_until >= 0.0:
		fatigue = maxf(0.0, fatigue - 100.0 * delta / (float(FATIGUE_RULES.sleep_hours) * HOUR_DURATION))
		if fatigue < 0.000001:
			fatigue = 0.0
	elif resting_at != null and not resting_at.is_bed:
		var minutes := delta * 60.0 / HOUR_DURATION
		fatigue = maxf(0.0, fatigue - minutes / float(FATIGUE_RULES.seat_minutes_per_point))


func fatigue_level() -> int:
	if fatigue >= float(FATIGUE_RULES.severe_threshold):
		return 2
	return 1 if fatigue >= float(FATIGUE_RULES.mild_threshold) else 0


func _fatigue_attack_multiplier() -> float:
	if fatigue > float(FATIGUE_RULES.severe_threshold):
		return FATIGUE_RULES.severe_attack_multiplier
	return float(FATIGUE_RULES.mild_attack_multiplier) if fatigue > float(FATIGUE_RULES.mild_threshold) else 1.0


func need_level(value: float) -> int:
	if value >= 80.0:
		return 3
	if value >= 60.0:
		return 2
	return 1 if value >= 30.0 else 0


func _update_health_recovery(delta: float) -> void:
	var ceiling := injuries.health_limit(MAX_HEALTH)
	if player_health >= ceiling:
		health_recovery_minutes = 0.0
		health_recovery_fraction = 0.0
		return
	var level := need_level(hunger)
	if player_health <= 0 or level >= 2:
		health_recovery_minutes = 0.0
		return
	health_recovery_minutes += delta * 60.0 / HOUR_DURATION
	var ticks := floori((health_recovery_minutes + 1.0e-8) / HEALTH_RECOVERY_INTERVAL)
	if ticks == 0:
		return
	health_recovery_minutes = maxf(0.0, health_recovery_minutes - ticks * HEALTH_RECOVERY_INTERVAL)
	var percent := FED_HEALTH_RECOVERY if level == 0 else MILD_HUNGER_HEALTH_RECOVERY
	var recovery := health_recovery_fraction + ticks * MAX_HEALTH * percent / 100.0
	var whole := floori(recovery + 1.0e-8)
	player_health = mini(ceiling, player_health + whole)
	health_recovery_fraction = 0.0 if player_health == ceiling else maxf(0.0, recovery - whole)
	if player_health == ceiling:
		health_recovery_minutes = 0.0


func _update_overload_damage(delta: float, load_level: int) -> void:
	if load_level < 3:
		overload_damage_minutes = 0.0
		return
	overload_damage_minutes += delta * 60.0 / HOUR_DURATION
	var interval: float = OVERLOAD_RULES.damage_interval_minutes
	var ticks := floori((overload_damage_minutes + 1.0e-8) / interval)
	if ticks == 0:
		return
	overload_damage_minutes = maxf(0.0, overload_damage_minutes - ticks * interval)
	var damage := MAX_HEALTH * float(OVERLOAD_RULES.damage_percent) / 100.0
	var loss := overload_damage_fraction + ticks * damage * strength_skill.overload_penalty_multiplier()
	var whole := floori(loss + 1.0e-8)
	overload_damage_fraction = maxf(0.0, loss - whole)
	player_health = maxi(0, player_health - whole)
	if player_health == 0:
		_kill_player("Герой погиб от перегруза.")


func _update_needs(delta: float) -> void:
	hunger = minf(100.0, hunger + HUNGER_PER_SECOND * delta)
	thirst = minf(100.0, thirst + THIRST_PER_SECOND * delta * virus_thirst_multiplier())
	var critical := int(hunger >= 100.0) + int(thirst >= 100.0)
	if critical == 0:
		deprivation_damage = 0.0
		return
	deprivation_damage += GameData.number("survival.deprivation_damage") * critical * delta
	var damage := floori(deprivation_damage)
	deprivation_damage -= damage
	player_health = maxi(0, player_health - damage)
	if player_health == 0:
		_kill_player("Герой погиб от обезвоживания." if thirst >= 100.0 else "Герой погиб от голода.")


func _kill_player(reason: String) -> void:
	placing_fence = false
	if round_state == RoundState.DEAD:
		return
	hit_surface = ""
	fleet.refuel = null
	if fleet.driver != null:
		fleet.leave(self, true)
	_stand_up()
	player_climb = null
	round_state = RoundState.DEAD
	player_health = 0
	death_reason = reason
	shove_pending = false
	_clear_item_action()
	_stop_chopping()
	_stop_sawing()
	hammer_job = null
	washing = null
	_close_cooking()
	minimap.close()
	alarm_editor.hide()
	_close_world_menu()
	var body := Zombie.new(player_position, _zombie_random_range(ZOMBIE_RULES.speed_min, ZOMBIE_RULES.speed_max),
		_roll_combat_stat(ZOMBIE_HEALTH, ZOMBIE_RULES.health_deviation))
	body.health = 0
	body.facing = player_facing
	fallen_player = body
	fall_time = 0.0
	body.former_player = true
	body.roams_alone = true
	body.reanimate_at = world_time + REANIMATION_MINUTES * HOUR_DURATION / 60.0
	body.loot.resize(Zombie.WEARABLE_SLOTS)
	body.loot[Zombie.HEAD_LOOT] = inventory.equipment[Inventory.HEAD_SLOT]
	body.loot[Zombie.SHIRT_LOOT] = inventory.equipment[Inventory.BODY_SLOT]
	body.loot[Zombie.JEANS_LOOT] = inventory.equipment[Inventory.LEGS_SLOT]
	body.loot[Zombie.FOOTWEAR_LOOT] = inventory.equipment[Inventory.FOOTWEAR_SLOT]
	for i in range(inventory.equipment.size()):
		if i not in [Inventory.HEAD_SLOT, Inventory.BODY_SLOT, Inventory.LEGS_SLOT, Inventory.FOOTWEAR_SLOT] and inventory.equipment[i] != null:
			body.loot.append(inventory.equipment[i])
	body.loot.append_array(inventory.pack)
	var held := _held_stack()
	if held != null:
		body.loot.append(held)
	inventory.reset()
	zombies.append(body)


func _reanimate_players() -> void:
	for zombie in zombies:
		if zombie.reanimate_at < 0.0 or world_time < zombie.reanimate_at:
			continue
		if not _can_stand(zombie.position, ZOMBIE_RADIUS):
			for offset in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				var candidate: Vector2 = zombie.position + offset * 32.0
				if _can_stand(candidate, ZOMBIE_RADIUS):
					zombie.position = candidate
					break
		zombie.reanimate_at = -1.0
		if tear_from_nearby and zombie.loot.has(action_item):
			_clear_item_action()
			_show_notice("Разбор одежды прерван.", 2.2)
		zombie.health = zombie.max_health
		zombie.fall_origin = zombie.position
		zombie.fall_facing = zombie.facing
		zombie.rise_left = ZOMBIE_RISE_TIME
		if inventory.nearby_open:
			inventory.cancel_drag()
			inventory.menu_stack = null
			_refresh_nearby_search()


func lived_minutes() -> int:
	return floori(maxf(0.0, world_time - character_started_at) * 1440.0 / DAY_DURATION + 1e-7)


func _next_spawn_delay() -> float:
	var interval: float = settings.values.spawn_seconds
	var jitter: float = ZOMBIE_RULES.spawn_jitter
	return rng.randf_range(interval * (1.0 - jitter), interval * (1.0 + jitter))


func _advance_spawns(delta: float) -> void:
	spawn_left -= delta * (NIGHT_SPAWN_RATE if is_night() else 1.0)
	if spawn_left <= 0.0:
		spawn_left = _next_spawn_delay() if _spawn_zombies(int(ZOMBIE_RULES.spawn_wave)) > 0 else float(ZOMBIE_RULES.spawn_retry)


func _spawn_zombies(count: int, locality := Rect2()) -> int:
	if not locality.has_area():
		locality = RURAL_AREA if RURAL_AREA.has_point(player_position) else SETTLEMENT_AREA
		if not locality.has_point(player_position):
			locality = Rect2(player_position, Vector2.ZERO).grow(maxf(MIN_SPAWN_DISTANCE * 1.5, 90.0 * PIXELS_PER_METER))
	var bounds := PLAY_AREA.intersection(locality).grow(-ZOMBIE_RADIUS)
	var starting_count := zombies.size()
	var loners := 0
	for i in range(count):
		loners += int(rng.randf() < float(ZOMBIE_RULES.solo_share))
	for i in range(loners):
		if not _spawn_zombie(bounds, Vector2.INF, true):
			return zombies.size() - starting_count
	while zombies.size() - starting_count < count:
		if not _spawn_zombie(bounds):
			break
		var leader := zombies.back() as Zombie
		var remaining := count - (zombies.size() - starting_count)
		var followers := mini(remaining, rng.randi_range(1, mini(4, int(ZOMBIE_RULES.group_limit) - 1)))
		for i in range(followers):
			if not _spawn_zombie(bounds, leader.position):
				break
			var member := zombies.back() as Zombie
			_join_zombie_group(leader, member)
	return zombies.size() - starting_count


func _spawn_zombie(bounds: Rect2, near_position := Vector2.INF, solitary := false) -> bool:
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
		if not _can_stand(position, ZOMBIE_RADIUS):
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


func _roll_zombie_damage() -> int:
	var base := int(ZOMBIE_RULES.damage)
	var spread := floori(base * float(ZOMBIE_RULES.damage_spread) / 100.0)
	return rng.randi_range(base - spread, base + spread) if spread > 0 else base


func _zombie_hit_weights() -> PackedFloat32Array:
	var weights := PackedFloat32Array()
	var total := 0.0
	for zone in ZOMBIE_HIT_ZONES:
		var weight := float(ZOMBIE_HIT_RULES[zone[0] + "_chance"])
		weights.append(weight)
		total += weight
	if total <= 0.0:
		weights[0] = 1.0
	return weights


func _roll_zombie_hit_zone() -> int:
	return rng.rand_weighted(ZOMBIE_HIT_WEIGHTS)


func _zombie_hit_damage(base: int, zone: int) -> int:
	return roundi(base * float(ZOMBIE_HIT_RULES[ZOMBIE_HIT_ZONES[zone][0] + "_multiplier"]))


func virus_progress() -> float:
	if virus_death_at < 0.0:
		return 0.0
	return clampf((world_time - virus_started_at) / maxf(0.001, virus_death_at - virus_started_at), 0.0, 1.0)


func body_temperature() -> float:
	return lerpf(36.6, injuries.rules.virus_temperature, virus_progress())


func virus_fatigue_multiplier() -> float:
	return lerpf(1.0, injuries.rules.virus_fatigue, virus_progress())


func virus_thirst_multiplier() -> float:
	return lerpf(1.0, injuries.rules.virus_thirst, virus_progress())


func stamina_limit() -> float:
	return MAX_STAMINA * (1.0 - virus_progress() * injuries.rules.virus_stamina_loss / 100.0)


func _try_contract_virus(kind: int) -> void:
	if virus_death_at >= 0.0:
		return
	var rules := injuries.rules
	var chance: float = [rules.virus_scratch, rules.virus_wound, rules.virus_bite][kind]
	if chance <= 0.0 or (chance < 100.0 and rng.randf() * 100.0 >= chance):
		return
	var days := rng.randf_range(rules.virus_min_days, maxf(rules.virus_min_days, rules.virus_max_days))
	virus_started_at = world_time
	virus_death_at = world_time + days * DAY_DURATION


func _receive_zombie_hit(base: int, zone: int, direction: Vector2) -> void:
	var damage := mini(player_health, _zombie_hit_damage(base, zone))
	if damage <= 0:
		return
	var kind := injuries.roll_kind(rng)
	var slot := -1
	match ZOMBIE_HIT_ZONES[zone][0]:
		"torso", "arms": slot = Inventory.BODY_SLOT
		"legs": slot = Inventory.LEGS_SLOT
		"head": slot = Inventory.HEAD_SLOT
	var blocked := false
	var broken := ""
	if slot >= 0:
		var chance := injuries.protection(inventory.equipment[slot])[kind]
		blocked = chance > 0 and rng.randi_range(1, 10000) <= chance
		broken = inventory.damage_clothing(slot, CLOTHING_WEAR_PER_HIT)
	var message := "%s · %s" % [Injuries.NAMES[kind], ZOMBIE_HIT_ZONES[zone][1]]
	if blocked:
		message += " · Одежда защитила"
	else:
		player_health -= damage
		player_climb = null
		shove_pending = false
		_leave_blood(player_position, direction, player_health == 0)
		injuries.register_hit(zone, damage, kind)
		_try_contract_virus(kind)
		message += " · −%d · C  Перевязка" % damage
	if not broken.is_empty():
		message += " · Вещь разрушена — " + broken
	_show_notice(message, 1.8)


func _inside_house(position: Vector2) -> bool:
	for shop in shop_bounds:
		if shop.has_point(position):
			return true
	for house in house_bounds:
		if house.has_point(position):
			return true
	for garage in garages:
		if garage.has_point(position):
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
			if bounds.has_point(point) and not _inside_house(point) and _can_stand(point, ZOMBIE_RADIUS):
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
	if player_climb != null:
		return
	if inventory.visible:
		inventory.close()
		return
	if resting_at != null:
		_stand_up()
		return
	nearby = _nearest_interaction()
	if nearby is Video:
		_show_tv_menu(nearby)
	elif nearby is Vehicles.Car:
		fleet.enter(self, nearby)
	elif nearby is Crop:
		var harvest := Inventory.Stack.new(nearby.product, nearby.remaining)
		var taken := inventory.take_into_pack(harvest)
		if taken == 0:
			_show_notice("Урожай не помещается в рюкзак.", 1.6)
			return
		nearby.remaining -= taken
		_gesture("pickup", 0.72, -1, nearby.rect.get_center())
		_show_notice("Собрано · %s × %d" % [Inventory.item(nearby.product).name, taken], 1.6)
	elif nearby is Storage:
		mouse_aim = false
		_gesture("search", 1.32, -1, nearby.rect.get_center())
		opened_storage = nearby
		inventory.open(nearby.title, nearby.items, nearby.capacity, nearby.freezer)
	elif nearby is TreeTarget:
		_start_chopping(nearby.tree)
	elif nearby is Zombie or nearby is GroundItem:
		_gesture("search", 1.32, -1, nearby.position)
		_open_nearby_search()
	elif nearby is Opening:
		_use_opening(nearby)
	elif nearby is RestPlace:
		_start_rest(nearby)
	elif nearby is WaterSource:
		_drink_water(nearby)
	elif nearby is Cooking.Stove:
		_open_cooking(nearby)
	elif nearby is Lighting.Room:
		nearby.lit = not nearby.lit
		light_scan_left = 0.0
		game_audio.play("click")
	elif nearby == null:
		_vault_property_fence()


func _close_world_menu() -> void:
	fleet.popup = null
	fleet.selected_pump = Rect2()
	fixture_menu_target = null
	water_menu = null


func _open_water_menu(mouse: Vector2) -> bool:
	if not VIEW_AREA.has_point(mouse):
		return false
	var point := _to_world(mouse)
	for source in water_sources:
		if source.rect.has_point(point) and _can_reach_fixture(source.rect):
			water_menu = WaterMenu.new(source, mouse, inventory)
			mouse_aim = false
			interface.queue_redraw()
			return true
	return false


func wash_seconds(stack: Inventory.Stack) -> float:
	if Inventory.is_fabric(stack.product):
		return float(SEWING_RULES.wash_piece_seconds)
	var minutes := float(SEWING_RULES.wash_item_minutes) * stack.dirt / 100.0
	return minutes * HOUR_DURATION / 60.0


func _select_water_menu(point: Vector2) -> void:
	var popup := water_menu
	if not _can_reach_fixture(popup.source.rect):
		_close_world_menu()
		return
	if popup.main.has_point(point) and point.y >= popup.main.position.y + WaterMenu.ROW:
		popup.expanded = true
		return
	_close_world_menu()
	if popup.main.has_point(point):
		_stand_up()
		_drink_water(popup.source)
		return
	if not popup.expanded or not popup.submenu.has_point(point) or popup.items.is_empty():
		return
	var row := floori((point.y - popup.submenu.position.y) / WaterMenu.ROW)
	var job := Laundry.new()
	job.source = popup.source
	if row == 0:
		job.queue.assign(popup.items)
	else:
		job.queue.append(popup.items[popup.scroll + row - 1])
	for stack in job.queue:
		job.total += stack.quantity
		job.duration += stack.quantity * wash_seconds(stack)
	job.queue.reverse()
	_stand_up()
	player_facing = player_position.direction_to(job.source.rect.get_center())
	washing = job
	game_audio.hand_work("wash")
	_start_wash_piece()


func _start_wash_piece() -> void:
	washing.next_finish += wash_seconds(washing.queue.back())
	var point := washing.source.rect.get_center()
	game_audio.play_at("water", point, "Master", 1.0, -10.0)
	_emit_player_noise(point, GameData.number("survival.sink_noise"))


func _advance_laundry(delta: float) -> void:
	if washing == null:
		return
	if round_state != RoundState.RUNNING or not _can_reach_fixture(washing.source.rect):
		washing = null
		return
	washing.elapsed += delta
	while washing.elapsed + 0.000001 >= washing.next_finish:
		var stack: Inventory.Stack = washing.queue.back()
		if not inventory.wash_one(stack):
			washing = null
			return
		washing.done += 1
		if not Inventory.is_fabric(stack.product) or stack.quantity == 0:
			washing.queue.pop_back()
		if washing.queue.is_empty():
			_show_notice("Стирка завершена · %d шт." % washing.done, 2.0)
			washing = null
			return
		_start_wash_piece()


func _fill_pot() -> void:
	var index := inventory.pack_item_index(Inventory.Product.POT)
	if index < 0:
		_show_notice("Нужна пустая кастрюля в рюкзаке.", 2.0)
		return
	var filled := Inventory.Stack.new(Inventory.Product.POT_WATER, 1)
	var extra := Inventory.unit_weight(filled) - Inventory.unit_weight(inventory.pack[index])
	if inventory.weight() + extra > Inventory.weight_limit():
		_show_notice("Кастрюля с водой превышает предел веса рюкзака.", 2.0)
		return
	inventory.take_one_from_pack(index)
	inventory.take_into_pack(filled)
	_show_notice("Кастрюля наполнена водой.", 2.0)


func _open_cooking(stove: Cooking.Stove) -> void:
	if round_state != RoundState.RUNNING or attack_left > 0.0 or unarmed_left > 0.0:
		return
	cook_stove = stove
	_select_recipe(0 if Cooking.prepared_options(inventory).is_empty() else Cooking.EGG_RECIPE)
	mouse_aim = false
	notice_left = 0.0


func _select_recipe(index: int) -> void:
	cook_recipe = index
	cook_addition = 0
	if index == Cooking.EGG_RECIPE:
		var options := Cooking.prepared_options(inventory)
		if not options.is_empty():
			cook_addition = options[0]


func _prep_click(point: Vector2) -> void:
	if Cooking.EXPAND.has_point(point):
		prep_expanded = not prep_expanded
	elif Cooking.CONFIRM.has_point(point):
		if Cooking.prepare(inventory, prep_pan, cook_addition):
			_close_cooking()
			inventory.open()
			_show_notice("Заготовка в рюкзаке. Подойдите к плите и нажмите E.", 3.0)
	else:
		for i in range(-1, Inventory.FILLINGS.size() if prep_expanded else 0):
			var product: int = Inventory.Product.EGGS if i == -1 else Inventory.FILLINGS[i]
			for delta: int in [-1, 1]:
				if Cooking.portion_rect(i, delta).has_point(point):
					if Cooking.can_adjust(inventory, cook_addition, product, delta):
						cook_addition = Inventory.adjust_portions(cook_addition, product, delta)
					return


func _cooking_click(point: Vector2) -> void:
	if Cooking.CLOSE.has_point(point):
		if prep_pan != null:
			inventory.open()
		_close_cooking()
		return
	if prep_pan != null:
		_prep_click(point)
		return
	if Cooking.BOIL_FABRIC.has_point(point):
		if inventory.fabric_to_boil() > 0 and inventory.pack_item_index(Inventory.Product.POT_WATER) >= 0:
			disinfecting = true
			cook_duration = float(SEWING_RULES.boil_seconds)
			cook_left = cook_duration
			player_facing = player_position.direction_to(cook_stove.rect.get_center())
		return
	for i in range(Cooking.RECIPES.size()):
		if Cooking.recipe_rect(i).has_point(point):
			_select_recipe(i)
			return
	if Cooking.ADDITION.has_point(point) and Cooking.RECIPES[cook_recipe][1] == Inventory.Product.PAN:
		var options: Array = Cooking.prepared_options(inventory) if cook_recipe == Cooking.EGG_RECIPE else Cooking.ADDITIONS
		if not options.is_empty():
			cook_addition = options[(options.find(cook_addition) + 1) % options.size()]
	elif Cooking.START.has_point(point) and Cooking.missing(inventory, cook_recipe, cook_addition).is_empty():
		cook_duration = cooking_seconds(cook_recipe, cook_addition)
		cook_left = cook_duration
		player_facing = player_position.direction_to(cook_stove.rect.get_center())
		cook_cutting = Cooking.needs_knife(cook_recipe, cook_addition)
		_set_cooking_sound()


func _set_cooking_sound() -> void:
	var frying: bool = Cooking.RECIPES[cook_recipe][1] == Inventory.Product.PAN
	game_audio.set_cooking_sound("cook_knife" if cook_cutting else ("cook_fry" if frying else ""))


func cooking_seconds(recipe: int, addition: int) -> float:
	return Cooking.seconds(recipe, addition) / cooking_skill.speed_multiplier()


func _advance_cooking(delta: float) -> void:
	if cook_duration <= 0.0:
		return
	cook_left -= delta
	if cook_left > 0.000001:
		if cook_cutting and cook_left <= cook_duration * 0.75:
			cook_cutting = false
			_set_cooking_sound()
		return
	if disinfecting:
		var pot := inventory.pack_item_index(Inventory.Product.POT_WATER)
		if round_state == RoundState.RUNNING and pot >= 0 and inventory.fabric_to_boil() > 0:
			inventory.take_one_from_pack(pot)
			var count := inventory.disinfect_fabric()
			_receive_pack_or_drop(Inventory.Stack.new(Inventory.Product.POT, 1))
			_show_notice("Дезинфицировано лоскутов · %d" % count, 2.5)
		_close_cooking()
		return
	var recipe: Array = Cooking.RECIPES[cook_recipe]
	var addition: int = cook_addition
	if round_state != RoundState.RUNNING or not Cooking.missing(inventory, cook_recipe, addition).is_empty():
		_close_cooking()
		return
	var meal := Inventory.Stack.new(recipe[2], 1, addition)
	if cook_recipe == Cooking.EGG_RECIPE:
		var pan := inventory.pack[inventory.pack_item_index(Inventory.Product.PAN, addition)]
		pan.variant = 0
		if addition == Inventory.EGG_MIX:
			meal.variant = 0
	else:
		var base := inventory.pack_item_index(recipe[0])
		meal.piece_grams = inventory.pack[base].piece_grams
		inventory.take_one_from_pack(base)
		if addition != 0:
			inventory.take_filling(addition, int(Inventory.item(addition).grams))
	if recipe[1] == Inventory.Product.POT_WATER:
		inventory.take_one_from_pack(inventory.pack_item_index(Inventory.Product.POT_WATER))
		_receive_pack_or_drop(Inventory.Stack.new(Inventory.Product.POT, 1))
	_receive_pack_or_drop(meal)
	_close_cooking()
	if cooking_skill.record_meal():
		_show_skill_level("Кулинария", cooking_skill.level)
	_show_notice("Готово · %s" % Inventory.display_name(meal), 2.0)


func _receive_pack_or_drop(stack: Inventory.Stack) -> void:
	inventory.take_into_pack(stack)
	if stack.quantity > 0:
		var position := _ground_drop_position()
		ground_items.append(GroundItem.new(position if position.is_finite() else player_position, stack))


func _close_cooking() -> void:
	prep_pan = null
	prep_expanded = false
	cook_addition = 0
	if cook_duration > 0.0:
		game_audio.set_cooking_sound("")
	cook_cutting = false
	disinfecting = false
	cook_stove = null
	cook_duration = 0.0
	cook_left = 0.0


func _start_chopping(tree: Vector4) -> void:
	if held_product != Inventory.Product.AXE or integrity <= 0 or chop_tree.w > 0.0 or attack_left > 0.0 or unarmed_left > 0.0:
		return
	chop_tree = tree
	var center := Vector2(tree.x, tree.y)
	player_facing = player_position.direction_to(center)
	mouse_aim = false
	var variance := float(WOODCUTTING_RULES.time_variance) / 100.0
	chop_duration = woodworking_skill.cut_time(_tree_diameter_decimeters(tree)) * rng.randf_range(1.0 - variance, 1.0 + variance)
	chop_left = chop_duration
	var strokes := maxi(1, roundi(chop_duration / CHOP_IMPACT_INTERVAL))
	chop_stroke_duration = chop_duration / (strokes - CHOP_WINDUP_PHASE)
	chop_impact_left = chop_stroke_duration * (1.0 - CHOP_WINDUP_PHASE)


func _advance_chopping(delta: float) -> void:
	if chop_tree.w <= 0.0:
		return
	if round_state != RoundState.RUNNING:
		_stop_chopping()
		return
	_add_fatigue(float(FATIGUE_RULES.chop_per_hour) * minf(delta, chop_left) / HOUR_DURATION)
	if chop_tree.w <= 0.0:
		return
	chop_left -= delta
	if chop_left <= 0.0:
		var felled := landscape.fell_tree(chop_tree)
		if felled:
			if landscape.yard_trunks.has(Vector2(chop_tree.x, chop_tree.y)):
				_update_obstacles()
			_drop_wood(chop_tree)
			if woodworking_skill.record_wood(_tree_diameter_decimeters(chop_tree)):
				_show_skill_level("Работа с деревом", woodworking_skill.level)
			_show_notice("Дерево срублено.", 2.0)
		_stop_chopping()
		if felled:
			game_audio.play_tree_chop()
		return
	chop_impact_left -= delta
	if chop_impact_left <= 0.0 and chop_left > chop_stroke_duration * 0.5:
		chop_impact_left += chop_stroke_duration
		game_audio.play_tree_chop()


func _tree_diameter_decimeters(tree: Vector4) -> float:
	return tree.z * 20.0 / PIXELS_PER_METER


func _log_diameter_decimeters(log: Inventory.Stack) -> float:
	return float(log.variant) / float(Inventory.item(Inventory.Product.LOG).grams)


func _drop_wood(tree: Vector4) -> void:
	var diameter := snappedf(_tree_diameter_decimeters(tree), 0.00001)
	var center := Vector2(tree.x, tree.y)
	var direction := center.direction_to(player_position)
	var scatter: Array[Vector2] = []
	for offset in [direction.orthogonal(), -direction.orthogonal(), direction]:
		var candidate: Vector2 = center + offset * 18.0
		if _can_stand(candidate, 3.0) and _loot_in_reach(player_position, candidate):
			scatter.append(candidate)
	var logs := maxi(1, ceili(diameter * float(WOODCUTTING_RULES.logs_per_decimeter)))
	var branches := maxi(1, ceili(diameter * float(WOODCUTTING_RULES.branches_per_decimeter)))
	var long_branches := roundi(branches * float(WOODCUTTING_RULES.long_branch_share) / 100.0)
	_drop_wood_stack(center, Inventory.Product.LOG, logs, diameter)
	_drop_wood_stack(scatter[0] if not scatter.is_empty() else center, Inventory.Product.SMALL_BRANCH, branches - long_branches, diameter)
	_drop_wood_stack(scatter[1] if scatter.size() > 1 else center, Inventory.Product.LONG_BRANCH, long_branches, diameter)
	_refresh_nearby_search()


func _drop_wood_stack(position: Vector2, product: int, quantity: int, diameter: float) -> void:
	if quantity > 0:
		var grams := maxi(1, roundi(diameter * float(Inventory.item(product).grams)))
		ground_items.append(GroundItem.new(position, Inventory.Stack.new(product, quantity, grams)))


func _start_sawing(log: Inventory.Stack, side: int) -> void:
	if saw_target != null or held_product != Inventory.Product.HANDSAW or not inventory.visible:
		return
	if round_state != RoundState.RUNNING or attack_left > 0.0 or unarmed_left > 0.0 or not inventory.has_log(log, side):
		return
	_stand_up()
	mouse_aim = false
	player_stride = 0.0
	if side == Inventory.Side.STORAGE and inventory.nearby_open:
		for ground in ground_items:
			if ground.stack == log:
				var facing := player_position.direction_to(ground.position)
				if not facing.is_zero_approx():
					player_facing = facing
				break
	saw_target = log
	saw_side = side
	saw_duration = woodworking_skill.saw_time(_log_diameter_decimeters(log))
	saw_left = saw_duration
	game_audio.start_saw()


func _advance_sawing(delta: float) -> void:
	if saw_target == null:
		return
	if round_state != RoundState.RUNNING or not inventory.visible or held_product != Inventory.Product.HANDSAW or not inventory.has_log(saw_target, saw_side):
		_stop_sawing()
		return
	saw_left -= delta
	if saw_left > 0.000001:
		return
	var log := saw_target
	var side := saw_side
	_stop_sawing()
	if not inventory.take_one_log(log, side):
		return
	var saw := Inventory.item(Inventory.Product.HANDSAW)
	var count := rng.randi_range(int(saw.boards_min), maxi(int(saw.boards_min), int(saw.boards_max)))
	var boards := Inventory.Stack.new(Inventory.Product.BOARD, count, maxi(1, floori(float(log.variant) / count)))
	inventory.take_into_pack(boards)
	if boards.quantity > 0:
		var point := _ground_drop_position()
		ground_items.append(GroundItem.new(point if point.is_finite() else _standing_position(), boards))
	_refresh_nearby_search()
	if woodworking_skill.record_wood(_log_diameter_decimeters(log)):
		_show_skill_level("Работа с деревом", woodworking_skill.level)
	_show_notice("Бревно распилено · досок: %d" % count, 2.0)


func _stop_sawing() -> void:
	if saw_target != null:
		game_audio.stop_saw()
	saw_target = null
	saw_side = Inventory.Side.NONE
	saw_left = 0.0
	saw_duration = 0.0


func _stop_chopping() -> void:
	if chop_tree.w > 0.0:
		game_audio.stop_tree_chop()
	chop_tree = Vector4.ZERO
	chop_duration = 0.0
	chop_left = 0.0
	chop_impact_left = 0.0
	chop_stroke_duration = 0.0


func chop_stroke_phase() -> float:
	return clampf(1.0 - chop_impact_left / chop_stroke_duration, 0.0, 1.0) if chop_stroke_duration > 0.0 else 0.0


func chop_shake() -> Vector2:
	if chop_tree.w <= 0.0:
		return Vector2.ZERO
	var elapsed := chop_stroke_duration - chop_impact_left
	if elapsed > chop_duration - chop_left:
		return Vector2.ZERO
	var decay := 1.0 - smoothstep(0.0, 0.33, elapsed)
	return Vector2(sin(elapsed * 53.0) * 5.0, sin(elapsed * 67.0) * 2.0) * decay


func _open_nearby_search() -> void:
	_close_world_menu()
	mouse_aim = false
	inventory.open_nearby()
	_refresh_nearby_search()


func _refresh_nearby_search() -> void:
	if not inventory.nearby_open:
		return
	var origin := _standing_position()
	var groups: Array[Inventory.NearbyGroup] = []
	for zombie in zombies:
		if zombie.has_loot() and _loot_in_reach(origin, zombie.position):
			var group := Inventory.NearbyGroup.new(zombie.get_instance_id())
			group.former_player = zombie.former_player
			for stack in zombie.loot:
				if stack != null:
					group.items.append(stack)
			groups.append(group)
	var ground_group := Inventory.NearbyGroup.new(Inventory.GROUND_GROUP)
	for ground in ground_items:
		if _loot_in_reach(origin, ground.position):
			ground_group.items.append(ground.stack)
	groups.append(ground_group)
	inventory.update_nearby(groups)


func _loot_in_reach(origin: Vector2, point: Vector2) -> bool:
	return origin.distance_squared_to(point) <= NEARBY_LOOT_RANGE * NEARBY_LOOT_RANGE and _clear_path(origin, point)


func _remove_nearby_stack(stack: Inventory.Stack) -> void:
	for ground in ground_items:
		if ground.stack == stack:
			ground_items.erase(ground)
			return
	for zombie in zombies:
		var slot := zombie.loot.find(stack)
		if slot >= 0:
			zombie.loot[slot] = null
			return


func _open_corpse_at(mouse: Vector2) -> bool:
	if not VIEW_AREA.has_point(mouse):
		return false
	var point := _to_world(mouse)
	var closest := 13.0
	var target: Zombie
	var origin := _standing_position()
	for zombie in zombies:
		if not zombie.has_loot() or not player_can_see(zombie.position):
			continue
		var distance := _corpse_distance(zombie, point)
		if distance <= closest and _loot_in_reach(origin, zombie.position):
			closest = distance
			target = zombie
	if target == null:
		return false
	_stand_up()
	_gesture("search", 1.32, -1, target.position)
	_open_nearby_search()
	return true


func _corpse_distance(zombie: Zombie, point: Vector2) -> float:
	var closest := Geometry2D.get_closest_point_to_segment(point, zombie.position - zombie.facing * 20.0, zombie.position + zombie.facing * 20.0)
	return point.distance_to(closest)


func _drink_water(source: WaterSource) -> void:
	if thirst <= 0.0:
		_show_notice("Жажды нет.", 1.2)
		return
	thirst = maxf(0.0, thirst - GameData.number("survival.sink_water"))
	_gesture("consume", 1.45, -1, source.rect.get_center())
	game_audio.play_at("water", source.rect.get_center(), "Master", 1.0, -10.0)
	_emit_player_noise(source.rect.get_center(), GameData.number("survival.sink_noise"))
	_show_notice("Ты напился из %s." % source.source_name(), 1.7)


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
	if sleep_on_ground:
		_wake_up()
	if resting_at != null:
		sleep_until = -1.0
		player_position = rest_exit_position
		resting_at = null


func _toggle_sleep() -> void:
	if sleep_on_ground:
		return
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
	sleep_on_ground = false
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
	return roundi(weather.outdoor_temperature(lerpf(float(bounds[0]), float(bounds[1]), cycle)))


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


func _nearest_fixture_at(origin: Vector2) -> RefCounted:
	var closest := INTERACT_RANGE
	var nearest: RefCounted
	for target in interactables:
		if target is DiningTable or (target is Crop and target.remaining <= 0):
			continue
		if target is Opening and not target.is_window and target.state == Opening.State.BROKEN:
			continue
		var contact := _nearest_point(target.rect, origin)
		var distance := origin.distance_to(contact)
		if distance < closest and _clear_path(origin, contact, target.rect):
			closest = distance
			nearest = target
	return nearest


func _nearest_interaction() -> RefCounted:
	if fleet.driver != null:
		return null
	var nearest := _nearest_fixture_at(player_position)
	var closest := INTERACT_RANGE if nearest == null else player_position.distance_to(_nearest_point(nearest.rect, player_position))
	var vehicle := fleet.nearby(self, closest)
	if vehicle != null:
		nearest = vehicle
		closest = vehicle.distance(player_position)
	for zombie in zombies:
		if not zombie.has_loot():
			continue
		var distance := maxf(0.0, _corpse_distance(zombie, player_position) - 9.0)
		if (nearest == null or distance < closest) and _loot_in_reach(player_position, zombie.position):
			closest = distance
			nearest = zombie
	for item in ground_items:
		var distance := player_position.distance_to(item.position)
		if (nearest == null or distance < closest) and _loot_in_reach(player_position, item.position):
			closest = distance
			nearest = item
	if held_product == Inventory.Product.AXE and integrity > 0:
		var tree := landscape.nearest_tree(player_position, minf(closest, ATTACK_RANGE))
		if tree.w > 0.0:
			var center := Vector2(tree.x, tree.y)
			var contact := center + center.direction_to(player_position) * tree.z
			if _clear_path(player_position, contact, landscape.yard_trunks.get(center, Rect2())):
				return TreeTarget.new(tree)
	return nearest


func _dismantle_limits(target: RefCounted) -> Array:
	if target is HighFence:
		return Salvage.PALISADE
	if target is Salvage.FencePanel:
		return Salvage.FENCE
	if target is Opening:
		if target.is_garage:
			return []
		if target.state == Opening.State.BROKEN:
			return Salvage.SMALL
		if target.is_gate:
			return Salvage.GATE
		return Salvage.WINDOW if target.is_window else Salvage.DOOR
	if target is DiningTable:
		return Salvage.SHELF
	if target is RestPlace:
		return Salvage.BED if target.is_bed else Salvage.SMALL if target.is_chair else Salvage.SOFA
	if target is Storage:
		match target.title:
			"Шкаф": return Salvage.CABINET
			"Кухонный шкаф": return Salvage.SOFA
			"Полка", "Овощной прилавок", HARDWARE_SMALL_GOODS, "Столовые приборы", "Кухонная утварь":
				return Salvage.SHELF
	return []


func _storage_has_items(target: RefCounted) -> bool:
	if not target is Storage:
		return false
	for stack in target.items + target.freezer:
		if stack != null and stack.quantity > 0:
			return true
	return false


func _remove_panel(panel: Salvage.FencePanel) -> void:
	var fence := panel.boundary
	property_fences.erase(fence)
	climbable_fences.erase(fence)
	var axis := 0 if fence.size.x > fence.size.y else 1
	var before := fence
	before.end[axis] = panel.rect.position[axis]
	var after := fence
	after.position[axis] = panel.rect.end[axis]
	after.end[axis] = fence.end[axis]
	for piece: Rect2 in [before, after]:
		if piece.size[axis] > 0.1:
			property_fences.append(piece)
			climbable_fences[piece] = true
	removed_panels.append(panel.rect.get_center())
	fence_gaps[panel.rect] = true


func _remove_fixture(target: RefCounted) -> void:
	if target is Salvage.FencePanel:
		_remove_panel(target)
		return
	if target is HighFence:
		target.state = Opening.State.BROKEN
		built_fences.erase(target.rect)
		return
	dismantled[target.rect] = true
	interactables.erase(target)
	if target is Opening:
		openings.erase(target)
		if target.is_gate:
			fence_gaps[target.rect] = true
		climbable_fences.erase(target.rect)
		window_rects.erase(target.rect)
		if target.curtained:
			set_window_curtain(target, false)
	elif target is Storage:
		containers.erase(target)
		if opened_storage == target:
			opened_storage = null
	elif target is DiningTable:
		dining_tables.erase(target)
	elif target is RestPlace:
		rest_places.erase(target)
	elif target is WaterSource:
		water_sources.erase(target)
	elif target is Cooking.Stove:
		stoves.erase(target)


func restore_dismantled(removed: Array, gaps: PackedVector2Array) -> void:
	var by_rect := {}
	for target in interactables:
		if target is Opening or target is Storage or target is DiningTable or target is RestPlace or target is WaterSource or target is Cooking.Stove:
			by_rect[target.rect] = target
	for rect in removed:
		if by_rect.has(rect) and not _storage_has_items(by_rect[rect]):
			_remove_fixture(by_rect[rect])
	for point in gaps:
		for fence in property_fences:
			if fence.has_point(point):
				_remove_panel(Salvage.FencePanel.new(fence, point, PIXELS_PER_METER * 2.0))
				break


func _dismantle_seconds(target: RefCounted) -> float:
	var base := 30.0
	if target is HighFence:
		base = 60.0
	elif target is Salvage.FencePanel or target is DiningTable:
		base = 35.0
	elif target is Opening and target.state != Opening.State.BROKEN:
		base = 40.0 if target.is_window or target.is_gate else 45.0
	elif target is Storage:
		if target.is_wardrobe():
			base = 50.0
		elif target.title == "Кухонный шкаф":
			base = 45.0
	elif target is RestPlace and not target.is_chair:
		base = 60.0 if target.is_bed else 50.0
	return base / woodworking_skill.speed_multiplier()


func _holding_hammer() -> bool:
	return held_product == Inventory.Product.HAMMER and integrity > 0


func _dismantle_problem(target: RefCounted) -> String:
	if _dismantle_limits(target).is_empty() or not _fixture_available(target):
		return "Объект недоступен."
	if _storage_has_items(target):
		return "Сначала заберите все вещи."
	if target is Opening and zombies.any(func(z: Zombie) -> bool: return z.climb != null and z.climb.window == target):
		return "Проём занят."
	return ""


func _prepare_hammer() -> bool:
	if _holding_hammer():
		return true
	var index := inventory.pack_item_index(Inventory.Product.HAMMER)
	if index < 0:
		_show_notice("Нужен молоток в руках или рюкзаке.", 2.4)
		return false
	_equip_pack_hand_item(index)
	return _holding_hammer()


func _dismantle(target: RefCounted) -> void:
	if hammer_job != null or round_state != RoundState.RUNNING or attack_left > 0.0 or unarmed_left > 0.0:
		return
	var problem := _dismantle_problem(target)
	if not problem.is_empty():
		_show_notice(problem, 2.4)
		return
	if not _prepare_hammer():
		return
	_stand_up()
	mouse_aim = false
	gesture = ""
	var facing := player_position.direction_to(_nearest_point(target.rect, player_position))
	if not facing.is_zero_approx():
		player_facing = facing
	hammer_job = Salvage.Job.new(target, _dismantle_seconds(target))


func _advance_hammer_job(delta: float) -> void:
	var job := hammer_job
	if job == null:
		return
	var crafting := job.product != -1
	if round_state != RoundState.RUNNING or not _holding_hammer() or (not crafting and not _fixture_available(job.target)):
		hammer_job = null
		_show_notice("Изготовление прервано." if crafting else "Разбор прерван.", 1.8)
		return
	var previous := floori(job.stroke_position())
	job.remaining = maxf(0.0, job.remaining - delta)
	if job.remaining > 0.000001:
		if floori(job.stroke_position()) > previous:
			game_audio.play_hammer_hit(_hammer_contact())
		return
	hammer_job = null
	if crafting:
		_finish_joinery(job.product)
		return
	var target := job.target
	var problem := _dismantle_problem(target)
	if not problem.is_empty():
		_show_notice(problem, 2.4)
		return
	var limits := _dismantle_limits(target)
	var parts := Salvage.roll(limits, woodworking_skill.level, rng)
	if target is Opening and target.curtained:
		parts.append(Inventory.Stack.new(Inventory.Product.SHEET, 1))
	_remove_fixture(target)
	nearby = null
	for zombie in zombies:
		if zombie.breach == target:
			zombie.breach = null
	_update_obstacles()
	var center: Vector2 = target.rect.get_center()
	game_audio.play_hammer_hit(_nearest_point(target.rect, player_position), -5.0)
	_emit_player_noise(center, WEAPON_RULES.door_noise)
	var summary := PackedStringArray()
	for stack in parts:
		summary.append("%s ×%d" % [Inventory.display_name(stack), stack.quantity])
		var point := _ground_drop_position(center)
		ground_items.append(GroundItem.new(point if point.is_finite() else player_position, stack))
	_refresh_nearby_search()
	_show_notice("На земле · " + ", ".join(summary) if not summary.is_empty() else "Разобрано · материалов не осталось", 3.0)


func _fixture_available(target: RefCounted) -> bool:
	if target is Salvage.FencePanel:
		var origin := _standing_position()
		var point := _nearest_point(target.rect, origin)
		return property_fences.has(target.boundary) and origin.distance_to(point) < INTERACT_RANGE and _clear_path(origin, point, target.boundary)
	if target is HighFence:
		return built_fences.get(target.rect) == target and _can_reach_fixture(target.rect)
	return interactables.has(target) and _can_reach_fixture(target.rect)


func _open_fixture_menu(mouse: Vector2) -> void:
	_close_world_menu()
	if not VIEW_AREA.has_point(mouse):
		return
	var point := _to_world(mouse)
	var nearest := INF
	for target in interactables:
		if target is Video and target.rect.grow(3).has_point(point) and _fixture_available(target):
			_show_tv_menu(target)
			return
		if _dismantle_limits(target).is_empty():
			continue
		var hitbox: Rect2 = target.rect.grow(5.0)
		var on_leaf := false
		if target is Opening and target.state == Opening.State.OPEN:
			var vertical: bool = target.rect.size.y > target.rect.size.x
			var axis := Vector2.LEFT if vertical else Vector2.DOWN
			var inward: Vector2 = target.house.get_center() - target.rect.get_center()
			var side := 1.0 if target.interior else signf(inward.dot(axis))
			if target.is_window:
				hitbox = hitbox.merge(Rect2(hitbox.position + axis * side * 22.0, hitbox.size))
			elif not target.is_garage and not target.is_gate:
				var pivot: Vector2 = target.rect.position + (Vector2(target.rect.size.x * 0.5, 3) if vertical else Vector2(3, target.rect.size.y * 0.5))
				on_leaf = Rect2(pivot, axis * side * 31.0).abs().grow(5.0).has_point(point)
		if not (on_leaf or hitbox.has_point(point)) or not _can_reach_fixture(target.rect):
			continue
		var gap := point.distance_squared_to(_nearest_point(target.rect, point))
		if gap < nearest:
			nearest = gap
			fixture_menu_target = target
	if fixture_menu_target == null:
		for edge: Rect2 in _local_obstacles(Rect2(point, Vector2.ZERO).grow(6.0)):
			if not edge.grow(5.0).has_point(point):
				continue
			var target: RefCounted = built_fences.get(edge)
			if target == null and property_fences.has(edge):
				target = Salvage.FencePanel.new(edge, point, PIXELS_PER_METER * 2.0)
			if target != null and _fixture_available(target):
				fixture_menu_target = target
				break
	if fixture_menu_target != null:
		var size := Vector2(FIXTURE_MENU_SIZE.x, FIXTURE_MENU_SIZE.y * fixture_actions(fixture_menu_target).size())
		var anchor := (mouse + Vector2(6, 6)).clamp(VIEW_AREA.position + Vector2.ONE * 6.0, VIEW_AREA.end - size - Vector2.ONE * 6.0)
		fixture_menu_rect = Rect2(anchor, size)
		mouse_aim = false
	interface.queue_redraw()


func _carried_tapes() -> Array[Inventory.Stack]:
	var tapes: Array[Inventory.Stack] = []
	for item in inventory.pack:
		if item.product == Inventory.Product.VHS:
			tapes.append(item)
	return tapes


func _show_tv_menu(tv: Video, page := 0) -> void:
	_close_world_menu()
	fixture_menu_target = tv
	tv.page = page
	mouse_aim = false
	var height := FIXTURE_MENU_SIZE.y * fixture_actions(tv).size()
	fixture_menu_rect = Rect2(626, 400 - height * 0.5, 430, height)
	interface.queue_redraw()


func _tv_actions(tv: Video) -> PackedStringArray:
	var rows := PackedStringArray(["Выключить телевизор" if tv.power else "Включить телевизор"])
	if not tv.vcr:
		return rows
	if tv.tape:
		rows.append("Пауза" if tv.playing else "Воспроизвести")
		rows.append("Перемотать в начало")
		rows.append("Извлечь кассету")
		return rows
	var tapes := _carried_tapes()
	if not tapes.is_empty():
		for item in tapes.slice(tv.page * Video.PAGE, (tv.page + 1) * Video.PAGE):
			rows.append("Вставить · " + Inventory.display_name(item))
		if tapes.size() > Video.PAGE:
			rows.append("Следующая страница · %d / %d" % [tv.page + 1, ceili(tapes.size() / float(Video.PAGE))])
	return rows


func _control_tv(tv: Video, index: int) -> void:
	if index == 0 or (tv.tape and index in [1, 2]):
		tv.transport(index)
	elif tv.vcr and tv.tape and index == 3:
		if inventory.take_into_pack(Inventory.Stack.new(Inventory.Product.VHS, 1, tv.tape)) == 0:
			_show_notice("В рюкзаке нет места для кассеты", 2.5)
			return
		tv.transport(2)
		tv.tape = 0
	elif tv.vcr and not tv.tape:
		var tapes := _carried_tapes()
		if tapes.is_empty():
			return
		var slot := tv.page * Video.PAGE + index - 1
		if index > Video.PAGE or slot >= tapes.size():
			_show_tv_menu(tv, (tv.page + 1) % ceili(tapes.size() / float(Video.PAGE)))
			return
		tv.tape = inventory.remove_pack_stack(inventory.pack.find(tapes[slot])).variant
		tv.minutes = 0.0
	game_audio.play("click")
	_show_tv_menu(tv)


func fixture_actions(target: RefCounted) -> PackedStringArray:
	if target is Video:
		return _tv_actions(target)
	var actions := PackedStringArray()
	if _dismantle_limits(target).is_empty():
		return actions
	if target is Opening and target.is_window:
		var action := window_action(target)
		if not action.is_empty():
			actions.append(action)
		if target.house.has_point(_standing_position()):
			actions.append("Снять простыню" if target.curtained else "Завесить простынёй")
	if _storage_has_items(target):
		actions.append("Разобрать · занято")
	elif not _holding_hammer() and inventory.pack_item_index(Inventory.Product.HAMMER) < 0:
		actions.append("Разобрать · нет молотка")
	else:
		actions.append("Разобрать · %d с" % ceili(_dismantle_seconds(target) / action_rate()))
	return actions


func _select_fixture_menu(mouse: Vector2) -> void:
	var target := fixture_menu_target
	_close_world_menu()
	if not fixture_menu_rect.has_point(mouse) or not _fixture_available(target):
		return
	var index := floori((mouse.y - fixture_menu_rect.position.y) / FIXTURE_MENU_SIZE.y)
	var actions := fixture_actions(target)
	# A window may break or change sides while the menu is open.
	if actions.size() * FIXTURE_MENU_SIZE.y != fixture_menu_rect.size.y:
		return
	if target is Video:
		_control_tv(target, index)
	elif index == actions.size() - 1:
		_dismantle(target)
	elif index < actions.size() and target is Opening and target.is_window:
		_stand_up()
		if index > 0 or window_action(target).is_empty():
			_toggle_window_curtain(target)
		elif target.state == Opening.State.OPEN:
			_close_window(target)
		else:
			_try_open_window(target)


func window_action(opening: Opening) -> String:
	if opening.state == Opening.State.OPEN:
		return "Закрыть окно"
	return "Открыть окно" if _can_try_window(opening) else ""


func set_window_curtain(opening: Opening, covered: bool) -> void:
	opening.curtained = covered
	last_sight_origin = Vector2.INF
	if covered:
		covered_windows[opening.rect] = true
	else:
		covered_windows.erase(opening.rect)
	light_scan_left = 0.0


func _toggle_window_curtain(opening: Opening) -> void:
	if not opening.house.has_point(_standing_position()):
		return
	if opening.curtained:
		set_window_curtain(opening, false)
		_receive_pack_or_drop(Inventory.Stack.new(Inventory.Product.SHEET, 1))
		_show_notice("Простыня снята.", 1.5)
		return
	var index := inventory.pack_item_index(Inventory.Product.SHEET)
	if index < 0:
		_show_notice("Нужна простыня в рюкзаке.", 1.5)
		return
	inventory.take_one_from_pack(index)
	set_window_curtain(opening, true)
	_show_notice("Окно завешено.", 1.5)


func _can_try_window(opening: Opening) -> bool:
	return opening.can_break() and (opening.state != Opening.State.JAMMED or opening.house.has_point(_standing_position()))


func _can_reach_fixture(rect: Rect2) -> bool:
	var origin := _standing_position()
	var contact := _nearest_point(rect, origin)
	return origin.distance_to(contact) < INTERACT_RANGE and _clear_path(origin, contact, rect)


func _use_opening(opening: Opening) -> void:
	if opening.is_window:
		if opening.can_climb():
			_climb_window(opening)
		else:
			_try_open_window(opening)
		return
	if opening.state == Opening.State.OPEN:
		_close_door(opening)
		return
	if not opening.can_break():
		return
	_gesture("door", 0.64, -1, opening.rect.get_center())
	if not opening.unlocked_from(player_position) and (opening.state == Opening.State.JAMMED or rng.randf() >= OPEN_CHANCE):
		opening.state = Opening.State.JAMMED
		game_audio.play_at("latch", opening.rect.get_center(), "Master")
		_show_notice("Дверь заклинило. Её можно выбить оружием.", 2.0)
		return
	opening.state = Opening.State.OPEN
	_update_obstacles(opening.rect)
	game_audio.play_at("door_open", opening.rect.get_center(), "Master")
	_emit_player_noise(opening.rect.get_center(), DOOR_RULES.open_noise)
	_show_notice("Калитка открыта." if opening.is_gate else "Дверь открыта.", 1.2)


func _close_door(door: Opening) -> void:
	for car in fleet.cars:
		if door.rect.grow(22).has_point(car.position) or door.rect.grow(22).has_point(car.position + car.heading * 24) or door.rect.grow(22).has_point(car.position - car.heading * 24):
			_show_notice("Автомобиль мешает закрыть проём.", 1.5)
			return
	if door.rect.grow(PLAYER_RADIUS).has_point(player_position) or zombies.any(
		func(zombie: Zombie) -> bool: return zombie.health > 0 and door.rect.grow(ZOMBIE_RADIUS).has_point(zombie.position)
	):
		_show_notice("Проход занят.", 1.2)
		return
	_gesture("door", 0.64, 1, door.rect.get_center())
	door.state = Opening.State.CLOSED
	_update_obstacles(door.rect)
	game_audio.play_at("door_close", door.rect.get_center(), "Master")
	_emit_player_noise(door.rect.get_center(), DOOR_RULES.close_noise)
	_show_notice("Калитка закрыта." if door.is_gate else "Дверь закрыта.", 1.2)


func _try_open_window(opening: Opening) -> void:
	if not _can_try_window(opening):
		return
	_gesture("window", 0.75, -1, opening.rect.get_center())
	var opened := opening.house.has_point(_standing_position()) or rng.randf() < OPEN_CHANCE
	opening.state = Opening.State.OPEN if opened else Opening.State.JAMMED
	game_audio.play_at("door_open" if opened else "latch", opening.rect.get_center(), "Master")
	_show_notice("Окно открыто. Нажми E, чтобы перелезть." if opened else "Снаружи окно заперто. Его можно разбить оружием.", 2.0)


func _close_window(opening: Opening) -> void:
	if zombies.any(func(zombie: Zombie) -> bool: return zombie.climb != null and zombie.climb.window == opening):
		_show_notice("Проход занят.", 1.2)
		return
	_gesture("window", 0.75, 1, opening.rect.get_center())
	opening.state = Opening.State.CLOSED
	game_audio.play_at("door_close", opening.rect.get_center(), "Master")
	_emit_player_noise(opening.rect.get_center(), DOOR_RULES.close_noise)
	_show_notice("Окно закрыто.", 1.2)


func _climb_window(opening: Opening) -> void:
	if player_climb != null:
		return
	player_climb = _start_window_climb(opening, player_position, PLAYER_RADIUS, PLAYER_VAULT_TIME)
	if player_climb == null:
		_show_notice("За окном нет места для приземления.", 1.5)
		return
	_begin_player_climb()


func _fence_cell(cursor: Vector2) -> Rect2:
	var size := PIXELS_PER_METER * 2.0
	return Rect2((cursor / size).floor() * size, Vector2.ONE * size)


func _fence_edge(cursor: Vector2) -> Rect2:
	# Lot boundaries and their panel lengths are independent of the world grid.
	var nearest := Rect2()
	var best := (PIXELS_PER_METER * 0.4) ** 2
	for gap in fence_gaps:
		if built_fences.has(gap):
			continue
		var distance := cursor.distance_squared_to(_nearest_point(gap, cursor))
		if distance < best:
			nearest = gap
			best = distance
	if nearest.has_area():
		return nearest
	var cell := _fence_cell(cursor)
	var offset := cursor - cell.get_center()
	var horizontal := absf(offset.y) >= absf(offset.x)
	var normal := Vector2.DOWN if horizontal else Vector2.RIGHT
	var span := Vector2(cell.size.x, HouseLayout.FENCE_WIDTH) if horizontal else Vector2(HouseLayout.FENCE_WIDTH, cell.size.y)
	var side := -1.0 if offset.dot(normal) < 0 else 1.0
	return Rect2(cell.get_center() + normal * side * cell.size.x * 0.5 - span * 0.5, span)


func _plan_fence(cursor: Vector2, commit := false) -> String:
	var edge := _fence_edge(cursor)
	var problem := _check_fence_edge(edge, commit)
	if not commit or not problem.is_empty():
		return problem
	placing_fence = false
	built_fences[edge] = HighFence.new(edge)
	_update_obstacles(edge)
	if woodworking_skill.add_experience(4.0):
		_show_skill_level("Работа с деревом", woodworking_skill.level)
	_show_notice("Деревянный забор построен", 1.8)
	return ""


func _check_fence_edge(edge: Rect2, consume := false) -> String:
	if not PLAY_AREA.encloses(edge) or player_position.distance_to(edge.get_center()) > PIXELS_PER_METER * 3.0:
		return "Слишком далеко"
	if not _clear_path(player_position, edge.get_center()):
		return "Нет доступа"
	if player_position.distance_to(_nearest_point(edge, player_position)) <= PLAYER_RADIUS:
		return "Отойдите от секции"
	for zombie in zombies:
		if zombie.health > 0 and zombie.position.distance_to(_nearest_point(edge, zombie.position)) <= ZOMBIE_RADIUS:
			return "Место занято"
	# Allow perpendicular fences to meet at their end posts.
	var axis := Vector2.RIGHT if edge.size.x > edge.size.y else Vector2.DOWN
	# Original lot corners share a full post, grid corners share half a post.
	var inset := axis * HouseLayout.FENCE_WIDTH * (1.0 if fence_gaps.has(edge) else 0.5)
	var middle := Rect2(edge.position + inset, edge.size - inset * 2.0)
	for obstacle: Rect2 in _local_obstacles(edge):
		if not edge.intersects(obstacle):
			continue
		var perpendicular := (edge.size.x > edge.size.y) != (obstacle.size.x > obstacle.size.y)
		if not perpendicular or middle.intersects(obstacle) or not (climbable_fences.has(obstacle) or built_fences.has(obstacle)):
			return "Место занято"
	for opening in openings:
		if edge.intersects(opening.rect):
			return "Здесь проём"
	var length := edge.size.dot(axis)
	var steps := ceili(length / 4.0)
	for i in range(steps + 1):
		var point := edge.get_center() + axis * length * (float(i) / steps - 0.5)
		if landscape.blocks(point, 4.0) or fleet.blocks(point, 4.0):
			return "Место занято"

	return _materials({Inventory.Product.LOG: 4, Inventory.Product.RAGS: 2}, consume)


func _recipe_problem(product: int) -> String:
	var guide: int = Inventory.GUIDES.find_key(product)
	if inventory.guide_progress.get(guide, 0.0) < 1.0:
		return "Прочитайте " + str(Inventory.item(guide).name)
	if woodworking_skill.level < 2:
		return "Нужен уровень 2 · Работа с деревом"
	return ""


func _hammer_contact() -> Vector2:
	if hammer_job.product != -1:
		return player_position + player_facing * 28.0
	return _nearest_point(hammer_job.target.rect, player_position)


func _joinery_duration(product: int) -> float:
	return woodworking_skill.joinery_time(60.0 if product == Inventory.Product.WOOD_DOOR else 40.0)


func _craft_joinery(product: int) -> void:
	if round_state != RoundState.RUNNING or _working_with_hands() or action_item != null or sleep_until >= 0 or fleet.driver != null or attack_left > 0 or unarmed_left > 0:
		return
	var problem := _recipe_problem(product)
	if problem.is_empty():
		problem = _materials(Inventory.RECIPES[product])
	if not problem.is_empty():
		_show_notice(problem, 2.5)
		return
	if not _prepare_hammer():
		return
	placing_fence = false
	inventory.close()
	_stand_up()
	mouse_aim = false
	gesture = ""
	hammer_job = Salvage.Job.new(null, _joinery_duration(product), product)


func _finish_joinery(product: int) -> void:
	var problem := _recipe_problem(product)
	if problem.is_empty():
		problem = _materials(Inventory.RECIPES[product], true)
	if not problem.is_empty():
		_show_notice(problem, 2.5)
		return
	game_audio.play_hammer_hit(player_position, -5.0)
	if woodworking_skill.record_joinery():
		_show_skill_level("Работа с деревом", woodworking_skill.level)
	var result := Inventory.Stack.new(product, 1)
	_receive_pack_or_drop(result)
	var where := "на земле" if result.quantity > 0 else "в рюкзаке"
	_show_notice("%s · %s" % [Inventory.display_name(result), where], 2.5)
	_refresh_nearby_search()


func _matching_gap(opening: Opening) -> bool:
	return not opening.is_gate and not opening.is_garage and dismantled.has(opening.rect) and opening.is_window == (build_product == Inventory.Product.WOOD_WINDOW)


func _joinery_problem(opening: Opening) -> String:
	if not _can_reach_fixture(opening.rect):
		return "Подойдите к проёму"
	var rect := opening.rect
	if rect.grow(PLAYER_RADIUS).has_point(player_position):
		return "Отойдите от проёма"
	for zombie in zombies:
		if zombie.health > 0 and rect.grow(ZOMBIE_RADIUS).has_point(zombie.position):
			return "Проём занят"
	for solid: Rect2 in _local_obstacles(rect):
		if rect.intersects(solid):
			return "Проём занят"
	var axis := Vector2.RIGHT if rect.size.x > rect.size.y else Vector2.DOWN
	var half := rect.size.dot(axis) * 0.5
	for offset in range(-ceili(half), ceili(half) + 1, 4):
		if fleet.blocks(rect.get_center() + axis * offset, 5.0):
			return "Проём занят"
	return _materials({build_product: 1})


func _install_joinery(point: Vector2) -> void:
	for opening in layout_openings:
		if not _matching_gap(opening) or not opening.rect.grow(8).has_point(point):
			continue
		var problem := _joinery_problem(opening)
		if not problem.is_empty():
			_show_notice(problem, 2.0)
			return
		if not _materials({build_product: 1}, true).is_empty():
			return
		dismantled.erase(opening.rect)
		opening.strength = opening.max_strength()
		opening.state = Opening.State.CLOSED
		opening.flash = 0.0
		if opening.is_window:
			window_rects[opening.rect] = true
		openings.append(opening)
		interactables.append(opening)
		placing_fence = false
		_update_obstacles(opening.rect)
		game_audio.play_hammer_hit(opening.rect.get_center())
		_show_notice("Окно установлено" if opening.is_window else "Дверь установлена", 2.0)
		return
	_show_notice("Выберите проём после разбора окна" if build_product == Inventory.Product.WOOD_WINDOW else "Выберите проём после разбора двери", 2.0)


func _materials(recipe: Dictionary, consume := false) -> String:
	var needed := recipe.duplicate()
	var materials: Array[Inventory.Stack] = []
	for item in ground_items:
		if needed.has(item.stack.product) and _loot_in_reach(player_position, item.position):
			materials.append(item.stack)
	materials.append_array(inventory.pack)
	var reserved := {}
	for stack in materials:
		var amount := mini(stack.quantity, needed.get(stack.product, 0))
		if amount > 0:
			reserved[stack] = amount
			needed[stack.product] -= amount
	if needed.values().max() > 0:
		if recipe.has(Inventory.Product.LOG):
			return "Брёвна %d/4 · тряпки %d/2" % [4 - needed[Inventory.Product.LOG], 2 - needed[Inventory.Product.RAGS]]
		var missing := PackedStringArray()
		for product in needed:
			if needed[product] > 0:
				missing.append("%s ×%d" % [Inventory.item(product).name, needed[product]])
		return "Не хватает · " + ", ".join(missing)
	if not consume:
		return ""
	for stack: Inventory.Stack in reserved:
		stack.quantity -= reserved[stack]
		if stack.quantity == 0:
			if inventory.pack.has(stack):
				inventory.pack.erase(stack)
			else:
				_remove_nearby_stack(stack)
	inventory.scroll_pack(0)
	return ""


func _vault_property_fence() -> void:
	if player_climb != null or attack_left > 0.0 or unarmed_left > 0.0 or sleep_until >= 0.0:
		return
	var climb := _nearby_fence_climb()
	if climb == null:
		return
	if stamina < FENCE_VAULT_COST:
		_show_notice("Не хватает выносливости для прыжка.", 1.4)
		return
	_stand_up()
	_spend_stamina(FENCE_VAULT_COST)
	player_climb = climb
	_begin_player_climb()


func _nearby_fence_climb() -> Climb:
	if not landscape.in_settlement(_standing_position(), FENCE_VAULT_REACH):
		return null
	var movement := _movement_input()
	var direction := player_facing if movement == Vector2.ZERO else movement
	return _find_fence_climb(_standing_position(), direction, PLAYER_RADIUS, PLAYER_FENCE_VAULT_TIME)


func _begin_player_climb() -> void:
	player_facing = player_climb.direction
	player_stride = 0.0
	player_step_distance = 0.0
	mouse_aim = false
	_update_view()


func _start_window_climb(opening: Opening, origin: Vector2, radius: float, duration: float) -> Climb:
	var landing := _window_landing(opening, origin, radius)
	if not opening.can_climb() or not _can_stand(landing, radius):
		return null
	var takeoff := _window_landing(opening, landing, radius)
	if not _can_stand(takeoff, radius) or not _clear_path(origin, takeoff):
		takeoff = origin
	return Climb.new(opening, origin, takeoff, landing, opening.rect.get_center().direction_to(landing), duration)


func _find_fence_climb(origin: Vector2, heading: Vector2, radius: float, duration: float, goal := Vector2.INF) -> Climb:
	var closest := FENCE_VAULT_REACH
	var best: Climb
	for fence: Rect2 in _local_obstacles(Rect2(origin, Vector2.ZERO).grow(FENCE_VAULT_REACH)):
		if not climbable_fences.has(fence):
			continue
		var axis := Vector2.DOWN if fence.size.x >= fence.size.y else Vector2.RIGHT
		var alignment := heading.dot(axis)
		if absf(alignment) < 0.4:
			continue
		var distance := (fence.get_center() - origin).dot(axis) / alignment
		if distance <= 0.0 or distance >= closest:
			continue
		var crossing := origin + heading * distance
		if not fence.grow(0.1).has_point(crossing):
			continue
		var direction := axis * signf(alignment)
		if goal.is_finite() and (goal - crossing).dot(direction) < radius:
			continue
		var clearance := fence.size.dot(axis) * 0.5 + radius + 3.0
		var takeoff := crossing - direction * clearance
		var landing := crossing + direction * clearance
		if not _can_stand(takeoff, radius) or not _can_stand(landing, radius):
			continue
		if not _clear_path(origin, takeoff) or not _clear_path(takeoff, landing, fence) or not _can_stand(crossing, radius, fence):
			continue
		closest = distance
		best = Climb.new(null, origin, takeoff, landing, direction, duration)
	return best


func _window_landing(opening: Opening, origin: Vector2, radius: float) -> Vector2:
	var center := opening.rect.get_center()
	var outward := Vector2.RIGHT if opening.rect.size.y > opening.rect.size.x else Vector2.DOWN
	var side := -1.0 if (origin - center).dot(outward) > 0.0 else 1.0
	return center + outward * side * (minf(opening.rect.size.x, opening.rect.size.y) * 0.5 + radius + float(DOOR_RULES.climb_clearance))


func interaction_prompt() -> String:
	if lost_control():
		if sleep_until >= 0.0:
			return "Герой спит · блуждание продолжится после сна"
		var minutes := maxi(1, ceili((sadness - SADNESS_RULES.threshold) * 60.0 / SADNESS_RULES.drift_relief - 1.0e-7))
		return ("Грусть %.1f%% · герой бродит сам · до возврата управления %d мин" % [sadness, minutes]).replace(".", ",")
	if player_climb != null:
		return ""
	if sleep_until >= 0.0:
		return "Сон от усталости" if sleep_on_ground else "Сон до утра   ·   F   Проснуться"
	if notice_left > 0.0:
		return notice
	for pump in fleet.pumps:
		if player_position.distance_squared_to(pump.get_center()) < 22500 and fleet.can_use_pump(self, pump):
			return "ПКМ по колонке   ·   Заправить автомобиль"
	if fleet.driver != null:
		return ""
	if nearby is Vehicles.Car:
		return "E   Сесть за руль   ·   ПКМ   Осмотр и багажник   ·   ЛКМ   Разбить стекло"
	if resting_at != null:
		if resting_at.dining_direction != Vector2.ZERO:
			return "E   Встать со стула"
		return "F   Спать до утра   ·   E   Встать" if resting_at.is_bed else "E   Встать с кресла" if resting_at.is_chair else "E   Встать с дивана"
	if nearby is Video:
		var model := "Телевизор с VHS" if nearby.vcr else "Телевизор"
		return "E / ПКМ   %s%s" % [model, " · " + Video.title(nearby.tape) if nearby.tape else ""]
	if nearby is RestPlace:
		if nearby.dining_direction != Vector2.ZERO:
			return "E   Сесть на стул"
		return "E   Лечь на кровать" if nearby.is_bed else "E   Сесть в кресло" if nearby.is_chair else "E   Сесть на диван"
	if nearby is Crop:
		return "E   Собрать · %s × %d" % [Inventory.item(nearby.product).name, nearby.remaining]
	if nearby is Storage:
		return "E   Обыскать · %s" % nearby.title
	if nearby is TreeTarget:
		return "E   Срубить дерево"
	if nearby is WaterSource:
		var hint := "E   Напиться   ·   ПКМ   Попить или постирать"
		if nearby.kind == WaterSource.Kind.SINK and inventory.pack_item_index(Inventory.Product.POT) >= 0:
			hint += "   ·   R   Наполнить кастрюлю"
		return hint
	if nearby is Cooking.Stove:
		return "E   Готовить на плите"
	if nearby is Lighting.Room:
		return "E   %s свет · %s" % ["Выключить" if nearby.lit else "Включить", nearby.label]
	if nearby is Zombie:
		return "E / ПКМ   Обыскать рядом" if player_can_see(nearby.position) else "E   Обыскать рядом"
	if nearby is GroundItem:
		return "E   Обыскать рядом · %s" % Inventory.display_name(nearby.stack)
	if nearby is Opening:
		if nearby.is_gate:
			return "E   Закрыть калитку" if nearby.state == Opening.State.OPEN else "E   Открыть калитку   ·   V   Перепрыгнуть"
		if nearby.is_window:
			if nearby.state == Opening.State.OPEN:
				return "E   Перелезть через окно   ·   ПКМ   Меню"
			if nearby.state == Opening.State.BROKEN:
				return "E   Перелезть через разбитое окно   ·   ПКМ   Меню"
			if nearby.house.has_point(_standing_position()):
				return "E   Открыть окно   ·   ПКМ   Меню"
			if nearby.state == Opening.State.JAMMED:
				return "Снаружи окно заперто   ·   ЛКМ   Разбить"
			return "E   Попробовать открыть окно (%d%%)   ·   ЛКМ   Разбить   ·   ПКМ   Меню" % roundi(OPEN_CHANCE * 100.0)
		if nearby.state == Opening.State.OPEN:
			return "E   Закрыть дверь"
		if nearby.unlocked_from(player_position):
			return "E   Открыть дверь"
		if nearby.state == Opening.State.JAMMED:
			return "Дверь заклинило   ·   ударов до пролома: %d" % ceili(float(nearby.strength) / WEAPON_DOOR_DAMAGE)
		return "E   Попробовать открыть дверь (%d%%)   ·   ЛКМ   Выбить" % roundi(OPEN_CHANCE * 100.0)
	return "E   Перепрыгнуть забор" if nearby == null and _nearby_fence_climb() != null else ""


func _hit_car_glass(car: Vehicles.Car, pane: int, damage: int) -> void:
	var point := car.pane_center(pane)
	var loss := maxi(1, roundi(100.0 * damage / maxf(1, DOOR_RULES.window_strength)))
	car.glass[pane] = maxi(0, car.glass[pane] - loss)
	var broken := car.glass[pane] == 0
	var state := "разбито" if broken else "%d%%" % car.glass[pane]
	_show_notice("%s · %s · %s" % [car.model.name, car.pane_name(pane), state], 1.4)
	if fleet.driver == car:
		game_audio.play_at("glass_break" if broken else "impact", point)
		impact_position = point
		impact_left = WEAPON_RULES.impact_flash
		if broken:
			_emit_player_noise(point, DOOR_RULES.window_noise)
	else:
		_register_impact(point, DOOR_RULES.window_noise, "glass", broken)


func _attack(direction: Vector2, aim := Vector2.INF) -> void:
	if round_state != RoundState.RUNNING or attack_left > 0.0 or unarmed_left > 0.0 or player_climb != null or action_item != null or chop_tree.w > 0.0 or hammer_job != null or saw_target != null or sleep_on_ground:
		return
	if not Inventory.is_weapon(held_product):
		_show_notice("Ножовка нужна для распила брёвен.", 1.4)
		return
	if integrity <= 0:
		_show_notice("Оружие сломано. Уходи от зомби.", 1.8)
		return
	if stamina < SWING_COST:
		_show_notice("Не хватает выносливости для удара.", 1.4)
		return

	_stand_up()
	_spend_stamina(SWING_COST)
	hit_surface = ""
	swing_weapon = held_product
	game_audio.play_weapon_swing(player_position, swing_weapon == Inventory.Product.AXE)
	swing_direction = direction if direction != Vector2.ZERO else player_facing
	hit_position = player_position + swing_direction * ATTACK_RANGE
	player_facing = swing_direction
	attack_duration = ATTACK_TIME * _fatigue_attack_multiplier() / action_rate()
	attack_left = attack_duration
	var best_distance := ATTACK_RANGE
	var struck_zombie: Zombie
	var struck_opening: Opening

	for zombie in zombies:
		var distance := player_position.distance_to(zombie.position)
		if zombie.health > 0 and distance < best_distance and _within_swing(zombie.position) and _clear_path(player_position, zombie.position):
			best_distance = distance
			struck_zombie = zombie

	for opening in breach_targets:
		if not opening.can_break():
			continue
		var contact := _nearest_point(opening.rect, player_position)
		var distance := player_position.distance_to(contact)
		if distance < best_distance and _within_swing(contact) and _clear_path(player_position, contact, opening.rect):
			best_distance = distance
			struck_opening = opening
			struck_zombie = null

	var struck_car: Vehicles.Car
	var pane := -1
	for car in fleet.cars:
		var contact := car.contact(player_position)
		var distance := player_position.distance_to(contact)
		if distance >= best_distance or not _clear_path(player_position, contact):
			continue
		var index := car.facing_pane(player_position)
		if aim.is_finite():
			var local := (aim - car.position).rotated(-car.heading.angle())
			for i in range(car.glass.size()):
				var rect: Rect2 = Vehicles.PANES[car.body][i]
				if rect.grow(1).has_point(local):
					index = i
					break
		var point := car.pane_center(index)
		var from := (player_position - car.position).rotated(-car.heading.angle())
		var roof := car.body == Vehicles.Body.COUPE and index == 4
		if not roof and index >= 2 and (from.y < 0) != (index % 2 == 0):
			continue
		if (index == 0 and from.x < 0) or (index == 1 and from.x > 0):
			continue
		if car.glass[index] <= 0 or not _within_swing(point) or not _clear_path(player_position, point):
			continue
		# Glass sits behind the bumpers on long beds and hoods.
		if player_position.distance_to(point) > ATTACK_RANGE + Vehicles.AXLE:
			continue
		struck_car = car
		pane = index
		best_distance = distance
	if struck_car != null:
		_hit_car_glass(struck_car, pane, WEAPON_DOOR_DAMAGE)
	elif struck_opening != null:
		var broken := _damage_opening(struck_opening, WEAPON_DOOR_DAMAGE, true)
		if broken and struck_opening is HighFence:
			_show_notice("Забор разрушен. Проход открыт.", 2.1)
		elif broken:
			_show_notice("Окно разбито. Нажми E, чтобы перелезть." if struck_opening.is_window else "Дверь выбита. Проход открыт.", 2.1)
		else:
			var label := "Забор" if struck_opening is HighFence else "Окно" if struck_opening.is_window else "Дверь"
			_show_notice("%s · прочность %d / %d" % [label, struck_opening.strength, struck_opening.max_strength()], 1.5)
		var noise: float = DOOR_RULES.window_noise if struck_opening.is_window else WEAPON_RULES.door_noise
		var material := "glass" if struck_opening.is_window else "metal" if struck_opening.is_garage else "wood"
		_register_impact(_nearest_point(struck_opening.rect, player_position), noise, material, broken)
	elif struck_zombie != null:
		var upright := struck_zombie.fall_left <= 0.0 and struck_zombie.prone_left <= 0.0
		var damage := _roll_combat_stat(WEAPON_DAMAGE, WEAPON_RULES.damage_deviation)
		_damage_zombie(struck_zombie, damage, struck_zombie.position, swing_direction)
		_register_impact(struck_zombie.position, WEAPON_RULES.hit_noise, "body")
		if upright:
			struck_zombie.position = _move(struck_zombie.position, swing_direction * float(WEAPON_RULES.knockback), ZOMBIE_RADIUS)
	_add_fatigue(float(FATIGUE_RULES.attack_points))


func _shove_or_stomp(aim: Vector2, mouse_target: bool) -> void:
	if round_state != RoundState.RUNNING or attack_left > 0.0 or unarmed_left > 0.0 or player_climb != null or action_item != null or chop_tree.w > 0.0 or hammer_job != null or saw_target != null or sleep_on_ground:
		return
	_stand_up()
	var offset := aim - player_position
	var direction := offset.normalized() if mouse_target and not offset.is_zero_approx() else player_facing
	var precise := mouse_target and offset.length_squared() <= UNARMED_REACH * UNARMED_REACH
	var foot := aim if precise else player_position + direction * UNARMED_REACH
	var downed: Zombie
	var closest_stomp := INF
	for zombie in zombies:
		if zombie.can_be_stomped():
			var contact := _stomp_target(zombie, foot, precise)
			if contact.is_finite() and player_position.distance_squared_to(contact) < closest_stomp:
				closest_stomp = player_position.distance_squared_to(contact)
				stomp_contact = contact
				downed = zombie
	player_facing = direction if downed == null else player_position.direction_to(stomp_contact)
	if player_facing.is_zero_approx():
		player_facing = direction
	stomping = downed != null
	unarmed_duration = UNARMED_TIME * _fatigue_attack_multiplier() / action_rate()
	unarmed_left = unarmed_duration
	if downed != null:
		var head_hit := stomp_contact.distance_squared_to(downed.head_position()) <= STOMP_HEAD_RADIUS * STOMP_HEAD_RADIUS
		var damage := (STOMP_HEAD_DAMAGE if head_hit else STOMP_DAMAGE) * inventory.stomp_multiplier()
		_damage_zombie(downed, damage, stomp_contact, player_facing)
		game_audio.play_at("impact", stomp_contact)
		_emit_player_noise(stomp_contact, WEAPON_RULES.hit_noise)
		if head_hit:
			_show_notice("Удар ногой в голову", 0.9)
	else:
		shove_pending = true
		shove_reach = 26.0
		var target := _shove_target(direction)
		if target != null:
			var toward := target.position - player_position
			shove_reach = clampf(toward.length() - ZOMBIE_RADIUS * 0.6, 15.0, 34.0)
			if not toward.is_zero_approx():
				player_facing = toward.normalized()
	_add_fatigue(float(FATIGUE_RULES.attack_points))


func _shove_target(direction: Vector2) -> Zombie:
	var target: Zombie
	var closest := UNARMED_REACH * UNARMED_REACH
	for zombie in zombies:
		if zombie.health <= 0 or zombie.fall_left > 0.0 or zombie.prone_left > 0.0 or zombie.rise_left > 0.0:
			continue
		var offset := zombie.position - player_position
		var distance := offset.length_squared()
		if distance <= closest and (distance < 1.0 or offset.normalized().dot(direction) >= 0.46) and _clear_path(player_position, zombie.position):
			closest = distance
			target = zombie
	return target


func _resolve_shove() -> void:
	var target := _shove_target(player_facing)
	if target == null:
		return
	var push := player_position.direction_to(target.position)
	if push.is_zero_approx():
		push = player_facing
	var contact := target.position
	target.climb = null
	target.stride = 0.0
	target.stagger_left = 0.0
	target.shove_left = 0.0
	if rng.randf() < SHOVE_FALL_CHANCE:
		_begin_zombie_fall(target, push)
		target.prone_left = ZOMBIE_PRONE_TIME
		target.position = _move(target.position, push * SHOVE_DISTANCE, ZOMBIE_RADIUS)
	else:
		target.shove_left = SHOVE_RECOIL_TIME
		target.shove_direction = push
	game_audio.play_at("impact", contact, "Impacts", 0.94, -7.0)
	_emit_player_noise(contact, WEAPON_RULES.hit_noise)


func _advance_shove_recoil(zombie: Zombie, delta: float) -> void:
	var remaining := zombie.shove_left / SHOVE_RECOIL_TIME
	zombie.shove_left = maxf(0.0, zombie.shove_left - delta)
	var next := zombie.shove_left / SHOVE_RECOIL_TIME
	var motion := zombie.shove_direction * SHOVE_DISTANCE * (remaining * remaining - next * next)
	zombie.position = _move(zombie.position, motion, ZOMBIE_RADIUS)
	zombie.hit_flash = maxf(0.0, zombie.hit_flash - delta)
	if zombie.shove_left <= 0.0:
		zombie.repath = 0.0


func _stomp_target(zombie: Zombie, aim: Vector2, precise: bool) -> Vector2:
	var head := zombie.head_position()
	var foot := aim
	if not precise:
		foot = Geometry2D.get_closest_point_to_segment(head, player_position, aim)
		if foot.distance_squared_to(head) > STOMP_HEAD_RADIUS * STOMP_HEAD_RADIUS:
			foot = Geometry2D.get_closest_point_to_segment(zombie.position, player_position, aim)
	var body := Geometry2D.get_closest_point_to_segment(foot, zombie.position - zombie.facing * 17.0, head)
	if foot.distance_squared_to(body) > 121.0 or not _clear_path(player_position, foot):
		return Vector2.INF
	return foot


func _hit_zombie_with_car(zombie: Zombie, kmh: float, direction: Vector2) -> void:
	var damage := maxf(1.0, roundf(kmh * kmh / 16.0))
	_damage_zombie(zombie, damage, zombie.position, direction, false)
	if zombie.health > 0:
		if kmh < Vehicles.KNOCKDOWN_KMH and zombie.fall_left <= 0 and zombie.prone_left <= 0 and zombie.rise_left <= 0:
			return
		if zombie.fall_left <= 0 and zombie.prone_left <= 0:
			_begin_zombie_fall(zombie, direction)
		zombie.rise_left = 0.0
		zombie.prone_left = ZOMBIE_PRONE_TIME
	var shove := minf(1.8, kmh / 36.0) * PIXELS_PER_METER
	zombie.position = _move(zombie.position, direction * shove, ZOMBIE_RADIUS)


func _damage_zombie(zombie: Zombie, damage: float, contact: Vector2, direction: Vector2, splash := true) -> void:
	if zombie.health <= 0.0:
		return
	zombie.health = maxf(0.0, zombie.health - damage)
	_leave_blood(contact, direction, zombie.health == 0, splash)
	zombie.hit_flash = WEAPON_RULES.hit_flash
	zombie.stagger_left = WEAPON_RULES.stagger
	zombie.climb = null
	zombie.shove_left = 0.0
	if zombie.health == 0:
		zombies_killed += 1
		if zombie.fall_left <= 0.0 and zombie.prone_left <= 0.0:
			_begin_zombie_fall(zombie, direction)
		zombie.prone_left = 0.0
		zombie.rise_left = 0.0
		if not zombie.former_player:
			_stock_zombie_loot(zombie)


func _begin_zombie_fall(zombie: Zombie, direction: Vector2) -> void:
	zombie.fall_left = ZOMBIE_FALL_TIME
	zombie.fall_origin = zombie.position
	zombie.fall_facing = zombie.facing
	zombie.facing = -direction
	zombie.stride = 0.0


func _advance_zombie_posture(zombie: Zombie, delta: float) -> bool:
	if zombie.fall_left <= 0.0 and zombie.prone_left <= 0.0 and zombie.rise_left <= 0.0:
		return false
	zombie.hit_flash = maxf(0.0, zombie.hit_flash - delta)
	var time := delta
	if zombie.fall_left > 0.0:
		var step := minf(time, zombie.fall_left)
		zombie.fall_left -= step
		time -= step
	if zombie.prone_left > 0.0 and time > 0.0:
		var step := minf(time, zombie.prone_left)
		zombie.prone_left -= step
		time -= step
		if zombie.prone_left == 0.0:
			if fleet.blocks(zombie.position, ZOMBIE_RADIUS):
				zombie.prone_left = 0.2
				return true
			zombie.rise_left = ZOMBIE_RISE_TIME
	if zombie.rise_left > 0.0:
		zombie.rise_left = maxf(0.0, zombie.rise_left - time)
		if zombie.rise_left == 0.0:
			zombie.facing = zombie.fall_facing
			zombie.repath = 0.0
	return true


func _track_shoe_dirt(previous: Vector2, traveled: float) -> void:
	var shoes := inventory.equipment[Inventory.FOOTWEAR_SLOT]
	if shoes == null or shoes.dirt >= 100:
		shoe_step_left = 0.0
		return
	# Sample actual travel every half metre. Audio strides can skip an entire stain.
	while shoe_step_left <= traveled:
		var point := previous.lerp(player_position, shoe_step_left / traveled)
		inventory.soil_equipment(Inventory.FOOTWEAR_SLOT, _shoe_dirt_at(point))
		shoe_step_left += PIXELS_PER_METER * 0.5
	shoe_step_left -= traveled


func _shoe_dirt_at(point: Vector2) -> int:
	var amount := 0
	for zombie in zombies:
		if zombie.health > 0.0 and zombie.prone_left <= 0.0:
			continue
		if zombie.position.distance_squared_to(point) <= 34.0 * 34.0 and _corpse_distance(zombie, point) <= 12.0:
			amount = int(SEWING_RULES.shoes_body)
			break
	# Overlapping blood and bodies count as one step, using the larger penalty.
	if amount < int(SEWING_RULES.shoes_blood):
		for stain in blood_stains:
			var radius := stain.w * 0.3 + 3.0
			if point.distance_squared_to(Vector2(stain.x, stain.y)) <= radius * radius:
				return int(SEWING_RULES.shoes_blood)
	return amount


func _leave_blood(origin: Vector2, direction: Vector2, lethal: bool, splash := true) -> void:
	if splash:
		inventory.soil_equipment(Inventory.HEAD_SLOT, int(SEWING_RULES.shirt_blood))
		inventory.soil_equipment(Inventory.BODY_SLOT, int(SEWING_RULES.shirt_blood))
		inventory.soil_equipment(Inventory.LEGS_SLOT, int(SEWING_RULES.jeans_blood))
	if blood_stains.size() >= BLOOD_STAIN_LIMIT:
		blood_stains.remove_at(0)
	var size := BLOOD_STAIN_MAX_SIZE if lethal else 42.0
	blood_stains.append(Vector4(origin.x, origin.y, direction.angle(), size))


func _within_swing(target: Vector2) -> bool:
	var offset := target - player_position
	return offset.length_squared() < 1.0 or offset.normalized().dot(swing_direction) >= float(WEAPON_RULES.swing_cone)


func _damage_opening(opening: Opening, damage: int, weapon_hit := false) -> bool:
	opening.strength = maxi(0, opening.strength - damage)
	opening.flash = DOOR_RULES.flash_seconds
	if opening.strength > 0:
		if not weapon_hit:
			game_audio.play_at("impact" if opening.is_window or opening.is_garage else "wood_hit", opening.rect.get_center())
		return false
	opening.state = Opening.State.BROKEN
	if opening is HighFence:
		built_fences.erase(opening.rect)
	if not opening.is_window:
		_update_obstacles(opening.rect)
	var sound := "glass_break" if opening.is_window else "impact" if opening.is_garage else "door_break"
	if not weapon_hit:
		game_audio.play_at(sound, opening.rect.get_center())
	return true


func _emit_player_noise(origin: Vector2, radius: float, target := Vector2.INF) -> void:
	var heard_groups := {}
	for zombie in zombies:
		if zombie.health > 0 and zombie.group_id > 0 and zombie.position.distance_squared_to(origin) < radius * radius:
			heard_groups[zombie.group_id] = true
	var destination := _standing_position() if target == Vector2.INF else target
	for zombie in zombies:
		if zombie.health > 0 and (heard_groups.has(zombie.group_id) or zombie.position.distance_squared_to(origin) < radius * radius):
			if not zombie.heard_player or zombie.target.distance_squared_to(destination) > GRID_STEP * GRID_STEP:
				zombie.repath = 0.0
			zombie.target = destination
			zombie.heard_player = true
			zombie.alert = NOISE_MEMORY


func _register_impact(contact: Vector2, noise_radius: float, surface_kind: String, broken := false) -> void:
	hit_position = contact
	hit_surface = surface_kind
	hit_broke_target = broken
	var previous_integrity := integrity
	var skill := weapon_skill()
	integrity = maxi(0, integrity - skill.wear_per_hit(WEAPON_RULES))
	var leveled_up := false
	if skill.level < BluntSkill.max_level():
		leveled_up = skill.record_hit(int(WEAPON_RULES.points_per_hit))
		if skill == blunt_skill:
			var saved := blunt_skill.save_progress()
			if saved != OK:
				push_warning("Failed to save blunt weapon skill: %s" % error_string(saved))
	_emit_player_noise(contact, noise_radius)
	if leveled_up:
		var label := "Обращение с рубящим оружием" if skill == edged_skill else "Обращение с дробящим оружием"
		_show_skill_level(label, skill.level)
	if integrity == 0:
		_show_notice("Оружие сломалось.", 3.0)
	elif previous_integrity > LOW_INTEGRITY and integrity <= LOW_INTEGRITY:
		_show_notice("Оружие скоро сломается.", 2.2)


func _update_zombie(zombie: Zombie, delta: float) -> void:
	zombie.hit_flash = maxf(0.0, zombie.hit_flash - delta)
	zombie.stagger_left = maxf(0.0, zombie.stagger_left - delta)
	zombie.door_hit_left = maxf(0.0, zombie.door_hit_left - delta)
	if zombie.climb != null:
		if zombie.climb.advance(delta):
			if _can_stand(zombie.climb.landing, ZOMBIE_RADIUS):
				zombie.position = zombie.climb.landing
				game_audio.play_step(true, zombie.position)
			zombie.climb = null
			zombie.stagger_left = 0.14
			zombie.repath = 0.0
		return
	var target_position := _standing_position()
	var distance := zombie.position.distance_to(target_position)
	var player_ray := RayHit.UNCHECKED
	var sight_distance := float(ZOMBIE_RULES.vision)
	if flashlight_active() or (fleet.driver != null and fleet.driver.lights):
		sight_distance = maxf(sight_distance, float(LIGHT_RULES.flashlight_attraction) * PIXELS_PER_METER)
	if distance < sight_distance:
		player_ray = _trace_obstacles(zombie.position, target_position, Rect2(), true)
	var sees_player := player_ray == RayHit.NONE or player_ray == RayHit.TRANSPARENT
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

	var in_reach := distance < PLAYER_RADIUS + ZOMBIE_RADIUS + float(ZOMBIE_RULES.attack_reach)
	if fleet.driver != null:
		var car := fleet.driver
		in_reach = false
		if player_ray == RayHit.NONE and distance < 80 and absf(car.speed) < 2.0:
			var pane := car.facing_pane(zombie.position)
			var window := car.pane_center(pane)
			var local := (zombie.position - car.position).rotated(-car.heading.angle())
			var reach := 46.0 if pane < 2 else 28.0
			var close := car.distance(zombie.position) <= ZOMBIE_RADIUS + float(ZOMBIE_RULES.attack_reach)
			var can_hit := close and zombie.position.distance_to(window) <= reach and _clear_path(zombie.position, window)
			if can_hit and (car.glass[pane] > 0 or pane in [0, 2, 3]):
				zombie.facing = zombie.position.direction_to(window)
				zombie.stride = 0.0
				if zombie.door_hit_left > 0:
					return
				if car.glass[pane] > 0:
					zombie.door_hit_left = DOOR_HIT_INTERVAL
					_hit_car_glass(car, pane, _roll_zombie_damage())
					return
				in_reach = true
			elif close or (local.x < 0 and (car.glass[1] == 0 or car.body == Vehicles.Body.PICKUP)):
				# Approach the cabin from the side instead of hitting through cargo.
				var side := -1 if local.y < 0 else 1
				var waypoint := Vector2(move_toward(local.x, 8, 18), side * (Vehicles.RADIUS + ZOMBIE_RADIUS + 4))
				if absf(local.y) < Vehicles.RADIUS + ZOMBIE_RADIUS:
					waypoint.x = local.x
				zombie.blocked = false
				_walk_zombie(zombie, car.position + waypoint.rotated(car.heading.angle()), zombie.speed, delta)
				return
	if player_ray == RayHit.NONE and in_reach:
		zombie.facing = zombie.position.direction_to(target_position)
		zombie.stride = 0.0
		if player_flash <= 0.0:
			game_audio.play_at("impact", player_position)
			_stop_chopping()
			_stop_sawing()
			hammer_job = null
			washing = null
			_close_cooking()
			_stand_up()
			_receive_zombie_hit(_roll_zombie_damage(), _roll_zombie_hit_zone(), zombie.facing)
			player_flash = ZOMBIE_RULES.attack_cooldown
			if fleet.driver == null:
				player_position = _move(player_position, zombie.facing * float(ZOMBIE_RULES.player_knockback), PLAYER_RADIUS)
			else:
				fleet.refuel = null
			inventory.close()
			minimap.close()
			_close_world_menu()
			alarm_editor.hide()
			if player_health == 0:
				_kill_player("Зомби настигли тебя.")
		return

	var goal_ray := player_ray if zombie.target == target_position else RayHit.UNCHECKED
	_walk_zombie(zombie, zombie.target, zombie.speed, delta, goal_ray)


func _walk_zombie(zombie: Zombie, goal: Vector2, speed: float, delta: float, goal_ray := RayHit.UNCHECKED) -> void:
	var next := goal
	var outside := not landscape.in_settlement(zombie.position)
	# Outside the navigation grids, check the immediate path to the last known target.
	if outside and zombie.alert > 0.0 and not built_fences.is_empty():
		var reach := float(ZOMBIE_RULES.door_reach)
		var ahead := zombie.position.move_toward(goal, reach + HouseLayout.FENCE_WIDTH * 0.5)
		for edge: Rect2 in _local_obstacles(Rect2(zombie.position, Vector2.ZERO).grow(reach)):
			if not built_fences.has(edge):
				continue
			var half := Vector2(edge.size.x, 0) * 0.5 if edge.size.x > edge.size.y else Vector2(0, edge.size.y) * 0.5
			if Geometry2D.segment_intersects_segment(zombie.position, ahead, edge.get_center() - half, edge.get_center() + half) != null:
				zombie.breach = built_fences[edge]
				if _try_breach(zombie):
					return
	if landscape.in_settlement(zombie.position, FENCE_VAULT_REACH):
		var climb := _find_fence_climb(zombie.position, zombie.position.direction_to(goal), ZOMBIE_RADIUS, ZOMBIE_FENCE_CLIMB_TIME, goal)
		if climb != null:
			_begin_zombie_climb(zombie, climb)
			return
	zombie.repath -= delta
	var needs_path := false
	if not outside:
		needs_path = zombie.blocked or (goal_ray != RayHit.NONE if goal_ray != RayHit.UNCHECKED else not _clear_path(zombie.position, goal))
	if needs_path:
		if zombie.repath <= 0.0:
			zombie.repath = ZOMBIE_RULES.repath_interval
			_plan_zombie_path(zombie, goal)
		if _try_breach(zombie):
			return
		while zombie.waypoint < zombie.path.size() and zombie.position.distance_to(zombie.path[zombie.waypoint]) < float(ZOMBIE_RULES.waypoint_radius):
			zombie.waypoint += 1
		if zombie.waypoint >= zombie.path.size() and landscape.in_settlement(goal):
			zombie.stride = 0.0
			zombie.blocked = false
			return
		if zombie.waypoint < zombie.path.size():
			next = zombie.path[zombie.waypoint]
	else:
		zombie.breach = null

	var direction := zombie.position.direction_to(next) if zombie.position.distance_squared_to(next) > 9.0 else Vector2.ZERO
	if outside and direction != Vector2.ZERO:
		direction = _steer_outdoors(zombie, direction)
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


func _steer_outdoors(zombie: Zombie, direction: Vector2) -> Vector2:
	var lookahead := ZOMBIE_RADIUS + 0.8 * PIXELS_PER_METER
	# Don't steer away from the target car. Actual movement still collides with it.
	var approaching_car := fleet.driver != null and zombie.alert > 0.0
	if _can_stand(zombie.position + direction * lookahead, ZOMBIE_RADIUS, Rect2(), approaching_car):
		return direction
	var side := -1.0 if direction.cross(zombie.facing) < 0.0 else 1.0
	for angle in [0.55, 1.05, 1.6, 2.2]:
		for turn in [side, -side]:
			var alternative := direction.rotated(angle * turn)
			if _can_stand(zombie.position + alternative * lookahead, ZOMBIE_RADIUS, Rect2(), approaching_car):
				return alternative
	return Vector2.ZERO


func _plan_zombie_path(zombie: Zombie, goal: Vector2) -> void:
	var can_breach := zombie.alert > 0.0
	var rural := RURAL_AREA.has_point(zombie.position)
	var normal := rural_navigation if rural else navigation
	var grid := normal
	if can_breach:
		grid = rural_breach_navigation if rural else breach_navigation
	zombie.path = grid.get_point_path(_walkable_cell(zombie.position, grid), _walkable_cell(goal, grid), true)
	zombie.waypoint = 0
	zombie.breach = null
	if not can_breach:
		return
	for i in range(1, zombie.path.size()):
		var point := zombie.path[i]
		if not normal.is_point_solid(Vector2i(((point - normal.offset) / GRID_STEP).round())):
			continue
		for opening in breach_targets:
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
		var climb := _start_window_climb(opening, zombie.position, ZOMBIE_RADIUS, ZOMBIE_CRAWL_TIME)
		if climb == null:
			return false
		_begin_zombie_climb(zombie, climb)
		return true
	if zombie.door_hit_left <= 0.0:
		zombie.door_hit_left = DOOR_HIT_INTERVAL
		zombie.alert = maxf(zombie.alert, ZOMBIE_RULES.sight_memory)
		_damage_opening(opening, int(ZOMBIE_RULES.door_damage))
	return true


func _begin_zombie_climb(zombie: Zombie, climb: Climb) -> void:
	zombie.climb = climb
	zombie.facing = climb.direction
	zombie.stride = 0.0
	zombie.blocked = false
	zombie.breach = null
	zombie.path.clear()
	zombie.waypoint = 0


func _update_obstacles(changed := Rect2()) -> void:
	obstacles.assign(walls + yard_objects + property_fences)
	for point in landscape.yard_trunks:
		if not landscape.felled_trees.has(point):
			obstacles.append(landscape.yard_trunks[point])
	obstacles.append_array(fleet.pumps)
	for crop in crops:
		if crop.fruit:
			obstacles.append(crop.rect)
	for fixture in containers:
		obstacles.append(fixture.rect)
	for tv in televisions:
		obstacles.append(tv.rect)
	for table in dining_tables:
		obstacles.append(table.rect)
	for place in rest_places:
		obstacles.append(place.rect)
	for source in water_sources:
		obstacles.append(source.rect)
	for stove in stoves:
		obstacles.append(stove.rect)
	if changed == Rect2():
		_initialize_navigation(breach_navigation, obstacles, SETTLEMENT_AREA)
		_initialize_navigation(rural_breach_navigation, obstacles, RURAL_AREA)
	# Low furniture blocks movement but does not hide zombies from the player.
	var sight_obstacles: Array[Rect2] = walls.duplicate()
	breach_targets.assign(openings)
	for edge in built_fences:
		breach_targets.append(built_fences[edge])
		obstacles.append(edge)
		sight_obstacles.append(edge)
	for opening in openings:
		if opening.is_window or opening.can_break():
			obstacles.append(opening.rect)
			if not opening.is_gate:
				sight_obstacles.append(opening.rect)
	_index_obstacles(obstacles, obstacle_buckets)
	_index_obstacles(sight_obstacles, sight_buckets)
	last_sight_origin = Vector2.INF
	if not light_switches_placed:
		for room in room_lights:
			_place_light_switch(room)
		light_switches_placed = true
	if changed == Rect2():
		_initialize_navigation(navigation, obstacles, SETTLEMENT_AREA)
		_initialize_navigation(rural_navigation, obstacles, RURAL_AREA)
	else:
		var grid := rural_navigation if RURAL_AREA.has_point(changed.get_center()) else navigation
		var dirty := _grid_cells(changed.grow(ZOMBIE_RADIUS + 1.0), grid)
		for y in range(dirty.position.y, dirty.end.y):
			for x in range(dirty.position.x, dirty.end.x):
				var cell := Vector2i(x, y)
				grid.set_point_solid(cell, not _can_stand(grid.get_point_position(cell), ZOMBIE_RADIUS + 1.0))
	for zombie in zombies:
		zombie.repath = 0.0


func _initialize_navigation(grid: AStarGrid2D, solids: Array[Rect2], district: Rect2) -> void:
	grid.clear()
	grid.region = Rect2i(Vector2i.ZERO, Vector2i(district.size / GRID_STEP))
	grid.cell_size = Vector2(GRID_STEP, GRID_STEP)
	grid.offset = district.position + Vector2.ONE * (GRID_STEP * 0.5)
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
		if not district.intersects(obstacle):
			continue
		var area := _grid_cells(obstacle.grow(radius), grid)
		for y in range(area.position.y, area.end.y):
			for x in range(area.position.x, area.end.x):
				var cell := Vector2i(x, y)
				var point := grid.get_point_position(cell)
				if point.distance_squared_to(_nearest_point(obstacle, point)) < radius * radius:
					grid.set_point_solid(cell)


func _grid_cells(area: Rect2, grid: AStarGrid2D) -> Rect2i:
	var origin := grid.offset - grid.cell_size * 0.5
	var first := Vector2i(((area.position - origin) / GRID_STEP).floor())
	var last := Vector2i(((area.end - origin) / GRID_STEP).floor()) + Vector2i.ONE
	return Rect2i(first, last - first).intersection(grid.region)


func _index_obstacles(rects: Array[Rect2], buckets: Dictionary) -> void:
	buckets.clear()
	for obstacle in rects:
		var area := _bucket_area(obstacle)
		for y in range(area.position.y, area.end.y):
			for x in range(area.position.x, area.end.x):
				var cell := Vector2i(x, y)
				if not buckets.has(cell):
					buckets[cell] = []
				buckets[cell].append(obstacle)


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
	var cell := Vector2i(((position - grid.offset) / GRID_STEP).round()).clamp(Vector2i.ZERO, last)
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


func _can_stand(position: Vector2, radius: float, ignored := Rect2(), ignore_driver := false) -> bool:
	if not PLAY_AREA.grow(-radius).has_point(position):
		return false
	if fleet.blocks(position, radius, ignore_driver):
		return false
	for obstacle in _local_obstacles(Rect2(position - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)):
		if obstacle == ignored:
			continue
		if position.distance_squared_to(_nearest_point(obstacle, position)) < radius * radius:
			return false
	return not landscape.blocks(position, radius)


func _nearest_point(rect: Rect2, point: Vector2) -> Vector2:
	return point.clamp(rect.position, rect.end)


func _clear_path(from: Vector2, to: Vector2, ignored := Rect2(), for_vision := false) -> bool:
	return _trace_obstacles(from, to, ignored, for_vision) != RayHit.OPAQUE


func _trace_obstacles(from: Vector2, to: Vector2, ignored: Rect2, check_vision: bool, buckets: Dictionary = obstacle_buckets) -> RayHit:
	var bounds := Rect2(from.min(to), (to - from).abs())
	var cells := _bucket_area(bounds)
	# Leave room for rounding in the edge tests, including rays tangent to a wall.
	var padded := bounds.grow(maxf(0.01, maxf(bounds.size.x, bounds.size.y) * 0.000002))
	var hit := RayHit.NONE
	for y in range(cells.position.y, cells.end.y):
		for x in range(cells.position.x, cells.end.x):
			var bucket = buckets.get(Vector2i(x, y))
			if bucket == null:
				continue
			for rect: Rect2 in bucket:
				if rect == ignored or not rect.intersects(padded, true):
					continue
				var opposite := rect.end
				var top_right := Vector2(opposite.x, rect.position.y)
				var bottom_left := Vector2(rect.position.x, opposite.y)
				if (rect.has_point(to)
					or Geometry2D.segment_intersects_segment(from, to, rect.position, top_right) != null
					or Geometry2D.segment_intersects_segment(from, to, top_right, opposite) != null
					or Geometry2D.segment_intersects_segment(from, to, opposite, bottom_left) != null
					or Geometry2D.segment_intersects_segment(from, to, bottom_left, rect.position) != null):
					if check_vision and ((window_rects.has(rect) and not covered_windows.has(rect)) or climbable_fences.has(rect)):
						hit = RayHit.TRANSPARENT
					else:
						return RayHit.OPAQUE
	return hit


func _show_notice(message: String, seconds: float) -> void:
	notice = message
	notice_left = seconds


func _show_skill_level(skill_name: String, level: int) -> void:
	skill_level_notices.append({
		"message": "%s · уровень %d" % [skill_name, level],
		"seconds_left": 5.0,
	})


func _advance_skill_level_notices(delta: float) -> void:
	for i in range(skill_level_notices.size() - 1, -1, -1):
		var entry := skill_level_notices[i]
		entry.seconds_left -= delta
		if entry.seconds_left <= 0.000001:
			skill_level_notices.remove_at(i)


func _vision_origin() -> Vector2:
	return player_climb.position() if player_climb != null else player_position


func _vision_direction() -> Vector2:
	if resting_at != null:
		return resting_at.facing()
	return player_facing if not player_facing.is_zero_approx() else Vector2.RIGHT


func flashlight_active() -> bool:
	if not flashlight_on or sleep_until >= 0.0 or round_state != RoundState.RUNNING:
		return false
	var flashlight := inventory.equipped_flashlight()
	return flashlight != null and flashlight.variant > 0


func _toggle_flashlight() -> void:
	var flashlight := inventory.equipped_flashlight()
	if flashlight == null:
		_show_notice("Поместите фонарик в слот аксессуара.", 1.8)
		return
	if not flashlight_on and flashlight.variant == 0:
		_show_notice("Батарейка разряжена. Замените её через ПКМ по фонарику.", 2.5)
		return
	flashlight_on = not flashlight_on
	game_audio.play("click")
	_show_notice("Фонарик включён." if flashlight_on else "Фонарик выключен.", 1.4)


func _drain_flashlight(delta: float) -> void:
	if not flashlight_on:
		return
	var flashlight := inventory.equipped_flashlight()
	if flashlight == null or flashlight.variant == 0:
		flashlight_on = false
		return
	if sleep_until >= 0.0 or round_state != RoundState.RUNNING:
		return
	var lifetime := float(Inventory.item(Inventory.Product.BATTERY).runtime_seconds)
	var drain := Inventory.FULL_FLASHLIGHT_CHARGE * delta / lifetime + flashlight_drain_fraction
	var used := floori(drain)
	flashlight_drain_fraction = drain - used
	flashlight.variant = maxi(0, flashlight.variant - used)
	if flashlight.variant == 0:
		flashlight_on = false
		flashlight_drain_fraction = 0.0
		_show_notice("Батарейка разрядилась.", 2.5)


func _replace_flashlight_battery(flashlight: Inventory.Stack) -> void:
	if flashlight.variant == Inventory.FULL_FLASHLIGHT_CHARGE:
		_show_notice("Батарейка уже полностью заряжена.", 1.8)
		return
	var index := inventory.pack_item_index(Inventory.Product.BATTERY)
	if index < 0:
		_show_notice("Нужна батарейка в рюкзаке.", 1.8)
		return
	inventory.take_one_from_pack(index)
	flashlight.variant = Inventory.FULL_FLASHLIGHT_CHARGE
	flashlight_drain_fraction = 0.0
	game_audio.play("click")
	_show_notice("Батарейка заменена · заряд 100%.", 2.0)


func _link_room_windows() -> void:
	for opening in openings:
		if not opening.is_window:
			continue
		var inside := _inside_window(opening, 4.0)
		for room in room_lights:
			if room.contains(inside):
				window_lights[opening] = room
				break


func _place_light_switch(room: Lighting.Room) -> void:
	var preferred := room.rect
	var candidates: Array[Vector2] = [preferred.get_center()]
	for region in room.sections:
		var edge := region.grow(-5.0)
		if not edge.has_area():
			continue
		for fraction in [0.25, 0.5, 0.75]:
			var point := edge.position + edge.size * float(fraction)
			candidates.append_array([
				Vector2(point.x, edge.position.y), Vector2(point.x, edge.end.y),
				Vector2(edge.position.x, point.y), Vector2(edge.end.x, point.y),
			])
	for candidate in candidates:
		if not _can_stand(candidate, 2.0):
			continue
		room.rect = Rect2(candidate - preferred.size * 0.5, preferred.size)
		for reach in [17.0, 24.0, 30.0]:
			for i in range(16):
				var point := candidate + Vector2.from_angle(i * TAU / 16.0) * float(reach)
				if room.contains(point) and _can_stand(point, PLAYER_RADIUS) and _nearest_fixture_at(point) == room:
					return
	room.rect = preferred


func _inside_window(opening: Opening, clearance: float) -> Vector2:
	return _window_landing(opening, opening.rect.get_center() * 2.0 - opening.house.get_center(), clearance)


func _attract_zombies_to_lights() -> void:
	for room in room_lights:
		if room.lit:
			_attract_to_light(room.lamp, room.lamp)
	for opening: Opening in window_lights:
		if window_lights[opening].lit and not opening.curtained:
			_attract_to_light(opening.rect.get_center(), _inside_window(opening, ZOMBIE_RADIUS), opening.rect)


func _attract_to_light(source: Vector2, target: Vector2, ignored := Rect2()) -> void:
	var radius := float(LIGHT_RULES.room_attraction) * PIXELS_PER_METER
	for zombie in zombies:
		if zombie.health <= 0 or zombie.alert > 0.0 or zombie.position.distance_squared_to(source) > radius * radius:
			continue
		if _clear_path(zombie.position, source, ignored, true):
			zombie.target = target
			zombie.alert = float(ZOMBIE_RULES.sight_memory)
			zombie.repath = 0.0


func _flashlight_distances(origin: Vector2, facing: Vector2, radius: float, half_angle: float) -> PackedFloat32Array:
	var blockers := {}
	var bounds := Rect2(origin, Vector2.ZERO).grow(radius)
	for rect: Rect2 in _local_obstacles(bounds):
		if not bounds.intersects(rect) or rect.has_point(origin) or climbable_fences.has(rect):
			continue
		if window_rects.has(rect) and not covered_windows.has(rect):
			continue
		blockers[rect] = true
	var lengths := PackedFloat32Array()
	lengths.resize(Lighting.BEAM_RAYS)
	for i in range(Lighting.BEAM_RAYS):
		var heading := facing.rotated(lerpf(-half_angle, half_angle, float(i) / (Lighting.BEAM_RAYS - 1)))
		var inverse := Vector2(
			1.0 / heading.x if absf(heading.x) > 0.00001 else 100000.0,
			1.0 / heading.y if absf(heading.y) > 0.00001 else 100000.0,
		)
		var length := radius
		for rect: Rect2 in blockers:
			length = Lighting.ray_distance(origin, inverse, rect, length)
		lengths[i] = length
	return lengths


func _visible_room_light() -> PackedVector4Array:
	var regions := PackedVector4Array()
	var visible := Rect2(camera_origin, VIEW_AREA.size)
	for room in room_lights:
		if not room.lit:
			continue
		for region in room.sections:
			if visible.intersects(region) and regions.size() < Lighting.MAX_VISIBLE_REGIONS:
				var position := region.position - camera_origin
				regions.append(Vector4(position.x, position.y, region.size.x, region.size.y))
	for opening: Opening in window_lights:
		if regions.size() >= Lighting.MAX_VISIBLE_REGIONS:
			break
		if opening.curtained or not window_lights[opening].lit:
			continue
		var outside := _window_landing(opening, opening.house.get_center(), 17.0)
		var spill := opening.rect.merge(Rect2(outside - opening.rect.size * 0.5, opening.rect.size))
		if visible.intersects(spill):
			var position := spill.position - camera_origin
			regions.append(Vector4(position.x, position.y, spill.size.x, spill.size.y))
	return regions


func player_can_see(point: Vector2) -> bool:
	var origin := _vision_origin()
	var direction := origin.direction_to(point)
	if direction.is_zero_approx():
		return true
	if direction.dot(_vision_direction()) < PLAYER_VISION_EDGE - 0.000001:
		return false
	return unobstructed_view(point)


func unobstructed_view(point: Vector2) -> bool:
	return _trace_obstacles(_vision_origin(), point, Rect2(), true, sight_buckets) != RayHit.OPAQUE


func _draw_sight_mask() -> void:
	var origin := _vision_origin()
	var view := Rect2(camera_origin, VIEW_AREA.size)
	var cells := _bucket_area(view)
	var drawn := {}
	for y in range(cells.position.y, cells.end.y):
		for x in range(cells.position.x, cells.end.x):
			var bucket = sight_buckets.get(Vector2i(x, y))
			if bucket == null:
				continue
			for rect: Rect2 in bucket:
				if drawn.has(rect) or not view.intersects(rect):
					continue
				drawn[rect] = true
				if window_rects.has(rect) and not covered_windows.has(rect):
					continue
				# Project the back edges so the wall or door itself stays visible.
				var a := rect.position
				var b := rect.end
				var tr := Vector2(b.x, a.y)
				var bl := Vector2(a.x, b.y)
				_cast_shadow(origin, a, tr, origin.y - a.y)
				_cast_shadow(origin, bl, b, b.y - origin.y)
				_cast_shadow(origin, a, bl, origin.x - a.x)
				_cast_shadow(origin, tr, b, b.x - origin.x)


func _cast_shadow(origin: Vector2, a: Vector2, b: Vector2, distance: float) -> void:
	if distance <= 0.001:
		return
	var scale_factor := VIEW_AREA.size.x / distance
	sight_mask.draw_colored_polygon(PackedVector2Array([
		a, b, b + (b - origin) * scale_factor, a + (a - origin) * scale_factor
	]), Color.WHITE)


func _camera_position() -> Vector2:
	return (_vision_origin() - VIEW_AREA.size * 0.5).clamp(PLAY_AREA.position, PLAY_AREA.end - VIEW_AREA.size).round()


func _to_world(screen: Vector2) -> Vector2:
	return screen - VIEW_AREA.position + camera_origin


func _update_surface() -> void:
	surface.visible = weather.wetness > 0.001 or weather.snow_cover > 0.001
	if not surface.visible:
		return
	var shader := surface.material as ShaderMaterial
	shader.set_shader_parameter("wetness", weather.wetness)
	shader.set_shader_parameter("snow_cover", weather.snow_cover)
	shader.set_shader_parameter("rain", weather.rain)
	shader.set_shader_parameter("elapsed", world_time)
	shader.set_shader_parameter("offset", Vector2(layout_seed % 1024, (layout_seed >> 10) % 1024))
	var visible_area := Rect2(camera_origin, VIEW_AREA.size).grow(25)
	var pavement := PackedVector4Array()
	if visible_area.intersects(SETTLEMENT_AREA) or visible_area.intersects(RURAL_AREA) or visible_area.intersects(HIGHWAY):
		for group in [settlement_roads, garage_driveways, property_walkways, fleet.stations]:
			for rect: Rect2 in group:
				if visible_area.intersects(rect) and pavement.size() < 24:
					pavement.append(Vector4(rect.position.x, rect.position.y, rect.end.x, rect.end.y))
	shader.set_shader_parameter("paved_count", pavement.size())
	if not pavement.is_empty():
		pavement.resize(24)
		shader.set_shader_parameter("paved", pavement)
	surface.queue_redraw()


func _parked_headlights(darkness: float) -> void:
	var beams := PackedVector4Array()
	var lengths := PackedFloat32Array()
	if darkness > 0.0:
		var radius := 22.0 * PIXELS_PER_METER
		var visible_area := Rect2(camera_origin, VIEW_AREA.size).grow(radius)
		for car in fleet.cars:
			if car == fleet.driver or not car.lights or not visible_area.has_point(car.position):
				continue
			var p := car.position - camera_origin
			beams.append(Vector4(p.x, p.y, car.heading.x, car.heading.y))
			lengths.append_array(_flashlight_distances(car.position, car.heading, radius, deg_to_rad(24.0)))
			if beams.size() == 4:
				break
	night_material.set_shader_parameter("parked_count", beams.size())
	if not beams.is_empty():
		beams.resize(4)
		lengths.resize(4 * Lighting.BEAM_RAYS)
		night_material.set_shader_parameter("parked_beams", beams)
		night_material.set_shader_parameter("parked_lengths", lengths)


func _update_view() -> void:
	camera_origin = _camera_position()
	if fleet.selected_pump.has_area() and (round_state != RoundState.RUNNING or not fleet.can_use_pump(self, fleet.selected_pump)):
		_close_world_menu()
	if fleet.popup != null and not fleet.reachable(self, fleet.popup):
		_close_world_menu()
	if water_menu != null and (round_state != RoundState.RUNNING or not _can_reach_fixture(water_menu.source.rect)):
		_close_world_menu()
	if fixture_menu_target != null and (round_state != RoundState.RUNNING or not _fixture_available(fixture_menu_target)
			or fixture_actions(fixture_menu_target).size() * FIXTURE_MENU_SIZE.y != fixture_menu_rect.size.y):
		_close_world_menu()
	minimap.observe(player_position, player_facing)
	world.position = -camera_origin
	if last_sight_origin != _vision_origin():
		last_sight_origin = _vision_origin()
		var view := Rect2(camera_origin, VIEW_AREA.size)
		sight_fog.visible = SETTLEMENT_AREA.intersects(view) or RURAL_AREA.intersects(view)
		if sight_fog.visible:
			sight_mask.position = world.position * sight_mask.scale
			sight_mask.queue_redraw()
			occlusion.render_target_update_mode = SubViewport.UPDATE_ONCE
	terrain.position = world.position
	surface.position = world.position
	terrain.queue_redraw()
	game_audio.set_listener(player_position)
	weather.update(world_time, DAY_DURATION, calendar_start, layout_seed)
	_update_surface()
	var world_audible := not menu.visible and round_state == RoundState.RUNNING
	var tv := _home_television() if world_audible else null
	if tv != null and (tv.playing if tv.tape else broadcast_minutes() >= 0.0):
		var meters := player_position.distance_to(tv.rect.get_center()) / PIXELS_PER_METER
		game_audio.set_television(true, meters)
	else:
		game_audio.set_television(false)
	var driver := fleet.driver
	var engine_volume := 0.0
	var engine_speed := 0.0
	if world_audible:
		if driver != null and driver.running:
			engine_volume = 1.0
			engine_speed = driver.speed
		else:
			for car in fleet.cars:
				if car.running:
					var distance := player_position.distance_to(car.position)
					engine_volume = maxf(engine_volume, 1.0 - distance / (15.0 * PIXELS_PER_METER))
	var on_gas := driver != null and driver.running and driver.accelerating
	game_audio.set_engine(engine_volume > 0.0, engine_speed, engine_volume, on_gas)
	var rain := weather.rain if world_audible else 0.0
	var lightning := weather.lightning_id if world_audible else -1
	game_audio.set_weather(rain, (rain > 0.01 or lightning != -1) and _inside_house(player_position), lightning)
	var darkness := night_darkness() * (1.0 - weather.flash)
	var focus_active := round_state == RoundState.RUNNING and PLAYER_VISION_DEGREES < 360.0
	var room_regions := _visible_room_light()
	night_shade.visible = darkness > 0.0 or focus_active or not room_regions.is_empty()
	if night_shade.visible:
		var origin := _vision_origin()
		var direction := _vision_direction()
		var headlights := fleet.driver != null and fleet.driver.lights
		var beam_active := darkness > 0.0 and (headlights or flashlight_active())
		var radius := (22.0 if headlights else float(LIGHT_RULES.flashlight_range)) * PIXELS_PER_METER
		var half_angle := deg_to_rad(24.0 if headlights else float(LIGHT_RULES.flashlight_angle) * 0.5)
		night_material.set_shader_parameter("darkness", darkness)
		night_material.set_shader_parameter("near_darkness", GameData.number("night.dark_near"))
		night_material.set_shader_parameter("far_darkness", GameData.number("night.dark_far"))
		night_material.set_shader_parameter("night_blackout", float(LIGHT_RULES.night_blackout))
		night_material.set_shader_parameter("night_radius", float(LIGHT_RULES.night_radius_m) * PIXELS_PER_METER)
		night_material.set_shader_parameter("observer", origin - camera_origin)
		night_material.set_shader_parameter("view_size", VIEW_AREA.size)
		night_material.set_shader_parameter("view_direction", direction)
		night_material.set_shader_parameter("view_edge", PLAYER_VISION_EDGE)
		night_material.set_shader_parameter("peripheral_shade", 0.16 if focus_active else 0.0)
		night_material.set_shader_parameter("room_count", room_regions.size())
		if not room_regions.is_empty():
			room_regions.resize(Lighting.MAX_VISIBLE_REGIONS)
			night_material.set_shader_parameter("room_regions", room_regions)
		night_material.set_shader_parameter("beam_active", beam_active)
		_parked_headlights(darkness)
		night_material.set_shader_parameter("headlights", headlights)
		if beam_active:
			night_material.set_shader_parameter("beam_radius", radius)
			night_material.set_shader_parameter("beam_angle", half_angle)
			night_material.set_shader_parameter("beam_lengths", _flashlight_distances(origin, direction, radius, half_angle))
	player_panel.visible = inventory.visible and round_state == RoundState.RUNNING and not menu.visible and saw_target == null and (action_item == null or _tearing_clothes())
	if player_panel.visible:
		player_panel.position = inventory.panel_offset
		player_panel.queue_redraw()
	world.queue_redraw()
	interface.queue_redraw()


func _draw_world() -> void:
	art.render_world(self, world)


func _draw_player_panel() -> void:
	art.render_player_panel(self, player_panel)


func _draw_interface() -> void:
	art.render_interface(self, interface)
