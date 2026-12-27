class_name SfxBank
extends RefCounted

const MIX_RATE := 22050
const MAX_CACHE := 48

static var _cache: Dictionary = {}
static var _variant_counter: Dictionary = {}

static func get_stream(kind: String) -> AudioStreamWAV:
	var key := _normalize_kind(kind)
	if _cache.has(key):
		return _cache[key]
	var stream := _generate(key, 0)
	if _cache.size() < MAX_CACHE:
		_cache[key] = stream
	return stream

static func get_stream_variant(kind: String) -> AudioStreamWAV:
	var key := _normalize_kind(kind)
	var n: int = int(_variant_counter.get(key, 0))
	_variant_counter[key] = (n + 1) % 7
	if n == 0 and _cache.has(key):
		return _cache[key]
	return _generate(key, n)

static func clear_cache() -> void:
	_cache.clear()
	_variant_counter.clear()

static func known_kinds() -> PackedStringArray:
	return PackedStringArray([
		"shot", "shot_pistol", "shot_rifle", "shot_shotgun",
		"dry", "dry_fire", "empty_click",
		"reload", "reload_pistol", "reload_rifle", "reload_shotgun",
		"mag_out", "mag_in", "bolt",
		"pickup", "heal", "hurt",
		"equip", "unequip",
		"impact_concrete", "impact_metal", "impact_wood", "impact_soft",
	])

static func kind_for_weapon_shot(category: int) -> String:
	match category:
		1: return "shot_rifle"
		2: return "shot_shotgun"
		_: return "shot_pistol"

static func kind_for_weapon_reload(category: int) -> String:
	match category:
		1: return "reload_rifle"
		2: return "reload_shotgun"
		_: return "reload_pistol"

static func _normalize_kind(kind: String) -> String:
	match kind:
		"shot": return "shot_pistol"
		"dry": return "dry_fire"
		"reload": return "reload_pistol"
		_: return kind

static func _generate(kind: String, variant: int) -> AudioStreamWAV:
	var duration := 0.12
	match kind:
		"shot_pistol": duration = 0.14
		"shot_rifle": duration = 0.11
		"shot_shotgun": duration = 0.22
		"dry_fire", "empty_click": duration = 0.06
		"reload_pistol": duration = 0.28
		"reload_rifle": duration = 0.36
		"reload_shotgun": duration = 0.42
		"mag_out", "mag_in", "bolt": duration = 0.10
		"pickup": duration = 0.16
		"heal": duration = 0.28
		"hurt": duration = 0.16
		"equip", "unequip": duration = 0.12
		"impact_concrete": duration = 0.09
		"impact_metal": duration = 0.08
		"impact_wood": duration = 0.10
		"impact_soft": duration = 0.07
	var n := int(duration * MIX_RATE)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(hash(kind) + variant * 7919 + 90210)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		var t := float(i) / float(MIX_RATE)
		var s := _sample(kind, t, duration, rng, variant)
		s = tanh(s * 1.15) * 0.92
		var v := int(clampf(s, -1.0, 1.0) * 32767.0)
		bytes[i * 2] = v & 0xFF
		bytes[i * 2 + 1] = (v >> 8) & 0xFF
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.data = bytes
	return stream

static func _sample(kind: String, t: float, duration: float, rng: RandomNumberGenerator, variant: int) -> float:
	match kind:
		"shot_pistol": return _shot_pistol(t, rng, variant)
		"shot_rifle": return _shot_rifle(t, rng, variant)
		"shot_shotgun": return _shot_shotgun(t, rng, variant)
		"dry_fire", "empty_click": return _dry_fire(t, rng)
		"reload_pistol": return _reload_layered(t, duration, 900.0, 620.0, 0.08, 0.16, rng)
		"reload_rifle": return _reload_layered(t, duration, 780.0, 520.0, 0.10, 0.22, rng)
		"reload_shotgun": return _reload_shotgun(t, duration, rng)
		"mag_out": return _click(t, 650.0, 55.0, 0.35, rng)
		"mag_in": return _click(t, 880.0, 70.0, 0.4, rng)
		"bolt": return _click(t, 1100.0, 90.0, 0.45, rng)
		"pickup": return _sweep(t, duration, 480.0, 980.0, 0.42)
		"heal": return _sweep(t, duration, 360.0, 760.0, 0.38)
		"hurt": return sin(TAU * 200.0 * t) * exp(-t * 16.0) * 0.55 + rng.randf_range(-0.15, 0.15) * exp(-t * 30.0)
		"equip": return _click(t, 520.0, 40.0, 0.3, rng) + _click(maxf(t - 0.04, 0.0), 740.0, 50.0, 0.25, rng)
		"unequip": return _click(t, 480.0, 35.0, 0.28, rng)
		"impact_concrete": return _impact(t, 0.55, 90.0, 1800.0, rng)
		"impact_metal": return _impact_metal(t, rng)
		"impact_wood": return _impact(t, 0.45, 120.0, 900.0, rng) * 0.9
		"impact_soft": return rng.randf_range(-1.0, 1.0) * exp(-t * 55.0) * 0.35
		_: return rng.randf_range(-0.3, 0.3) * exp(-t * 40.0)

