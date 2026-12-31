class_name VisualAssets
extends RefCounted
## Catalogo de recursos 3D visuales (CC0) y utilidades de encaje.
##
## Solo presentacion: aqui no hay logica de combate, salud ni IA. Los modelos
## son CC0 de Quaternius (Ultimate Guns Pack / Downtown City MegaKit / SUV) y
## Kenney (ammo), empaquetados por Touhid-HZ/shooter-asset-library.
## Licencias y procedencia: assets/visual/LICENSES.md.
##
## Los GLB se cargan una sola vez y se comparten entre instancias.

const WEAPON_MODEL_PATHS := {
	"pistol": "res://assets/visual/weapons/q-guns50-pistol-1.glb",
	"rifle": "res://assets/visual/weapons/q-guns50-assaultrifle2-1.glb",
	"shotgun": "res://assets/visual/weapons/q-guns50-shotgun-1.glb",
}

const AMMO_MODEL_PATHS := {
	"9mm": "res://assets/visual/ammo/k-weapon-ammo-uzi.glb",
	"556": "res://assets/visual/ammo/k-weapon-ammo-machinegun.glb",
	"12ga": "res://assets/visual/ammo/k-weapon-ammo-shotgun.glb",
}

const MEDKIT_MODEL_PATH := "res://assets/visual/medical/q-scifi-ess-prop-healthpack.glb"
const VEHICLE_MODEL_PATH := "res://assets/visual/vehicles/q-cars-suv.glb"

## Variantes de edificio del Downtown City MegaKit, de mayor a menor altura.
const BUILDING_MODEL_PATHS := [
	"res://assets/visual/buildings/q-downtown-building-large-2.glb",
	"res://assets/visual/buildings/q-downtown-building-medium-2-001.glb",
	"res://assets/visual/buildings/q-downtown-building-small-1.glb",
]

const STREETLIGHT_MODEL_PATH := "res://assets/visual/buildings/q-street-streetlight-single.glb"
const PLANTER_MODEL_PATH := "res://assets/visual/buildings/q-downtown-prop-planter-single.glb"
const AC_UNIT_MODEL_PATH := "res://assets/visual/buildings/q-downtown-prop-acunit.glb"

const WEAPON_POLYMER := Color(0.12, 0.13, 0.14)
const WEAPON_METAL := Color(0.42, 0.44, 0.47)
const WEAPON_DARK_METAL := Color(0.21, 0.23, 0.26)
const WEAPON_WOOD := Color(0.36, 0.22, 0.12)

const VEHICLE_OLIVE := Color(0.27, 0.32, 0.2)
const VEHICLE_TRIM := Color(0.17, 0.19, 0.15)
const VEHICLE_GLASS := Color(0.05, 0.08, 0.11)

static var _scene_cache: Dictionary = {}


## Instancia un GLB (cacheado). Devuelve null si no existe el recurso.
static func instantiate(path: String) -> Node3D:
	if path.is_empty():
		return null
	if not _scene_cache.has(path):
		_scene_cache[path] = load(path)
	var packed := _scene_cache[path] as PackedScene
	if packed == null:
		push_warning("VisualAssets: no se pudo cargar '%s'" % path)
		return null
	return packed.instantiate() as Node3D


## AABB combinada de todas las mallas del modelo, en el espacio del padre del
## modelo (incluye el transform propio del nodo raiz). Si no hay mallas
## devuelve un AABB vacio.
static func local_aabb(root: Node3D) -> AABB:
	var acc: Array = [false, AABB()]
	_accumulate_aabb(root, Transform3D.IDENTITY, acc)
	return acc[1] as AABB


static func _accumulate_aabb(node: Node, parent_xf: Transform3D, acc: Array) -> void:
	var xf := parent_xf
	if node is Node3D:
		xf = parent_xf * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var box: AABB = xf * mi.mesh.get_aabb()
			if bool(acc[0]):
				acc[1] = (acc[1] as AABB).merge(box)
			else:
				acc[0] = true
				acc[1] = box
	for child in node.get_children():
		_accumulate_aabb(child, xf, acc)


## Crea un pivot con el GLB centrado en su caja y escalado uniformemente.
## El pivot rota sobre su propio centro, ideal para pickups giratorios.
static func make_centered_model(path: String, model_scale: float, rotation_deg: Vector3 = Vector3.ZERO) -> Node3D:
	var pivot := Node3D.new()
	pivot.rotation_degrees = rotation_deg
	var model := instantiate(path)
	if model == null:
		return pivot
	var box := local_aabb(model)
	var s := Vector3.ONE * model_scale
	model.scale = s
	model.position = -box.get_center() * s
	pivot.add_child(model)
	return pivot


## Como make_centered_model, pero ajusta la escala uniforme para que el eje X
## del modelo mida `length` (armas del pack Quaternius, alineadas en X).
static func make_centered_model_of_length(path: String, length: float, rotation_deg: Vector3 = Vector3.ZERO) -> Node3D:
	var probe := instantiate(path)
	if probe == null:
		return Node3D.new()
	var box := local_aabb(probe)
	probe.free()
	var s := length / maxf(box.size.x, 0.001)
	return make_centered_model(path, s, rotation_deg)


## Sustituye los materiales planos del arma por acabados PBR legibles
## (polimero, acero pavonado, madera) segun el nombre de cada malla.
static func apply_weapon_finish(root: Node3D) -> void:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var mat := StandardMaterial3D.new()
		var lower := String(mi.name).to_lower()
		if lower.contains("wood"):
			mat.albedo_color = WEAPON_WOOD
			mat.metallic = 0.0
			mat.roughness = 0.55
		elif lower.contains("lightmetal") or lower.contains("mainlight"):
			mat.albedo_color = WEAPON_METAL.lightened(0.12)
			mat.metallic = 0.75
			mat.roughness = 0.3
		elif lower.contains("metal"):
			mat.albedo_color = WEAPON_METAL
			mat.metallic = 0.8
			mat.roughness = 0.32
		elif lower.contains("dark"):
			mat.albedo_color = WEAPON_DARK_METAL
			mat.metallic = 0.7
			mat.roughness = 0.4
		else:
			mat.albedo_color = WEAPON_POLYMER
			mat.metallic = 0.2
			mat.roughness = 0.5
		mi.material_override = mat


## Acabado militar para el SUV: carroceria verde oliva, molduras oscuras y
## cristales tintados; faros y pilotos conservan su material original.
static func apply_vehicle_finish(root: Node3D) -> void:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var lower := String(mi.name).to_lower()
		if lower == "white":
			var body := StandardMaterial3D.new()
			body.albedo_color = VEHICLE_OLIVE
			body.metallic = 0.35
			body.roughness = 0.5
			mi.material_override = body
		elif lower == "grey":
			var trim := StandardMaterial3D.new()
			trim.albedo_color = VEHICLE_TRIM
			trim.metallic = 0.3
			trim.roughness = 0.65
			mi.material_override = trim
		elif lower == "windows":
			var glass := StandardMaterial3D.new()
			glass.albedo_color = VEHICLE_GLASS
			glass.metallic = 0.4
			glass.roughness = 0.15
			mi.material_override = glass
