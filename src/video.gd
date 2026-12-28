extends RefCounted

# The catalogue ID also determines the palette, scenery and running time.
const COUNT := 500
const PAGE := 6
const SERIES := [
	["Полуночный экспресс", "Ночной обход", "Свидетель", "Опасный поворот", "Тайный агент", "Погоня", "Перехват", "Чёрный седан", "Последний рейс", "Огни города"],
	["Красная планета", "Седьмое солнце", "Звёздный ветер", "Орбитальная станция", "Космический почтальон", "За горизонтом", "Пилот с Земли", "Гравитация", "Гости с Венеры", "Радиосигнал"],
	["Морской патруль", "Два капитана", "Паруса", "Белый кит", "Маяк", "Тихая бухта", "Дрейф", "Острова", "Солёный ветер", "Большая волна"],
	["Дороги Запада", "Красные скалы", "Дикие лошади", "Старатели", "Шериф", "Всадник", "Золотая лихорадка", "Форт на холме", "Искатели", "Земли прерий"],
	["Почтовый самолёт", "Хозяева неба", "Воздушный мост", "Отряд высоты", "Штурман", "Облачный край", "Над горами", "Лётная школа", "Храбрые сердца", "Крылатая почта"],
]
const EPISODES := ["Новый маршрут", "Чужой след", "Потеря связи", "Обратный отсчёт", "Встреча на рассвете", "Письмо", "Зов о помощи", "Буря", "Последний шанс", "Возвращение"]

var rect: Rect2
var vcr: bool
var power := false
var tape := 0
var playing := false
var minutes := 0.0
var page := 0


func _init(bounds: Rect2, has_vcr: bool) -> void:
	rect = bounds
	vcr = has_vcr


static func genre(id: int) -> int:
	return floori((id - 1) / 100.0)


static func title(id: int) -> String:
	var series: String = SERIES[genre(id)][floori((id - 1) / 10.0) % 10]
	return "%s · %s" % [series, EPISODES[(id - 1) % 10]]


static func duration(id: int) -> int:
	return 65 + posmod(hash(id), 61)


func advance(elapsed_minutes: float) -> void:
	if not playing:
		return
	minutes += elapsed_minutes
	var length := duration(tape)
	if minutes >= length - 0.000001:
		minutes = length
		playing = false


func transport(button: int) -> void:
	match button:
		0:
			power = not power
			if not power:
				playing = false
		1:
			if vcr and tape > 0:
				if minutes >= duration(tape):
					minutes = 0.0
				power = true
				playing = not playing
		2:
			playing = false
			minutes = 0.0


func snapshot() -> Dictionary:
	return {"vcr": vcr, "power": power, "tape": tape, "playing": playing, "minutes": minutes}


func restore(state: Dictionary) -> void:
	vcr = state.get("vcr", vcr) == true
	power = state.get("power") == true
	tape = int(state.get("tape", 0)) if vcr else 0
	if tape < 1 or tape > COUNT:
		tape = 0
	minutes = clampf(float(state.get("minutes", 0.0)), 0.0, duration(tape)) if tape else 0.0
	playing = power and tape > 0 and minutes < duration(tape) and state.get("playing") == true
	page = 0
