class_name WeaponData
extends Resource
## Datos independientes de cada arma (Fase A). Solo datos: sin lógica de
## disparo, sin inventario, sin visuales. Cada arma se define por separado
## y el registro estático sirve como base única de verdad (el futuro
## servidor validará contra este mismo registro).

enum Category { PISTOL, RIFLE, SHOTGUN }
enum ProjectileType { HITSCAN, PROJECTILE }

@export var weapon_id: String = ""
@export var display_name: String = ""
@export var category: Category = Category.PISTOL
@export var damage: float = 10.0
## Cadencia en disparos por segundo.
@export var fire_rate: float = 1.0
## true = mantener el botón dispara en ráfaga.
@export var automatic: bool = false
@export var magazine_size: int = 12
## Tipo de munición (clave en Ammunition.KNOWN_TYPES).
@export var ammo_type: String = "9mm"
@export var reload_time: float = 1.5
## Alcance en metros (raycast).
@export var range: float = 60.0
## Dispersión base en grados del cono de disparo.
@export var spread_deg: float = 1.5
## Retroceso en grados aplicado a la cámara por disparo.
@export var recoil_deg: float = 1.0
@export var projectile_type: ProjectileType = ProjectileType.HITSCAN
## Visual procedural del arma (no hay assets de terceros en el proyecto).
@export var model_color: Color = Color(0.3, 0.3, 0.32)
@export var model_size: Vector3 = Vector3(0.08, 0.14, 0.3)
## Reservados para cuando existan assets reales (hoy vacíos, documentado).
@export var animations: Dictionary = {}
@export var sounds: Dictionary = {}


func category_name() -> String:
	match category:
		Category.PISTOL:
			return "Pistola"
		Category.RIFLE:
			return "Rifle"
		Category.SHOTGUN:
			return "Escopeta"
	return "Otra"


static var _registry: Array[WeaponData] = []


## Registro único de armas del juego (3 armas de referencia, Fase A).
static func all_weapons() -> Array[WeaponData]:
	if _registry.is_empty():
		_registry = [_make_pistol(), _make_assault_rifle(), _make_shotgun()]
	return _registry


static func by_id(weapon_id: String) -> WeaponData:
	for w in all_weapons():
		if w.weapon_id == weapon_id:
			return w
	return null


static func _base(weapon_id: String, display_name: String, category: Category) -> WeaponData:
	var w := WeaponData.new()
	w.weapon_id = weapon_id
	w.display_name = display_name
	w.category = category
	return w


static func _make_pistol() -> WeaponData:
	var w := _base("pistol", "Pistola 9mm", Category.PISTOL)
	w.damage = 18.0
	w.fire_rate = 3.0
	w.automatic = false
	w.magazine_size = 12
	w.ammo_type = "9mm"
	w.reload_time = 1.4
	w.range = 45.0
	w.spread_deg = 1.2
	w.recoil_deg = 1.4
	w.model_color = Color(0.25, 0.25, 0.28)
	w.model_size = Vector3(0.07, 0.14, 0.26)
	return w


static func _make_assault_rifle() -> WeaponData:
	var w := _base("rifle", "Rifle de asalto 5.56", Category.RIFLE)
	w.damage = 22.0
	w.fire_rate = 9.0
	w.automatic = true
	w.magazine_size = 30
	w.ammo_type = "556"
	w.reload_time = 2.2
	w.range = 90.0
	w.spread_deg = 2.2
	w.recoil_deg = 0.9
	w.model_color = Color(0.2, 0.22, 0.2)
	w.model_size = Vector3(0.08, 0.13, 0.55)
	return w


static func _make_shotgun() -> WeaponData:
	var w := _base("shotgun", "Escopeta 12ga", Category.SHOTGUN)
	w.damage = 55.0
	w.fire_rate = 1.1
	w.automatic = false
	w.magazine_size = 6
	w.ammo_type = "12ga"
	w.reload_time = 2.6
	w.range = 25.0
	w.spread_deg = 6.0
	w.recoil_deg = 3.5
	w.model_color = Color(0.35, 0.22, 0.15)
	w.model_size = Vector3(0.09, 0.13, 0.6)
	return w
