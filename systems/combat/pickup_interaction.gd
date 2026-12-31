class_name PickupInteraction
extends Area3D
## Pickup recogible en el distrito (Fase B/C): arma, munición u objeto.
## Se detecta con el InteractionDetector del jugador (capa 5) y se recoge
## con la acción "pickup" (F). La recogida pasa por WeaponManager para que
## la validación viva en un solo sitio (futura RPC de servidor).

signal picked_up(kind: String, payload: Dictionary)

enum Kind { WEAPON, AMMO, MEDICAL, CONSUMABLE, SPECIAL }

@export var kind: Kind = Kind.WEAPON
@export var payload: Dictionary = {}
## Segundos hasta reaparecer; 0 = no reaparece.
@export var respawn_seconds: float = 30.0
@export var bob_amplitude: float = 0.08
@export var spin_speed: float = 1.4

const DETECT_LAYER := 16  # layer_5 "interactable"

var _collected: bool = false
var _respawn_left: float = 0.0
var _base_y: float = 0.0
var _time: float = 0.0
var _visual: Node3D


func _ready() -> void:
	collision_layer = DETECT_LAYER
	collision_mask = 0
	monitoring = false
	monitorable = true
	_base_y = position.y
	_time = float(get_index()) * 0.37  # fase distinta por pickup

	# Forma de detección (el detector del jugador mide overlap contra esto).
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.6
	shape.shape = sphere
	add_child(shape)

	_visual = _build_visual()
	add_child(_visual)


func kind_name() -> String:
	match kind:
		Kind.WEAPON:
			return "weapon"
		Kind.AMMO:
			return "ammo"
		Kind.MEDICAL:
			return "medical"
		Kind.CONSUMABLE:
			return "consumable"
		Kind.SPECIAL:
			return "special"
	return "unknown"


## Nombre visible para el HUD de interacción.
func get_display_name() -> String:
	match kind:
		Kind.WEAPON:
			var wd := WeaponData.by_id(str(payload.get("weapon_id", "")))
			if wd == null:
				return "Arma"
			return "%s  [%d daño · %s]" % [
				wd.display_name, int(round(wd.damage * wd.pellets)),
				"auto" if wd.automatic else "semi"]
		Kind.AMMO:
			return "%s x%d" % [str(payload.get("ammo_type", "?")), int(payload.get("amount", 0))]
		Kind.MEDICAL, Kind.CONSUMABLE, Kind.SPECIAL:
			var def: Dictionary = WeaponManager.ITEMS.get(str(payload.get("item_id", "")), {})
			var title := str(def.get("display", str(payload.get("item_id", "?"))))
			return "%s x%d" % [title, int(payload.get("amount", 1))]
	return "Objeto"


func is_available() -> bool:
	return not _collected


## Intenta recoger. Devuelve true solo si el manager aceptó el pickup
## (evita duplicados: un pickup ya recogido o un arma ya poseída fallan).
func interact(p_player: Node) -> bool:
	if _collected:
		return false
	var manager := p_player.get_node_or_null("WeaponManager") as WeaponManager
	if manager == null:
		return false
	var accepted: bool = manager.request_pickup(kind_name(), payload)
	if not accepted:
		return false
	_collected = true
	_respawn_left = respawn_seconds
	visible = false
	set_deferred("monitorable", false)
	picked_up.emit(kind_name(), payload)
	return true


func _process(delta: float) -> void:
	if _collected:
		if respawn_seconds > 0.0 and _respawn_left > 0.0:
			_respawn_left -= delta
			if _respawn_left <= 0.0:
				_collected = false
				visible = true
				set_deferred("monitorable", true)
		return
	# Flotación y giro ligero (13 pickups: coste despreciable).
	_time += delta
	_visual.position.y = sin(_time * 2.0) * bob_amplitude
	_visual.rotation.y += spin_speed * delta


## Construye el modelo 3D del pickup (GLB CC0) con un anillo emisivo como
## marcador de recogida. Sin cajas genericas ni esferas sustitutas.
func _build_visual() -> Node3D:
	var holder := Node3D.new()
	holder.name = "PickupVisual"
	match kind:
		Kind.WEAPON:
			var wid := str(payload.get("weapon_id", ""))
			var wd := WeaponData.by_id(wid)
			var visual_key := wd.visual_id() if wd != null else wid
			var path := str(VisualAssets.WEAPON_MODEL_PATHS.get(visual_key, ""))
			var target_len := 1.0
			if wd != null and wd.category == WeaponData.Category.PISTOL:
				target_len = 0.62
			elif visual_key == "pistol":
				target_len = 0.62
			var model := VisualAssets.make_centered_model_of_length(path, target_len, Vector3(0.0, 0.0, 16.0))
			VisualAssets.apply_weapon_finish(model)
			holder.add_child(model)
			_add_marker_ring(holder, Color(1.0, 0.82, 0.35, 0.75))
		Kind.AMMO:
			_add_ammo_cluster(holder, str(payload.get("ammo_type", "9mm")))
			_add_marker_ring(holder, Color(0.9, 0.85, 0.42, 0.75))
		_:
			var med := VisualAssets.make_centered_model(VisualAssets.MEDKIT_MODEL_PATH, 1.15, Vector3(0.0, 0.0, -6.0))
			holder.add_child(med)
			_add_marker_ring(holder, Color(1.0, 0.48, 0.48, 0.75))
	return holder


## Municion: cartuchos reales del pack Kenney agrupados (sin cajas).
func _add_ammo_cluster(holder: Node3D, ammo_type: String) -> void:
	var path := str(VisualAssets.AMMO_MODEL_PATHS.get(ammo_type, VisualAssets.AMMO_MODEL_PATHS["9mm"]))
	var base_scale := 3.0
	if ammo_type == "12ga":
		base_scale = 3.4
	var offsets: Array[Vector3] = [
		Vector3(-0.11, 0.0, 0.02),
		Vector3(0.0, 0.02, 0.0),
		Vector3(0.11, 0.0, 0.02),
		Vector3(-0.055, 0.0, 0.09),
		Vector3(0.055, 0.0, 0.09),
	]
	for i in offsets.size():
		var s := base_scale * (1.06 if i % 2 == 0 else 1.0)
		var cartridge := VisualAssets.make_centered_model(path, s)
		cartridge.position = offsets[i]
		cartridge.rotation_degrees.y = 20.0 * float(i)
		holder.add_child(cartridge)


func _add_marker_ring(holder: Node3D, color: Color) -> void:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.46
	torus.outer_radius = 0.51
	torus.rings = 28
	torus.ring_segments = 8
	ring.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = Color(color.r, color.g, color.b)
	mat.emission_energy_multiplier = 1.1
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = mat
	ring.position = Vector3(0.0, -0.34, 0.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(ring)
