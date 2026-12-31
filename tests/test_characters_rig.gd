extends SceneTree
## Pruebas Alpha 1.1 — Fase 1: personajes 3D articulados, esqueleto compartido
## jugador/NPC, animaciones UAL y estados visuales (idle, andar, correr, sprint,
## salto, apuntar, disparo, recarga, impacto y muerte).
##
## Ejecutar en headless:
##   Godot_v4.8-stable_win64_console.exe --headless --path . -s res://tests/test_characters_rig.gd
##
## Son pruebas funcionales/carga de recursos; la comprobacion visual en ventana
## se hace aparte y se documenta en el informe.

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


func _count_meshes(node: Node) -> int:
	var n := 0
	for c in node.find_children("*", "MeshInstance3D", true, false):
		n += 1
	return n


func _run() -> void:
	# ── 1. Modelos glTF fusionados: esqueleto, mallas y PBR ──────────────
	var required_bones := ["root", "pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head", "hand_l", "hand_r", "foot_l", "foot_r", "thigh_l", "calf_l"]
	for model_id in [CharacterRig.Model.RANGER_MALE, CharacterRig.Model.PEASANT_MALE, CharacterRig.Model.PEASANT_FEMALE]:
		var path: String = CharacterRig.MODEL_PATHS[model_id]
		var ps := load(path) as PackedScene
		var detail := ""
		var ok := ps != null
		var bones_ok := false
		var mesh_count := 0
		var vertex_count := 0
		var albedo_tex := 0
		var normal_tex := 0
		var pbr_mats := 0
		var capsule_visual := false
		var skel_bones := 0
		if ps != null:
			var inst := ps.instantiate()
			var skel := inst.find_child("Skeleton3D", true, false) as Skeleton3D
			if skel != null:
				skel_bones = skel.get_bone_count()
				bones_ok = skel_bones >= 15
				for bn in required_bones:
					if skel.find_bone(bn) < 0:
						bones_ok = false
						detail += " falta_hueso=%s" % bn
				for c in skel.get_children():
					if not (c is MeshInstance3D):
						continue
					var mi := c as MeshInstance3D
					mesh_count += 1
					if mi.mesh is CapsuleMesh or mi.mesh is SphereMesh:
						capsule_visual = true
					var surf_n: int = mi.mesh.get_surface_count() if mi.mesh != null else 0
					for s in surf_n:
						var arrays := mi.mesh.surface_get_arrays(s)
						if arrays.size() > Mesh.ARRAY_VERTEX and arrays[Mesh.ARRAY_VERTEX] != null:
							vertex_count += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
						var mat := mi.get_active_material(s)
						if mat is BaseMaterial3D:
							var bm := mat as BaseMaterial3D
							if bm.albedo_texture != null:
								albedo_tex += 1
							if bm.normal_enabled and bm.normal_texture != null:
								normal_tex += 1
							if bm.albedo_texture != null and bm.normal_enabled and bm.normal_texture != null:
								pbr_mats += 1
			inst.free()
		else:
			detail = "no carga %s" % path
		var label: String = path.get_file().get_basename()
		_ok("T01_gltf_carga_%s" % label, ok, detail)
		_ok("T02_esqueleto_humanoide_%s" % label, bones_ok and skel_bones == 65,
			"huesos=%d%s" % [skel_bones, detail])
		_ok("T03_mallas_articuladas_%s" % label,
			mesh_count >= 8 and vertex_count >= 4000 and not capsule_visual,
			"mallas=%d verts=%d capsula=%s" % [mesh_count, vertex_count, str(capsule_visual)])
		_ok("T04_materiales_pbr_%s" % label,
			albedo_tex >= 6 and normal_tex >= 5 and pbr_mats >= 5,
			"superficies=%d albedo=%d normal=%d pbr=%d" % [mesh_count, albedo_tex, normal_tex, pbr_mats])

	# ── 2. Banco de animaciones UAL ──────────────────────────────────────
	var ual := load(CharacterRig.UAL_PATH) as PackedScene
	var ual_anim_ok := false
	var ual_details := "no carga UAL"
	if ual != null:
		var ual_inst := ual.instantiate()
		var ap := ual_inst.get_node_or_null("AnimationPlayer") as AnimationPlayer
		if ap != null:
			var missing_anims: Array[String] = []
			for a in CharacterRig.REQUIRED_ANIMS:
				if not ap.has_animation(a):
					missing_anims.append(a)
			var bad_paths := 0
			var bad_loops := 0
			var loop_required := ["Idle", "Walk", "Jog_Fwd", "Sprint", "Crouch_Idle", "Crouch_Fwd", "Pistol_Idle", "Driving"]
			var non_loop_required := ["Pistol_Shoot", "Pistol_Reload", "Death01", "Jump_Land", "Hit_Chest", "Hit_Head"]
			var root_motion_ok := true
			for a in ap.get_animation_list():
				var an := ap.get_animation(a)
				for t in an.get_track_count():
					if not str(an.track_get_path(t)).begins_with("Armature/Skeleton3D:"):
						bad_paths += 1
				if a in loop_required and an.loop_mode != Animation.LOOP_LINEAR:
					bad_loops += 1
				if a in non_loop_required and an.loop_mode != Animation.LOOP_NONE:
					bad_loops += 1
			for a in ["Idle", "Walk", "Jog_Fwd", "Sprint", "Jump"]:
				if ap.has_animation(a):
					var an := ap.get_animation(a)
					for t in an.get_track_count():
						if an.track_get_type(t) == Animation.TYPE_POSITION_3D and str(an.track_get_path(t)).ends_with(":pelvis"):
							var mn := Vector3(INF, INF, INF)
							var mx := Vector3(-INF, -INF, -INF)
							for k in an.track_get_key_count(t):
								var v: Vector3 = an.track_get_key_value(t, k)
								mn = mn.min(v)
								mx = mx.max(v)
							if (mx - mn).length() > 0.6:
								root_motion_ok = false
			ual_details = "anims=%d faltan=%s pistas_malas=%d loops_malos=%d inplace=%s" % [
				ap.get_animation_list().size(), str(missing_anims), bad_paths, bad_loops, str(root_motion_ok)]
			ual_anim_ok = ap.get_animation_list().size() >= 43 and missing_anims.is_empty() and bad_paths == 0 and bad_loops == 0 and root_motion_ok
		ual_inst.free()
	_ok("T05_banco_ual_completo_e_inplace", ual_anim_ok, ual_details)

	# ── 3. CharacterRig aislado: maquina de estados ──────────────────────
	var rig := CharacterRig.new()
	rig.model = CharacterRig.Model.PEASANT_FEMALE
	root.add_child(rig)
	await process_frame
	_ok("T06_rig_aislado_construido",
		rig.get_skeleton() != null and rig.get_skeleton().get_bone_count() == 65 and rig.get_animation_player() != null and rig.get_current_animation() == "Idle",
		"skel=%s anim=%s" % [str(rig.get_skeleton() != null), rig.get_current_animation()])

	rig.set_aiming(false)
	rig.set_locomotion(Vector3(0, 0, 3.0), false)
	var walk_ok := rig.get_current_animation() == "Walk"
	rig.set_locomotion(Vector3(0, 0, 8.0), true)
	var sprint_ok := rig.get_current_animation() == "Sprint"
	rig.set_locomotion(Vector3(0, 0, 4.8), false)
	var jog_ok := rig.get_current_animation() == "Jog_Fwd"
	rig.set_aiming(true)
	rig.set_locomotion(Vector3.ZERO, false)
	var aim_idle_ok := rig.get_current_animation() == "Pistol_Idle"
	_ok("T07_rig_locomocion_y_apuntado", walk_ok and sprint_ok and jog_ok and aim_idle_ok,
		"walk=%s jog=%s sprint=%s aim=%s" % [str(walk_ok), str(jog_ok), str(sprint_ok), str(aim_idle_ok)])

	rig.set_aiming(false)
	rig.set_locomotion(Vector3.ZERO, false)
	rig.play_shoot()
	var shoot_on := rig.get_current_animation() == "Pistol_Shoot" and rig.is_override_active()
	rig._process(0.4)
	var shoot_off := not rig.is_override_active() and rig.get_current_animation() == "Idle"
	_ok("T08_rig_disparo_y_retorno", shoot_on and shoot_off, "on=%s off=%s anim=%s" % [str(shoot_on), str(shoot_off), rig.get_current_animation()])

	rig.play_reload(1.4)
	var reload_anim := rig.get_animation_player().get_animation("Pistol_Reload")
	var reload_fit_ok := rig.get_current_animation() == "Pistol_Reload" and rig.is_override_active() and is_equal_approx(rig.get_animation_player().speed_scale, reload_anim.length / 1.4)
	rig._process(1.5)
	var reload_back := not rig.is_override_active() and rig.get_current_animation() == "Idle"
	_ok("T09_rig_recarga_ajustada_al_tiempo_del_arma", reload_fit_ok and reload_back,
		"ok=%s back=%s speed=%.2f" % [str(reload_fit_ok), str(reload_back), rig.get_animation_player().speed_scale])

	rig.play_hit()
	var hit_ok := rig.get_current_animation() == "Hit_Chest" and rig.is_override_active()
	rig._process(0.5)
	var hit_back := not rig.is_override_active()
	_ok("T10_rig_reaccion_impacto", hit_ok and hit_back, "hit=%s back=%s" % [str(hit_ok), str(hit_back)])

	rig.play_jump()
	var in_air := rig.get_current_animation() == "Jump"
	rig.set_locomotion(Vector3(0, 0, 4.0), false)
	var jump_persists := rig.get_current_animation() == "Jump"
	rig.play_land()
	var landing := rig.get_current_animation() == "Jump_Land" and rig.is_override_active()
	rig._process(0.4)
	var landed_back := rig.get_current_animation() == "Idle"
	_ok("T11_rig_salto_y_aterrizaje", in_air and jump_persists and landing and landed_back,
		"aire=%s persiste=%s aterriza=%s vuelve=%s" % [str(in_air), str(jump_persists), str(landing), str(landed_back)])

	rig.play_death()
	var dead_ok := rig.is_dead() and rig.get_current_animation() == "Death01"
	rig.set_locomotion(Vector3(0, 0, 8.0), true)
	rig.play_shoot()
	var dead_sticks := rig.get_current_animation() == "Death01"
	rig.reset_state()
	var reset_ok := not rig.is_dead() and rig.get_current_animation() == "Idle"
	_ok("T12_rig_muerte_persistente_y_reset", dead_ok and dead_sticks and reset_ok,
		"muerto=%s persiste=%s reset=%s anim=%s" % [str(dead_ok), str(dead_sticks), str(reset_ok), rig.get_current_animation()])
	rig.queue_free()
	await process_frame

	# ── 4. Escena principal: jugador ─────────────────────────────────────
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in 240:
		await process_frame
		if scene.has_node("NpcSpawner") and get_nodes_in_group("npc").size() >= 6:
			break
	await _wait_physics(6)
	for n in get_nodes_in_group("npc"):
		n.set_physics_process(false)
	var player: CharacterBody3D = scene.get_node("Player")
	var health: HealthComponent = scene.get_node("Player/Health")
	health.reset_to_full()
	var wm: WeaponManager = scene.get_node("Player/WeaponManager")
	var mesh_root: Node3D = scene.get_node("Player/Mesh")
	var player_rig := mesh_root.get_node_or_null("CharacterRig") as CharacterRig
	_ok("T13_jugador_tiene_rig_bajo_Mesh",
		player_rig != null and player_rig.model == CharacterRig.Model.RANGER_MALE and player_rig.get_skeleton() != null and player_rig.get_skeleton().get_bone_count() == 65,
		"rig=%s" % str(player_rig))
	_ok("T14_contratos_de_nodos_conservados",
		scene.get_node_or_null("Player/CameraPivot/Camera3D") != null and scene.get_node_or_null("Player/Collision") != null and scene.get_node_or_null("Player/WeaponManager") != null and scene.get_node_or_null("Player/Health") != null and scene.get_node_or_null("HUD/InventoryUI") != null and mesh_root is Node3D,
		"nodos base presentes")

	var fps_hidden: bool = player._is_fps and not mesh_root.visible
	player._is_fps = false
	player._apply_perspective()
	await process_frame
	var tps_visible := mesh_root.visible and _count_meshes(player_rig) >= 8
	var tps_cam_behind: bool = player.camera.global_position.distance_to(player.global_position) > 1.5
	player._is_fps = true
	player._apply_perspective()
	var fps_again_hidden := not mesh_root.visible
	_ok("T15_perspectiva_FPS_oculta_y_TPS_muestra_personaje", fps_hidden and tps_visible and tps_cam_behind and fps_again_hidden,
		"fps_oculto=%s tps_visible=%s cam=%s fps2=%s" % [str(fps_hidden), str(tps_visible), str(tps_cam_behind), str(fps_again_hidden)])

	# Reaccion a impacto en jugador (TPS) + salud como fuente de verdad.
	player.grant_spawn_protection(0.0)
	var hp0 := health.current
	DamageSystem.apply_damage(player, 5.0, null)
	var player_hit_ok := health.current < hp0 and player_rig.get_current_animation() == "Hit_Chest" and player_rig.is_override_active()
	health.reset_to_full()
	player_rig._process(0.5)
	_ok("T16_jugador_reacciona_a_dano", player_hit_ok,
		"hp=%s->%s anim=%s" % [str(hp0), str(health.current), player_rig.get_current_animation()])

	# Disparo y recarga reales del jugador reflejados en el rig.
	var picked: bool = wm.request_pickup("weapon", {"weapon_id": "pistol"})
	var got_ammo: bool = wm.request_pickup("ammo", {"ammo_type": "9mm", "amount": 24})
	player._is_fps = false
	player._apply_perspective()
	await _wait_physics(1)
	player._handle_shoot()
	var shot_anim := player_rig.get_current_animation()
	var shot_ok := picked and wm.get_magazine() == 11 and shot_anim == "Pistol_Shoot" and player_rig.is_override_active()
	_ok("T17_jugador_dispara_y_rig_reproduce_disparo", shot_ok,
		"picked=%s mag=%d anim=%s override=%s" % [str(picked), wm.get_magazine(), shot_anim, str(player_rig.is_override_active())])
	var ev := InputEventAction.new()
	ev.action = "reload"
	ev.pressed = true
	player._unhandled_input(ev)
	var reload_ok := got_ammo and player_rig.get_current_animation() == "Pistol_Reload" and player_rig.is_override_active()
	_ok("T18_jugador_recarga_y_rig_reproduce_recarga", reload_ok,
		"ammo=%s anim=%s override=%s" % [str(got_ammo), player_rig.get_current_animation(), str(player_rig.is_override_active())])
	player_rig._process(2.0)
	player._is_fps = true
	player._apply_perspective()

	# ── 5. NPC: rigs, animaciones y muerte ───────────────────────────────
	var npcs: Array = []
	for n in get_nodes_in_group("npc"):
		npcs.append(n)
	var npc_rigs_ok := npcs.size() >= 6
	var npc_models := {}
	var npc_capsule_visual := false
	var npc_details := ""
	for n in npcs:
		var r := n.get_node_or_null("CharacterRig") as CharacterRig
		if r == null or r.get_skeleton() == null or r.get_skeleton().get_bone_count() != 65:
			npc_rigs_ok = false
			npc_details += " sin_rig=%s" % str(n.name)
			continue
		npc_models[r.model] = true
		for c in n.get_children():
			if c is MeshInstance3D:
				npc_capsule_visual = true
	_ok("T19_npc_con_rig_articulado_sin_capsula_visual",
		npc_rigs_ok and npc_models.has(CharacterRig.Model.PEASANT_MALE) and npc_models.has(CharacterRig.Model.PEASANT_FEMALE) and not npc_capsule_visual,
		"npcs=%d modelos=%s capsula=%s%s" % [npcs.size(), str(npc_models.keys()), str(npc_capsule_visual), npc_details])

	var npc: NpcController = null
	for n in npcs:
		if is_instance_valid(n) and (n as NpcController).state != NpcController.State.DEAD:
			npc = n as NpcController
			break
	if npc != null:
		var nrig := npc.get_node("CharacterRig") as CharacterRig
		nrig.set_aiming(false)
		nrig.set_locomotion(Vector3(0, 0, 4.6), true)
		var chase_anim := nrig.get_current_animation()
		nrig.set_locomotion(Vector3(0, 0, 2.8), false)
		var patrol_anim := nrig.get_current_animation()
		nrig.set_aiming(true)
		nrig.set_locomotion(Vector3.ZERO, false)
		var attack_anim := nrig.get_current_animation()
		_ok("T20_npc_animaciones_patrulla_persecucion_apuntado",
			patrol_anim == "Walk" and chase_anim == "Jog_Fwd" and attack_anim == "Pistol_Idle",
			"walk=%s jog=%s aim=%s" % [patrol_anim, chase_anim, attack_anim])

		var npc_health: HealthComponent = npc.get_node("Health") as HealthComponent
		npc_health.reset_to_full()
		DamageSystem.apply_damage(npc, 5.0, player)
		var npc_hit_ok := nrig.get_current_animation() == "Hit_Chest" and nrig.is_override_active()
		nrig._process(0.5)
		_ok("T21_npc_reacciona_a_impacto", npc_hit_ok,
			"anim=%s override=%s" % [nrig.get_current_animation(), str(nrig.is_override_active())])

		npc.set_physics_process(false)
		npc._cooldown = 0.0
		npc._mag = NpcController.MAG_SIZE
		npc._fire_at_player()
		var fire_on := nrig.get_current_animation() == "Pistol_Shoot" and nrig.is_override_active() and npc._mag == NpcController.MAG_SIZE - 1
		nrig._process(0.5)
		_ok("T22_npc_dispara_y_rig_reproduce_disparo", fire_on,
			"anim=%s override=%s mag=%d" % [nrig.get_current_animation(), str(nrig.is_override_active()), npc._mag])

		# Muerte real del NPC -> Death01 persistente; el spawner crea relevo con rig.
		var spawner: NpcSpawner = scene.get_node("NpcSpawner") as NpcSpawner
		var respawn_name := "NPC_respawn_%d" % (spawner._spawn_counter + 1)
		DamageSystem.apply_damage(npc, 999.0, player)
		var death_ok := npc.state == NpcController.State.DEAD and nrig.is_dead() and nrig.get_current_animation() == "Death01"
		await _wait_process(6)
		var respawn_node := spawner.get_node_or_null(respawn_name)
		var respawn_rig: CharacterRig = null
		if respawn_node != null:
			respawn_rig = respawn_node.get_node_or_null("CharacterRig") as CharacterRig
			respawn_node.set_physics_process(false)
		_ok("T23_npc_muerte_animada_y_respawn_con_rig",
			death_ok and respawn_rig != null and respawn_rig.get_skeleton() != null,
			"death=%s anim=%s respawn=%s rig=%s" % [str(death_ok), nrig.get_current_animation(), respawn_name, str(respawn_rig)])
	else:
		_ok("T20_npc_animaciones_patrulla_persecucion_apuntado", false, "sin NPC")
		_ok("T21_npc_reacciona_a_impacto", false, "sin NPC")
		_ok("T22_npc_dispara_y_rig_reproduce_disparo", false, "sin NPC")
		_ok("T23_npc_muerte_animada_y_respawn_con_rig", false, "sin NPC")

	# ── resumen ──────────────────────────────────────────────────────────
	print("")
	print("RESULTADO: %d/%d pruebas correctas" % [_passes, _passes + _fails.size()])
	if _fails.is_empty():
		print("TODAS LAS PRUEBAS OK")
	else:
		print("FALLARON: %s" % ", ".join(_fails))
	quit(0 if _fails.is_empty() else 1)
