extends Node
## Verbindung zwischen Spieler und Server (Autoload "Netz"). Hier stehen alle Nachrichten.
## Der Spieler schickt nur Eingaben. Ort, Treffer und Schaden kommen immer vom Server.
##
## Ablauf: Versionen vergleichen, anmelden (mit Namen), Raum annehmen, Karte laden, Runde betreten.
## Zwischen "angenommen" und "betrete_runde" stehen alle im Lager. Nach der Runde kehren sie dorthin zurück.

## Beim Spieler
signal angenommen(nr: int, raum: Dictionary)
signal raum_geaendert(raum: Dictionary)
signal leute_geaendert(leute: Array)
signal willkommen(startwert: int, ziele: PackedByteArray, tueren: PackedByteArray)
signal eingestiegen(einstieg: int, stand: Array, gier: float)
signal stand_erhalten(takt: int, nummer: int, einstieg: int, leben: int, stand: Array, andere: PackedByteArray)
signal schuss_erhalten(schuss: Dictionary)
## waffe ist hier und bei ausgeschaltet die Nummer nach Waffenregel.WAFFEN
signal fremdschuss_erhalten(nr: int, takt: int, waffe: int, orte: PackedVector3Array, am_koerper: int)
## Ein anderer führt das Messer. was = Bewegung nach Messerbahn, TREFFER oder WAND
signal fremdhieb_erhalten(nr: int, takt: int, was: int, ort: Vector3)
signal schaden_erhalten(leben: int, schaden: int, von: Vector3)
signal ausgeschaltet(taeter: int, opfer: int, kopf: bool, waffe: int)
signal ziel_erhalten(kennung: int, steht: bool)
signal tuer_erhalten(kennung: int, zustand: int)
## Paare aus Platznummer und Leben
signal beobachtung_erhalten(leben: PackedByteArray)
## Eigene Zahlen der Runde, siehe Rundenwerte.bilanz()
signal auswertung_erhalten(bilanz: Dictionary)
signal getrennt(grund: String)

## Auf dem Server
signal spieler_angemeldet(kennung: int, angaben: Dictionary)
signal spieler_bereit(kennung: int)
signal spieler_gegangen(kennung: int)
signal eingaben_erhalten(kennung: int, eingaben: Array[Eingabe])
signal bereit_gemeldet(kennung: int, an: bool)
signal waffen_gewaehlt(kennung: int, haupt: int, pistole: int, platz: int)
signal team_gewaehlt(kennung: int, team: int)
signal runde_verlassen(kennung: int)
## Nur vom Anführer, das prüft der Server
signal raum_gewaehlt(kennung: int, karte: String, spielart: String)
signal runde_gestartet(kennung: int)
signal runde_beendet(kennung: int)

## Bei jeder Änderung an den Nachrichten erhöhen.
const PROTOKOLL: int = 10
const NUR_HIER: String = "127.0.0.1"
const PORT: int = 27420
const KANAL_EINGABE: int = 1
const KANAL_STAND: int = 2
const KANAL_FREMDSCHUSS: int = 3
const HOECHSTENS_EINGABEN: int = 8
## So lange darf eine Seite schweigen. Auf langsamen Rechnern steht das Spiel beim Laden der Karte still.
const LADEZEIT_MS: int = 12000
## Danach gilt die Anmeldung als gescheitert, und die Sitzung versucht es neu.
const PRUEFZEIT: float = 6.0
const FALSCHE_VERSION: String = "Spiel und Server haben verschiedene Versionen. Bitte beide neu starten, dann holen sie das Update."

var _angemeldet: Dictionary[int, bool] = {}
var _angaben: Dictionary = {}


func _ready() -> void:
	var netz: SceneMultiplayer = multiplayer as SceneMultiplayer
	# Spieler erreichen nur den Server, nie einander. Die Versionen werden verglichen, bevor irgendeine andere Nachricht fließt. Das klappt auch dann
	# noch, wenn sich die Nachrichten selbst geändert haben.
	netz.server_relay = false
	netz.auth_callback = _pruefe_version
	netz.peer_authenticating.connect(_beginne_pruefung)
	netz.auth_timeout = PRUEFZEIT
	multiplayer.peer_disconnected.connect(_peer_getrennt)
	multiplayer.peer_connected.connect(_verwirf_nichts)
	multiplayer.connected_to_server.connect(func() -> void: _anmelden.rpc_id(1, _angaben))
	multiplayer.server_disconnected.connect(func() -> void: _beende("Der Server ist nicht mehr da."))


