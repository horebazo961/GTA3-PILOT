extends CharacterBody3D
## Playable Alpha player: inertia, FPS/TPS, vehicle, combat.

const WALK_SPEED := 4.8
const SPRINT_SPEED := 8.0
const ACCEL := 14.0
const DECEL := 18.0
const JUMP_VELOCITY := 4.4
const MOUSE_SENSITIVITY := 0.0024
const FALL_LIMIT := -50.0
const SPAWN_POSITION := Vector3(3, 1.2, 3)
const HIP_FOV := 75.0
const ADS_FOV := 52.0
const INTERACT_RADIUS := 3.0
const TPS_DISTANCE := 3.2
const TPS_HEIGHT := 1.35
const TPS_SHOULDER := 0.55
const SPAWN_PROTECTION_SECONDS := 7.0

signal interaction_hint_changed(text: String)
signal perspective_changed(is_fps: bool)
signal died_for_match(source: Node)
signal spawn_protection_changed(remaining: float)

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
## El jugador aparece mirando hacia el interior del distrito (esquina de la
## manzana 0,0) en lugar de hacia el horizonte vacio.
var _yaw: float = -2.35
var _pitch: float = 0.0
var _is_fps: bool = true
var _recoil_offset: float = 0.0
var _ads: bool = false
var _in_vehicle: bool = false
var _vehicle: Node = null
var _spawn_protection_left: float = SPAWN_PROTECTION_SECONDS
var _rig: CharacterRig = null
var _jumping: bool = false

@onready var camera_pivot: Node3D = $CameraPivot
@onready var camera: Camera3D = $CameraPivot/Camera3D
@onready var weapon_manager: WeaponManager = $WeaponManager
@onready var health: HealthComponent = $Health
@onready var mesh: Node3D = $Mesh

var _detector: Area3D
var _pickup_target: PickupInteraction = null
var _inv_ui: InventoryUI
var _sfx: AudioStreamPlayer

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	# Colisiones sólidas del jugador: mundo (1), vehículos (4) y NPC (8).
	collision_mask = 1 | 4 | 8
	rotation.y = _yaw
	if global_position.y < FALL_LIMIT:
		global_position = SPAWN_POSITION
	# Rig 3D del jugador (visible en tercera persona, oculto en primera).
	_rig = CharacterRig.new()
	_rig.name = "CharacterRig"
	_rig.model = CharacterRig.Model.RANGER_MALE
	mesh.add_child(_rig)
	weapon_manager.setup(camera, self, health)
	health.died.connect(_on_death)
	health.damaged.connect(func(_a: float, _s: Node) -> void:
		_play_sfx("hurt")
		if _rig != null:
			_rig.play_hit())
	_sfx = AudioStreamPlayer.new()
	_sfx.volume_db = -6.0
	add_child(_sfx)
	_build_detector()
	_inv_ui = get_tree().get_first_node_in_group("inventory_ui") as InventoryUI
	if _inv_ui != null:
		_inv_ui.call_deferred("setup", self)
	_apply_perspective()
	add_to_group("player")

func _unhandled_input(event: InputEvent) -> void:
	if _in_vehicle:
		if event.is_action_pressed("interact"):
			_exit_vehicle()
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_yaw -= event.relative.x * MOUSE_SENSITIVITY
		_pitch -= event.relative.y * MOUSE_SENSITIVITY
		_pitch = clampf(_pitch, deg_to_rad(-80.0), deg_to_rad(80.0))
		rotation.y = _yaw
		camera_pivot.rotation.x = _pitch + _recoil_offset
	if event.is_action_pressed("ui_cancel"):
		if _inv_ui != null and _inv_ui.is_open():
			_inv_ui.set_open(false)
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
		return
	if event.is_action_pressed("interact"):
		if _try_enter_vehicle():
			return
		_toggle_inventory()
		return
	if _inv_ui != null and _inv_ui.is_open():
		return
	if event.is_action_pressed("pickup"):
		if _pickup_target != null and _pickup_target.interact(self):
			_refresh_target()
		return
	if event.is_action_pressed("reload"):
		if weapon_manager.request_reload() and _rig != null:
			var wd := weapon_manager.get_current()
			_rig.play_reload(wd.reload_time if wd != null else 1.4)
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
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_V:
		_is_fps = not _is_fps
		_apply_perspective()
		perspective_changed.emit(_is_fps)

