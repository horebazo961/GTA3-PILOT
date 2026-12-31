class_name MatchManager
extends Node
## Deathmatch vs NPC — ciclo de partida completo.
## Grupos: match_manager

enum Phase { MENU, PLAYING, ENDED }

signal phase_changed(phase: Phase)
signal score_changed(player_kills: int, player_deaths: int, time_left: float)
signal match_ended(victory: bool, player_kills: int, player_deaths: int)

@export var match_duration: float = 180.0
@export var score_limit: int = 15
@export var npc_count: int = 6

var phase: Phase = Phase.MENU
var player_kills: int = 0
var player_deaths: int = 0
var time_left: float = 0.0
var _player: Node3D
var _npc_spawner: NpcSpawner
var _hud_callback: Callable


func _ready() -> void:
	add_to_group("match_manager")


func setup(player: Node3D, spawner: NpcSpawner) -> void:
	_player = player
	_npc_spawner = spawner
	if _player and _player.has_signal("died_for_match"):
		_player.died_for_match.connect(_on_player_died)
	call_deferred("start_match")


func start_match() -> void:
	player_kills = 0
	player_deaths = 0
	time_left = match_duration
	phase = Phase.PLAYING
	phase_changed.emit(phase)
	score_changed.emit(player_kills, player_deaths, time_left)
	if _npc_spawner and _npc_spawner.get_alive_count() < npc_count:
		while _npc_spawner.get_alive_count() < npc_count:
			_npc_spawner.respawn_one()


func _process(delta: float) -> void:
	if phase != Phase.PLAYING:
		return
	time_left = maxf(time_left - delta, 0.0)
	score_changed.emit(player_kills, player_deaths, time_left)
	if time_left <= 0.0 or player_kills >= score_limit:
		_end_match()


func register_kill(killer: Node, _victim: Node) -> void:
	if phase != Phase.PLAYING:
		return
	var is_player := false
	if killer != null:
		if killer.is_in_group("player"):
			is_player = true
		elif killer.get_parent() != null and killer.get_parent().is_in_group("player"):
			is_player = true
	if is_player:
		player_kills += 1
		score_changed.emit(player_kills, player_deaths, time_left)
		if player_kills >= score_limit:
			_end_match()
		if _npc_spawner:
			_npc_spawner.call_deferred("respawn_one")


func _on_player_died(_source: Node) -> void:
	if phase != Phase.PLAYING:
		return
	player_deaths += 1
	score_changed.emit(player_kills, player_deaths, time_left)


func _end_match() -> void:
	if phase == Phase.ENDED:
		return
	phase = Phase.ENDED
	var victory := player_kills >= score_limit or player_kills > player_deaths
	phase_changed.emit(phase)
	match_ended.emit(victory, player_kills, player_deaths)


func get_player_spawn() -> Vector3:
	# Los candidatos permanecen en las calles ya verificadas del distrito.
	# Elegimos el que maximiza la distancia al NPC vivo más cercano y evitamos
	# reaparecer junto al vehículo. La protección temporal es una segunda barrera.
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var best := Vector3(1.5, 1.2, 1.5)
	var best_clearance := -1.0
	var npcs := get_tree().get_nodes_in_group("npc")
	var vehicles := get_tree().get_nodes_in_group("vehicle")
	for i in 32:
		var candidate: Vector3
		if rng.randf() < 0.5:
			candidate = Vector3(rng.randf_range(1.5, 20.0), 1.2, 1.5)
		else:
			var z := rng.randf_range(1.5, 4.8)
			if rng.randf() < 0.5:
				z = rng.randf_range(13.5, 20.0)
			candidate = Vector3(1.5, 1.2, z)
		var clearance := 100000.0
		for npc in npcs:
			if not is_instance_valid(npc) or npc.get("state") == NpcController.State.DEAD:
				continue
			clearance = minf(clearance, candidate.distance_to(npc.global_position))
		for vehicle in vehicles:
			if is_instance_valid(vehicle):
				clearance = minf(clearance, candidate.distance_to(vehicle.global_position) + 4.0)
		if clearance > best_clearance:
			best_clearance = clearance
			best = candidate
	return best


func restart_match() -> void:
	start_match()


func get_status_text() -> String:
	match phase:
		Phase.MENU:
			return "Esperando inicio"
		Phase.PLAYING:
			var m := int(time_left) / 60
			var s := int(time_left) % 60
			return "DM  %d:%02d  |  Kills %d/%d  |  Muertes %d" % [m, s, player_kills, score_limit, player_deaths]
		Phase.ENDED:
			return "FIN — Kills %d  Muertes %d" % [player_kills, player_deaths]
	return ""
