class_name WeaponBase
extends Node3D

signal fired(weapon_id: String, magazine: int)
signal blocked(reason: String)
signal reload_started(weapon_id: String, reload_time: float)
signal reload_finished(weapon_id: String, magazine: int)

## Capas que detienen un disparo: 1 = mundo/edificios, 4 = vehículos, 8 = NPC.
const SHOOT_MASK := 1 | 4 | 8
const FLASH_TIME := 0.05
const TRACER_TIME := 0.05
## El cañón del viewmodel apunta exactamente al frente de cámara (-Z).
const VIEWMODEL_YAW_GLB := 90.0
const ADS_BORE_Y := -0.02
const POSE_BLEND_SPEED := 16.0

var data: WeaponData
var magazine: int = 0
var reloading: bool = false

var _cooldown: float = 0.0
var _reload_left: float = 0.0
var _pending_take: int = 0
var _ammo: Ammunition
var _shooter: CharacterBody3D
var _bloom: float = 0.0
var _aiming: bool = false

var _view_holder: Node3D
var _view_model: Node3D
var _viewmodel_visible: bool = true
var _flash: MeshInstance3D
var _flash_light: OmniLight3D
var _tracer: MeshInstance3D
var _tracer_mesh: ImmediateMesh
var _audio: AudioStreamPlayer
var _flash_left: float = 0.0
var _tracer_left: float = 0.0
var _hip_pos: Vector3 = Vector3(0.22, -0.18, -0.36)
var _ads_pos: Vector3 = Vector3(0.0, -0.12, -0.32)
var _muzzle_in_holder: Vector3 = Vector3(0.0, 0.02, -0.5)

func setup(p_shooter: CharacterBody3D, p_ammo: Ammunition) -> void:
	_shooter = p_shooter
	_ammo = p_ammo
	_view_holder = Node3D.new()
	_view_holder.name = "Viewmodel"
	_view_holder.position = _hip_pos
	add_child(_view_holder)
	_flash = MeshInstance3D.new()
	var flash_mesh := SphereMesh.new()
	flash_mesh.radius = 0.05
	flash_mesh.height = 0.1
	flash_mesh.radial_segments = 8
	flash_mesh.rings = 4
	_flash.mesh = flash_mesh
	var flash_mat := StandardMaterial3D.new()
	flash_mat.albedo_color = Color(1.0, 0.85, 0.4)
	flash_mat.emission_enabled = true
	flash_mat.emission = Color(1.0, 0.8, 0.3)
	flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash.material_override = flash_mat
	_flash.position = Vector3(0.28, -0.2, -0.9)
	_flash.visible = false
	add_child(_flash)
	_flash_light = OmniLight3D.new()
	_flash_light.light_color = Color(1.0, 0.8, 0.4)
	_flash_light.light_energy = 2.5
	_flash_light.omni_range = 4.0
	_flash_light.visible = false
	add_child(_flash_light)
	_flash_light.position = _flash.position
	_tracer_mesh = ImmediateMesh.new()
	_tracer = MeshInstance3D.new()
	_tracer.mesh = _tracer_mesh
	var tracer_mat := StandardMaterial3D.new()
	tracer_mat.albedo_color = Color(1.0, 0.9, 0.5)
	tracer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tracer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tracer_mat.albedo_color.a = 0.7
	_tracer.material_override = tracer_mat
	_tracer.visible = false
	add_child(_tracer)
	_tracer.top_level = true
	_audio = AudioStreamPlayer.new()
	_audio.volume_db = -4.0
	add_child(_audio)
	visible = false

func equip(p_data: WeaponData, p_magazine: int) -> void:
	abort_reload()
	data = p_data
	magazine = p_magazine
	# Al recoger/equipar, el arma debe estar lista para disparar ya: sin
	# cooldown heredado de otra arma ni bloom residual.
	_cooldown = 0.0
	_bloom = 0.0
	_build_viewmodel(p_data)
	_view_holder.visible = _viewmodel_visible
	visible = true

