extends SceneTree
## Pruebas automatizadas — FASE G de la orden de desarrollo (armas e
## inventario). Cubre los 14 puntos del §10 de la orden más el contrato
## multijugador (§9). Ejecutar en headless:
##
##   Godot_v4.8-stable_win64.exe --headless --path . --script res://tests/test_weapons_inventory.gd
##
## Honestidad de pruebas (§10): esto son pruebas funcionales de lógica y
## de entrada programática (Input.parse_input_event); la prueba visual en
## ventana se hace aparte con el ejecutable exportado y se reporta como
## tal.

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


func _run() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	# GameBootstrap crea NPC/vehículo/Match dos frames después: esperar a que
	# exista el spawner y desactivar la IA de NPC para aislar esta suite
	# (prueba armas/inventario, no la IA del Deathmatch).
	for i in 240:
		await process_frame
		if scene.has_node("NpcSpawner") and get_nodes_in_group("npc").size() >= 6:
			break
	for i in 6:
		await physics_frame
	for n in get_nodes_in_group("npc"):
		n.set_physics_process(false)
	# Cualquier disparo NPC de los primeros frames no debe contaminar las
	# aserciones de salud de esta suite.
	var player: CharacterBody3D = scene.get_node("Player")
	(scene.get_node("Player/Health") as HealthComponent).reset_to_full()
	var wm: WeaponManager = scene.get_node("Player/WeaponManager")
	var health: HealthComponent = scene.get_node("Player/Health")
	var spawner: WeaponSpawner = scene.get_node("WeaponSpawner")
	var district: Node = scene.get_node("District")
	var inv: InventoryUI = scene.get_node("HUD/InventoryUI")
	var cam: Camera3D = scene.get_node("Player/CameraPivot/Camera3D")
	var pickups: Array[PickupInteraction] = spawner.get_pickups()

	# ── 1. El jugador comienza desarmado ─────────────────────────────────
	_ok("T01_jugador_desarmado",
		wm.owned.is_empty() and wm.is_unarmed() and wm.get_current() == null,
		"owned=%d unarmed=%s" % [wm.owned.size(), str(wm.is_unarmed())])

	# ── 2. Las armas aparecen en el distrito ─────────────────────────────
	var weapons_n := 0
	var ammo_n := 0
	var medical_n := 0
	for p in pickups:
		match p.kind:
			PickupInteraction.Kind.WEAPON:
				weapons_n += 1
			PickupInteraction.Kind.AMMO:
				ammo_n += 1
			PickupInteraction.Kind.MEDICAL:
				medical_n += 1
	_ok("T02_armas_en_distrito",
		weapons_n == 6 and ammo_n == 6 and medical_n == 4 and pickups.size() == 16,
		"armas=%d ammo=%d med=%d total=%d" % [weapons_n, ammo_n, medical_n, pickups.size()])

	# ── 12. Ningún objeto fuera de posiciones válidas ────────────────────
	var bad_pos := 0
	var bad_spacing := 0
	for p in pickups:
		if p.position.y <= 0.0 or not _on_street(p.position, district):
			bad_pos += 1
	for i in pickups.size():
		for j in range(i + 1, pickups.size()):
			var dx: float = pickups[i].position.x - pickups[j].position.x
			var dz: float = pickups[i].position.z - pickups[j].position.z
			if sqrt(dx * dx + dz * dz) < 6.9:
				bad_spacing += 1
	_ok("T12_posiciones_validas", bad_pos == 0 and bad_spacing == 0,
		"fuera_de_calle=%d demasiado_cercanos=%d" % [bad_pos, bad_spacing])

	# ── 3. Se pueden recoger ─────────────────────────────────────────────
	var pistol: PickupInteraction = _find_weapon(pickups, "pistol")
	_ok("T03a_pickup_pistola_existe", pistol != null)
	var picked: bool = pistol.interact(player)
	_ok("T03b_recoger_pistola", picked and wm.has_weapon("pistol"))

	# ── 4. Se añaden al inventario ───────────────────────────────────────
	_ok("T04_inventario_con_pistola", wm.owned.size() == 1 and wm.owned[0].weapon_id == "pistol",
		"owned=%d" % wm.owned.size())

	# ── 5. Se pueden equipar ─────────────────────────────────────────────
	# La primera recogida auto-equipa (estaba desarmado)...
	_ok("T05a_autoequipa_primera", wm.get_current() != null and wm.get_current().weapon_id == "pistol")
	# ...y el equipar/desequipar explícito funciona
	wm.request_unequip_weapon()
	_ok("T05b_desequipar", wm.is_unarmed())
	wm.request_equip_weapon("pistol")
	_ok("T05c_equipar", wm.get_current() != null and wm.get_current().weapon_id == "pistol")

	# ── 6. Se puede cambiar de arma ──────────────────────────────────────
	var rifle: PickupInteraction = _find_weapon(pickups, "rifle")
	rifle.interact(player)
	_ok("T06a_recoger_rifle", wm.has_weapon("rifle") and wm.owned.size() == 2)
	wm.request_equip_weapon("rifle")
	_ok("T06b_cambio_a_rifle", wm.get_current().weapon_id == "rifle",
		"actual=%s" % wm.get_current().weapon_id)
	wm.request_switch_slot(1)
	_ok("T06c_cambio_rapido_slot1", wm.get_current().weapon_id == "pistol")
	wm.request_switch_slot(2)
	_ok("T06d_cambio_rapido_slot2", wm.get_current().weapon_id == "rifle")
	# Dejar la pistola equipada para las pruebas de munición
	wm.request_switch_slot(1)

	# ── 7. La munición se consume correctamente ──────────────────────────
	var mag0: int = wm.get_magazine()
	var r1: Dictionary = wm.request_fire(cam.global_position, Vector3.UP, 1.0)
	_ok("T07a_disparo_consume_municion",
		bool(r1.get("ok", false)) and wm.get_magazine() == mag0 - 1,
		"mag %d -> %d res=%s" % [mag0, wm.get_magazine(), str(r1)])
	var r2: Dictionary = wm.request_fire(cam.global_position, Vector3.UP, 1.0)
	_ok("T07b_cadencia_bloquea_disparo",
		not bool(r2.get("ok", true)) and str(r2.get("reason", "")) == "cadence", str(r2))

	# ── 8. La recarga funciona ───────────────────────────────────────────
	_ok("T08a_recarga_sin_reserva_falla", not wm.request_reload(),
		"reserva 9mm=%d" % wm.ammo.reserve_of("9mm"))
	var ammo9: PickupInteraction = _find_ammo(pickups, "9mm")
	_ok("T08b_pickup_municion_existe", ammo9 != null)
	ammo9.interact(player)
	_ok("T08c_recoger_municion", wm.ammo.reserve_of("9mm") == 40,
		"reserve=%d" % wm.ammo.reserve_of("9mm"))
	# Vaciar el cargador disparando al cielo
	var guard := 0
	while wm.get_magazine() > 0 and guard < 60:
		guard += 1
		var rr: Dictionary = wm.request_fire(cam.global_position, Vector3.UP, 1.0)
		if bool(rr.get("ok", false)):
			for k in 21:
				await physics_frame
		else:
			await physics_frame
	_ok("T08d_cargador_vacio_tras_disparar", wm.get_magazine() == 0, "mag=%d" % wm.get_magazine())
	var r_empty: Dictionary = wm.request_fire(cam.global_position, Vector3.UP, 1.0)
	_ok("T08e_disparo_en_vacio_bloqueado",
		not bool(r_empty.get("ok", true)) and str(r_empty.get("reason", "")) == "empty", str(r_empty))
	_ok("T08f_recarga_inicia", wm.request_reload())
	for k in 140:
		await physics_frame
	_ok("T08g_recarga_completa",
		wm.get_magazine() == 12 and wm.ammo.reserve_of("9mm") == 28,
		"mag=%d reserve=%d (esperado 12/28)" % [wm.get_magazine(), wm.ammo.reserve_of("9mm")])

	# ── 9. El daño se aplica correctamente ───────────────────────────────
	# Protección P0 (Alpha 1.1): el jugador nace con 7 s de protección y esta
	# suite mide daño directo; la expiramos para que T09a/T10d no dependan
	# del tiempo transcurrido.
	if player.has_method("grant_spawn_protection"):
		player.grant_spawn_protection(0.0)
	var hp0: float = health.current
	DamageSystem.apply_damage(player, 30.0, null)
	_ok("T09a_daño_al_jugador", health.current == hp0 - 30.0,
		"hp %s -> %s" % [str(hp0), str(health.current)])
	# Interfaz "Health" hijo: el daño no depende del modelo visual
	var dummy := CharacterBody3D.new()
	var dummy_health := HealthComponent.new()
	dummy_health.name = "Health"
	dummy.add_child(dummy_health)
	scene.add_child(dummy)
	_ok("T09b_daño_via_colisionador",
		DamageSystem.apply_damage(dummy, 10.0) and dummy_health.current == 90.0,
		"hp=%s" % str(dummy_health.current))
	dummy.queue_free()

	# ── 10. Los botiquines restauran salud ───────────────────────────────
	var med1: PickupInteraction = _find_medical(pickups, 0)
	var med2: PickupInteraction = _find_medical(pickups, 1)
	med1.interact(player)
	med2.interact(player)
	_ok("T10a_recoger_botiquines", int(wm.items["medical"].get("medkit", 0)) == 2,
		"count=%d" % int(wm.items["medical"].get("medkit", 0)))
	# hp está en hp0-30 (=70): usar botiquín → 100 (tope)
	var used: bool = wm.request_use_item("medkit")
	_ok("T10b_botiquin_curra", used and health.current == 100.0,
		"hp=%s count=%d" % [str(health.current), int(wm.items["medical"].get("medkit", 0))])
	_ok("T10c_no_usar_con_salud_llena", not wm.request_use_item("medkit"))
	DamageSystem.apply_damage(player, 20.0, null)
	_ok("T10d_usar_tras_dano",
		wm.request_use_item("medkit") and health.current == 100.0 and
		int(wm.items["medical"].get("medkit", 0)) == 0,
		"hp=%s count=%d" % [str(health.current), int(wm.items["medical"].get("medkit", 0))])

	# ── 11. No se duplican armas ─────────────────────────────────────────
	var owned_before: int = wm.owned.size()
	var again: bool = pistol.interact(player)  # recogida en T03, aún sin reaparecer
	_ok("T11a_pickup_ya_recogido_falla", not again and wm.owned.size() == owned_before,
		"owned=%d" % wm.owned.size())
	var dup: bool = wm.request_pickup("weapon", {"weapon_id": "pistol"})
	_ok("T11b_arma_ya_poseida_falla", not dup and wm.owned.size() == owned_before,
		"owned=%d" % wm.owned.size())
	# Reaparición controlada (configurar ANTES de recoger)
	var shotgun: PickupInteraction = _find_weapon(pickups, "shotgun")
	shotgun.respawn_seconds = 0.3
	shotgun.interact(player)
	_ok("T11c_recoger_escopeta", wm.owned.size() == owned_before + 1, "owned=%d" % wm.owned.size())
	for k in 40:
		await physics_frame
	_ok("T11d_reaparece_tras_respawn", shotgun.is_available())
	var after_respawn: bool = shotgun.interact(player)
	_ok("T11e_no_duplica_tras_respawn",
		not after_respawn and wm.owned.size() == owned_before + 1,
		"owned=%d" % wm.owned.size())

	# ── 13. El distrito y el movimiento continúan funcionando ────────────
	_ok("T13a_distrito_generado", district.get_child_count() >= 50,
		"children=%d" % district.get_child_count())
	_ok("T13b_jugador_en_suelo", player.is_on_floor(), "on_floor=%s" % str(player.is_on_floor()))
	var start_pos: Vector3 = player.global_position
	Input.action_press("move_forward")
	for k in 45:
		await physics_frame
	Input.action_release("move_forward")
	var moved: float = Vector2(player.global_position.x - start_pos.x, player.global_position.z - start_pos.z).length()
	_ok("T13c_movimiento_funciona", moved > 0.5, "desplazamiento=%.2f" % moved)
	_ok("T13d_sin_caida_al_infinito", player.global_position.y > -5.0,
		"y=%.2f" % player.global_position.y)

	# ── 14. Interfaz: E abre/cierra el inventario con datos reales ───────
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_E
	ev.pressed = true
	Input.parse_input_event(ev)
	for k in 4:
		await process_frame
	_ok("T14a_E_abre_inventario", inv.is_open() and inv.visible,
		"open=%s visible=%s" % [str(inv.is_open()), str(inv.visible)])
	Input.parse_input_event(ev)
	for k in 4:
		await process_frame
	_ok("T14b_E_cierra_inventario", not inv.is_open(), "open=%s" % str(inv.is_open()))
	_ok("T14c_inventario_datos_reales",
		int(wm.get_inventory_summary()["weapons"]) == wm.owned.size())

	# ── 15. Contrato multijugador: todo pasa por request_* (§9) ─────────
	_ok("T15_api_request_completa",
		wm.has_method("request_pickup") and wm.has_method("request_equip_weapon") and
		wm.has_method("request_fire") and wm.has_method("request_reload") and
		wm.has_method("request_use_item") and wm.has_method("request_switch_slot") and
		wm.has_method("request_unequip_weapon"))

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

