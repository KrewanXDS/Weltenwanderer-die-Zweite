class_name Ziel
extends Node3D
## Papierscheibe, Stahlplatte oder Klappscheibe. Punkte und Umfallen bestimmt der Server über
## nimm_treffer(), beim Spieler wird das Ergebnis nur gezeigt.

signal stand_geaendert

enum Art { PAPIER, STAHL, KLAPP }

const RINGBREITE: float = 0.025
const RINGE: int = 10
const LEBEN: int = 100
const LIEGT: float = 3.0
const KLAPPWINKEL: float = -88.0

@export var art: Art = Art.PAPIER
## Bewegliches Teil des Modells: scheibe, platte oder figur
@export var teil: Node3D
@export var koerper: Array[CollisionObject3D] = []

var kennung: int = -1
var leben: int = LEBEN
var steht: bool = true

var _aufstehen: float = 0.0
var _pendel: Vector2 = Vector2.ZERO
var _pendel_tempo: Vector2 = Vector2.ZERO
var _bewegung: Tween


static func von_koerper(getroffen: Object) -> Ziel:
	var knoten: Node = getroffen as Node
	return knoten.owner as Ziel if knoten != null else null


func _physics_process(dt: float) -> void:
	if _aufstehen > 0.0:
		_aufstehen -= dt
		if _aufstehen <= 0.0:
			leben = LEBEN
			setze_stand(true)
	if art == Art.STAHL and (_pendel_tempo.length_squared() > 0.0001 or _pendel.length_squared() > 0.000001):
		_pendel_tempo -= (_pendel * 32.0 + _pendel_tempo * 1.1) * dt
		_pendel += _pendel_tempo * dt
		teil.rotation = Vector3(_pendel.x, _pendel.y, 0.0)


## Nur auf dem Server. Ergebnis: ringe bei Papier, umgefallen bei Klappscheiben.
func nimm_treffer(ort: Vector3, schaden: int) -> Dictionary:
	match art:
		Art.PAPIER:
			return {"ringe": ringe_bei(ort)}
		Art.KLAPP:
			leben -= schaden
			if leben <= 0 and steht:
				_aufstehen = LIEGT
				setze_stand(false)
				return {"umgefallen": true}
	return {}


func ringe_bei(ort: Vector3) -> int:
	var lokal: Vector3 = teil.to_local(ort)
	return maxi(0, RINGE - floori(Vector2(lokal.x, lokal.y).length() / RINGBREITE))


func setze_stand(neu: bool) -> void:
	if neu == steht:
		return
	steht = neu
	for k: CollisionObject3D in koerper:
		k.collision_layer = Trefferrechnung.EBENE_TREFFER if steht else 0
	if _bewegung != null:
		_bewegung.kill()
	_bewegung = create_tween()
	if steht:
		_bewegung.tween_property(teil, "rotation_degrees:x", 0.0, 0.5).set_trans(Tween.TRANS_SINE)
	else:
		_bewegung.tween_property(teil, "rotation_degrees:x", KLAPPWINKEL, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_bewegung.tween_property(teil, "rotation_degrees:x", KLAPPWINKEL + 5.0, 0.08)
		_bewegung.tween_property(teil, "rotation_degrees:x", KLAPPWINKEL, 0.08)
	stand_geaendert.emit()


## Nur Bild: Stahl pendelt, eine getroffene Klappscheibe zuckt.
func zeige_treffer(ort: Vector3, wucht: float) -> void:
	if art == Art.STAHL:
		var quer: float = to_local(ort).x
		_pendel_tempo += Vector2(-0.075 * wucht, -quer * 0.35 * wucht)
	elif art == Art.KLAPP and steht and (_bewegung == null or not _bewegung.is_running()):
		_bewegung = create_tween()
		_bewegung.tween_property(teil, "rotation_degrees:x", -2.5, 0.04)
		_bewegung.tween_property(teil, "rotation_degrees:x", 0.0, 0.16)
