class_name WeaponManager
extends Node
## AUTORIDAD lógica del combate y el inventario (Fases C, D y F).
##
## Preparación multijugador: toda acción de juego entra por request_*.
## Hoy valida y ejecuta en local; en el futuro cada request_* será una RPC
## que el servidor valida antes de aplicar. El cliente jamás debe modificar
## salud, munición, armas ni eliminaciones por su cuenta: esa capacidad
## queda concentrada aquí (y aquí es donde vivirá el servidor).

signal weapon_changed(weapon_data: WeaponData)
signal ammo_changed(weapon_id: String, magazine: int, reserve: int)
signal reload_changed(reloading: bool)
signal inventory_changed()
signal item_changed(category: String, item_id: String, count: int)
signal pickup_accepted(kind: String, payload: Dictionary)
signal pickup_rejected(kind: String, payload: Dictionary, reason: String)

## Catálogo de objetos no arma. "consumable" y "special" quedan reservados.
const ITEMS := {
	"medkit": {"display": "Botiquín", "category": "medical", "heal": 40.0, "max": 5},
}

## Estado del inventario. Armas → owned; munición → Ammunition; el resto
## → items por categoría (medical/consumable/special).
var owned: Array[WeaponData] = []
var current_index: int = -1
var ammo := Ammunition.new()
var items: Dictionary = {"medical": {}, "consumable": {}, "special": {}}
## Cargador guardado por arma al cambiar/desequipar.
var magazines: Dictionary = {}

var _weapon_node: WeaponBase
var _shooter: CharacterBody3D
var _health: HealthComponent
var _player_sfx: AudioStreamPlayer


func setup(p_camera: Camera3D, p_shooter: CharacterBody3D, p_health: HealthComponent) -> void:
	_shooter = p_shooter
	_health = p_health
	var pivot := p_camera.get_parent() as Node3D
	_weapon_node = WeaponBase.new()
	_weapon_node.name = "WeaponBase"
	pivot.add_child(_weapon_node)
	_weapon_node.setup(p_shooter, ammo)
	_weapon_node.fired.connect(func(_id: String, _mag: int) -> void: _emit_ammo())
	_weapon_node.reload_started.connect(func(_id: String, _t: float) -> void: reload_changed.emit(true))
	_weapon_node.reload_finished.connect(func(_id: String, _mag: int) -> void:
		reload_changed.emit(false)
		_emit_ammo())
	_player_sfx = AudioStreamPlayer.new()
	_player_sfx.volume_db = -6.0
	add_child(_player_sfx)
	_emit_ammo()


# ------------------------------------------------------------------ consultas

func is_unarmed() -> bool:
	return _weapon_node == null or _weapon_node.data == null or current_index < 0


func get_current() -> WeaponData:
	if current_index < 0 or current_index >= owned.size():
		return null
	return owned[current_index]


func get_magazine() -> int:
	return 0 if is_unarmed() else _weapon_node.magazine


func get_reserve() -> int:
	var wd := get_current()
	return 0 if wd == null else ammo.reserve_of(wd.ammo_type)


func has_weapon(weapon_id: String) -> bool:
	for w in owned:
		if w.weapon_id == weapon_id:
			return true
	return false


## Slot 1-based del arma (0 si no está en el inventario).
func slot_of(weapon_id: String) -> int:
	for i in owned.size():
		if owned[i].weapon_id == weapon_id:
			return i + 1
	return 0


## Resumen para HUD y pruebas: cinco categorías diferenciadas.
func get_inventory_summary() -> Dictionary:
	return {
		"weapons": owned.size(),
		"ammo": ammo.snapshot(),
		"medical": items["medical"].duplicate(),
		"consumable": items["consumable"].duplicate(),
		"special": items["special"].duplicate(),
	}


# ------------------------------------------------- API request_* (futuras RPC)

