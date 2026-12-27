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
var _mesh: MeshInstance3D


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

	_mesh = MeshInstance3D.new()
	_mesh.mesh = _build_mesh()
	_mesh.material_override = _build_material()
	add_child(_mesh)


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
			return wd.display_name if wd != null else "Arma"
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
	_mesh.position.y = sin(_time * 2.0) * bob_amplitude
	_mesh.rotation.y += spin_speed * delta


func _build_mesh() -> Mesh:
	match kind:
		Kind.WEAPON:
			var wd := WeaponData.by_id(str(payload.get("weapon_id", "")))
			var box := BoxMesh.new()
			box.size = wd.model_size * 2.2 if wd != null else Vector3(0.3, 0.2, 0.5)
			return box
		Kind.AMMO:
			var ammo_box := BoxMesh.new()
			ammo_box.size = Vector3(0.28, 0.2, 0.34)
			return ammo_box
		_:
			var item_box := BoxMesh.new()
			item_box.size = Vector3(0.3, 0.24, 0.3)
			return item_box


func _build_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	match kind:
		Kind.WEAPON:
			mat.albedo_color = Color(0.95, 0.75, 0.2)
		Kind.AMMO:
			mat.albedo_color = Color(0.55, 0.6, 0.3)
		Kind.MEDICAL:
			mat.albedo_color = Color(0.95, 0.3, 0.3)
		_:
			mat.albedo_color = Color(0.6, 0.6, 0.85)
	mat.emission_enabled = true
	mat.emission = mat.albedo_color * 0.35
	mat.metallic = 0.3
	mat.roughness = 0.4
	return mat
