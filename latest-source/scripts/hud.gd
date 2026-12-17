extends CanvasLayer
signal open_requested
const MACHINA = preload("res://assets/fonts/PPNeueMachina-Ultrabold.otf")
const MANROPE = preload("res://assets/fonts/Manrope.ttf")
const MENU_ORDER = ["origin", "dragontrans", "itmo", "smtu", "domtn", "book", "shots"]
const NAMES = ["Лес мотивации", "Китайский причал", "Квартал науки", "Университет", "Центр заявок", "Библиотека", "Галерея концептов"]
@export var force_mobile_button: = false
var _medium: FontVariation
var _bold: FontVariation
var _extra: FontVariation
var _menu: Control
var _counter: Label
var _progress: Control
var _header_hit: Button
var _tasks_expanded: = true
var _menu_tween: Tween
var _revision: = 0
var _guide: Control
var _task_hint: Control
var _compass: Control
var _pins: Array[TextureRect] = []
var _north: Label
var _done: Dictionary = {}
var _ui_scale: = 1.0
var _open_height: = 230.0
var _touch_layer: Control
var _left_pad: Panel
var _right_pad: Panel
var _left_thumb: Panel
var _right_thumb: Panel
var _jump_button: Button
var _interact_button: Button
var _move_touch := -1
var _look_touch := -1
var _move_vector := Vector2.ZERO
var _look_vector := Vector2.ZERO
var _stick_radius := 64.0
var _left_center := Vector2.ZERO
var _right_center := Vector2.ZERO
func font(weight: float) -> FontVariation:
	var f: = FontVariation.new();f.base_font = MANROPE;f.variation_opentype = {2003265652: weight};return f
func label(text: String, size: int, f: Font, color: = Color(1, 1, 1, 0.9), outline: = false) -> Label:
	var l: = Label.new();l.text = text
	l.add_theme_font_override("font", f);l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if outline:

		l.add_theme_constant_override("outline_size", 4);l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
		l.add_theme_constant_override("shadow_offset_x", 0);l.add_theme_constant_override("shadow_offset_y", 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
func _ready() -> void :
	layer = 10
	_medium = font(500);_bold = font(700);_extra = font(800)
	_build_menu();_build_guide();_build_compass()
	if force_mobile_button or DisplayServer.is_touchscreen_available():
		_tasks_expanded = false
		_build_mobile()
	get_viewport().size_changed.connect(_layout)
	_layout()

func _touch_style(color: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.border_color = Color(1, 1, 1, 0.55)
	style.set_border_width_all(2)
	return style

func _touch_panel(parent: Control, color: Color) -> Panel:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _touch_style(color, 100))
	parent.add_child(panel)
	return panel

func _touch_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_override("font", MANROPE)
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_color_override("font_color", Color("151719"))
	button.add_theme_stylebox_override("normal", _touch_style(Color(1, 1, 1, 0.88), 48))
	button.add_theme_stylebox_override("pressed", _touch_style(Color(0.82, 0.87, 0.94, 0.96), 48))
	button.custom_minimum_size = Vector2(106, 88)
	button.size = Vector2(106, 88)
	add_child(button)
	return button

func _build_mobile() -> void:
	_touch_layer = Control.new()
	_touch_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_touch_layer)
	_left_pad = _touch_panel(_touch_layer, Color(0.03, 0.05, 0.09, 0.45))
	_right_pad = _touch_panel(_touch_layer, Color(0.03, 0.05, 0.09, 0.45))
	_left_thumb = _touch_panel(_touch_layer, Color(1, 1, 1, 0.8))
	_right_thumb = _touch_panel(_touch_layer, Color(1, 1, 1, 0.8))
	_jump_button = _touch_button("ПРЫЖОК")
	_jump_button.button_down.connect(func() -> void: Input.action_press("jump"))
	_jump_button.button_up.connect(func() -> void: Input.action_release("jump"))
	_interact_button = _touch_button("ДЕЙСТВ.")
	_interact_button.pressed.connect(func() -> void: open_requested.emit())
	_guide.hide()
	_task_hint.hide()

func _layout_mobile(screen: Vector2) -> void:
	_touch_layer.size = screen
	_stick_radius = clampf(minf(screen.x, screen.y) * 0.18, 74.0, 112.0)
	var margin := maxf(24.0, _stick_radius * 0.35)
	_left_center = Vector2(margin + _stick_radius, screen.y - margin - _stick_radius)
	_right_center = Vector2(screen.x - margin - _stick_radius, screen.y - margin - _stick_radius)
	for pad in [_left_pad, _right_pad]: pad.size = Vector2.ONE * _stick_radius * 2.0
	_left_pad.position = _left_center - Vector2.ONE * _stick_radius
	_right_pad.position = _right_center - Vector2.ONE * _stick_radius
	for thumb in [_left_thumb, _right_thumb]: thumb.size = Vector2.ONE * _stick_radius * 0.76
	_update_thumbs()
	_jump_button.position = Vector2(_left_center.x - _jump_button.size.x * 0.5, _left_center.y - _stick_radius * 2.4)
	_interact_button.position = Vector2(_right_center.x - _interact_button.size.x * 0.5, _right_center.y - _stick_radius * 2.4)

