class_name SfxBank
extends RefCounted
## Efectos de sonido ORIGINALES generados en memoria (PCM16 a 22050 Hz).
## El proyecto no tiene assets de audio de terceros (assets/audio/ vacío),
## así que estos breves WAV sintéticos cubren el feedback sonoro de la
## Fase D: disparo, disparo en vacío, recarga, recogida, curación y daño.

static var _cache: Dictionary = {}


static func get_stream(kind: String) -> AudioStreamWAV:
	if _cache.has(kind):
		return _cache[kind]
	var stream := _generate(kind)
	_cache[kind] = stream
	return stream


static func _generate(kind: String) -> AudioStreamWAV:
	var mix_rate := 22050
	var duration := 0.12
	match kind:
		"shot":
			duration = 0.09
		"dry":
			duration = 0.05
		"reload":
			duration = 0.14
		"pickup":
			duration = 0.15
		"heal":
			duration = 0.25
		"hurt":
			duration = 0.14
	var n := int(duration * mix_rate)
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		var t := float(i) / float(mix_rate)
		var s := 0.0
		match kind:
			"shot":
				# Ruido con caída exponencial + golpe grave.
				var env := exp(-t * 40.0)
				s = rng.randf_range(-1.0, 1.0) * env * 0.8
				s += sin(TAU * 90.0 * t) * exp(-t * 25.0) * 0.6
			"dry":
				# Clic seco de percutor.
				s = sin(TAU * 1400.0 * t) * exp(-t * 90.0) * 0.5
			"reload":
				# Dos clics (cargador + cerrojo).
				var click1 := sin(TAU * 900.0 * t) * exp(-maxf(t, 0.0) * 60.0) * 0.4
				var t2 := maxf(t - 0.07, 0.0)
				var click2 := sin(TAU * 700.0 * t2) * exp(-t2 * 60.0) * 0.4
				s = click1 + (click2 if t >= 0.07 else 0.0)
			"pickup":
				# Barrido ascendente alegre.
				var f := lerpf(500.0, 950.0, t / duration)
				s = sin(TAU * f * t) * 0.45 * (1.0 - t / duration * 0.5)
			"heal":
				# Barrido suave más largo.
				var fh := lerpf(380.0, 720.0, t / duration)
				s = sin(TAU * fh * t) * 0.4 * (1.0 - t / duration)
			"hurt":
				# Zumbido grave corto.
				s = sin(TAU * 220.0 * t) * exp(-t * 18.0) * 0.55
		var v := int(clampf(s, -1.0, 1.0) * 32767.0)
		bytes[i * 2] = v & 0xFF
		bytes[i * 2 + 1] = (v >> 8) & 0xFF
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = mix_rate
	stream.stereo = false
	stream.data = bytes
	return stream
