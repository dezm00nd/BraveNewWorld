extends RefCounted

const ProfileFile = preload("res://profile_file.gd")
const Inventory = preload("res://inventory.gd")
const Clothing = preload("res://clothing.gd")
# Increase when changing the save format without backwards compatibility.
const VERSION := 5
const LEGACY_ZOMBIE_HEALTH := 2.0
const SAVE_PATH := "user://run.cfg"

var _path: String


func _init(path := SAVE_PATH) -> void:
	_path = path


func exists() -> bool:
	return FileAccess.file_exists(_path)


func save_run(game) -> Error:
	var openings: Array[Vector3i] = []
	var curtains := PackedInt32Array()
	for opening in game.layout_openings:
		if opening.curtained:
			curtains.append(openings.size())
		openings.append(Vector3i(opening.state, opening.strength, opening.max_strength()))
	var lit_rooms := PackedInt32Array()
	for i in range(game.room_lights.size()):
		if game.room_lights[i].lit:
			lit_rooms.append(i)
	var containers := []
	var freezers := []
	for fixture in game.layout_containers:
		containers.append(Inventory.encode_slots(fixture.items))
		if not fixture.freezer.is_empty():
			freezers.append(Inventory.encode_slots(fixture.freezer))
	var ground_items := []
	for ground in game.ground_items:
		ground_items.append([ground.position, Inventory.encode_slots([ground.stack])[0]])
	var zombies := []
	for zombie in game.zombies:
		zombies.append({
			"position": zombie.position, "target": zombie.target, "facing": zombie.facing,
			"speed": zombie.speed, "health": zombie.health, "max_health": zombie.max_health, "alert": zombie.alert,
			"loot": Inventory.encode_slots(zombie.loot), "head_slot": true,
			"former_player": zombie.former_player, "reanimate_at": zombie.reanimate_at,
			"outfit": zombie.outfit, "clothing_condition": zombie.clothing_condition,
			"footwear": zombie.footwear, "clothing_dirt": zombie.clothing_dirt,
			"heard_player": zombie.heard_player, "door_hit_left": zombie.door_hit_left,
			"roams_alone": zombie.roams_alone, "group_id": zombie.group_id, "group_offset": zombie.group_offset,
			"wander_target": zombie.wander_target, "wander_left": zombie.wander_left,
			"voice_left": zombie.voice_left, "growling": zombie.growling,
			"fall_left": zombie.fall_left, "fall_origin": zombie.fall_origin, "fall_facing": zombie.fall_facing,
			"prone_left": zombie.prone_left, "rise_left": zombie.rise_left,
			"shove_left": zombie.shove_left, "shove_direction": zombie.shove_direction,
		})
	var player := {
		"position": game.player_position, "facing": game.player_facing,
		"injuries": game.injuries.snapshot(), "virus_death_at": game.virus_death_at,
		"virus_started_at": game.virus_started_at,
		"health": game.player_health, "integrity": game.integrity, "stamina": game.stamina,
		"weapon_product": game.held_product,
		"flashlight_on": game.flashlight_on,
		"health_recovery_minutes": game.health_recovery_minutes, "health_recovery_fraction": game.health_recovery_fraction,
		"overload_damage_minutes": game.overload_damage_minutes, "overload_damage_fraction": game.overload_damage_fraction,
		"hunger": game.hunger, "thirst": game.thirst, "exhausted": game.sprint_exhausted,
		"sadness": game.sadness, "sadness_days": game.sadness_days,
		"fatigue": game.fatigue, "sleep_on_ground": game.sleep_on_ground,
		"started_at": game.character_started_at, "zombies_killed": game.zombies_killed,
		"rest": game.rest_places.find(game.resting_at), "rest_exit": game.rest_exit_position,
	}
	var fences := {}
	for edge in game.built_fences:
		fences[edge] = game.built_fences[edge].strength
	var snapshot := {
		"version": VERSION, "generation": game.blunt_skill.generation,
		"layout_seed": game.layout_seed,
		"expanded_lots": game.expanded_lots, "garage_lots": game.garage_lots, "freezers": freezers,
		"harvest": PackedInt32Array(game.crops.map(func(crop): return crop.remaining)),
		"vehicles": game.fleet.snapshot(),
		"player": player, "pack": Inventory.encode_slots(game.inventory.pack),
		"equipment": Inventory.encode_slots(game.inventory.equipment),
		"openings": openings, "containers": containers, "zombies": zombies,
		"curtains": curtains, "lit_rooms": lit_rooms,
		"ground_items": ground_items,
		"blood_stains": game.blood_stains,
		"dismantled": game.dismantled.keys(),
		"removed_panels": game.removed_panels,
		"built_fences": fences,
		"felled_trees": game.landscape.save_felled_trees(),
		"round_state": game.round_state, "death_reason": game.death_reason,
		"spawn_left": game.spawn_left, "rng_state": game.rng.state,
		"world_time": game.world_time, "calendar_start": game.calendar_start, "sleep_until": game.sleep_until,
		"wetness": game.weather.wetness, "snow_cover": game.weather.snow_cover,
		"alarm_at": game.alarm_at,
		"door_rules": 2,
		"landscape": true,
		"minimap_explored": game.minimap.save_exploration(),
		"map_marks": game.minimap.save_marks(),
		"starting_clothes": true,
		"wardrobe_clothes": true,
		"starting_footwear": true,
		"corpse_gear_loot": true,
		"sewing_supplies": true,
		"battery_supplies": true,
		"garage_handsaws": true,
		"hammers": true,
		"house_rooms": true,
		"guide_progress": game.inventory.guide_progress.duplicate(),
		"skill_books": true,
		"bookstores": true,
		"televisions": game.televisions.map(func(tv): return tv.snapshot()),
		"distributed_books": true,
		"leisure_progress": game.inventory.leisure_progress.duplicate(),
		"leisure_finished": game.inventory.leisure_finished.duplicate(),
		"watched_segments": game.inventory.watched_segments.duplicate(true),
		"character_lives": true,
	}
	for key in game.inventory.skills:
		snapshot[key] = game.inventory.skills[key].snapshot()
	return ProfileFile.write(_path, "run", {"snapshot": snapshot})


