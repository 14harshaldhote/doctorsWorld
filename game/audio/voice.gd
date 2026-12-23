class_name Voice
extends RefCounted
## Whether the game makes any sound at all, and how sounds worked out in
## code (Sfx) become something that can be played. People are never made in
## code: every voice is a recording (Speech).

const RATE := 22050

## Turns every game sound on or off (the player's Sound setting).
static var enabled := true


## Packs samples (any loudness) into a 16-bit sound, scaled to a peak level.
static func to_stream(samples: PackedFloat32Array, peak_level: float) -> AudioStreamWAV:
	var peak := 0.0001
	for value in samples:
		peak = maxf(peak, absf(value))
	var gain := peak_level / peak * 32767.0
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for index in samples.size():
		bytes.encode_s16(index * 2, clampi(int(samples[index] * gain), -32768, 32767))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = bytes
	return stream
