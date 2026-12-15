extends Control

signal alarm_changed(minute: int)

const FRAME := Rect2(260, 308, 384, 214)

var _time_input: LineEdit
var _error_label: Label


func _ready() -> void:
	var title := Label.new()
	title.text = "Будильник"
	title.position = Vector2(282, 325)
	title.add_theme_font_size_override("font_size", 25)
	add_child(title)
	_time_input = LineEdit.new()
	_time_input.position = Vector2(282, 373)
	_time_input.size = Vector2(340, 38)
	_time_input.placeholder_text = "ЧЧ:ММ"
	_time_input.max_length = 5
	_time_input.text_submitted.connect(func(_text): _submit())
	add_child(_time_input)
	_error_label = Label.new()
	_error_label.position = Vector2(282, 414)
	_error_label.add_theme_color_override("font_color", Color("#edbd73"))
	add_child(_error_label)
	_button("Установить", Rect2(282, 458, 110, 40), _submit)
	_button("Выключить", Rect2(400, 458, 110, 40), func(): alarm_changed.emit(-1))
	_button("Закрыть", Rect2(518, 458, 104, 40), hide)
	hide()


func open_editor(display_time: String) -> void:
	show()
	_time_input.text = display_time
	_error_label.text = ""
	_time_input.grab_focus()
	_time_input.select_all()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.055, 0.08, 0.08, 0.65))
	draw_rect(FRAME, Color("#171f20"))
	draw_rect(FRAME, Color("#8ac5aa"), false)


func _submit() -> void:
	var fields := _time_input.text.strip_edges().split(":")
	if fields.size() == 2 and fields[0].is_valid_int() and fields[1].is_valid_int():
		var hours := int(fields[0])
		var minutes := int(fields[1])
		if hours >= 0 and hours < 24 and minutes >= 0 and minutes < 60:
			alarm_changed.emit(hours * 60 + minutes)
			return
	_error_label.text = "Введи время от 00:00 до 23:59."


func _button(label: String, rect: Rect2, action: Callable) -> void:
	var button := Button.new()
	button.text = label
	button.position = rect.position
	button.size = rect.size
	add_child(button)
	button.pressed.connect(action)