## Recoge un pickup. kind: "weapon" | "ammo" | "medical" | "consumable" |
## "special". Valida TODO el payload: el futuro servidor hará lo mismo.
func request_pickup(kind: String, payload: Dictionary) -> bool:
	match kind:
		"weapon":
			var wid := str(payload.get("weapon_id", ""))
			var wd := WeaponData.by_id(wid)
			if wd == null:
				pickup_rejected.emit(kind, payload, "unknown_weapon")
				return false
			if has_weapon(wid):
				pickup_rejected.emit(kind, payload, "already_owned")
				return false
			owned.append(wd)
			# El arma se encuentra con el cargador lleno.
			magazines[wid] = wd.magazine_size
			var auto_equip := current_index < 0
			if auto_equip:
				current_index = owned.size() - 1
				_weapon_node.equip(wd, wd.magazine_size)
				weapon_changed.emit(wd)
			_emit_ammo()
			inventory_changed.emit()
			_play_sfx("pickup")
			pickup_accepted.emit(kind, payload)
			return true
		"ammo":
			var at := str(payload.get("ammo_type", ""))
			var n := int(payload.get("amount", 0))
			if not Ammunition.KNOWN_TYPES.has(at) or n <= 0 or n > 500:
				pickup_rejected.emit(kind, payload, "invalid_ammo")
				return false
			ammo.add(at, n)
			_emit_ammo()
			inventory_changed.emit()
			_play_sfx("pickup")
			pickup_accepted.emit(kind, payload)
			return true
		"medical", "consumable", "special":
			var iid := str(payload.get("item_id", ""))
			var n2 := int(payload.get("amount", 1))
			var def: Dictionary = ITEMS.get(iid, {})
			if def.is_empty() or str(def.get("category", "")) != kind or n2 <= 0:
				pickup_rejected.emit(kind, payload, "unknown_item")
				return false
			var count := int(items[kind].get(iid, 0))
			var limit := int(def.get("max", 99))
			if count + n2 > limit:
				pickup_rejected.emit(kind, payload, "limit_reached")
				return false
			items[kind][iid] = count + n2
			item_changed.emit(kind, iid, items[kind][iid])
			inventory_changed.emit()
			_play_sfx("pickup")
			pickup_accepted.emit(kind, payload)
			return true
	pickup_rejected.emit(kind, payload, "unknown_kind")
	return false


func request_equip_weapon(weapon_id: String) -> bool:
	var idx := -1
	for i in owned.size():
		if owned[i].weapon_id == weapon_id:
			idx = i
			break
	if idx < 0:
		return false
	if idx == current_index:
		return true
	if not is_unarmed():
		magazines[_weapon_node.data.weapon_id] = _weapon_node.magazine
		var was_reloading := _weapon_node.is_reloading()
		_weapon_node.unequip()
		if was_reloading:
			reload_changed.emit(false)
	current_index = idx
	var wd := owned[idx]
	_weapon_node.equip(wd, int(magazines.get(wd.weapon_id, wd.magazine_size)))
	weapon_changed.emit(wd)
	_emit_ammo()
	return true


func request_unequip_weapon() -> bool:
	if is_unarmed():
		return false
	magazines[_weapon_node.data.weapon_id] = _weapon_node.magazine
	var was_reloading := _weapon_node.is_reloading()
	_weapon_node.unequip()
	current_index = -1
	if was_reloading:
		reload_changed.emit(false)
	weapon_changed.emit(null)
	_emit_ammo()
	return true


## Cambio rápido por tecla 1/2/3 (slots 1-based).
func request_switch_slot(slot: int) -> bool:
	if slot < 1 or slot > owned.size():
		return false
	return request_equip_weapon(owned[slot - 1].weapon_id)


## Disparo. La cámara provee origen y dirección; la validación de estado
## (equipado, cargador, recarga, cadencia) ocurre en WeaponBase.
func request_fire(from: Vector3, dir: Vector3, aim_factor: float = 1.0) -> Dictionary:
	if is_unarmed():
		return {"ok": false, "reason": "unarmed"}
	return _weapon_node.try_fire(from, dir, aim_factor)


func request_reload() -> bool:
	if is_unarmed():
		return false
	return _weapon_node.start_reload()


## Usa un objeto del inventario (botiquines hoy; consumibles/especiales
## reservados). Solo el servidor podrá curar en el futuro.
func request_use_item(item_id: String) -> bool:
	var def: Dictionary = ITEMS.get(item_id, {})
	if def.is_empty():
		return false
	var cat := str(def.get("category", ""))
	var count := int(items.get(cat, {}).get(item_id, 0))
	if count <= 0:
		return false
	if cat == "medical":
		if _health == null or not _health.is_alive():
			return false
		if _health.current >= _health.max_health:
			return false
		items[cat][item_id] = count - 1
		_health.heal(float(def.get("heal", 0.0)))
		item_changed.emit(cat, item_id, items[cat][item_id])
		inventory_changed.emit()
		_play_sfx("heal")
		return true
	# consumible/especial: sin definiciones aún (reservado).
	return false


# ------------------------------------------------------------------ internas

func _emit_ammo() -> void:
	var wd := get_current()
	if wd == null:
		ammo_changed.emit("", 0, 0)
	else:
		ammo_changed.emit(wd.weapon_id, _weapon_node.magazine, ammo.reserve_of(wd.ammo_type))


func _play_sfx(kind: String) -> void:
	_player_sfx.stream = SfxBank.get_stream(kind)
	_player_sfx.play()
