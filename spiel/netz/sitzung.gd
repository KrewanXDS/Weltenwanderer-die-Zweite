extends Node
## Hält die Verbindung zu einer Runde (Autoload "Sitzung"), unabhängig davon, welche Szene gerade offen ist.
## Startet bei Bedarf den eigenen Server im Hintergrund, verbindet sich und merkt sich, wer dabei ist.
## Menü, Lobby und Runde lesen nur von hier.

## Der Server hat uns angenommen. raum steht bereit, die Runde kann geladen werden.
signal bereit
signal gescheitert(grund: String)
signal leute_geaendert
## Andere Karte, Spielart, Phase oder anderer Anführer
signal raum_geaendert

enum Zustand { AUS, SUCHT, VERBUNDEN }

const WARTEN: float = 20.0
const WARTEN_FREMD: float = 10.0
## Danach wird neu angeklopft. Der eigene Server braucht einen Moment, bis er zuhört.
const VERSUCH: float = 2.0
const VERSUCH_FREMD: float = 4.5
## So lange darf der eigene Server brauchen, um sich zu verabschieden.
const ABSCHIED_MS: int = 900

var zustand: Zustand = Zustand.AUS
var raum: Dictionary = {}
## Eigene Platznummer in der Runde
var nr: int = 0
## Je Teilnehmer eine Zeile nach Teilnehmer.Spalte
var leute: Array = []
var server_pid: int = -1
var ist_gastgeber: bool = false
## Allein auf dem eigenen Rechner, ohne Lager für andere
var ist_allein: bool = false

var _adresse: String = ""
var _port: int = 0
var _angaben: Dictionary = {}
var _wartet: float = 0.0
var _versuch: float = 0.0
var _phase_endet_ms: int = 0
var _start_ms: int = 0


func _ready() -> void:
	set_process(false)
	Netz.angenommen.connect(_nimm_an)
	Netz.raum_geaendert.connect(_merke_raum)
	Netz.leute_geaendert.connect(_merke_leute)
	Netz.getrennt.connect(_falle_aus)


## Eigener Server, nur von diesem Rechner erreichbar. weitere = zusätzliche Startargumente
func spiele_allein(karte: String = "", art: StringName = Spielart.FREI, weitere: Array = []) -> void:
	beende()
	ist_allein = true
	_starte_eigenen(freier_port(), karte, [Spielserver.ARG_ALLEIN, "%s=%s" % [Spielserver.ARG_SPIELART, art]] + weitere)


## Eigener Server, den Freunde über Heimnetz oder Tailscale erreichen.
func eroeffne(port: int, karte: String = "", art: StringName = Spielart.DUELL) -> void:
	beende()
	var schluessel: String = Crypto.new().generate_random_bytes(16).hex_encode()
	ist_gastgeber = true
	_starte_eigenen(port, karte, ["%s=%s" % [Spielserver.ARG_SCHLUESSEL, schluessel], "%s=%s" % [Spielserver.ARG_SPIELART, art]], schluessel)


## ziel = Adresse oder Adresse:Port
func tritt_bei(ziel: String) -> void:
	beende()
	var teile: Array = zerlege(ziel)
	if teile.is_empty():
		_falle_aus.call_deferred("Diese Adresse ist ungültig. Beispiel: 192.168.178.20 oder 100.101.102.103:%d" % Netz.PORT)
		return
	_suche(teile[0], teile[1], WARTEN_FREMD)


## Trennt die Verbindung. Lief der Server hier, endet er mit.
func beende() -> void:
	set_process(false)
	zustand = Zustand.AUS
	Netz.trenne()
	raum = {}
	leute = []
	nr = 0
	ist_gastgeber = false
	ist_allein = false
	if server_pid <= 0:
		return
	# Der Server verabschiedet sich von den anderen und endet von selbst. Hängt er, wird er beendet:
	# Liefe er weiter, wäre die Exe für ein Update gesperrt.
	var ende: int = Time.get_ticks_msec() + ABSCHIED_MS
	while OS.is_process_running(server_pid) and Time.get_ticks_msec() < ende:
		OS.delay_msec(10)
	if OS.is_process_running(server_pid):
		OS.kill(server_pid)
	server_pid = -1


