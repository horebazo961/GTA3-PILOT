extends CanvasLayer
## HUD combate + marcador Deathmatch.

@onready var label: Label = $Margin/Label

var _player: CharacterBody3D
var _manager: WeaponManager
var _health: HealthComponent
var _hp_bar: ProgressBar
var _hp_text: Label
var _wpn_label: Label
var _reload_label: Label
var _hint_label: Label
var _inv_label: Label
var _match_label: Label
var _match_end_label: Label
var _protection_label: Label
var _mm_bound: bool = false
var _aiming_shown: bool = false

func _ready() -> void:
	_build_combat_ui()

func _process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	if player == null:
		label.text = "GTA3-PILOT - no player"
		return
	var pos := player.global_position
	var mm = get_tree().get_first_node_in_group("match_manager")
	# MatchManager lo crea GameBootstrap 2 frames después que el HUD: si se
	# intenta conectar en _bind_player la señal se pierde y la pantalla final
	# nunca aparece. Se enlaza en cuanto el nodo existe.
	if mm != null and not _mm_bound:
		_mm_bound = true
		if mm.has_signal("match_ended"):
			mm.match_ended.connect(_on_match_ended)
	# El marcador va en su propia línea (_match_label): antes se duplicaba aquí
	# y se superponía con la etiqueta centrada de arriba.
	label.text = "GTA3-PILOT  |  pos (%.1f, %.1f, %.1f)  |  V FPS/TPS  |  E vehiculo/inv  |  1-6 armas" % [
		pos.x, pos.y, pos.z]
	if _match_label != null and mm != null and mm.has_method("get_status_text"):
		_match_label.text = str(mm.get_status_text())
	if _protection_label != null and player.has_method("get_spawn_protection_remaining"):
		var remaining := float(player.call("get_spawn_protection_remaining"))
		_protection_label.visible = remaining > 0.0
		if remaining > 0.0:
			_protection_label.text = "PROTECCION DE RESPAWN  %.1f s" % remaining
	if _manager != null:
		var aim_now := _manager.is_aiming()
		if aim_now != _aiming_shown:
			_aiming_shown = aim_now
			_update_weapon_text()
	if _player == null:
		_bind_player(player)

func _bind_player(player: CharacterBody3D) -> void:
	_player = player
	_health = player.get_node_or_null("Health") as HealthComponent
	_manager = player.get_node_or_null("WeaponManager") as WeaponManager
	if _health != null:
		_health.changed.connect(_on_health_changed)
		_on_health_changed(_health.current, _health.max_health)
	if _manager != null:
		_manager.weapon_changed.connect(func(_w: WeaponData) -> void: _update_weapon_text())
		_manager.ammo_changed.connect(func(_id: String, _m: int, _r: int) -> void: _update_weapon_text())
		_manager.reload_changed.connect(_on_reload_changed)
		_manager.inventory_changed.connect(_update_inv_summary)
		_manager.item_changed.connect(func(_c: String, _i: String, _n: int) -> void: _update_inv_summary())
		_update_weapon_text()
		_update_inv_summary()
	if player.has_signal("interaction_hint_changed"):
		player.connect("interaction_hint_changed", Callable(_on_hint_changed))
		if player.has_method("get_interaction_hint"):
			_on_hint_changed(str(player.call("get_interaction_hint")))

func _on_health_changed(current: float, maximum: float) -> void:
	_hp_bar.max_value = maximum
	_hp_bar.value = current
	_hp_text.text = "%d / %d" % [int(ceil(current)), int(maximum)]

func _update_weapon_text() -> void:
	if _manager == null:
		return
	var wd := _manager.get_current()
	if wd == null:
		_wpn_label.text = "Desarmado"
	else:
		var modo := "AUTO" if wd.automatic else "SEMI"
		var shot_damage := int(round(wd.damage * maxi(wd.pellets, 1)))
		_wpn_label.text = "%s  [%s · %d daño]%s   |   cargador %d   |   reserva %d" % [
			wd.display_name, modo, shot_damage,
			"  [ADS]" if _manager.is_aiming() else "",
			_manager.get_magazine(), _manager.get_reserve()]

func _on_reload_changed(reloading: bool) -> void:
	_reload_label.visible = reloading

func _on_hint_changed(text: String) -> void:
	_hint_label.text = text

func _update_inv_summary() -> void:
	if _manager == null:
		return
	var s := _manager.get_inventory_summary()
	var parts: Array[String] = []
	parts.append("Armas %d" % int(s["weapons"]))
	var ammo: Dictionary = s["ammo"]
	for t in Ammunition.KNOWN_TYPES:
		if int(ammo[t]) > 0:
			parts.append("%s %d" % [t, int(ammo[t])])
	var med: Dictionary = s["medical"]
	for id in med:
		parts.append("Botiquines %d" % int(med[id]))
	_inv_label.text = "   |   ".join(parts)

