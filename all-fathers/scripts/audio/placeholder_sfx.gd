class_name PlaceholderSfx
## Generates simple placeholder sound effects in code, so the prototype
## needs no audio files. Replace them later by assigning real recordings
## (e.g. .ogg files in res://assets/audio/) to the AudioStreamPlayers.

const MIX_RATE: int = 22050


static func bite_bell() -> AudioStreamWAV:
	# Two bright "ting-ting" strikes, like a bite alarm bell on a rod.
	var out := PackedFloat32Array()
	out.resize(int(MIX_RATE * 0.7))
	for strike in [0.0, 0.18]:
		var start: int = int(strike * MIX_RATE)
		for i in range(start, out.size()):
			var t: float = float(i - start) / MIX_RATE
			var env: float = exp(-t * 9.0)
			out[i] += 0.35 * env * (sin(TAU * 1568.0 * t) + 0.4 * sin(TAU * 4330.0 * t))
	return _to_stream(out)


static func splash(duration: float = 0.45, brightness: float = 0.35) -> AudioStreamWAV:
	var out := PackedFloat32Array()
	out.resize(int(MIX_RATE * duration))
	var low: float = 0.0
	for i in out.size():
		var t: float = float(i) / out.size()
		low += (randf_range(-1.0, 1.0) - low) * brightness
		out[i] = low * 0.9 * pow(1.0 - t, 2.5) * minf(1.0, t * 60.0)
	return _to_stream(out)


static func whoosh(duration: float = 0.4) -> AudioStreamWAV:
	var out := PackedFloat32Array()
	out.resize(int(MIX_RATE * duration))
	var low: float = 0.0
	for i in out.size():
		var t: float = float(i) / out.size()
		low += (randf_range(-1.0, 1.0) - low) * lerpf(0.05, 0.4, t)
		out[i] = low * 0.6 * sin(PI * t)
	return _to_stream(out)


static func plip() -> AudioStreamWAV:
	var out := PackedFloat32Array()
	out.resize(int(MIX_RATE * 0.12))
	var phase: float = 0.0
	for i in out.size():
		var t: float = float(i) / out.size()
		phase += TAU * lerpf(900.0, 420.0, t) / MIX_RATE
		out[i] = 0.4 * sin(phase) * (1.0 - t)
	return _to_stream(out)


static func catch_jingle() -> AudioStreamWAV:
	var notes: Array[float] = [523.3, 659.3, 784.0, 1046.5]
	var note_len: int = int(MIX_RATE * 0.12)
	var out := PackedFloat32Array()
	out.resize(note_len * notes.size() + int(MIX_RATE * 0.4))
	for n in notes.size():
		var start: int = n * note_len
		var length: int = out.size() - start
		for i in length:
			var t: float = float(i) / MIX_RATE
			out[start + i] += 0.22 * exp(-t * 4.0) * sin(TAU * notes[n] * t)
	return _to_stream(out)


static func escape_bloop() -> AudioStreamWAV:
	var out := PackedFloat32Array()
	out.resize(int(MIX_RATE * 0.45))
	var phase: float = 0.0
	for i in out.size():
		var t: float = float(i) / out.size()
		phase += TAU * lerpf(330.0, 110.0, t) / MIX_RATE
		out[i] = 0.4 * sin(phase) * (1.0 - t)
	return _to_stream(out)


## Soft, looping lake ambience (gentle water and wind noise).
static func lake_ambience(duration: float = 4.0) -> AudioStreamWAV:
	var n: int = int(MIX_RATE * duration)
	var fade: int = int(MIX_RATE * 0.5)
	var raw := PackedFloat32Array()
	raw.resize(n + fade)
	var low: float = 0.0
	for i in raw.size():
		low += (randf_range(-1.0, 1.0) - low) * 0.02
		var swell: float = 0.6 + 0.4 * sin(TAU * float(i) / (MIX_RATE * 2.0))
		raw[i] = low * 2.5 * swell
	# Cross-fade the tail into the start so the loop has no click.
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		out[i] = raw[i]
	for i in fade:
		var w: float = float(i) / fade
		out[i] = raw[i] * w + raw[n + i] * (1.0 - w)
	return _to_stream(out, true)