func zeile_von(gesucht: int) -> Array:
	for t: Array in leute:
		if t[Teilnehmer.Spalte.NR] == gesucht:
			return t
	return []


func name_von(gesucht: int) -> String:
	var t: Array = zeile_von(gesucht)
	return t[Teilnehmer.Spalte.NAME] if not t.is_empty() else "Spieler"


func phase() -> Spielserver.Phase:
	return raum.get("phase", Spielserver.Phase.LAGER)


func spielart() -> Spielart:
	return Spielart.finde(raum.get("spielart", ""))


func fuehrt_an() -> bool:
	return zustand == Zustand.VERBUNDEN and raum.get("anfuehrer", 0) == nr


## Sekunden bis zum Ende der Runde oder der Tabelle, -1 = ohne Ende
func restzeit() -> float:
	return maxf(0.0, (_phase_endet_ms - Time.get_ticks_msec()) / 1000.0) if raum.get("rest", -1.0) >= 0.0 else -1.0


## Sekunden bis zum Startsignal, 0 = es läuft, -1 = es fehlen noch Leute
func startsignal() -> float:
	if phase() != Spielserver.Phase.RUNDE or raum.get("start_in", 0.0) == 0.0:
		return 0.0
	return -1.0 if raum.start_in < 0.0 else maxf(0.0, (_start_ms - Time.get_ticks_msec()) / 1000.0)


## Eigenes Team, 0 = jeder gegen jeden
func team() -> int:
	return team_von(nr)


func team_von(gesucht: int) -> int:
	var t: Array = zeile_von(gesucht)
	return t[Teilnehmer.Spalte.TEAM] if not t.is_empty() else 0


func ist_freund(gesucht: int) -> bool:
	return gesucht != nr and team() > 0 and team_von(gesucht) == team()


func mit_teams() -> bool:
	return spielart() != null and spielart().teams > 0


func hat_gewonnen() -> bool:
	return raum.get("sieger", 0) != 0 and raum.sieger == (team() if mit_teams() else nr)


## Ergebnis: [adresse, port], leer bei Unsinn.
static func zerlege(ziel: String) -> Array:
	var sauber: String = ziel.strip_edges()
	var port: int = Netz.PORT
	# Eine IPv6-Adresse hat selbst Doppelpunkte, ihr Port steht hinter eckigen Klammern
	if sauber.count(":") == 1 or sauber.contains("]:"):
		var hinten: String = sauber.get_slice(":", sauber.count(":"))
		if not hinten.is_valid_int():
			return []
		port = hinten.to_int()
		sauber = sauber.left(sauber.length() - hinten.length() - 1)
	sauber = sauber.trim_prefix("[").trim_suffix("]")
	if sauber.is_empty() or sauber.contains(" ") or sauber.contains("/") or port < 1 or port > 65535:
		return []
	return [sauber, port]


static func freier_port() -> int:
	var probe: PacketPeerUDP = PacketPeerUDP.new()
	if probe.bind(0, Netz.NUR_HIER) != OK:
		return Netz.PORT
	var port: int = probe.get_local_port()
	probe.close()
	return port


## Startet dieselbe Exe noch einmal ohne Bild als Server. Ergebnis: Prozessnummer oder -1.
static func starte_server(port: int, karte: String, weitere: Array) -> int:
	var argumente: PackedStringArray = ["--headless"]
	if OS.has_feature("editor"):
		argumente.append_array(["--path", ProjectSettings.globalize_path("res://")])
	argumente.append_array(["--", Spielserver.ARG_SERVER, "%s=%d" % [Spielserver.ARG_PORT, port]])
	argumente.append_array(PackedStringArray(weitere))
	if not karte.is_empty():
		argumente.append("%s=%s" % [Spielserver.ARG_KARTE, karte])
	return OS.create_process(OS.get_executable_path(), argumente)


## Adressen, unter denen Freunde diesen Rechner erreichen: [[Bezeichnung, Adresse], …]
static func eigene_adressen() -> Array:
	var gefunden: Array = []
	for karte: Dictionary in IP.get_local_interfaces():
		var bezeichnung: String = "%s %s" % [karte.friendly, karte.name]
		for adresse: String in karte.addresses:
			var art: String = art_der_adresse(adresse, bezeichnung)
			if not art.is_empty():
				gefunden.append([art, adresse])
	gefunden.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return gefunden


