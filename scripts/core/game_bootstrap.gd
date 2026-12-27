extends Node
## Arranque Playable Alpha: conecta jugador, NPC, vehículo y Deathmatch.

func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var root := get_parent()
	var player := root.get_node_or_null("Player") as Node3D
	if player == null:
		push_warning("GameBootstrap: sin Player")
		return

	# NPC
	var spawner := NpcSpawner.new()
	spawner.name = "NpcSpawner"
	spawner.count = 6
	root.add_child(spawner)
	spawner.setup(player)

	# Vehículo militar cerca del spawn
	var veh := MilitaryVehicle.new()
	veh.name = "MilitaryVehicle"
	veh.position = Vector3(8, 1.0, 6)
	root.add_child(veh)

	# Match
	var mm := MatchManager.new()
	mm.name = "MatchManager"
	mm.match_duration = 180.0
	mm.score_limit = 15
	mm.npc_count = 6
	root.add_child(mm)
	mm.setup(player, spawner)

	print("[ALPHA] Bootstrap OK — NPC, vehículo y Deathmatch activos")
