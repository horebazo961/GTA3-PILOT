class_name NpcController
extends CharacterBody3D
## NPC enemigo - Playable Alpha. Estados: Idle, Patrol, Chase, Attack, Reload, Dead.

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

signal died(npc: Node, killer: Node)
signal killed_player(npc: Node)

@export var team: int = 1
@export var max_health: float = 80.0

var state: State = State.IDLE
var _health: HealthComponent
var _agent: NavigationAgent3D
var _mesh: MeshInstance3D
var _mag: int = MAG_SIZE
var _cooldown: float = 0.0
var _reload_left: float = 0.0
var _patrol_target: Vector3 = Vector3.ZERO
var _patrol_timer: float = 0.0
var _player: Node3D
var _rng := RandomNumberGenerator.new()
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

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
	_mesh = MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.35
	capsule.height = 1.6
	_mesh.mesh = capsule
	_mesh.position.y = 0.8
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.18, 0.15)
	_mesh.material_override = mat
	add_child(_mesh)
	var head := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.18
	head.mesh = sphere
	head.position.y = 1.7
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(0.75, 0.55, 0.45)
	head.material_override = hmat
	add_child(head)
	_agent = NavigationAgent3D.new()
	_agent.path_desired_distance = 0.6
	_agent.target_desired_distance = 1.2
	_agent.avoidance_enabled = false
	add_child(_agent)
	_patrol_timer = _rng.randf_range(1.0, 3.0)
	_pick_patrol()

func setup(player: Node3D) -> void:
	_player = player

func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return
	if not is_on_floor():
		velocity.y -= gravity * delta
	_cooldown = maxf(_cooldown - delta, 0.0)
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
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
		return
	if _cooldown > 0.0:
		return
	if not _can_see_player():
		return
	_fire_at_player()

func _fire_at_player() -> void:
	_mag -= 1
	_cooldown = 1.0 / FIRE_RATE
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

func _move_toward(target: Vector3, speed: float, delta: float) -> void:
	var to := target - global_position
	to.y = 0.0
	if to.length_squared() < 0.01:
		velocity.x = 0.0
		velocity.z = 0.0
		return
	var dir := to.normalized()
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), clampf(6.0 * delta, 0.0, 1.0))

func _pick_patrol() -> void:
	_patrol_target = global_position + Vector3(_rng.randf_range(-12, 12), 0, _rng.randf_range(-12, 12))
	_patrol_target.y = global_position.y

func _can_see_player() -> bool:
	if _player == null or not is_instance_valid(_player):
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
	if source != null:
		var p := get_tree().get_first_node_in_group("player")
		if p:
			_player = p
		state = State.CHASE

func _on_died(source: Node) -> void:
	state = State.DEAD
	velocity = Vector3.ZERO
	_mesh.material_override.albedo_color = Color(0.2, 0.2, 0.2)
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
