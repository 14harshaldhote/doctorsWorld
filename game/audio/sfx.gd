class_name Sfx
extends RefCounted
## Sound effects made in code: applause, a knock at the door, an ambulance
## siren, the pager, button taps, a chime for a job well done, a buzz for a
## mistake, the monitor's beep, gas hissing into a keyhole port and a
## level-up flourish, the phone ringing and pinging, a goat that wandered
## into casualty, a wedding band of a ringtone, and for Antakshari a
## clock's tick and a dholak's flourish. For the physics (stage 29): a
## steel tray clattering, a thud, chai splashing, a rib cracking, and the
## defibrillator's charging whine and shock. For car-park cricket: bat on
## a taped tennis ball, a plastic dustbin going over and a car alarm. For
## the operating table (physics part 3): a suture snapping through skin and
## the suction's wet gurgle. For the monsoon: rain on the windows (a loop)
## and a drip landing in a bucket. For the doctor's own body: the soft
## brush of two shoulders in a corridor. For what the doctor's own body
## hears (1.27.0): a heartbeat in the ears and the high ring of a faint
## coming on. And four castors over a floor, one of them never oiled
## (1.40.0). For the scenes of the doctor's own (1.47.0): a tap running, shoes on
## a hospital floor and on wet gravel, a tube light making up its mind, and a
## bottle falling in a machine. No sound files to ship or license. Effects play on the Effects bus, so the Sound effects
## setting controls them.

const NAMES := ["applause", "knock", "siren", "pager", "tap", "chime", "buzz", "beep", "hiss", "levelup", "ring", "message",
	"bleat", "ringtone", "tick", "dholak", "clatter", "thud", "splash", "crack", "shock", "charge",
	"bat", "bin", "alarm", "snap", "gurgle", "rain", "plink", "cloth", "heartbeat", "ringing", "wheels",
	"water", "step", "gravel", "tube", "bottle"]

## A node that outlives screen changes (Main), for sounds like button taps
## that should keep playing when the screen that made them goes away.
static var host: Node
static var _cache := {}


static func stream(sound: String) -> AudioStreamWAV:
	if not _cache.has(sound):
		_cache[sound] = Voice.to_stream(_samples(sound), 0.6)
	return _cache[sound]


## Plays a sound once on a node. Returns the player, or null when sound is off.
static func play(parent: Node, sound: String, volume_db: float = 0.0) -> AudioStreamPlayer:
	if not Voice.enabled or parent == null or not parent.is_inside_tree():
		return null
	Feel.with_sound(sound, volume_db)
	if GameSettings.current.effects <= 0.0:
		return null
	GameSettings.ensure_buses()
	var player := AudioStreamPlayer.new()
	player.name = "Sfx"
	player.stream = stream(sound)
	player.volume_db = volume_db
	player.bus = &"Effects"
	parent.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
	return player


## Plays a sound once from where something is: louder nearby, and in the
## ear it is on. For the places seen with the doctor's own eyes.
static func play_at(place: Node3D, sound: String, volume_db: float = 0.0) -> AudioStreamPlayer3D:
	if not Voice.enabled or place == null or not place.is_inside_tree():
		return null
	Feel.with_sound(sound, volume_db)
	if GameSettings.current.effects <= 0.0:
		return null
	GameSettings.ensure_buses()
	var player := AudioStreamPlayer3D.new()
	player.name = "SfxHere"
	player.stream = stream(sound)
	player.volume_db = volume_db
	player.bus = &"Effects"
	player.unit_size = 1.6
	player.panning_strength = 1.8
	player.attenuation_filter_db = 0.0
	place.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
	return player


## Which ear something is on for whoever looks through this camera, -1 the
## left to 1 the right. Right in front of the nose it is both.
static func ear(camera: Camera3D, place: Vector3) -> float:
	var there := camera.global_transform.affine_inverse() * place
	return clampf(there.x / maxf(there.length(), 0.7), -1.0, 1.0)


## Plays a sound on the host (when there is one), for interface sounds.
static func ui(sound: String, volume_db: float = 0.0) -> AudioStreamPlayer:
	if host == null or not is_instance_valid(host):
		return null
	return play(host, sound, volume_db)


