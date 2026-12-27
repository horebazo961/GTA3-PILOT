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

var data: WeaponData
var magazine: int = 0
var reloading: bool = false

var _cooldown: float = 0.0
var _reload_left: float = 0.0
var _pending_take: int = 0
var _ammo: Ammunition
var _shooter: CharacterBody3D

var _view_mesh: MeshInstance3D
var _flash: MeshInstance3D
var _flash_light: OmniLight3D
var _tracer: MeshInstance3D
var _tracer_mesh: ImmediateMesh
var _audio: AudioStreamPlayer
var _flash_left: float = 0.0
var _tracer_left: float = 0.0

func setup(p_shooter: CharacterBody3D, p_ammo: Ammunition) -> void:
	_shooter = p_shooter
	_ammo = p_ammo
	_view_mesh = MeshInstance3D.new()
	_view_mesh.position = Vector3(0.28, -0.22, -0.55)
	add_child(_view_mesh)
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
	var box := BoxMesh.new()
	box.size = p_data.model_size
	_view_mesh.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = p_data.model_color
	mat.metallic = 0.4
	mat.roughness = 0.5
	_view_mesh.material_override = mat
	_view_mesh.visible = true
	visible = true

func unequip() -> void:
	abort_reload()
	data = null
	magazine = 0
	visible = false

func abort_reload() -> void:
	if reloading:
		reloading = false
		_reload_left = 0.0
		_pending_take = 0

func is_reloading() -> bool:
	return reloading

func can_fire() -> bool:
	return data != null and not reloading and _cooldown <= 0.0 and magazine > 0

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
	var shot_dir := _apply_spread(dir, aim_factor)
	var to := from + shot_dir * data.range
	var query := PhysicsRayQueryParameters3D.create(from, to, SHOOT_MASK)
	var exclude: Array[RID] = [_shooter.get_rid()]
	query.exclude = exclude
	var space := _shooter.get_world_3d().direct_space_state
	var hit := space.intersect_ray(query)
	var result := {"ok": true, "hit": false, "damaged": false, "position": to, "magazine": magazine}
	if not hit.is_empty():
		var hit_pos: Vector3 = hit["position"]
		var collider := hit.get("collider") as Node
		result["hit"] = true
		result["position"] = hit_pos
		result["collider"] = collider
		result["damaged"] = DamageSystem.apply_damage(collider, data.damage, _shooter)
		var ikind := AudioManager.impact_kind_from_collider(collider)
		var am := _find_audio_manager()
		if am != null:
			am.play_impact(ikind, hit_pos)
		else:
			_play(ikind)
	_play_flash()
	_play_tracer(result["position"])
	_play(SfxBank.kind_for_weapon_shot(data.category if data else 0))
	fired.emit(data.weapon_id, magazine)
	return result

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

func _apply_spread(dir: Vector3, aim_factor: float) -> Vector3:
	var spread := deg_to_rad(maxf(data.spread_deg, 0.0) * aim_factor)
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
