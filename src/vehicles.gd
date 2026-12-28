extends RefCounted

const Inventory = preload("res://inventory.gd")
const PART_NAMES := ["Двигатель", "Тормоза", "Коробка передач", "Багажник", "Бензобак", "Аккумулятор"]
const STALL_INTERVAL := 10.0
const STALL_CHANCE := 0.25
const HEADLIGHT_HOURS := 5.0
const CHARGING_HOURS := 2.0
const START_COST := 0.5
const LEGACY_PAINT := ["#7d3733", "#476175", "#aaa99e", "#405448", "#b38b4b", "#383b43", "#7b857d"]
enum Body { SEDAN, COUPE, PICKUP, SUV, VAN }
# Ratings at full condition. Speed in km/h, tank in litres, cargo in kg.
const MODELS := [
	{name="Седан", speed=66.6, tank=60, cargo=60, acceleration=1.0, steering=1.0, brakes=1.0, consumption=1.0},
	{name="Купе", speed=90.0, tank=50, cargo=35, acceleration=1.35, steering=1.18, brakes=1.15, consumption=0.90},
	{name="Пикап", speed=63.0, tank=80, cargo=180, acceleration=0.87, steering=0.82, brakes=0.86, consumption=1.35},
	{name="Внедорожник", speed=72.0, tank=90, cargo=110, acceleration=1.08, steering=0.94, brakes=0.96, consumption=1.45},
	{name="Фургон", speed=54.0, tank=75, cargo=250, acceleration=0.72, steering=0.74, brakes=0.78, consumption=1.25},
]
const CONTROLS := [Rect2(235, 703, 94, 80), Rect2(807, 703, 80, 80), Rect2(894, 703, 71, 80)]
const MENU_SIZE := Vector2(282, 154)
const ROW := 36.0
const RADIUS := 22.0
const AXLE := 24.0
const CELL := 256.0
const SPAWN_DENSITY := 2.0 / 3.0
const MIN_IMPACT_KMH := 3.0
const KNOCKDOWN_KMH := 10.0
const STEERING_THRESHOLD := 20
const INSPECTION_SIZE := Vector2(606, 418)
const WHEELS := ["Переднее левое", "Переднее правое", "Заднее левое", "Заднее правое"]
const GLASS_NAMES := ["Лобовое", "Заднее", "Переднее левое", "Переднее правое", "Заднее левое", "Заднее правое"]
# Local coordinates, nose to the right. The coupe's fifth pane is the sunroof.
const PANES := [
	[Rect2(11,-15,13,30), Rect2(-31,-15,12,30), Rect2(-4,-20,18,4), Rect2(-4,16,18,4), Rect2(-21,-20,15,4), Rect2(-21,16,15,4)],
	[Rect2(5,-15,18,30), Rect2(-34,-15,19,30), Rect2(-16,-20,25,4), Rect2(-16,16,25,4), Rect2(-10,-10,11,20)],
	[Rect2(15,-15,10,30), Rect2(-9,-14,5,28), Rect2(-4,-20,19,4), Rect2(-4,16,19,4)],
	[Rect2(12,-15,12,30), Rect2(-42,-15,9,30), Rect2(-4,-20,18,4), Rect2(-4,16,18,4), Rect2(-32,-20,26,4), Rect2(-32,16,26,4)],
	[Rect2(23,-15,13,30), Rect2(-45,-15,5,30), Rect2(8,-20,17,4), Rect2(8,16,17,4)],
]

