class_name Feder
extends RefCounted
## Gedämpfte Feder in festen Teilschritten, dadurch unabhängig von der Bildrate.

const TEILSCHRITT: float = 1.0 / 240.0

var wert: float = 0.0
var tempo: float = 0.0
var haerte: float
var daempfung: float


func _init(neue_haerte: float, neue_daempfung: float) -> void:
	haerte = neue_haerte
	daempfung = neue_daempfung


func schritt(dt: float, ziel: float = 0.0) -> float:
	var anzahl: int = maxi(1, ceili(dt / TEILSCHRITT))
	var h: float = dt / anzahl
	for i: int in anzahl:
		tempo += ((ziel - wert) * haerte - tempo * daempfung) * h
		wert += tempo * h
	return wert


func ruhe() -> void:
	wert = 0.0
	tempo = 0.0
