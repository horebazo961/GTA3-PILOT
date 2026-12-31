class_name NpcController
extends CharacterBody3D
## NPC enemigo - Playable Alpha. Estados: Idle, Patrol, Chase, Attack, Reload, Dead.
## Navegación: grafo de calles del distrito (district_generator.get_street_path).
## No hay navmesh: si el objetivo no tiene línea de movimiento libre, el NPC
## sigue waypoints por las líneas centrales de las calles, que nunca cruzan
## manzanas ni edificios.
##
## IA mejorada: cono de visión + conciencia cercana, memoria del último punto
## visto, audición de disparos, alerta a aliados cercanos, reacción antes del
## primer disparo, strafe en combate, precisión dependiente de la distancia y
## repliegue mientras recarga.

enum State { IDLE, PATROL, CHASE, ATTACK, RELOAD, DEAD }

const WALK_SPEED := 2.8
const CHASE_SPEED := 4.6
const STRAFE_SPEED := 2.0
const SIGHT_RANGE := 28.0
const ATTACK_RANGE := 18.0
const LOSE_RANGE := 40.0
const FIRE_RATE := 1.4
const DAMAGE := 12.0
const RELOAD_TIME := 2.0
const MAG_SIZE := 12
const REPATH_INTERVAL := 0.35
const WAYPOINT_REACHED := 0.8
## cos(70°): campo visual de 140° hacia delante.
const VISION_HALF_ANGLE_COS := 0.342
const CLOSE_AWARENESS_RANGE := 5.0
const REACTION_TIME := 0.32
const SEARCH_TIME := 7.0
const ALLY_ALERT_RADIUS := 14.0
const STRAFE_CHANGE_MIN := 1.2
const STRAFE_CHANGE_MAX := 2.6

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

var _reaction_left: float = 0.0
var _search_left: float = 0.0
var _last_known_player_pos: Vector3 = Vector3.ZERO
var _has_known_player: bool = false
var _saw_player_this_chase: bool = false
var _strafe_dir: int = 1
var _strafe_timer: float = 1.5
var _preferred_range: float = 10.0
var _alert_cooldown: float = 0.0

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
	_strafe_dir = 1 if _rng.randf() < 0.5 else -1
	_strafe_timer = _rng.randf_range(STRAFE_CHANGE_MIN, STRAFE_CHANGE_MAX)
	_preferred_range = _rng.randf_range(7.0, 13.0)
	_pick_patrol()

func setup(player: Node3D) -> void:
	_player = player
	_has_known_player = false
	_saw_player_this_chase = false
	_search_left = 0.0
	_reaction_left = 0.0

func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return
	if _district == null or not is_instance_valid(_district):
		_district = _find_district()
	if not is_on_floor():
		velocity.y -= gravity * delta
	_cooldown = maxf(_cooldown - delta, 0.0)
	_force_street_time = maxf(_force_street_time - delta, 0.0)
	_reaction_left = maxf(_reaction_left - delta, 0.0)
	_alert_cooldown = maxf(_alert_cooldown - delta, 0.0)
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	# Durante la protección no se conserva una orden de persecución/ataque
	# adquirida antes de la muerte. El NPC vuelve a patrullar y no dispara.
	if _player != null and is_instance_valid(_player):
		if _player.has_method("is_spawn_protected") and bool(_player.call("is_spawn_protected")):
			if state == State.CHASE or state == State.ATTACK or state == State.RELOAD:
				state = State.PATROL
				_clear_known_player()
				_pick_patrol()
	match state:
		State.IDLE, State.PATROL:
			_tick_patrol(delta)
			if _can_see_player():
				var seen: Vector3 = _player.global_position
				_enter_chase(seen, true)
		State.CHASE:
			_tick_chase(delta)
		State.ATTACK:
			_tick_attack(delta)
		State.RELOAD:
			_tick_reload(delta)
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

func _enter_chase(pos: Vector3, from_sight: bool) -> void:
	_last_known_player_pos = pos
	_has_known_player = true
	_saw_player_this_chase = from_sight
	_search_left = SEARCH_TIME
	if from_sight:
		_reaction_left = maxf(_reaction_left, REACTION_TIME)
		_alert_allies(pos)
	state = State.CHASE

func _clear_known_player() -> void:
	_has_known_player = false
	_saw_player_this_chase = false
	_search_left = 0.0
	_last_known_player_pos = Vector3.ZERO

