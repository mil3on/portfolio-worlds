extends CharacterBody3D


signal stepped(world_pos: Vector3, up: Vector3, running: bool)
signal swimming_stroke(world_pos: Vector3, forward: Vector3)

@export var planet_center: = Vector3.ZERO
@export var walk_speed: = 2.6
@export var run_speed: = 4.8

@export var pitch_min: = -1.15
@export var pitch_max: = 0.35
@export var jump_velocity: = 6.5
@export var gravity: = 18.0
@export var mouse_sensitivity: = 0.0025




@export var jump_windup: = 0.6

var input_enabled: = true
var seated: = false
var _scooter: Node3D
var _collision_was_disabled: = false
var _jump_windup_left: = 0.0
var _in_water: = false
var _swimming: = false
var _stroke_left: = 0.0
@onready var _planet: StaticBody3D = get_parent().get_node("Planet")
@onready var _mobile_hud: CanvasLayer = get_parent().get_node("HUD")
@onready var _camera: Camera3D = $CameraYaw/CameraPitch/SpringArm3D/Camera3D
var _base_fov := 65.0

@onready var cam_yaw: Node3D = $CameraYaw
@onready var spring: SpringArm3D = $CameraYaw / CameraPitch / SpringArm3D
@onready var model: Node3D = $Model

var _yaw: = 0.0
var _pitch: = -0.22
var _step_left: = 0.0
var _step_side: = 1.0
@onready var cam_pitch: Node3D = $CameraYaw / CameraPitch


func _ready() -> void :
	add_to_group("player")
	_base_fov = _camera.fov
	get_viewport().size_changed.connect(_update_mobile_fov)
	call_deferred("_update_mobile_fov")
	spring.add_excluded_object(get_rid())
	floor_max_angle = deg_to_rad(55.0)
	floor_snap_length = 0.5
	cam_pitch.rotation = Vector3(_pitch, 0.0, 0.0)
	_align()


func _update_mobile_fov() -> void:
	var screen := get_viewport().get_visible_rect().size
	var landscape_phone: bool = _mobile_hud != null and _mobile_hud.has_mobile_controls() and screen.x > screen.y
	_camera.fov = minf(_base_fov, 50.0) if landscape_phone else _base_fov


func play_interaction() -> void :
	if model.has_method("play_interaction"):
		model.play_interaction()


func set_water_state(in_water: bool) -> void :
	_in_water = in_water


func navigation_basis() -> Basis:
	return cam_yaw.global_basis


func is_swimming() -> bool:
	return _swimming


func mount_scooter(scooter: Node3D, left_handle: Node3D, right_handle: Node3D) -> void :
	_scooter = scooter
	_collision_was_disabled = $Collision.disabled
	$Collision.set_deferred("disabled", true)
	velocity = Vector3.ZERO
	model.rotation.y = 0.0
	if model.has_method("set_riding"):
		model.set_riding(true, left_handle, right_handle)


func dismount_scooter(scooter: Node3D) -> void :
	if _scooter != scooter:
		return
	var up: = scooter.global_basis.y.normalized()
	var right: = scooter.global_basis.x.normalized()
	global_position = scooter.global_position + right * 0.85 + up * 0.32
	global_basis = scooter.global_basis
	_scooter = null
	$Collision.set_deferred("disabled", _collision_was_disabled)
	if model.has_method("set_riding"):
		model.set_riding(false)


func _unhandled_input(event: InputEvent) -> void :
	if not input_enabled: return
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	if DisplayServer.is_touchscreen_available() and (event is InputEventMouseButton or event is InputEventMouseMotion):
		return
	if not input_enabled:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion:

		var dragging: bool = event.button_mask != 0
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or dragging:
			_yaw -= event.relative.x * mouse_sensitivity
			_yaw = wrapf(_yaw, - PI, PI)
			cam_yaw.rotation.y = _yaw
			_pitch = clampf(_pitch - event.relative.y * mouse_sensitivity, pitch_min, pitch_max)
			cam_pitch.rotation = Vector3(_pitch, 0.0, 0.0)


func _process(delta: float) -> void:
	if not input_enabled or _mobile_hud == null:
		return
	var look: Vector2 = _mobile_hud.get_mobile_look()
	if look == Vector2.ZERO:
		return
	_yaw = wrapf(_yaw - look.x * 2.5 * delta, -PI, PI)
	cam_yaw.rotation.y = _yaw
	_pitch = clampf(_pitch - look.y * 1.8 * delta, pitch_min, pitch_max)
	cam_pitch.rotation.x = _pitch


