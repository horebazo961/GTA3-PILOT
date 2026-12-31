class_name CharacterRig
extends Node3D
## Rig humanoide 3D compartido por jugador y NPC (Alpha 1.1, Fase 1).
##
## Modelos: personajes Quaternius CC0 fusionados (cabeza + outfit Legacy + pelo)
## con esqueleto humanoide de 65 huesos y materiales PBR. Animaciones: Universal
## Animation Library (UAL1) CC0, 43 clips in-place montados sobre el mismo
## esqueleto (Armature/Skeleton3D). La logica de juego (salud, armas, IA) no vive
## aqui: este nodo solo representa visualmente el estado que le indican.

enum Model { RANGER_MALE, PEASANT_MALE, PEASANT_FEMALE }

const MODEL_PATHS: Array[String] = [
	"res://assets/characters/quaternius/characters/survivor_male_ranger.gltf",
	"res://assets/characters/quaternius/characters/bandit_male_peasant.gltf",
	"res://assets/characters/quaternius/characters/bandit_female_peasant.gltf",
]
const UAL_PATH := "res://assets/animations/quaternius/UAL1_Standard.glb"

const A_IDLE := "Idle"
const A_WALK := "Walk"
const A_JOG := "Jog_Fwd"
const A_SPRINT := "Sprint"
const A_JUMP := "Jump"
const A_JUMP_LAND := "Jump_Land"
const A_PISTOL_IDLE := "Pistol_Idle"
const A_AIM_NEUTRAL := "Pistol_Aim_Neutral"
const A_SHOOT := "Pistol_Shoot"
const A_RELOAD := "Pistol_Reload"
const A_HIT := "Hit_Chest"
const A_DEATH := "Death01"

## Animaciones minimas que el rig exige del banco UAL (usado tambien por tests).
const REQUIRED_ANIMS: Array[String] = [
	"Idle", "Walk", "Jog_Fwd", "Sprint", "Jump", "Jump_Start", "Jump_Land",
	"Crouch_Idle", "Crouch_Fwd", "Pistol_Idle", "Pistol_Aim_Neutral",
	"Pistol_Shoot", "Pistol_Reload", "Hit_Chest", "Hit_Head", "Death01",
	"Driving", "Interact", "PickUp_Table", "Roll",
]

const HAIR_TINT := Color(0.36, 0.25, 0.18)

## Cache estatica de librerias UAL: el GLB se instancia una sola vez aunque se
## creen 7+ rigs (jugador + NPC). Las librerias son recursos compartidos.
static var _ual_cache: Array = []

var model: int = Model.RANGER_MALE

var _model_root: Node3D
var _skeleton: Skeleton3D
var _anim: AnimationPlayer
var _dead: bool = false
var _airborne: bool = false
var _aiming: bool = false
var _desired_loop: String = A_IDLE
var _loop_speed: float = 1.0
var _override: String = ""
var _override_left: float = 0.0


static func _get_ual_libraries() -> Array:
	if _ual_cache.is_empty():
		var ps := load(UAL_PATH) as PackedScene
		if ps != null:
			var inst := ps.instantiate()
			var ap := inst.get_node_or_null("AnimationPlayer") as AnimationPlayer
			if ap != null:
				for lib_name in ap.get_animation_library_list():
					_ual_cache.append([lib_name, ap.get_animation_library(lib_name)])
			inst.free()
	return _ual_cache


func _ready() -> void:
	_build()


func _build() -> void:
	var scene := load(MODEL_PATHS[clampi(model, 0, MODEL_PATHS.size() - 1)]) as PackedScene
	if scene == null:
		push_warning("CharacterRig: no se pudo cargar el modelo %d" % model)
		return
	_model_root = scene.instantiate() as Node3D
	_model_root.name = "Modelo"
	# El glTF Quaternius mira hacia +Z; el resto del juego usa -Z como delante.
	_model_root.rotation.y = PI
	add_child(_model_root)
	_skeleton = _model_root.find_child("Skeleton3D", true, false) as Skeleton3D
	_apply_hair_tint()
	_anim = AnimationPlayer.new()
	_anim.name = "AnimationPlayer"
	_model_root.add_child(_anim)
	_anim.root_node = NodePath("..")
	for pair in _get_ual_libraries():
		_anim.add_animation_library(pair[0], pair[1])
	_anim.playback_default_blend_time = 0.12
	_play(A_IDLE, 0.0, 1.0, true)


