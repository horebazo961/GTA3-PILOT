class_name HealthComponent
extends Node
## Salud de una entidad. Interfaz de daño compartida por jugador y futuros
## NPC (PvE). El modelo visual no participa: DamageSystem la usa tal cual.

signal changed(current: float, maximum: float)
signal damaged(amount: float, source: Node)
signal healed(amount: float)
signal died(source: Node)

@export var max_health: float = 100.0

var current: float = 0.0
var _dead_emitted: bool = false


func _ready() -> void:
	current = max_health
	add_to_group("damageable")
	changed.emit(current, max_health)


func is_alive() -> bool:
	return current > 0.0


func apply_damage(amount: float, source: Node = null) -> bool:
	if amount <= 0.0 or not is_alive():
		return false
	current = maxf(current - amount, 0.0)
	damaged.emit(amount, source)
	changed.emit(current, max_health)
	if current <= 0.0 and not _dead_emitted:
		_dead_emitted = true
		died.emit(source)
	return true


## Curación respetando el tope de salud. Devuelve la cantidad aplicada.
func heal(amount: float) -> float:
	if amount <= 0.0 or not is_alive():
		return 0.0
	var before := current
	current = minf(current + amount, max_health)
	var applied := current - before
	if applied > 0.0:
		healed.emit(applied)
		changed.emit(current, max_health)
	return applied


## Restaura la salud al máximo (respawn). Reabre el estado de muerte.
func reset_to_full() -> void:
	current = max_health
	_dead_emitted = false
	changed.emit(current, max_health)
