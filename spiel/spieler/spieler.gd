class_name Spieler
extends CharacterBody3D
## Der Körper eines Teilnehmers. Rechnet aus Eingaben Bewegung und Waffe, auf dem Server und
## beim Spieler mit demselben Code. Woher die Eingaben kommen, ist ihm egal.

const RADIUS_KOPF: float = 0.2
const KOPF_UNTER_SCHEITEL: float = 0.15

var bewegung: Bewegung
var waffen: Waffenregel = Waffenregel.new()
## Letzter Blick, für Schüsse und Anzeige
var blick: Basis = Basis.IDENTITY

@onready var _trefferkopf: CollisionShape3D = $Trefferkopf/Form
@onready var _trefferkoerper: CollisionShape3D = $Trefferkoerper/Form


func _ready() -> void:
	bewegung = Bewegung.new(self, $Koerper as CollisionShape3D)


## Ein Takt. Wahr, wenn dabei ein Schuss gefallen ist.
func rechne(e: Eingabe, dt: float) -> bool:
	waffen.bereite_vor(e, bewegung.zustand)
	bewegung.schritt(e, waffen.zielt, waffen.laedt(), dt)
	blick = e.blick()
	_lege_trefferkoerper(e.gier)
	return waffen.schritt(e, bewegung.zustand, dt)


func auge() -> Vector3:
	return bewegung.zustand.ort + Vector3.UP * Bewegung.WERTE.auge_bei(bewegung.zustand.hoehe)


func setze_an(platz: Transform3D) -> void:
	bewegung.zustand = Bewegungszustand.new()
	bewegung.zustand.ort = platz.origin
	global_position = platz.origin
	blick = platz.basis


## Alles, was eigene Schüsse nicht treffen dürfen.
func eigene_koerper() -> Array[RID]:
	return [get_rid(), ($Trefferkopf as Area3D).get_rid(), ($Trefferkoerper as Area3D).get_rid()]


func packe() -> Array:
	return [bewegung.zustand.packe(), waffen.packe()]


func entpacke(werte: Array) -> void:
	bewegung.setze(werte[0])
	waffen.entpacke(werte[1])


func _lege_trefferkoerper(gier: float) -> void:
	var hoehe: float = bewegung.zustand.hoehe
	var kapsel: CapsuleShape3D = _trefferkoerper.shape
	if bewegung.zustand.echte_haltung() == Bewegung.Haltung.LIEGEN:
		var vorn: Vector3 = Vector3(-sin(gier), 0.0, -cos(gier))
		_trefferkopf.position = vorn * 0.75 + Vector3.UP * 0.35
		kapsel.radius = 0.3
		kapsel.height = 1.6
		_trefferkoerper.transform = Transform3D(Basis.from_euler(Vector3(PI / 2.0, gier, 0.0)), Vector3.UP * 0.3 - vorn * 0.1)
		return
	_trefferkopf.position = Vector3.UP * (hoehe - KOPF_UNTER_SCHEITEL)
	kapsel.radius = 0.32
	kapsel.height = maxf(hoehe - KOPF_UNTER_SCHEITEL - RADIUS_KOPF, 0.64)
	_trefferkoerper.transform = Transform3D(Basis.IDENTITY, Vector3.UP * kapsel.height * 0.5)
