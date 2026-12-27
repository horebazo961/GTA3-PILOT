class_name Ammunition
extends RefCounted
## Reservas de munición por tipo (Fase A). Solo lógica de stock, sin
## visuales. Estado que en multijugador vivirá en el servidor.

signal changed(ammo_type: String, reserve: int)

const KNOWN_TYPES: Array[String] = ["9mm", "556", "12ga"]

var _pools: Dictionary = {}


func _init() -> void:
	for t in KNOWN_TYPES:
		_pools[t] = 0


func reserve_of(ammo_type: String) -> int:
	return int(_pools.get(ammo_type, 0))


## Añade munición. Devuelve la reserva resultante o -1 si el tipo es
## desconocido o la cantidad no es válida.
func add(ammo_type: String, amount: int) -> int:
	if not KNOWN_TYPES.has(ammo_type) or amount <= 0:
		return -1
	_pools[ammo_type] = reserve_of(ammo_type) + amount
	changed.emit(ammo_type, reserve_of(ammo_type))
	return reserve_of(ammo_type)


## Consume munición solo si hay reserva suficiente.
func consume(ammo_type: String, amount: int) -> bool:
	if amount <= 0 or reserve_of(ammo_type) < amount:
		return false
	_pools[ammo_type] = reserve_of(ammo_type) - amount
	changed.emit(ammo_type, reserve_of(ammo_type))
	return true


func snapshot() -> Dictionary:
	var out := {}
	for t in KNOWN_TYPES:
		out[t] = reserve_of(t)
	return out


func total() -> int:
	var sum := 0
	for t in KNOWN_TYPES:
		sum += reserve_of(t)
	return sum
