class_name NpcController
extends CharacterBody3D
## NPC enemigo - Playable Alpha. Estados: Idle, Patrol, Chase, Attack, Reload, Dead.
## Navegación: grafo de calles del distrito (district_generator.get_street_path).
## No hay navmesh: si el objetivo no tiene línea de movimiento libre, el NPC
## sigue waypoints por las líneas centrales de las calles, que nunca cruzan
## manzanas ni edificios.

enum State { IDLE, PATROL, CHASE, ATTACK, RELOAD, DEAD }

const WALK_SPEED := 2.8
const CHASE_SPEED := 4.6
const SIGHT_RANGE := 28.0
const ATTACK_RANGE := 18.0
const LOSE_RANGE := 40.0
const FIRE_RATE := 1.4
const DAMAGE := 12.0
const RELOAD_TIME := 2.0
const MAG_SIZE := 12
const REPATH_INTERVAL := 0.35
const WAYPOINT_REACHED := 0.8

signal died(npc: Node, killer: Node)
signal killed_player(npc: Node)

@export var team: int = 1
@export var max_health: float = 80.0
## Modelo visual del rig (CharacterRig.Model). El spawner alterna variantes.
@export var rig_model: int = CharacterRig.Model.PEASANT_MALE

var state: State = State.IDLE
var _health: HealthComponent
var _rig: CharacterRig
var _mag: int = MAG_SIZE
var _cooldown: float = 0.0
var _reload_left: float = 0.0
var _patrol_target: Vector3 = Vector3.ZERO
var _patrol_timer: float = 0.0
var _player: Node3D
var _rng := RandomNumberGenerator.new()
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

var _district: Node = null
var _path: Array[Vector3] = []
var _path_i: int = 0
var _path_goal: Vector3 = Vector3.ZERO
var _repath_left: float = 0.0
var _stuck_time: float = 0.0
var _stuck_anchor: Vector3 = Vector3.ZERO
var _force_street_time: float = 0.0

func _ready() -> void:
	_rng.randomize()
	collision_layer = 8
	collision_mask = 1 | 2
	add_to_group("npc")
	add_to_group("damageable")
	_health = HealthComponent.new()
	_health.name = "Health"
	_health.max_health = max_health
	add_child(_health)
	_health.died.connect(_on_died)
	_health.damaged.connect(_on_damaged)
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.6
	col.shape = cap
	col.position.y = 0.8
	add_child(col)
	# Rig 3D articulado (mismo esqueleto y animaciones que el jugador).
	_rig = CharacterRig.new()
	_rig.name = "CharacterRig"
	_rig.model = rig_model
	add_child(_rig)
	_district = _find_district()
	_patrol_timer = _rng.randf_range(1.0, 3.0)
	_pick_patrol()

func setup(player: Node3D) -> void:
	_player = player

func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return
	if _district == null or not is_instance_valid(_district):
		_district = _find_district()
	if not is_on_floor():
		velocity.y -= gravity * delta
	_cooldown = maxf(_cooldown - delta, 0.0)
	_force_street_time = maxf(_force_street_time - delta, 0.0)
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	# Durante la protección no se conserva una orden de persecución/ataque
	# adquirida antes de la muerte. El NPC vuelve a patrullar y no dispara.
	if _player != null and is_instance_valid(_player):
		if _player.has_method("is_spawn_protected") and bool(_player.call("is_spawn_protected")):
			if state == State.CHASE or state == State.ATTACK or state == State.RELOAD:
				state = State.PATROL
				_pick_patrol()
	match state:
		State.IDLE, State.PATROL:
			_tick_patrol(delta)
			if _can_see_player():
				state = State.CHASE
		State.CHASE:
			_tick_chase(delta)
			if _player == null:
				state = State.PATROL
			elif global_position.distance_to(_player.global_position) <= ATTACK_RANGE and _can_see_player():
				state = State.ATTACK
			elif global_position.distance_to(_player.global_position) > LOSE_RANGE:
				state = State.PATROL
		State.ATTACK:
			_tick_attack(delta)
			if _player == null or global_position.distance_to(_player.global_position) > ATTACK_RANGE * 1.3:
				state = State.CHASE
			elif not _can_see_player():
				state = State.CHASE
		State.RELOAD:
			_reload_left -= delta
			velocity.x = 0.0
			velocity.z = 0.0
			if _reload_left <= 0.0:
				_mag = MAG_SIZE
				state = State.ATTACK if _can_see_player() else State.CHASE
	move_and_slide()
	if _rig != null:
		_rig.set_aiming(state == State.ATTACK or state == State.RELOAD)
		_rig.set_locomotion(velocity, state == State.CHASE)
	_track_stuck(delta)

