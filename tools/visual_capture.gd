extends SceneTree
## Captura evidencia visual real de GTA3-PILOT (ventana con render Forward+).
##
## Uso (NO headless):
##   Godot_v4.8-stable_win64_console.exe --path GTA3-PILOT -s res://tools/visual_capture.gd
##
## Instancia la escena principal real, espera al bootstrap (NPC, vehiculo,
## Deathmatch), congela la IA para que las capturas sean reproducibles y
## guarda PNG + fps_log.txt en docs/reports/evidence/alpha1_1/visual_3d/
## (carpeta ignorada por Godot gracias al .gdignore de evidence/).

const OUT_REL := "docs/reports/evidence/alpha1_1/visual_3d"

var _scene: Node
var _player: CharacterBody3D
var _wm: WeaponManager
var _district: Node
var _out_dir: String
var _fps_lines: Array[String] = []
var _captures: Array[String] = []


func _initialize() -> void:
	_run()


func _wait_frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait_physics(n: int) -> void:
	for i in n:
		await physics_frame


func _capture(file_name: String, note: String = "") -> void:
	await _wait_frames(4)
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	img.save_png(_out_dir.path_join(file_name))
	var line := "%s  %dx%d  fps_instant=%.1f  %s" % [file_name, img.get_width(), img.get_height(), Engine.get_frames_per_second(), note]
	print("[visual] ", line)
	_captures.append(line)


func _measure_fps(label: String, seconds: float = 2.0) -> void:
	var frames := 0
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < int(seconds * 1000.0):
		await process_frame
		frames += 1
	var elapsed := float(Time.get_ticks_msec() - start) / 1000.0
	var fps := float(frames) / maxf(elapsed, 0.001)
	var line := "%s: %.1f fps (%d frames en %.2f s)" % [label, fps, frames, elapsed]
	print("[fps] ", line)
	_fps_lines.append(line)


func _free_cam(pos: Vector3, target: Vector3, fov: float = 60.0) -> Camera3D:
	var cam := Camera3D.new()
	cam.fov = fov
	cam.far = 400.0
	_scene.add_child(cam)
	cam.global_position = pos
	cam.look_at(target, Vector3.UP)
	cam.current = true
	return cam


func _pickups() -> Array:
	var spawner := _scene.get_node_or_null("WeaponSpawner")
	if spawner == null or not spawner.has_method("get_pickups"):
		return []
	return spawner.get_pickups()


func _find_pickup(kind: int, key: String = "", value: String = "") -> PickupInteraction:
	for p in _pickups():
		var pi := p as PickupInteraction
		if pi == null or pi.kind != kind or not pi.is_available():
			continue
		if key.is_empty() or str(pi.payload.get(key, "")) == value:
			return pi
	return null


## Camara de 3/4 junto a un pickup, mirando por el eje de la calle para no
## quedar dentro de un edificio.
func _pickup_cam(p: PickupInteraction, dist: float = 2.3, side_offset: float = 0.45) -> Camera3D:
	var pos := p.global_position
	var lx: Array[float] = _district.get_street_lines_x()
	var lz: Array[float] = _district.get_street_lines_z()
	var near_x := false
	for line in lx:
		if absf(pos.x - line) < 0.2:
			near_x = true
			break
	var near_z := false
	for line in lz:
		if absf(pos.z - line) < 0.2:
			near_z = true
			break
	var dir := Vector3(0, 0, 1)
	if near_x and not near_z:
		dir = Vector3(0, 0, 1)
	elif near_z and not near_x:
		dir = Vector3(1, 0, 0)
	else:
		dir = Vector3(0.7071, 0, 0.7071)
	var side := Vector3(-dir.z, 0, dir.x)
	var cam_pos := pos + dir * dist + side * side_offset + Vector3(0, 0.55, 0)
	var target := pos + Vector3(0, -0.08, 0)
	return _free_cam(cam_pos, target, 58.0)


