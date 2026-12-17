extends Node3D



const DECK_COLOR: = Color("253245")
const ACCENT_COLOR: = Color("ff6b37")
const RUBBER: = Color("10151d")
signal water_trail(world_pos: Vector3, forward: Vector3, speed: float)

@export var max_speed: = 8.0
@export var reverse_speed: = 2.0
@export var acceleration: = 7.8
@export var brake_force: = 12.0
@export var coast_drag: = 1.25
@export var turn_rate: = 3.2

var planet: StaticBody3D
var rider: CharacterBody3D
var active: = false
var speed: = 0.0
var _steer: = 0.0
var _front_fork: Node3D
var _front_wheel: Node3D
var _back_wheel: Node3D
var _left_handle: Node3D
var _right_handle: Node3D
var _water_audio: AudioStreamPlayer
var _motor: AudioStreamPlayer
var _motor_playback: AudioStreamGeneratorPlayback
var _phase: = 0.0
var _collision_probe: = SphereShape3D.new()
var _water_trail_left: = 0.0
var _parked_body: StaticBody3D


func setup(planet_ref: StaticBody3D, rider_ref: CharacterBody3D) -> void :
	planet = planet_ref
	rider = rider_ref
	_build_model()
	_setup_motor()


func place_on_planet(dir: Vector3, yaw: = 0.0) -> void :
	if planet == null:
		return
	var up: = dir.normalized()
	var reference: = Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var forward: = (reference - up * reference.dot(up)).normalized().rotated(up, yaw)
	_set_surface_transform(up, forward)


func mount() -> void :
	if active or rider == null:
		return
	active = true
	_parked_body.collision_layer = 0


	rider.global_transform = rider_transform()
	rider.call("mount_scooter", self, _left_handle, _right_handle)
	if _motor and not _motor.playing:
		_motor.play()


func dismount() -> void :
	if not active:
		return
	active = false
	_parked_body.collision_layer = 1
	speed *= 0.45
	if rider:
		rider.call("dismount_scooter", self)


func rider_transform() -> Transform3D:
	var up: = (global_position - planet.global_position).normalized()



	return Transform3D(global_basis, global_position + up * 0.25 - global_basis.z * 0.06)


func _physics_process(delta: float) -> void :
	if not active or planet == null:
		return


	var throttle: = Input.get_axis("move_back", "move_forward")
	var steering: = Input.get_axis("move_left", "move_right")
	if rider.has_method("get_mobile_move"):
		var touch_move: Vector2 = rider.get_mobile_move()
		throttle = clampf(throttle - touch_move.y, -1.0, 1.0)
		steering = clampf(steering + touch_move.x, -1.0, 1.0)
	if throttle > 0.0:
		speed = move_toward(speed, max_speed * throttle, acceleration * delta)
	elif throttle < 0.0:

		var target: = - reverse_speed * - throttle
		speed = move_toward(speed, target, brake_force * delta)
	else:
		speed = move_toward(speed, 0.0, coast_drag * delta)

	var up: = (global_position - planet.global_position).normalized()
	var forward: = - global_basis.z
	forward = (forward - up * forward.dot(up)).normalized()
	var speed_ratio: = clampf(absf(speed) / max_speed, 0.0, 1.0)
	_steer = move_toward(_steer, steering * 0.48, delta * 6.0)
	if absf(speed) > 0.03:


		var yaw: = - _steer * turn_rate * (0.65 + speed_ratio * 0.35) * signf(speed) * delta
		forward = forward.rotated(up, yaw).normalized()
	var next_pos: = global_position + forward * speed * delta
	var next_dir: = (next_pos - planet.global_position).normalized()


	if _is_blocked(next_pos, next_dir):
		speed = move_toward(speed, 0.0, brake_force * delta)
		_update_visuals(delta)
		return
	_set_surface_transform(next_dir, forward)
	_update_visuals(delta)
	_water_trail_left -= delta
	if _water_trail_left <= 0.0 and absf(speed) > 0.2 and planet.call("is_water_at", global_position):
		_water_trail_left = 0.12
		water_trail.emit(global_position, forward, absf(speed))


