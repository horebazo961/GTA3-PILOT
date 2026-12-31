extends SceneTree
## Pruebas automatizadas — Mejora de gameplay 0.2.
## Cubre: movimiento fluido (aceleración/frenada, sprint, diagonal, ADS, salto
## con coyote/buffer y sin doble salto), registro ampliado a 6 armas con
## munición compartida, caída de daño, perdigones, bloom, equipar sin
## cooldown heredado, alineación de viewmodel/ADS sin armas fantasma, pestillo
## semi-auto vs automático, y NPC más inteligentes (cono de visión, oído,
## memoria, búsqueda, alerta a aliados, reacción, strafe y repliegue al
## recargar).
##
## Ejecutar en headless:
##   Godot_v4.8-stable_win64_console.exe --headless --path . -s res://tests/test_gameplay_upgrade.gd

const OPEN_STREET := Vector3(21.0, 1.2, 21.0)

var _passes: int = 0
var _fails: Array[String] = []


func _initialize() -> void:
	_run()


func _ok(id: String, cond: bool, detail: String = "") -> void:
	if cond:
		_passes += 1
		print("PASS  %s" % id)
	else:
		_fails.append(id)
		print("FAIL  %s  %s" % [id, detail])


func _wait_process(n: int) -> void:
	for i in n:
		await process_frame


func _wait_physics(n: int) -> void:
	for i in n:
		await physics_frame


func _press_jump() -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_SPACE
	ev.pressed = true
	Input.parse_input_event(ev)
	await physics_frame


func _release_jump() -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_SPACE
	ev.pressed = false
	Input.parse_input_event(ev)
	await physics_frame


func _release_inputs() -> void:
	for a in ["move_forward", "move_back", "move_left", "move_right", "sprint", "aim", "fire", "jump"]:
		Input.action_release(a)


func _hspeed(p: CharacterBody3D) -> float:
	return Vector2(p.velocity.x, p.velocity.z).length()


func _reset_npc(npc: NpcController, pos: Vector3, yaw: float) -> void:
	npc.set_physics_process(false)
	npc.global_position = pos
	npc.velocity = Vector3.ZERO
	npc.rotation = Vector3(0.0, yaw, 0.0)
	npc.state = NpcController.State.PATROL
	npc._mag = NpcController.MAG_SIZE
	npc._cooldown = 0.0
	npc._reload_left = 0.0
	npc._reaction_left = 0.0
	npc._search_left = 0.0
	npc._has_known_player = false
	npc._saw_player_this_chase = false
	npc._last_known_player_pos = Vector3.ZERO
	npc._patrol_target = pos
	npc._patrol_timer = 999.0
	npc._alert_cooldown = 0.0
	var h := npc.get_node_or_null("Health") as HealthComponent
	if h != null:
		h.reset_to_full()