func _update_thumbs() -> void:
	var half := Vector2.ONE * _stick_radius * 0.38
	_left_thumb.position = _left_center + _move_vector * _stick_radius * 0.57 - half
	_right_thumb.position = _right_center + _look_vector * _stick_radius * 0.57 - half

func _stick_value(point: Vector2, center: Vector2) -> Vector2:
	var value := (point - center) / (_stick_radius * 0.76)
	return value.limit_length(1.0) if value.length() > 0.12 else Vector2.ZERO

func get_mobile_move() -> Vector2:
	return _move_vector

func get_mobile_look() -> Vector2:
	return _look_vector

func has_mobile_controls() -> bool:
	return _touch_layer != null
func _build_menu() -> void :
	_menu = Control.new();add_child(_menu)
	var glass: = ColorRect.new();glass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material: = ShaderMaterial.new();material.shader = preload("res://assets/ui/design-glass.gdshader")
	glass.material = material;_menu.add_child(glass)
	_menu.resized.connect( func(): material.set_shader_parameter("panel_size", _menu.size))
	var heading: = label("Исследуйте мир", 16, MACHINA)
	heading.position = Vector2(16, 14);heading.size = Vector2(156, 24);heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_menu.add_child(heading)
	var badge: = Panel.new();badge.position = Vector2(176, 14);badge.size = Vector2(36, 24)
	var style: = StyleBoxFlat.new();style.bg_color = Color("eaf3eb");style.set_corner_radius_all(8)
	badge.add_theme_stylebox_override("panel", style);_menu.add_child(badge)
	_counter = label("0/7", 12, _extra, Color(0, 0, 0, 0.9))
	_counter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER;_counter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_child(_counter)
	_progress = Control.new();_progress.position = Vector2(16, 56);_menu.add_child(_progress)
	_header_hit = Button.new();_header_hit.size = Vector2(228, 48)
	for state in ["normal", "hover", "pressed", "focus"]: _header_hit.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_header_hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_header_hit.pressed.connect(_toggle_tasks);_menu.add_child(_header_hit)
	_task_hint = Control.new();add_child(_task_hint)
	_key(_task_hint, "T", Vector2.ZERO, 24)
	var hint: = label("-  задания", 16, _medium, Color.WHITE, true);hint.position = Vector2(32, 0);hint.size.y = 24;hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER;_task_hint.add_child(hint)
func _key(parent: Control, text: String, pos: Vector2, width: float) -> void :
	var cap: = Panel.new();cap.position = pos;cap.size = Vector2(width, 24)
	var style: = StyleBoxFlat.new();style.bg_color = Color.WHITE;style.border_color = Color.BLACK
	style.set_border_width_all(1);style.set_corner_radius_all(4)
	cap.add_theme_stylebox_override("panel", style);parent.add_child(cap)
	var glyph: = label(text, 16, _bold, Color.BLACK)
	glyph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER;glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cap.add_child(glyph)
func _build_guide() -> void :
	_guide = Control.new();add_child(_guide)
	var entries = [["W A S D", "-  двигаться"], ["ESC", "-  курсор"], ["Shift", "- ускориться"], ["E", "- взаимодействие"]]
	for i in 4:
		var x: = 0.0
		for key in entries[i][0].split(" "):
			var width: = 40.0 if key == "ESC" else 52.0 if key == "Shift" else 24.0
			_key(_guide, key, Vector2(x, i * 36), width)
			x += width - 4
		var text: = label(entries[i][1], 16, _medium, Color.WHITE, true)
		text.position = Vector2(x + 12, i * 36);text.size.y = 24;text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER;_guide.add_child(text)
func _build_compass() -> void :
	_compass = Control.new();add_child(_compass)
	var shadow: = ColorRect.new();shadow.position = Vector2(-12, 18);shadow.size = Vector2(332, 64)
	var shadow_material: = ShaderMaterial.new();shadow_material.shader = preload("res://assets/ui/compass-shadow.gdshader")
	shadow.material = shadow_material;shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_compass.add_child(shadow)
	for i in 39:
		var tick: = ColorRect.new();tick.color = Color.WHITE
		tick.position = Vector2(i * 8, 34);tick.size = Vector2(2, 23 if (i + 1) % 5 == 0 else 13)
		_compass.add_child(tick)
	for i in 7:
		var pin: = TextureRect.new()
		pin.texture = load("res://assets/ui/design-question-a.svg")
		pin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;pin.size = Vector2(24, 24)
		pin.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_compass.add_child(pin);_pins.append(pin)
	_north = label("N", 16, _extra, Color.WHITE, true);_north.position = Vector2(150, 0);_compass.add_child(_north)
