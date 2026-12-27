class_name WeaponSpawner
extends Node3D
## Distribución de armas, munición y botiquines por el distrito (Fase B).
##
## Reglas: posiciones solo sobre calles (nunca bajo el suelo ni dentro de
## manzanas/edificios), sin duplicados (separación mínima), con
## reaparición controlada y semilla reproducible. Los puntos manuales
## extra_spawn_points permiten ampliar la distribución desde el editor y
## el sistema admite más tipos de pickup (munición, botiquines, recursos).

@export var district_path: NodePath = NodePath("../District")
@export var spawn_seed: int = 777
## Cuántas copias de cada arma del registro se reparten (1 = sin duplicados).
@export var weapons_per_type: int = 1
@export var ammo_pickups: int = 6
@export var medical_pickups: int = 4
## Separación mínima entre pickups (metros, en plano XZ).
@export var min_spacing: float = 7.0
## Altura sobre la calle (top del asfalto = y 0).
@export var pickup_height: float = 0.5
@export var respawn_weapon: float = 45.0
@export var respawn_ammo: float = 25.0
@export var respawn_medical: float = 60.0
## Puntos de aparición configurables a mano (se normalizan a la altura).
@export var extra_spawn_points: Array[Vector3] = []

## Munición que aporta cada pickup por tipo.
const AMMO_AMOUNTS := {"9mm": 40, "556": 90, "12ga": 24}

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = spawn_seed
	var district := get_node_or_null(district_path)
	if district == null:
		push_error("WeaponSpawner: no se encontró el distrito en %s" % district_path)
		return
	_spawn_all(district)


func get_pickups() -> Array[PickupInteraction]:
	var out: Array[PickupInteraction] = []
	for child in get_children():
		if child is PickupInteraction:
			out.append(child)
	return out


func _spawn_all(district: Node) -> void:
	var lines := _street_centerlines(district)
	if lines.is_empty():
		push_error("WeaponSpawner: geometría de calles inválida")
		return
	var candidates := _build_candidates(lines, district)
	var placed: Array[Vector3] = []
	var made := 0
	var expected := WeaponData.all_weapons().size() * weapons_per_type + ammo_pickups + medical_pickups

	# 1) Armas del registro (una copia por tipo y weapons_per_type).
	for w in WeaponData.all_weapons():
		for _i in weapons_per_type:
			var pos: Variant = _next_spot(candidates, placed)
			if pos == null:
				break
			placed.append(pos)
			_add_pickup(PickupInteraction.Kind.WEAPON, {"weapon_id": w.weapon_id}, respawn_weapon,
					"Pickup_Weapon_%s" % w.weapon_id, pos)
			made += 1

	# 2) Munición (ciclando por tipo conocido).
	for i in ammo_pickups:
		var ammo_type: String = Ammunition.KNOWN_TYPES[i % Ammunition.KNOWN_TYPES.size()]
		var pos_a: Variant = _next_spot(candidates, placed)
		if pos_a == null:
			break
		placed.append(pos_a)
		_add_pickup(PickupInteraction.Kind.AMMO,
				{"ammo_type": ammo_type, "amount": int(AMMO_AMOUNTS.get(ammo_type, 30))},
				respawn_ammo, "Pickup_Ammo_%s_%d" % [ammo_type, i], pos_a)
		made += 1

	# 3) Botiquines (extensible a más objetos médicos).
	for i in medical_pickups:
		var pos_m: Variant = _next_spot(candidates, placed)
		if pos_m == null:
			break
		placed.append(pos_m)
		_add_pickup(PickupInteraction.Kind.MEDICAL, {"item_id": "medkit", "amount": 1},
				respawn_medical, "Pickup_Medical_%d" % i, pos_m)
		made += 1

	if made < expected:
		push_warning("WeaponSpawner: solo %d/%d pickups (subir candidatos o bajar min_spacing)" % [
			made, expected])
	print("[WeaponSpawner] %d pickups (seed=%d, min_spacing=%.1f)" % [made, spawn_seed, min_spacing])