func _remember_player() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	_last_known_player_pos = _player.global_position
	_has_known_player = true
	_saw_player_this_chase = true
	_search_left = SEARCH_TIME

func _tick_chase(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		state = State.PATROL
		return
	var sees := _can_see_player()
	if sees:
		_remember_player()
		var dist := global_position.distance_to(_player.global_position)
		if dist <= ATTACK_RANGE and _reaction_left <= 0.0:
			state = State.ATTACK
			_strafe_timer = minf(_strafe_timer, 0.4)
			return
		_move_toward(_player.global_position, CHASE_SPEED, delta)
		return
	# Sin línea de visión: perseguir el último punto conocido, no la posición
	# viva del jugador a través de paredes.
	if _saw_player_this_chase and _has_known_player and _search_left > 0.0:
		_search_left -= delta
		var live_dist := global_position.distance_to(_player.global_position)
		if global_position.distance_to(_last_known_player_pos) <= WAYPOINT_REACHED:
			# Llegó al último punto visto: escanear la zona antes de rendirse.
			velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)
			rotation.y += 1.5 * delta
		else:
			_move_toward(_last_known_player_pos, CHASE_SPEED, delta)
		if _search_left <= 0.0 or live_dist > LOSE_RANGE * 1.5:
			_clear_known_player()
			state = State.PATROL
			_pick_patrol()
		return
	if global_position.distance_to(_player.global_position) > LOSE_RANGE:
		state = State.PATROL
		_pick_patrol()
		return
	# Respaldo: si el estado CHASE se forzó externamente sin memoria previa.
	_move_toward(_player.global_position, CHASE_SPEED, delta)

func _tick_attack(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		state = State.PATROL
		return
	var to := _player.global_position - global_position
	to.y = 0.0
	var dist := to.length()
	if dist > ATTACK_RANGE * 1.3 or not _can_see_player():
		state = State.CHASE
		if _has_known_player:
			_search_left = maxf(_search_left, 1.5)
		return
	_remember_player()
	if dist > 0.01:
		var target_yaw := atan2(-to.x, -to.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(10.0 * delta, 0.0, 1.0))
	_combat_strafe(delta, to / maxf(dist, 0.001), dist)
	if _mag <= 0:
		state = State.RELOAD
		_reload_left = RELOAD_TIME
		if _rig != null:
			_rig.play_reload(RELOAD_TIME)
		return
	if _cooldown > 0.0 or _reaction_left > 0.0:
		return
	if not _can_see_player():
		return
	_fire_at_player()

func _tick_reload(delta: float) -> void:
	_reload_left -= delta
	# Mientras recarga se repliega del jugador si tiene calle libre.
	if _player != null and is_instance_valid(_player):
		var away := global_position - _player.global_position
		away.y = 0.0
		if away.length_squared() > 0.01 and _has_clear_line(global_position + away.normalized() * 1.6):
			velocity.x = move_toward(velocity.x, away.normalized().x * WALK_SPEED, 12.0 * delta)
			velocity.z = move_toward(velocity.z, away.normalized().z * WALK_SPEED, 12.0 * delta)
		else:
			velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)
	if _reload_left <= 0.0:
		_mag = MAG_SIZE
		if _player != null and _can_see_player():
			state = State.ATTACK
		else:
			state = State.CHASE

## Strafe lateral en combate manteniendo una distancia preferida y evitando
## meterse en paredes/bordillos.
func _combat_strafe(delta: float, dir: Vector3, dist: float) -> void:
	_strafe_timer -= delta
	if _strafe_timer <= 0.0:
		_strafe_dir = -_strafe_dir
		_strafe_timer = _rng.randf_range(STRAFE_CHANGE_MIN, STRAFE_CHANGE_MAX)
	var right := Vector3(-dir.z, 0.0, dir.x) * float(_strafe_dir)
	var radial := 0.0
	if dist > _preferred_range + 2.0:
		radial = 1.0
	elif dist < _preferred_range - 4.0:
		radial = -0.7
	var desired := right + dir * radial
	if desired.length_squared() > 0.001:
		desired = desired.normalized() * STRAFE_SPEED
	if desired != Vector3.ZERO and not _has_clear_line(global_position + desired.normalized() * 1.4):
		_strafe_dir = -_strafe_dir
		desired = dir * radial * STRAFE_SPEED
		if desired != Vector3.ZERO and not _has_clear_line(global_position + desired.normalized() * 1.2):
			desired = Vector3.ZERO
	velocity.x = move_toward(velocity.x, desired.x, 12.0 * delta)
	velocity.z = move_toward(velocity.z, desired.z, 12.0 * delta)

