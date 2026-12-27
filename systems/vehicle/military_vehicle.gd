class_name MilitaryVehicle
extends RigidBody3D
## Vehiculo militar original tipo utilitario (categoria Humvee inspirada, no copia).
## Conduccion arcade-realista simple. Playable Alpha.
##
## Fisica: RigidBody3D con velocidad horizontal controlada por codigo (acorde a
## los controles) en lugar de fuerzas, para que responda igual con cualquier
## masa/rozamiento. Rotacion bloqueada en X/Z (no vuelca) y material de bajo
## rozamiento para deslizar contra paredes sin quedarse clavado.

const MAX_SPEED := 16.0
const REVERSE_SPEED := 7.0
const ACCEL := 11.0
const BRAKE_DECEL := 16.0
const ROLL_DECEL := 3.0
const TURN_RATE := 1.5
const ENTER_OFFSET := Vector3(2.2, 0.5, 0.0)

var _driver: Node3D = null
var _engine_on: bool = false
var _input_throttle: float = 0.0
var _input_steer: float = 0.0
var _mesh_root: Node3D
var _camera: Camera3D
var _cam_pivot: Node3D


func _ready() -> void:
	mass = 1200.0
	gravity_scale = 1.0
	continuous_cd = true
	axis_lock_angular_x = true
	axis_lock_angular_z = true
	add_to_group("vehicle")
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	var pm := PhysicsMaterial.new()
	pm.friction = 0.05
	pm.bounce = 0.0
	physics_material_override = pm

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.2, 1.2, 4.2)
	col.shape = box
	col.position.y = 0.6
	add_child(col)

	_mesh_root = Node3D.new()
	add_child(_mesh_root)
	_build_mesh()

	_cam_pivot = Node3D.new()
	_cam_pivot.position = Vector3(0, 2.4, 0)
	add_child(_cam_pivot)
	_camera = Camera3D.new()
	_camera.position = Vector3(0, 0.6, 6.5)
	_camera.current = false
	_cam_pivot.add_child(_camera)

	for xz in [Vector3(-0.9, 0.35, 1.4), Vector3(0.9, 0.35, 1.4), Vector3(-0.9, 0.35, -1.4), Vector3(0.9, 0.35, -1.4)]:
		var w := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.38
		cyl.bottom_radius = 0.38
		cyl.height = 0.28
		w.mesh = cyl
		w.rotation_degrees.z = 90
		w.position = xz
		var wm := StandardMaterial3D.new()
		wm.albedo_color = Color(0.12, 0.12, 0.12)
		w.material_override = wm
		_mesh_root.add_child(w)

	freeze = false
	linear_damp = 0.05
	angular_damp = 0.5


func _build_mesh() -> void:
	var body := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(2.0, 0.9, 4.0)
	body.mesh = box
	body.position.y = 0.85
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.28, 0.32, 0.22)
	body.material_override = mat
	_mesh_root.add_child(body)
	var cabin := MeshInstance3D.new()
	var cbox := BoxMesh.new()
	cbox.size = Vector3(1.7, 0.7, 1.6)
	cabin.mesh = cbox
	cabin.position = Vector3(0, 1.5, 0.3)
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.22, 0.26, 0.18)
	cabin.material_override = cmat
	_mesh_root.add_child(cabin)


func _physics_process(delta: float) -> void:
	if _driver == null:
		# Sin conductor: freno de estacionamiento en el plano horizontal.
		var hv := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
		hv = hv.move_toward(Vector3.ZERO, ROLL_DECEL * 1.5 * delta)
		linear_velocity = Vector3(hv.x, linear_velocity.y, hv.z)
		angular_velocity.y = move_toward(angular_velocity.y, 0.0, 2.0 * delta)
		return
	_read_input()
	var forward := -global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var vel := linear_velocity
	var flat := Vector3(vel.x, 0.0, vel.z)
	var forward_speed := flat.dot(forward)
	if absf(_input_throttle) > 0.05:
		var target_speed := MAX_SPEED if _input_throttle > 0.0 else -REVERSE_SPEED
		var desired := forward * target_speed
		var same_way := absf(forward_speed) < 0.3 or signf(forward_speed) == signf(target_speed)
		var rate := ACCEL if same_way else BRAKE_DECEL
		flat = flat.move_toward(desired, rate * delta)
	else:
		flat = flat.move_toward(Vector3.ZERO, ROLL_DECEL * delta)
	var speed := flat.length()
	if absf(_input_steer) > 0.05 and speed > 0.6:
		var dir_sign := 1.0 if forward_speed >= -0.05 else -1.0
		var speed_factor := clampf(speed / MAX_SPEED, 0.0, 1.0)
		var turn_rate := TURN_RATE * _input_steer * dir_sign * lerpf(1.0, 0.6, speed_factor)
		angular_velocity = Vector3(0.0, turn_rate, 0.0)
	else:
		angular_velocity = Vector3(0.0, move_toward(angular_velocity.y, 0.0, 6.0 * delta), 0.0)
	linear_velocity = Vector3(flat.x, vel.y, flat.z)
	if _camera.current:
		var look_at_pos := global_position + Vector3(0, 1.2, 0)
		_cam_pivot.global_position = global_position + Vector3(0, 2.4, 0)
		var back := global_position + transform.basis.z * 6.5 + Vector3(0, 3.0, 0)
		_camera.global_position = _camera.global_position.lerp(back, clampf(4.0 * delta, 0.0, 1.0))
		_camera.look_at(look_at_pos, Vector3.UP)


func _read_input() -> void:
	_input_throttle = 0.0
	if Input.is_action_pressed("move_forward"):
		_input_throttle += 1.0
	if Input.is_action_pressed("move_back"):
		_input_throttle -= 0.6
	_input_steer = 0.0
	if Input.is_action_pressed("move_left"):
		_input_steer += 1.0
	if Input.is_action_pressed("move_right"):
		_input_steer -= 1.0


func get_speed() -> float:
	return Vector2(linear_velocity.x, linear_velocity.z).length()


func is_occupied() -> bool:
	return _driver != null


func enter(driver: Node3D) -> void:
	_driver = driver
	_engine_on = true
	_camera.current = true


func exit() -> Vector3:
	_camera.current = false
	_driver = null
	_engine_on = false
	_input_throttle = 0.0
	_input_steer = 0.0
	return global_position + transform.basis * ENTER_OFFSET + Vector3(0, 0.5, 0)