class Car:
	var position: Vector2
	var heading: Vector2
	var paint: Color
	var body := Body.SEDAN
	var model: Dictionary:
		get: return MODELS[body]
	var parts := PackedInt32Array()
	var tires := PackedInt32Array([100,100,100,100])
	var suspension := PackedInt32Array([100,100,100,100])
	var glass := PackedInt32Array()
	var fuel := 0.0
	var charge := 100.0
	var noise_left := 0.0
	var speed := 0.0 # Signed metres per second.
	var steering := 0.0
	var running := false
	var accelerating := false
	var stall_elapsed := 0.0
	var lights := false
	var braking := false
	var cargo: Array[Inventory.Stack] = []

	func initial_charge() -> float:
		return float(25 + posmod(hash([paint, position, body, "charge"]), 76))

	func start_chance() -> float:
		return sqrt(charge * parts[5]) / 100.0

	func toggle_engine() -> String:
		stall_elapsed = 0.0
		noise_left = 0.0
		if running:
			running = false
			return ""
		if fuel <= 0.0:
			return "Бак пуст."
		if parts[5] == 0:
			return "Аккумулятор неисправен."
		if charge <= 0.0:
			return "Аккумулятор разряжен."
		var chance := start_chance()
		charge = maxf(0.0, charge - START_COST)
		running = chance >= 1.0 or randf() < chance
		if running:
			return ""
		if charge == 0.0:
			lights = false
			return "Аккумулятор разряжен."
		return "Не удалось завести. Шанс запуска — %d%%. Повторите по R." % roundi(start_chance() * 100)

	func update_power(delta: float, hour_duration: float) -> String:
		var hours := delta / hour_duration
		if running:
			var rate := (0.002 + absf(speed) * 0.0025) * consumption()
			var elapsed := minf(delta, fuel / rate)
			charge = minf(100.0, charge + 100.0 * elapsed / (hour_duration * CHARGING_HOURS))
			fuel = maxf(0.0, fuel - delta * rate)
			if fuel <= 0.0:
				running = false
				return "Топливо закончилось."
			if check_stall(delta):
				return "Двигатель заглох. Нажмите R, чтобы завести снова."
		elif lights:
			charge = maxf(0.0, charge - 100.0 * hours / HEADLIGHT_HOURS)
			if charge <= 0.0:
				lights = false
				return "Аккумулятор разряжен. Фары погасли."
		return ""

	func check_stall(delta: float) -> bool:
		if not running or parts[0] >= 20 or parts[2] >= 20:
			stall_elapsed = 0.0
			return false
		stall_elapsed += delta
		while stall_elapsed >= STALL_INTERVAL:
			stall_elapsed -= STALL_INTERVAL
			if randf() < STALL_CHANCE:
				stall_elapsed = 0.0
				running = false
				return true
		return false

	func init_condition() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([position, paint, body])
		for i in range(4):
			tires[i] = rng.randi_range(1, 100)
			suspension[i] = rng.randi_range(1, 100)
		glass.resize(PANES[body].size())
		for i in range(glass.size()):
			glass[i] = rng.randi_range(50, 100)

	func pane_name(index: int) -> String:
		return "Стекло люка" if body == Body.COUPE and index == 4 else GLASS_NAMES[index]

	func pane_center(index: int) -> Vector2:
		var rect: Rect2 = PANES[body][index]
		return position + rect.get_center().rotated(heading.angle())

	func facing_pane(from: Vector2) -> int:
		var p := (from - position).rotated(-heading.angle())
		if absf(p.x) > 24 and absf(p.x) > 1.4 * absf(p.y):
			return 0 if p.x > 0 else 1
		var rear := glass.size() == 6 and p.x < -5
		return (4 if rear else 2) + (1 if p.y > 0 else 0)

	func wheel_quality(values: PackedInt32Array) -> float:
		return (values[0] + values[1] + values[2] + values[3]) / 400.0

	func tank() -> float:
		return model.tank * ((25.0 + parts[4] * 0.35) / 60.0)

	func capacity() -> int:
		return roundi(model.cargo * (250 + parts[3] * 7.5))

	func top_speed() -> float:
		return model.speed / 3.6 * ((5.0 + 0.083 * parts[0] + 0.052 * parts[2]) / 18.5)

	func acceleration() -> float:
		return model.acceleration * (0.65 + parts[0] * 0.023 + parts[2] * 0.012) * (0.8 + 0.2 * wheel_quality(tires))

	func steering_condition() -> float:
		var base := (7.0 * parts[2] + 6.0 * parts[1]) / 1300.0
		return base * (0.65 + 0.15 * wheel_quality(tires) + 0.2 * wheel_quality(suspension))

	func handling_percent() -> int:
		return roundi(100.0 * model.steering * steering_condition())

	func steer(delta: float, input_x: float) -> float:
		# Keep the original steering floor even when both parts are destroyed.
		var base: float = model.steering * (0.35 + 0.65 * steering_condition())
		var response := 2.0 + base * 3.0
		var curvature := base * 0.32 / (1.0 + absf(speed) * 0.085)
		var rating := handling_percent()
		var target := signf(input_x)
		if rating >= STEERING_THRESHOLD:
			var quality := clampf(inverse_lerp(STEERING_THRESHOLD, 100, rating), 0.0, 1.0)
			response *= lerpf(2.0, 2.8, quality)
			if target == 0.0 or target * steering < 0.0:
				response *= 1.35
			# Tight parking turns, less extra steering lock at highway speeds.
			var fast := smoothstep(5.0, 18.0, absf(speed))
			curvature *= lerpf(1.55 + 0.35 * quality, 1.2 + 0.1 * quality, fast)
		steering = move_toward(steering, target, delta * response)
		return steering * curvature

	func braking_power() -> float:
		return model.brakes * (2.0 + 0.072 * parts[1]) * (0.7 + 0.3 * wheel_quality(tires))

	func consumption() -> float:
		return model.consumption * (1.0 + (100 - parts[4]) * 0.006)

	func damage(kmh: float, rear: bool, solid: bool, contact_point: Vector2) -> void:
		var loss := maxi(1, roundi(kmh * kmh / (90.0 if solid else 500.0)))
		var primary := 3 if rear else 0
		var secondary := 4 if rear else 2
		parts[primary] = maxi(0, parts[primary] - loss)
		parts[secondary] = maxi(0, parts[secondary] - roundi(loss * 0.45))
		parts[1] = maxi(0, parts[1] - roundi(loss * 0.2))
		if not rear:
			parts[5] = maxi(0, parts[5] - roundi(loss * 0.35))
		var side := heading.cross(contact_point - position)
		for wheel in ([2, 3] if rear else [0, 1]):
			var factor := 0.35 if absf(side) > 5 and (wheel % 2 == 1) != (side > 0) else 1.0
			tires[wheel] = maxi(0, tires[wheel] - roundi(loss * factor * 0.35))
			suspension[wheel] = maxi(0, suspension[wheel] - roundi(loss * factor * 0.65))
		fuel = minf(fuel, tank())

	func contact(point: Vector2) -> Vector2:
		var axis := position + heading * clampf((point - position).dot(heading), -AXLE, AXLE)
		return axis + (point - axis).limit_length(RADIUS)

	func distance(point: Vector2) -> float:
		return point.distance_to(contact(point))

	func contains(point: Vector2) -> bool:
		var local := point - position
		return absf(local.dot(heading)) <= 47.0 and absf(local.cross(heading)) <= 23.0


