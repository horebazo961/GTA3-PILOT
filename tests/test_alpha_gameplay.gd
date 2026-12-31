extends SceneTree
## Pruebas automatizadas — Playable Alpha 1 (Fase 5 de la orden de playtest).
## Cubre: bootstrap, recorrido completo de combate NPC (disparo -> daño ->
## muerte -> marcador -> respawn), navegación NPC por calles, vehículo
## (entrada, conducción, colisión, cámara, salida), MatchManager (inicio,
## puntuación, límite de tiempo, final), HUD, muerte/respawn del jugador,
## audio y que armas/inventario siguen funcionando.
##
## Ejecutar en headless:
##   Godot_v4.8-stable_win64.exe --headless --path . -s res://tests/test_alpha_gameplay.gd
##
## Honestidad: esto es lógica + entrada programática (Input.parse_input_event).
## El playtest gráfico se hace aparte y se reporta como tal.

var _passes: int = 0
var _fails: Array[String] = []
var _score_events: int = 0
var _ended_signals: Array = []


func _initialize() -> void:
	_run()


func _ok(id: String, cond: bool, detail: String = "") -> void:
	if cond:
		_passes += 1
		print("PASS  %s" % id)
	else:
		_fails.append(id)
		print("FAIL  %s  %s" % [id, detail])


func _on_score(_k: int, _d: int, _t: float) -> void:
	_score_events += 1


func _on_match_ended(victory: bool, kills: int, deaths: int) -> void:
	_ended_signals.append([victory, kills, deaths])


func _wait_physics(n: int) -> void:
	for i in n:
		await physics_frame


func _wait_process(n: int) -> void:
	for i in n:
		await process_frame


func _tap_key(keycode: int) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.pressed = true
	Input.parse_input_event(ev)
	await process_frame
	await process_frame
	var rel := InputEventKey.new()
	rel.physical_keycode = keycode
	rel.pressed = false
	Input.parse_input_event(rel)
	await process_frame
	await process_frame


