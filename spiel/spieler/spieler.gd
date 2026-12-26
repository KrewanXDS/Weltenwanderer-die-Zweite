class_name Spieler
extends CharacterBody3D
## Der Körper eines Teilnehmers. Rechnet aus Eingaben Bewegung und Waffe, auf dem Server und
## beim Spieler mit demselben Code. Woher die Eingaben kommen, ist ihm egal.

var bewegung: Bewegung
var waffen: Waffenregel = Waffenregel.new()
## Letzter Blick, für Schüsse und Anzeige
var blick: Basis = Basis.IDENTITY
var gier: float = 0.0
var nick: float = 0.0


func _ready() -> void:
	bewegung = Bewegung.new(self, $Koerper as CollisionShape3D)


## Ein Takt. Wahr, wenn dabei ein Schuss gefallen ist.
func rechne(e: Eingabe, dt: float) -> bool:
	waffen.bereite_vor(e, bewegung.zustand)
	bewegung.schritt(e, waffen.zielt, waffen.laedt(), dt, waffen.tempo(bewegung.zustand))
	blick = e.blick()
	gier = e.gier
	nick = e.nick
	return waffen.schritt(e, bewegung.zustand, dt)


func auge() -> Vector3:
	return bewegung.zustand.ort + Vector3.UP * Bewegung.WERTE.auge_bei(bewegung.zustand.hoehe)


func setze_an(platz: Transform3D) -> void:
	bewegung.zustand = Bewegungszustand.new()
	bewegung.zustand.ort = platz.origin
	global_position = platz.origin
	blick = platz.basis
	gier = platz.basis.get_euler().y
	nick = 0.0


func packe() -> Array:
	return [bewegung.zustand.packe(), waffen.packe()]


func entpacke(werte: Array) -> void:
	bewegung.setze(werte[0])
	waffen.entpacke(werte[1])