## 1.0: looping forest river ambience: brighter rushing water with
## gurgles, a few bird calls and a soft insect drone. Louder than the calm
## lake on purpose (running water).
static func river_ambience(duration: float = 6.0) -> AudioStreamWAV:
	var n: int = int(MIX_RATE * duration)
	var fade: int = int(MIX_RATE * 0.5)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	var raw := PackedFloat32Array()
	raw.resize(n + fade)
	var low: float = 0.0
	var mid: float = 0.0
	var prev: float = 0.0
	for i in raw.size():
		var white: float = rng.randf_range(-1.0, 1.0)
		low += (white - low) * 0.05
		mid += (white - mid) * 0.35
		var hiss: float = mid - prev  # high-passed: the splashy part of running water
		prev = mid
		var t: float = float(i) / MIX_RATE
		var gurgle: float = 0.65 + 0.35 * sin(TAU * t * 0.7 + sin(TAU * t * 0.23) * 3.0)
		raw[i] = (low * 1.6 + hiss * 0.5 * gurgle) * 0.8
		# Insects (tonggeret-like): a faint pulsing high tone.
		raw[i] += sin(TAU * 4200.0 * t) * 0.012 * (0.5 + 0.5 * sin(TAU * 9.0 * t))
	# Bird calls: short falling whistles at a few fixed times.
	for call in [0.8, 2.6, 2.9, 4.4]:
		var start: int = int(call * MIX_RATE)
		var length: int = int(0.22 * MIX_RATE)
		var f0: float = rng.randf_range(2300.0, 3200.0)
		var phase: float = 0.0
		for k in length:
			if start + k >= raw.size():
				break
			var u: float = float(k) / length
			phase += TAU * lerpf(f0, f0 * 0.7, u) / MIX_RATE
			raw[start + k] += sin(phase) * 0.12 * sin(PI * u)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		out[i] = raw[i]
	for i in fade:
		var w: float = float(i) / fade
		out[i] = raw[i] * w + raw[n + i] * (1.0 - w)
	return _to_stream(out, true)


## Muffled, looping underwater ambience: a deep rumble with slow swells.
static func underwater_ambience(duration: float = 5.0) -> AudioStreamWAV:
	var n: int = int(MIX_RATE * duration)
	var fade: int = int(MIX_RATE * 0.6)
	var raw := PackedFloat32Array()
	raw.resize(n + fade)
	var low: float = 0.0
	var lower: float = 0.0
	for i in raw.size():
		low += (randf_range(-1.0, 1.0) - low) * 0.008
		lower += (low - lower) * 0.05
		var swell: float = 0.7 + 0.3 * sin(TAU * float(i) / (MIX_RATE * 2.5))
		raw[i] = lower * 9.0 * swell
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		out[i] = raw[i]
	for i in fade:
		var w: float = float(i) / fade
		out[i] = raw[i] * w + raw[n + i] * (1.0 - w)
	return _to_stream(out, true)


## A quick burst of bubbles (diving in, a fish striking).
static func bubbles(count: int = 9, duration: float = 0.7) -> AudioStreamWAV:
	var out := PackedFloat32Array()
	out.resize(int(MIX_RATE * duration))
	for b in count:
		var start: int = int(randf_range(0.0, duration * 0.75) * MIX_RATE)
		var length: int = int(randf_range(0.03, 0.07) * MIX_RATE)
		var f0: float = randf_range(500.0, 1400.0)
		var phase: float = 0.0
		for i in mini(length, out.size() - start):
			var t: float = float(i) / length
			phase += TAU * f0 * (1.0 + t * 0.8) / MIX_RATE
			out[start + i] += 0.22 * sin(phase) * sin(PI * t)
	return _to_stream(out)


static func _to_stream(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.data = data
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = samples.size()
	return stream
