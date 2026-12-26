class_name Zuschauer
extends Node
## Nach dem Ausscheiden: Man sieht durch die Augen eines anderen, bis man selbst wieder einsteigt.
## Wie im alten Spiel nur dem eigenen Team. Spielt jeder für sich, allen.

## So lange sieht man erst den eigenen Sturz. Wer vorher drückt, wechselt sofort.
const STURZ: float = 1.6
## In diesem Moment gilt ein Tastendruck noch dem Kampf.
const TASTEN_AB: float = 0.5
## Scheidet der Beobachtete aus, bleibt der Blick kurz bei ihm.
const NACHBLICK: float = 1.0
const WIEDER_NACH: float = Spielserver.WIEDEREINSTIEG / 60.0

## Platznummer dessen, dem man zusieht, 0 = niemandem
var ziel: int = 0
## Leben der anderen nach Platznummer, wie es der Server zuletzt gemeldet hat
var leben: Dictionary[int, int] = {}

var _aktiv: bool = false
var _seit: float = 0.0
var _weg_seit: float = 0.0

@onready var _runde: Runde = get_parent()
@onready var _leiste: Zuschauerleiste = $Leiste


func _ready() -> void:
	Netz.beobachtung_erhalten.connect(_merke_leben)


func beginne() -> void:
	_aktiv = true
	_seit = 0.0
	leben.clear()


func beende() -> void:
	_aktiv = false
	_schaue(0)


## Nach den Mitspielern und vor der Kamera aufrufen, damit beide dasselbe Bild zeigen.
func bild(dt: float) -> void:
	if not _aktiv:
		return
	_seit += dt
	if ziel == 0:
		if _seit >= STURZ:
			wechsle(1)
	elif not _runde.mitspieler.has(ziel):
		wechsle(1)
	else:
		_weg_seit = 0.0 if ziele().has(ziel) else _weg_seit + dt
		if _weg_seit > NACHBLICK:
			wechsle(1)
	_leiste.visible = ziel != 0 and Sitzung.phase() == Spielserver.Phase.RUNDE
	if _leiste.visible:
		var wer: Mitspieler = _runde.mitspieler[ziel]
		var wahl: Array[int] = ziele()
		_leiste.zeige(wer.lage, leben.get(ziel, 0) if wer.lage.hat(Lage.Merkmal.LEBT) else 0, wahl.find(ziel), wahl.size(), WIEDER_NACH - _seit)


## richtung 1 = der nächste, -1 = der davor
func wechsle(richtung: int) -> void:
	_schaue(naechster(ziele(), ziel, richtung))


## Alle, denen man gerade zusehen darf
func ziele() -> Array[int]:
	var liste: Array[int] = []
	for m: Mitspieler in _runde.mitspieler.values():
		if m.lage != null and m.lage.hat(Lage.Merkmal.LEBT) and (Sitzung.team() == 0 or Sitzung.ist_freund(m.nr)):
			liste.append(m.nr)
	liste.sort()
	return liste


## Ist der bisherige nicht mehr dabei, beginnt es beim ersten. 0, wenn niemand da ist.
static func naechster(liste: Array[int], bisher: int, richtung: int) -> int:
	if liste.is_empty():
		return 0
	var i: int = liste.find(bisher)
	return liste[0] if i < 0 else liste[posmod(i + richtung, liste.size())]


func _schaue(neu: int) -> void:
	if _runde.mitspieler.has(ziel):
		_runde.mitspieler[ziel].aus_den_augen = false
	ziel = neu
	_weg_seit = 0.0
	var wer: Mitspieler = _runde.mitspieler.get(ziel)
	if wer != null:
		wer.aus_den_augen = true
	_runde.steuerung.schaue_durch(wer)
	_runde.anzeige.schaut = wer != null
	if wer == null:
		_leiste.hide()


func _merke_leben(paare: PackedByteArray) -> void:
	for i: int in range(0, paare.size() - 1, 2):
		leben[paare[i]] = paare[i + 1]


func _unhandled_input(ereignis: InputEvent) -> void:
	if not _aktiv or _seit < TASTEN_AB or not _runde.steuerung.bedienbar or ereignis.is_echo() or Sitzung.phase() != Spielserver.Phase.RUNDE:
		return
	if ereignis.is_action_pressed(&"links"):
		wechsle(-1)
	elif ereignis.is_action_pressed(&"rechts") or ereignis.is_action_pressed(&"springen") or ereignis.is_action_pressed(&"feuer"):
		wechsle(1)