func _layout() -> void :
	var screen: = get_viewport().get_visible_rect().size
	_ui_scale = minf(1.0, minf(screen.x / 1440.0, screen.y / 771.0))
	for element in [_menu, _guide, _task_hint, _compass]: element.scale = Vector2.ONE * _ui_scale
	var height: = _open_height if _tasks_expanded else 52.0
	_menu.size = Vector2(228, height)
	_menu.position = Vector2(12, 12) if _touch_layer else Vector2(22 * _ui_scale, screen.y - (height + 26) * _ui_scale)
	_guide.position = Vector2(screen.x - 215 * _ui_scale, screen.y - 157 * _ui_scale)
	_task_hint.position = Vector2(262 * _ui_scale, screen.y - 50 * _ui_scale)
	_compass.position = Vector2(screen.x * 0.5 - 153 * _ui_scale, 18 * _ui_scale)
	if _touch_layer: _layout_mobile(screen)
func set_discovered(n: int, total: int) -> void :
	_counter.text = "%d/%d" % [n, total]
func set_case_progress(_cases: Array, discovered: Dictionary) -> void :
	_done = discovered.duplicate()
	for child in _progress.get_children(): child.queue_free()
	for i in MENU_ORDER.size():
		var done: = discovered.has(MENU_ORDER[i])
		var icon: = TextureRect.new();icon.texture = load("res://assets/ui/design-check.svg" if done else "res://assets/ui/design-circle.svg")
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;icon.size = Vector2(12 if done else 10, 10)
		icon.position = Vector2(-1 if done else 0, i * 24 + 5)
		_progress.add_child(icon)
		var text: = label(NAMES[i], 16, _medium, Color("22ba3d") if done else Color(1, 1, 1, 0.9))
		text.position = Vector2(18, i * 24 - 4);_progress.add_child(text)
func update_compass(points: Array) -> void :
	for i in mini(points.size(), _pins.size()):
		var angle: float = points[i]["angle"]
		_pins[i].visible = absf(angle) < PI * 0.5
		_pins[i].position = Vector2(141 + angle / (PI * 0.5) * 150, 0)
		var distance: float = points[i].get("distance", 0.0)
		_pins[i].modulate.a = lerpf(1.0, 0.07, smoothstep(3.0, 65.0, distance))
func update_north(angle: float) -> void :
	_north.visible = absf(angle) < PI * 0.5
	_north.position.x = 150 + angle / (PI * 0.5) * 150

func set_navigation(_title: String, _distance: float, _angle: float, _accent: Color, _complete: = false) -> void : pass
func _toggle_tasks() -> void :
	if _tasks_expanded: hide_tasks()
	else: reveal_tasks(false)
func _input(event: InputEvent) -> void :
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_T:
		_toggle_tasks();get_viewport().set_input_as_handled()
	if _touch_layer == null: return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _move_touch == -1 and touch.position.distance_to(_left_center) <= _stick_radius * 1.08:
				_move_touch = touch.index
				_move_vector = _stick_value(touch.position, _left_center)
			elif _look_touch == -1 and touch.position.distance_to(_right_center) <= _stick_radius * 1.08:
				_look_touch = touch.index
				_look_vector = _stick_value(touch.position, _right_center)
			else: return
		else:
			if touch.index == _move_touch:
				_move_touch = -1
				_move_vector = Vector2.ZERO
			elif touch.index == _look_touch:
				_look_touch = -1
				_look_vector = Vector2.ZERO
			else: return
		_update_thumbs()
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _move_touch:
			_move_vector = _stick_value(drag.position, _left_center)
		elif drag.index == _look_touch:
			_look_vector = _stick_value(drag.position, _right_center)
		else: return
		_update_thumbs()
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _touch_layer:
		_move_touch = -1
		_look_touch = -1
		_move_vector = Vector2.ZERO
		_look_vector = Vector2.ZERO
		Input.action_release("jump")
		_update_thumbs()
func reveal_tasks(auto_close: = true) -> void :
	_animate_tasks(true)
	var revision: = _revision
	if auto_close:
		await get_tree().create_timer(4.0).timeout
		if revision == _revision: hide_tasks()
func hide_tasks() -> void : _animate_tasks(false)
func _animate_tasks(expanded: bool) -> void :
	_revision += 1;_tasks_expanded = expanded
	if _menu_tween: _menu_tween.kill()
	_progress.visible = true
	_menu_tween = create_tween().set_parallel(true)
	var height: = _open_height if expanded else 52.0
	_menu_tween.tween_property(_menu, "size:y", height, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_menu_tween.tween_property(_menu, "position:y", get_viewport().get_visible_rect().size.y - (height + 26) * _ui_scale, 0.2)
	_menu_tween.tween_property(_progress, "modulate:a", 1.0 if expanded else 0.0, 0.15)
func show_prompt(_title: String, _text: String) -> void : pass
func hide_prompt() -> void : pass
func flash(_text: String) -> void : pass
