class_name NpcSpawner
extends Node3D
## Genera NPC enemigos en el distrito para Deathmatch.

@export var count: int = 6
@export var spawn_radius: float = 35.0

var _player: Node3D
var _alive: Array[NpcController] = []


func setup(player: Node3D) -> void:
	_player = player
	_spawn_all()


func _spawn_all() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for i in count:
		var npc := NpcController.new()
		npc.name = "NPC_%d" % i
		var ang := rng.randf() * TAU
		var dist := rng.randf_range(12.0, spawn_radius)
		npc.position = Vector3(cos(ang) * dist, 1.2, sin(ang) * dist)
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
	var npc := NpcController.new()
	var ang := rng.randf() * TAU
	var dist := rng.randf_range(15.0, spawn_radius)
	npc.position = Vector3(cos(ang) * dist, 1.2, sin(ang) * dist)
	add_child(npc)
	npc.setup(_player)
	npc.died.connect(_on_npc_died)
	_alive.append(npc)
