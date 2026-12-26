class_name Eingabe
extends RefCounted
## Alles, was ein Spieler in einem Physiktakt tut. Nur das geht an den Server.

enum Taste {
	SPRINGEN = 1,  ## gerade gedrückt
	SPRINTEN = 2,  ## gehalten
	DUCKEN = 4,  ## gerade gedrückt, schaltet um
	LIEGEN = 8,  ## gerade gedrückt, schaltet um
	FEUER = 16,  ## gehalten
	FEUER_NEU = 32,  ## gerade gedrückt
	ZIELEN = 64,  ## gehalten
	NACHLADEN = 128,  ## gerade gedrückt
	PLATZ_1 = 256,  ## gerade gedrückt
	PLATZ_2 = 512,  ## gerade gedrückt
}

const LAENGE: int = 16
const NICK_MIN: float = -1.5
const NICK_MAX: float = 1.45

var nummer: int = 0
## x = rechts, y = vorn, höchstens Länge 1
var weg: Vector2 = Vector2.ZERO
var gier: float = 0.0
var nick: float = 0.0
var tasten: int = 0


func hat(taste: Taste) -> bool:
	return tasten & taste != 0


func blick() -> Basis:
	return Basis.from_euler(Vector3(nick, gier, 0.0))


## Auf dem Draht ist der Weg gerundet und der Blick 32 Bit genau. Beide Seiten müssen mit demselben
## Wert rechnen.
func runde() -> void:
	var genau: PackedFloat32Array = [gier, nick]
	gier = genau[0]
	nick = genau[1]
	weg = (Vector2(roundf(weg.x * 127.0), roundf(weg.y * 127.0)) / 127.0).limit_length(1.0)


func schreibe(puffer: StreamPeerBuffer) -> void:
	puffer.put_u32(nummer)
	puffer.put_8(roundi(weg.x * 127.0))
	puffer.put_8(roundi(weg.y * 127.0))
	puffer.put_float(gier)
	puffer.put_float(nick)
	puffer.put_u16(tasten)


## Liest und prüft eine Eingabe. Unsinnige Zahlen ergeben null.
static func lies(puffer: StreamPeerBuffer) -> Eingabe:
	if puffer.get_available_bytes() < LAENGE:
		return null
	var e: Eingabe = Eingabe.new()
	e.nummer = puffer.get_u32()
	e.weg = Vector2(puffer.get_8(), puffer.get_8()) / 127.0
	e.gier = puffer.get_float()
	e.nick = puffer.get_float()
	e.tasten = puffer.get_u16()
	if not is_finite(e.gier) or not is_finite(e.nick) or absf(e.gier) > 1.0e5:
		return null
	e.nick = clampf(e.nick, NICK_MIN, NICK_MAX)
	e.weg = e.weg.limit_length(1.0)
	return e