func _fire_at_player() -> void:
	_mag -= 1
	_cooldown = 1.0 / FIRE_RATE
	if _rig != null:
		_rig.play_shoot(0.3, 1.8)
	var origin := global_position + Vector3(0, 1.4, 0)
	var target := _player.global_position + Vector3(0, 1.2, 0)
	var dir := (target - origin).normalized()
	# Error angular pequeño y proporcional a la distancia: a bocajarro es
	# fiable; a larga distancia el jugador en movimiento puede esquivarlo.
	var dist := origin.distance_to(target)
	var error_deg := lerpf(0.45, 2.2, clampf(dist / SIGHT_RANGE, 0.0, 1.0))
	var error := tan(deg_to_rad(error_deg))
	var right := dir.cross(Vector3.UP)
	if right.length_squared() < 0.0001:
		right = dir.cross(Vector3.RIGHT)
	right = right.normalized()
	var up := right.cross(dir).normalized()
	dir = (dir + right * _rng.randf_range(-error, error) + up * _rng.randf_range(-error, error)).normalized()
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

## Un disparo cerca alerta al NPC: investiga la posición del ruido. Si el
## jugador está protegido por respawn, la percepción lo ignora.
func hear_gunshot(pos: Vector3, radius: float, source: Node = null) -> void:
	if state == State.DEAD:
		return
	if global_position.distance_to(pos) > maxf(radius, 0.0):
		return
	if _player != null and is_instance_valid(_player) and _player.has_method("is_spawn_protected"):
		if bool(_player.call("is_spawn_protected")):
			return
	if source != null and source != self and source.is_in_group("player"):
		_player = source as Node3D
	_last_known_player_pos = pos
	_has_known_player = true
	_saw_player_this_chase = true
	_search_left = SEARCH_TIME
	_reaction_left = maxf(_reaction_left, REACTION_TIME * 0.7)
	if state == State.IDLE or state == State.PATROL:
		state = State.CHASE

## Un aliado que ve al jugador comparte su última posición con los cercanos.
func alert_from_ally(pos: Vector3) -> void:
	if state == State.DEAD or state == State.ATTACK or state == State.CHASE or state == State.RELOAD:
		return
	if _player != null and is_instance_valid(_player) and _player.has_method("is_spawn_protected"):
		if bool(_player.call("is_spawn_protected")):
			return
	_last_known_player_pos = pos
	_has_known_player = true
	_saw_player_this_chase = true
	_search_left = SEARCH_TIME
	_reaction_left = maxf(_reaction_left, REACTION_TIME)
	state = State.CHASE

func _alert_allies(pos: Vector3) -> void:
	if _alert_cooldown > 0.0:
		return
	_alert_cooldown = 2.0
	var tree := get_tree()
	if tree == null:
		return
	for other in tree.get_nodes_in_group("npc"):
		if other == self or not is_instance_valid(other):
			continue
		if not other.has_method("alert_from_ally"):
			continue
		if other.global_position.distance_to(global_position) <= ALLY_ALERT_RADIUS:
			other.alert_from_ally(pos)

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
	var to_player := _player.global_position - global_position
	var dist := to_player.length()
	if dist > SIGHT_RANGE:
		return false
	# Cono de visión: a larga distancia solo ve hacia delante; a bocajarro
	# nota al jugador aunque esté de espaldas.
	if dist > CLOSE_AWARENESS_RANGE:
		var flat_target := Vector3(to_player.x, 0.0, to_player.z)
		var forward := -global_transform.basis.z
		forward.y = 0.0
		if flat_target.length_squared() > 0.001 and forward.length_squared() > 0.001:
			if forward.normalized().dot(flat_target.normalized()) < VISION_HALF_ANGLE_COS:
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
		_last_known_player_pos = _player.global_position if _player != null else global_position
		_has_known_player = true
		_saw_player_this_chase = true
		_search_left = SEARCH_TIME
		_reaction_left = 0.0
		state = State.CHASE
		_alert_allies(_last_known_player_pos)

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