func _run() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in 6:
		await process_frame

	# Aislar la IA de NPC mientras medimos salud/vehículo/marcador a mano.
	# (GameBootstrap ya creó los NPC: se reactiva solo el que se prueba.)
	for n in get_nodes_in_group("npc"):
		n.set_physics_process(false)

	var player: CharacterBody3D = scene.get_node("Player")
	var wm: WeaponManager = scene.get_node("Player/WeaponManager")
	var health: HealthComponent = scene.get_node("Player/Health")
	var cam: Camera3D = scene.get_node("Player/CameraPivot/Camera3D")
	var weapon_spawner: WeaponSpawner = scene.get_node("WeaponSpawner")
	var district = scene.get_node("District")  # sin tipar: script sin class_name
	var hud = scene.get_node("HUD")  # sin tipar: miembros dinámicos del script
	var npc_spawner: NpcSpawner = scene.get_node_or_null("NpcSpawner") as NpcSpawner
	var vehicle: MilitaryVehicle = scene.get_node_or_null("MilitaryVehicle") as MilitaryVehicle
	var mm: MatchManager = get_first_node_in_group("match_manager") as MatchManager
	var am: AudioManager = scene.get_node_or_null("AudioManager") as AudioManager

	await _wait_physics(30)
	health.reset_to_full()

	# ── Integración / bootstrap ──────────────────────────────────────────
	_ok("T01_bootstrap_conecta_npc_vehiculo_match",
		npc_spawner != null and vehicle != null and mm != null and am != null,
		"spawner=%s veh=%s mm=%s am=%s" % [str(npc_spawner), str(vehicle), str(mm), str(am)])
	_ok("T02_match_iniciado_en_playing",
		mm != null and mm.phase == MatchManager.Phase.PLAYING and mm.time_left > 0.0,
		"phase=%s" % str(mm.phase if mm != null else -1))
	_ok("T03_npc_6_vivos", npc_spawner != null and npc_spawner.get_alive_count() == 6,
		"alive=%s" % str(npc_spawner.get_alive_count() if npc_spawner != null else -1))

	# ── Spawn de NPC sobre calzada transitable ──────────────────────────
	var npcs: Array = []
	for n in get_nodes_in_group("npc"):
		npcs.append(n)
	var bad_street := 0
	var bad_overlap := 0
	var fallen := 0
	for n in npcs:
		if not _on_street(n.global_position, district):
			bad_street += 1
		if _overlaps_world(n.global_position):
			bad_overlap += 1
		if n.global_position.y < -0.5:
			fallen += 1
	_ok("T04_npc_spawn_en_calles_transitables",
		npcs.size() >= 6 and bad_street == 0 and bad_overlap == 0 and fallen == 0,
		"npcs=%d fuera_calle=%d solapa_edificio=%d caidos=%d" % [npcs.size(), bad_street, bad_overlap, fallen])

	_ok("T05_shoot_mask_incluye_capa_npc",
		WeaponBase.SHOOT_MASK == (1 | 4 | 8) and (WeaponBase.SHOOT_MASK & 8) != 0,
		"mask=%d" % WeaponBase.SHOOT_MASK)

	var target: NpcController = npcs[0] as NpcController
	var target_health: HealthComponent = target.get_node("Health") as HealthComponent
	_ok("T06_damage_system_encuentra_health_npc",
		DamageSystem.find_health(target) != null and DamageSystem.find_health(target) == target_health,
		"find=%s" % str(DamageSystem.find_health(target)))

	# ── FASE 3: recorrido completo de combate ────────────────────────────
	var picked: bool = wm.request_pickup("weapon", {"weapon_id": "pistol"})
	_ok("T07_equipar_pistola_para_prueba",
		picked and wm.get_current() != null and wm.get_current().weapon_id == "pistol")
	mm.score_changed.connect(_on_score)
	mm.match_ended.connect(_on_match_ended)

	var pistol_dmg: float = WeaponData.by_id("pistol").damage
	var hp0: float = target_health.current
	var r1: Dictionary = wm.request_fire(target.global_position + Vector3(0, 3.0, 0), Vector3.DOWN, 0.0)
	_ok("T08_disparo_impacta_npc",
		bool(r1.get("ok", false)) and bool(r1.get("hit", false)) and r1.get("collider", null) == target and bool(r1.get("damaged", false)),
		str(r1))
	_ok("T09_danio_reduce_salud_npc", is_equal_approx(target_health.current, hp0 - pistol_dmg),
		"hp %s -> %s (esperado %s)" % [str(hp0), str(target_health.current), str(hp0 - pistol_dmg)])
	var r_cad: Dictionary = wm.request_fire(target.global_position + Vector3(0, 3.0, 0), Vector3.DOWN, 0.0)
	_ok("T10_cadencia_impide_segundo_disparo_inmediato",
		not bool(r_cad.get("ok", true)) and str(r_cad.get("reason", "")) == "cadence", str(r_cad))

	var kills0: int = mm.player_kills
	var events0: int = _score_events
	var guard := 0
	while target_health.is_alive() and guard < 12:
		guard += 1
		await _wait_physics(24)
		wm.request_fire(target.global_position + Vector3(0, 3.0, 0), Vector3.DOWN, 0.0)
	_ok("T11_npc_muere_al_llegar_a_cero",
		not target_health.is_alive() and target.state == NpcController.State.DEAD,
		"hp=%s state=%s" % [str(target_health.current), str(target.state)])
	_ok("T12_matchmanager_registra_eliminacion",
		mm.player_kills == kills0 + 1 and _score_events > events0,
		"kills=%d (antes %d) eventos=%d" % [mm.player_kills, kills0, _score_events])

	await _wait_process(3)
	await _wait_physics(2)
	var respawned: Node3D = npc_spawner.get_node_or_null("NPC_respawn_1") as Node3D
	for n in get_nodes_in_group("npc"):
		n.set_physics_process(false)
	_ok("T13_npc_respawn_tras_muerte",
		npc_spawner.get_alive_count() == 6 and respawned != null and _on_street(respawned.global_position, district),
		"alive=%d respawn=%s" % [npc_spawner.get_alive_count(), str(respawned)])

	# ── HUD / marcador / pantalla final ──────────────────────────────────
	await _wait_process(2)
	_ok("T14_hud_marcador_activo",
		hud._match_label != null and hud._match_label.text == mm.get_status_text() and hud._match_end_label.visible == false,
		"label='%s' status='%s'" % [str(hud._match_label.text), mm.get_status_text()])
	mm.player_kills = mm.score_limit
	await _wait_process(3)
	_ok("T15_fin_partida_por_puntuacion",
		mm.phase == MatchManager.Phase.ENDED and _ended_signals.size() == 1 and bool(_ended_signals[0][0]) == true and int(_ended_signals[0][1]) == mm.score_limit,
		"phase=%s signals=%s" % [str(mm.phase), str(_ended_signals)])
	_ok("T16_hud_pantalla_final_visible",
		hud._match_end_label.visible and str(hud._match_end_label.text).begins_with("VICTORIA") and str(hud._match_end_label.text).contains("Kills 15"),
		"visible=%s text='%s'" % [str(hud._match_end_label.visible), str(hud._match_end_label.text)])
	mm.restart_match()
	_ok("T17_reinicio_partida",
		mm.phase == MatchManager.Phase.PLAYING and mm.player_kills == 0 and mm.player_deaths == 0 and is_equal_approx(mm.time_left, mm.match_duration),
		"phase=%s k=%d d=%d t=%.1f" % [str(mm.phase), mm.player_kills, mm.player_deaths, mm.time_left])
	mm.time_left = 0.0
	await _wait_process(3)
	_ok("T18_fin_partida_por_tiempo",
		mm.phase == MatchManager.Phase.ENDED and _ended_signals.size() == 2 and bool(_ended_signals[1][0]) == false,
		"phase=%s signals=%s" % [str(mm.phase), str(_ended_signals)])
	mm.restart_match()

	# ── Vehículo: reposo, entrada, conducción, colisión, cámara, salida ──
	_ok("T19_vehiculo_sobre_calle_sin_solapar_edificio",
		vehicle != null and _on_street(vehicle.global_position, district) and not _overlaps_world(vehicle.global_position) and absf(vehicle.global_position.y) < 0.5,
		"pos=%s overlaps=%s" % [str(vehicle.global_position if vehicle != null else Vector3.ZERO), str(_overlaps_world(vehicle.global_position) if vehicle != null else false)])
	player.global_position = vehicle.global_position + Vector3(1.8, 0.4, 0.0)
	player.velocity = Vector3.ZERO
	await _wait_physics(6)
	await _tap_key(KEY_E)
	await _wait_process(3)
	_ok("T20_entrada_al_vehiculo",
		player.is_in_vehicle() and vehicle.is_occupied() and vehicle._camera.current and player.visible == false and player.get_node("Collision").disabled,
		"in_vehicle=%s occupied=%s cam_current=%s visible=%s" % [str(player.is_in_vehicle()), str(vehicle.is_occupied()), str(vehicle._camera.current), str(player.visible)])
	_ok("T21_camara_vehiculo_activa", root.get_camera_3d() == vehicle._camera,
		"viewport_cam=%s" % str(root.get_camera_3d()))

	var p_before: Vector3 = vehicle.global_position
	Input.action_press("move_forward")
	await _wait_physics(60)
	var speed_fwd: float = vehicle.get_speed()
	var moved_fwd: float = vehicle.global_position.distance_to(p_before)
	_ok("T22_conduccion_avanza",
		speed_fwd > 6.0 and moved_fwd > 2.5 and vehicle.global_position.z > p_before.z + 2.0,
		"speed=%.2f moved=%.2f de=%s a=%s" % [speed_fwd, moved_fwd, str(p_before), str(vehicle.global_position)])
	var rot0: float = vehicle.rotation.y
	Input.action_press("move_left")
	await _wait_physics(30)
	var turned: float = absf(angle_difference(rot0, vehicle.rotation.y))
	Input.action_release("move_left")
	Input.action_release("move_forward")
	_ok("T23_volante_gira", turned > 0.15, "giro=%.2f rad" % turned)

	# Colisión contra la fachada de la manzana 0 (z=7.175), coche a 4 m.
	vehicle.global_position = Vector3(12, 0.2, 1.0)
	vehicle.rotation = Vector3(0, deg_to_rad(180), 0)
	vehicle.linear_velocity = Vector3.ZERO
	vehicle.angular_velocity = Vector3.ZERO
	await _wait_physics(4)
	Input.action_press("move_forward")
	await _wait_physics(90)
	var z_wall: float = vehicle.global_position.z
	var speed_wall: float = vehicle.get_speed()
	Input.action_release("move_forward")
	_ok("T24_colision_con_edificio_no_atraviesa",
		z_wall > 3.0 and z_wall < 5.6 and speed_wall < 4.0,
		"z=%.2f speed=%.2f (fachada z=7.175, semilargo coche 2.1)" % [z_wall, speed_wall])

	await _wait_process(2)
	await _tap_key(KEY_E)
	await _wait_physics(3)
	_ok("T25_salida_vehiculo_restaura_jugador_y_camara",
		not player.is_in_vehicle() and not vehicle.is_occupied() and player.visible and not player.get_node("Collision").disabled and cam.current and root.get_camera_3d() == cam and not _overlaps_world(player.global_position),
		"in_vehicle=%s occupied=%s cam_current=%s viewport_cam=%s pos=%s" % [str(player.is_in_vehicle()), str(vehicle.is_occupied()), str(cam.current), str(root.get_camera_3d()), str(player.global_position)])

	# ── Muerte y respawn del jugador ─────────────────────────────────────
	# Protección P0 (Alpha 1.1): el jugador nace con 7 s de protección; esta
	# prueba mide la muerte por daño directo, así que la expiramos antes.
	player.grant_spawn_protection(0.0)
	var deaths0: int = mm.player_deaths
	DamageSystem.apply_damage(player, 999.0, null)
	await _wait_process(2)
	await _wait_physics(2)
	_ok("T26_muerte_jugador_marcador_y_respawn",
		mm.player_deaths == deaths0 + 1 and health.current == health.max_health and player.visible and not player.is_in_vehicle(),
		"muertes %d -> %d hp=%s pos=%s" % [deaths0, mm.player_deaths, str(health.current), str(player.global_position)])
	_ok("T27_respawn_posicion_valida",
		player.global_position.y > -5.0 and player.global_position.x >= -3.0 and player.global_position.z >= -3.0 and player.global_position.x <= 93.0 and player.global_position.z <= 93.0 and _on_street(player.global_position, district) and not _overlaps_world(player.global_position),
		"pos=%s calle=%s" % [str(player.global_position), str(_on_street(player.global_position, district))])
	# Regresión playtest GUI: el círculo de radio 8 daba puntos fuera del
	# suelo (x<-3 o z<-3) y el jugador aparecía en el vacío cayendo.
	var spawns_ok := true
	var bad_spawn := Vector3.ZERO
	for i in 300:
		var sp: Vector3 = mm.get_player_spawn()
		if sp.x < -3.0 or sp.z < -3.0 or sp.x > 93.0 or sp.z > 93.0 or not _on_street(sp, district) or _overlaps_world(sp):
			spawns_ok = false
			bad_spawn = sp
			break
	_ok("T27b_spawns_siempre_sobre_calle_y_suelo", spawns_ok, "muestra invalida=%s" % str(bad_spawn))
	player.global_position = Vector3(3, -80, 3)
	await _wait_physics(4)
	_ok("T28_respawn_tras_caida",
		player.global_position.y > -5.0 and health.current == health.max_health,
		"pos=%s hp=%s" % [str(player.global_position), str(health.current)])
	# Protección P0 (Alpha 1.1): el respawn (T26 y T28) vuelve a conceder 7 s
	# de protección; T32 (daño + botiquín) y T34 (NPC persigue al jugador)
	# necesitan que esté expirada.
	player.grant_spawn_protection(0.0)

	# ── Audio ────────────────────────────────────────────────────────────
	var buses_ok := true
	var missing: Array[String] = []
	for bn in ["Weapons", "Impacts", "Environment", "UI", "Vehicles"]:
		if AudioServer.get_bus_index(bn) < 0:
			buses_ok = false
			missing.append(bn)
	_ok("T29_audio_buses_existen", am != null and buses_ok, "faltan=%s" % str(missing))
	var i2: int = am._idx_2d
	var i3: int = am._idx_3d
	am.play_ui("pickup")
	am.play_weapon("shot_pistol", Vector3(3, 1, 3))
	am.play_impact("impact_concrete", Vector3(5, 0, 5))
	_ok("T30_audio_pools_funcionan",
		am._pool_2d.size() == 12 and am._pool_3d.size() == 16 and am._idx_2d == (i2 + 1) % 12 and am._idx_3d == (i3 + 2) % 16,
		"pool2d=%d pool3d=%d" % [am._pool_2d.size(), am._pool_3d.size()])

	# ── Inventario/armas Fase 1 siguen operativos ────────────────────────
	_ok("T31_pickups_conservados",
		weapon_spawner.get_pickups().size() == 16 and wm.has_weapon("pistol"),
		"pickups=%d armas=%d" % [weapon_spawner.get_pickups().size(), wm.owned.size()])
	var med_ok: bool = wm.request_pickup("medical", {"item_id": "medkit", "amount": 1})
	DamageSystem.apply_damage(player, 20.0, null)
	var healed: bool = wm.request_use_item("medkit")
	_ok("T32_curacion_con_botiquin", med_ok and healed and health.current == health.max_health,
		"med=%s healed=%s hp=%s" % [str(med_ok), str(healed), str(health.current)])

	# ── Navegación NPC por calles (esquina de manzana, sin línea directa) ─
	for n in get_nodes_in_group("npc"):
		n.set_physics_process(false)
	var walker: NpcController = null
	for n in npc_spawner._alive:
		if is_instance_valid(n) and n.state != NpcController.State.DEAD:
			walker = n as NpcController
			break
	var path: Array = district.get_street_path(Vector3(12, 0, 1.5), Vector3(12, 0, 21))
	var path_on_street := not path.is_empty()
	for p in path:
		if not _on_street(p, district):
			path_on_street = false
	_ok("T33_ruta_por_calles_valida", path_on_street and path.size() >= 3,
		"waypoints=%s" % str(path))

	walker.set_physics_process(false)
	walker.global_position = Vector3(12, 0.3, 1.5)
	walker.velocity = Vector3.ZERO
	walker._path.clear()
	walker._path_i = 0
	walker._repath_left = 0.0
	walker._stuck_time = 0.0
	player.global_position = Vector3(12, 0.2, 21)
	player.velocity = Vector3.ZERO
	health.reset_to_full()
	walker._player = player
	walker.state = NpcController.State.CHASE
	await _wait_physics(3)
	var blocked_before: bool = not walker._can_see_player()
	var start_pos: Vector3 = walker.global_position
	walker.set_physics_process(true)
	await _wait_physics(240)
	walker.set_physics_process(false)
	var travelled: float = Vector2(walker.global_position.x - start_pos.x, walker.global_position.z - start_pos.z).length()
	_ok("T34_npc_rodea_manzana_sin_bloquearse",
		blocked_before and travelled > 8.0 and _on_street(walker.global_position, district) and not _overlaps_world(walker.global_position) and walker.global_position.y > -1.0,
		"veia_antes=%s viajo=%.1f pos=%s estado=%s" % [str(blocked_before), travelled, str(walker.global_position), str(walker.state)])

	# ── Integridad: sin sistemas duplicados ──────────────────────────────
	var spawner_nodes := 0
	for c in scene.get_children():
		if c is NpcSpawner:
			spawner_nodes += 1
	var audio_nodes := 0
	for c in scene.get_children():
		if c is AudioManager:
			audio_nodes += 1
	_ok("T35_sin_sistemas_duplicados",
		spawner_nodes == 1 and audio_nodes == 1 and get_nodes_in_group("match_manager").size() == 1 and get_nodes_in_group("vehicle").size() == 1,
		"npc_spawners=%d audio=%d mm=%d vehiculos=%d" % [spawner_nodes, audio_nodes, get_nodes_in_group("match_manager").size(), get_nodes_in_group("vehicle").size()])

	# ── Recogida REAL con F vía InteractionDetector (no interact() directo) ─
	# Regresión: _refresh_target miraba a.get_parent() y nunca detectaba el
	# pickup (PickupInteraction ES la Area3D), así que F no recogía nada.
	var med_pickup: PickupInteraction = null
	var ammo_pickup: PickupInteraction = null
	for p in weapon_spawner.get_pickups():
		if p.kind == PickupInteraction.Kind.MEDICAL and p.is_available() and med_pickup == null:
			med_pickup = p
		if p.kind == PickupInteraction.Kind.AMMO and p.is_available() and ammo_pickup == null and str(p.payload.get("ammo_type", "")) == "9mm":
			ammo_pickup = p
	var med_before := int(wm.items["medical"].get("medkit", 0))
	player.global_position = med_pickup.global_position + Vector3(0.8, -0.3, 0.8)
	player.velocity = Vector3.ZERO
	health.reset_to_full()
	await _wait_physics(12)
	var target_ok: bool = player._pickup_target == med_pickup
	var hint_ok: bool = player.get_interaction_hint().begins_with("[F] Recoger") and hud._hint_label.text.begins_with("[F] Recoger")
	await _tap_key(KEY_F)
	await _wait_physics(4)
	_ok("T36_recogida_F_objeto_medico_via_detector",
		target_ok and hint_ok and int(wm.items["medical"].get("medkit", 0)) == med_before + 1 and not med_pickup.is_available() and player._pickup_target == null,
		"target=%s hint=%s('%s') med=%d->%d disp=%s" % [str(target_ok), str(hint_ok), str(hud._hint_label.text), med_before, int(wm.items["medical"].get("medkit", 0)), str(med_pickup.is_available())])

	var ammo_type := str(ammo_pickup.payload.get("ammo_type", "9mm"))
	var ammo_before := int(wm.ammo.snapshot().get(ammo_type, 0))
	player.global_position = ammo_pickup.global_position + Vector3(-0.8, -0.3, 0.8)
	player.velocity = Vector3.ZERO
	await _wait_physics(12)
	var ammo_target_ok: bool = player._pickup_target == ammo_pickup
	await _tap_key(KEY_F)
	await _wait_physics(4)
	var ammo_after := int(wm.ammo.snapshot().get(ammo_type, 0))
	_ok("T37_recogida_F_municion_via_detector",
		ammo_target_ok and ammo_after > ammo_before and not ammo_pickup.is_available(),
		"target=%s %s=%d->%d disp=%s" % [str(ammo_target_ok), ammo_type, ammo_before, ammo_after, str(ammo_pickup.is_available())])

	# ── T38/T39: navegación NPC (línea recta con grosor y desatasco) ─────
	var reg_npc: NpcController = null
	for n in npcs:
		if is_instance_valid(n):
			reg_npc = n as NpcController
			break
	if reg_npc != null:
		reg_npc._district = district
		# (6.0, 5.7) -> (2.4, 40.2): la recta roza la esquina de la acera
		# elevada 0,15 m; antes un rayo a 0,9 m decía "libre" y el NPC se
		# quedaba oscilando contra el bordillo. El barrido de esfera lo detecta.
		reg_npc.global_position = Vector3(6.0, 0.0, 5.7)
		var clear_corner: bool = reg_npc._has_clear_line(Vector3(2.4, 0.0, 40.2))
		reg_npc.global_position = Vector3(21.0, 0.0, 1.5)
		var clear_street: bool = reg_npc._has_clear_line(Vector3(21.0, 0.0, 39.0))
		reg_npc.global_position = Vector3(12.0, 0.0, 3.0)
		var clear_block: bool = reg_npc._has_clear_line(Vector3(12.0, 0.0, 39.0))
		_ok("T38_clear_line_esfera_detecta_bordillo_y_edificio",
			not clear_corner and clear_street and not clear_block,
			"esquina_bordillo=%s calle=%s bloque=%s" % [str(clear_corner), str(clear_street), str(clear_block)])

		# _track_stuck mide DESPLAZAMIENTO: 1 s empujando sin moverse activa
		# el respaldo de grafo de calles; desplazándose normal no se activa.
		var prev_state: int = reg_npc.state
		reg_npc.state = NpcController.State.CHASE
		reg_npc._force_street_time = 0.0
		reg_npc._stuck_time = 0.0
		reg_npc.velocity = Vector3(0.0, 0.0, 4.6)
		reg_npc.global_position = Vector3(21.0, 0.0, 30.0)
		for i in 70:
			reg_npc._track_stuck(1.0 / 60.0)
		var stuck_detected: bool = reg_npc._force_street_time > 0.0
		reg_npc._force_street_time = 0.0
		reg_npc._stuck_time = 0.0
		for i in 70:
			reg_npc.global_position.z += 4.6 / 60.0
			reg_npc._track_stuck(1.0 / 60.0)
		var stuck_false_positive: bool = reg_npc._force_street_time > 0.0
		reg_npc._force_street_time = 0.0
		reg_npc._stuck_time = 0.0
		reg_npc.velocity = Vector3.ZERO
		reg_npc.state = prev_state
		_ok("T39_track_stuck_por_desplazamiento",
			stuck_detected and not stuck_false_positive,
			"inmovil=%s en_movimiento=%s" % [str(stuck_detected), str(stuck_false_positive)])
	else:
		_ok("T38_clear_line_esfera_detecta_bordillo_y_edificio", false, "sin NPC válido")
		_ok("T39_track_stuck_por_desplazamiento", false, "sin NPC válido")

	# ── resumen ──────────────────────────────────────────────────────────
	var total := _passes + _fails.size()
	print("")
	print("RESULTADO: %d/%d pruebas correctas" % [_passes, total])
	if _fails.is_empty():
		print("TODAS LAS PRUEBAS OK")
	else:
		print("FALLARON: %s" % ", ".join(_fails))
	quit(0 if _fails.is_empty() else 1)


# --------------------------------------------------------------- utilidades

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


## ¿Hay geometría del mundo (capa 1) dentro de una esfera de 0.3 m a 0.8 m
## sobre `pos`? Detecta NPC/coche incrustados en un edificio.
func _overlaps_world(pos: Vector3) -> bool:
	var sphere := SphereShape3D.new()
	sphere.radius = 0.3
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sphere
	q.transform = Transform3D(Basis.IDENTITY, pos + Vector3(0, 0.8, 0))
	q.collision_mask = 1
	var hits := root.world_3d.direct_space_state.intersect_shape(q, 1)
	return not hits.is_empty()
