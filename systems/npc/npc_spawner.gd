class_name NpcSpawner
extends Node3D
## Genera NPC enemigos en el distrito para Deathmatch.
## Los spawns se colocan SIEMPRE sobre la calzada (líneas centrales de calle
## del district_generator): nunca dentro de manzanas/edificios ni fuera del
## mapa, a una distancia mínima del jugador.

@export var count: int = 6
@export var spawn_radius: float = 35.0
@export var spawn_min_distance: float = 12.0
@export var spawn_height: float = 0.6

var _player: Node3D
var _alive: Array[NpcController] = []
var _spawn_counter: int = 0


func setup(player: Node3D) -> void:
	_player = player
	_spawn_all()


func _get_district() -> Node:
	var parent := get_parent()
	if parent != null:
		var d := parent.get_node_or_null("District")
		if d != null:
			return d
	return null


func _pick_spawn(rng: RandomNumberGenerator, district: Node, anchor: Vector3, min_dist: float) -> Vector3:
	if district != null and district.has_method("random_street_point"):
		var raw: Array = [district.random_street_point(rng, anchor, min_dist, spawn_radius)]
		var p: Vector3 = raw[0]
		return Vector3(p.x, spawn_height, p.z)
	# Respaldo sin distrito (escenas de prueba aisladas).
	var ang := rng.randf() * TAU
	var dist := rng.randf_range(min_dist, spawn_radius)
	return Vector3(cos(ang) * dist, spawn_height, sin(ang) * dist)


func _spawn_all() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var district := _get_district()
	var anchor: Vector3 = _player.global_position if _player != null else Vector3.ZERO
	for i in count:
		var npc := NpcController.new()
		npc.name = "NPC_%d" % i
		npc.rig_model = CharacterRig.Model.PEASANT_MALE if i % 2 == 0 else CharacterRig.Model.PEASANT_FEMALE
		npc.position = _pick_spawn(rng, district, anchor, spawn_min_distance)
		add_child(npc)
		npc.setup(_player)
		npc.died.connect(_on_npc_died)
		_alive.append(npc)


func _on_npc_died(npc: Node, killer: Node) -> void:
	_alive.erase(npc)
	var mm := get_tree().get_first_node_in_group("match_manager")
	if mm != null and mm.has_method("register_kill"):
		mm.register_kill(killer, npc)


func get_alive_count() -> int:
	var n := 0
	for npc in _alive:
		if is_instance_valid(npc) and npc.state != NpcController.State.DEAD:
			n += 1
	return n


func respawn_one() -> void:
	if _player == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var district := _get_district()
	var anchor: Vector3 = _player.global_position
	var npc := NpcController.new()
	_spawn_counter += 1
	npc.name = "NPC_respawn_%d" % _spawn_counter
	npc.rig_model = CharacterRig.Model.PEASANT_MALE if _spawn_counter % 2 == 1 else CharacterRig.Model.PEASANT_FEMALE
	npc.position = _pick_spawn(rng, district, anchor, 14.0)
	add_child(npc)
	npc.setup(_player)
	npc.died.connect(_on_npc_died)
	_alive.append(npc)