func _tick_patrol(delta: float) -> void:
	_patrol_timer -= delta
	if _patrol_timer <= 0.0 or global_position.distance_to(_patrol_target) < 1.2:
		_pick_patrol()
		_patrol_timer = _rng.randf_range(4.0, 9.0)
	_move_toward(_patrol_target, WALK_SPEED, delta)
	state = State.PATROL

func _tick_chase(delta: float) -> void:
	if _player == null:
		return
	_move_toward(_player.global_position, CHASE_SPEED, delta)

func _tick_attack(delta: float) -> void:
	if _player == null:
		return
	var to := _player.global_position - global_position
	to.y = 0.0
	if to.length_squared() > 0.01:
		var target_yaw := atan2(-to.x, -to.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(8.0 * delta, 0.0, 1.0))
	velocity.x = move_toward(velocity.x, 0.0, 10.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 10.0 * delta)
	if _mag <= 0:
		state = State.RELOAD
		_reload_left = RELOAD_TIME
		if _rig != null:
			_rig.play_reload(RELOAD_TIME)
		return
	if _cooldown > 0.0:
		return
	if not _can_see_player():
		return
	_fire_at_player()

func _fire_at_player() -> void:
	_mag -= 1
	_cooldown = 1.0 / FIRE_RATE
	if _rig != null:
		_rig.play_shoot(0.3, 1.8)
	var origin := global_position + Vector3(0, 1.4, 0)
	var target := _player.global_position + Vector3(0, 1.2, 0)
	var dir := (target - origin).normalized()
	dir = (dir + Vector3(_rng.randf_range(-0.06, 0.06), _rng.randf_range(-0.04, 0.04), _rng.randf_range(-0.06, 0.06))).normalized()
	var to := origin + dir * SIGHT_RANGE
	var q := PhysicsRayQueryParameters3D.create(origin, to, 1 | 2)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var am := _find_am()
	if am:
		am.play_weapon("shot_rifle", origin, -8.0)
	if hit.is_empty():
		return
	var collider: Node = hit.get("collider")
	if collider != null and (collider.is_in_group("player") or collider.get_node_or_null("Health") != null):
		DamageSystem.apply_damage(collider, DAMAGE, self)

## ── Movimiento / navegación ──────────────────────────────────────────────

func _move_toward(target: Vector3, speed: float, delta: float) -> void:
	# _force_street_time: tras quedarse atascado contra un bordillo, ignorar la
	# línea recta unos segundos y volver al grafo de calles para desatascarse.
	if _district != null and _district.has_method("get_street_path") and (_force_street_time > 0.0 or not _has_clear_line(target)):
		_follow_street_path(target, speed, delta)
	else:
		_direct_move(target, speed, delta)

func _follow_street_path(target: Vector3, speed: float, delta: float) -> void:
	_repath_left -= delta
	if _path.is_empty() or _repath_left <= 0.0 or _path_goal.distance_to(target) > 1.5:
		_repath_left = REPATH_INTERVAL
		_path_goal = target
		var raw: Array = _district.get_street_path(global_position, target)
		_path.clear()
		for p in raw:
			_path.append(p as Vector3)
		_path_i = 0
	while _path_i < _path.size() and _flat_distance(_path[_path_i]) < WAYPOINT_REACHED:
		_path_i += 1
	if _path_i >= _path.size():
		_direct_move(target, speed, delta)
		return
	_direct_move(_path[_path_i], speed, delta)

func _direct_move(point: Vector3, speed: float, delta: float) -> void:
	var to := point - global_position
	to.y = 0.0
	if to.length_squared() < 0.01:
		velocity.x = 0.0
		velocity.z = 0.0
		return
	var dir := to.normalized()
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), clampf(6.0 * delta, 0.0, 1.0))

func _flat_distance(point: Vector3) -> float:
	return Vector2(point.x - global_position.x, point.z - global_position.z).length()

