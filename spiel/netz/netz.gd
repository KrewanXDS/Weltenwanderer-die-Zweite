extends Node
## Verbindung zwischen Spieler und Server (Autoload "Netz"). Hier stehen alle Nachrichten.
## Der Spieler schickt nur Eingaben. Ort, Treffer und Schaden kommen immer vom Server.

signal willkommen(startwert: int, stand: Array, ziele: PackedByteArray)
signal stand_erhalten(nummer: int, stand: Array)
signal schuss_erhalten(schuss: Dictionary)
signal ziel_erhalten(kennung: int, steht: bool)
signal getrennt(grund: String)

signal spieler_angemeldet(kennung: int)
signal spieler_gegangen(kennung: int)
signal eingaben_erhalten(kennung: int, eingaben: Array[Eingabe])

const PROTOKOLL: int = 1
const NUR_HIER: String = "127.0.0.1"
const PORT: int = 27420
const KANAL_EINGABE: int = 1
const KANAL_STAND: int = 2
const HOECHSTENS_EINGABEN: int = 8

var _angemeldet: Dictionary[int, bool] = {}


func _ready() -> void:
	multiplayer.peer_disconnected.connect(_peer_getrennt)
	multiplayer.peer_connected.connect(_verwirf_nichts)
	multiplayer.connected_to_server.connect(func() -> void: _anmelden.rpc_id(1, PROTOKOLL))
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


func verbinde(adresse: String, port: int) -> Error:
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


# ---------- Spieler -> Server ----------
## Schickt die neueste Eingabe und die davor noch einmal, falls ein Paket verloren ging.
func sende_eingaben(eingaben: Array[Eingabe]) -> void:
	if not ist_verbunden():
		return
	var puffer: StreamPeerBuffer = StreamPeerBuffer.new()
	for e: Eingabe in eingaben:
		e.schreibe(puffer)
	_eingaben.rpc_id(1, puffer.data_array)


@rpc("any_peer", "call_remote", "reliable")
func _anmelden(protokoll: int) -> void:
	if not multiplayer.is_server():
		return
	var kennung: int = multiplayer.get_remote_sender_id()
	if protokoll != PROTOKOLL:
		_ablehnen.rpc_id(kennung, "Spiel und Server haben verschiedene Versionen. Bitte beide aktualisieren.")
		return
	if not _angemeldet.has(kennung):
		_angemeldet[kennung] = true
		spieler_angemeldet.emit(kennung)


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
func sende_willkommen(kennung: int, startwert: int, stand: Array, ziele: PackedByteArray) -> void:
	_willkommen.rpc_id(kennung, startwert, stand, ziele)


func sende_stand(kennung: int, nummer: int, stand: Array) -> void:
	_stand.rpc_id(kennung, nummer, stand)


func sende_schuss(kennung: int, schuss: Dictionary) -> void:
	_schuss.rpc_id(kennung, schuss)


func sende_ziel(kennung: int, ziel: int, steht: bool) -> void:
	_ziel.rpc_id(kennung, ziel, steht)


@rpc("authority", "call_remote", "reliable")
func _ablehnen(grund: String) -> void:
	_beende(grund)


@rpc("authority", "call_remote", "reliable")
func _willkommen(startwert: int, stand: Array, ziele: PackedByteArray) -> void:
	willkommen.emit(startwert, stand, ziele)


@rpc("authority", "call_remote", "unreliable_ordered", KANAL_STAND)
func _stand(nummer: int, stand: Array) -> void:
	stand_erhalten.emit(nummer, stand)


@rpc("authority", "call_remote", "reliable")
func _schuss(schuss: Dictionary) -> void:
	schuss_erhalten.emit(schuss)


@rpc("authority", "call_remote", "reliable")
func _ziel(kennung: int, steht: bool) -> void:
	ziel_erhalten.emit(kennung, steht)


## ENet lässt sonst bei schwankender Laufzeit von sich aus unzuverlässige Pakete weg, auch ohne Stau.
func _verwirf_nichts(kennung: int) -> void:
	var peer: ENetMultiplayerPeer = multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if peer != null and peer.get_peer(kennung) != null:
		peer.get_peer(kennung).throttle_configure(5000, 32, 0)


func _peer_getrennt(kennung: int) -> void:
	if _angemeldet.erase(kennung):
		spieler_gegangen.emit(kennung)


func _beende(grund: String) -> void:
	trenne.call_deferred()
	getrennt.emit(grund)