func get_mobile_move() -> Vector2:
	return _mobile_hud.get_mobile_move() if _mobile_hud else Vector2.ZERO


func _align() -> void :
	var up: = (global_position - planet_center).normalized()
	var cur: = global_basis.orthonormalized()
	var q: = Quaternion(cur.y.normalized(), up)
	global_basis = Basis(q) * cur
	up_direction = up


func _physics_process(delta: float) -> void :
	if seated:
		velocity = Vector3.ZERO
		return
	if _scooter != null:
		global_transform = _scooter.call("rider_transform")
		up_direction = global_basis.y.normalized()
		velocity = Vector3.ZERO
		if model.has_method("set_move_speed"):
			model.set_move_speed(0.0, true)
		return
	_align()
	var up: = up_direction
	var water_radius: float = _planet.water_level()
	var depth: float = _planet.water_depth_at(global_position)
	var foot_radius: = global_position.distance_to(planet_center)
	_in_water = depth > 0.055 and foot_radius < water_radius + 0.08


	var should_swim: = depth > (1.05 if _swimming else 1.22) and foot_radius < water_radius - (0.48 if _swimming else 1.18)
	if _swimming != should_swim:
		_swimming = should_swim
		_jump_windup_left = 0.0
		if model.has_method("set_swimming"): model.set_swimming(_swimming)
	var vert: = velocity.dot(up)
	var tangent: = velocity - up * vert

	var input: = Vector2.ZERO
	if input_enabled:
		input = (Input.get_vector("move_left", "move_right", "move_forward", "move_back") + get_mobile_move()).limit_length(1.0)
		if Input.is_action_pressed("ui_left") or Input.is_action_pressed("ui_right"):
			pass
	var cb: = cam_yaw.global_basis
	var fwd: = - cb.z
	var right: = cb.x
	var dir: = (right * input.x - fwd * input.y)
	if dir.length() > 1.0:
		dir = dir.normalized()
	var touch_running := input_enabled and get_mobile_move().length() > 0.9
	var speed: = run_speed if (input_enabled and (Input.is_action_pressed("sprint") or touch_running)) else walk_speed


	if _swimming:
		speed = 2.3 if input_enabled and (Input.is_action_pressed("sprint") or touch_running) else 1.7
	elif _in_water:
		speed = run_speed * 0.46
	var accel: = 3.2 if _swimming else 10.0 if is_on_floor() else 3.0
	tangent = tangent.lerp(dir * speed, 1.0 - exp( - accel * delta))

	var starts_running_jump: = false
	if not _swimming and is_on_floor() and input_enabled and Input.is_action_just_pressed("jump") and _jump_windup_left <= 0.0:


		starts_running_jump = dir.length() > 0.1
		if starts_running_jump:


			vert = jump_velocity
			if model.has_method("play_jump_windup"):
				model.play_jump_windup(0.0, true)
		else:
			_jump_windup_left = jump_windup
			if model.has_method("play_jump_windup"):
				model.play_jump_windup(jump_windup, false)

	if _swimming:


		vert += clampf((water_radius - (1.02 if tangent.length() < 0.25 else 0.68) - foot_radius) * 22.0 - vert * 7.5, -14.0, 14.0) * delta
	elif _jump_windup_left > 0.0:


		_jump_windup_left -= delta
		vert = 0.0
		if _jump_windup_left <= 0.0:
			vert = jump_velocity
	elif not starts_running_jump:
		vert -= gravity * delta

	velocity = tangent + up * vert
	move_and_slide()



	_step_left -= delta
	if not _swimming and is_on_floor() and tangent.length() > 0.35 and _step_left <= 0.0:
		var running: = tangent.length() >= run_threshold()
		_step_left = 0.29 if running else 0.47


		_step_side = - _step_side
		stepped.emit(global_position + model.global_basis.x * _step_side * 0.12, up, running)
	elif tangent.length() <= 0.35:
		_step_left = minf(_step_left, 0.08)


	if dir.length() > 0.1:
		var local_dir: = global_basis.orthonormalized().inverse() * dir
		var target: = atan2( - local_dir.x, - local_dir.z)
		model.rotation.y = lerp_angle(model.rotation.y, target, 1.0 - exp(-12.0 * delta))
	if model.has_method("set_move_speed"):
		model.set_move_speed(tangent.length(), is_on_floor())


func run_threshold() -> float:
	return (walk_speed + run_speed) * 0.5
