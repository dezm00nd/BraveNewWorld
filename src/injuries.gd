extends RefCounted

const MedicineSkill = preload("res://medicine_skill.gd")
const Inventory = preload("res://inventory.gd")
const F = Inventory.Fabric
const NONE := -1
const NAMES := ["Царапина", "Рана", "Укус"]
const DRESSINGS := [F.DIRTY, F.CLEAN, F.DISINFECTED]
const BODY_ORIGIN := Vector2(225, 190)
const ZONE_PINS := [Vector2(14, 65), Vector2(37, 83), Vector2(17, 166), Vector2(0, 44), Vector2(0, 18)]
const LIST := Rect2(390, 249, 304, 320)
const ROW_HEIGHT := 64
const ROWS := 5
const ALCOHOL_BUTTON := Rect2(720, 341, 386, 32)
const REMOVE_BUTTON := Rect2(720, 606, 386, 31)


class Injury:
	var zone: int
	var kind: int
	var damage: int
	var dressing := NONE
	var infected := false
	var treated := false
	var progress := 0.0
	var age_hours := 0.0

	func _init(hit_zone: int, severity: int, loss: int) -> void:
		zone = hit_zone
		kind = severity
		damage = loss

	func can_apply(fabric: int) -> bool:
		return dressing == NONE or (dressing == F.DIRTY and fabric != F.DIRTY) or (dressing == F.CLEAN and fabric == F.DISINFECTED)

	func outstanding() -> int:
		return damage - floori(damage * progress)


var active: Array[Injury] = []
var selected: Injury
var scroll := 0
var rules := GameData.section("injury")
var _weights := PackedFloat32Array([rules.scratch_chance, rules.wound_chance, rules.bite_chance])
var _hours := PackedFloat64Array([rules.scratch_hours, rules.wound_hours, rules.bite_hours])
var _bleed := PackedFloat64Array([rules.scratch_bleed, rules.wound_bleed, rules.bite_bleed])
var _loss := 0.0
var _medicine: MedicineSkill
var healing_rate := 1.0


func _init(medicine: MedicineSkill) -> void:
	_medicine = medicine


func clear() -> void:
	active.clear()
	selected = null
	scroll = 0
	_loss = 0.0


func roll_kind(rng: RandomNumberGenerator) -> int:
	return rng.rand_weighted(_weights) if _weights[0] + _weights[1] + _weights[2] > 0 else 0


# Hundredths of a percent, in the same order as NAMES.
func protection(garment: Inventory.Stack) -> Vector3i:
	if garment == null:
		return Vector3i.ZERO
	var condition := clampi(garment.durability, 0, 100)
	if not Inventory.is_clothing(garment.product):
		return Vector3i.ZERO
	var key: String = Inventory.ITEM_KEYS[garment.product]
	return Vector3i(rules[key + "_scratch_protection"], rules[key + "_wound_protection"], rules[key + "_bite_protection"]) * condition


func register_hit(zone: int, damage: int, kind: int) -> Injury:
	selected = Injury.new(zone, kind, damage)
	active.push_front(selected)
	scroll = 0
	return selected


func bleeding() -> bool:
	for injury in active:
		if injury.dressing == NONE:
			return true
	return false


func infected() -> bool:
	for injury in active:
		if injury.infected:
			return true
	return false


func health_limit(maximum: int) -> int:
	for injury in active:
		if injury.dressing in [NONE, F.DIRTY] or injury.infected:
			return 0
		maximum -= injury.outstanding()
	return maxi(0, maximum)


func blood_loss_per_hour(injury: Injury) -> float:
	return _bleed[injury.kind] if injury.dressing == NONE else 0.0


func _healing_speed(injury: Injury, dressing: int) -> float:
	var fabric_bonus := float(rules.disinfected_speed) if dressing == F.DISINFECTED else 1.0
	var treatment := 1.0 + float(Inventory.item(Inventory.Product.MEDICAL_ALCOHOL).healing_bonus) / 100.0 if injury.treated else 1.0
	return fabric_bonus * _medicine.healing_multiplier() * treatment * healing_rate


func remaining(injury: Injury, dressing: int) -> float:
	return _hours[injury.kind] * (1.0 - injury.progress) / _healing_speed(injury, dressing)


func lifetime(fabric: int) -> float:
	return rules.disinfected_hours if fabric == F.DISINFECTED else rules.clean_hours


func until_change(injury: Injury) -> float:
	return maxf(0.0, lifetime(injury.dressing) - injury.age_hours)


func changes_needed(injury: Injury) -> int:
	var extra := remaining(injury, injury.dressing) - until_change(injury)
	return maxi(0, ceili(extra / lifetime(injury.dressing) - 1.0e-8))


static func zone_at(point: Vector2) -> int:
	# Mirror both sides of the diagram. Allow a little padding for narrow joints.
	var p := (point - BODY_ORIGIN).abs()
	if point.y < BODY_ORIGIN.y:
		return -1
	if p.y < 36 and p.x <= 19:
		return 4
	if p.y >= 36 and p.y < 51 and p.x <= 18:
		return 3
	if p.y >= 48 and p.y <= 159:
		var arm_x := clampf(32 + (p.y - 65) * 0.24, 32, 53)
		if p.x >= arm_x - (6 if p.y < 82 else 11) and p.x <= arm_x + 13:
			return 1
	if p.y >= 46 and p.y < 139 - p.x * 0.5 and p.x <= 27:
		return 0
	if p.y >= 125 and p.y <= 280 and p.x <= 29:
		return 2
	return -1


