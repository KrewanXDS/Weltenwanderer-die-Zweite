class_name Aktualisierer
extends Node
## Hält das Spiel aktuell: neue Version suchen, laden, Prüfsumme prüfen, Exe tauschen, neu starten.
##
## Unter Windows lässt sich eine laufende Exe umbenennen, aber nicht löschen. Deshalb heißt die
## laufende Datei nach dem Tausch "….alt", und erst die neue Version löscht sie beim Start.
## Geht irgendetwas schief, läuft die vorhandene Version weiter.

signal meldung(text: String)
signal fortschritt(anteil: float)

enum Ergebnis {
	AKTUELL,  ## Es gibt nichts Neueres.
	OFFLINE,  ## Die Versionsdatei war nicht erreichbar.
	FEHLER,  ## Das Update ist gescheitert, Grund in `fehlertext`.
	ABGEBROCHEN,  ## Der Spieler wollte nicht warten.
	NEUSTART,  ## Die neue Version läuft, dieses Programm muss sich beenden.
}

const QUELLE: String = "https://github.com/KrewanXDS/Weltenwanderer-die-Zweite/releases"
const VERSIONSDATEI: String = "version.json"
const EXE_NAME: String = "Weltenwanderer.exe"
const MERKDATEI: String = "user://aktualisierung.cfg"
## Mit diesem Argument startet die neue Version. Sie sucht dann nicht noch einmal.
const ARG_AKTUALISIERT: String = "--aktualisiert"
const ARG_QUELLE: String = "--update-quelle"

const WARTEZEIT_SUCHE: float = 6.0
## So lange darf der Download stehen bleiben, ohne dass neue Daten kommen.
const WARTEZEIT_STILLSTAND: float = 20.0
const TAUSCHVERSUCHE: int = 20
const TAUSCHPAUSE: float = 0.5
## So lange beobachtet die alte Version, ob die neue gleich wieder abstürzt.
const PROBEZEIT: float = 3.0
const GROESSE_MAX: int = 2_000_000_000

var fehlertext: String = ""

var _anfrage: HTTPRequest
var _abgebrochen: bool = false


## Entwicklungsstände, der Editor und Server aktualisieren sich nie selbst.
static func soll_suchen() -> bool:
	return (
		OS.has_feature("template")
		and OS.has_feature("windows")
		and Version.ist_veroeffentlicht(Version.aktuell())
		and not Startargumente.hat("--server")
		and not Startargumente.hat(ARG_AKTUALISIERT)
	)


## Prüft die gelesene Versionsdatei. Bei ungültigem Inhalt ist das Ergebnis leer.
static func lies_versionsdatei(text: String) -> Dictionary:
	var json: JSON = JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return {}
	var daten: Dictionary = json.data
	var version: String = str(daten.get("version", ""))
	var sha256: String = str(daten.get("sha256", "")).to_lower()
	var groesse: Variant = daten.get("groesse", 0)
	if not Version.ist_veroeffentlicht(version):
		return {}
	if sha256.length() != 64 or not sha256.is_valid_hex_number():
		return {}
	if not (groesse is float or groesse is int) or groesse <= 0 or groesse > GROESSE_MAX:
		return {}
	return {"version": version, "sha256": sha256, "groesse": int(groesse)}


## Nur verschlüsselte Adressen, außer beim Testen auf dem eigenen Rechner.
static func ist_erlaubte_quelle(adresse: String) -> bool:
	return adresse.begins_with("https://") or adresse.begins_with("http://127.0.0.1:")


static func ist_datei_richtig(pfad: String, groesse: int, sha256: String) -> bool:
	var datei: FileAccess = FileAccess.open(pfad, FileAccess.READ)
	if datei == null or datei.get_length() != groesse:
		return false
	datei.close()
	return FileAccess.get_sha256(pfad) == sha256


## Tauscht die Exe. Scheitert der zweite Schritt, kommt die alte Datei zurück.
static func tausche(exe: String, neu: String, alt: String) -> bool:
	# Blieb die alte Datei bei einem früheren Versuch liegen, gehört sie zuerst zurück an ihren Platz
	if not FileAccess.file_exists(exe) and DirAccess.rename_absolute(alt, exe) != OK:
		return false
	if FileAccess.file_exists(alt) and DirAccess.remove_absolute(alt) != OK:
		return false
	if DirAccess.rename_absolute(exe, alt) != OK:
		return false
	if DirAccess.rename_absolute(neu, exe) != OK:
		DirAccess.rename_absolute(alt, exe)
		return false
	return true


