class_name Sfx
## Procedurally synthesised sounds (guns, explosions, groans, screams) — bm has no gun audio.

const RATE := 22050


static func build() -> Dictionary:
	var d := {}
	d["mg"] = _shot(0.2, 26.0, 85.0, 0.55, 0.5, 0.7, 1)
	d["shotgun"] = _shot(0.7, 7.5, 55.0, 1.0, 0.32, 0.9, 2)
	d["vulcan"] = _shot(0.1, 40.0, 120.0, 0.35, 0.6, 0.55, 3)
	d["impaler"] = _mix(_shot(0.3, 14.0, 160.0, 0.6, 0.22, 0.4, 4), _ring(0.6, [880.0, 1310.0, 1990.0], 7.0, 0.35))
	d["mortar"] = _shot(0.35, 12.0, 65.0, 1.0, 0.12, 0.25, 5)
	d["rocket"] = _whoosh(0.7, 6)
	d["explosion"] = _shot(1.8, 2.4, 38.0, 1.0, 0.07, 0.6, 7)
	d["small_boom"] = _shot(0.8, 5.0, 60.0, 0.9, 0.12, 0.5, 8)
	d["beam"] = _beam(0.5)
	d["spin"] = _spin(0.45)
	d["hook"] = _mix(_shot(0.12, 35.0, 300.0, 0.3, 0.5, 0.5, 9), _ring(0.4, [620.0, 1480.0], 10.0, 0.3))
	d["kick"] = _shot(0.25, 18.0, 70.0, 1.0, 0.1, 0.1, 10)
	d["dryfire"] = _ring(0.08, [2400.0, 3100.0], 60.0, 0.4)
	d["pad"] = _sweep(0.6, 120.0, 900.0)
	d["ricochet"] = _ring(0.35, [2600.0, 3900.0, 5200.0], 12.0, 0.45)
	d["saw"] = _sweep(0.5, 500.0, 1400.0, true)
	d["heartbeat"] = _heartbeat()
	d["pickup"] = _sweep(0.18, 500.0, 1100.0)
	d["nova"] = _mix(_shot(1.0, 4.0, 40.0, 1.0, 0.1, 0.3, 11), _sweep(0.9, 900.0, 60.0))
	for i in 6:
		d["groan_%d" % i] = _voice(1.1 + i * 0.12, 70.0 + i * 11.0, [380.0, 820.0], 90 + i, 0.25)
	d["scream"] = _voice(0.9, 520.0, [1100.0, 2600.0], 200, 0.7)
	d["shriek"] = _voice(1.2, 340.0, [900.0, 2200.0], 201, 0.9)
	d["roar"] = _voice(2.4, 46.0, [260.0, 640.0], 202, 0.5)
	d["bigroar"] = _voice(3.2, 34.0, [200.0, 520.0], 203, 0.6)
	d["casing"] = _ring(0.22, [3150.0, 4720.0, 6380.0], 22.0, 0.3)
	d["tick"] = _ring(0.06, [1900.0, 3800.0], 70.0, 0.5)
	d["killtick"] = _mix(_ring(0.16, [1250.0, 2500.0, 3740.0], 26.0, 0.5), _shot(0.12, 40.0, 220.0, 0.4, 0.3, 0.3, 12))
	d["bell"] = _ring(7.0, [49.0, 98.0, 117.5, 147.0, 196.0, 262.0, 391.0], 0.5, 0.95)
	d["gurgle"] = _voice(0.8, 60.0, [300.0, 700.0], 204, 0.9)
	return d