func ist_verbunden() -> bool:
	var peer: MultiplayerPeer = multiplayer.multiplayer_peer
	return peer is ENetMultiplayerPeer and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


func starte_server(port: int, nur_hier: bool, hoechstens: int) -> Error:
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	if nur_hier:
		peer.set_bind_ip(NUR_HIER)
	# Keine Kanalzahl angeben: Godot 4.7.2 hält sie für die Bandbreite und wirft dann fast alle
	# Eingaben weg (enet_multiplayer_peer.cpp, create_server).
	var fehler: Error = peer.create_server(port, hoechstens)
	if fehler == OK:
		multiplayer.multiplayer_peer = peer
	return fehler


## angaben gehen bei der Anmeldung an den Server: name und waffe, dazu schluessel beim Gastgeber.
func verbinde(adresse: String, port: int, angaben: Dictionary) -> Error:
	_angaben = angaben
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	var fehler: Error = peer.create_client(adresse, port)
	if fehler == OK:
		multiplayer.multiplayer_peer = peer
	return fehler


func trenne() -> void:
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_angemeldet.clear()


## Laufzeit hin und zurück in Millisekunden
func laufzeit(kennung: int) -> int:
	var peer: ENetPacketPeer = _enet(kennung)
	return roundi(peer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)) if peer != null else 0


# ---------- Versionen vergleichen ----------
func _beginne_pruefung(kennung: int) -> void:
	if not multiplayer.is_server():
		(multiplayer as SceneMultiplayer).send_auth(kennung, str(PROTOKOLL).to_utf8_buffer())


func _pruefe_version(kennung: int, daten: PackedByteArray) -> void:
	var netz: SceneMultiplayer = multiplayer as SceneMultiplayer
	var passt: bool = daten.get_string_from_utf8() == str(PROTOKOLL)
	if multiplayer.is_server():
		netz.send_auth(kennung, str(PROTOKOLL).to_utf8_buffer())
	if passt:
		netz.complete_auth(kennung)
	elif not multiplayer.is_server():
		_beende(FALSCHE_VERSION)


# ---------- Spieler -> Server ----------
## Die Karte ist geladen, ab jetzt spielt man mit.
func betrete_runde() -> void:
	_betreten.rpc_id(1)


## Im Lager: bereit zum Start. Nach der Runde: zurück ins Lager, ohne die Tabelle abzuwarten.
func melde_bereit(an: bool) -> void:
	_bereit.rpc_id(1, an)


## Nummern nach Waffenregel.WAFFEN, platz = welche davon man beim Einstieg in der Hand hält
func waehle_waffen(haupt: int, pistole: int, platz: int) -> void:
	_waffen.rpc_id(1, haupt, pistole, platz)


## 0 = zu den anderen Menschen
func waehle_team(team: int) -> void:
	_team.rpc_id(1, team)


func waehle_raum(karte: String, spielart: String) -> void:
	_waehle_raum.rpc_id(1, karte, spielart)


func starte_runde() -> void:
	_starte_runde.rpc_id(1)


## Für alle. Danach stehen alle wieder im Lager.
func beende_runde() -> void:
	_beende_runde.rpc_id(1)


## Nur man selbst geht ins Lager zurück, die Verbindung bleibt.
func verlasse_runde() -> void:
	_verlasse_runde.rpc_id(1)


## Schickt die neueste Eingabe und die davor noch einmal, falls ein Paket verloren ging.
func sende_eingaben(eingaben: Array[Eingabe]) -> void:
	if not ist_verbunden():
		return
	var puffer: StreamPeerBuffer = StreamPeerBuffer.new()
	for e: Eingabe in eingaben:
		e.schreibe(puffer)
	_eingaben.rpc_id(1, puffer.data_array)


@rpc("any_peer", "call_remote", "reliable")
func _anmelden(angaben: Dictionary) -> void:
	var kennung: int = multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and not _angemeldet.has(kennung):
		_angemeldet[kennung] = true
		spieler_angemeldet.emit(kennung, angaben)


@rpc("any_peer", "call_remote", "reliable")
func _betreten() -> void:
	var kennung: int = multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and _angemeldet.has(kennung):
		spieler_bereit.emit(kennung)


## Absender einer Nachricht an den Server, 0 wenn er nicht angemeldet ist
func _absender() -> int:
	var kennung: int = multiplayer.get_remote_sender_id()
	return kennung if multiplayer.is_server() and _angemeldet.has(kennung) else 0