## Virenscanner halten eine frisch geladene Exe oft noch kurz fest. Dann klappt der Tausch erst einen Moment später.
static func tausche_geduldig(baum: SceneTree, exe: String, neu: String, alt: String) -> bool:
	for versuch: int in TAUSCHVERSUCHE:
		if tausche(exe, neu, alt):
			return true
		await baum.create_timer(TAUSCHPAUSE).timeout
	return false


## Löscht Reste des letzten Updates. Wahr, wenn nichts mehr übrig ist.
static func raeume_auf() -> bool:
	if not OS.has_feature("template"):
		return true
	var sauber: bool = true
	var exe: String = OS.get_executable_path()
	for rest: String in [exe + ".alt", exe + ".neu"]:
		if FileAccess.file_exists(rest) and DirAccess.remove_absolute(rest) != OK:
			sauber = false
	return sauber


## Nach einem Update läuft die alte Version noch kurz und sperrt ihre Datei, daher mehrere Versuche.
## Statisch, damit es weiterläuft, wenn die Startszene schon weg ist.
static func raeume_im_hintergrund_auf(baum: SceneTree) -> void:
	for versuch: int in 30:
		if raeume_auf():
			return
		await baum.create_timer(0.5).timeout


func brich_ab() -> void:
	_abgebrochen = true
	if _anfrage != null:
		_anfrage.cancel_request()
		_anfrage.request_completed.emit(HTTPRequest.RESULT_REQUEST_FAILED, 0, PackedStringArray(), PackedByteArray())


func fuehre_aus() -> Ergebnis:
	var quelle: String = Startargumente.wert(ARG_QUELLE)
	if quelle.is_empty():
		quelle = QUELLE
	if not ist_erlaubte_quelle(quelle):
		return _fehler("Die Update-Adresse ist nicht erlaubt.")

	meldung.emit("Suche nach Updates …")
	var antwort: Array = await _hole(
		"%s/latest/download/%s" % [quelle, VERSIONSDATEI], "", WARTEZEIT_SUCHE
	)
	if _abgebrochen:
		return Ergebnis.ABGEBROCHEN
	if antwort[0] != HTTPRequest.RESULT_SUCCESS:
		return Ergebnis.OFFLINE
	if antwort[1] != 200:
		return _fehler("Der Update-Server meldet Fehler %d." % antwort[1])
	var neu: Dictionary = lies_versionsdatei((antwort[3] as PackedByteArray).get_string_from_utf8())
	if neu.is_empty():
		return _fehler("Die Versionsdatei ist ungültig.")
	if not Version.ist_neuer(neu.version, Version.aktuell()) or neu.version == _gesperrte_version():
		return Ergebnis.AKTUELL
	return await _installiere(quelle, neu)


func _installiere(quelle: String, neu: Dictionary) -> Ergebnis:
	var exe: String = OS.get_executable_path()
	var datei_neu: String = exe + ".neu"
	var datei_alt: String = exe + ".alt"

	meldung.emit("Lade Version %s …" % neu.version)
	var antwort: Array = await _hole(
		"%s/download/v%s/%s" % [quelle, neu.version, EXE_NAME], datei_neu, 0.0, neu.groesse
	)
	if _abgebrochen or antwort[0] != HTTPRequest.RESULT_SUCCESS or antwort[1] != 200:
		DirAccess.remove_absolute(datei_neu)
		if _abgebrochen:
			return Ergebnis.ABGEBROCHEN
		if antwort[0] in [
			HTTPRequest.RESULT_DOWNLOAD_FILE_CANT_OPEN, HTTPRequest.RESULT_DOWNLOAD_FILE_WRITE_ERROR
		]:
			return _fehler("Das Update lässt sich im Spielordner nicht speichern.")
		return _fehler("Der Download wurde unterbrochen.")

	meldung.emit("Prüfe Version %s …" % neu.version)
	await get_tree().process_frame
	await get_tree().process_frame
	if not ist_datei_richtig(datei_neu, neu.groesse, neu.sha256):
		DirAccess.remove_absolute(datei_neu)
		return _fehler("Die Prüfsumme des Updates stimmt nicht.")

	if not await tausche_geduldig(get_tree(), exe, datei_neu, datei_alt):
		DirAccess.remove_absolute(datei_neu)
		return _fehler("Die Spieldatei lässt sich nicht ersetzen.")

	meldung.emit("Starte Version %s …" % neu.version)
	if await _starte_neu(exe):
		return Ergebnis.NEUSTART

	# Die neue Version läuft auf diesem Rechner nicht: zurücktauschen und nicht erneut laden.
	_sperre_version(neu.version)
	if await tausche_geduldig(get_tree(), exe, datei_alt, datei_neu):
		DirAccess.remove_absolute(datei_neu)
	return _fehler("Version %s startet nicht, die vorherige läuft weiter." % neu.version)


