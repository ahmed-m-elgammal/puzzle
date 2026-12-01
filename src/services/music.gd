extends Node
## MusicService (autoload "Music"): calm looping music per place and time of day, plus an ambience layer
## (birds and breeze by day, breeze at dusk, crickets at night). Starts only after the first tap or key
## (browsers block audio before a gesture). Crossfades slowly, so a change never jumps.
## Respects settings: music (on/off), music_vol, reduced_motion (ambience a little quieter).

const FADE := 3.0
var started := false
var music_a: AudioStreamPlayer
var music_b: AudioStreamPlayer
var amb_a: AudioStreamPlayer
var amb_b: AudioStreamPlayer
var cur_music := ""
var cur_amb := ""
var timer := 0.0
var _front_music := true
var _front_amb := true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in ["music_a", "music_b", "amb_a", "amb_b"]:
		var p := AudioStreamPlayer.new()
		p.volume_db = -80.0
		add_child(p)
		set(n, p)

func _input(e: InputEvent) -> void:
	if started:
		return
	if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed) or (e is InputEventKey and e.pressed):
		started = true
		refresh()

func _process(d: float) -> void:
	if not started:
		return
	timer += d
	if timer > 2.0:
		timer = 0.0
		refresh()

func _settings() -> Dictionary:
	var g = get_node_or_null("/root/Game")
	return g.settings if g != null else {}

func target_music_db() -> float:
	var s := _settings()
	if not s.get("music", true):
		return -80.0
	return AudioPlan.vol_db(float(s.get("music_vol", 0.5))) - 6.0

func target_amb_db() -> float:
	var s := _settings()
	if not s.get("music", true):
		return -80.0
	return AudioPlan.vol_db(float(s.get("music_vol", 0.5))) - (14.0 if s.get("reduced_motion", false) else 10.0)

func refresh() -> void:
	if not started:
		return
	var g = get_node_or_null("/root/Game")
	var place := "quiet_garden"
	if g != null and g.world != null:
		place = g.world.current_place
	var mode: String = Lighting.current(Lighting.mode_setting()).name
	var mp := AudioPlan.music_path(place, mode)
	var ap := AudioPlan.ambience_path(place, mode)
	if mp != cur_music:
		cur_music = mp
		_front_music = not _front_music
		_crossfade(music_a, music_b, _front_music, mp)
	if ap != cur_amb:
		cur_amb = ap
		_front_amb = not _front_amb
		_crossfade(amb_a, amb_b, _front_amb, ap)
	_follow_volume(music_a if _front_music else music_b, music_b if _front_music else music_a, target_music_db())
	_follow_volume(amb_a if _front_amb else amb_b, amb_b if _front_amb else amb_a, target_amb_db())

func _load_loop(path: String) -> AudioStream:
	if not ResourceLoader.exists(path):
		return null
	var s = load(path)
	if s is AudioStreamOggVorbis:
		s.loop = true
	return s

func _crossfade(a: AudioStreamPlayer, b: AudioStreamPlayer, a_in: bool, path: String) -> void:
	var incoming := a if a_in else b
	var outgoing := b if a_in else a
	var s := _load_loop(path)
	if s == null:
		return
	incoming.stream = s
	incoming.volume_db = -80.0
	incoming.play(randf() * 4.0)   # start a little differently each time
	if outgoing.playing:
		var tw := create_tween()
		tw.tween_property(outgoing, "volume_db", -80.0, FADE)
		tw.tween_callback(outgoing.stop)

func _follow_volume(front: AudioStreamPlayer, _back: AudioStreamPlayer, db: float) -> void:
	if not front.playing:
		return
	if absf(front.volume_db - db) > 0.5:
		var tw := create_tween()
		tw.tween_property(front, "volume_db", db, FADE if db > -79.0 and front.volume_db < -70.0 else 0.6)
