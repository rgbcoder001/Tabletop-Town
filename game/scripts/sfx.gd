extends Node
const Access := preload("res://scripts/access.gd")
const Pad := preload("res://scripts/pad.gd")
## Tiny synthesized sound effects; no audio files needed.
var muted := false
var _bank := {}
var _voices: Array = []

func _ready() -> void:
	# [frequency, start, length] triples
	_bank = {
		"click": _make([[520, 0, 0.05]], 0.25), "tick": _make([[1100, 0, 0.025]], 0.14),
		"good": _make([[523, 0, 0.16], [659, 0.07, 0.16], [784, 0.14, 0.26]], 0.22),
		"bad": _make([[294, 0, 0.18], [233, 0.12, 0.32]], 0.26),
		"move": _make([[330, 0, 0.09], [392, 0.09, 0.09], [330, 0.18, 0.09], [440, 0.27, 0.12]], 0.16),
		"stage": _make([[392, 0, 0.4], [494, 0.12, 0.4], [587, 0.24, 0.5], [784, 0.4, 0.7]], 0.18),
	}
	for i in 5:
		var v := AudioStreamPlayer.new()
		add_child(v)
		_voices.append(v)

func _make(notes: Array, vol: float) -> AudioStreamWAV:
	var rate := 22050
	var total := 0.0
	for n in notes:
		total = maxf(total, n[1] + n[2])
	var data := PackedByteArray()
	data.resize(int(total * rate) * 2)
	for i in int(total * rate):
		var t := float(i) / rate
		var s := 0.0
		for n in notes:
			var u: float = t - n[1]
			if u >= 0 and u < n[2]:
				var env: float = minf(u * 200.0, 1.0) * pow(1.0 - u / n[2], 1.6)
				s += (sin(TAU * n[0] * u) + 0.3 * sin(TAU * 2 * n[0] * u)) * env
		data.encode_s16(i * 2, int(clampf(s * vol, -1, 1) * 32000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w

func play(id: String) -> void:
	if id in ["good", "bad", "stage"]:      # big moments can be felt as well as heard
		Pad.buzz({"good": 0.35, "bad": 0.7, "stage": 0.5}[id])
	if muted or Access.volume == 0:
		return
	for v in _voices:
		if not v.playing:
			v.stream = _bank[id]
			v.volume_db = linear_to_db(Access.volume / 10.0)
			v.play()
			return
