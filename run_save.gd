extends RefCounted

const ProfileFile = preload("res://profile_file.gd")
const Inventory = preload("res://inventory.gd")
const VERSION := 1
const LEGACY_ZOMBIE_HEALTH := 2.0
const SAVE_PATH := "user://run.cfg"

var _path: String


func _init(path := SAVE_PATH) -> void:
	_path = path


func save_run(game) -> Error:
	var openings: Array[Vector2i] = []
	for opening in game.openings:
		openings.append(Vector2i(opening.state, opening.strength))
	var containers := []
	for fixture in game.containers:
		containers.append(Inventory.encode_slots(fixture.items))
	var zombies := []
	for zombie in game.zombies:
		zombies.append({
			"position": zombie.position, "target": zombie.target, "facing": zombie.facing,
			"speed": zombie.speed, "health": zombie.health, "max_health": zombie.max_health, "alert": zombie.alert,
			"loot": Inventory.encode_slots(zombie.loot),
			"heard_player": zombie.heard_player, "door_hit_left": zombie.door_hit_left,
			"roams_alone": zombie.roams_alone, "group_id": zombie.group_id, "group_offset": zombie.group_offset,
			"wander_target": zombie.wander_target, "wander_left": zombie.wander_left,
			"voice_left": zombie.voice_left, "growling": zombie.growling,
		})
	var player := {
		"position": game.player_position, "facing": game.player_facing,
		"health": game.player_health, "integrity": game.integrity, "stamina": game.stamina,
		"hunger": game.hunger, "thirst": game.thirst, "exhausted": game.sprint_exhausted,
		"rest": game.rest_places.find(game.resting_at), "rest_exit": game.rest_exit_position,
	}
	var snapshot := {
		"version": VERSION, "generation": game.blunt_skill.generation,
		"layout_seed": game.layout_seed,
		"player": player, "pack": Inventory.encode_slots(game.inventory.pack),
		"equipment": Inventory.encode_slots(game.inventory.equipment),
		"openings": openings, "containers": containers, "zombies": zombies,
		"blood_stains": game.blood_stains,
		"round_state": game.round_state, "death_reason": game.death_reason,
		"spawn_left": game.spawn_left, "rng_state": game.rng.state,
		"world_time": game.world_time, "calendar_start": game.calendar_start, "sleep_until": game.sleep_until,
		"alarm_at": game.alarm_at,
		"door_rules": 2,
	}
	return ProfileFile.write(_path, "run", {"snapshot": snapshot})


func load_run(game) -> bool:
	var stored: Variant = ProfileFile.read(_path, "run", "snapshot", {})
	if not stored is Dictionary or stored.get("version") != VERSION or stored.get("generation") != game.blunt_skill.generation:
		return false
	var snapshot: Dictionary = stored
	var seed_value: Variant = snapshot.get("layout_seed", -1)
	if not seed_value is int or seed_value < -1 or seed_value > 4294967295:
		return false
	var player: Variant = snapshot.get("player")
	if not player is Dictionary or not _world_point(player.get("position"), game.PLAY_AREA):
		return false
	var openings: Variant = snapshot.get("openings")
	var containers: Variant = snapshot.get("containers")
	var zombies: Variant = snapshot.get("zombies")
	if not openings is Array or openings.size() != game.openings.size() or not containers is Array or containers.size() != game.containers.size() or not zombies is Array:
		return false
	var pack: Variant = Inventory.decode_pack(snapshot.get("pack"))
	if pack == null:
		return false
	var equipment := Inventory.decode_equipment(snapshot.get("equipment"))
	if snapshot.has("equipment") and equipment.is_empty():
		return false
	var decoded := []
	for slots in containers:
		var items := Inventory.decode_slots(slots, Inventory.STORAGE_SIZE)
		if items.is_empty():
			return false
		decoded.append(items)
	for entry in openings:
		if not entry is Vector2i or entry.x < game.Opening.State.SHUT or entry.x > game.Opening.State.CLOSED or entry.y < 0:
			return false
	if game.layout_seed != seed_value:
		game._setup_houses(seed_value)
	game.resting_at = null
	_restore_player(game, player, snapshot)
	game.inventory.pack.assign(pack)
	if not equipment.is_empty():
		game.inventory.equipment.assign(equipment)
	for i in range(openings.size()):
		game.openings[i].state = openings[i].x
		game.openings[i].strength = mini(openings[i].y, game.openings[i].max_strength())
		if not snapshot.has("door_rules") and game.openings[i].interior and game.openings[i].can_break():
			game.openings[i].state = game.Opening.State.OPEN
	for i in range(decoded.size()):
		game.containers[i].items.assign(decoded[i])
	_restore_zombies(game, zombies)
	_restore_blood_stains(game, snapshot.get("blood_stains"))
	if not snapshot.has("equipment"):
		game._stock_drawer_loot()
		for zombie in game.zombies:
			if zombie.health == 0 and not zombie.has_loot():
				game._stock_zombie_loot(zombie)
	game._update_obstacles()
	if game.resting_at == null and not game._can_stand(game.player_position, game.PLAYER_RADIUS):
		game.player_position = game.SHELTER.get_center()
	game.nearby = game._nearest_interaction()
	game._update_view()
	return true


func _restore_blood_stains(game, stored: Variant) -> void:
	game.blood_stains.clear()
	if not stored is PackedVector4Array:
		return
	for i in range(maxi(0, stored.size() - game.BLOOD_STAIN_LIMIT), stored.size()):
		var stain: Vector4 = stored[i]
		if stain.is_finite() and stain.w > 0.0 and stain.w <= game.BLOOD_STAIN_MAX_SIZE and game.PLAY_AREA.has_point(Vector2(stain.x, stain.y)):
			game.blood_stains.append(stain)