class Refuel:
	const LITERS_PER_SECOND := 1.0
	const CONNECT_TIME := 0.6
	var car: Car
	var pump: Rect2
	var initial: float
	var duration: float
	var elapsed := 0.0

	func _init(target: Car, dispenser: Rect2) -> void:
		car = target
		pump = dispenser
		initial = car.fuel
		duration = (car.tank() - initial) / LITERS_PER_SECOND + 2.0 * CONNECT_TIME

	func extension() -> float:
		return smoothstep(0.0, CONNECT_TIME, minf(elapsed, duration - elapsed))

	func side() -> float:
		return 1.0 if car.position.x >= pump.get_center().x else -1.0

	func normal() -> Vector2:
		var n := car.heading.orthogonal()
		return -n if n.dot(pump.get_center() - car.position) < 0 else n

	func port() -> Vector2:
		return car.position - car.heading * 33 + normal() * 20

	func tip() -> Vector2:
		var dock := pump.get_center() + Vector2(side() * 14, -5)
		return dock.lerp(port(), extension()) + Vector2.UP * sin(PI * extension()) * 13

	func nozzle_angle() -> float:
		return lerp_angle(-PI / 2, (-normal()).angle(), extension())

	func handle() -> Vector2:
		return tip() - Vector2.from_angle(nozzle_angle()) * 18


var refuel: Refuel
var cars: Array[Car] = []
var stations: Array[Rect2] = []
var pumps: Array[Rect2] = []
var selected_pump := Rect2()
var driver: Car
var popup: Car
var inspecting := false
var menu := Rect2()
var trunk: Car
var parked := {}
var struck := {}


