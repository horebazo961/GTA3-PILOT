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
