extends CharacterBody3D
## GTA3-PILOT — Phase 1 foundation: on-foot player movement.
## Original code. No third-party game assets or logic copies.

const WALK_SPEED := 4.5
const SPRINT_SPEED := 7.5
const JUMP_VELOCITY := 4.2
const MOUSE_SENSITIVITY := 0.0025
const FALL_LIMIT := -50.0  # Si el jugador cae por debajo de esta altura, reaparece
const SPAWN_POSITION := Vector3(3, 1.2, 3)  # Street near district origin

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _yaw: float = 0.0
var _pitch: float = 0.0

@onready var camera_pivot: Node3D = $CameraPivot
@onready var camera: Camera3D = $CameraPivot/Camera3D


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	print("[DEBUG] Player _ready at: ", global_position)
	print("[DEBUG] Gravity: ", gravity)
	# Verificar que el jugador esté sobre el terreno
	if global_position.y < FALL_LIMIT:
		global_position = SPAWN_POSITION
		print("[DEBUG] Was below limit, respawned at: ", global_position)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_yaw -= event.relative.x * MOUSE_SENSITIVITY
		_pitch -= event.relative.y * MOUSE_SENSITIVITY
		_pitch = clampf(_pitch, deg_to_rad(-80.0), deg_to_rad(80.0))
		rotation.y = _yaw
		camera_pivot.rotation.x = _pitch

	if event.is_action_pressed("ui_cancel"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


var _debug_timer: float = 0.0


func _physics_process(delta: float) -> void:
	_debug_timer += delta
	if _debug_timer >= 1.0:
		_debug_timer = 0.0
		print("[DEBUG] pos=", global_position, " vel=", velocity, " on_floor=", is_on_floor())

	# Verificar si el jugador cayó al infinito
	if global_position.y < FALL_LIMIT:
		global_position = SPAWN_POSITION
		velocity = Vector3.ZERO
		print("[DEBUG] Fell below limit! Respawning at: ", SPAWN_POSITION)
		return

	if not is_on_floor():
		velocity.y -= gravity * delta

	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = JUMP_VELOCITY

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	var speed := SPRINT_SPEED if Input.is_action_pressed("sprint") else WALK_SPEED

	if direction != Vector3.ZERO:
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, speed)
		velocity.z = move_toward(velocity.z, 0.0, speed)

	move_and_slide()