func _run() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in 240:
		await process_frame
		if scene.has_node("NpcSpawner") and get_nodes_in_group("npc").size() >= 6:
			break
	for i in 6:
		await physics_frame
	var player: CharacterBody3D = scene.get_node("Player") as CharacterBody3D
	var wm: WeaponManager = scene.get_node("Player/WeaponManager") as WeaponManager
	var health: HealthComponent = scene.get_node("Player/Health") as HealthComponent
	var spawner: WeaponSpawner = scene.get_node("WeaponSpawner") as WeaponSpawner
	var pickups: Array[PickupInteraction] = spawner.get_pickups()
	var npcs: Array[Node] = get_nodes_in_group("npc")
	for n in npcs:
		n.set_physics_process(false)
		# Alejarlos mientras se prueban armas evita colisiones accidentales.
		(n as Node3D).global_position = Vector3(120.0 + npcs.find(n) * 3.0, 0.0, 120.0)
	player.grant_spawn_protection(0.0)
	health.reset_to_full()
	_release_inputs()

	# ══════════════════ 1. Registro y perfiles de armas ══════════════════

	var registry: Array[WeaponData] = WeaponData.all_weapons()
	var ids := {}
	for w in registry:
		ids[w.weapon_id] = true
	_ok("W01_registro_seis_armas",
		registry.size() == 6 and ids.size() == 6
		and ids.has("pistol") and ids.has("rifle") and ids.has("shotgun")
		and ids.has("smg") and ids.has("dmr") and ids.has("auto_shotgun"),
		"armas=%d ids=%s" % [registry.size(), str(ids.keys())])

	var valid_ok := true
	var bad_weapon := ""
	for w in registry:
		var visual_path := str(VisualAssets.WEAPON_MODEL_PATHS.get(w.visual_id(), ""))
		if w.damage <= 0.0 or w.fire_rate <= 0.0 or w.magazine_size <= 0 \
				or w.pellets < 1 or w.range <= 0.0 \
				or not Ammunition.KNOWN_TYPES.has(w.ammo_type) \
				or visual_path.is_empty() or not ResourceLoader.exists(visual_path):
			valid_ok = false
			bad_weapon = w.weapon_id
			break
	_ok("W02_armas_datos_y_modelo_reutilizado", valid_ok, "fallo=%s" % bad_weapon)

	var pickup_weapon_ids := {}
	for p in pickups:
		if p.kind == PickupInteraction.Kind.WEAPON:
			pickup_weapon_ids[str(p.payload.get("weapon_id", ""))] = true
	var all_new_spawned := true
	for wid in ["smg", "dmr", "auto_shotgun"]:
		if not pickup_weapon_ids.has(wid):
			all_new_spawned = false
	_ok("W03_pickups_incluyen_armas_nuevas", all_new_spawned and pickup_weapon_ids.size() == 6,
		"en_distrito=%s" % str(pickup_weapon_ids.keys()))

	var smg := WeaponData.by_id("smg")
	var dmr := WeaponData.by_id("dmr")
	var rifle := WeaponData.by_id("rifle")
	var shotgun := WeaponData.by_id("shotgun")
	var auto_shotgun := WeaponData.by_id("auto_shotgun")
	_ok("W04_perfiles_distintos",
		smg != null and dmr != null and auto_shotgun != null
		and smg.automatic and not dmr.automatic and auto_shotgun.automatic
		and dmr.range > rifle.range and dmr.damage > rifle.damage
		and shotgun.pellets == 7 and auto_shotgun.pellets == 5
		and not shotgun.automatic,
		"smg_auto=%s dmr_auto=%s dmr_range=%.0f escopetas=%d/%d" % [
			str(smg.automatic if smg else false), str(dmr.automatic if dmr else true),
			dmr.range if dmr else 0.0, shotgun.pellets if shotgun else 0, auto_shotgun.pellets if auto_shotgun else 0])

	_ok("W05_caida_de_dano",
		shotgun.damage_at_distance(2.0) == shotgun.damage
		and shotgun.damage_at_distance(shotgun.range) < shotgun.damage * 0.5
		and smg.damage_at_distance(smg.range) < smg.damage
		and dmr.damage_at_distance(20.0) == dmr.damage,
		"shotgun_cerca=%.1f lejos=%.1f smg_lejos=%.1f" % [
			shotgun.damage_at_distance(2.0), shotgun.damage_at_distance(shotgun.range),
			smg.damage_at_distance(smg.range)])

	# ══════════════════ 2. Recoger / equipar / alineación ══════════════════

	var picked_all := true
	for wid in ["pistol", "rifle", "shotgun", "smg", "dmr", "auto_shotgun"]:
		if not wm.request_pickup("weapon", {"weapon_id": wid}):
			picked_all = false
	var slot4 := wm.request_switch_slot(4)
	var slot4_ok := slot4 and wm.get_current() != null and wm.get_current().weapon_id == "smg"
	var slot6 := wm.request_switch_slot(6)
	var slot6_ok := slot6 and wm.get_current() != null and wm.get_current().weapon_id == "auto_shotgun"
	_ok("W06_recoger_y_cambiar_slots_1_a_6",
		picked_all and wm.owned.size() == 6 and slot4_ok and slot6_ok,
		"owned=%d slot4=%s slot6=%s" % [wm.owned.size(), str(slot4_ok), str(slot6_ok)])

	# Disparar escopeta (cooldown largo) y cambiar de inmediato a pistola:
	# el cooldown de la escopeta no debe heredarse al arma recién equipada.
	wm.request_equip_weapon("shotgun")
	var shot_cd: Dictionary = wm.request_fire(player.global_position + Vector3(0, 1, 0), Vector3.UP, 0.0)
	wm.request_equip_weapon("pistol")
	var shot_ready: Dictionary = wm.request_fire(player.global_position + Vector3(0, 1, 0), Vector3.UP, 0.0)
	_ok("W07_equipar_resetea_cooldown_y_queda_lista",
		bool(shot_cd.get("ok", false)) and bool(shot_ready.get("ok", false))
		and str(shot_ready.get("reason", "")) == "",
		"escopeta=%s pistola=%s" % [str(shot_cd), str(shot_ready)])

	wm.request_equip_weapon("pistol")
	var wb := wm.get_weapon_node()
	var holder := wb._view_holder
	var bore := holder.transform.basis * Vector3(1, 0, 0)
	_ok("W08_viewmodel_cannon_alineado_al_frente",
		holder != null and absf(holder.rotation_degrees.y - 90.0) < 0.01
		and bore.normalized().dot(Vector3(0, 0, -1)) > 0.999
		and holder.get_child_count() == 1,
		"yaw=%.2f bore=%s hijos=%d" % [holder.rotation_degrees.y if holder else 0.0, str(bore),
			holder.get_child_count() if holder else -1])

	wm.request_equip_weapon("rifle")
	wm.request_equip_weapon("shotgun")
	wm.request_equip_weapon("dmr")
	var no_ghost := holder.get_child_count() == 1 and wb._view_model != null and wb._view_model.get_parent() == holder
	_ok("W09_cambiar_arma_sin_viewmodel_fantasma", no_ghost,
		"hijos=%d modelo=%s" % [holder.get_child_count(), str(wb._view_model)])

	wm.request_equip_weapon("rifle")
	Input.action_press("aim")
	await _wait_physics(32)
	var muzzle_ads := holder.position + holder.transform.basis * wb._muzzle_in_holder
	var ads_ok := wm.is_aiming() and absf(muzzle_ads.x) < 0.025 and absf(muzzle_ads.y + 0.02) < 0.03
	Input.action_release("aim")
	await _wait_physics(32)
	var muzzle_hip := holder.position + holder.transform.basis * wb._muzzle_in_holder
	_ok("W10_ads_centra_boca_del_canon_y_vuelve_a_cadera",
		ads_ok and muzzle_hip.x > 0.1 and absf(muzzle_ads.x - muzzle_hip.x) > 0.15,
		"ads=%s hip=%s aiming=%s" % [str(muzzle_ads), str(muzzle_hip), str(wm.is_aiming())])

	# Pestillo semi-auto vs automático (física del jugador en pausa para
	# controlar exactamente las llamadas de gatillo).
	player.set_physics_process(false)
	wm.request_equip_weapon("pistol")
	player._trigger_latched = false
	var m0 := wm.get_magazine()
	player._handle_fire_input(true)
	var semi_first := wm.get_magazine()
	for i in 30:
		await physics_frame
		player._handle_fire_input(true)
	var semi_held := wm.get_magazine()
	player._handle_fire_input(false)
	player._handle_fire_input(true)
	var semi_reclick := wm.get_magazine()
	player._handle_fire_input(false)
	wm.request_equip_weapon("rifle")
	player._trigger_latched = false
	var r0 := wm.get_magazine()
	player._handle_fire_input(true)
	var auto_first := wm.get_magazine()
	for i in 30:
		await physics_frame
		player._handle_fire_input(true)
	var auto_held := wm.get_magazine()
	player._handle_fire_input(false)
	_ok("W11_semi_auto_requiere_soltar_y_auto_repite",
		semi_first == m0 - 1 and semi_held == m0 - 1 and semi_reclick == m0 - 2
		and auto_first == r0 - 1 and auto_held <= r0 - 3,
		"semi %d→%d→%d→%d auto %d→%d→%d" % [m0, semi_first, semi_held, semi_reclick, r0, auto_first, auto_held])
	player.set_physics_process(true)

	wm.request_equip_weapon("pistol")
	var wb2 := wm.get_weapon_node()
	var spread_hip := wb2.get_effective_spread(1.0)
	var spread_ads := wb2.get_effective_spread(0.42)
	player._ads = true
	var factor_ads: float = player.get_aim_factor()
	player._ads = false
	var factor_hip: float = player.get_aim_factor()
	player.velocity.x = 8.0
	var factor_sprint: float = player.get_aim_factor()
	player.velocity.x = 0.0
	_ok("W12_dispersion_ads_y_movimiento",
		spread_ads < spread_hip and factor_ads < factor_hip and factor_sprint > factor_hip
		and absf(factor_ads - 0.42) < 0.05,
		"spread hip/ads=%.2f/%.2f factor ads/hip/sprint=%.2f/%.2f/%.2f" % [
			spread_hip, spread_ads, factor_ads, factor_hip, factor_sprint])

	wm.request_equip_weapon("pistol")
	var wb3 := wm.get_weapon_node()
	var bloom_before := wb3.get_bloom()
	var spread_before := wb3.get_effective_spread(1.0)
	var bloom_shot: Dictionary = wm.request_fire(player.global_position + Vector3(0, 1, 0), Vector3.UP, 0.0)
	var spread_after := wb3.get_effective_spread(1.0)
	var bloom_after := wb3.get_bloom()
	for i in 60:
		await physics_frame
	var bloom_recovered := wb3.get_bloom()
	_ok("W13_bloom_sube_al_disparar_y_se_recupera",
		bool(bloom_shot.get("ok", false)) and bloom_before == 0.0
		and bloom_after > 0.2 and spread_after > spread_before and bloom_recovered < 0.02,
		"bloom %.2f→%.2f→%.2f spread %.2f→%.2f" % [
			bloom_before, bloom_after, bloom_recovered, spread_before, spread_after])

	wm.request_equip_weapon("shotgun")
	var dummy := CharacterBody3D.new()
	dummy.collision_layer = 8
	dummy.collision_mask = 0
	var dummy_col := CollisionShape3D.new()
	var dummy_cap := CapsuleShape3D.new()
	dummy_cap.radius = 0.4
	dummy_cap.height = 1.8
	dummy_col.shape = dummy_cap
	dummy_col.position.y = 0.9
	dummy.add_child(dummy_col)
	var dummy_health := HealthComponent.new()
	dummy_health.name = "Health"
	dummy_health.max_health = 500.0
	dummy.add_child(dummy_health)
	scene.add_child(dummy)
	dummy.global_position = Vector3(3.0, 0.0, 7.0)
	dummy_health.reset_to_full()
	await physics_frame
	var shot_from := dummy.global_position + Vector3(0.0, 0.9, 2.6)
	var shot_dir := (dummy.global_position + Vector3(0.0, 0.9, 0.0) - shot_from).normalized()
	var pellet_res: Dictionary = wm.request_fire(shot_from, shot_dir, 0.0)
	_ok("W14_escopeta_dispara_perdigones_y_aplica_dano",
		bool(pellet_res.get("ok", false)) and int(pellet_res.get("pellets", 0)) == 7
		and int(pellet_res.get("hits", 0)) == 7 and bool(pellet_res.get("damaged", false))
		and dummy_health.current <= 500.0 - 70.0,
		"pellets=%s hits=%s daño=%s hp=%.1f" % [
			str(pellet_res.get("pellets", 0)), str(pellet_res.get("hits", 0)),
			str(pellet_res.get("damaged", false)), dummy_health.current])
	dummy.queue_free()
	await process_frame

	# ══════════════════ 3. Movimiento fluido ══════════════════════════════

	await _wait_process(2)
	player._yaw = 0.0
	player.rotation.y = 0.0
	player._pitch = 0.0
	player.global_position = OPEN_STREET
	player.velocity = Vector3.ZERO
	_release_inputs()
	await _wait_physics(45)
	var on_floor_start := player.is_on_floor()
	var coyote_on_floor: bool = player._coyote_left > 0.0

	Input.action_press("move_forward")
	await _wait_physics(3)
	var speed_3 := _hspeed(player)
	await _wait_physics(12)
	var speed_15 := _hspeed(player)
	_ok("M01_arranque_rapido_y_progresivo",
		on_floor_start and speed_3 > 0.35 and speed_3 < 4.4 and speed_15 > 4.3 and speed_15 < 5.0,
		"piso=%s v3=%.2f v15=%.2f" % [str(on_floor_start), speed_3, speed_15])

	Input.action_press("sprint")
	await _wait_physics(1)
	var sprint_1 := _hspeed(player)
	await _wait_physics(22)
	var sprint_final := _hspeed(player)
	_ok("M02_sprint_rampa_suave_hasta_8",
		sprint_1 > 4.7 and sprint_1 < 7.0 and sprint_final > 7.2 and sprint_final < 8.3 and player._sprinting,
		"v1=%.2f vfinal=%.2f sprinting=%s" % [sprint_1, sprint_final, str(player._sprinting)])

	Input.action_press("move_right")
	await _wait_physics(15)
	var diagonal_speed := _hspeed(player)
	_ok("M03_diagonal_normalizada",
		diagonal_speed > 6.6 and diagonal_speed < 8.25,
		"vdiag=%.2f" % diagonal_speed)

	Input.action_release("move_forward")
	Input.action_release("move_right")
	Input.action_release("sprint")
	await _wait_physics(2)
	var decel_2 := _hspeed(player)
	await _wait_physics(30)
	var decel_32 := _hspeed(player)
	_ok("M04_frenada_progresiva_sin_tiron",
		decel_2 > 1.0 and decel_2 < 7.0 and decel_32 < 0.2,
		"v2=%.2f v32=%.2f" % [decel_2, decel_32])

	player.global_position = OPEN_STREET
	player.velocity = Vector3.ZERO
	await _wait_physics(45)
	wm.request_equip_weapon("pistol")
	Input.action_press("move_forward")
	Input.action_press("aim")
	await _wait_physics(35)
	var ads_speed := _hspeed(player)
	_ok("M05_ads_ralentiza_y_activa_apuntado",
		ads_speed > 2.0 and ads_speed < 3.2 and player._ads and wm.is_aiming(),
		"vads=%.2f ads=%s aiming=%s" % [ads_speed, str(player._ads), str(wm.is_aiming())])
	Input.action_release("aim")
	Input.action_release("move_forward")
	await _wait_physics(10)
	_ok("M06_coyote_y_buffer_configurados",
		coyote_on_floor and player.COYOTE_TIME > 0.0 and player.JUMP_BUFFER_TIME > 0.0,
		"coyote_suelo=%s" % str(coyote_on_floor))

	player.global_position = OPEN_STREET
	player.velocity = Vector3.ZERO
	await _wait_physics(45)
	await _press_jump()
	# El evento sintetizado con Input.parse_input_event tarda un paso de
	# fisica en ser consumido: la senal physics_frame reanuda antes de que
	# _physics_process del jugador lea is_action_just_pressed("jump"). Leer
	# velocity.y en el acto da 0 aunque el salto sea correcto (el impulso
	# 4.4 aparece en el siguiente frame). Se espera de forma acotada al
	# impulso para que la comprobacion no dependa del orden de senales.
	var jump_y := player.velocity.y
	for _jump_frame in 6:
		if jump_y > 2.5:
			break
		await physics_frame
		jump_y = player.velocity.y
	await _release_jump()
	_ok("M07_salto_impulso_y_aire", jump_y > 2.5 and player._airborne,
		"vy=%.2f airborne=%s" % [jump_y, str(player._airborne)])
	await _wait_physics(2)
	var pre_second_jump := player.velocity.y
	var airborne_before := not player.is_on_floor()
	await _press_jump()
	# Observar varios pasos tras pulsar en el aire: un doble salto podria
	# aplicarse con el mismo desfase de un frame y una sola lectura inmediata
	# no lo veria. El maximo vertical posterior no debe superar el previo.
	var post_second_jump := player.velocity.y
	var max_after_press := post_second_jump
	for _air_frame in 5:
		await physics_frame
		max_after_press = maxf(max_after_press, player.velocity.y)
	await _release_jump()
	_ok("M08_sin_doble_salto_en_aire",
		airborne_before and pre_second_jump > 0.5
		and max_after_press <= pre_second_jump + 0.05,
		"aire=%s vy %.2f→max %.2f" % [str(airborne_before), pre_second_jump, max_after_press])
	await _wait_physics(70)
	_release_inputs()

	# ══════════════════ 4. IA de NPC más inteligente ══════════════════════

	player.global_position = Vector3(3.0, 1.2, 3.0)
	player.velocity = Vector3.ZERO
	await _wait_physics(45)
	player.grant_spawn_protection(0.0)
	health.reset_to_full()
	var npc0: NpcController = npcs[0] as NpcController
	var npc1: NpcController = npcs[1] as NpcController
	var npc2: NpcController = npcs[2] as NpcController
	var npc3: NpcController = npcs[3] as NpcController
	var npc4: NpcController = npcs[4] as NpcController
	var npc5: NpcController = npcs[5] as NpcController

	_reset_npc(npc0, Vector3(3.0, 0.0, 17.0), PI)
	var fov_away := npc0._can_see_player()
	npc0.rotation.y = 0.0
	var fov_toward := npc0._can_see_player()
	_reset_npc(npc0, Vector3(3.0, 0.0, 7.2), PI)
	var close_seen := npc0._can_see_player()
	_ok("N01_vision_cono_y_conciencia_cercana",
		not fov_away and fov_toward and close_seen,
		"espaldas=%s frente=%s cerca_espaldas=%s" % [str(fov_away), str(fov_toward), str(close_seen)])

	_reset_npc(npc1, Vector3(3.0, 0.0, 17.0), PI)
	npc1.hear_gunshot(player.global_position, 30.0, player)
	_ok("N02_oido_de_disparo_investiga_posicion",
		npc1.state == NpcController.State.CHASE and npc1._has_known_player
		and npc1._last_known_player_pos.distance_to(player.global_position) < 0.1,
		"estado=%s conocido=%s" % [str(npc1.state), str(npc1._last_known_player_pos)])

	_reset_npc(npc2, Vector3(3.0, 0.0, 17.0), PI)
	npc2.hear_gunshot(player.global_position, 5.0, player)
	_ok("N03_ruido_fuera_de_radio_no_alerta",
		npc2.state == NpcController.State.PATROL and not npc2._has_known_player,
		"estado=%s known=%s" % [str(npc2.state), str(npc2._has_known_player)])

	_reset_npc(npc1, Vector3(3.0, 0.0, 16.0), PI)
	wm.request_equip_weapon("pistol")
	var noise_shot: Dictionary = wm.request_fire(player.global_position + Vector3(0, 1.0, 0), Vector3.UP, 0.0)
	_ok("N04_disparo_del_jugador_alerta_npc_cercano",
		bool(noise_shot.get("ok", false)) and npc1.state == NpcController.State.CHASE
		and npc1._has_known_player,
		"ok=%s estado=%s" % [str(noise_shot.get("ok", false)), str(npc1.state)])

	_reset_npc(npc3, Vector3(3.0, 0.0, 10.0), 0.0)
	var sees_initial := npc3._can_see_player()
	var old_pos := player.global_position
	npc3._enter_chase(old_pos, true)
	player.global_position = Vector3(12.0, 1.2, 21.0)
	npc3._tick_chase(0.016)
	_ok("N05_memoria_del_ultimo_punto_visto",
		sees_initial and npc3.state == NpcController.State.CHASE
		and npc3._last_known_player_pos.distance_to(old_pos) < 0.2
		and npc3._last_known_player_pos.distance_to(player.global_position) > 10.0,
		"vio=%s estado=%s memoria=%s jugador=%s" % [str(sees_initial), str(npc3.state),
			str(npc3._last_known_player_pos), str(player.global_position)])

	npc3._search_left = 0.05
	npc3._tick_chase(0.10)
	_ok("N06_busqueda_expira_y_vuelve_a_patrulla",
		npc3.state == NpcController.State.PATROL and not npc3._has_known_player,
		"estado=%s known=%s" % [str(npc3.state), str(npc3._has_known_player)])
	player.global_position = Vector3(3.0, 1.2, 3.0)
	await _wait_physics(2)

	_reset_npc(npc4, Vector3(3.0, 0.0, 12.0), 0.0)
	_reset_npc(npc5, Vector3(3.0, 0.0, 16.0), PI)
	npc4._alert_cooldown = 0.0
	npc4._enter_chase(player.global_position, true)
	_ok("N07_alerta_a_aliados_cercanos",
		npc4.state == NpcController.State.CHASE and npc5.state == NpcController.State.CHASE
		and npc5._has_known_player and npc5._last_known_player_pos.distance_to(player.global_position) < 0.1,
		"npc4=%s npc5=%s known5=%s" % [str(npc4.state), str(npc5.state), str(npc5._last_known_player_pos)])

	_reset_npc(npc4, Vector3(3.0, 0.0, 12.0), 0.0)
	var hp_before_reaction := health.current
	npc4._physics_process(0.016)
	_ok("N08_reaccion_antes_del_primer_disparo",
		npc4.state == NpcController.State.CHASE and npc4._reaction_left > 0.2
		and npc4._mag == NpcController.MAG_SIZE and health.current == hp_before_reaction,
		"estado=%s reaccion=%.2f mag=%d hp=%.0f" % [str(npc4.state), npc4._reaction_left,
			npc4._mag, health.current])

	_reset_npc(npc4, Vector3(3.0, 0.0, 12.0), 0.0)
	npc4.state = NpcController.State.ATTACK
	npc4._reaction_left = 0.0
	npc4._cooldown = 0.0
	npc4._strafe_timer = 0.5
	npc4._mag = NpcController.MAG_SIZE
	health.reset_to_full()
	player.grant_spawn_protection(0.0)
	var attack_start := npc4.global_position
	npc4.set_physics_process(true)
	await _wait_physics(30)
	npc4.set_physics_process(false)
	var lateral_moved := Vector2(npc4.global_position.x - attack_start.x,
		npc4.global_position.z - attack_start.z).length()
	_ok("N09_combate_activo_dispara_y_hace_strafe",
		npc4.state == NpcController.State.ATTACK and npc4._mag < NpcController.MAG_SIZE
		and lateral_moved > 0.1,
		"estado=%s mag=%d desplazamiento=%.2f" % [str(npc4.state), npc4._mag, lateral_moved])

	_reset_npc(npc4, Vector3(3.0, 0.0, 12.0), 0.0)
	npc4.state = NpcController.State.ATTACK
	npc4._mag = 0
	npc4._cooldown = 0.0
	npc4._reaction_left = 0.0
	var reload_start := npc4.global_position
	npc4.set_physics_process(true)
	await _wait_physics(20)
	var reload_retreat := npc4.global_position.distance_to(reload_start)
	var reloading_ok := npc4.state == NpcController.State.RELOAD and reload_retreat > 0.15
	npc4._reload_left = 0.005
	await _wait_physics(1)
	npc4.set_physics_process(false)
	_ok("N10_recarga_se_repliega_y_repone_cargador",
		reloading_ok and npc4._mag == NpcController.MAG_SIZE
		and npc4.state != NpcController.State.RELOAD,
		"recarga=%s retroceso=%.2f mag=%d estado=%s" % [str(reloading_ok), reload_retreat,
			npc4._mag, str(npc4.state)])
	health.reset_to_full()

	_release_inputs()
	print("")
	print("RESULTADO: %d/%d pruebas correctas" % [_passes, _passes + _fails.size()])
	if _fails.is_empty():
		print("TODAS LAS PRUEBAS OK")
	else:
		print("FALLARON: %s" % ", ".join(_fails))
	quit(0 if _fails.is_empty() else 1)
