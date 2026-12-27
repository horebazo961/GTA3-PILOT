class_name AudioManager
extends Node
## Gestor de audio profesional — Fase 2.1.
## Buses: Master / Weapons / Impacts / Environment / UI / Vehicles
## Pool de AudioStreamPlayer y AudioStreamPlayer3D para disparos rapidos
## sin saturar ni cortar incorrectamente.

const POOL_2D := 12
const POOL_3D := 16
const BUS_WEAPONS := "Weapons"
const BUS_IMPACTS := "Impacts"
const BUS_ENV := "Environment"
const BUS_UI := "UI"
const BUS_VEHICLES := "Vehicles"

var _pool_2d: Array[AudioStreamPlayer] = []
var _pool_3d: Array[AudioStreamPlayer3D] = []
var _idx_2d: int = 0
var _idx_3d: int = 0
var _buses_ready: bool = false

var volume_weapons_db: float = 0.0
var volume_impacts_db: float = -2.0
var volume_ui_db: float = -4.0
var volume_env_db: float = -6.0
var volume_vehicles_db: float = 0.0


func _ready() -> void:
	_ensure_buses()
	_build_pools()
	_apply_bus_volumes()


func _ensure_buses() -> void:
	if _buses_ready:
		return
	var needed := [BUS_WEAPONS, BUS_IMPACTS, BUS_ENV, BUS_UI, BUS_VEHICLES]
	for bus_name in needed:
		if AudioServer.get_bus_index(bus_name) == -1:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")
	_buses_ready = true


func _build_pools() -> void:
	for i in POOL_2D:
		var p := AudioStreamPlayer.new()
		p.bus = BUS_UI
		p.volume_db = -4.0
		add_child(p)
		_pool_2d.append(p)
	for i in POOL_3D:
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = BUS_WEAPONS
		p3.volume_db = -4.0
		p3.max_distance = 80.0
		p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p3.unit_size = 4.0
		add_child(p3)
		_pool_3d.append(p3)


func _apply_bus_volumes() -> void:
	_set_bus_vol(BUS_WEAPONS, volume_weapons_db)
	_set_bus_vol(BUS_IMPACTS, volume_impacts_db)
	_set_bus_vol(BUS_UI, volume_ui_db)
	_set_bus_vol(BUS_ENV, volume_env_db)
	_set_bus_vol(BUS_VEHICLES, volume_vehicles_db)


func _set_bus_vol(bus_name: String, db: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx >= 0:
		AudioServer.set_bus_volume_db(idx, db)


func set_bus_volume(bus_name: String, db: float) -> void:
	match bus_name:
		BUS_WEAPONS:
			volume_weapons_db = db
		BUS_IMPACTS:
			volume_impacts_db = db
		BUS_UI:
			volume_ui_db = db
		BUS_ENV:
			volume_env_db = db
		BUS_VEHICLES:
			volume_vehicles_db = db
	_set_bus_vol(bus_name, db)


func _next_2d() -> AudioStreamPlayer:
	var p := _pool_2d[_idx_2d]
	_idx_2d = (_idx_2d + 1) % _pool_2d.size()
	return p


func _next_3d() -> AudioStreamPlayer3D:
	var p := _pool_3d[_idx_3d]
	_idx_3d = (_idx_3d + 1) % _pool_3d.size()
	return p


func play_ui(kind: String, volume_db: float = -4.0) -> void:
	var p := _next_2d()
	p.bus = BUS_UI
	p.stream = SfxBank.get_stream_variant(kind)
	p.volume_db = volume_db
	p.pitch_scale = randf_range(0.97, 1.03)
	p.play()


func play_weapon(kind: String, world_pos: Vector3 = Vector3.ZERO, volume_db: float = -4.0) -> void:
	if world_pos == Vector3.ZERO:
		var p2 := _next_2d()
		p2.bus = BUS_WEAPONS
		p2.stream = SfxBank.get_stream_variant(kind)
		p2.volume_db = volume_db
		p2.pitch_scale = randf_range(0.96, 1.04)
		p2.play()
		return
	var p := _next_3d()
	p.bus = BUS_WEAPONS
	p.global_position = world_pos
	p.stream = SfxBank.get_stream_variant(kind)
	p.volume_db = volume_db
	p.pitch_scale = randf_range(0.96, 1.04)
	p.max_distance = 90.0
	p.play()


func play_impact(kind: String, world_pos: Vector3, volume_db: float = -6.0) -> void:
	var p := _next_3d()
	p.bus = BUS_IMPACTS
	p.global_position = world_pos
	p.stream = SfxBank.get_stream_variant(kind)
	p.volume_db = volume_db
	p.pitch_scale = randf_range(0.94, 1.06)
	p.max_distance = 50.0
	p.play()


static func impact_kind_from_collider(collider: Node) -> String:
	if collider == null:
		return "impact_concrete"
	var n := collider.name.to_lower()
	if collider.is_in_group("metal") or n.contains("metal") or n.contains("car") or n.contains("vehicle"):
		return "impact_metal"
	if collider.is_in_group("wood") or n.contains("wood") or n.contains("crate"):
		return "impact_wood"
	if collider.is_in_group("soft") or n.contains("body") or n.contains("flesh"):
		return "impact_soft"
	return "impact_concrete"