var _water_kit: Node3D
var _propeller: Node3D
var _water_mode: = false
func _set_water_mode(enabled: bool) -> void :
	if _water_kit == null:
		_water_kit = Node3D.new();add_child(_water_kit)
		var frame: = _material(Color(DECK_COLOR), 0.55)
		var metal: = _material(Color("596675"), 0.5)

		var surface: = SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var profile: Array[Vector2] = [Vector2( - 0.37, 0.22), Vector2( - 0.48, 0.23), Vector2( - 0.6, 0.27), Vector2( - 0.71, 0.34), Vector2( - 0.79, 0.43)]
		for i in profile.size() - 1:
			var points: Array[Vector3] = []
			for j in [i, i + 1]:
				points.append(Vector3( - 0.125, profile[j].y, profile[j].x))
				points.append(Vector3(0.125, profile[j].y, profile[j].x))
			for index in [0, 2, 1, 1, 2, 3]: surface.add_vertex(points[index])
		surface.generate_normals()
		var nose: = MeshInstance3D.new();nose.name = "CurvedDeckNose";nose.mesh = surface.commit()
		frame.cull_mode = BaseMaterial3D.CULL_DISABLED
		nose.material_override = frame;_water_kit.add_child(nose)
		_box("PropellerMount", Vector3(0.07, 0.16, 0.08), Vector3(0, 0.15, 0.55), metal, _water_kit)
		_propeller = Node3D.new();_propeller.position = Vector3(0, 0.1, 0.61);_water_kit.add_child(_propeller)
		_box("PropellerBlade", Vector3(0.24, 0.035, 0.035), Vector3.ZERO, metal, _propeller)
		_box("PropellerBlade2", Vector3(0.035, 0.24, 0.035), Vector3.ZERO, metal, _propeller)
		_water_kit.scale = Vector3.ONE * 0.001
	if _water_mode == enabled: return
	_water_mode = enabled
	if _water_audio:
		if enabled and not _water_audio.playing: _water_audio.play()
		_water_audio.volume_db = -23.0 if enabled and active else -70.0
	if _motor: _motor.volume_db = -65.0 if enabled else -20.0
	var morph: = create_tween()
	morph.tween_property(_water_kit, "scale", Vector3.ONE if enabled else Vector3.ONE * 0.001, 0.12)
	if _front_wheel: _front_wheel.visible = not enabled
	if _back_wheel: _back_wheel.visible = not enabled

var _spray_clock: = 0.0
func _process(_delta: float) -> void :
	_feed_motor()
	_spray_clock -= _delta
	if _water_mode and active and absf(speed) > 1.0 and _spray_clock <= 0:
		_spray_clock = 0.08
		for side in [-1.0, 1.0]:
			var drop: = MeshInstance3D.new()
			var mesh: = SphereMesh.new();mesh.radius = 0.035;mesh.height = 0.07;mesh.radial_segments = 5;mesh.rings = 2
			drop.mesh = mesh
			var material: = _material(Color("d4edf2"), 0.8)
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			drop.material_override = material
			get_parent().add_child(drop)
			drop.global_position = global_position + global_basis.x * side * 0.17 - global_basis.z * 0.38
			var end: Vector3 = drop.global_position + global_basis.x * side * 0.55 + global_basis.z * 0.7 + global_basis.y * 0.16
			var tween: = create_tween()
			tween.tween_property(drop, "global_position", end, 0.32)
			tween.parallel().tween_property(drop, "scale", Vector3.ONE * 0.05, 0.32)
			tween.tween_callback(drop.queue_free)
	if _water_mode and _propeller: _propeller.rotate_z((80.0 + absf(speed) * 45.0) * _delta)


func _set_surface_transform(up: Vector3, desired_forward: Vector3) -> void :
	var forward: = (desired_forward - up * desired_forward.dot(up)).normalized()
	var backward: = - forward
	var right: = up.cross(backward).normalized()
	global_basis = Basis(right, up, backward).orthonormalized()
	var ground: Vector3 = planet.surface_point(up)
	var afloat: bool = planet.water_depth_at(ground) > 0.12
	global_position = planet.global_position + up * (maxf(ground.distance_to(planet.global_position), planet.water_level() if afloat else 0.0) + 0.04)
	_set_water_mode(afloat)





func _is_blocked(next_pos: Vector3, up: Vector3) -> bool:
	if not is_inside_tree():
		return false
	_collision_probe.radius = 0.42
	var query: = PhysicsShapeQueryParameters3D.new()
	query.shape = _collision_probe
	query.transform = Transform3D(Basis.IDENTITY, next_pos + up * 0.48)
	query.collision_mask = 1
	query.exclude = [planet.get_rid()]
	if rider:
		query.exclude.append(rider.get_rid())
	return not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _update_visuals(delta: float) -> void :
	if _front_fork:
		_front_fork.rotation.y = - _steer
	var wheel_turn: = speed * delta / 0.18
	if _front_wheel:
		_front_wheel.rotate_x(wheel_turn)
	if _back_wheel:
		_back_wheel.rotate_x(wheel_turn)


func _setup_motor() -> void :
	_motor = AudioStreamPlayer.new()
	_motor.name = "ScooterRidingSound"
	var stream: = preload("res://assets/audio/scooter-motor-loop.wav").duplicate() as AudioStreamWAV
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD;stream.loop_begin = 0;stream.loop_end = 44100
	_motor.stream = stream;_motor.volume_db = -60;add_child(_motor)
	_water_audio = AudioStreamPlayer.new()
	var water: = preload("res://assets/audio/scooter-water-loop.wav").duplicate() as AudioStreamWAV
	water.loop_mode = AudioStreamWAV.LOOP_FORWARD;water.loop_begin = 0;water.loop_end = 66150
	_water_audio.stream = water;_water_audio.volume_db = -70;add_child(_water_audio)

