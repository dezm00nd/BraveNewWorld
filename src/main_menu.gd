extends Control

signal continue_requested
signal new_game_requested
signal quit_requested
signal settings_changed(values: Dictionary)
signal settings_closed
signal sound_preview_requested

const Settings = preload("res://game_settings.gd")
const INK := Color("#0e1415")
const PANEL := Color("#171f20")
const FRAME := Color("#354347")
const PAPER := Color("#e9e4d5")
const MUTED := Color("#a1afab")
const GREEN := Color("#8ac5aa")
const YELLOW := Color("#edbd73")
const PANEL_RECT := Rect2(92, 92, 534, 616)
const AUDIO_LABELS := {
	"volume": "Общая громкость", "player_steps": "Шаги героя", "zombie_steps": "Шаги зомби",
	"hits": "Удары", "music": "Музыка",
}
const CONTROL_ROWS := [
	["WASD / стрелки", "Ходьба"],
	["Shift", "Бег"],
	["ЛКМ", "Удар оружием"],
	["Пробел", "Толкнуть / ударить ногой"],
	["E", "Взаимодействие / перепрыгнуть забор"],
	["ПКМ по сантехнике", "Попить или постирать вещи"],
	["R у раковины", "Наполнить кастрюлю"],
	["G", "Строительство · 1, 2, 3"],
	["V", "Перепрыгнуть забор или калитку"],
	["L", "Включить или выключить фонарик"],
	["F", "Уснуть или проснуться"],
	["C", "Открыть окно персонажа"],
	["I", "Открыть экипировку"],
	["B", "Открыть инвентарь"],
	["M", "Открыть или закрыть карту"],
	["ЛКМ, перетаскивание", "Переместить предмет"],
	["ПКМ", "Меню, разбор объекта или обыск"],
	["Колесо мыши", "Прокрутить список"],
	["ПКМ по машине", "Осмотр, посадка, багажник"],
	["E у машины / в ней", "Сесть за руль / выйти"],
	["W / S · A / D", "Вперёд / назад · поворот"],
	["R / T / L", "Зажигание / багажник / фары"],
	["Пробел за рулём", "Тормоз"],
	["Esc", "Закрыть окно или открыть меню"],
	["R / Enter после смерти", "Создать нового персонажа"],
]
const CONTROL_ROW_HEIGHT := 16
const CONTROLS_TABLE := Rect2(127, 207, 462, 408)

var _home: Control
var _settings: Control
var _controls: Control
var _confirmation: Control
var _continue: Button
var _new_game: Button
var _window_mode: OptionButton
var _resolution: OptionButton
var _detail: OptionButton
var _sliders := {}
var _slider_values := {}
var _status: Label
var _cancel_new_game: Button
var _controls_button: Button
var _controls_back: Button


func _ready() -> void:
	_home = _page()
	_settings = _page()
	_controls = _page()
	_confirmation = _page()
	_setup_home()
	_setup_settings()
	_setup_controls()
	_setup_confirmation()
	_status = _label(self, "", Rect2(127, 661, 462, 36), 15, YELLOW)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_switch_page(_home)


func show_home(can_continue: bool) -> void:
	show()
	_continue.disabled = not can_continue
	_continue.tooltip_text = "" if can_continue else "Сохранённой вылазки пока нет."
	_switch_page(_home)
	_focus_home()


func sync_settings(values: Dictionary) -> void:
	_window_mode.select(1 if values.fullscreen else 0)
	_resolution.select(Settings.RESOLUTIONS.keys().find(values.resolution))
	_detail.select(0 if values.details else 1)
	for key in _sliders:
		_sliders[key].set_value_no_signal(values[key])
	_update_value_labels()


func set_auto_resolution(size: Vector2i) -> void:
	_resolution.set_item_text(0, "Авто (%d × %d)" % [size.x, size.y])


func handle_escape() -> void:
	if _settings.visible:
		_close_settings()
	elif _controls.visible:
		_close_controls()
	elif _confirmation.visible:
		_cancel_confirmation()
	elif not _continue.disabled:
		continue_requested.emit()


