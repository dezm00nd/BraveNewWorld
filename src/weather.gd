extends RefCounted

enum Event { DRY, RAIN, STORM, SNOW }

const MONTH_DAYS := [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]

var rain := 0.0
var snow := 0.0
var fog := 0.0
var clouds := 0.0
var wind := 0.0
var flash := 0.0
var lightning_id := -1
var wetness := 0.0
var snow_cover := 0.0
var month := 1

var _rules: Dictionary
var _source := Vector2i.ZERO
var _date_stamp := -1
var _event := Event.DRY
var _starts := 0.0
var _ends := 0.0
var _intensity := 0.0
var _cloud_cover := 0.0
var _fog_cover := 0.0
var _lightning_interval := 0.3
var _base_wind := 0.0


func _init(rules: Dictionary) -> void:
	_rules = rules


func update(world_time: float, day_duration: float, calendar_start: int, map_seed: int) -> void:
	var day := floori(world_time / day_duration)
	var source := Vector2i(day, map_seed)
	if _source != source or _date_stamp != calendar_start:
		_source = source
		_date_stamp = calendar_start
		_plan_day(Time.get_date_dict_from_unix_time(calendar_start + day * 86400), map_seed)
	var hour := 24.0 * fposmod(world_time, day_duration) / day_duration
	var envelope := smoothstep(_starts, _starts + 0.35, hour) * (1.0 - smoothstep(_ends - 0.5, _ends, hour))
	rain = _intensity * envelope if _event == Event.RAIN or _event == Event.STORM else 0.0
	snow = _intensity * envelope if _event == Event.SNOW else 0.0
	fog = _fog_cover * smoothstep(1.0, 4.5, hour) * (1.0 - smoothstep(6.0, 9.0, hour))
	clouds = lerpf(_cloud_cover, 0.95 if _event == Event.STORM else 0.74, envelope)
	wind = _base_wind + 24.0 * rain
	flash = 0.0
	lightning_id = -1
	if _event == Event.STORM and envelope > 0.45:
		var storm_hour := hour - _starts
		var interval := maxf(_lightning_interval, 3.5 * 24.0 / day_duration)
		var slot := floori(storm_hour / interval)
		var seconds_since_flash := fposmod(storm_hour, interval) * day_duration / 24.0
		flash = 0.46 * (1.0 - smoothstep(0.0, 0.24, seconds_since_flash))
		# Thunder follows the flash and remains a single event at low frame rates.
		if seconds_since_flash >= 0.55 and seconds_since_flash < 1.75:
			lightning_id = hash([_source, slot, _date_stamp])


func outdoor_temperature(base: float) -> float:
	var cold_air := smoothstep(0.0, 0.2, snow)
	return lerpf(base, minf(base, 0.7), cold_air)


func advance_ground(hours: float, temperature: float, daylight: float) -> void:
	# Normalized surface reservoirs. Meltwater feeds the same depressions as rain.
	var sun := daylight * (1.0 - clouds)
	var melt_rate := maxf(temperature, 0.0) * (0.014 + 0.009 * sun) + rain * 0.11
	var melted := minf(snow_cover, hours * melt_rate)
	snow_cover = clampf(snow_cover + snow * hours * 0.41 - melted, 0.0, 1.0)
	var evaporation := (0.028 + maxf(temperature, 0.0) * 0.004 + sun * 0.095 + wind * 0.0006)
	evaporation *= 1.0 - 0.8 * smoothstep(0.0, 0.3, snow_cover)
	wetness = clampf(wetness + melted * 0.75 + hours * (rain * 0.72 - evaporation * (1.0 - rain)), 0.0, 1.0)


func _plan_day(date: Dictionary, map_seed: int) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = hash([map_seed, date.year, date.month, date.day, 4619])
	month = date.month
	var index := month - 1
	var year: int = date.year
	var leap := year % 4 == 0 and (year % 100 != 0 or year % 400 == 0)
	var days := float(MONTH_DAYS[index]) + int(index == 1 and leap)
	var wet := clampf(float(_rules.wet_days[index]) / days, 0.0, 1.0)
	var snowy := clampf(float(_rules.snow_days[index]) / days, 0.0, wet)
	var roll := random.randf()
	_event = Event.DRY
	if roll < snowy:
		_event = Event.SNOW
	elif roll < wet:
		var storm_chance := clampf(float(_rules.storm_chance[index]) / 100.0, 0.0, 1.0)
		_event = Event.STORM if random.randf() < storm_chance else Event.RAIN
	_cloud_cover = random.randf_range(0.22, 0.53) if _event != Event.DRY else random.randf_range(0.0, 0.27)
	_fog_cover = random.randf_range(0.38, 0.82) if _event != Event.SNOW and random.randf() < float(_rules.fog_chance) / 100.0 else 0.0
	_base_wind = maxf(0.0, float(_rules.wind_mph[index])) * 2.5 * random.randf_range(0.7, 1.25)
	_starts = random.randf_range(13.0, 19.0) if _event == Event.STORM else random.randf_range(0.6, 17.4)
	var duration := random.randf_range(1.4, 4.1) if _event == Event.STORM else random.randf_range(2.5, 8.0)
	_ends = minf(23.95, _starts + duration)
	_intensity = random.randf_range(0.74, 1.0) if _event == Event.STORM else random.randf_range(0.38, 0.83)
	_lightning_interval = random.randf_range(0.25, 0.46)
	if _event == Event.DRY:
		_starts = 25.0
		_ends = 26.0