func _restore_player(game, player: Dictionary, snapshot: Dictionary) -> void:
	game.player_position = player.position
	var facing: Variant = player.get("facing")
	if facing is Vector2 and facing.is_finite() and not facing.is_zero_approx():
		game.player_facing = facing.normalized()
	game.player_health = roundi(_number(player, "health", game.MAX_HEALTH, 0, game.MAX_HEALTH))
	game.integrity = roundi(_number(player, "integrity", game.MAX_INTEGRITY, 0, game.MAX_INTEGRITY))
	game.stamina = _number(player, "stamina", game.MAX_STAMINA, 0, game.MAX_STAMINA)
	game.hunger = _number(player, "hunger", 0, 0, 100)
	game.thirst = _number(player, "thirst", 0, 0, 100)
	game.sprint_exhausted = player.get("exhausted") == true
	var rest: Variant = player.get("rest")
	var exit_point: Variant = player.get("rest_exit")
	if rest is int and rest >= 0 and rest < game.rest_places.size() and _world_point(exit_point, game.PLAY_AREA):
		game.resting_at = game.rest_places[rest]
		game.rest_exit_position = exit_point
	game.round_state = roundi(_number(snapshot, "round_state", game.RoundState.RUNNING, game.RoundState.RUNNING, game.RoundState.DEAD))
	game.death_reason = str(snapshot.get("death_reason", ""))
	game.spawn_left = _number(snapshot, "spawn_left", float(game.settings.values.spawn_seconds), 0, game.settings.max_spawn() * (1.0 + float(game.ZOMBIE_RULES.spawn_jitter)))
	game.world_time = _number(snapshot, "world_time", game.START_TIME, 0, 1.0e12)
	game.restore_calendar_start(snapshot.get("calendar_start"))
	var alarm := _number(snapshot, "alarm_at", -1, -1, 1.0e12)
	game.alarm_at = alarm if alarm > game.world_time and alarm - game.world_time <= game.DAY_DURATION else -1.0
	game.sleep_until = -1.0
	if game.resting_at != null and game.resting_at.is_bed and game.round_state == game.RoundState.RUNNING:
		var wake_at := _number(snapshot, "sleep_until", -1, -1, 1.0e12)
		if wake_at > game.world_time and wake_at - game.world_time <= game.DAY_DURATION:
			game.sleep_until = wake_at
	if snapshot.get("rng_state") is int:
		game.rng.state = snapshot.rng_state


func _restore_zombies(game, zombies: Array) -> void:
	game.zombies.clear()
	game.zombie_group_leaders.clear()
	game.next_zombie_group = 1
	game.zombie_group_left = 0.0
	for entry in zombies:
		if not entry is Dictionary or not _world_point(entry.get("position"), game.PLAY_AREA):
			continue
		var maximum := roundi(_number(entry, "max_health", game.ZOMBIE_HEALTH, 1, 2147483647))
		var remaining := roundi(_number(entry, "health", maximum, 0, maximum))
		if not entry.has("max_health"):
			var old_health := _number(entry, "health", LEGACY_ZOMBIE_HEALTH, 0.0, LEGACY_ZOMBIE_HEALTH)
			if old_health > 0.0:
				maximum = game._roll_combat_stat(game.ZOMBIE_HEALTH, game.ZOMBIE_RULES.health_deviation)
			remaining = roundi(maximum * old_health / LEGACY_ZOMBIE_HEALTH)
		var speed := _number(entry, "speed", game.ZOMBIE_RULES.speed_min, 1, 500)
		var zombie = game.Zombie.new(entry.position, speed, maximum)
		zombie.health = remaining
		zombie.alert = _number(entry, "alert", 0, 0, game.NOISE_MEMORY)
		zombie.heard_player = entry.get("heard_player") == true
		zombie.door_hit_left = _number(entry, "door_hit_left", 0, 0, game.DOOR_HIT_INTERVAL)
		zombie.roams_alone = entry.get("roams_alone") == true if entry.has("roams_alone") else game.rng.randf() < float(game.ZOMBIE_RULES.solo_share)
		zombie.group_id = 0 if zombie.roams_alone else roundi(_number(entry, "group_id", 0, 0, 2147483647))
		game.next_zombie_group = maxi(game.next_zombie_group, zombie.group_id + 1)
		var offset: Variant = entry.get("group_offset")
		if offset is Vector2 and offset.is_finite():
			zombie.group_offset = offset.limit_length(420.0)
		if _world_point(entry.get("wander_target"), game.PLAY_AREA):
			zombie.wander_target = entry.wander_target
			zombie.wander_left = _number(entry, "wander_left", 0, 0, 15)
		zombie.voice_left = _number(entry, "voice_left", 3, 0, 120) if entry.has("voice_left") else game.rng.randf_range(1.0, 9.0)
		zombie.growling = entry.get("growling") == true
		if zombie.health == 0:
			zombie.loot.assign(Inventory.decode_slots(entry.get("loot"), Inventory.STORAGE_SIZE))
		if _world_point(entry.get("target"), game.PLAY_AREA):
			zombie.target = entry.target
		if entry.get("facing") is Vector2 and entry.facing.is_finite() and not entry.facing.is_zero_approx():
			zombie.facing = entry.facing.normalized()
		game.zombies.append(zombie)
	game._rebuild_zombie_group_leaders()


func _number(data: Dictionary, key: String, fallback: float, low: float, high: float) -> float:
	var value: Variant = data.get(key, fallback)
	return clampf(float(value), low, high) if (value is int or value is float) and is_finite(float(value)) else fallback


func _world_point(value: Variant, bounds: Rect2) -> bool:
	return value is Vector2 and value.is_finite() and bounds.has_point(value)