## ¿Se puede ir en línea recta sin chocar con un edificio ni con un bordillo?
## Barrido de esfera (r=0,45 m, centro a 0,5 m) entre el NPC y el objetivo,
## solo capa mundo (1):
##  - fachadas: la esfera barre a la altura del torso y las detecta;
##  - aceras elevadas 0,15 m: la esfera baja hasta 0,05 m y las roza (un rayo
##    a 0,9 m pasaba por encima y el NPC se quedaba oscilando contra la
##    esquina de la manzana — visto en sonda headless con 3 NPC en (6.0, 5.7);
##    un rayo bajo a 0,12 m tampoco bastaba: no tiene grosor y rozaba el borde).
## El suelo de la calle está a y=0 y la esfera no lo toca (margen 0,05 m).
func _has_clear_line(target: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var shape := SphereShape3D.new()
	shape.radius = 0.45
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = shape
	params.transform = Transform3D(Basis.IDENTITY, global_position + Vector3(0, 0.5, 0))
	params.motion = Vector3(target.x - global_position.x, 0.0, target.z - global_position.z)
	params.collision_mask = 1
	params.exclude = [get_rid()]
	var res := space.cast_motion(params)
	return res.size() < 2 or res[0] >= 0.999

## Si el NPC queda bloqueado (bordillo, vehículo en la calle...) no se queda
## pegado: vuelve al grafo de calles 3 s y salta de waypoint. Se mide el
## DESPLAZAMIENTO real cada 1 s (no la velocidad instantánea: al empujar un
## escalón la velocidad de deslizamiento oscila y engaña al detector).
func _track_stuck(delta: float) -> void:
	if state != State.PATROL and state != State.CHASE:
		_stuck_time = 0.0
		return
	var wanted := Vector2(velocity.x, velocity.z).length()
	if wanted <= 0.5:
		_stuck_time = 0.0
		return
	if _stuck_time <= 0.0:
		_stuck_anchor = global_position
	_stuck_time += delta
	if _stuck_time >= 1.0:
		var moved := Vector2(global_position.x - _stuck_anchor.x, global_position.z - _stuck_anchor.z).length()
		_stuck_time = 0.0
		if moved < 0.35:
			_force_street_time = 3.0
			_path_i += 1
			_repath_left = 0.0

func _pick_patrol() -> void:
	if _district != null and _district.has_method("random_street_point"):
		var p: Vector3 = _district.random_street_point(_rng, global_position, 4.0, 14.0)
		_patrol_target = Vector3(p.x, global_position.y, p.z)
		return
	_patrol_target = global_position + Vector3(_rng.randf_range(-12, 12), 0, _rng.randf_range(-12, 12))
	_patrol_target.y = global_position.y

func _find_district() -> Node:
	var tree := get_tree()
	if tree == null:
		return null
	var scene := tree.current_scene
	if scene != null:
		var d := scene.get_node_or_null("District")
		if d != null:
			return d
	# En tests la escena se añade a root sin current_scene: subir por los padres.
	var node := get_parent()
	while node != null:
		var d2 := node.get_node_or_null("District")
		if d2 != null:
			return d2
		node = node.get_parent()
	return null

func _can_see_player() -> bool:
	if _player == null or not is_instance_valid(_player):
		return false
	if _player.has_method("is_spawn_protected"):
		if bool(_player.call("is_spawn_protected")):
			return false
	var dist := global_position.distance_to(_player.global_position)
	if dist > SIGHT_RANGE:
		return false
	var origin := global_position + Vector3(0, 1.4, 0)
	var target := _player.global_position + Vector3(0, 1.2, 0)
	var q := PhysicsRayQueryParameters3D.create(origin, target, 1)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty()

func _on_damaged(_amount: float, source: Node) -> void:
	if state == State.DEAD:
		return
	if _rig != null:
		_rig.play_hit()
	if source != null:
		var p := get_tree().get_first_node_in_group("player")
		if p:
			_player = p
		state = State.CHASE

func _on_died(source: Node) -> void:
	state = State.DEAD
	velocity = Vector3.ZERO
	if _rig != null:
		_rig.play_death()
	died.emit(self, source)
	var t := get_tree().create_timer(4.0)
	t.timeout.connect(func() -> void:
		if is_instance_valid(self):
			queue_free())

func _find_am() -> Node:
	var tree := get_tree()
	if tree == null:
		return null
	var am = tree.root.get_node_or_null("Main/AudioManager")
	if am:
		return am
	if tree.current_scene:
		return tree.current_scene.get_node_or_null("AudioManager")
	return null