func unequip() -> void:
	abort_reload()
	data = null
	magazine = 0
	_cooldown = 0.0
	_bloom = 0.0
	visible = false

## Oculta el viewmodel en tercera persona (el rig no lo sostiene en la mano).
func set_viewmodel_visible(show_model: bool) -> void:
	_viewmodel_visible = show_model
	if _view_holder != null:
		_view_holder.visible = show_model and data != null

## Alinea el arma en posición de apuntar (ADS) o de cadera.
func set_aiming(aiming: bool) -> void:
	_aiming = aiming

func is_aiming() -> bool:
	return _aiming

func _build_viewmodel(p_data: WeaponData) -> void:
	for c in _view_holder.get_children():
		# remove_child inmediato: queue_free por sí solo deja el arma anterior
		# visible un frame y se solapa con la nueva al cambiar de slot.
		_view_holder.remove_child(c)
		c.queue_free()
	_view_model = null
	var path := str(VisualAssets.WEAPON_MODEL_PATHS.get(p_data.visual_id(), ""))
	var model := VisualAssets.instantiate(path) if not path.is_empty() else null
	var hip := _hip_offset_for_category(p_data.category)
	if model == null:
		# Respaldo mínimo si faltara el GLB (los assets van versionados).
		var fallback := MeshInstance3D.new()
		var box_mesh := BoxMesh.new()
		box_mesh.size = p_data.model_size
		fallback.mesh = box_mesh
		var mat := StandardMaterial3D.new()
		mat.albedo_color = p_data.model_color
		fallback.material_override = mat
		_view_holder.add_child(fallback)
		_view_model = fallback
		_configure_viewmodel_pose(hip, Vector3(0.0, 0.02, -p_data.model_size.z * 0.55), 0.0)
		return
	VisualAssets.apply_weapon_finish(model)
	var box := VisualAssets.local_aabb(model)
	var length := maxf(box.size.x, 0.01)
	# Longitud aparente en primera persona (los viewmodels FPS suelen
	# exagerar el tamaño para que el arma se lea bien en pantalla).
	var target_len := 0.62
	match p_data.category:
		WeaponData.Category.PISTOL:
			target_len = 0.28
		WeaponData.Category.RIFLE:
			target_len = 0.66
		WeaponData.Category.SHOTGUN:
			target_len = 0.62
	var s := target_len / length
	model.scale = Vector3.ONE * s
	_view_holder.add_child(model)
	_view_model = model
	# Los GLB de Quaternius apuntan el cañón hacia +X. rotation.y = +90 lleva
	# +X a -Z (adelante) sin desviar el cañón respecto al centro de pantalla.
	var muzzle_x := maxf(box.end.x, 0.0) * s
	var muzzle_y := (box.position.y + box.size.y * 0.6) * s
	_configure_viewmodel_pose(hip, Vector3(muzzle_x, muzzle_y, 0.0), VIEWMODEL_YAW_GLB)

func _hip_offset_for_category(category: int) -> Vector3:
	match category:
		WeaponData.Category.PISTOL:
			return Vector3(0.22, -0.17, -0.36)
		WeaponData.Category.RIFLE:
			return Vector3(0.21, -0.19, -0.36)
		WeaponData.Category.SHOTGUN:
			return Vector3(0.22, -0.195, -0.36)
	return _hip_pos

## Calcula la pose de cadera y la de ADS. En ADS el punto de la boca del
## cañón se coloca sobre el eje de cámara (x=0, y=ADS_BORE_Y) para que el
## arma y la mirilla queden alineadas al apuntar.
func _configure_viewmodel_pose(hip: Vector3, muzzle_in_holder: Vector3, yaw_deg: float) -> void:
	_hip_pos = hip
	_muzzle_in_holder = muzzle_in_holder
	_view_holder.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	var basis := _view_holder.transform.basis
	var rotated_muzzle := basis * muzzle_in_holder
	_ads_pos = Vector3(-rotated_muzzle.x, ADS_BORE_Y - rotated_muzzle.y, hip.z + 0.04)
	_view_holder.position = _ads_pos if _aiming else _hip_pos
	_update_muzzle_markers()

