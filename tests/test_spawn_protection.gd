extends SceneTree
## Regresión P0 (Alpha 1.1): protección de aparición, puerta global de daño,
## NPC que no detecta ni ataca al jugador protegido, expiración real y
## selección de punto de respawn.
##
## Ejecutar en headless:
##   Godot_v4.8-stable_win64_console.exe --headless --path . -s res://tests/test_spawn_protection.gd
##
## Basado en el parche P0 de ChatGPT (tests/test_spawn_protection.gd), que no
## aplicaba por git apply (cabeceras de hunk descuadradas); esta versión se
## reconstruyó sobre el código real y amplía la cobertura (muerte real,
## comprobación de que el NPC no dispara, expiración por tiempo de física y
## criterios de selección de respawn).

var _passes := 0
var _fails: Array[String] = []


func _initialize() -> void:
	_run()


func _check(id: String, condition: bool, detail: String = "") -> void:
	if condition:
		_passes += 1
		print("PASS ", id)
	else:
		_fails.append(id)
		print("FAIL ", id, " ", detail)


func _wait_physics(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in 8:
		await process_frame
	# Aislar la IA del resto de NPC; las pruebas mueven a mano el NPC vigilado.
	for n in get_nodes_in_group("npc"):
		n.set_physics_process(false)

	# Sin tipar: los métodos de protección son dinámicos (script del jugador).
	var player = scene.get_node("Player")
	var health: HealthComponent = player.get_node("Health")
	var mm: MatchManager = get_first_node_in_group("match_manager") as MatchManager
	var hud = scene.get_node("HUD")
	var district = scene.get_node("District")

	# ── Protección inicial ───────────────────────────────────────────────
	var rem0: float = player.get_spawn_protection_remaining()
	_check("initial_spawn_protected",
		player.is_spawn_protected() and rem0 > 5.0 and rem0 <= 7.0,
		"restante=%.2f" % rem0)
	_check("initial_spawn_on_street", _on_street(player.global_position, district),
		"pos=%s" % str(player.global_position))

	await process_frame
	await process_frame
	_check("hud_indicator_visible_at_start",
		hud._protection_label != null and hud._protection_label.visible
		and str(hud._protection_label.text).begins_with("PROTECCION DE RESPAWN")
		and str(hud._protection_label.text).ends_with(" s"),
		"texto='%s' visible=%s" % [
			str(hud._protection_label.text if hud._protection_label != null else "<null>"),
			str(hud._protection_label.visible if hud._protection_label != null else false)])

	# ── Bloqueo de daño ──────────────────────────────────────────────────
	var before := health.current
	var accepted := DamageSystem.apply_damage(player, 25.0, null)
	_check("damage_blocked_during_initial_protection",
		not accepted and is_equal_approx(health.current, before),
		"accepted=%s hp=%.1f" % [str(accepted), health.current])

	# ── NPC: no detecta ni ataca al jugador protegido ────────────────────
	# NPC en la misma calle a 10,5 m del spawn (3, 0, 3), línea de visión
	# limpia: sin protección lo vería; con protección no debe verlo.
	var npc := get_nodes_in_group("npc")[0] as NpcController
	npc.setup(player)
	npc.global_position = Vector3(3.0, 0.0, 13.5)
	npc.velocity = Vector3.ZERO
	await _wait_physics(1)
	_check("npc_cannot_see_protected_player",
		not npc._can_see_player(),
		"dist=%.1f state=%s" % [npc.global_position.distance_to(player.global_position), str(npc.state)])

	# Aunque se le fuerce ATTACK en cada frame (como si ya persiguiera antes
	# de la protección), _physics_process lo devuelve a PATROL y _tick_attack
	# no se ejecuta: la munición del NPC no baja en 90 frames (1,5 s).
	var mag_before: int = npc._mag
	npc.set_physics_process(true)
	var reset_ok := true
	for i in 90:
		npc.state = NpcController.State.ATTACK
		await physics_frame
		if npc.state != NpcController.State.PATROL:
			reset_ok = false
	npc.set_physics_process(false)
	_check("npc_in_attack_resets_to_patrol_while_protected", reset_ok, "state=%s" % str(npc.state))
	_check("npc_does_not_fire_while_protected",
		npc._mag == mag_before and not npc._can_see_player(),
		"mag %d -> %d" % [mag_before, npc._mag])

	# ── Expiración real por tiempo de física ─────────────────────────────
	# Concedemos 0,25 s y esperamos 30 frames de física (0,5 s): debe expirar
	# sola, sin tocar la variable a mano.
	player.grant_spawn_protection(0.25)
	var short_left: float = player.get_spawn_protection_remaining()
	await _wait_physics(30)
	var expired: bool = not player.is_spawn_protected()
	await process_frame
	await process_frame
	_check("protection_expires_with_physics_time",
		short_left > 0.0 and short_left <= 0.25 and expired,
		"inicial=%.2f restante=%.2f expirada=%s" % [short_left, player.get_spawn_protection_remaining(), str(expired)])
	_check("hud_indicator_hidden_after_expiry",
		hud._protection_label != null and not hud._protection_label.visible,
		"visible=%s" % str(hud._protection_label.visible if hud._protection_label != null else false))

	# ── Daño permitido tras expirar ──────────────────────────────────────
	before = health.current
	accepted = DamageSystem.apply_damage(player, 10.0, null)
	_check("damage_allowed_after_protection",
		accepted and is_equal_approx(health.current, before - 10.0),
		"accepted=%s hp=%.1f -> %.1f" % [str(accepted), before, health.current])

	# ── El NPC vuelve a ver y atacar tras expirar ────────────────────────
	# A 4,5 m con la calle x=3 despejada el disparo del NPC impacta seguro.
	npc.global_position = Vector3(3.0, 0.0, 7.5)
	npc.velocity = Vector3.ZERO
	npc._mag = NpcController.MAG_SIZE
	npc._cooldown = 0.0
	npc.state = NpcController.State.ATTACK
	var sees_after: bool = npc._can_see_player()
	var hp_before_attack: float = health.current
	npc.set_physics_process(true)
	await _wait_physics(3)
	npc.set_physics_process(false)
	_check("npc_sees_and_attacks_after_protection",
		sees_after and health.current < hp_before_attack and npc._mag < NpcController.MAG_SIZE,
		"ve=%s hp=%.1f -> %.1f mag=%d" % [str(sees_after), hp_before_attack, health.current, npc._mag])

	# ── Muerte real -> respawn -> protección ─────────────────────────────
	player.grant_spawn_protection(0.0)
	await _wait_physics(1)
	var lethal_accepted: bool = DamageSystem.apply_damage(player, 999.0, null)
	_check("death_then_respawn_grants_protection",
		lethal_accepted and health.current == health.max_health and player.is_spawn_protected()
		and player.get_spawn_protection_remaining() > 6.0 and mm.player_deaths >= 1,
		"letal=%s hp=%.1f restante=%.2f muertes=%d pos=%s" % [
			str(lethal_accepted), health.current, player.get_spawn_protection_remaining(),
			mm.player_deaths, str(player.global_position)])

	# Y el respawn directo (_respawn) también concede protección.
	player.grant_spawn_protection(0.0)
	player._respawn(null)
	_check("respawn_grants_protection",
		player.is_spawn_protected() and player.get_spawn_protection_remaining() > 0.0
		and health.current == health.max_health,
		"restante=%.2f hp=%.1f" % [player.get_spawn_protection_remaining(), health.current])

	# ── Selección de punto de respawn ────────────────────────────────────
	# 1) Todos los candidatos siguen sobre una calle y a y=1.2 (plano suelo).
	var street_ok := true
	var bad_spawn := Vector3.ZERO
	for i in 200:
		var sp: Vector3 = mm.get_player_spawn()
		if not _on_street(sp, district) or absf(sp.y - 1.2) > 0.01:
			street_ok = false
			bad_spawn = sp
			break
	_check("respawn_candidates_on_street", street_ok, "muestra=%s" % str(bad_spawn))

	# 2) Evita a los NPC vivos: con todos los NPC en el centro de la calle
	#    horizontal (10, 0, 1.5), cualquier candidato horizontal queda a
	#    <= 8.5 m; los verticales (x=1.5, z en [13.5, 20]) quedan a >= 14.75 m
	#    (los de z en [1.5, 4.8], a >= 8.5 m y creciendo con z). El elegido
	#    debe ser siempre un candidato vertical por encima de 8.51 m.
	var vehicles := get_nodes_in_group("vehicle")
	var veh: Node3D = vehicles[0] as Node3D
	veh.global_position = Vector3(90.0, 0.0, 91.5)
	for n in get_nodes_in_group("npc"):
		n.global_position = Vector3(10.0, 0.0, 1.5)
		n.velocity = Vector3.ZERO
	var far_from_npc := true
	var min_d_npc := 999.0
	var worst_npc := Vector3.ZERO
	for i in 40:
		var sp2: Vector3 = mm.get_player_spawn()
		var d: float = Vector2(sp2.x - 10.0, sp2.z - 1.5).length()
		if d < min_d_npc:
			min_d_npc = d
			worst_npc = sp2
		if d <= 8.51 or not _on_street(sp2, district):
			far_from_npc = false
	_check("respawn_avoids_living_npcs", far_from_npc,
		"dist_min=%.2f muestra=%s" % [min_d_npc, str(worst_npc)])

	# 3) Evita el vehículo: con todos los NPC muertos (se ignoran) y el coche
	#    en (1.5, 0, 16.5), los candidatos verticales quedan como máximo a
	#    15 m; los horizontales lejanos (z=1.5, x~20) superan los 15 m. El
	#    elegido debe ser horizontal (z=1.5) y quedar a >= 12 m del coche.
	for n in get_nodes_in_group("npc"):
		n.state = NpcController.State.DEAD
	veh.global_position = Vector3(1.5, 0.0, 16.5)
	veh.linear_velocity = Vector3.ZERO
	veh.angular_velocity = Vector3.ZERO
	var far_from_vehicle := true
	var min_d_veh := 999.0
	var worst_veh := Vector3.ZERO
	for i in 40:
		var sp3: Vector3 = mm.get_player_spawn()
		var dv: float = Vector2(sp3.x - veh.global_position.x, sp3.z - veh.global_position.z).length()
		if dv < min_d_veh:
			min_d_veh = dv
			worst_veh = sp3
		if not _on_street(sp3, district) or absf(sp3.z - 1.5) > 0.01 or dv < 12.0:
			far_from_vehicle = false
	_check("respawn_avoids_vehicle", far_from_vehicle,
		"dist_min=%.2f muestra=%s" % [min_d_veh, str(worst_veh)])

	# ── resumen ──────────────────────────────────────────────────────────
	# Liberar la escena antes de salir para no dejar nodos colgando.
	scene.free()
	print("")
	print("RESULTADO: %d/%d" % [_passes, _passes + _fails.size()])
	if _fails.is_empty():
		print("TODAS LAS PRUEBAS OK")
	else:
		print("FALLARON: %s" % ", ".join(_fails))
	quit(0 if _fails.is_empty() else 1)


## Réplica independiente de la regla de calzada (no reutiliza el código del
## district_generator para que la verificación sea honesta).
func _on_street(pos: Vector3, district) -> bool:
	var block: float = district.block_size
	var street: float = district.street_width
	var cols: int = district.grid_cols
	var rows: int = district.grid_rows
	var cell := block + street
	var total_x: float = cols * cell + street
	var total_z: float = rows * cell + street
	if pos.x < -street * 0.5 - 0.01 or pos.x > total_x - street * 0.5 + 0.01:
		return false
	if pos.z < -street * 0.5 - 0.01 or pos.z > total_z - street * 0.5 + 0.01:
		return false
	var tol := 0.3
	var in_block_x := false
	var in_block_z := false
	for i in cols:
		var start := street + i * cell
		var end := start + block
		if pos.x > start - tol and pos.x < end + tol:
			in_block_x = true
	for j in rows:
		var start_z := street + j * cell
		var end_z := start_z + block
		if pos.z > start_z - tol and pos.z < end_z + tol:
			in_block_z = true
	return not (in_block_x and in_block_z)
