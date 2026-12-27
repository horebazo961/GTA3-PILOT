extends SceneTree
## Pruebas automatizadas — Fase 2.1 Audio profesional.
## Ejecutar: godot --headless --path . -s res://tests/test_audio_phase21.gd

var _passes: int = 0
var _fails: Array[String] = []


func _initialize() -> void:
	_run()


func _ok(id: String, cond: bool, detail: String = "") -> void:
	if cond:
		_passes += 1
		print("PASS  %s" % id)
	else:
		_fails.append(id)
		print("FAIL  %s  %s" % [id, detail])


func _run() -> void:
	var shot := SfxBank.get_stream("shot")
	_ok("A01_legacy_shot", shot != null and shot is AudioStreamWAV, "stream=%s" % str(shot))
	var dry := SfxBank.get_stream("dry")
	_ok("A02_legacy_dry", dry != null)
	var reload := SfxBank.get_stream("reload")
	_ok("A03_legacy_reload", reload != null)
	var pistol := SfxBank.get_stream("shot_pistol")
	var rifle := SfxBank.get_stream("shot_rifle")
	var shotgun := SfxBank.get_stream("shot_shotgun")
	_ok("A04_shot_pistol", pistol != null and pistol.data.size() > 100)
	_ok("A05_shot_rifle", rifle != null and rifle.data.size() > 100)
	_ok("A06_shot_shotgun", shotgun != null and shotgun.data.size() > 100)
	_ok("A07_identity_distinct_lengths",
		pistol.data.size() != rifle.data.size() or rifle.data.size() != shotgun.data.size(),
		"p=%d r=%d s=%d" % [pistol.data.size(), rifle.data.size(), shotgun.data.size()])
	_ok("A08_kind_shot_pistol", SfxBank.kind_for_weapon_shot(0) == "shot_pistol")
	_ok("A09_kind_shot_rifle", SfxBank.kind_for_weapon_shot(1) == "shot_rifle")
	_ok("A10_kind_shot_shotgun", SfxBank.kind_for_weapon_shot(2) == "shot_shotgun")
	_ok("A11_kind_reload_rifle", SfxBank.kind_for_weapon_reload(1) == "reload_rifle")
	for k in ["impact_concrete", "impact_metal", "impact_wood", "impact_soft"]:
		var s := SfxBank.get_stream(k)
		_ok("A12_%s" % k, s != null and s.data.size() > 50)
	var v1 := SfxBank.get_stream_variant("shot_rifle")
	var v2 := SfxBank.get_stream_variant("shot_rifle")
	_ok("A13_variants", v1 != null and v2 != null)
	var kinds := SfxBank.known_kinds()
	_ok("A14_known_has_shot", "shot" in kinds and "shot_rifle" in kinds)
	_ok("A15_known_has_impact", "impact_metal" in kinds)
	_ok("A16_impact_default", AudioManager.impact_kind_from_collider(null) == "impact_concrete")
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in 4:
		await physics_frame
	var am = scene.get_node_or_null("AudioManager")
	_ok("A17_audio_manager_in_scene", am != null, "am=%s" % str(am))
	if am != null:
		am.play_ui("pickup")
		am.play_weapon("shot_pistol", Vector3(3, 1, 3))
		am.play_impact("impact_concrete", Vector3(5, 0, 5))
		_ok("A18_play_calls_no_crash", true)
	var wm = scene.get_node_or_null("Player/WeaponManager")
	_ok("A19_weapon_manager_present", wm != null)
	print("")
	print("RESULT  passes=%d  fails=%d" % [_passes, _fails.size()])
	for f in _fails:
		print("  FAIL: %s" % f)
	quit(0 if _fails.is_empty() else 1)