func load_run(game) -> bool:
	var stored: Variant = ProfileFile.read(_path, "run", "snapshot", {})
	if not stored is Dictionary or stored.get("version") != VERSION or stored.get("generation") != game.blunt_skill.generation:
		return false
	var snapshot: Dictionary = stored
	var saved_cars: Variant = snapshot.get("vehicles")
	if saved_cars != null and not game.fleet.valid_save(saved_cars, game.PLAY_AREA):
		return false
	var seed_value: Variant = snapshot.get("layout_seed", -1)
	if not seed_value is int or seed_value < -1 or seed_value > 4294967295:
		return false
	var player: Variant = snapshot.get("player")
	if not player is Dictionary or not _world_point(player.get("position"), game.PLAY_AREA):
		return false
	var openings: Variant = snapshot.get("openings")
	var containers: Variant = snapshot.get("containers")
	var zombies: Variant = snapshot.get("zombies")
	if not openings is Array or not containers is Array or not zombies is Array:
		return false
	var pack: Variant = Inventory.decode_pack(snapshot.get("pack"))
	if pack == null:
		return false
	var equipment := Inventory.decode_equipment(snapshot.get("equipment"))
	if snapshot.has("equipment") and equipment.is_empty():
		return false
	for entry in openings:
		if not (entry is Vector2i or entry is Vector3i) or entry.x < game.Opening.State.SHUT or entry.x > game.Opening.State.CLOSED or entry.y < 0:
			return false
		if entry is Vector3i and (entry.z <= 0 or entry.y > entry.z):
			return false
	var has_rooms: bool = snapshot.get("house_rooms") == true
	var modern: bool = snapshot.has("garage_lots")
	var expanded: bool = snapshot.get("expanded_lots") == true
	var garage_lots: Variant = snapshot.get("garage_lots")
	if modern:
		if not garage_lots is Array:
			return false
		var last := -1
		for lot in garage_lots:
			if not lot is int or lot <= last or lot >= 2 * game.HOUSE_COLUMNS * game.HOUSE_ROWS:
				return false
			last = lot
	var decoded := []
	for slots in containers:
		if not slots is Array or slots.is_empty():
			return false
		var items := Inventory.decode_slots(slots, slots.size())
		if items.is_empty():
			return false
		decoded.append(items)
	var freezers := []
	if modern:
		var saved_freezers: Variant = snapshot.get("freezers")
		if not saved_freezers is Array:
			return false
		for slots in saved_freezers:
			if not slots is Array or slots.size() < Inventory.STORAGE_SIZE:
				return false
			var items := Inventory.decode_slots(slots, slots.size())
			if items.is_empty():
				return false
			freezers.append(items)
	var old_seed: int = game.layout_seed
	var old_expanded: bool = game.expanded_lots
	var old_garages: Array = game.garage_lots.duplicate()
	var rebuild: bool = not game.dismantled.is_empty() or not game.removed_panels.is_empty() or old_seed != seed_value or old_expanded != expanded or (modern and old_garages != garage_lots)
	if rebuild:
		game._setup_houses(seed_value, expanded, garage_lots)
	var opening_count: int = game.openings.size() if modern else game.residential_opening_count if has_rooms else game.original_opening_count
	var container_count: int = game.containers.size() if modern else game.residential_container_count if has_rooms else game.kitchen_container_count
	if modern and not snapshot.has("bookstores"):
		opening_count = game.pre_bookstore_openings
		container_count = game.pre_bookstore_containers
	elif modern and not snapshot.has("televisions"):
		opening_count = game.pre_video_openings
		container_count = game.pre_video_containers
	var freezer_count: int = game.containers.filter(func(fixture) -> bool: return not fixture.freezer.is_empty()).size()
	var harvest: Variant = snapshot.get("harvest")
	if (openings.size() != opening_count or containers.size() != container_count
			or not harvest is PackedInt32Array or harvest.size() != game.crops.size()
			or (modern and freezers.size() != freezer_count)
			or not _valid_container_sizes(game, decoded, snapshot.has("sewing_supplies"), modern)):
		if rebuild:
			game._setup_houses(old_seed, old_expanded, old_garages)
			game._stock_drawer_loot()
			game._stock_wardrobe_supplies()
			game._update_obstacles()
		return false
	game.resting_at = null
	game.player_climb = null
	game.fixture_menu_target = null
	game._stop_chopping()
	game._stop_sawing()
	game.hammer_job = null
	game._close_cooking()
	game.inventory.close()
	game.unarmed_left = 0.0
	game.shove_pending = false
	_restore_player(game, player, snapshot)
	game.inventory.pack.assign(pack)
	if not equipment.is_empty():
		game.inventory.equipment.assign(equipment)
	if not snapshot.has("starting_clothes"):
		game.inventory.equip_starting_clothes(seed_value)
	if not snapshot.has("starting_footwear"):
		game.inventory.equip_starting_footwear()
	var curtains: Variant = snapshot.get("curtains")
	for i in range(openings.size()):
		var opening = game.openings[i]
		opening.state = openings[i].x
		opening.strength = _opening_strength(opening, openings[i])
		if opening.is_window:
			game.set_window_curtain(opening, curtains is PackedInt32Array and curtains.has(i))
		if opening.is_garage:
			opening.garage_lift = 1.0 if opening.state == opening.State.OPEN else 0.0
		if not snapshot.has("door_rules") and opening.interior and opening.can_break():
			opening.state = game.Opening.State.OPEN
	var lit_rooms: Variant = snapshot.get("lit_rooms")
	for i in range(game.room_lights.size()):
		game.room_lights[i].lit = lit_rooms is PackedInt32Array and lit_rooms.has(i)
	for i in range(decoded.size()):
		if not modern:
			decoded[i].resize(game.containers[i].items.size())
		game.containers[i].items.assign(decoded[i])
	if modern:
		var freezer_index := 0
		for fixture in game.containers:
			if not fixture.freezer.is_empty():
				fixture.freezer.assign(freezers[freezer_index])
				freezer_index += 1
	_restore_zombies(game, zombies, not snapshot.has("landscape"))
	# A death-screen save ends with the current survivor's body. Older corpses
	# with no timer may already have risen and been killed again.
	if game.round_state == game.RoundState.DEAD and not game.zombies.is_empty():
		var body = game.zombies.back()
		if body.former_player and body.health == 0 and body.reanimate_at < 0 and body.position == game.player_position:
			body.reanimate_at = game.world_time + game.REANIMATION_MINUTES * game.HOUR_DURATION / 60.0
	_restore_ground_items(game, snapshot.get("ground_items", []))
	_restore_blood_stains(game, snapshot.get("blood_stains"))
	game.placing_fence = false
	game.built_fences.clear()
	game.landscape.restore_felled_trees(snapshot.get("felled_trees"))
	if not snapshot.has("sewing_supplies"):
		game._stock_wardrobe_supplies()
	elif not has_rooms:
		game._move_kitchen_sewing_supplies()
	if not snapshot.has("edged_skill"):
		game._stock_axes()
	if not snapshot.has("garage_handsaws"):
		game._stock_handsaws()
	if not snapshot.has("battery_supplies"):
		game._stock_batteries()
	if not snapshot.has("map_marks"):
		game._stock_stationery()
	if not snapshot.has("hammers"):
		game._stock_hammers()
	if not snapshot.has("wardrobe_clothes"):
		game._stock_wardrobe_clothes()
	if not snapshot.has("equipment"):
		game._stock_drawer_loot()
		for zombie in game.zombies:
			if zombie.health == 0 and not zombie.has_loot():
				game._stock_zombie_loot(zombie)
	for zombie in game.zombies:
		if zombie.health != 0.0 or zombie.former_player:
			continue
		if not snapshot.has("corpse_gear_loot"):
			zombie.add_clothing_loot()
			if not snapshot.has("starting_footwear"):
				zombie.add_footwear_loot()
		elif zombie.loot.is_empty():
			zombie.stock_wearable_loot()
	for i in range(harvest.size()):
		game.crops[i].remaining = maxi(0, harvest[i])
	game.restore_dismantled(snapshot.get("dismantled", []), snapshot.get("removed_panels", PackedVector2Array()))
	# Older saves store only the rectangles.
	var fences: Variant = snapshot.get("built_fences", {})
	if fences is Dictionary or fences is Array:
		for edge in fences:
			if edge is Rect2 and edge.has_area() and game.PLAY_AREA.encloses(edge) and not game.climbable_fences.has(edge):
				var hp: int = fences[edge] if fences is Dictionary else game.HighFence.DURABILITY
				if hp > 0:
					game.built_fences[edge] = game.HighFence.new(edge, hp)
	game._update_obstacles()
	if saved_cars == null:
		game.fleet.generate(game)
	else:
		game.fleet.restore(game, saved_cars)
	if game.round_state == game.RoundState.DEAD and not snapshot.has("character_lives"):
		game.round_state = game.RoundState.RUNNING
		game._kill_player(game.death_reason if not game.death_reason.is_empty() else "Герой погиб.")
	elif game.round_state == game.RoundState.RUNNING and game.fleet.driver == null and game.resting_at == null and not game._can_stand(game.player_position, game.PLAYER_RADIUS):
		game.player_position = game._random_house_spawn()
	game.minimap.restore_exploration(snapshot.get("minimap_explored", {}))
	game.minimap.restore_marks(snapshot.get("map_marks", []))
	if not snapshot.has("skill_books"):
		game._stock_books()
	elif snapshot.has("bookstores") and not snapshot.has("distributed_books"):
		game._trim_old_bookstores()
	var screens: Variant = snapshot.get("televisions")
	if screens is Array:
		for i in range(mini(screens.size(), game.televisions.size())):
			if screens[i] is Dictionary:
				game.televisions[i].restore(screens[i])
	else:
		game._stock_editions(Inventory.Product.VHS, Inventory.Video.COUNT)
	game.inventory.guide_progress.clear()
	var guides: Variant = snapshot.get("guide_progress")
	if guides is Dictionary:
		for product in Inventory.GUIDES:
			game.inventory.guide_progress[product] = clampf(guides[product], 0.0, 1.0) if guides.get(product) is float and is_finite(guides[product]) else 0.0
	else:
		game._stock_guides()
	game.inventory.leisure_progress.clear()
	game.inventory.leisure_finished.clear()
	game.inventory.watched_segments.clear()
	var viewed: Variant = snapshot.get("watched_segments")
	if viewed is Dictionary:
		for key in viewed:
			if not key is int or key <= Inventory.VHS_OFFSET or key > Inventory.VHS_OFFSET + Inventory.Video.COUNT:
				continue
			if not viewed[key] is Array:
				continue
			var length := Inventory.Video.duration(key - Inventory.VHS_OFFSET)
			var spans: Array = []
			for part in viewed[key]:
				if part is Vector2 and part.x >= 0 and part.x < part.y and part.y <= length:
					spans.append(part)
			game.inventory.watched_segments[key] = spans
	var finished: Variant = snapshot.get("leisure_finished")
	var reading: Variant = snapshot.get("leisure_progress")
	if reading is Dictionary:
		for id in reading:
			if id is int and id >= 1 and id <= Inventory.VHS_OFFSET + Inventory.Video.COUNT and reading[id] is float and is_finite(reading[id]):
				game.inventory.leisure_progress[id] = clampf(reading[id], 0.0, 1.0)
				if game.inventory.leisure_progress[id] >= 1.0:
					# Older saves only have the read mark. Start their wait at the saved time.
					var day: float = game.inventory.reading_day
					if finished is Dictionary and finished.get(id) is float and is_finite(finished[id]):
						day = clampf(finished[id], 0.0, day)
					game.inventory.leisure_finished[id] = day
	else:
		game._stock_leisure()
	for key in game.inventory.skills:
		var skill = game.inventory.skills[key]
		var saved: Variant = snapshot.get(key)
		if saved is Vector2i and key in ["blunt_skill", "edged_skill"]:
			skill.reset()
			skill.restore_progress(saved.x, saved.y)
		else:
			skill.restore(saved)
	game.nearby = game._nearest_interaction()
	game._update_view()
	return true