func _find_weapon(pickups: Array[PickupInteraction], weapon_id: String) -> PickupInteraction:
	for p in pickups:
		if p.kind == PickupInteraction.Kind.WEAPON and str(p.payload.get("weapon_id", "")) == weapon_id:
			return p
	return null


func _find_ammo(pickups: Array[PickupInteraction], ammo_type: String) -> PickupInteraction:
	for p in pickups:
		if p.kind == PickupInteraction.Kind.AMMO and str(p.payload.get("ammo_type", "")) == ammo_type:
			return p
	return null


func _find_medical(pickups: Array[PickupInteraction], index: int) -> PickupInteraction:
	var n := 0
	for p in pickups:
		if p.kind == PickupInteraction.Kind.MEDICAL:
			if n == index:
				return p
			n += 1
	return null


## Réplica independiente de la regla de calzada (no reutiliza el código
## del spawner para que la verificación sea honesta).
func _on_street(pos: Vector3, district) -> bool:
	var block: float = district.block_size
	var street: float = district.street_width
	var cols: int = district.grid_cols
	var cell := block + street
	var total: float = cols * cell + street
	if pos.x < -street * 0.5 - 0.01 or pos.x > total - street * 0.5 + 0.01:
		return false
	if pos.z < -street * 0.5 - 0.01 or pos.z > total - street * 0.5 + 0.01:
		return false
	var tol := 0.3
	var in_block_x := false
	var in_block_z := false
	for i in cols:
		var start := street + i * cell
		var end := start + block
		if pos.x > start - tol and pos.x < end + tol:
			in_block_x = true
		if pos.z > start - tol and pos.z < end + tol:
			in_block_z = true
	return not (in_block_x and in_block_z)