static func _wav(s: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(s.size() * 2)
	for i in s.size():
		bytes.encode_s16(i * 2, int(clampf(s[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = s.size()
	return w


static func _samples(w: AudioStreamWAV) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(w.data.size() / 2)
	for i in out.size():
		out[i] = w.data.decode_s16(i * 2) / 32000.0
	return out


static func _mix(a: AudioStreamWAV, b: AudioStreamWAV) -> AudioStreamWAV:
	var sa := _samples(a)
	var sb := _samples(b)
	var n := maxi(sa.size(), sb.size())
	var o := PackedFloat32Array()
	o.resize(n)
	for i in n:
		o[i] = (sa[i] if i < sa.size() else 0.0) + (sb[i] if i < sb.size() else 0.0)
	return _wav(o)


## Gunshot: filtered noise burst + transient crack + pitch-dropping body thump.
static func _shot(length: float, decay: float, body_hz: float, body_amt: float, lp: float, crack: float, seed: int) -> AudioStreamWAV:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	var n := int(length * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var f := 0.0
	var f2 := 0.0
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var nz := r.randf_range(-1.0, 1.0)
		f += (nz - f) * lp
		f2 += (f - f2) * lp
		var hz := body_hz * (1.0 + 2.5 * exp(-t * 28.0))
		ph += hz / RATE
		var v := f2 * exp(-t * decay) * 1.6
		v += nz * exp(-t * 70.0) * crack
		v += sin(ph * TAU) * exp(-t * decay * 0.6) * body_amt
		s[i] = tanh(v * 1.4) * 0.85
	return _wav(s)


static func _ring(length: float, freqs: Array, decay: float, amp: float) -> AudioStreamWAV:
	var n := int(length * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for f in freqs:
			v += sin(TAU * float(f) * t)
		s[i] = v / freqs.size() * exp(-t * decay) * amp
	return _wav(s)


static func _sweep(length: float, f0: float, f1: float, buzzy := false) -> AudioStreamWAV:
	var n := int(length * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / n
		ph += lerpf(f0, f1, t) / RATE
		var w := sin(ph * TAU) if not buzzy else (fmod(ph, 1.0) * 2.0 - 1.0)
		s[i] = w * sin(PI * t) * 0.45
	return _wav(s)


static func _whoosh(length: float, seed: int) -> AudioStreamWAV:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	var n := int(length * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var f := 0.0
	for i in n:
		var t := float(i) / n
		f += (r.randf_range(-1, 1) - f) * lerpf(0.05, 0.4, t)
		s[i] = f * sin(PI * minf(t * 3.0, 1.0)) * (1.0 - t) * 2.2
	return _wav(s)


static func _beam(length: float) -> AudioStreamWAV:
	var r := RandomNumberGenerator.new()
	r.seed = 77
	var n := int(length * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / RATE
		var v := sin(TAU * 55.0 * t) * 0.5 + sin(TAU * 110.0 * t) * 0.3 + sin(TAU * 166.0 * t + sin(TAU * 6.0 * t)) * 0.25
		v += r.randf_range(-0.15, 0.15)
		s[i] = tanh(v * 1.5) * 0.45
	return _wav(s, true)


static func _spin(length: float) -> AudioStreamWAV:
	var n := int(length * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / n
		ph += lerpf(30.0, 160.0, t) / RATE
		s[i] = (fmod(ph, 1.0) * 2.0 - 1.0) * 0.25 * t
	return _wav(s)


static func _heartbeat() -> AudioStreamWAV:
	var n := int(0.9 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for beat in [0.0, 0.22]:
			var bt: float = t - beat
			if bt > 0.0:
				v += sin(TAU * 48.0 * bt) * exp(-bt * 22.0)
		s[i] = v * 0.8
	return _wav(s)


## Vocal-ish creature sound: sawtooth glottal source through two swept resonant filters.
static func _voice(length: float, base_hz: float, formants: Array, seed: int, rasp: float) -> AudioStreamWAV:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	var n := int(length * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	var lows := [0.0, 0.0]
	var bands := [0.0, 0.0]
	var wob := r.randf_range(0.0, TAU)
	for i in n:
		var t := float(i) / RATE
		var u := t / length
		var env := sin(PI * minf(u * 1.6, 1.0)) * (1.0 - u * 0.5)
		var vib := 1.0 + 0.05 * sin(TAU * 5.5 * t + wob) + 0.18 * sin(TAU * 0.6 * t + wob) - 0.2 * u
		ph += base_hz * vib / RATE
		var src := (fmod(ph, 1.0) * 2.0 - 1.0) + r.randf_range(-rasp, rasp)
		var out := 0.0
		for k in 2:
			var fc: float = float(formants[k]) * (1.0 + 0.25 * sin(TAU * 0.9 * t + k + wob))
			var f := 2.0 * sin(PI * minf(fc, RATE * 0.2) / RATE)
			lows[k] += f * bands[k]
			var high: float = src - lows[k] - 0.18 * bands[k]
			bands[k] += f * high
			out += bands[k]
		s[i] = tanh(out * 0.35 * env)
	return _wav(s)
