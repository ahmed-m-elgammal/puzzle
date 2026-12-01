extends RefCounted
var t
func run() -> void:
	# every place x time-of-day has a music loop and an ambience loop on disk, and they load as streams
	for place in AudioPlan.PLACES:
		for mode in ["dawn", "day", "dusk", "night"]:
			var mp: String = AudioPlan.music_path(place, mode)
			t.check(ResourceLoader.exists(mp), "music exists: " + mp)
			var s = load(mp)
			t.check(s is AudioStreamOggVorbis and s.get_length() > 20.0, "music loads and is a long loop: " + mp)
	for place in AudioPlan.PLACES:
		for mode in ["dawn", "day", "dusk", "night"]:
			var ap: String = AudioPlan.ambience_path(place, mode)
			t.check(ResourceLoader.exists(ap) and load(ap) is AudioStreamOggVorbis, "ambience loads: " + ap)
	t.check(AudioPlan.music_path("quiet_garden", "dawn") == AudioPlan.music_path("quiet_garden", "day"), "dawn shares the day loop")
	t.check(AudioPlan.music_path("lantern_books", "night") != AudioPlan.music_path("quiet_garden", "night"), "places sound different")
	t.check(AudioPlan.music_path("unknown", "bogus").ends_with("music_garden_day.ogg"), "unknown falls back to garden day")
	for ev in AudioPlan.SFX_EVENTS:
		t.check(ResourceLoader.exists(AudioPlan.sfx_path(ev)), "sfx file exists: " + ev)
	# every event in audio_events.json has a file (chimes reuse select with a pitch change)
	var c := Content.new()
	c.load_all()
	for ev in c.audio_events:
		t.check(ResourceLoader.exists(AudioPlan.sfx_path(ev)), "audio_events entry has a file: " + ev)
	t.check(AudioPlan.vol_db(0.0) <= -79.0 and AudioPlan.vol_db(1.0) == 0.0 and AudioPlan.vol_db(0.5) < 0.0, "volume maths")
	# files are small
	var total := 0
	for f in DirAccess.get_files_at("res://assets/audio"):
		if f.ends_with(".ogg"):
			var fa := FileAccess.open("res://assets/audio/" + f, FileAccess.READ)
			total += fa.get_length()
	t.check(total < 2_000_000, "audio under 2 MB total (%d bytes)" % total)
	# the audio licence record names every file
	var doc := FileAccess.get_file_as_string("res://docs/AUDIO.md") if FileAccess.file_exists("res://docs/AUDIO.md") else ""
	for f in DirAccess.get_files_at("res://assets/audio"):
		if f.ends_with(".ogg"):
			t.check(doc.contains(f.get_basename()), "docs/AUDIO.md lists " + f)
