extends Node
## AudioService: plays short synthesized SFX mapped from data/audio_events.json.
## Sounds are original generated files in assets/audio (see docs/AUDIO.md); a code-made tone is the fallback.

var sfx_on := true
var volume := 0.9
var streams: Dictionary = {}
var players: Array = []
var content_events: Dictionary = {}

func _ready() -> void:
	for i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)

func configure(events: Dictionary) -> void:
	content_events = events
	streams.clear()
	for k in events:
		var path: String = AudioPlan.sfx_path(k)
		streams[k] = load(path) if ResourceLoader.exists(path) else _tone(events[k])   # recorded files first, code tone as fallback

func _tone(d: Dictionary) -> AudioStreamWAV:
	var rate := 22050
	var dur: float = d.d
	var n := int(rate * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	for i in n:
		var t := float(i) / n
		var f: float = d.f + float(d.get("glide", 0)) * t
		phase += TAU * f / rate
		var env: float = min(1.0, t * 30.0) * pow(1.0 - t, 1.6)
		var v: float = (sin(phase) * 0.8 + sin(phase * 2.0) * 0.15) * env * float(d.v) * 0.6
		data.encode_s16(i * 2, int(clamp(v, -1.0, 1.0) * 32000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w

func play(event: String, pitch: float = 1.0) -> void:
	if not sfx_on or not streams.has(event):
		return
	for p in players:
		if not p.playing:
			p.stream = streams[event]
			p.pitch_scale = pitch
			p.volume_db = AudioPlan.vol_db(volume)
			p.play()
			return