func _index() -> void:
	struck.clear()
	parked.clear()
	for car in cars:
		if car == driver:
			continue
		var first := Vector2i(((car.position - Vector2.ONE * 80) / CELL).floor())
		var last := Vector2i(((car.position + Vector2.ONE * 80) / CELL).floor())
		for y in range(first.y, last.y + 1):
			for x in range(first.x, last.x + 1):
				var key := Vector2i(x, y)
				if not parked.has(key):
					parked[key] = []
				parked[key].append(car)


func blocks(point: Vector2, radius: float, ignore_driver := false) -> bool:
	if not ignore_driver and driver != null and driver.distance(point) < radius:
		return true
	var local = parked.get(Vector2i((point / CELL).floor()))
	if local != null:
		for car: Car in local:
			if car.distance(point) < radius:
				return true
	return false


func generate(game) -> void:
	refuel = null
	cars.clear()
	parked.clear()
	driver = null
	trunk = null
	popup = null
	var random := RandomNumberGenerator.new()
	random.seed = hash([game.layout_seed, 199208])
	for i in range(game.garages.size()):
		var garage: Rect2 = game.garages[i]
		var roll := random.randf()
		if roll < 0.43 * SPAWN_DENSITY:
			_park(game, random, _garage_parking(game, garage), Vector2.DOWN)
		elif roll < 0.85 * SPAWN_DENSITY:
			var driveway: Rect2 = game.garage_driveways[i]
			_park(game, random, driveway.get_center(), Vector2.DOWN)
	for road: Rect2 in game.settlement_roads:
		if road == game.HIGHWAY or road.size.y <= road.size.x:
			continue
		for y in range(int(road.position.y) + 160, int(road.end.y) - 100, 640):
			var point := Vector2(road.position.x + 26, y + random.randf_range(-60, 60))
			if game.settlement_roads.any(func(other: Rect2): return other != road and other.grow(75).has_point(point)):
				continue
			if random.randf() < 0.53 * SPAWN_DENSITY:
				_park(game, random, point, Vector2.DOWN if random.randf() < 0.5 else Vector2.UP)
	_index()


func _garage_parking(game, garage: Rect2) -> Vector2:
	# Keep an aisle on the window side, even when the lot limits the width.
	var inset: float = game.HouseLayout.WALL + RADIUS
	var aisle: float = 2.0 * game.PLAYER_RADIUS + game.DOOR_RULES.climb_clearance
	var x := minf(maxf(garage.size.x * 0.5, inset + aisle), garage.size.x - inset - 2.0)
	return garage.position + Vector2(x, 85.0)


func _park(game, random: RandomNumberGenerator, point: Vector2, heading: Vector2) -> void:
	if not _fits(game, point, heading):
		return
	for other in cars:
		if other.distance(point) < AXLE + RADIUS:
			return
	var car := Car.new()
	car.position = point
	car.heading = heading
	car.body = random.randi_range(0, MODELS.size() - 1) as Body
	var neutral := random.randf() < 0.32
	var saturation := random.randf_range(0.015, 0.10) if neutral else random.randf_range(0.28, 0.79)
	var brightness := random.randf_range(0.18, 0.93) if neutral else random.randf_range(0.34, 0.81)
	car.paint = Color.from_hsv(random.randf(), saturation, brightness)
	car.init_condition()
	car.charge = car.initial_charge()
	for i in range(PART_NAMES.size()):
		car.parts.append(random.randi_range(1, 100))
	car.fuel = random.randf_range(0.05, 1.0) * car.tank()
	car.cargo.resize(Inventory.STORAGE_SIZE)
	cars.append(car)


func _fits(game, point: Vector2, heading: Vector2) -> bool:
	for offset in [-AXLE, 0.0, AXLE]:
		if not game._can_stand(point + heading * offset, RADIUS, Rect2(), true):
			return false
	return true


func reachable(game, car: Car) -> bool:
	var origin: Vector2 = game._standing_position()
	var target := car.contact(origin)
	return origin.distance_to(target) <= game.INTERACT_RANGE and game._clear_path(origin, target)


func nearby(game, max_range: float) -> Car:
	var found: Car
	for car in cars:
		if car.position.distance_squared_to(game.player_position) > 14400:
			continue
		var gap := car.distance(game.player_position)
		if gap < max_range and reachable(game, car):
			found = car
			max_range = gap
	return found


