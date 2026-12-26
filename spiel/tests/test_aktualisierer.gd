extends Testfall

const SHA: String = "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"  # "abc"

var _ordner: String = OS.get_temp_dir().path_join("ww_test_%d" % OS.get_process_id())


func _enter_tree() -> void:
	DirAccess.make_dir_recursive_absolute(_ordner)


func _exit_tree() -> void:
	for datei: String in DirAccess.get_files_at(_ordner):
		DirAccess.remove_absolute(_ordner.path_join(datei))
	DirAccess.remove_absolute(_ordner)


func test_gueltige_versionsdatei() -> void:
	var daten: Dictionary = Aktualisierer.lies_versionsdatei(
		'{"version": "0.1.7", "groesse": 3, "sha256": "%s"}' % SHA.to_upper()
	)
	pruefe(daten == {"version": "0.1.7", "groesse": 3, "sha256": SHA}, "gelesen: %s" % daten)


func test_ungueltige_versionsdateien() -> void:
	for text: String in [
		"",
		"<html>",
		"[]",
		"{}",
		'{"version": "neu", "groesse": 3, "sha256": "%s"}' % SHA,
		'{"version": "0.1.7", "groesse": 0, "sha256": "%s"}' % SHA,
		'{"version": "0.1.7", "groesse": "viel", "sha256": "%s"}' % SHA,
		'{"version": "0.1.7", "groesse": 3, "sha256": "abc"}',
		'{"version": "0.1.7", "groesse": 3}',
	]:
		pruefe(Aktualisierer.lies_versionsdatei(text).is_empty(), "abgelehnt: " + text)


func test_nur_sichere_quellen() -> void:
	pruefe(Aktualisierer.ist_erlaubte_quelle(Aktualisierer.QUELLE), "GitHub ist erlaubt")
	pruefe(not Aktualisierer.ist_erlaubte_quelle("http://example.com"), "ohne Verschlüsselung")
	pruefe(not Aktualisierer.ist_erlaubte_quelle("http://127.0.0.1.example.com"), "falscher Name")


func test_pruefsumme_und_groesse() -> void:
	var pfad: String = _schreibe("spiel.exe", "abc")
	pruefe(Aktualisierer.ist_datei_richtig(pfad, 3, SHA), "richtige Datei")
	pruefe(not Aktualisierer.ist_datei_richtig(pfad, 4, SHA), "falsche Größe")
	pruefe(not Aktualisierer.ist_datei_richtig(_schreibe("b", "abd"), 3, SHA), "falscher Inhalt")
	pruefe(not Aktualisierer.ist_datei_richtig(pfad + "x", 3, SHA), "Datei fehlt")


func test_tausch() -> void:
	var exe: String = _schreibe("spiel.exe", "A")
	_schreibe("spiel.exe.neu", "B")
	_schreibe("spiel.exe.alt", "Rest")
	pruefe(Aktualisierer.tausche(exe, exe + ".neu", exe + ".alt"), "Tausch gelingt")
	pruefe(FileAccess.get_file_as_string(exe) == "B", "neue Exe liegt am alten Platz")
	pruefe(FileAccess.get_file_as_string(exe + ".alt") == "A", "alte Exe ist gesichert")


func test_tausch_ohne_neue_datei_behaelt_die_alte() -> void:
	var exe: String = _schreibe("spiel.exe", "A")
	pruefe(not Aktualisierer.tausche(exe, exe + ".neu", exe + ".alt"), "Tausch scheitert")
	pruefe(FileAccess.get_file_as_string(exe) == "A", "alte Exe ist wieder da")


func test_tausch_wartet_auf_gesperrte_datei() -> void:
	var exe: String = _schreibe("spiel.exe", "A")
	# Solange die neue Datei nicht greifbar ist, scheitert der Tausch wie bei einer gesperrten
	get_tree().create_timer(0.7).timeout.connect(_schreibe.bind("spiel.exe.neu", "B"))
	pruefe(await Aktualisierer.tausche_geduldig(get_tree(), exe, exe + ".neu", exe + ".alt"), "Tausch gelingt nach kurzem Warten")
	pruefe(FileAccess.get_file_as_string(exe) == "B", "neue Exe liegt am alten Platz")


func _schreibe(name_datei: String, inhalt: String) -> String:
	var pfad: String = _ordner.path_join(name_datei)
	var datei: FileAccess = FileAccess.open(pfad, FileAccess.WRITE)
	datei.store_string(inhalt)
	datei.close()
	return pfad