func _valid_container_sizes(game, decoded: Array, expanded_drawers: bool, modern: bool) -> bool:
	for i in range(decoded.size()):
		var fixture = game.containers[i]
		var expected: int = Inventory.STORAGE_SIZE if not expanded_drawers and fixture.is_drawer() else fixture.items.size()
		if decoded[i].size() < expected or (not modern and decoded[i].size() != expected):
			return false
	return true


func _restore_ground_items(game, entries: Variant) -> void:
	game.ground_items.clear()
	if not entries is Array:
		return
	for entry in entries:
		if not entry is Array or entry.size() != 2 or not _world_point(entry[0], game.PLAY_AREA):
			continue
		var decoded := Inventory.decode_slots([entry[1]], 1)
		if not decoded.is_empty() and decoded[0] != null:
			game.ground_items.append(game.GroundItem.new(entry[0], decoded[0]))


func _opening_strength(opening, entry: Variant) -> int:
	if entry.y == 0:
		return 0
	var maximum: int = opening.max_strength()
	var previous := maximum
	if entry is Vector3i:
		previous = entry.z
	else:
		var legacy := 1 if opening.is_window else 3
		var new_default := 50 if opening.is_window else 100
		if maximum == new_default and entry.y <= legacy:
			previous = legacy
	return clampi(roundi(float(entry.y) / previous * maximum), 1, maximum)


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
	game.flashlight_on = player.get("flashlight_on") == true
	game.flashlight_drain_fraction = 0.0
	if facing is Vector2 and facing.is_finite() and not facing.is_zero_approx():
		game.player_facing = facing.normalized()
	game.player_health = roundi(_number(player, "health", game.MAX_HEALTH, 0, game.MAX_HEALTH))
	game.injuries.restore(player.get("injuries"), game.ZOMBIE_HIT_ZONES.size(), game.MAX_HEALTH)
	game.health_recovery_minutes = _number(player, "health_recovery_minutes", 0.0, 0.0, game.HEALTH_RECOVERY_INTERVAL)
	game.health_recovery_fraction = _number(player, "health_recovery_fraction", 0.0, 0.0, 1.0)
	game.overload_damage_minutes = _number(player, "overload_damage_minutes", 0.0, 0.0, game.OVERLOAD_RULES.damage_interval_minutes)
	game.overload_damage_fraction = _number(player, "overload_damage_fraction", 0.0, 0.0, 1.0)
	var held: Variant = player.get("weapon_product")
	game._select_hand_item(held if held is int and Inventory.is_hand_item(held) else Inventory.Product.CROWBAR)
	if Inventory.is_weapon(game.held_product):
		game.integrity = roundi(_number(player, "integrity", game.MAX_INTEGRITY, 0, game.MAX_INTEGRITY))
	game.stamina = _number(player, "stamina", game.MAX_STAMINA, 0, game.MAX_STAMINA)
	game.hunger = _number(player, "hunger", 0, 0, 100)
	game.thirst = _number(player, "thirst", 0, 0, 100)
	game.sadness = _number(player, "sadness", 0, 0, 100)
	game.sadness_days = _number(player, "sadness_days", 0, 0, game.SADNESS_RULES.days) if game.high_sadness() else 0.0
	game.fatigue = _number(player, "fatigue", 0, 0, 100)
	game.sprint_exhausted = player.get("exhausted") == true
	var rest: Variant = player.get("rest")
	var exit_point: Variant = player.get("rest_exit")
	if rest is int and rest >= 0 and _world_point(exit_point, game.PLAY_AREA):
		# Chair counts vary by kitchen and earlier furniture may have been dismantled.
		for place in game.rest_places:
			if place.rect.get_center() == game.player_position:
				game.resting_at = place
				game.rest_exit_position = exit_point
				break
		if game.resting_at == null:
			game.player_position = exit_point
	var was_dead: bool = snapshot.get("round_state") == game.RoundState.DEAD or game.player_health == 0
	game.round_state = game.RoundState.DEAD if was_dead else game.RoundState.RUNNING
	game.death_reason = str(snapshot.get("death_reason", ""))
	game.spawn_left = _number(snapshot, "spawn_left", float(game.settings.values.spawn_seconds), 0, game.settings.max_spawn() * (1.0 + float(game.ZOMBIE_RULES.spawn_jitter)))
	game.world_time = _number(snapshot, "world_time", game.START_TIME, 0, 1.0e12)
	game.virus_death_at = _number(player, "virus_death_at", -1.0, -1.0, 1.0e12)
	game.virus_started_at = -1.0
	if game.virus_death_at >= 0.0:
		# Older saves only recorded the deadline. Estimate onset from the typical duration.
		var rules: Dictionary = game.injuries.rules
		var onset := clampf(game.virus_death_at - (rules.virus_min_days + rules.virus_max_days) * 0.5 * game.DAY_DURATION, 0.0, game.world_time)
		game.virus_started_at = _number(player, "virus_started_at", onset, 0.0, game.world_time)
		game.stamina = minf(game.stamina, game.stamina_limit())
	game.character_started_at = _number(player, "started_at", minf(game.START_TIME, game.world_time), 0, game.world_time)
	game.zombies_killed = roundi(_number(player, "zombies_killed", 0, 0, 2147483647))
	game.restore_calendar_start(snapshot.get("calendar_start"))
	game.weather.wetness = _number(snapshot, "wetness", 0.0, 0.0, 1.0)
	game.weather.snow_cover = _number(snapshot, "snow_cover", 0.0, 0.0, 1.0)
	var alarm := _number(snapshot, "alarm_at", -1, -1, 1.0e12)
	game.alarm_at = alarm if alarm > game.world_time and alarm - game.world_time <= game.DAY_DURATION else -1.0
	game.sleep_until = -1.0
	game.sleep_on_ground = false
	var sleeping_on_ground: bool = player.get("sleep_on_ground") == true and game.resting_at == null
	if game.round_state == game.RoundState.RUNNING and (sleeping_on_ground or (game.resting_at != null and game.resting_at.is_bed)):
		var wake_at := _number(snapshot, "sleep_until", -1, -1, 1.0e12)
		if wake_at > game.world_time and wake_at - game.world_time <= game.DAY_DURATION:
			game.sleep_until = wake_at
			game.sleep_on_ground = sleeping_on_ground
	if snapshot.get("rng_state") is int:
		game.rng.state = snapshot.rng_state