func _current_muzzle_local() -> Vector3:
	if _view_holder == null:
		return _flash.position
	return _view_holder.position + _view_holder.transform.basis * _muzzle_in_holder

func _update_muzzle_markers() -> void:
	if _flash == null or _flash_light == null or _view_holder == null:
		return
	var muzzle := _current_muzzle_local()
	_flash.position = muzzle
	_flash_light.position = muzzle

func abort_reload() -> void:
	if reloading:
		reloading = false
		_reload_left = 0.0
		_pending_take = 0

func is_reloading() -> bool:
	return reloading

func can_fire() -> bool:
	return data != null and not reloading and _cooldown <= 0.0 and magazine > 0

## Dispersión efectiva en grados (incluye ADS/movimiento y bloom).
func get_effective_spread(aim_factor: float = 1.0) -> float:
	if data == null:
		return 0.0
	return maxf(data.spread_deg, 0.0) * maxf(aim_factor, 0.0) * (1.0 + clampf(_bloom, 0.0, data.bloom_max))

func get_bloom() -> float:
	return _bloom

func try_fire(from: Vector3, dir: Vector3, aim_factor: float = 1.0) -> Dictionary:
	if data == null:
		return {"ok": false, "reason": "unarmed"}
	if reloading:
		blocked.emit("reloading")
		return {"ok": false, "reason": "reloading"}
	if magazine <= 0:
		blocked.emit("empty")
		_play("dry_fire")
		return {"ok": false, "reason": "empty"}
	if _cooldown > 0.0:
		return {"ok": false, "reason": "cadence"}
	magazine -= 1
	_cooldown = 1.0 / maxf(data.fire_rate, 0.01)
	var pellet_count := maxi(data.pellets, 1)
	var central_to := from + dir.normalized() * data.range
	var result := {
		"ok": true,
		"hit": false,
		"damaged": false,
		"position": central_to,
		"magazine": magazine,
		"pellets": pellet_count,
		"hits": 0,
	}
	var space := _shooter.get_world_3d().direct_space_state
	var exclude: Array[RID] = [_shooter.get_rid()]
	var nearest_dist := INF
	var impact_collider: Node = null
	var colliders: Array[Node] = []
	for _i in pellet_count:
		var shot_dir := _apply_spread(dir, aim_factor)
		var to := from + shot_dir * data.range
		var query := PhysicsRayQueryParameters3D.create(from, to, SHOOT_MASK)
		query.exclude = exclude
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			continue
		var hit_pos: Vector3 = hit["position"]
		var collider := hit.get("collider") as Node
		result["hit"] = true
		result["hits"] = int(result["hits"]) + 1
		if collider != null and not colliders.has(collider):
			colliders.append(collider)
		var shot_dist := from.distance_to(hit_pos)
		var pellet_damage := data.damage_at_distance(shot_dist)
		if DamageSystem.apply_damage(collider, pellet_damage, _shooter):
			result["damaged"] = true
		if shot_dist < nearest_dist:
			nearest_dist = shot_dist
			result["position"] = hit_pos
			result["collider"] = collider
			impact_collider = collider
	if not colliders.is_empty():
		result["colliders"] = colliders
	if impact_collider != null:
		var ikind := AudioManager.impact_kind_from_collider(impact_collider)
		var am := _find_audio_manager()
		if am != null:
			am.play_impact(ikind, result["position"])
		else:
			_play(ikind)
	_bloom = minf(_bloom + maxf(data.bloom_per_shot, 0.0), maxf(data.bloom_max, 0.0))
	_play_flash()
	_play_tracer(result["position"])
	_play(SfxBank.kind_for_weapon_shot(data.category if data else 0))
	_alert_nearby_npcs()
	fired.emit(data.weapon_id, magazine)
	return result

