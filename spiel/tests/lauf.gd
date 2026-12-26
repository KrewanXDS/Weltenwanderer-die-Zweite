extends SceneTree
## Führt alle Tests aus: godot --headless --path spiel -s res://tests/lauf.gd
## Mit "-- test_name" laufen nur Tests, deren Name diesen Text enthält.


func _initialize() -> void:
	_laufe.call_deferred()


func _laufe() -> void:
	var filter: PackedStringArray = OS.get_cmdline_user_args()
	var anzahl: int = 0
	var gescheitert: int = 0
	for dateiname: String in DirAccess.get_files_at("res://tests"):
		if not (dateiname.begins_with("test_") and dateiname.ends_with(".gd")):
			continue
		var skript: GDScript = load("res://tests/" + dateiname)
		if skript == null or not skript.can_instantiate():
			printerr("FEHLER  %s lässt sich nicht laden" % dateiname)
			gescheitert += 1
			continue
		for methode: Dictionary in skript.get_script_method_list():
			var name_voll: String = "%s/%s" % [dateiname.get_basename(), methode.name]
			if not str(methode.name).begins_with("test_"):
				continue
			if not filter.is_empty() and not name_voll.contains(filter[0]):
				continue
			var fall: Testfall = skript.new()
			root.add_child(fall)
			await fall.call(methode.name)
			anzahl += 1
			if fall.fehler.is_empty():
				print("ok      ", name_voll)
			else:
				gescheitert += 1
				printerr("FEHLER  %s\n        %s" % [name_voll, "\n        ".join(fall.fehler)])
			fall.free()
	print("%d Tests, %d gescheitert" % [anzahl, gescheitert])
	quit(1 if gescheitert > 0 or anzahl == 0 else 0)
