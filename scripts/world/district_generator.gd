extends Node3D
## GTA3-PILOT — Procedural urban district generator (Phase 3 stub).
## Original code. Generates a small city block grid with streets and buildings.
## Deterministic when `seed_value` is fixed.

@export var seed_value: int = 42
@export var grid_cols: int = 5
@export var grid_rows: int = 5
@export var block_size: float = 12.0
@export var street_width: float = 6.0
@export var sidewalk_width: float = 1.5
@export var min_floors: int = 1
@export var max_floors: int = 6
@export var floor_height: float = 3.0
@export var building_margin: float = 0.8

var _rng := RandomNumberGenerator.new()

# Simple shared materials (created once)
var _mat_asphalt: StandardMaterial3D
var _mat_sidewalk: StandardMaterial3D
var _mat_building: Array[StandardMaterial3D] = []


func _ready() -> void:
	_rng.seed = seed_value
	_build_materials()
	_generate_district()
	print("[DistrictGenerator] Generated %dx%d blocks (seed=%d)" % [grid_cols, grid_rows, seed_value])


func _build_materials() -> void:
	_mat_asphalt = StandardMaterial3D.new()
	_mat_asphalt.albedo_color = Color(0.18, 0.18, 0.2)
	_mat_asphalt.roughness = 0.95

	_mat_sidewalk = StandardMaterial3D.new()
	_mat_sidewalk.albedo_color = Color(0.45, 0.45, 0.48)
	_mat_sidewalk.roughness = 0.9

	var facade_colors := [
		Color(0.55, 0.52, 0.48),
		Color(0.42, 0.48, 0.55),
		Color(0.5, 0.45, 0.4),
		Color(0.38, 0.42, 0.4),
		Color(0.6, 0.58, 0.55),
		Color(0.35, 0.38, 0.45),
	]
	for c in facade_colors:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.85
		_mat_building.append(m)


func _generate_district() -> void:
	var cell := block_size + street_width
	var total_w := grid_cols * cell + street_width
	var total_d := grid_rows * cell + street_width

	# Ground / asphalt plane (centered layout, top near y=0)
	_add_box(
		"RoadPlane",
		Vector3(total_w, 0.2, total_d),
		Vector3(total_w * 0.5 - street_width * 0.5, -0.1, total_d * 0.5 - street_width * 0.5),
		_mat_asphalt
	)

	for row in range(grid_rows):
		for col in range(grid_cols):
			var cx := street_width + col * cell + block_size * 0.5
			var cz := street_width + row * cell + block_size * 0.5
			_generate_block(col, row, cx, cz)


func _generate_block(col: int, row: int, cx: float, cz: float) -> void:
	var name_prefix := "Block_%d_%d" % [col, row]

	# Sidewalk slab under the building footprint
	var slab_size := block_size
	_add_box(
		name_prefix + "_Sidewalk",
		Vector3(slab_size, 0.15, slab_size),
		Vector3(cx, 0.075, cz),
		_mat_sidewalk
	)

	# Building footprint inset from sidewalk
	var footprint := block_size - building_margin * 2.0 - sidewalk_width * 0.5
	footprint = maxf(footprint, 4.0)
	var floors := _rng.randi_range(min_floors, max_floors)
	var height := float(floors) * floor_height
	var mat: StandardMaterial3D = _mat_building[_rng.randi_range(0, _mat_building.size() - 1)]

	_add_box(
		name_prefix + "_Building",
		Vector3(footprint, height, footprint),
		Vector3(cx, height * 0.5, cz),
		mat
	)


func _add_box(node_name: String, size: Vector3, pos: Vector3, material: StandardMaterial3D) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.collision_layer = 1
	body.collision_mask = 1

	var mesh_inst := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	mesh_inst.mesh = box_mesh
	mesh_inst.material_override = material
	body.add_child(mesh_inst)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)

	add_child(body)


## World-space spawn suggestion (street near origin).
func get_recommended_spawn() -> Vector3:
	return Vector3(street_width * 0.5 + 1.0, 1.2, street_width * 0.5 + 1.0)


## ── Red de calles (navegación de NPC y spawns) ────────────────────────────
## Líneas centrales de calle por eje. La misma fórmula que usa WeaponSpawner
## para colocar pickups: garantiza que todo waypoint cae en calzada libre de
## manzanas/edificios (con margen para el radio de un NPC).

func get_street_lines_x() -> Array[float]:
	return _street_lines_for(grid_cols)


func get_street_lines_z() -> Array[float]:
	return _street_lines_for(grid_rows)


func _street_lines_for(n: int) -> Array[float]:
	var cell := block_size + street_width
	var total := n * cell + street_width
	var lines: Array[float] = []
	lines.append((-street_width * 0.5 + street_width) * 0.5)
	for i in range(1, n):
		lines.append(street_width + i * cell - street_width * 0.5)
	var block_end := street_width + (n - 1) * cell + block_size
	var road_end := total - street_width * 0.5
	lines.append((block_end + road_end) * 0.5)
	return lines