func add_station(origin: Vector2) -> void:
	stations.append(Rect2(origin, Vector2(456, 288)))
	for x in [136, 320]:
		pumps.append(Rect2(origin + Vector2(x - 16, 118), Vector2(32, 52)))


func _hose_reaches(game, pump: Rect2, car: Car) -> bool:
	var point := pump.get_center()
	return car.distance(point) <= 3.0 * game.PIXELS_PER_METER and game._clear_path(point, car.contact(point), pump)


func can_use_pump(game, pump: Rect2) -> bool:
	if driver != null:
		return absf(driver.speed) <= 0.1 and _hose_reaches(game, pump, driver)
	return game._can_reach_fixture(pump)


func open_pump_menu(game, mouse: Vector2) -> bool:
	var point: Vector2 = game._to_world(mouse)
	for pump in pumps:
		if not pump.grow(6).has_point(point):
			continue
		if not can_use_pump(game, pump):
			game._show_notice("Остановитесь ближе к колонке." if driver != null else "Подойдите ближе к колонке.", 1.8)
			return true
		selected_pump = pump
		var size := Vector2(282, 82)
		menu = Rect2((mouse + Vector2(5, 5)).clamp(Vector2(6, 6), game.VIEW_AREA.end - size - Vector2(6, 6)), size)
		game.mouse_aim = false
		return true
	return false


func select_refuel(game, mouse: Vector2) -> void:
	var pump := selected_pump
	selected_pump = Rect2()
	if not menu.has_point(mouse) or mouse.y < menu.position.y + 40 or not can_use_pump(game, pump):
		return
	var target := driver
	if target == null:
		var closest := INF
		for car in cars:
			var gap := car.distance(pump.get_center())
			if gap < closest and _hose_reaches(game, pump, car):
				closest = gap
				target = car
	if target == null:
		game._show_notice("Подгоните автомобиль к колонке.", 2.0)
		return
	if target.fuel >= target.tank():
		game._show_notice("Бак уже полон.", 1.8)
		return
	if game.attack_left > 0 or game.unarmed_left > 0 or game.resting_at != null:
		return
	target.speed = 0.0
	target.running = false
	game.gesture = ""
	if driver == null:
		game.player_facing = game.player_position.direction_to(pump.get_center())
	refuel = Refuel.new(target, pump)
	game.game_audio.play("click")


func stop_refuel(game, complete := false) -> void:
	var added := refuel.car.fuel - refuel.initial
	var message := "Бак полон" if complete else "Заправка прервана"
	refuel = null
	game.game_audio.play("click")
	game._show_notice(("%s  ·  Залито %.1f л" % [message, added]).replace(".", ","), 2.5)


func advance_refuel(game, delta: float) -> void:
	var job := refuel
	if job == null:
		return
	if not can_use_pump(game, job.pump) or not _hose_reaches(game, job.pump, job.car):
		stop_refuel(game)
		return
	job.elapsed = minf(job.duration, job.elapsed + delta)
	if driver == null:
		var hand: Vector2 = job.handle() - game.player_position
		var aim: Vector2 = hand if hand.length() <= 26 else job.pump.get_center() - game.player_position
		game.player_facing = game.player_facing.rotated(clampf(game.player_facing.angle_to(aim), -delta * 8, delta * 8))
	var seconds := maxf(0.0, job.elapsed - Refuel.CONNECT_TIME)
	job.car.fuel = minf(job.car.tank(), job.initial + seconds * Refuel.LITERS_PER_SECOND)
	if job.elapsed >= job.duration:
		stop_refuel(game, true)


func open_menu(game, mouse: Vector2) -> bool:
	if open_pump_menu(game, mouse):
		return true
	var point: Vector2 = game._to_world(mouse)
	for car in cars:
		if not car.contains(point) or not reachable(game, car):
			continue
		popup = car
		inspecting = false
		menu = Rect2((mouse + Vector2(5, 5)).clamp(Vector2(6, 6), game.VIEW_AREA.end - Vector2(288, 424)), MENU_SIZE)
		game.mouse_aim = false
		return true
	return false