static func _shot_pistol(t: float, rng: RandomNumberGenerator, variant: int) -> float:
	var env_body := exp(-t * 28.0)
	var env_tail := exp(-t * 12.0)
	var noise := rng.randf_range(-1.0, 1.0)
	var body := sin(TAU * (110.0 + variant * 3.0) * t) * env_body * 0.55
	var crack := noise * exp(-t * 55.0) * 0.7
	var tail := sin(TAU * 70.0 * t) * env_tail * 0.25
	return crack + body + tail

static func _shot_rifle(t: float, rng: RandomNumberGenerator, variant: int) -> float:
	var env := exp(-t * 32.0)
	var noise := rng.randf_range(-1.0, 1.0)
	var crack := noise * exp(-t * 70.0) * 0.75
	var body := sin(TAU * (160.0 + variant * 4.0) * t) * env * 0.4
	var mid := sin(TAU * 420.0 * t) * exp(-t * 45.0) * 0.22
	var tail := sin(TAU * 85.0 * t) * exp(-t * 14.0) * 0.2
	return crack + body + mid + tail

static func _shot_shotgun(t: float, rng: RandomNumberGenerator, variant: int) -> float:
	var boom := sin(TAU * (55.0 + variant * 2.0) * t) * exp(-t * 10.0) * 0.7
	var noise := rng.randf_range(-1.0, 1.0) * exp(-t * 18.0) * 0.65
	var shell := sin(TAU * 280.0 * t) * exp(-t * 25.0) * 0.25
	var tail := rng.randf_range(-0.4, 0.4) * exp(-t * 8.0) * 0.3
	return boom + noise + shell + tail

static func _dry_fire(t: float, rng: RandomNumberGenerator) -> float:
	var click := sin(TAU * 1450.0 * t) * exp(-t * 95.0) * 0.55
	var thock := sin(TAU * 320.0 * t) * exp(-t * 60.0) * 0.2
	return click + thock + rng.randf_range(-0.05, 0.05) * exp(-t * 80.0)

static func _reload_layered(t: float, _duration: float, f1: float, f2: float, t_mag: float, t_bolt: float, rng: RandomNumberGenerator) -> float:
	var s := 0.0
	if t < t_mag + 0.05:
		s += _click(t, f1 * 0.7, 50.0, 0.3, rng)
	var t2 := maxf(t - t_mag, 0.0)
	if t >= t_mag and t < t_bolt:
		s += _click(t2, f1, 65.0, 0.4, rng)
	var t3 := maxf(t - t_bolt, 0.0)
	if t >= t_bolt:
		s += _click(t3, f2, 55.0, 0.35, rng)
		s += sin(TAU * 200.0 * t3) * exp(-t3 * 30.0) * 0.15
	return s

static func _reload_shotgun(t: float, _duration: float, rng: RandomNumberGenerator) -> float:
	var s := 0.0
	var times := [0.04, 0.14, 0.24]
	for i in times.size():
		var tt: float = maxf(t - float(times[i]), 0.0)
		if t >= float(times[i]):
			s += _click(tt, 600.0 + i * 40.0, 50.0, 0.32, rng)
	var close_t := maxf(t - 0.34, 0.0)
	if t >= 0.34:
		s += sin(TAU * 180.0 * close_t) * exp(-close_t * 20.0) * 0.35
		s += rng.randf_range(-0.2, 0.2) * exp(-close_t * 35.0)
	return s

static func _click(t: float, freq: float, decay: float, amp: float, rng: RandomNumberGenerator) -> float:
	if t < 0.0:
		return 0.0
	return sin(TAU * freq * t) * exp(-t * decay) * amp + rng.randf_range(-0.08, 0.08) * exp(-t * decay * 1.5) * amp

static func _sweep(t: float, duration: float, f0: float, f1: float, amp: float) -> float:
	var u := clampf(t / maxf(duration, 0.001), 0.0, 1.0)
	var f := lerpf(f0, f1, u)
	var env := 1.0 - u * 0.55
	return sin(TAU * f * t) * amp * env

static func _impact(t: float, body_amp: float, body_f: float, noise_decay: float, rng: RandomNumberGenerator) -> float:
	var body := sin(TAU * body_f * t) * exp(-t * 35.0) * body_amp
	var noise := rng.randf_range(-1.0, 1.0) * exp(-t * noise_decay * 0.04) * 0.5
	return body + noise

static func _impact_metal(t: float, rng: RandomNumberGenerator) -> float:
	var ring := sin(TAU * 2200.0 * t) * exp(-t * 40.0) * 0.35
	var ring2 := sin(TAU * 3400.0 * t) * exp(-t * 55.0) * 0.2
	var body := sin(TAU * 400.0 * t) * exp(-t * 50.0) * 0.25
	var noise := rng.randf_range(-1.0, 1.0) * exp(-t * 70.0) * 0.3
	return ring + ring2 + body + noise