static func _tone(out: PackedFloat32Array, at: int, frequency: float, seconds: float, level: float, decay: float,
		harmonics: int = 3) -> void:
	var rate := float(Voice.RATE)
	for index in mini(int(rate * seconds), out.size() - at):
		var time := index / rate
		var value := 0.0
		for harmonic in harmonics:
			value += sin(TAU * frequency * (harmonic + 1) * time) / pow(harmonic + 1, 1.6)
		out[at + index] += value * level * exp(-time * decay) * minf(1.0, time * 400.0)


static func _samples(sound: String) -> PackedFloat32Array:
	var rate := float(Voice.RATE)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(sound)
	var out := PackedFloat32Array()
	match sound:
		"applause":
			out.resize(int(rate * 3.2))
			for clap in 520:
				# Claps are densest in the middle and thin out at the end.
				var at := int(pow(rng.randf(), 1.25) * (out.size() - 800))
				var loudness := rng.randf_range(0.4, 1.0)
				var low := 0.0
				for index in 600:
					var noise := rng.randf_range(-1.0, 1.0)
					low = low * 0.55 + noise * 0.45
					out[at + index] += (noise - low * 0.6) * loudness * exp(-index / 70.0)
		"knock":
			out.resize(int(rate * 0.8))
			for knock in 3:
				var at := int(rate * (0.04 + knock * 0.21))
				for index in int(rate * 0.12):
					var time := index / rate
					out[at + index] += (sin(TAU * 115.0 * time) + rng.randf_range(-0.3, 0.3)) * exp(-time * 38.0)
		"siren":
			out.resize(int(rate * 3.4))
			var phase := 0.0
			for index in out.size():
				var time := index / rate
				var frequency := 960.0 if int(time / 0.42) % 2 == 0 else 770.0
				phase += TAU * frequency / rate
				var fade := minf(1.0, time / 0.6) * minf(1.0, (3.4 - time) / 0.8)
				out[index] = (sin(phase) + sin(phase * 3.0) * 0.25) * fade
		"pager":
			out.resize(int(rate * 0.6))
			for beep in 3:
				var at := int(rate * beep * 0.17)
				for index in int(rate * 0.1):
					var time := index / rate
					out[at + index] += signf(sin(TAU * 2100.0 * time)) * 0.5 * minf(1.0, (0.1 - time) * 60.0)
		"tap":
			out.resize(int(rate * 0.06))
			for index in out.size():
				var time := index / rate
				out[index] = (sin(TAU * 1650.0 * time) * 0.7 + rng.randf_range(-0.3, 0.3)) * exp(-time * 90.0)
		"chime":
			out.resize(int(rate * 1.1))
			_tone(out, 0, 1318.5, 1.1, 0.8, 5.0)
			_tone(out, int(rate * 0.11), 1975.5, 1.0, 0.7, 4.5)
		"buzz":
			out.resize(int(rate * 0.5))
			for index in out.size():
				var time := index / rate
				var frequency := 220.0 if time < 0.2 else 175.0
				var square := signf(sin(TAU * frequency * time)) * 0.35 + sin(TAU * frequency * time) * 0.4
				out[index] = square * minf(1.0, (0.5 - time) * 20.0) * minf(1.0, time * 200.0)
		"beep":
			out.resize(int(rate * 0.12))
			for index in out.size():
				var time := index / rate
				out[index] = sin(TAU * 980.0 * time) * minf(1.0, time * 300.0) * minf(1.0, (0.12 - time) * 120.0)
		"hiss":
			# Soft, breathy noise that fades in and out, so repeats blend.
			out.resize(int(rate * 0.5))
			var low := 0.0
			for index in out.size():
				var time := index / rate
				var noise := rng.randf_range(-1.0, 1.0)
				low = low * 0.7 + noise * 0.3
				out[index] = (noise - low) * 0.5 * sin(PI * time / 0.5)
		"levelup":
			out.resize(int(rate * 1.3))
			for step in 4:
				_tone(out, int(rate * step * 0.09), [1046.5, 1318.5, 1568.0, 2093.0][step], 1.0, 0.6, 4.0)
		"ring":
			# A soft marimba ring: two runs of notes, then a rest before the
			# next ring.
			out.resize(int(rate * 1.6))
			for run in 2:
				for note in 4:
					_tone(out, int(rate * (run * 0.6 + note * 0.11)), [1174.7, 1480.0, 1174.7, 1760.0][note], 0.45, 0.45, 9.0, 2)
		"message":
			out.resize(int(rate * 0.5))
			_tone(out, 0, 1568.0, 0.4, 0.45, 10.0, 2)
			_tone(out, int(rate * 0.09), 2349.3, 0.4, 0.4, 9.0, 2)
		"bleat":
			# Meh-eh-eh: a reedy voice that wobbles in pitch and loudness,
			# rounded at the start (the "m") and trailing off.
			out.resize(int(rate * 0.95))
			var phase := 0.0
			for index in out.size():
				var time := index / rate
				var frequency := 300.0 + 26.0 * time + 34.0 * sin(TAU * 6.5 * time)
				phase += TAU * frequency / rate
				var value := 0.0
				for harmonic in 7:
					value += sin(phase * (harmonic + 1)) / (harmonic + 1) * (1.4 if harmonic in [2, 3] else 1.0)
				var trill := 0.62 + 0.38 * sin(TAU * 12.0 * time)
				var shape := minf(1.0, time / 0.07) * pow(maxf(0.0, 1.0 - time / 0.95), 0.7)
				out[index] = value * 0.32 * trill * shape
		"ringtone":
			# A wedding band on a phone's speaker: a bright reedy tune over a
			# dhol, twice round.
			out.resize(int(rate * 2.6))
			var tune := [523.3, 587.3, 659.3, 784.0, 659.3, 587.3, 523.3, 587.3, 659.3, 784.0, 880.0, 784.0]
			for step in tune.size():
				_tone(out, int(rate * step * 0.18), tune[step], 0.2, 0.34, 6.0, 6)
				_tone(out, int(rate * step * 0.18), tune[step] * 1.5, 0.18, 0.08, 9.0, 2)
			for hit in 9:
				var at := int(rate * hit * 0.27)
				var low := hit % 2 == 0
				for index in mini(int(rate * 0.18), out.size() - at):
					var time := index / rate
					var drum := sin(TAU * (90.0 if low else 180.0) * time * (1.0 + 0.6 * exp(-time * 30.0)))
					out[at + index] += (drum * 0.55 + rng.randf_range(-0.15, 0.15)) * exp(-time * (14.0 if low else 26.0))
		"tick":
			# A wooden clock's tick: a short knock of two hollow tones.
			out.resize(int(rate * 0.12))
			_tone(out, 0, 1850.0, 0.08, 0.32, 70.0, 2)
			_tone(out, 0, 920.0, 0.1, 0.22, 45.0, 2)
			for index in int(rate * 0.012):
				out[index] += rng.randf_range(-0.2, 0.2) * (1.0 - index / (rate * 0.012))
		"dholak":
			# Dha, dhin-dhin, DHA: the dholak's flourish at the end of a song,
			# the low head bending down under the palm, the high head ringing.
			out.resize(int(rate * 1.1))
			var hits := [[0.0, true, 0.8], [0.16, false, 0.55], [0.27, false, 0.6], [0.4, true, 1.0]]
			for hit: Array in hits:
				var at := int(rate * float(hit[0]))
				var low := bool(hit[1])
				var level := float(hit[2])
				for index in mini(int(rate * 0.6), out.size() - at):
					var time := index / rate
					var value := 0.0
					if low:
						value = sin(TAU * (95.0 + 60.0 * exp(-time * 18.0)) * time) * exp(-time * 7.0) * 0.8
					else:
						value = sin(TAU * 440.0 * time) * exp(-time * 22.0) * 0.45
						value += sin(TAU * 660.0 * time) * exp(-time * 30.0) * 0.18
					if index < int(rate * 0.006):
						value += rng.randf_range(-0.5, 0.5)
					out[at + index] += value * level * 0.6
		"clatter":
			# A steel tray and its instruments hitting the floor: metal rings
			# over a scrape, bouncing a few times.
			out.resize(int(rate * 1.0))
			for hit in 5:
				var at := int(rate * float([0.0, 0.09, 0.2, 0.31, 0.45][hit]))
				var level: float = [1.0, 0.7, 0.55, 0.35, 0.2][hit]
				for ring in 3:
					_tone(out, at, rng.randf_range(1900.0, 4200.0), 0.5, 0.18 * level, rng.randf_range(9.0, 16.0), 2)
				for index in mini(int(rate * 0.05), out.size() - at):
					out[at + index] += rng.randf_range(-0.6, 0.6) * level * exp(-index / (rate * 0.01))
		"thud":
			out.resize(int(rate * 0.35))
			for index in out.size():
				var time := index / rate
				out[index] = sin(TAU * (70.0 + 50.0 * exp(-time * 25.0)) * time) * exp(-time * 14.0) * 0.9
				if index < int(rate * 0.01):
					out[index] += rng.randf_range(-0.4, 0.4)
		"splash":
			# Chai on the floor: a wet slap and a short patter.
			out.resize(int(rate * 0.6))
			var low := 0.0
			for index in out.size():
				var time := index / rate
				var noise := rng.randf_range(-1.0, 1.0)
				low = low * 0.85 + noise * 0.15
				out[index] = low * 1.6 * exp(-time * 9.0) + noise * 0.12 * exp(-time * 20.0)
		"snap":
			# A thread pulled too hard cutting through: a tight, dry tick.
			out.resize(int(rate * 0.08))
			for index in out.size():
				var time := index / rate
				out[index] = rng.randf_range(-1.0, 1.0) * exp(-time * 90.0) * 0.6 \
					+ sin(TAU * 1750.0 * time) * exp(-time * 70.0) * 0.35
		"gurgle":
			# The suction pulling up fluid: wet bubbles that fade in and out, so
			# repeats run together.
			out.resize(int(rate * 0.45))
			var low := 0.0
			for index in out.size():
				var time := index / rate
				var noise := rng.randf_range(-1.0, 1.0)
				low = low * 0.92 + noise * 0.08
				var bubble := sin(TAU * (180.0 + 90.0 * sin(TAU * 11.0 * time)) * time) * maxf(0.0, sin(TAU * 7.0 * time))
				out[index] = (low * 2.2 + bubble * 0.25) * sin(PI * time / 0.45)
		"rain":
			# Steady rain on glass: soft noise, darker underneath, with tiny
			# taps. Two seconds that loop (Monsoon plays it round and round).
			var length := int(rate * 2.0)
			var fade := int(rate * 0.1)
			out.resize(length + fade)
			var low := 0.0
			var lower := 0.0
			for index in out.size():
				var noise := rng.randf_range(-1.0, 1.0)
				low = low * 0.6 + noise * 0.4
				lower = lower * 0.97 + noise * 0.03
				var tap := rng.randf_range(-1.0, 1.0) * 0.6 if rng.randf() < 0.0015 else 0.0
				out[index] = (noise - low) * 0.25 + lower * 1.6 + tap
			# The extra tenth of a second fades into the start, so the loop's
			# end runs straight on into its beginning without a click.
			for index in fade:
				var share := float(index) / fade
				out[index] = out[index] * share + out[length + index] * (1.0 - share)
			out.resize(length)
		"cloth":
			# Two shoulders brushing: a short, soft rush of cloth, no thump.
			out.resize(int(rate * 0.22))
			var soft := 0.0
			for index in out.size():
				var time := index / rate
				soft = soft * 0.7 + rng.randf_range(-1.0, 1.0) * 0.3
				out[index] = soft * 0.5 * sin(PI * time / 0.22) * exp(-time * 6.0)
		"water":
			# A tap running into a basin: a steady hush with small drips in it.
			# Each piece fades in and out, so one can follow another.
			out.resize(int(rate * 0.6))
			var hush := 0.0
			var hollow := 0.0
			for index in out.size():
				var time := index / rate
				var noise := rng.randf_range(-1.0, 1.0)
				hush = hush * 0.55 + noise * 0.45
				hollow = hollow * 0.93 + noise * 0.07
				var drip := exp(-fmod(time * 9.0 + 0.3 * sin(time * 21.0), 1.0) * 9.0)
				var edge := minf(1.0, minf(time / 0.14, (0.6 - time) / 0.18))
				out[index] = (hush * 0.34 + hollow * 1.1 + sin(TAU * (560.0 + 240.0 * sin(time * 31.0)) * time) * 0.05 * drip) * edge
		"step":
			# A rubber sole on a polished floor: heel, then toe, and a trace of squeak.
			out.resize(int(rate * 0.2))
			var sole := 0.0
			for index in out.size():
				var time := index / rate
				sole = sole * 0.8 + rng.randf_range(-1.0, 1.0) * 0.2
				var toe := time - 0.075
				out[index] = sole * 1.5 * exp(-time * 60.0) + sin(TAU * 92.0 * time) * 0.5 * exp(-time * 46.0) \
					+ (sole * 0.9 * exp(-toe * 70.0) if toe > 0.0 else 0.0)
		"gravel":
			# A shoe on a wet road: a crunch of small stones.
			out.resize(int(rate * 0.24))
			var stone := 0.0
			for index in out.size():
				var time := index / rate
				if rng.randf() < 0.012:
					stone = rng.randf_range(0.4, 1.0)
				stone *= 0.988
				out[index] = rng.randf_range(-1.0, 1.0) * (0.24 + stone * 0.5) * exp(-time * 15.0) * minf(1.0, time / 0.01) \
					+ sin(TAU * 70.0 * time) * 0.35 * exp(-time * 40.0)
		"tube":
			# A tube light waking up: two clicks and a hum that settles.
			out.resize(int(rate * 0.55))
			for index in out.size():
				var time := index / rate
				var click := exp(-time * 260.0) + (0.7 * exp(-(time - 0.11) * 260.0) if time > 0.11 else 0.0)
				var hum := (sin(TAU * 100.0 * time) + 0.5 * sin(TAU * 200.0 * time) + 0.3 * sin(TAU * 300.0 * time)) * 0.13
				out[index] = rng.randf_range(-1.0, 1.0) * 0.55 * click + hum * minf(1.0, time / 0.12) * exp(-time * 5.0)
		"bottle":
			# A machine letting go of a bottle: a clunk, a roll, a thump in the tray.
			out.resize(int(rate * 0.75))
			var tin := 0.0
			for index in out.size():
				var time := index / rate
				tin = tin * 0.7 + rng.randf_range(-1.0, 1.0) * 0.3
				var fall := time - 0.42
				out[index] = tin * 0.7 * exp(-time * 38.0) + tin * 0.13 * (1.0 if time > 0.1 and time < 0.42 else 0.0) \
					+ ((sin(TAU * 118.0 * fall) * 0.7 + tin * 0.8) * exp(-fall * 24.0) if fall > 0.0 else 0.0)
		"wheels":
			# A bed being pushed in: castors rumbling, one of them ticking
			# round and squeaking, slower towards the end.
			out.resize(int(rate * 1.35))
			var rumble := 0.0
			var turned := 0.0
			var squeak := 0.0
			for index in out.size():
				var time := index / rate
				var pace := 1.0 - 0.72 * pow(time / 1.35, 1.4)
				turned += pace * 7.5 / rate
				rumble = rumble * 0.965 + rng.randf_range(-1.0, 1.0) * 0.035
				squeak += TAU * (1180.0 + 90.0 * sin(turned * TAU)) * (0.8 + 0.2 * pace) / rate
				var tick := exp(-fmod(turned, 1.0) * 26.0)
				var wheel := rumble * 5.2 * (0.55 + 0.45 * pace) + tick * rng.randf_range(-0.3, 0.3) * pace
				wheel += sin(squeak) * 0.035 * pow(maxf(0.0, sin(turned * TAU)), 6.0) * pace
				out[index] = wheel * minf(1.0, time / 0.08) * clampf((1.35 - time) / 0.12, 0.0, 1.0) * 0.8
		"heartbeat":
			# Your own heart, heard from inside: lub, then a softer dub, both
			# low and dull (felt more than heard), no click at the start.
			out.resize(int(rate * 0.5))
			for beat: Array in [[0.0, 52.0, 1.0], [0.26, 64.0, 0.6]]:
				var at := int(rate * float(beat[0]))
				var soft := 0.0
				for index in int(rate * 0.2):
					var time := index / rate
					soft = soft * 0.9 + rng.randf_range(-1.0, 1.0) * 0.1
					var shape := minf(1.0, time * 90.0) * exp(-time * 22.0)
					out[at + index] += (sin(TAU * float(beat[1]) * time) + soft * 0.8) * shape * float(beat[2])
		"ringing":
			# The high, thin ring in the ears as a faint comes on: two close
			# tones that beat slowly against each other, and a fainter one
			# above. Two seconds that loop: every tone fits a whole number of
			# times into them, so it joins up without a click.
			out.resize(int(rate * 2.0))
			for index in out.size():
				var time := index / rate
				out[index] = sin(TAU * 4600.0 * time) * 0.5 + sin(TAU * 4603.5 * time) * 0.4 \
					+ sin(TAU * 6900.0 * time) * 0.12
		"plink":
			# A drip landing in a steel bucket of water.
			out.resize(int(rate * 0.25))
			for index in out.size():
				var time := index / rate
				var pitch := 1400.0 + 900.0 * exp(-time * 30.0)
				out[index] = sin(TAU * pitch * time) * exp(-time * 22.0) * 0.5
		"crack":
			out.resize(int(rate * 0.12))
			for index in out.size():
				var time := index / rate
				out[index] = rng.randf_range(-1.0, 1.0) * exp(-time * 60.0) * 0.7 \
					+ sin(TAU * 310.0 * time) * exp(-time * 45.0) * 0.4
		"charge":
			# The defibrillator charging: a whine that climbs for three seconds.
			out.resize(int(rate * 3.0))
			var phase := 0.0
			for index in out.size():
				var time := index / rate
				phase += TAU * (900.0 + 1600.0 * time / 3.0) / rate
				out[index] = sin(phase) * 0.22 * minf(1.0, time * 8.0) * minf(1.0, (3.0 - time) * 30.0)
		"shock":
			out.resize(int(rate * 0.5))
			for index in out.size():
				var time := index / rate
				out[index] = sin(TAU * (55.0 + 80.0 * exp(-time * 30.0)) * time) * exp(-time * 9.0) * 0.95 \
					+ rng.randf_range(-0.5, 0.5) * exp(-time * 50.0)
		"bat":
			# Willow on a taped tennis ball: a dry knock with a woody ring.
			out.resize(int(rate * 0.25))
			for index in out.size():
				var time := index / rate
				out[index] = rng.randf_range(-1.0, 1.0) * exp(-time * 120.0) * 0.6 \
					+ sin(TAU * 1250.0 * time) * exp(-time * 38.0) * 0.35 + sin(TAU * 640.0 * time) * exp(-time * 26.0) * 0.3
		"bin":
			# A plastic dustbin hitting tarmac: a hollow bonk, then a rattle.
			out.resize(int(rate * 0.7))
			for hit in 3:
				var at := int(rate * float([0.0, 0.18, 0.32][hit]))
				var level: float = [1.0, 0.5, 0.3][hit]
				for index in mini(int(rate * 0.3), out.size() - at):
					var time := index / rate
					out[at + index] += (sin(TAU * 180.0 * time) * 0.7 + sin(TAU * 410.0 * time) * 0.25) \
						* exp(-time * 16.0) * level + rng.randf_range(-0.2, 0.2) * exp(-time * 60.0) * level
		"alarm":
			# A car alarm: a siren that whoops up and down, for two seconds.
			out.resize(int(rate * 2.0))
			var phase := 0.0
			for index in out.size():
				var time := index / rate
				var pitch := 900.0 + 500.0 * (0.5 + 0.5 * sin(TAU * 3.2 * time))
				phase += TAU * pitch / rate
				out[index] = (1.0 if sin(phase) > 0.0 else -1.0) * 0.16 * minf(1.0, time * 30.0) * minf(1.0, (2.0 - time) * 20.0)
		_:
			push_error("Unknown sound: %s" % sound)
			out.resize(1)
	return out