func select(game, mouse: Vector2) -> void:
	var car := popup
	popup = null
	if not menu.has_point(mouse) or not reachable(game, car) or inspecting:
		return
	match floori((mouse.y - menu.position.y - 40.0) / ROW):
		0:
			popup = car
			inspecting = true
			menu.size = INSPECTION_SIZE
			menu.position = menu.position.min(game.VIEW_AREA.end - menu.size - Vector2(6,6))
		1: enter(game, car)
		2: open_trunk(game, car)


func open_trunk(game, car: Car) -> void:
	if absf(car.speed) > 0.1:
		game._show_notice("Сначала остановите автомобиль.", 1.6)
		return
	car.speed = 0.0
	trunk = car
	game.opened_storage = null
	game.mouse_aim = false
	game.inventory.open("Багажник", car.cargo, car.capacity())
	game.game_audio.play_at("door_open", car.position, "Master", 0.8)


func enter(game, car: Car) -> void:
	if not reachable(game, car) or game.resting_at != null or game.attack_left > 0 or game.unarmed_left > 0:
		return
	game._close_world_menu()
	game.inventory.close()
	game.gesture = ""
	game.mouse_aim = false
	game.flashlight_on = false
	game.player_position = car.position
	game.player_facing = car.heading
	driver = car
	car.noise_left = 0.0
	_index()
	game.game_audio.play_at("door_open", car.position, "Master", 0.88)
	game._show_notice("R — зажигание   ·   WASD — движение   ·   Пробел — тормоз   ·   E — выйти", 4.0)


func leave(game, forced := false) -> void:
	var car := driver
	if absf(car.speed) > 0.1 and not forced:
		game._show_notice("Остановитесь перед выходом.", 1.5)
		return
	var exit_point := Vector2.INF
	for angle in [PI * 0.5, -PI * 0.5, PI, 0.0, PI * 0.75, -PI * 0.75, PI * 0.25, -PI * 0.25]:
		var direction := car.heading.rotated(angle)
		for dist in [39, 51, 64, 76]:
			var candidate: Vector2 = car.position + direction * dist
			if game._can_stand(candidate, game.PLAYER_RADIUS) and game._clear_path(car.position, candidate):
				if forced or not game.zombies.any(func(z): return z.health > 0 and z.position.distance_squared_to(candidate) < 529):
					exit_point = candidate
					break
		if exit_point.is_finite():
			break
	if not forced and not exit_point.is_finite():
		game._show_notice("Нет места для выхода. Переставьте машину.", 2.0)
		return
	car.speed = 0.0
	car.accelerating = false
	car.braking = false
	car.steering = 0.0
	game.player_position = exit_point if exit_point.is_finite() else car.position
	game.inventory.close()
	trunk = null
	driver = null
	_index()
	game.game_audio.play_at("door_open", car.position, "Master", 0.8)


func control(game, action: int) -> void:
	if driver == null or refuel != null:
		return
	match action:
		0:
			game.game_audio.play("click")
			var message := driver.toggle_engine()
			game.game_audio.ignition(driver.running)
			if not message.is_empty():
				game._show_notice(message, 2.5)
		1: open_trunk(game, driver)
		2:
			if not driver.lights and not driver.running and driver.charge <= 0.0:
				game._show_notice("Аккумулятор разряжен.", 1.6)
				return
			driver.lights = not driver.lights
			game.game_audio.play("click")
		3: leave(game)


func _impact(game, contact: Vector2, kmh: float, solid: bool) -> void:
	var rear := driver.speed < 0
	driver.damage(kmh, rear, solid, contact)
	var part := 3 if rear else 0
	var event := "Столкновение" if solid else "Наезд на зомби"
	game._show_notice("%s  ·  %d км/ч  ·  %s %d%%" % [event, roundi(kmh), PART_NAMES[part], driver.parts[part]], 1.5)
	game.impact_position = contact
	game.impact_left = game.WEAPON_RULES.impact_flash
	game.game_audio.play_at("impact", contact, "Impacts", 0.55 if solid else 0.82)
	game._emit_player_noise(contact, (12.0 + kmh * (0.9 if solid else 0.45)) * game.PIXELS_PER_METER)