var _sound_intensity: = 0.0
func _feed_motor() -> void :
	var target: = clampf(absf(speed) / max_speed, 0, 1) if active else 0.0
	_sound_intensity = lerpf(_sound_intensity, target, 1.0 - exp(-4.0 * get_process_delta_time()))
	_motor.volume_db = -65.0 if _water_mode else lerpf(-60, -20, _sound_intensity)
	if _water_audio: _water_audio.volume_db = lerpf(-60, -23, _sound_intensity) if _water_mode and active else -70.0
	_motor.pitch_scale = lerpf(0.75, 1.65, _sound_intensity)


func _build_model() -> void :
	var frame: = _material(Color(DECK_COLOR), 0.6)
	var rubber: = _material(Color(RUBBER), 0.95)
	var orange: = _material(Color(ACCENT_COLOR), 0.55)
	var alloy: = _material(Color("8b97a1"), 0.35)
	_box("Deck", Vector3(0.25, 0.08, 0.91), Vector3(0, 0.22, 0.07), frame)
	_box("GripDeck", Vector3(0.22, 0.018, 0.72), Vector3(0, 0.27, 0.12), rubber)
	_box("DeckStripe", Vector3(0.26, 0.025, 0.07), Vector3(0, 0.23, 0.48), orange)
	_back_wheel = _wheel("RearWheel", Vector3(0, 0.17, 0.5), rubber)
	_box("RearReflector", Vector3(0.11, 0.065, 0.035), Vector3(0, 0.24, 0.535), orange)
	_front_fork = Node3D.new()
	_front_fork.name = "FrontFork"
	_front_fork.position = Vector3(0.0, 0.0, -0.46)
	add_child(_front_fork)
	_front_wheel = _wheel("FrontWheel", Vector3(0, 0.17, 0), rubber, _front_fork)
	_cylinder("Stem", 0.027, 0.035, 1.09, Vector3(0, 0.81, 0.07), frame, _front_fork, Vector3(0.12, 0, 0))
	_cylinder("Fork", 0.023, 0.03, 0.26, Vector3(0, 0.28, 0), alloy, _front_fork)
	_cylinder("Handlebar", 0.024, 0.024, 0.68, Vector3(0, 1.38, 0.12), alloy, _front_fork, Vector3(0, 0, PI / 2))
	for side in [-1.0, 1.0]:
		_cylinder("RubberGrip", 0.035, 0.035, 0.145, Vector3(side * 0.28, 1.38, 0.12), rubber, _front_fork, Vector3(0, 0, PI / 2))
		_box("BrakeLever", Vector3(0.12, 0.016, 0.06), Vector3(side * 0.25, 1.36, 0.075), frame, _front_fork)
	_box("Display", Vector3(0.1, 0.028, 0.07), Vector3(0, 1.405, 0.12), rubber, _front_fork)
	_left_handle = Node3D.new()
	_left_handle.name = "LeftHandTarget"
	_left_handle.position = Vector3( - 0.28, 1.405, 0.175)


	_left_handle.basis = Basis(Vector3.LEFT, Vector3(0, - 0.12, - 0.9928), Vector3(0, - 0.9928, 0.12)).orthonormalized()
	_front_fork.add_child(_left_handle)
	_right_handle = Node3D.new()
	_right_handle.name = "RightHandTarget"
	_right_handle.position = Vector3(0.28, 1.405, 0.175)
	_right_handle.basis = _left_handle.basis
	_front_fork.add_child(_right_handle)
	_parked_body = StaticBody3D.new()
	_parked_body.name = "ParkedScooterCollider"
	_parked_body.collision_mask = 0
	add_child(_parked_body)
	var shape: = CollisionShape3D.new()
	var box: = BoxShape3D.new()
	box.size = Vector3(0.28, 0.38, 1.2)
	shape.shape = box
	shape.position = Vector3(0, 0.25, 0.02)
	_parked_body.add_child(shape)


func _wheel(name_: String, pos: Vector3, material: Material, parent: Node3D = null) -> Node3D:
	var pivot: = Node3D.new()
	pivot.name = name_
	pivot.position = pos
	(parent if parent else self).add_child(pivot)
	var mesh: = CylinderMesh.new()
	mesh.top_radius = 0.17
	mesh.bottom_radius = 0.17
	mesh.height = 0.075
	mesh.radial_segments = 14
	mesh.material = material
	var node: = MeshInstance3D.new()
	node.mesh = mesh
	node.rotation.z = PI * 0.5
	pivot.add_child(node)
	return pivot


func _box(name_: String, size: Vector3, pos: Vector3, material: Material, parent: Node3D = null) -> void :
	var mesh: = BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var node: = MeshInstance3D.new()
	node.name = name_
	node.mesh = mesh
	node.position = pos
	(parent if parent else self).add_child(node)


func _cylinder(name_: String, top: float, bottom: float, height: float, pos: Vector3, material: Material, parent: Node3D = null, rot: = Vector3.ZERO) -> void :
	var mesh: = CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 12
	mesh.material = material
	var node: = MeshInstance3D.new()
	node.name = name_
	node.mesh = mesh
	node.position = pos
	node.rotation = rot
	(parent if parent else self).add_child(node)


func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var material: = StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = 0.24 if roughness < 0.5 else 0.0
	material.roughness = roughness
	return material