func _physics_process(delta: float) -> void:
	# La protección de aparición es temporal y corre siempre, también dentro
	# del vehículo (el parche P0 la colocaba tras el return de _in_vehicle y
	# el contador se congelaba al conducir).
	if _spawn_protection_left > 0.0:
		_spawn_protection_left = maxf(_spawn_protection_left - delta, 0.0)
		spawn_protection_changed.emit(_spawn_protection_left)
	if _in_vehicle:
		return
	if global_position.y < FALL_LIMIT:
		_respawn(null)
		return
	if not is_on_floor():
		velocity.y -= gravity * delta
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = JUMP_VELOCITY
		_jumping = true
		if _rig != null:
			_rig.play_jump()
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	var target_speed := SPRINT_SPEED if Input.is_action_pressed("sprint") else WALK_SPEED
	if _ads:
		target_speed *= 0.55
	if direction != Vector3.ZERO:
		velocity.x = lerpf(velocity.x, direction.x * target_speed, clampf(ACCEL * delta / maxf(target_speed, 0.1), 0.0, 1.0))
		velocity.z = lerpf(velocity.z, direction.z * target_speed, clampf(ACCEL * delta / maxf(target_speed, 0.1), 0.0, 1.0))
	else:
		velocity.x = move_toward(velocity.x, 0.0, DECEL * delta)
		velocity.z = move_toward(velocity.z, 0.0, DECEL * delta)
	move_and_slide()
	if _jumping and is_on_floor() and velocity.y <= 0.0:
		_jumping = false
		if _rig != null:
			_rig.play_land()
	_ads = Input.is_action_pressed("aim") and not weapon_manager.is_unarmed()
	camera.fov = lerpf(camera.fov, ADS_FOV if _ads else HIP_FOV, clampf(10.0 * delta, 0.0, 1.0))
	if Input.is_action_pressed("fire") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_handle_shoot()
	_recoil_offset = move_toward(_recoil_offset, 0.0, delta * 6.0)
	camera_pivot.rotation.x = _pitch + _recoil_offset
	if _rig != null:
		_rig.set_aiming(_ads and not weapon_manager.is_unarmed())
		_rig.set_locomotion(velocity, Input.is_action_pressed("sprint"))
	_refresh_target()
	_update_tps_camera(delta)

func _apply_perspective() -> void:
	if mesh:
		mesh.visible = not _is_fps
	if weapon_manager != null:
		weapon_manager.set_viewmodel_visible(_is_fps)
	if _is_fps:
		camera_pivot.position = Vector3(0, 1.5, 0)
		camera.position = Vector3.ZERO
	else:
		camera_pivot.position = Vector3(0, TPS_HEIGHT, 0)
		camera.position = Vector3(TPS_SHOULDER, 0.15, TPS_DISTANCE)
	camera.fov = HIP_FOV

func _update_tps_camera(delta: float) -> void:
	if _is_fps:
		return
	var origin := camera_pivot.global_position
	var desired := camera_pivot.to_global(Vector3(TPS_SHOULDER, 0.15, TPS_DISTANCE))
	var q := PhysicsRayQueryParameters3D.create(origin, desired)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var dist := TPS_DISTANCE
	if not hit.is_empty():
		dist = maxf(origin.distance_to(hit.position) - 0.25, 0.6)
	camera.position = camera.position.lerp(Vector3(TPS_SHOULDER, 0.15, dist), clampf(12.0 * delta, 0.0, 1.0))

func _build_detector() -> void:
	_detector = Area3D.new()
	_detector.collision_layer = 0
	_detector.collision_mask = 16
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = INTERACT_RADIUS
	shape.shape = sphere
	_detector.add_child(shape)
	add_child(_detector)
	_detector.area_entered.connect(func(_a: Area3D) -> void: _refresh_target())
	_detector.area_exited.connect(func(_a: Area3D) -> void: _refresh_target())