## Der übliche Port muss nicht dabeistehen.
static func mit_port(adresse: String, port: int) -> String:
	return adresse if port == Netz.PORT else "%s:%d" % [adresse, port]


## Was der Gastgeber seinen Freunden schickt: [[Netz, Adresse], …]. Leer, wenn die Runde nicht von hier kommt.
func einladungen() -> Array:
	return eigene_adressen().map(func(e: Array) -> Array: return [e[0], mit_port(e[1], _port)]) if ist_gastgeber else []


func einladung() -> PackedStringArray:
	return PackedStringArray(einladungen().map(func(e: Array) -> String: return "  ".join(e)))


## Heimnetz, Tailscale oder leer, wenn Freunde mit der Adresse nichts anfangen können.
static func art_der_adresse(adresse: String, karte: String) -> String:
	var teile: PackedStringArray = adresse.split(".")
	if teile.size() != 4:
		return ""
	var a: int = teile[0].to_int()
	var b: int = teile[1].to_int()
	if a == 100 and b >= 64 and b < 128:
		return "Tailscale"
	for fremd: String in ["vEthernet", "VirtualBox", "VMware", "WSL", "docker", "Hyper-V"]:
		if karte.containsn(fremd):
			return ""
	if a == 10 or (a == 192 and b == 168) or (a == 172 and b >= 16 and b < 32):
		return "Heimnetz"
	return ""


func _starte_eigenen(port: int, karte: String, weitere: Array, schluessel: String = "") -> void:
	server_pid = starte_server(port, karte, weitere)
	if server_pid < 0:
		_falle_aus.call_deferred("Der Server im Hintergrund lässt sich nicht starten.")
		return
	_suche(Netz.NUR_HIER, port, WARTEN, schluessel)


func _suche(adresse: String, port: int, hoechstens: float, schluessel: String = "") -> void:
	_adresse = adresse
	_port = port
	_angaben = {"name": Einstellungen.spielername, "ausruestung": Ausruestungen.nummer_von(Einstellungen.ausruestung), "waffe": Einstellungen.startwaffe}
	if not schluessel.is_empty():
		_angaben.schluessel = schluessel
	_wartet = hoechstens
	_versuch = VERSUCH if server_pid > 0 else VERSUCH_FREMD
	zustand = Zustand.SUCHT
	Netz.verbinde(_adresse, _port, _angaben)
	set_process(true)


func _process(dt: float) -> void:
	# Ein einzelnes langsames Bild beim Laden soll keinen laufenden Versuch abbrechen
	_wartet -= minf(dt, 0.1)
	_versuch -= minf(dt, 0.1)
	if server_pid > 0 and not OS.is_process_running(server_pid):
		_falle_aus("Der Server im Hintergrund ist nicht gestartet. Läuft auf Port %d schon ein Lager?" % _port)
	elif _wartet <= 0.0:
		_falle_aus("Unter %s, Port %d antwortet niemand." % [_adresse, _port])
	elif _versuch <= 0.0 and not Netz.ist_verbunden():
		_versuch = VERSUCH if server_pid > 0 else VERSUCH_FREMD
		Netz.verbinde(_adresse, _port, _angaben)


func _nimm_an(neue_nr: int, neuer_raum: Dictionary) -> void:
	set_process(false)
	nr = neue_nr
	zustand = Zustand.VERBUNDEN
	_merke_raum(neuer_raum)
	bereit.emit()


func _merke_raum(neu: Dictionary) -> void:
	raum = neu
	_phase_endet_ms = Time.get_ticks_msec() + roundi(maxf(0.0, neu.get("rest", 0.0)) * 1000.0)
	_start_ms = Time.get_ticks_msec() + roundi(maxf(0.0, neu.get("start_in", 0.0)) * 1000.0)
	raum_geaendert.emit()


func _merke_leute(neu: Array) -> void:
	leute = neu
	leute_geaendert.emit()


func _falle_aus(grund: String) -> void:
	beende()
	gescheitert.emit(grund)


func _exit_tree() -> void:
	beende()
