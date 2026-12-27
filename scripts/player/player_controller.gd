extends CharacterBody3D
## GTA3-PILOT — Phase 1 foundation: on-foot player movement.
## Original code. No third-party game assets or logic copies.
## Fase 1 (orden de desarrollo): se añade integración de combate e
## inventario SIN eliminar la funcionalidad existente de movimiento,
## cámara, respawn ni depuración.

const WALK_SPEED := 4.5
const SPRINT_SPEED := 7.5
const JUMP_VELOCITY := 4.2
const MOUSE_SENSITIVITY := 0.0025
const FALL_LIMIT := -50.0  # Si el jugador cae por debajo de esta altura, reaparece
const SPAWN_POSITION := Vector3(3, 1.2, 3)  # Street near district origin
const HIP_FOV := 75.0
const ADS_FOV := 50.0
## Radio del detector de interacción (pickup cercano).
const INTERACT_RADIUS := 3.0

signal interaction_hint_changed(text: String)

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _yaw: float = 0.0
var _pitch: float = 0.0

@onready var camera_pivot: Node3D = $CameraPivot
@onready var camera: Camera3D = $CameraPivot/Camera3D
@onready var weapon_manager: WeaponManager = $WeaponManager
@onready var health: HealthComponent = $Health

var _detector: Area3D
var _pickup_target: PickupInteraction = null
var _inv_ui: InventoryUI
var _sfx: AudioStreamPlayer
var _recoil_offset: float = 0.0


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	print("[DEBUG] Player _ready at: ", global_position)
	print("[DEBUG] Gravity: ", gravity)
	# Verificar que el jugador esté sobre el terreno
	if global_position.y < FALL_LIMIT:
		global_position = SPAWN_POSITION
		print("[DEBUG] Was below limit, respawned at: ", global_position)

	# --- Integración Fase 1 (aditiva) ---
	weapon_manager.setup(camera, self, health)
	health.died.connect(_on_death)
	health.damaged.connect(func(_amount: float, _source: Node) -> void: _play_sfx("hurt"))
	_sfx = AudioStreamPlayer.new()
	_sfx.volume_db = -6.0
	add_child(_sfx)
	_build_detector()
	_inv_ui = get_tree().get_first_node_in_group("inventory_ui") as InventoryUI
	if _inv_ui != null:
		_inv_ui.call_deferred("setup", self)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_yaw -= event.relative.x * MOUSE_SENSITIVITY
		_pitch -= event.relative.y * MOUSE_SENSITIVITY
		_pitch = clampf(_pitch, deg_to_rad(-80.0), deg_to_rad(80.0))
		rotation.y = _yaw
		camera_pivot.rotation.x = _pitch

	if event.is_action_pressed("ui_cancel"):
		# Con inventario abierto, Esc lo cierra y conserva el ratón capturado.
		if _inv_ui != null and _inv_ui.is_open():
			_inv_ui.set_open(false)
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return

	# E abre/cierra el inventario (orden de desarrollo, Fase C).
	if event.is_action_pressed("interact"):
		_toggle_inventory()
		return

	# Con el inventario abierto el resto de acciones del mundo no se ejecutan.
	if _inv_ui != null and _inv_ui.is_open():
		return

	if event.is_action_pressed("pickup"):
		if _pickup_target != null and _pickup_target.interact(self):
			_refresh_target()
		return

	if event.is_action_pressed("reload"):
		weapon_manager.request_reload()
		return

	if event.is_action_pressed("weapon_1"):
		weapon_manager.request_switch_slot(1)
		return
	if event.is_action_pressed("weapon_2"):
		weapon_manager.request_switch_slot(2)
		return
	if event.is_action_pressed("weapon_3"):
		weapon_manager.request_switch_slot(3)
		return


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

	# --- Combate Fase D (aditivo, tras el movimiento existente) ---
	_combat_process(delta)


func _combat_process(delta: float) -> void:
	# Apuntar (ADS): acerca el FOV solo con arma equipada.
	var want_fov := ADS_FOV if (Input.is_action_pressed("aim") and not weapon_manager.is_unarmed()) else HIP_FOV
	if absf(camera.fov - want_fov) > 0.1:
		camera.fov = lerpf(camera.fov, want_fov, minf(12.0 * delta, 1.0))

	# Disparo: click único = semiautomático; mantener = automático.
	var inv_open := _inv_ui != null and _inv_ui.is_open()
	if not inv_open:
		if Input.is_action_just_pressed("fire"):
			_try_fire()
		elif Input.is_action_pressed("fire"):
			var wd := weapon_manager.get_current()
			if wd != null and wd.automatic:
				_try_fire()

	# Retroceso: recupera suavemente hacia 0 y se aplica al pivot.
	if absf(_recoil_offset) > 0.0005:
		_recoil_offset = lerpf(_recoil_offset, 0.0, minf(14.0 * delta, 1.0))
	else:
		_recoil_offset = 0.0
	camera_pivot.rotation.x = _pitch + _recoil_offset


func _try_fire() -> void:
	if weapon_manager.is_unarmed():
		return
	var aim_factor := 0.45 if Input.is_action_pressed("aim") else 1.0
	var from := camera.global_position
	var dir := -camera.global_transform.basis.z
	var result := weapon_manager.request_fire(from, dir, aim_factor)
	if bool(result.get("ok", false)):
		var wd := weapon_manager.get_current()
		if wd != null:
			_recoil_offset -= deg_to_rad(wd.recoil_deg)


# ------------------------------------------------- interacción e inventario

func _build_detector() -> void:
	_detector = Area3D.new()
	_detector.name = "InteractionDetector"
	_detector.collision_layer = 0
	_detector.collision_mask = 16  # layer_5 "interactable"
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = INTERACT_RADIUS
	shape.shape = sphere
	_detector.add_child(shape)
	_detector.position = Vector3(0, 0.8, 0)
	add_child(_detector)
	_detector.area_entered.connect(func(_area: Area3D) -> void: _refresh_target())
	_detector.area_exited.connect(func(_area: Area3D) -> void: _refresh_target())


func _refresh_target() -> void:
	var best: PickupInteraction = null
	var best_d := INF
	for area in _detector.get_overlapping_areas():
		if area is PickupInteraction and area.is_available():
			var d: float = (area.global_position - global_position).length_squared()
			if d < best_d:
				best_d = d
				best = area
	_pickup_target = best
	interaction_hint_changed.emit(get_interaction_hint())


## Texto del indicador de interacción para el HUD.
func get_interaction_hint() -> String:
	if _pickup_target == null or not _pickup_target.is_available():
		return ""
	return "[F] Recoger: %s" % _pickup_target.get_display_name()


func get_target_pickup() -> PickupInteraction:
	return _pickup_target


func _toggle_inventory() -> void:
	if _inv_ui == null:
		return
	_inv_ui.toggle()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if _inv_ui.is_open() else Input.MOUSE_MODE_CAPTURED


func _play_sfx(kind: String) -> void:
	_sfx.stream = SfxBank.get_stream(kind)
	_sfx.play()


## Muerte por daño: reaparece en el spawn con la salud restaurada.
## El inventario se conserva (decisión documentada en el informe).
func _on_death(_source: Node = null) -> void:
	global_position = SPAWN_POSITION
	velocity = Vector3.ZERO
	health.reset_to_full()
	print("[DEBUG] Player died -> respawned at ", SPAWN_POSITION)