## Los disparos son ruido: los NPC dentro del radio investigan o persiguen.
func _alert_nearby_npcs() -> void:
	if data == null or _shooter == null:
		return
	var tree := get_tree()
	if tree == null:
		return
	var origin := _shooter.global_position
	for n in tree.get_nodes_in_group("npc"):
		if n.has_method("hear_gunshot"):
			n.hear_gunshot(origin, data.noise_radius, _shooter)

func start_reload() -> bool:
	if data == null or reloading:
		return false
	if magazine >= data.magazine_size:
		return false
	var need := data.magazine_size - magazine
	var take := mini(need, _ammo.reserve_of(data.ammo_type))
	if take <= 0:
		blocked.emit("no_ammo")
		return false
	_pending_take = take
	reloading = true
	_reload_left = data.reload_time
	_play(SfxBank.kind_for_weapon_reload(data.category if data else 0))
	reload_started.emit(data.weapon_id, data.reload_time)
	return true

func _physics_process(delta: float) -> void:
	if _cooldown > 0.0:
		_cooldown = maxf(_cooldown - delta, 0.0)
	if data != null and _bloom > 0.0:
		_bloom = maxf(_bloom - maxf(data.bloom_recovery, 0.0) * delta, 0.0)
	if reloading:
		_reload_left -= delta
		if _reload_left <= 0.0:
			reloading = false
			if _ammo.consume(data.ammo_type, _pending_take):
				magazine += _pending_take
			_pending_take = 0
			reload_finished.emit(data.weapon_id, magazine)
	if _flash_left > 0.0:
		_flash_left -= delta
		if _flash_left <= 0.0:
			_flash.visible = false
			_flash_light.visible = false
	if _tracer_left > 0.0:
		_tracer_left -= delta
		if _tracer_left <= 0.0:
			_tracer.visible = false
	if _view_holder != null and data != null:
		var target := _ads_pos if _aiming else _hip_pos
		_view_holder.position = _view_holder.position.lerp(target, clampf(POSE_BLEND_SPEED * delta, 0.0, 1.0))
		_update_muzzle_markers()

func _apply_spread(dir: Vector3, aim_factor: float) -> Vector3:
	var spread := deg_to_rad(get_effective_spread(aim_factor))
	if spread <= 0.0001:
		return dir.normalized()
	var f := dir.normalized()
	var right := f.cross(Vector3.UP)
	if right.length_squared() < 0.0001:
		right = f.cross(Vector3.RIGHT)
	right = right.normalized()
	var up := right.cross(f).normalized()
	var half := tan(spread)
	return (f + right * randf_range(-half, half) + up * randf_range(-half, half)).normalized()

func _play_flash() -> void:
	_update_muzzle_markers()
	_flash.visible = true
	_flash_light.visible = true
	_flash_left = FLASH_TIME

func _play_tracer(to_pos: Vector3) -> void:
	_tracer_mesh.clear_surfaces()
	_tracer_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	_tracer_mesh.surface_add_vertex(_flash.global_position)
	_tracer_mesh.surface_add_vertex(to_pos)
	_tracer_mesh.surface_end()
	_tracer.visible = true
	_tracer_left = TRACER_TIME

func _play(kind: String) -> void:
	var am := _find_audio_manager()
	if am != null:
		var pos := global_position
		if kind.begins_with("impact_"):
			am.play_impact(kind, pos)
		elif kind.begins_with("shot") or kind.begins_with("reload") or kind == "dry_fire" or kind == "dry":
			am.play_weapon(kind, pos)
		else:
			am.play_ui(kind)
		return
	_audio.stream = SfxBank.get_stream_variant(kind)
	_audio.pitch_scale = randf_range(0.97, 1.03)
	_audio.play()

func _find_audio_manager() -> Node:
	var tree := get_tree()
	if tree == null:
		return null
	var am := tree.root.get_node_or_null("AudioManager")
	if am != null:
		return am
	am = tree.root.get_node_or_null("Main/AudioManager")
	if am != null:
		return am
	var scene := tree.current_scene
	if scene != null:
		am = scene.get_node_or_null("AudioManager")
		if am != null:
			return am
	return null