func _handle_shoot() -> void:
	if weapon_manager.is_unarmed():
		return
	var from := camera.global_position
	var dir := -camera.global_transform.basis.z
	var result: Dictionary = weapon_manager.request_fire(from, dir, 0.55 if _ads else 1.0)
	if result.get("ok", false) and weapon_manager.get_current() != null:
		# Retroceso hacia ARRIBA (positivo en rotation.x = mirar arriba).
		_recoil_offset += deg_to_rad(weapon_manager.get_current().recoil_deg) * (0.55 if _ads else 1.0)
		if _rig != null:
			_rig.play_shoot()


func _refresh_target() -> void:
	_pickup_target = null
	var best_d := INTERACT_RADIUS + 1.0
	for a in _detector.get_overlapping_areas():
		# PickupInteraction ES una Area3D (no un hijo): el solape es el propio
		# pickup. Antes se miraba a.get_parent() y _pickup_target quedaba
		# siempre null, así que la tecla F no recogía nada en juego real.
		var p: PickupInteraction = a as PickupInteraction
		if p == null:
			var parent := a.get_parent()
			if parent is PickupInteraction:
				p = parent
		if p != null and p.has_method("get_display_name") and p.is_available():
			var d := global_position.distance_to(p.global_position)
			if d < best_d:
				best_d = d
				_pickup_target = p
	interaction_hint_changed.emit(get_interaction_hint())

func get_interaction_hint() -> String:
	if _in_vehicle:
		return "[E] Salir del vehiculo"
	if _pickup_target != null:
		return "[F] Recoger: %s" % _pickup_target.get_display_name()
	if _nearest_vehicle(3.5) != null:
		return "[E] Entrar al vehiculo"
	return ""

func _toggle_inventory() -> void:
	if _inv_ui == null:
		return
	_inv_ui.toggle()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if _inv_ui.is_open() else Input.MOUSE_MODE_CAPTURED

func _play_sfx(kind: String) -> void:
	var tree := get_tree()
	if tree != null:
		var am = tree.root.get_node_or_null("AudioManager")
		if am == null:
			am = tree.root.get_node_or_null("Main/AudioManager")
		if am == null and tree.current_scene != null:
			am = tree.current_scene.get_node_or_null("AudioManager")
		if am != null:
			am.play_ui(kind)
			return
	_sfx.stream = SfxBank.get_stream_variant(kind)
	_sfx.pitch_scale = randf_range(0.97, 1.03)
	_sfx.play()

func _on_death(source: Node = null) -> void:
	died_for_match.emit(source)
	_respawn(source)

func is_spawn_protected() -> bool:
	return _spawn_protection_left > 0.0

func get_spawn_protection_remaining() -> float:
	return _spawn_protection_left

func grant_spawn_protection(seconds: float = SPAWN_PROTECTION_SECONDS) -> void:
	_spawn_protection_left = maxf(seconds, 0.0)
	spawn_protection_changed.emit(_spawn_protection_left)

func _respawn(_source: Node) -> void:
	var mm := get_tree().get_first_node_in_group("match_manager")
	var pos := SPAWN_POSITION
	if mm != null and mm.has_method("get_player_spawn"):
		pos = mm.get_player_spawn()
	global_position = pos
	velocity = Vector3.ZERO
	_jumping = false
	health.reset_to_full()
	if _rig != null:
		_rig.reset_state()
	grant_spawn_protection()
	if _in_vehicle:
		_exit_vehicle()

func _nearest_vehicle(radius: float) -> Node:
	var best: Node = null
	var best_d := radius
	for n in get_tree().get_nodes_in_group("vehicle"):
		if n.has_method("is_occupied") and n.is_occupied():
			continue
		var d: float = global_position.distance_to(n.global_position)
		if d < best_d:
			best_d = d
			best = n
	return best

func _try_enter_vehicle() -> bool:
	var v := _nearest_vehicle(3.5)
	if v == null:
		return false
	if v.has_method("enter"):
		v.enter(self)
		_in_vehicle = true
		_vehicle = v
		visible = false
		$Collision.disabled = true
		return true
	return false

func _exit_vehicle() -> void:
	if _vehicle != null and _vehicle.has_method("exit"):
		global_position = _vehicle.exit()
	_in_vehicle = false
	_vehicle = null
	visible = true
	$Collision.disabled = false
	# Recuperar la cámara del jugador (la del vehículo dejó de ser current).
	camera.current = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func is_in_vehicle() -> bool:
	return _in_vehicle