## Líneas centrales de las calles en un eje (misma fórmula para X y Z).
## district va sin tipar a propósito: es un nodo con script (district_generator)
## que no tiene class_name, y el acceso a sus exports es dinámico.
func _street_centerlines(district) -> Array[float]:
	var block: float = district.block_size
	var street: float = district.street_width
	var cols: int = district.grid_cols
	if cols < 1 or block <= 0.0 or street <= 0.0:
		return []
	var cell := block + street
	var total: float = cols * cell + street
	var lines: Array[float] = []
	# Banda inicial: [-street/2, street]
	lines.append((-street * 0.5 + street) * 0.5)
	# Banda entre manzana i-1 e i
	for i in range(1, cols):
		lines.append(street + i * cell - street * 0.5)
	# Banda final
	var block_end := street + (cols - 1) * cell + block
	var road_end := total - street * 0.5
	lines.append((block_end + road_end) * 0.5)
	return lines


## Candidatos: intersecciones + puntos sobre cada línea + puntos manuales.
func _build_candidates(lines: Array[float], district) -> Array[Vector3]:
	var block: float = district.block_size
	var street: float = district.street_width
	var cols: int = district.grid_cols
	var cell := block + street
	var total: float = cols * cell + street
	var road_min := -street * 0.5
	var road_max := total - street * 0.5
	var margin := 3.0

	var cands: Array[Vector3] = []
	for x in lines:
		for z in lines:
			cands.append(Vector3(x, pickup_height, z))
	# Puntos sobre cada calle vertical (cualquier Z es válido: la calle cruza)
	for x in lines:
		for _k in 2:
			cands.append(Vector3(x, pickup_height,
					_rng.randf_range(road_min + margin, road_max - margin)))
	# Puntos sobre cada calle horizontal
	for z in lines:
		for _k in 2:
			cands.append(Vector3(_rng.randf_range(road_min + margin, road_max - margin),
					pickup_height, z))
	# Puntos manuales configurados en el editor (validados)
	for p in extra_spawn_points:
		var manual := Vector3(p.x, pickup_height, p.z)
		if _on_street(manual, district):
			cands.append(manual)
		else:
			push_warning("WeaponSpawner: punto manual fuera de calle, descartado: %s" % p)
	# Shuffle determinista (Fisher-Yates)
	for i in range(cands.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp := cands[i]
		cands[i] = cands[j]
		cands[j] = tmp
	return cands


## Siguiente posición válida con separación mínima; null si se agotan.
## Si la cuadrícula queda llena relaja el espaciado (hasta 4 intentos).
func _next_spot(cands: Array[Vector3], placed: Array[Vector3]) -> Variant:
	var spacing := min_spacing
	for _attempt in 4:
		for c in cands:
			var ok := true
			for p in placed:
				var dx := c.x - p.x
				var dz := c.z - p.z
				if dx * dx + dz * dz < spacing * spacing:
					ok = false
					break
			if ok:
				return c
		spacing *= 0.75
	return null


## ¿La posición cae sobre la calzada y fuera de las manzanas?
func _on_street(pos: Vector3, district) -> bool:
	var block: float = district.block_size
	var street: float = district.street_width
	var cols: int = district.grid_cols
	var cell := block + street
	var total: float = cols * cell + street
	var road_min := -street * 0.5 - 0.01
	var road_max := total - street * 0.5 + 0.01
	if pos.x < road_min or pos.x > road_max or pos.z < road_min or pos.z > road_max:
		return false
	var tol := 0.3
	var in_block_x := false
	var in_block_z := false
	for i in cols:
		var start := street + i * cell
		var end := start + block
		if pos.x > start - tol and pos.x < end + tol:
			in_block_x = true
		if pos.z > start - tol and pos.z < end + tol:
			in_block_z = true
	return not (in_block_x and in_block_z)


func _add_pickup(kind: PickupInteraction.Kind, p_payload: Dictionary, respawn: float,
		node_name: String, pos: Vector3) -> void:
	var pickup := PickupInteraction.new()
	pickup.name = node_name
	pickup.kind = kind
	pickup.payload = p_payload
	pickup.respawn_seconds = respawn
	pickup.position = pos
	add_child(pickup)