func _nearest_line_index(value: float, lines: Array[float]) -> int:
	var best := 0
	var best_d := absf(value - lines[0])
	for i in range(1, lines.size()):
		var d := absf(value - lines[i])
		if d < best_d:
			best_d = d
			best = i
	return best


func _line_index(value: float, lines: Array[float], tol: float = 0.05) -> int:
	for i in lines.size():
		if absf(value - lines[i]) <= tol:
			return i
	return -1


## Proyecta un punto del distrito a la línea de calle más cercana.
## Si ya está sobre una calle, conserva la coordenada a lo largo de ella.
func snap_to_street(p: Vector3) -> Vector3:
	var lx := get_street_lines_x()
	var lz := get_street_lines_z()
	var ix := _nearest_line_index(p.x, lx)
	var iz := _nearest_line_index(p.z, lz)
	var dx := absf(p.x - lx[ix])
	var dz := absf(p.z - lz[iz])
	var on_v := dx <= 0.35
	var on_h := dz <= 0.35
	if not on_v and not on_h:
		if dx <= dz:
			on_v = true
		else:
			on_h = true
	var x := lx[ix] if on_v else p.x
	var z := lz[iz] if on_h else p.z
	return Vector3(x, 0.0, z)


## Ruta por calles entre dos puntos (waypoints sobre líneas centrales).
## Devuelve una lista de puntos (y=0) donde cada tramo discurre por una calle,
## nunca a través de una manzana. Sin librería de navegación: grafo de rejilla.
func get_street_path(from: Vector3, to: Vector3) -> Array[Vector3]:
	var lx := get_street_lines_x()
	var lz := get_street_lines_z()
	var a := snap_to_street(from)
	var b := snap_to_street(to)
	var path: Array[Vector3] = []
	if Vector2(a.x - b.x, a.z - b.z).length() < 0.05:
		path.append(b)
		return path
	var a_ix := _line_index(a.x, lx)
	var a_iz := _line_index(a.z, lz)
	var b_ix := _line_index(b.x, lx)
	var b_iz := _line_index(b.z, lz)
	var a_v := a_ix >= 0
	var a_h := a_iz >= 0
	var b_v := b_ix >= 0
	var b_h := b_iz >= 0
	if a_v and b_v and a_ix == b_ix:
		path.append(a)
		path.append(b)
		return path
	if a_h and b_h and a_iz == b_iz:
		path.append(a)
		path.append(b)
		return path
	if a_v and not a_h:
		if b_h:
			path.append(a)
			path.append(Vector3(a.x, 0.0, lz[b_iz]))
			path.append(b)
		else:
			var hz := _nearest_line_index((a.z + b.z) * 0.5, lz)
			path.append(a)
			path.append(Vector3(a.x, 0.0, lz[hz]))
			path.append(Vector3(b.x, 0.0, lz[hz]))
			path.append(b)
	elif a_h and not a_v:
		if b_v:
			path.append(a)
			path.append(Vector3(lx[b_ix], 0.0, a.z))
			path.append(b)
		else:
			var vx := _nearest_line_index((a.x + b.x) * 0.5, lx)
			path.append(a)
			path.append(Vector3(lx[vx], 0.0, a.z))
			path.append(Vector3(lx[vx], 0.0, b.z))
			path.append(b)
	else:
		if b_h and not b_v:
			path.append(a)
			path.append(Vector3(a.x, 0.0, b.z))
			path.append(b)
		elif b_v:
			path.append(a)
			path.append(Vector3(b.x, 0.0, a.z))
			path.append(b)
		else:
			path.append(a)
			path.append(b)
	return path


## Punto aleatorio sobre la calzada del distrito a una distancia [min, max]
## de `origin` (en planta). Nunca cae dentro de una manzana ni fuera del mapa.
func random_street_point(rng: RandomNumberGenerator, origin: Vector3, min_dist: float, max_dist: float) -> Vector3:
	var lx := get_street_lines_x()
	var lz := get_street_lines_z()
	var total_x := grid_cols * (block_size + street_width) + street_width
	var total_z := grid_rows * (block_size + street_width) + street_width
	var min_x := -street_width * 0.5
	var max_x := total_x - street_width * 0.5
	var min_z := -street_width * 0.5
	var max_z := total_z - street_width * 0.5
	var best := Vector3(origin.x, 0.0, origin.z)
	var best_err := INF
	for _attempt in 64:
		var p: Vector3
		if rng.randf() < 0.5:
			p = Vector3(lx[rng.randi_range(0, lx.size() - 1)], 0.0, rng.randf_range(min_z, max_z))
		else:
			p = Vector3(rng.randf_range(min_x, max_x), 0.0, lz[rng.randi_range(0, lz.size() - 1)])
		var d := Vector2(p.x - origin.x, p.z - origin.z).length()
		if d >= min_dist and d <= max_dist:
			return p
		var err := 0.0
		if d < min_dist:
			err = min_dist - d
		elif d > max_dist:
			err = d - max_dist
		if err < best_err:
			best_err = err
			best = p
	return best