func set_status(message: String) -> void:
	_status.text = message


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(INK, 0.70))
	draw_rect(PANEL_RECT, PANEL)
	draw_rect(PANEL_RECT, FRAME, false, 1.0)
	draw_rect(Rect2(PANEL_RECT.position + Vector2(35, 38), Vector2(46, 3)), YELLOW)
	if _controls.visible:
		for i in range(CONTROL_ROWS.size() + 1):
			var row := Rect2(CONTROLS_TABLE.position + Vector2(0, i * CONTROL_ROW_HEIGHT), Vector2(CONTROLS_TABLE.size.x, CONTROL_ROW_HEIGHT))
			draw_rect(row, Color("#232e2e") if i % 2 == 0 else Color("#1c2626"))
		var divider := CONTROLS_TABLE.position + Vector2(183, 0)
		draw_line(divider, divider + Vector2(0, CONTROLS_TABLE.size.y), FRAME)
		draw_rect(CONTROLS_TABLE, FRAME, false)


func _setup_home() -> void:
	var title := str(ProjectSettings.get_setting("application/config/name")).to_upper()
	var heading := _label(_home, title, Rect2(127, 151, 462, 95), 36, PAPER)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_continue = _button(_home, "Продолжить", Rect2(127, 264, 462, 57), func(): continue_requested.emit(), true)
	_new_game = _button(_home, "Новая игра", Rect2(127, 333, 462, 57), _request_new_game)
	_button(_home, "Настройки", Rect2(127, 402, 462, 57), _open_settings)
	_controls_button = _button(_home, "Управление", Rect2(127, 471, 462, 57), _open_controls)
	_button(_home, "Выход", Rect2(127, 540, 462, 57), func(): quit_requested.emit())


func _setup_settings() -> void:
	_label(_settings, "Настройки", Rect2(127, 137, 462, 55), 38, PAPER)
	_label(_settings, "Режим экрана", Rect2(127, 195, 215, 25), 16, MUTED)
	_label(_settings, "Разрешение", Rect2(374, 195, 215, 25), 16, MUTED)
	_window_mode = _options(Rect2(127, 220, 215, 39), ["Оконный", "Полный экран"])
	var resolutions: Array[String] = ["Авто"]
	for size: Vector2i in Settings.RESOLUTIONS.values():
		if size != Vector2i.ZERO:
			resolutions.append("%d × %d" % [size.x, size.y])
	_resolution = _options(Rect2(374, 220, 215, 39), resolutions)
	_label(_settings, "Детализация", Rect2(127, 277, 215, 25), 16, MUTED)
	_detail = _options(Rect2(374, 270, 215, 39), ["Высокая", "Низкая"])
	var y := 325.0
	for channel in AUDIO_LABELS:
		_slider_row(channel, AUDIO_LABELS[channel], y, 0, 100)
		y += 40.0
	_slider_row("spawn_seconds", "Появление зомби", 536, Settings.min_spawn(), Settings.max_spawn())
	_button(_settings, "Проверить звук", Rect2(127, 596, 216, 42), func(): sound_preview_requested.emit())
	_button(_settings, "Назад", Rect2(369, 596, 220, 42), _close_settings, true)
	_window_mode.item_selected.connect(func(_index): _emit_settings())
	_resolution.item_selected.connect(func(_index): _emit_settings())
	_detail.item_selected.connect(func(_index): _emit_settings())


func _setup_confirmation() -> void:
	_label(_confirmation, "Новая игра", Rect2(127, 151, 462, 55), 38, PAPER)
	var message := _label(_confirmation, "Текущая вылазка и прогресс навыков будут сброшены.", Rect2(127, 242, 423, 64), 22, PAPER)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_button(_confirmation, "Начать с нуля", Rect2(127, 354, 462, 57), func(): new_game_requested.emit(), true)
	_cancel_new_game = _button(_confirmation, "Отмена", Rect2(127, 424, 462, 57), _cancel_confirmation)


func _setup_controls() -> void:
	_label(_controls, "Управление", Rect2(127, 143, 462, 53), 38, PAPER)
	_label(_controls, "Клавиша", Rect2(139, CONTROLS_TABLE.position.y, 159, CONTROL_ROW_HEIGHT), 15, MUTED)
	_label(_controls, "Действие", Rect2(322, CONTROLS_TABLE.position.y, 255, CONTROL_ROW_HEIGHT), 15, MUTED)
	for i in range(CONTROL_ROWS.size()):
		var y := CONTROLS_TABLE.position.y + (i + 1) * CONTROL_ROW_HEIGHT
		_label(_controls, CONTROL_ROWS[i][0], Rect2(139, y, 159, CONTROL_ROW_HEIGHT), 15, PAPER)
		_label(_controls, CONTROL_ROWS[i][1], Rect2(322, y, 255, CONTROL_ROW_HEIGHT), 15, PAPER)
	_controls_back = _button(_controls, "Назад", Rect2(127, 620, 462, 43), _close_controls, true)