func _restore_zombies(game, zombies: Array, legacy_movement: bool) -> void:
	game.zombies.clear()
	game.zombie_group_leaders.clear()
	game.next_zombie_group = 1
	game.zombie_group_left = 0.0
	for entry in zombies:
		if not entry is Dictionary or not _world_point(entry.get("position"), game.PLAY_AREA):
			continue
		var maximum := roundi(_number(entry, "max_health", game.ZOMBIE_HEALTH, 1, 2147483647))
		var remaining := _number(entry, "health", maximum, 0, maximum)
		if not entry.has("max_health"):
			var old_health := _number(entry, "health", LEGACY_ZOMBIE_HEALTH, 0.0, LEGACY_ZOMBIE_HEALTH)
			if old_health > 0.0:
				maximum = game._roll_combat_stat(game.ZOMBIE_HEALTH, game.ZOMBIE_RULES.health_deviation)
			remaining = roundi(maximum * old_health / LEGACY_ZOMBIE_HEALTH)
		var speed := _number(entry, "speed", game.ZOMBIE_RULES.speed_min, 1, 500)
		if legacy_movement and speed >= 80.0 and speed <= 96.0 and game.ZOMBIE_RULES.speed_min == 32.0 and game.ZOMBIE_RULES.speed_max == 38.4:
			speed *= 0.4
		var zombie = game.Zombie.new(entry.position, speed, maximum)
		var outfit: Variant = entry.get("outfit")
		if outfit is Vector2i and outfit.x >= 0 and outfit.x < Clothing.SHIRT_VARIANTS and outfit.y >= 0 and outfit.y < Clothing.DENIM_VARIANTS:
			zombie.outfit = outfit
		var condition: Variant = entry.get("clothing_condition")
		if condition is Vector2i and condition.x >= 1 and condition.x <= 100 and condition.y >= 1 and condition.y <= 100:
			zombie.clothing_condition = condition
		var dirt: Variant = entry.get("clothing_dirt")
		if dirt is Vector3i and dirt == dirt.clamp(Vector3i.ZERO, Vector3i.ONE * 100):
			zombie.clothing_dirt = dirt
		var footwear: Variant = entry.get("footwear")
		if footwear is int and (footwear == -1 or Inventory.is_footwear(footwear)):
			zombie.footwear = footwear
		zombie.health = remaining
		zombie.former_player = entry.get("former_player") == true
		if zombie.former_player and zombie.health == 0:
			zombie.reanimate_at = _number(entry, "reanimate_at", -1, -1, 1.0e12)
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
		var saved_loot: Variant = entry.get("loot")
		if saved_loot is Array and (saved_loot.size() in [Inventory.STORAGE_SIZE, zombie.WEARABLE_SLOTS] or (zombie.former_player and saved_loot.size() >= Inventory.STORAGE_SIZE)):
			var decoded := Inventory.decode_slots(saved_loot, saved_loot.size())
			if not decoded.is_empty():
				if decoded.size() == Inventory.STORAGE_SIZE or (zombie.former_player and not entry.has("head_slot")):
					decoded.insert(zombie.HEAD_LOOT, null)
				zombie.loot.assign(decoded)
				if not entry.has("clothing_dirt"):
					var slots := [zombie.SHIRT_LOOT, zombie.JEANS_LOOT, zombie.FOOTWEAR_LOOT]
					for i in range(slots.size()):
						var worn = zombie.loot[slots[i]]
						if worn != null:
							worn.dirt = zombie.clothing_dirt[i]
				for slot: int in [zombie.SHIRT_LOOT, zombie.JEANS_LOOT]:
					if saved_loot[slot] is Vector3i and zombie.loot[slot] != null:
						zombie.loot[slot].durability = zombie.clothing_condition.x if slot == zombie.SHIRT_LOOT else zombie.clothing_condition.y
		if _world_point(entry.get("target"), game.PLAY_AREA):
			zombie.target = entry.target
		if entry.get("facing") is Vector2 and entry.facing.is_finite() and not entry.facing.is_zero_approx():
			zombie.facing = entry.facing.normalized()
		zombie.fall_left = _number(entry, "fall_left", 0.0, 0.0, game.ZOMBIE_FALL_TIME)
		zombie.fall_origin = entry.get("fall_origin") if _world_point(entry.get("fall_origin"), game.PLAY_AREA) else zombie.position
		var fall_facing: Variant = entry.get("fall_facing")
		zombie.fall_facing = fall_facing.normalized() if fall_facing is Vector2 and fall_facing.is_finite() and not fall_facing.is_zero_approx() else zombie.facing
		if zombie.health > 0:
			zombie.prone_left = _number(entry, "prone_left", 0.0, 0.0, game.ZOMBIE_PRONE_TIME)
			zombie.rise_left = _number(entry, "rise_left", 0.0, 0.0, game.ZOMBIE_RISE_TIME)
			var shove_direction: Variant = entry.get("shove_direction")
			if shove_direction is Vector2 and shove_direction.is_finite() and not shove_direction.is_zero_approx():
				zombie.shove_direction = shove_direction.normalized()
				zombie.shove_left = _number(entry, "shove_left", 0.0, 0.0, game.SHOVE_RECOIL_TIME)
		game.zombies.append(zombie)
	game._rebuild_zombie_group_leaders()


func _number(data: Dictionary, key: String, fallback: float, low: float, high: float) -> float:
	var value: Variant = data.get(key, fallback)
	return clampf(float(value), low, high) if (value is int or value is float) and is_finite(float(value)) else fallback


func _world_point(value: Variant, bounds: Rect2) -> bool:
	return value is Vector2 and value.is_finite() and bounds.has_point(value)