## Tine el pelo y las cejas (materiales MI_Hair_*) a marron oscuro. La textura
## original es gris claro; se multiplica por el color sin tocar la textura.
func _apply_hair_tint() -> void:
	if _skeleton == null:
		return
	for c in _skeleton.get_children():
		if not (c is MeshInstance3D):
			continue
		var mi := c as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var mat: Material = mi.get_active_material(s)
			if mat == null:
				mat = mi.mesh.surface_get_material(s)
			if mat == null or not str(mat.resource_name).begins_with("MI_Hair"):
				continue
			var dup := mat.duplicate() as BaseMaterial3D
			if dup != null:
				dup.albedo_color = HAIR_TINT
				mi.set_surface_override_material(s, dup)


func _process(delta: float) -> void:
	if _override_left > 0.0:
		_override_left = maxf(_override_left - delta, 0.0)
		if _override_left <= 0.0 and not _dead:
			_override = ""
			_play(_desired_loop, 0.18, _loop_speed)


func _play(anim_name: String, blend: float, speed: float, restart: bool = false) -> void:
	if _anim == null or not _anim.has_animation(anim_name):
		return
	if restart or _anim.current_animation != anim_name:
		_anim.play(anim_name, blend)
	_anim.speed_scale = speed


func _play_once(anim_name: String, lock_time: float, speed: float = 1.0) -> void:
	if _dead or _anim == null or not _anim.has_animation(anim_name):
		return
	_override = anim_name
	_override_left = maxf(lock_time, 0.01)
	_play(anim_name, 0.08, speed, true)


## Actualiza la animacion base segun el desplazamiento horizontal real.
func set_locomotion(velocity: Vector3, sprinting: bool = false) -> void:
	if _dead or _anim == null:
		return
	var speed := Vector2(velocity.x, velocity.z).length()
	var target := A_IDLE
	var sp := 1.0
	if _airborne:
		target = A_JUMP
	elif speed < 0.35:
		target = A_PISTOL_IDLE if _aiming else A_IDLE
	elif _aiming and speed < 1.4:
		target = A_AIM_NEUTRAL
	elif speed < 3.4:
		target = A_WALK
		sp = clampf(speed / 2.6, 0.6, 1.6)
	elif sprinting and speed > 6.2:
		target = A_SPRINT
		sp = clampf(speed / 8.0, 0.8, 1.3)
	else:
		target = A_JOG
		sp = clampf(speed / 4.8, 0.7, 1.3)
	_desired_loop = target
	_loop_speed = sp
	if _override == "":
		_play(target, 0.15, sp)


func set_aiming(aiming: bool) -> void:
	_aiming = aiming


func play_jump() -> void:
	if _dead:
		return
	_airborne = true
	_override = ""
	_override_left = 0.0
	_desired_loop = A_JUMP
	_loop_speed = 1.0
	_play(A_JUMP, 0.1, 1.0, true)


func play_land() -> void:
	if _dead:
		return
	_airborne = false
	_desired_loop = A_IDLE
	_loop_speed = 1.0
	_play_once(A_JUMP_LAND, 0.32, 1.7)


func play_shoot(lock_time: float = 0.32, speed: float = 1.6) -> void:
	_play_once(A_SHOOT, lock_time, speed)


func play_reload(duration: float = 1.4) -> void:
	if _dead or _anim == null or not _anim.has_animation(A_RELOAD):
		return
	var anim_len := _anim.get_animation(A_RELOAD).length
	var sp := clampf(anim_len / maxf(duration, 0.1), 0.25, 3.0)
	_play_once(A_RELOAD, duration, sp)


func play_hit() -> void:
	_play_once(A_HIT, 0.28, 1.15)


func play_death() -> void:
	if _dead:
		return
	_dead = true
	_override = ""
	_override_left = 0.0
	_airborne = false
	_aiming = false
	if _anim != null and _anim.has_animation(A_DEATH):
		_anim.play(A_DEATH, 0.12, 1.0)


func reset_state() -> void:
	_dead = false
	_override = ""
	_override_left = 0.0
	_airborne = false
	_aiming = false
	_desired_loop = A_IDLE
	_loop_speed = 1.0
	if _anim != null:
		_anim.stop()
		_play(A_IDLE, 0.0, 1.0, true)


func is_dead() -> bool:
	return _dead


func is_override_active() -> bool:
	return _override != "" and _override_left > 0.0


func get_current_animation() -> String:
	if _anim == null:
		return ""
	return _anim.current_animation


func get_skeleton() -> Skeleton3D:
	return _skeleton


func get_animation_player() -> AnimationPlayer:
	return _anim


func get_bone_world_position(bone_name: String) -> Vector3:
	if _skeleton == null:
		return global_position
	var idx := _skeleton.find_bone(bone_name)
	if idx < 0:
		return global_position
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(idx).origin


func get_head_world_position() -> Vector3:
	return get_bone_world_position("Head")
