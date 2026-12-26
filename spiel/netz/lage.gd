class_name Lage
extends RefCounted
## Was man von einem Teilnehmer in einem Takt sieht: Ort, Blick, Haltung, Waffe. Der Server verschickt
## sie 30-mal je Sekunde und merkt sie sich, um Treffer zurückzurechnen.

enum Merkmal { LEBT = 1, AM_BODEN = 2, RUTSCHT = 4, KLETTERT = 8, SPRINTET = 16, ZIELT = 32, SCHUTZ = 64, PATRONEN = 128 }

const LAENGE: int = 27
const NICHT: float = -1.0

## Platznummer des Teilnehmers in der Runde, ab 1
var nr: int = 0
var merkmale: int = 0
var ort: Vector3 = Vector3.ZERO
var tempo: Vector3 = Vector3.ZERO
var gier: float = 0.0
var nick: float = 0.0
var hoehe: float = 1.8
## Nummer der Waffe in der Hand, nach Waffenregel.WAFFEN
var waffe: int = 0
## Fortschritt des Nachladens 0 bis 1, NICHT = lädt nicht
var laden: float = NICHT


static func von(spieler: Spieler, neue_nr: int, lebt: bool, schutz: bool) -> Lage:
	var z: Bewegungszustand = spieler.bewegung.zustand
	var w: Waffenregel = spieler.waffen
	var l: Lage = Lage.new()
	l.nr = neue_nr
	l.ort = z.ort
	l.tempo = z.tempo
	l.gier = spieler.gier
	l.nick = spieler.nick
	l.hoehe = z.hoehe
	l.waffe = w.nummer()
	if w.laedt():
		l.laden = clampf(1.0 - w.laden_rest / w.laden_dauer, 0.0, 1.0)
	l._setze(Merkmal.LEBT, lebt)
	l._setze(Merkmal.AM_BODEN, z.am_boden)
	l._setze(Merkmal.RUTSCHT, z.rutscht)
	l._setze(Merkmal.KLETTERT, z.klettert)
	l._setze(Merkmal.SPRINTET, z.sprintet)
	l._setze(Merkmal.ZIELT, w.zielt)
	l._setze(Merkmal.SCHUTZ, schutz)
	l._setze(Merkmal.PATRONEN, w.magazine[w.platz] > 0)
	return l


func hat(merkmal: Merkmal) -> bool:
	return merkmale & merkmal != 0


func _setze(merkmal: Merkmal, an: bool) -> void:
	merkmale = merkmale | merkmal if an else merkmale & ~merkmal


## Zwischenbild. Schalter und Waffe gelten, bis das nächste Bild erreicht ist.
static func zwischen(a: Lage, b: Lage, anteil: float) -> Lage:
	var vorn: Lage = b if anteil >= 1.0 else a
	var l: Lage = Lage.new()
	l.nr = a.nr
	l.merkmale = vorn.merkmale
	l.waffe = vorn.waffe
	l.ort = a.ort.lerp(b.ort, anteil)
	l.tempo = a.tempo.lerp(b.tempo, anteil)
	l.gier = lerp_angle(a.gier, b.gier, anteil)
	l.nick = lerpf(a.nick, b.nick, anteil)
	l.hoehe = lerpf(a.hoehe, b.hoehe, anteil)
	l.laden = lerpf(a.laden, b.laden, anteil) if a.laden >= 0.0 and b.laden >= a.laden else vorn.laden
	return l


func schreibe(puffer: StreamPeerBuffer) -> void:
	puffer.put_u8(nr)
	puffer.put_u8(merkmale)
	for wert: float in [ort.x, ort.y, ort.z]:
		puffer.put_float(wert)
	for wert: float in [tempo.x, tempo.y, tempo.z]:
		puffer.put_half(wert)
	puffer.put_u16(roundi(wrapf(gier, 0.0, TAU) / TAU * 65535.0))
	puffer.put_16(roundi(nick * 10000.0))
	puffer.put_u8(roundi(hoehe * 100.0))
	puffer.put_u8(waffe)
	puffer.put_u8(255 if laden < 0.0 else roundi(laden * 250.0))


static func lies(puffer: StreamPeerBuffer) -> Lage:
	var l: Lage = Lage.new()
	l.nr = puffer.get_u8()
	l.merkmale = puffer.get_u8()
	l.ort = Vector3(puffer.get_float(), puffer.get_float(), puffer.get_float())
	l.tempo = Vector3(puffer.get_half(), puffer.get_half(), puffer.get_half())
	l.gier = puffer.get_u16() / 65535.0 * TAU
	l.nick = puffer.get_16() / 10000.0
	l.hoehe = puffer.get_u8() / 100.0
	l.waffe = puffer.get_u8()
	var stufe: int = puffer.get_u8()
	l.laden = NICHT if stufe == 255 else stufe / 250.0
	return l


static func packe_alle(lagen: Array[Lage]) -> PackedByteArray:
	var puffer: StreamPeerBuffer = StreamPeerBuffer.new()
	for l: Lage in lagen:
		l.schreibe(puffer)
	return puffer.data_array


static func lies_alle(daten: PackedByteArray) -> Array[Lage]:
	var lagen: Array[Lage] = []
	var puffer: StreamPeerBuffer = StreamPeerBuffer.new()
	puffer.data_array = daten
	while puffer.get_available_bytes() >= LAENGE:
		lagen.append(lies(puffer))
	return lagen