func _crash(game, point: Vector2, heading: Vector2, kmh: float) -> void:
	if kmh < MIN_IMPACT_KMH:
		return
	var direction := heading * signf(driver.speed)
	var contact := point + direction * (AXLE + RADIUS)
	for other in cars:
		if other == driver or point.distance_squared_to(other.position) > 10000:
			continue
		for offset in [AXLE, 0.0, -AXLE]:
			var center: Vector2 = point + direction * offset
			if other.distance(center) < RADIUS:
				contact = other.contact(center)
				other.damage(kmh, (contact - other.position).dot(other.heading) < 0, true, contact)
				break
	_impact(game, contact, kmh, true)


func _push_zombies(game, point: Vector2, heading: Vector2, kmh: float) -> bool:
	var gap: float = RADIUS + game.ZOMBIE_RADIUS
	var displaced := {}
	for zombie in game._zombies_near(point, AXLE + gap):
		var axis := point + heading * clampf((zombie.position - point).dot(heading), -AXLE, AXLE)
		if axis.distance_squared_to(zombie.position) >= gap * gap:
			continue
		var normal := axis.direction_to(zombie.position)
		if normal == Vector2.ZERO:
			normal = heading * signf(driver.speed)
		if kmh >= MIN_IMPACT_KMH and not struck.has(zombie):
			var contact: Vector2 = zombie.position
			struck[zombie] = contact
			game._hit_zombie_with_car(zombie, kmh, normal)
			_impact(game, contact, kmh, false)
			driver.speed *= 0.91
		elif kmh >= KNOCKDOWN_KMH and zombie.fall_left <= 0 and zombie.prone_left <= 0:
			# Accelerating while already pushing a zombie can topple it without a second hit.
			game._begin_zombie_fall(zombie, normal)
			zombie.rise_left = 0.0
			zombie.prone_left = game.ZOMBIE_PRONE_TIME
		if zombie.health <= 0 or zombie.fall_left > 0 or zombie.prone_left > 0:
			continue
		var target := axis + normal * (gap + 0.5)
		if not game._can_stand(target, game.ZOMBIE_RADIUS, Rect2(), true):
			return false
		displaced[zombie] = target
	# Move the whole group only when nobody is pinned against an obstacle.
	for zombie in displaced:
		zombie.position = displaced[zombie]
	return true


func advance(game, delta: float, input: Vector2, brake: bool) -> void:
	var car := driver
	# A knockback can move a zombie ahead of the bumper during the same pass.
	if not struck.is_empty():
		var separation: float = game.ZOMBIE_RADIUS + 5
		for zombie in struck.keys():
			if zombie.health <= 0 or (car.distance(struck[zombie]) > separation and car.distance(zombie.position) > separation):
				struck.erase(zombie)
	var throttle := -signf(input.y) if car.running else 0.0
	var reverse := throttle < 0.0
	var limit := car.top_speed() * (0.34 if reverse else 1.0)
	var previous_speed := car.speed
	car.braking = brake or throttle * car.speed < 0.0
	car.accelerating = throttle != 0.0 and not car.braking
	if car.braking:
		car.speed = move_toward(car.speed, 0, car.braking_power() * delta)
	elif throttle != 0.0:
		car.speed = move_toward(car.speed, throttle * limit, car.acceleration() * delta)
	else:
		car.speed = move_toward(car.speed, 0, (1.1 if car.running else 1.7) * delta)
	var curvature := car.steer(delta, input.x)
	var travel := (previous_speed + car.speed) * 0.5 * delta
	var initial_speed := absf(car.speed)
	var steps := maxi(1, ceili(absf(travel) * game.PIXELS_PER_METER / 6.0))
	for i in range(steps):
		if is_zero_approx(travel):
			break
		var step := travel / steps
		if initial_speed > 0.0:
			step *= absf(car.speed) / initial_speed
		var turn := step * curvature
		var heading := car.heading.rotated(turn).normalized()
		var point: Vector2 = car.position + car.heading.rotated(turn * 0.5) * step * game.PIXELS_PER_METER
		var kmh := absf(car.speed) * 3.6
		if not _fits(game, point, heading):
			_crash(game, point, heading, kmh)
			car.speed = 0.0
			break
		if not _push_zombies(game, point, heading, kmh):
			car.speed = 0.0
			break
		car.heading = heading
		car.position = point
	game.player_position = car.position
	game.player_facing = car.heading