func _open_controls() -> void:
	_switch_page(_controls)
	_controls_back.grab_focus()


func _close_controls() -> void:
	_switch_page(_home)
	_controls_button.grab_focus()


func _focus_home() -> void:
	var target := _new_game if _continue.disabled else _continue
	target.grab_focus()


func _switch_page(page: Control) -> void:
	_home.visible = page == _home
	_settings.visible = page == _settings
	_controls.visible = page == _controls
	_confirmation.visible = page == _confirmation
	set_status("")
	queue_redraw()


func _request_new_game() -> void:
	if _continue.disabled:
		new_game_requested.emit()
	else:
		_switch_page(_confirmation)
		_cancel_new_game.grab_focus()


func _cancel_confirmation() -> void:
	_switch_page(_home)
	_new_game.grab_focus()


func _open_settings() -> void:
	_switch_page(_settings)
	_window_mode.grab_focus()


func _close_settings() -> void:
	_switch_page(_home)
	_focus_home()
	settings_closed.emit()


func _update_value_labels() -> void:
	for key in _sliders:
		_slider_values[key].text = ("%d с" if key == "spawn_seconds" else "%d%%") % int(_sliders[key].value)


func _emit_settings() -> void:
	_update_value_labels()
	var values := {
		"fullscreen": _window_mode.selected == 1,
		"resolution": Settings.RESOLUTIONS.keys()[_resolution.selected],
		"details": _detail.selected == 0,
	}
	for key in _sliders:
		values[key] = int(_sliders[key].value)
	settings_changed.emit(values)


func _page() -> Control:
	var page := Control.new()
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(page)
	return page


func _label(parent: Control, message: String, rect: Rect2, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = message
	label.position = rect.position
	label.size = rect.size
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label


func _button(parent: Control, title: String, rect: Rect2, action: Callable, primary := false) -> Button:
	var button := Button.new()
	button.text = title
	button.position = rect.position
	button.size = rect.size
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_style_button(button, primary)
	parent.add_child(button)
	button.pressed.connect(action)
	return button


func _options(rect: Rect2, choices: Array[String]) -> OptionButton:
	var option := OptionButton.new()
	option.position = rect.position
	option.size = rect.size
	_style_button(option, false)
	for choice in choices:
		option.add_item(choice)
	_settings.add_child(option)
	return option


func _slider_row(key: String, caption: String, y: float, low: float, high: float) -> void:
	_label(_settings, caption, Rect2(127, y, 214, 27), 16, MUTED)
	var value := _label(_settings, "", Rect2(532, y, 57, 27), 16, PAPER)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var slider := HSlider.new()
	slider.position = Vector2(347, y + 1)
	slider.size = Vector2(179, 28)
	slider.min_value = low
	slider.max_value = high
	slider.step = 1.0
	_settings.add_child(slider)
	slider.value_changed.connect(func(_value): _emit_settings())
	_sliders[key] = slider
	_slider_values[key] = value


func _style_button(button: Button, primary: bool) -> void:
	var base := Color("#31483f") if primary else Color("#212c2d")
	button.add_theme_stylebox_override("normal", _box_style(base, FRAME, 1))
	button.add_theme_stylebox_override("hover", _box_style(base.lightened(0.12), GREEN, 1))
	button.add_theme_stylebox_override("pressed", _box_style(base.darkened(0.18), GREEN, 1))
	button.add_theme_stylebox_override("disabled", _box_style(PANEL, FRAME, 1))
	var focus := _box_style(Color.TRANSPARENT, GREEN, 2)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_color_override("font_color", PAPER)
	button.add_theme_color_override("font_hover_color", PAPER)
	button.add_theme_color_override("font_pressed_color", PAPER)
	button.add_theme_color_override("font_disabled_color", MUTED.darkened(0.35))
	button.add_theme_font_size_override("font_size", 18)


func _box_style(fill: Color, edge: Color, width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(width)
	style.content_margin_left = 16
	style.content_margin_right = 16
	return style