func _starte_neu(exe: String) -> bool:
	var argumente: PackedStringArray = []
	if DisplayServer.get_name() == "headless":
		argumente.append("--headless")
	argumente.append("--")
	argumente.append_array(OS.get_cmdline_user_args())
	argumente.append(ARG_AKTUALISIERT)
	var prozess: int = OS.create_process(exe, argumente)
	if prozess <= 0:
		return false
	var ende: int = Time.get_ticks_msec() + int(PROBEZEIT * 1000.0)
	while Time.get_ticks_msec() < ende:
		await get_tree().create_timer(0.1).timeout
		if not OS.is_process_running(prozess):
			# Wer das neue Fenster sofort schließt, hinterlässt den Code 0. Das ist kein Absturz.
			return OS.get_process_exit_code(prozess) == 0
	return true


## Lädt eine Adresse in den Speicher oder in `ziel`. Ergebnis wie bei HTTPRequest.request_completed.
func _hole(adresse: String, ziel: String, wartezeit: float, groesse: int = 0) -> Array:
	_anfrage = HTTPRequest.new()
	_anfrage.use_threads = true
	_anfrage.timeout = wartezeit
	_anfrage.download_file = ziel
	if ziel.is_empty():
		_anfrage.body_size_limit = 65536
	else:
		_anfrage.download_chunk_size = 1 << 20
		_anfrage.body_size_limit = groesse
	add_child(_anfrage)
	var antwort: Array = [HTTPRequest.RESULT_CANT_CONNECT, 0, [], PackedByteArray()]
	if _anfrage.request(adresse) == OK:
		if not ziel.is_empty():
			_beobachte(_anfrage, groesse)
		antwort = await _anfrage.request_completed
	_anfrage.queue_free()
	_anfrage = null
	return antwort


## Meldet den Fortschritt und beendet einen Download, bei dem nichts mehr ankommt.
func _beobachte(anfrage: HTTPRequest, groesse: int) -> void:
	var zuletzt: int = -1
	var zeit: int = Time.get_ticks_msec()
	while is_instance_valid(anfrage) and anfrage == _anfrage:
		var geladen: int = anfrage.get_downloaded_bytes()
		if geladen != zuletzt:
			zuletzt = geladen
			zeit = Time.get_ticks_msec()
			fortschritt.emit(float(geladen) / float(groesse))
		elif Time.get_ticks_msec() - zeit > int(WARTEZEIT_STILLSTAND * 1000.0):
			anfrage.cancel_request()
			anfrage.request_completed.emit(HTTPRequest.RESULT_TIMEOUT, 0, PackedStringArray(), PackedByteArray())
			return
		await get_tree().create_timer(0.1).timeout


func _fehler(text: String) -> Ergebnis:
	fehlertext = text
	push_warning("Update: " + text)
	return Ergebnis.FEHLER


func _gesperrte_version() -> String:
	var merker: ConfigFile = ConfigFile.new()
	merker.load(MERKDATEI)
	return str(merker.get_value("update", "startet_nicht", ""))


func _sperre_version(version: String) -> void:
	var merker: ConfigFile = ConfigFile.new()
	merker.set_value("update", "startet_nicht", version)
	merker.save(MERKDATEI)