@rpc("any_peer", "call_remote", "reliable")
func _bereit(an: bool) -> void:
	if _absender() != 0:
		bereit_gemeldet.emit(_absender(), an)


@rpc("any_peer", "call_remote", "reliable")
func _waffen(haupt: int, pistole: int, platz: int) -> void:
	if _absender() != 0:
		waffen_gewaehlt.emit(_absender(), haupt, pistole, platz)


@rpc("any_peer", "call_remote", "reliable")
func _team(team: int) -> void:
	if _absender() != 0:
		team_gewaehlt.emit(_absender(), team)


@rpc("any_peer", "call_remote", "reliable")
func _waehle_raum(karte: String, spielart: String) -> void:
	if _absender() != 0:
		raum_gewaehlt.emit(_absender(), karte, spielart)


@rpc("any_peer", "call_remote", "reliable")
func _starte_runde() -> void:
	if _absender() != 0:
		runde_gestartet.emit(_absender())


@rpc("any_peer", "call_remote", "reliable")
func _beende_runde() -> void:
	if _absender() != 0:
		runde_beendet.emit(_absender())


@rpc("any_peer", "call_remote", "reliable")
func _verlasse_runde() -> void:
	if _absender() != 0:
		runde_verlassen.emit(_absender())


@rpc("any_peer", "call_remote", "unreliable_ordered", KANAL_EINGABE)
func _eingaben(daten: PackedByteArray) -> void:
	var kennung: int = multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or not _angemeldet.has(kennung):
		return
	if daten.size() % Eingabe.LAENGE != 0 or daten.size() > Eingabe.LAENGE * HOECHSTENS_EINGABEN:
		return
	var puffer: StreamPeerBuffer = StreamPeerBuffer.new()
	puffer.data_array = daten
	var eingaben: Array[Eingabe] = []
	while puffer.get_available_bytes() >= Eingabe.LAENGE:
		var e: Eingabe = Eingabe.lies(puffer)
		if e == null:
			return
		eingaben.append(e)
	eingaben_erhalten.emit(kennung, eingaben)


# ---------- Server -> Spieler ----------
## raum enthält karte, spielart, phase, anfuehrer, sieger, punkte (je Team), start_in (Sekunden bis zum
## Startsignal, 0 = läuft, -1 = wartet noch auf Leute) und rest (Sekunden bis zum Ende, -1 = ohne).
func sende_angenommen(kennung: int, nr: int, raum: Dictionary) -> void:
	_angenommen.rpc_id(kennung, nr, raum)


func sende_raum(kennung: int, raum: Dictionary) -> void:
	_raum.rpc_id(kennung, raum)


## Je Teilnehmer eine Zeile nach Teilnehmer.Spalte
func sende_leute(kennung: int, leute: Array) -> void:
	_leute.rpc_id(kennung, leute)


## tueren: je Tür ihr Zustand + 1
func sende_willkommen(kennung: int, startwert: int, ziele: PackedByteArray, tueren: PackedByteArray) -> void:
	_willkommen.rpc_id(kennung, startwert, ziele, tueren)


## einstieg zählt die Leben. Stände mit anderer Zahl gehören zu einem früheren oder späteren.
func sende_einstieg(kennung: int, einstieg: int, stand: Array, gier: float) -> void:
	_einstieg.rpc_id(kennung, einstieg, stand, gier)


func sende_stand(kennung: int, takt: int, nummer: int, einstieg: int, leben: int, stand: Array, andere: PackedByteArray) -> void:
	_stand.rpc_id(kennung, takt, nummer, einstieg, leben, stand, andere)


func sende_schuss(kennung: int, schuss: Dictionary) -> void:
	_schuss.rpc_id(kennung, schuss)


func sende_fremdschuss(kennung: int, nr: int, takt: int, waffe: int, orte: PackedVector3Array, am_koerper: int) -> void:
	_fremdschuss.rpc_id(kennung, nr, takt, waffe, orte, am_koerper)


func sende_fremdhieb(kennung: int, nr: int, takt: int, was: int, ort: Vector3) -> void:
	_fremdhieb.rpc_id(kennung, nr, takt, was, ort)


func sende_schaden(kennung: int, leben: int, schaden: int, von: Vector3) -> void:
	_schaden.rpc_id(kennung, leben, schaden, von)


func sende_ausgeschaltet(kennung: int, taeter: int, opfer: int, kopf: bool, waffe: int) -> void:
	_ausgeschaltet.rpc_id(kennung, taeter, opfer, kopf, waffe)