func _build_combat_ui() -> void:
	_hp_bar = ProgressBar.new()
	_hp_bar.offset_left = 12.0
	_hp_bar.offset_top = 40.0
	_hp_bar.offset_right = 232.0
	_hp_bar.offset_bottom = 58.0
	_hp_bar.show_percentage = false
	_hp_bar.max_value = 100.0
	_hp_bar.value = 100.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.25, 0.75, 0.35)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.1, 0.1, 0.1, 0.8)
	_hp_bar.add_theme_stylebox_override("fill", fill)
	_hp_bar.add_theme_stylebox_override("background", bg)
	add_child(_hp_bar)
	_hp_text = Label.new()
	_hp_text.offset_left = 240.0
	_hp_text.offset_top = 38.0
	_hp_text.offset_right = 360.0
	_hp_text.offset_bottom = 60.0
	_hp_text.add_theme_color_override("font_color", Color(0.95, 0.95, 0.95))
	_hp_text.text = "100 / 100"
	add_child(_hp_text)
	_wpn_label = Label.new()
	_wpn_label.anchor_top = 1.0
	_wpn_label.anchor_bottom = 1.0
	_wpn_label.offset_left = 12.0
	_wpn_label.offset_top = -56.0
	_wpn_label.offset_right = 520.0
	_wpn_label.offset_bottom = -32.0
	_wpn_label.add_theme_font_size_override("font_size", 18)
	_wpn_label.add_theme_color_override("font_color", Color(0.95, 0.9, 0.7))
	_wpn_label.text = "Desarmado"
	add_child(_wpn_label)
	_reload_label = Label.new()
	_reload_label.anchor_top = 1.0
	_reload_label.anchor_bottom = 1.0
	_reload_label.offset_left = 12.0
	_reload_label.offset_top = -32.0
	_reload_label.offset_right = 520.0
	_reload_label.offset_bottom = -10.0
	_reload_label.add_theme_color_override("font_color", Color(1.0, 0.75, 0.3))
	_reload_label.text = "RECARGANDO..."
	_reload_label.visible = false
	add_child(_reload_label)
	_hint_label = Label.new()
	_hint_label.anchor_left = 0.5
	_hint_label.anchor_right = 0.5
	_hint_label.anchor_top = 1.0
	_hint_label.anchor_bottom = 1.0
	_hint_label.offset_left = -260.0
	_hint_label.offset_right = 260.0
	_hint_label.offset_top = -40.0
	_hint_label.offset_bottom = -16.0
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.add_theme_font_size_override("font_size", 18)
	_hint_label.add_theme_color_override("font_color", Color(0.6, 0.95, 0.6))
	_hint_label.text = ""
	add_child(_hint_label)
	_inv_label = Label.new()
	_inv_label.anchor_left = 1.0
	_inv_label.anchor_right = 1.0
	_inv_label.offset_left = -480.0
	_inv_label.offset_right = -12.0
	_inv_label.offset_top = 8.0
	_inv_label.offset_bottom = 36.0
	_inv_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_inv_label.add_theme_color_override("font_color", Color(0.85, 0.85, 0.9))
	_inv_label.text = "Armas 0"
	add_child(_inv_label)
	_match_label = Label.new()
	_match_label.anchor_left = 0.5
	_match_label.anchor_right = 0.5
	_match_label.offset_left = -300.0
	_match_label.offset_right = 300.0
	_match_label.offset_top = 40.0
	_match_label.offset_bottom = 68.0
	_match_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_match_label.add_theme_font_size_override("font_size", 18)
	_match_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	_match_label.text = "Deathmatch"
	add_child(_match_label)
	_protection_label = Label.new()
	_protection_label.anchor_left = 0.5
	_protection_label.anchor_right = 0.5
	_protection_label.offset_left = -180.0
	_protection_label.offset_right = 180.0
	_protection_label.offset_top = 76.0
	_protection_label.offset_bottom = 102.0
	_protection_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_protection_label.add_theme_font_size_override("font_size", 16)
	_protection_label.add_theme_color_override("font_color", Color(0.35, 0.9, 1.0))
	_protection_label.visible = false
	add_child(_protection_label)
	_match_end_label = Label.new()
	_match_end_label.anchor_left = 0.5
	_match_end_label.anchor_right = 0.5
	_match_end_label.anchor_top = 0.5
	_match_end_label.anchor_bottom = 0.5
	_match_end_label.offset_left = -300.0
	_match_end_label.offset_right = 300.0
	_match_end_label.offset_top = -40.0
	_match_end_label.offset_bottom = 40.0
	_match_end_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_match_end_label.add_theme_font_size_override("font_size", 28)
	_match_end_label.add_theme_color_override("font_color", Color(1, 1, 1))
	_match_end_label.visible = false
	add_child(_match_end_label)

func _on_match_ended(victory: bool, kills: int, deaths: int) -> void:
	if _match_end_label == null:
		return
	_match_end_label.visible = true
	_match_end_label.text = ("VICTORIA" if victory else "DERROTA") + "\nKills %d  |  Muertes %d\nEsc para liberar raton" % [kills, deaths]