func advance_power(game, delta: float) -> void:
	for car in cars:
		if not car.running and not car.lights:
			continue
		var message := car.update_power(delta, game.HOUR_DURATION)
		if car == driver and not message.is_empty():
			game._show_notice(message, 3.0)
		if car.running:
			car.noise_left -= delta
			if car.noise_left <= 0:
				var radius: float = (15.0 + absf(car.speed) * 1.5) * game.PIXELS_PER_METER
				game._emit_player_noise(car.position, radius, car.position)
				car.noise_left = 0.85


func snapshot() -> Dictionary:
	var entries := []
	for car in cars:
		entries.append([car.position, car.heading, car.paint, car.parts, car.fuel,
			Inventory.encode_slots(car.cargo), car.running, car.lights, car.speed, car.body,
			car.tires, car.suspension, car.glass, car.charge])
	return {"cars": entries, "driver": cars.find(driver)}


func valid_save(saved: Variant, bounds: Rect2) -> bool:
	if not saved is Dictionary or not saved.get("cars") is Array or not saved.get("driver") is int:
		return false
	if saved.driver < -1 or saved.driver >= saved.cars.size():
		return false
	for entry in saved.cars:
		if not entry is Array or entry.size() not in [9, 10, 13, 14]:
			return false
		if not entry[0] is Vector2 or not bounds.has_point(entry[0]) or not entry[1] is Vector2 or not entry[1].is_normalized():
			return false
		var body := Body.SEDAN
		if entry.size() == 9:
			if not entry[2] is int or entry[2] < 0 or entry[2] >= LEGACY_PAINT.size():
				return false
		else:
			if not entry[9] is int or entry[9] < 0 or entry[9] >= MODELS.size():
				return false
			body = entry[9]
			if not entry[2] is Color or entry[2] != entry[2].clamp() or entry[2].a != 1.0:
				return false
		if entry.size() == 14 and (not entry[13] is float or not is_finite(entry[13]) or entry[13] < 0 or entry[13] > 100):
			return false
		if entry.size() >= 13:
			for i in range(10,13):
				if not entry[i] is PackedInt32Array or entry[i].size() != (PANES[body].size() if i == 12 else 4):
					return false
				for value in entry[i]:
					if value < 0 or value > 100:
						return false
		if not entry[3] is PackedInt32Array or entry[3].size() not in [5, PART_NAMES.size()]:
			return false
		for value in entry[3]:
			if value < 0 or value > 100:
				return false
		if not entry[4] is float or not is_finite(entry[4]) or entry[4] < 0 or entry[4] > MODELS[body].tank:
			return false
		if not entry[5] is Array or entry[5].is_empty() or Inventory.decode_slots(entry[5], entry[5].size()).is_empty():
			return false
		if not entry[6] is bool or not entry[7] is bool or not entry[8] is float or not is_finite(entry[8]) or absf(entry[8]) > MODELS[body].speed / 3.6 + 0.01:
			return false
	return true


func restore(game, saved: Dictionary) -> void:
	refuel = null
	cars.clear()
	driver = null
	trunk = null
	popup = null
	for entry in saved.cars:
		var car := Car.new()
		car.position = entry[0]
		car.heading = entry[1]
		if entry.size() == 9:
			car.paint = Color(LEGACY_PAINT[entry[2]])
		else:
			car.body = entry[9]
			car.paint = entry[2]
		car.parts = entry[3]
		if car.parts.size() == 5:
			# Older saves have no battery. Keep its initial condition stable across reloads.
			car.parts.append(1 + posmod(hash([car.position, car.paint, car.body]), 100))
		if entry.size() >= 13:
			car.tires = entry[10]
			car.suspension = entry[11]
			car.glass = entry[12]
		else:
			car.init_condition()
		car.fuel = entry[4]
		car.charge = entry[13] if entry.size() == 14 else car.initial_charge()
		car.running = entry[6] and car.fuel > 0.0
		car.lights = entry[7] and (car.running or car.charge > 0.0)
		car.cargo.assign(Inventory.decode_slots(entry[5], entry[5].size()))
		cars.append(car)
		if cars.size() - 1 == saved.driver:
			driver = car
			car.speed = entry[8]
			game.player_position = car.position
			game.player_facing = car.heading
	_index()
