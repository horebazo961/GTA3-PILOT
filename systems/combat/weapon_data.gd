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
## Proyectiles por disparo (1 = bala única; escopetas = varios perdigones).
@export var pellets: int = 1
## Clave visual reutilizada cuando varias armas comparten modelo 3D.
## Vacío = usar weapon_id (compatibilidad con las armas originales).
@export var model_key: String = ""
## Caída de daño: desde falloff_start hasta range el daño baja linealmente
## hasta falloff_min * damage. falloff_start <= 0 desactiva la caída.
@export var falloff_start: float = 0.0
@export var falloff_min: float = 1.0
## Dispersión dinámica: cada disparo suma bloom_per_shot (hasta bloom_max)
## y se recupera a bloom_recovery unidades por segundo.
@export var bloom_per_shot: float = 0.3
@export var bloom_max: float = 1.0
@export var bloom_recovery: float = 4.0
## Radio en metros al que los NPC cercanos oyen el disparo.
@export var noise_radius: float = 32.0
## Visual procedural del arma (respaldo si no hay modelo GLB).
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


## Clave en VisualAssets.WEAPON_MODEL_PATHS. Las armas nuevas reutilizan los
## GLB CC0 existentes para no aadir activos ni tocar el renderizado.
func visual_id() -> String:
	return model_key if not model_key.is_empty() else weapon_id


## Daño por proyectil a una distancia dada, con caída opcional.
func damage_at_distance(distance: float) -> float:
	if falloff_start <= 0.0 or range <= falloff_start:
		return damage
	var t := clampf((distance - falloff_start) / maxf(range - falloff_start, 0.01), 0.0, 1.0)
	return damage * lerpf(1.0, clampf(falloff_min, 0.0, 1.0), t)


static var _registry: Array[WeaponData] = []


## Registro único de armas del juego. Las tres originales conservan sus ids
## y posiciones de slot; las nuevas reutilizan modelos CC0 ya versionados.
static func all_weapons() -> Array[WeaponData]:
	if _registry.is_empty():
		_registry = [
			_make_pistol(),
			_make_assault_rifle(),
			_make_shotgun(),
			_make_smg(),
			_make_marksman_rifle(),
			_make_auto_shotgun(),
		]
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
	w.bloom_per_shot = 0.35
	w.bloom_recovery = 5.0
	w.noise_radius = 30.0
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
	w.falloff_start = 45.0
	w.falloff_min = 0.75
	w.bloom_per_shot = 0.16
	w.bloom_recovery = 4.5
	w.noise_radius = 45.0
	w.model_color = Color(0.2, 0.22, 0.2)
	w.model_size = Vector3(0.08, 0.13, 0.55)
	return w


static func _make_shotgun() -> WeaponData:
	var w := _base("shotgun", "Escopeta 12ga", Category.SHOTGUN)
	# 7 perdigones: letal de cerca, se dispersa y pierde daño con la distancia.
	w.damage = 11.0
	w.pellets = 7
	w.fire_rate = 1.1
	w.automatic = false
	w.magazine_size = 6
	w.ammo_type = "12ga"
	w.reload_time = 2.6
	w.range = 25.0
	w.spread_deg = 6.0
	w.recoil_deg = 3.5
	w.falloff_start = 6.0
	w.falloff_min = 0.3
	w.bloom_per_shot = 0.5
	w.bloom_recovery = 3.0
	w.noise_radius = 42.0
	w.model_color = Color(0.35, 0.22, 0.15)
	w.model_size = Vector3(0.09, 0.13, 0.6)
	return w


static func _make_smg() -> WeaponData:
	var w := _base("smg", "Subfusil 9mm", Category.RIFLE)
	w.model_key = "rifle"
	w.damage = 12.0
	w.fire_rate = 11.0
	w.automatic = true
	w.magazine_size = 24
	w.ammo_type = "9mm"
	w.reload_time = 1.55
	w.range = 42.0
	w.spread_deg = 2.4
	w.recoil_deg = 0.65
	w.falloff_start = 14.0
	w.falloff_min = 0.55
	w.bloom_per_shot = 0.22
	w.bloom_recovery = 6.0
	w.noise_radius = 28.0
	w.model_color = Color(0.18, 0.19, 0.21)
	w.model_size = Vector3(0.08, 0.13, 0.42)
	return w


static func _make_marksman_rifle() -> WeaponData:
	var w := _base("dmr", "Fusil de precisión 5.56", Category.RIFLE)
	w.model_key = "rifle"
	w.damage = 46.0
	w.fire_rate = 2.4
	w.automatic = false
	w.magazine_size = 10
	w.ammo_type = "556"
	w.reload_time = 1.9
	w.range = 120.0
	w.spread_deg = 0.35
	w.recoil_deg = 2.6
	w.falloff_start = 60.0
	w.falloff_min = 0.8
	w.bloom_per_shot = 0.6
	w.bloom_recovery = 4.0
	w.noise_radius = 58.0
	w.model_color = Color(0.16, 0.2, 0.16)
	w.model_size = Vector3(0.08, 0.13, 0.62)
	return w


static func _make_auto_shotgun() -> WeaponData:
	var w := _base("auto_shotgun", "Escopeta automática 12ga", Category.SHOTGUN)
	w.model_key = "shotgun"
	w.damage = 9.0
	w.pellets = 5
	w.fire_rate = 2.8
	w.automatic = true
	w.magazine_size = 8
	w.ammo_type = "12ga"
	w.reload_time = 2.4
	w.range = 22.0
	w.spread_deg = 7.0
	w.recoil_deg = 2.8
	w.falloff_start = 5.0
	w.falloff_min = 0.3
	w.bloom_per_shot = 0.4
	w.bloom_recovery = 3.0
	w.noise_radius = 40.0
	w.model_color = Color(0.28, 0.2, 0.16)
	w.model_size = Vector3(0.09, 0.13, 0.55)
	return w
