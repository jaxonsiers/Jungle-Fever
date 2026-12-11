extends Node

const RATE := 16000
const LENGTHS := {
	"steps": 1.05, "crack": 0.38, "engine": 1.45, "vine": 0.50, "feed": 0.33,
	"vine_cinch": 0.32, "pull": 0.64, "radio": 0.55, "hit": 0.22,
}

var _players: Dictionary[String, AudioStreamPlayer] = {}


func _ready() -> void:
	if AudioServer.get_driver_name() == "Dummy":
		return
	for cue: String in LENGTHS:
		var player := AudioStreamPlayer.new()
		player.stream = _bake(cue, LENGTHS[cue])
		player.max_polyphony = 8 if cue in ["vine_cinch", "pull"] else 3
		add_child(player)
		_players[cue] = player


func play_cue(cue: String) -> void:
	var player := _players.get(cue) as AudioStreamPlayer
	if player != null:
		player.play()


func _bake(cue: String, duration: float) -> AudioStreamWAV:
	var frames := int(duration * RATE)
	var data := PackedByteArray()
	data.resize(frames * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 174
	var noise := 0.0
	for index: int in range(frames):
		var t := float(index) / RATE
		var raw := rng.randf_range(-1.0, 1.0)
		noise = lerpf(noise, raw, 0.17)
		var sample := 0.0
		match cue:
			"steps":
				var step := fmod(t, 0.28)
				sample = (noise * 0.68 + sin(TAU * 91.0 * step) * 0.22) * exp(-step * 29.0)
			"crack":
				sample = (raw * 0.48 + sin(TAU * 108.0 * t) * 0.20) * exp(-t * 24.0)
			"engine":
				var cycle := TAU * (43.0 * t + 9.0 * t * t)
				sample = (sin(cycle) * 0.22 + sin(cycle * 2.0) * 0.13 + noise * 0.21) * sin(PI * t / duration)
			"vine":
				sample = (noise * 0.40 + sin(TAU * (140.0 * t + 320.0 * t * t)) * 0.21) * exp(-t * 7.0)
			"vine_cinch":
				var creak := sin(TAU * (187.0 * t - 102.0 * t * t)) * 0.17
				var fibers := noise * (0.36 + 0.18 * sin(TAU * 23.0 * t))
				sample = (creak + fibers) * sin(PI * t / duration) + raw * exp(-t * 72.0) * 0.10
			"feed":
				sample = (sin(TAU * 520.0 * t) * 0.14 + sin(TAU * 780.0 * t) * 0.07) * exp(-t * 10.0)
			"pull":
				var thump := sin(TAU * (81.0 * t - 43.0 * t * t)) * exp(-t * 15.0) * 0.39
				var grit := (noise * 0.60 + raw * 0.089) * exp(-t * 5.8)
				sample = thump + grit * minf(t * 22.0, 1.0)
			"radio":
				var pulse := 0.55 + 0.45 * sin(TAU * 13.0 * t)
				sample = (raw * 0.14 + sin(TAU * (780.0 + 110.0 * sin(TAU * 4.0 * t)) * t) * 0.12) * pulse
			"hit":
				sample = (noise * 0.38 + sin(TAU * 84.0 * t) * 0.23) * exp(-t * 18.0)
		var envelope := minf(t * 130.0, 1.0) * minf((duration - t) * 45.0, 1.0)
		data.encode_s16(index * 2, int(sample * envelope * 28000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	return stream
