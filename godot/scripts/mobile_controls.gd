extends Control
## Two independent touch sticks. Left moves the player, right orbits the camera.

var move_vector := Vector2.ZERO
var look_vector := Vector2.ZERO

var _move_touch := -1
var _look_touch := -1
var _radius := 64.0
var _left_center := Vector2.ZERO
var _right_center := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	_radius = clampf(minf(size.x, size.y) * 0.105, 52.0, 82.0)
	var margin := maxf(24.0, _radius * 0.55)
	_left_center = Vector2(margin + _radius, size.y - margin - _radius)
	_right_center = Vector2(size.x - margin - _radius, size.y - margin - _radius)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _move_touch == -1 and touch.position.distance_to(_left_center) <= _radius * 1.55:
				_move_touch = touch.index
				move_vector = _stick_value(touch.position, _left_center)
			elif _look_touch == -1 and touch.position.distance_to(_right_center) <= _radius * 1.55:
				_look_touch = touch.index
				look_vector = _stick_value(touch.position, _right_center)
			else:
				return
		else:
			if touch.index == _move_touch:
				_move_touch = -1
				move_vector = Vector2.ZERO
			elif touch.index == _look_touch:
				_look_touch = -1
				look_vector = Vector2.ZERO
			else:
				return
		queue_redraw()
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _move_touch:
			move_vector = _stick_value(drag.position, _left_center)
		elif drag.index == _look_touch:
			look_vector = _stick_value(drag.position, _right_center)
		else:
			return
		queue_redraw()
		get_viewport().set_input_as_handled()


func _stick_value(point: Vector2, center: Vector2) -> Vector2:
	var value := (point - center) / (_radius * 0.76)
	return value.limit_length(1.0) if value.length() > 0.12 else Vector2.ZERO


func _draw() -> void:
	_draw_stick(_left_center, move_vector, "ХОДЬБА")
	_draw_stick(_right_center, look_vector, "ОБЗОР")


func _draw_stick(center: Vector2, value: Vector2, caption: String) -> void:
	draw_circle(center, _radius, Color(0.03, 0.05, 0.09, 0.42))
	draw_arc(center, _radius - 2.0, 0.0, TAU, 48, Color(1, 1, 1, 0.55), 2.0, true)
	draw_circle(center + value * _radius * 0.57, _radius * 0.38, Color(1, 1, 1, 0.78))
	var font := ThemeDB.fallback_font
	var font_size := 14
	var text_size := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	draw_string(font, center + Vector2(-text_size.x * 0.5, -_radius - 12.0), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(1, 1, 1, 0.9))


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_move_touch = -1
		_look_touch = -1
		move_vector = Vector2.ZERO
		look_vector = Vector2.ZERO
		queue_redraw()