func select_zone(zone: int) -> void:
	var matches: Array[Injury] = []
	for injury in active:
		if injury.zone == zone:
			matches.append(injury)
	if matches.is_empty():
		return
	if selected in matches:
		selected = matches[(matches.find(selected) + 1) % matches.size()]
	else:
		selected = matches[0]
		for injury in matches:
			if injury.dressing == NONE:
				selected = injury
				break
	var index := active.find(selected)
	scroll = clampi(scroll, maxi(0, index - ROWS + 1), index)


func apply_alcohol(bag: Inventory) -> bool:
	if selected == null or not active.has(selected) or selected.treated:
		return false
	var index := bag.pack_item_index(Inventory.Product.MEDICAL_ALCOHOL)
	if index < 0:
		return false
	bag.take_one_from_pack(index)
	selected.treated = true
	return true


func remove_dirty_dressing(bag: Inventory) -> bool:
	if selected == null or not active.has(selected) or selected.dressing != F.DIRTY:
		return false
	if bag.take_into_pack(Inventory.Stack.new(Inventory.Product.RAGS, 1, F.DIRTY)) != 1:
		return false
	selected.dressing = NONE
	selected.age_hours = 0.0
	return true


func apply_dressing(bag: Inventory, fabric: int, rng: RandomNumberGenerator) -> bool:
	if selected == null or not active.has(selected) or not selected.can_apply(fabric) or not DRESSINGS.has(fabric):
		return false
	for i in range(bag.pack.size()):
		var stack := bag.pack[i]
		if stack.product != Inventory.Product.RAGS or stack.variant != fabric:
			continue
		if selected.dressing == F.DIRTY:
			# Swap equal weights even if the pack is at its limit.
			bag.exchange_for_dirty_rag(i)
		else:
			bag.take_one_from_pack(i)
		selected.dressing = fabric
		selected.age_hours = 0.0
		if fabric == F.DIRTY:
			selected.infected = selected.infected or rng.randf() * 100.0 < float(rules.infection_chance)
		elif fabric == F.DISINFECTED:
			selected.infected = false
		return true
	return false


# Return only the change in HP. Each injury can refund at most the damage of its hit.
func advance(hours: float) -> int:
	var restored := 0
	for i in range(active.size() - 1, -1, -1):
		var injury := active[i]
		if injury.dressing == NONE:
			_loss += hours * blood_loss_per_hour(injury)
			continue
		if injury.infected:
			var exposed := hours
			if injury.dressing != F.DIRTY and changes_needed(injury) == 0:
				exposed = minf(hours, remaining(injury, injury.dressing))
			_loss += exposed * float(rules.infection_damage)
		if injury.dressing == F.DIRTY:
			continue
		var before := injury.outstanding()
		var speed := _healing_speed(injury, injury.dressing)
		var elapsed := minf(hours, until_change(injury))
		injury.age_hours += elapsed
		injury.progress += elapsed * speed / _hours[injury.kind]
		if injury.progress >= 1.0 - 1.0e-9:
			injury.progress = 1.0
			active.remove_at(i)
			if selected == injury:
				selected = active.front() if not active.is_empty() else null
				scroll = 0
		elif until_change(injury) <= 1.0e-9:
			injury.dressing = F.DIRTY
		restored += before - injury.outstanding()
	scroll = mini(scroll, maxi(0, active.size() - ROWS))
	var damage := floori(_loss + 1.0e-8)
	_loss = maxf(0.0, _loss - damage) if not active.is_empty() else 0.0
	return restored - damage


func snapshot() -> Dictionary:
	var records := []
	for injury in active:
		records.append({"zone": injury.zone, "kind": injury.kind, "damage": injury.damage,
			"dressing": injury.dressing, "infected": injury.infected, "treated": injury.treated,
			"progress": injury.progress, "age_hours": injury.age_hours})
	return {"records": records, "loss": _loss}


func restore(data: Variant, zones: int, maximum: int) -> void:
	clear()
	if not data is Dictionary or not data.get("records") is Array:
		return
	for row in data.records:
		if not row is Dictionary or not row.get("zone") is int or row.zone < 0 or row.zone >= zones:
			continue
		if not row.get("kind") is int or row.kind < 0 or row.kind >= NAMES.size():
			continue
		if not row.get("damage") is int or row.damage <= 0 or row.damage > maximum:
			continue
		if not row.get("dressing") is int or (row.dressing != NONE and not DRESSINGS.has(row.dressing)):
			continue
		if not row.get("progress") is float or not is_finite(row.progress) or row.progress < 0 or row.progress >= 1:
			continue
		var injury := Injury.new(row.zone, row.kind, row.damage)
		injury.dressing = row.dressing
		injury.infected = row.get("infected") == true
		injury.treated = row.get("treated") == true
		injury.progress = row.progress
		if injury.dressing in [F.CLEAN, F.DISINFECTED] and row.get("age_hours") is float and is_finite(row.age_hours):
			injury.age_hours = clampf(row.age_hours, 0.0, lifetime(injury.dressing))
			if until_change(injury) <= 0.0:
				injury.dressing = F.DIRTY
		active.append(injury)
	if not active.is_empty():
		selected = active.front()
		if data.get("loss") is float and is_finite(data.loss):
			_loss = clampf(data.loss, 0.0, 1.0)


static func button(index: int) -> Rect2:
	return Rect2(720, 397 + 71 * index, 386, 64)