func sende_ziel(kennung: int, ziel: int, steht: bool) -> void:
	_ziel.rpc_id(kennung, ziel, steht)


func sende_tuer(kennung: int, tuer: int, zustand: int) -> void:
	_tuer.rpc_id(kennung, tuer, zustand)


## Nur an Ausgeschiedene
func sende_beobachtung(kennung: int, leben: PackedByteArray) -> void:
	_beobachtung.rpc_id(kennung, leben)


func sende_auswertung(kennung: int, bilanz: Dictionary) -> void:
	_auswertung.rpc_id(kennung, bilanz)


func sende_ende(kennung: int, grund: String) -> void:
	_ende.rpc_id(kennung, grund)


@rpc("authority", "call_remote", "reliable")
func _angenommen(nr: int, raum: Dictionary) -> void:
	angenommen.emit(nr, raum)


@rpc("authority", "call_remote", "reliable")
func _raum(raum: Dictionary) -> void:
	raum_geaendert.emit(raum)


@rpc("authority", "call_remote", "reliable")
func _leute(leute: Array) -> void:
	leute_geaendert.emit(leute)


@rpc("authority", "call_remote", "reliable")
func _willkommen(startwert: int, ziele: PackedByteArray, tueren: PackedByteArray) -> void:
	willkommen.emit(startwert, ziele, tueren)


@rpc("authority", "call_remote", "reliable")
func _einstieg(einstieg: int, stand: Array, gier: float) -> void:
	eingestiegen.emit(einstieg, stand, gier)


@rpc("authority", "call_remote", "unreliable_ordered", KANAL_STAND)
func _stand(takt: int, nummer: int, einstieg: int, leben: int, stand: Array, andere: PackedByteArray) -> void:
	stand_erhalten.emit(takt, nummer, einstieg, leben, stand, andere)


@rpc("authority", "call_remote", "reliable")
func _schuss(schuss: Dictionary) -> void:
	schuss_erhalten.emit(schuss)


@rpc("authority", "call_remote", "unreliable", KANAL_FREMDSCHUSS)
func _fremdschuss(nr: int, takt: int, waffe: int, orte: PackedVector3Array, am_koerper: int) -> void:
	fremdschuss_erhalten.emit(nr, takt, waffe, orte, am_koerper)


@rpc("authority", "call_remote", "unreliable", KANAL_FREMDSCHUSS)
func _fremdhieb(nr: int, takt: int, was: int, ort: Vector3) -> void:
	fremdhieb_erhalten.emit(nr, takt, was, ort)


@rpc("authority", "call_remote", "reliable")
func _schaden(leben: int, schaden: int, von: Vector3) -> void:
	schaden_erhalten.emit(leben, schaden, von)


@rpc("authority", "call_remote", "reliable")
func _ausgeschaltet(taeter: int, opfer: int, kopf: bool, waffe: int) -> void:
	ausgeschaltet.emit(taeter, opfer, kopf, waffe)


@rpc("authority", "call_remote", "reliable")
func _ziel(kennung: int, steht: bool) -> void:
	ziel_erhalten.emit(kennung, steht)


@rpc("authority", "call_remote", "reliable")
func _tuer(kennung: int, zustand: int) -> void:
	tuer_erhalten.emit(kennung, zustand)


@rpc("authority", "call_remote", "unreliable")
func _beobachtung(leben: PackedByteArray) -> void:
	beobachtung_erhalten.emit(leben)


@rpc("authority", "call_remote", "reliable")
func _auswertung(bilanz: Dictionary) -> void:
	auswertung_erhalten.emit(bilanz)


@rpc("authority", "call_remote", "reliable")
func _ende(grund: String) -> void:
	_beende(grund)


func _enet(kennung: int) -> ENetPacketPeer:
	var peer: ENetMultiplayerPeer = multiplayer.multiplayer_peer as ENetMultiplayerPeer
	return peer.get_peer(kennung) if peer != null else null


## ENet lässt sonst bei schwankender Laufzeit von sich aus unzuverlässige Pakete weg, auch ohne Stau.
func _verwirf_nichts(kennung: int) -> void:
	var peer: ENetPacketPeer = _enet(kennung)
	if peer != null:
		peer.throttle_configure(5000, 32, 0)
		peer.set_timeout(32, LADEZEIT_MS, LADEZEIT_MS * 2)


func _peer_getrennt(kennung: int) -> void:
	if _angemeldet.erase(kennung):
		spieler_gegangen.emit(kennung)


func _beende(grund: String) -> void:
	trenne.call_deferred()
	getrennt.emit(grund)