func _run() -> void:
	_out_dir = ProjectSettings.globalize_path("res://").path_join(OUT_REL)
	DirAccess.make_dir_recursive_absolute(_out_dir)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)

	_scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(_scene)

	# Esperar bootstrap real (NPC, vehiculo, match).
	for i in 600:
		await process_frame
		if _scene.has_node("NpcSpawner") and get_nodes_in_group("npc").size() >= 6 and _scene.has_node("MilitaryVehicle"):
			break
	await _wait_physics(30)

	_player = _scene.get_node("Player") as CharacterBody3D
	_wm = _scene.get_node("Player/WeaponManager") as WeaponManager
	_district = _scene.get_node("District")
	var vehicle := _scene.get_node_or_null("MilitaryVehicle") as Node3D
	var npcs := get_nodes_in_group("npc")

	print("[visual] adaptador=", RenderingServer.get_video_adapter_name(), " | vendor=", RenderingServer.get_video_adapter_vendor(), " | api=", RenderingServer.get_current_rendering_method(), " | ventana=", root.size)
	print("[visual] npcs=", npcs.size(), " pickups=", _pickups().size(), " vehiculo=", vehicle != null)

	# La proteccion de aparicion evita muertes durante la sesion de capturas.
	_player.set("_spawn_protection_left", 999.0)

	# 1) Vista inicial real del jugador (primera persona, recien arrancado).
	await _capture("01_spawn_fps.png", "vista inicial del jugador en primera persona")
	await _measure_fps("spawn FPS (1280x720, Forward+)", 2.5)

	# Congelar IA de NPC para que las capturas siguientes sean reproducibles.
	for n in npcs:
		n.set_physics_process(false)

	# 2) Panoramica de la ciudad (camara libre).
	var city_cam := _free_cam(Vector3(-11.0, 29.0, -9.0), Vector3(20.0, 5.0, 18.0), 52.0)
	await _capture("02_city_overview.png", "vista aerea del distrito: edificios, calles y lineas de carril")
	await _measure_fps("panoramica ciudad", 2.5)
	city_cam.queue_free()

	# 3) Vehiculo militar (SUV CC0) parado junto al spawn.
	if vehicle != null:
		var vp := vehicle.global_position
		var vcam := _free_cam(vp + Vector3(-2.4, 1.8, -3.6), vp + Vector3(0.8, 0.85, 0.6), 52.0)
		await _capture("03_vehicle_suv.png", "vehiculo militar: SUV con acabado verde oliva")
		vcam.queue_free()

	# 4) NPC con rig humanoide articulado (dos variantes si existen).
	var shown_models := {}
	for n in npcs:
		var n3 := n as Node3D
		if n3 == null:
			continue
		var rig_model := int(n3.get("rig_model"))
		if shown_models.has(rig_model):
			continue
		shown_models[rig_model] = true
		var basis := n3.global_transform.basis
		var np := n3.global_position
		var cam_pos := np + basis.x * 0.85 + (-basis.z) * 2.5 + Vector3(0.0, 1.35, 0.0)
		var ncam := _free_cam(cam_pos, np + Vector3(0.0, 1.05, 0.0), 52.0)
		await _capture("04_npc_%d.png" % rig_model, "NPC con rig 3D articulado (modelo %d)" % rig_model)
		ncam.queue_free()
		if shown_models.size() >= 2:
			break

	# 5) Pickups de arma (pistola, rifle, escopeta).
	for wid in ["pistol", "rifle", "shotgun"]:
		var pw := _find_pickup(PickupInteraction.Kind.WEAPON, "weapon_id", wid)
		if pw == null:
			print("[visual] falta pickup de arma ", wid)
			continue
		var cam := _pickup_cam(pw, 1.9, 0.4)
		await _capture("05_pickup_weapon_%s.png" % wid, "pickup de arma %s con modelo GLB y anillo" % wid)
		cam.queue_free()

	# 6) Pickups de municion (un modelo distinto por tipo) y botiquin.
	for at in ["9mm", "556", "12ga"]:
		var pa := _find_pickup(PickupInteraction.Kind.AMMO, "ammo_type", at)
		if pa == null:
			print("[visual] falta pickup de municion ", at)
			continue
		var cam_a := _pickup_cam(pa, 1.6, 0.35)
		await _capture("06_pickup_ammo_%s.png" % at, "pickup de municion %s" % at)
		cam_a.queue_free()
	var pm := _find_pickup(PickupInteraction.Kind.MEDICAL)
	if pm != null:
		var cam_m := _pickup_cam(pm, 1.9, 0.4)
		await _capture("07_pickup_medical_medkit.png", "pickup de botiquin (healthpack CC0)")
		cam_m.queue_free()

	# 7) Viewmodels en primera persona: pistola, rifle, escopeta.
	_player.global_position = Vector3(3.4, 0.05, 3.4)
	await _wait_physics(25)
	_player.set("_yaw", -2.35)
	_player.set("_pitch", -0.05)
	_player.rotation.y = -2.35
	(_scene.get_node("Player/CameraPivot/Camera3D") as Camera3D).current = true
	for wid in ["pistol", "rifle", "shotgun"]:
		_wm.request_pickup("weapon", {"weapon_id": wid})
		# request_pickup no cambia de arma si ya habia una equipada: forzar.
		_wm.request_equip_weapon(wid)
		await _wait_frames(12)
		await _capture("08_viewmodel_%s.png" % wid, "arma %s equipada vista en primera persona" % wid)
		if wid == "rifle":
			await _measure_fps("FPS en juego con rifle equipado", 2.5)

	# 8) Tercera persona: rig del jugador visible, sin viewmodel flotante.
	_player.set("_is_fps", false)
	_player.call("_apply_perspective")
	_player.set("_pitch", -0.12)
	await _wait_physics(45)
	await _capture("09_third_person_rig.png", "tercera persona: rig del jugador y viewmodel oculto")
	await _measure_fps("tercera persona", 2.0)

	# Log de FPS.
	var info := [
		"GTA3-PILOT - Medicion de FPS en ventana real (VSync desactivado)",
		"Adaptador: %s" % RenderingServer.get_video_adapter_name(),
		"Vendor: %s" % RenderingServer.get_video_adapter_vendor(),
		"Metodo de render: %s" % RenderingServer.get_current_rendering_method(),
		"Version: %s" % Engine.get_version_info()["string"],
		"Ventana: %dx%d" % [root.size.x, root.size.y],
		"",
	] + _fps_lines + ["", "Capturas:"] + _captures
	var f := FileAccess.open(_out_dir.path_join("fps_log.txt"), FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(info) + "\n")
		f.close()
	print("[visual] evidencia en ", _out_dir)
	quit(0)
