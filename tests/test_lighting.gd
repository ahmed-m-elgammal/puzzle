extends RefCounted
var t
func run() -> void:
	var noon: Dictionary = Lighting.at_hour(12.0)
	var mid: Dictionary = Lighting.at_hour(0.0)
	var dawn: Dictionary = Lighting.at_hour(6.0)
	var dusk: Dictionary = Lighting.at_hour(18.0)
	t.check(noon.dark < 0.01 and noon.name == "day", "noon is bright day")
	t.check(mid.dark > 0.95 and mid.name == "night", "midnight is dark night")
	t.check(dawn.warm > 0.8 and dawn.dawn, "6am is warm dawn")
	t.check(dusk.warm > 0.8 and not dusk.dawn, "6pm is warm dusk")
	t.check(Lighting.at_hour(5.0).name == "dawn" and Lighting.at_hour(19.0).name == "dusk", "named phases around the edges")
	t.check(Lighting.at_hour(22.0).name == "night" and Lighting.at_hour(3.0).name == "night", "late and early are night")
	# smooth: no jump bigger than 0.05 per 5 minutes
	var prev: float = Lighting.at_hour(0.0).dark
	var worst := 0.0
	for i in 288:
		var d: float = Lighting.at_hour(i / 12.0).dark
		worst = maxf(worst, absf(d - prev))
		prev = d
	t.check(worst < 0.05, "darkness changes smoothly (worst step %.3f)" % worst)
	t.check(Lighting.at_hour(7.0).shadow.x > 0 and Lighting.at_hour(17.0).shadow.x < 0, "shadows flip sides across the day")
	t.check(absf(Lighting.at_hour(7.0).shadow.x) > absf(Lighting.at_hour(12.0).shadow.x), "shadows are longer when the sun is low")
	for m in Lighting.OVERRIDE_HOURS:
		t.check(Lighting.at_hour(Lighting.hour_for(m)).name == m, "override %s gives that phase" % m)
	t.check(Lighting.MODES.has("auto"), "auto mode exists")
