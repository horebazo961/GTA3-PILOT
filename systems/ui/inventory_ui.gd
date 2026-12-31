class_name InventoryUI
extends CanvasLayer
## Inventario del jugador, abierto con la tecla E (Fase C).
## NO es una interfaz de mentira: cada botón llama a request_* de
## WeaponManager y la lista se reconstruye desde su estado real. Los datos
## que muestra son exactamente los que usa el combate.

signal opened()
signal closed()

var _open: bool = false
var _player: Node3D
var _manager: WeaponManager
var _list: VBoxContainer
var _built: bool = false
var _rebuild_queued: bool = false


func _ready() -> void:
	layer = 10
	visible = false
	_build()
	_built = true


## El jugador se enlaza aquí (deferido para que todo el árbol esté listo).
func setup(p_player: Node3D) -> void:
	_player = p_player
	_manager = p_player.get_node_or_null("WeaponManager") as WeaponManager
	if _manager != null and not _manager.inventory_changed.is_connected(refresh):
		_manager.inventory_changed.connect(refresh)
		_manager.weapon_changed.connect(func(_w: WeaponData) -> void: refresh())
		_manager.ammo_changed.connect(func(_id: String, _m: int, _r: int) -> void: refresh())
		_manager.item_changed.connect(func(_c: String, _i: String, _n: int) -> void: refresh())
	refresh()


func is_open() -> bool:
	return _open


func toggle() -> void:
	set_open(not _open)


func set_open(value: bool) -> void:
	if _open == value:
		return
	_open = value
	visible = value
	if value:
		refresh()
		opened.emit()
	else:
		closed.emit()


## Pide reconstruir la lista en el siguiente idle (seguro durante señales
## de botones: nunca libera el nodo que está emitiendo).
func refresh() -> void:
	if not _built or _list == null or _rebuild_queued:
		return
	_rebuild_queued = true
	call_deferred("_rebuild")


func _rebuild() -> void:
	_rebuild_queued = false
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()

	_add_label("── ARMAS ──")
	if _manager == null or _manager.owned.is_empty():
		_add_label("  (sin armas — recoge una en el distrito)")
	else:
		var slot := 1
		for w in _manager.owned:
			var equipped := _manager.get_current() == w
			var mag := 0
			var res := 0
			if equipped:
				mag = _manager.get_magazine()
				res = _manager.get_reserve()
			var btn := Button.new()
			var modo := "auto" if w.automatic else "semi"
			var shot_damage := int(round(w.damage * maxi(w.pellets, 1)))
			btn.text = "%d. %s  [%s]  %s · %d daño/disparo · %.1f°  |  cargador %d | reserva %d" % [
				slot, w.display_name, "EQUIPADA" if equipped else "equipar", modo, shot_damage, w.spread_deg, mag, res]
			btn.disabled = equipped
			btn.pressed.connect(_on_equip.bind(w.weapon_id))
			_list.add_child(btn)
			slot += 1
		if _manager.is_unarmed():
			var hint := Label.new()
			hint.text = "  (desarmado)"
			_list.add_child(hint)
		else:
			var unequip := Button.new()
			unequip.text = "Desequipar arma"
			unequip.pressed.connect(_on_unequip)
			_list.add_child(unequip)

	_add_label("── MUNICIÓN ──")
	if _manager != null:
		var ammo_snap: Dictionary = _manager.ammo.snapshot()
		var any_ammo := false
		for t in Ammunition.KNOWN_TYPES:
			var n := int(ammo_snap[t])
			if n > 0:
				any_ammo = true
			_add_label("  %s: %d" % [t, n])
		if not any_ammo:
			_add_label("  (recoge cajas de munición)")

	_add_label("── OBJETOS MÉDICOS ──")
	var med: Dictionary = {}
	if _manager != null:
		med = _manager.items["medical"]
	if med.is_empty():
		_add_label("  (sin botiquines)")
	else:
		for id in med:
			var def: Dictionary = WeaponManager.ITEMS.get(id, {})
			var btn_m := Button.new()
			btn_m.text = "%s x%d — Usar (+%d salud)" % [
				str(def.get("display", id)), int(med[id]), int(def.get("heal", 0))]
			btn_m.pressed.connect(_on_use.bind(id))
			_list.add_child(btn_m)

	_add_label("── CONSUMIBLES ──")
	_add_label("  (reservado)")
	_add_label("── OBJETOS ESPECIALES ──")
	_add_label("  (reservado)")
	_add_label("")
	_add_label("E cerrar · F recoger cerca · 1-6 cambiar de arma")


func _add_label(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", Color(0.85, 0.85, 0.88))
	_list.add_child(l)


func _on_equip(weapon_id: String) -> void:
	if _manager != null:
		_manager.request_equip_weapon(weapon_id)


func _on_unequip() -> void:
	if _manager != null:
		_manager.request_unequip_weapon()


func _on_use(item_id: String) -> void:
	if _manager != null:
		_manager.request_use_item(item_id)


func _build() -> void:
	# Fondo atenuado (bloquea clics al mundo)
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 60)
	margin.add_theme_constant_override("margin_right", 60)
	margin.add_theme_constant_override("margin_top", 40)
	margin.add_theme_constant_override("margin_bottom", 40)
	add_child(margin)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(760, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.09, 0.11, 0.96)
	style.border_color = Color(0.75, 0.6, 0.2)
	style.set_border_width_all(2)
	style.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "INVENTARIO"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(0.95, 0.85, 0.5))
	vbox.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Estado en vivo desde el sistema de combate"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_color_override("font_color", Color(0.6, 0.6, 0.65))
	vbox.add_child(subtitle)

	vbox.add_child(HSeparator.new())

	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 4)
	vbox.add_child(_list)
