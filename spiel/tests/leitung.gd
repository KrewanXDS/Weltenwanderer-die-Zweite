class_name Leitung
extends RefCounted
## Schlechte Internetleitung für Tests: reicht UDP-Pakete zwischen Spielern und Server weiter, aber
## verspätet, unregelmäßig und mit Verlust. Läuft in einem eigenen Thread.

var port: int
## Je Richtung in Millisekunden
var verzoegerung: float
var schwankung: float
## Anteil verlorener Pakete, 0 bis 1
var verlust: float

var _ziel: int
var _vorn: PacketPeerUDP = PacketPeerUDP.new()
var _thread: Thread = Thread.new()
var _ende: bool = false
var _hinten: Dictionary[int, PacketPeerUDP] = {}
var _unterwegs: Array[Dictionary] = []
var _zufall: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(ziel: int, je_richtung: float, schwankt: float, verliert: float) -> void:
	_ziel = ziel
	verzoegerung = je_richtung
	schwankung = schwankt
	verlust = verliert
	_zufall.seed = 7
	port = Sitzung.freier_port()
	_vorn.bind(port, Netz.NUR_HIER)
	_thread.start(_laufe)


func beende() -> void:
	_ende = true
	_thread.wait_to_finish()


func _laufe() -> void:
	while not _ende:
		while _vorn.get_available_packet_count() > 0:
			var daten: PackedByteArray = _vorn.get_packet()
			var von: int = _vorn.get_packet_port()
			if not _hinten.has(von):
				_hinten[von] = PacketPeerUDP.new()
				_hinten[von].connect_to_host(Netz.NUR_HIER, _ziel)
			_nimm(daten, von, true)
		for von: int in _hinten:
			while _hinten[von].get_available_packet_count() > 0:
				_nimm(_hinten[von].get_packet(), von, false)
		_stelle_zu()
		OS.delay_usec(500)


func _nimm(daten: PackedByteArray, spieler: int, zum_server: bool) -> void:
	if _zufall.randf() >= verlust:
		var ab: float = Time.get_ticks_usec() / 1000.0 + verzoegerung + _zufall.randf_range(-schwankung, schwankung)
		_unterwegs.append({"ab": ab, "daten": daten, "spieler": spieler, "zum_server": zum_server})


func _stelle_zu() -> void:
	var jetzt: float = Time.get_ticks_usec() / 1000.0
	var rest: Array[Dictionary] = []
	for p: Dictionary in _unterwegs:
		if p.ab > jetzt:
			rest.append(p)
		elif p.zum_server:
			_hinten[p.spieler].put_packet(p.daten)
		else:
			_vorn.set_dest_address(Netz.NUR_HIER, p.spieler)
			_vorn.put_packet(p.daten)
	_unterwegs = rest
