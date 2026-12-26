class_name Bewegungswerte
extends Resource
## Zahlen zur Bewegung aus SPIELREGELN.md, Abschnitt 1. Die Werte stehen in regeln/bewegung.tres.

## Platz des Rutschens in den Listen, gleich Bewegung.Haltung.RUTSCHEN
const PLATZ_RUTSCHEN: int = 1

@export_group("Körper")
@export var radius: float
## Reihenfolge in allen drei Listen: Liegen, Rutschen, Ducken, Stehen (nach Höhe geordnet).
@export var hoehen: PackedFloat32Array
@export var augen: PackedFloat32Array
## Gehtempo. Beim Rutschen steht 0, dort gelten eigene Regeln.
@export var tempi: PackedFloat32Array

@export_group("Haltungswechsel")
@export var wechsel_ducken: float
@export var wechsel_rutschen: float
@export var wechsel_liegen_fest: float
@export var wechsel_liegen_je_meter: float
@export var wechsel_mindestens: float

@export_group("Laufen")
@export var sprintfaktor: float
@export var anlauf_gehen: float
@export var anlauf_sprint_dauer: float
@export var anlauf_bremse: float
@export var reibung: float
@export var reibung_mindesttempo: float
@export var beschleunigung: float
@export var hoechsttempo: float
@export var faktor_zielen: float

@export_group("Springen")
@export var schwerkraft: float
@export var absprung: float
@export var sprung_puffer: float
@export var sprung_nachfrist: float
@export var luft_beschleunigung: float
@export var luft_zugewinn: float
@export var luft_beschleunigung_langsam: float
@export var sprung_verlust_ab: float
@export var sprung_verlust: float

@export_group("Rutschen")
@export var rutsch_ab_tempo: float
@export var rutsch_ab_anlauf: float
@export var rutsch_faktor_voll: float
@export var rutsch_start_mindestens: float
@export var rutsch_faktor_halb: float
@export var rutsch_bremse: float
@export var rutsch_gefaelle: float
@export var rutsch_hoechsttempo: float
@export var rutsch_ende_tempo: float
@export var rutsch_ende_dauer: float

@export_group("Stufen und Klettern")
@export var stufe_hoch: float
@export var stufe_runter: float
@export var kante_min: float
@export var kante_max: float
@export var kante_weite: float
@export var klettern_fest: float
@export var klettern_je_meter: float
@export var klettern_tempo_danach: float

@export_group("Untergrund")
## Name -> Vector2(Tempo, Reibung)
@export var untergruende: Dictionary[StringName, Vector2]


## Augenhöhe zur Kapselhöhe, zwischen den Haltungen linear.
func auge_bei(hoehe: float) -> float:
	return _zwischen(hoehe, augen, false)


## Gehtempo zur Kapselhöhe. Rutschen zählt nicht als Stützpunkt.
func tempo_bei(hoehe: float) -> float:
	return _zwischen(hoehe, tempi, true)


func _zwischen(hoehe: float, werte: PackedFloat32Array, ohne_rutschen: bool) -> float:
	var unten: int = 0
	for i: int in range(1, hoehen.size()):
		if ohne_rutschen and i == PLATZ_RUTSCHEN:
			continue
		if hoehe <= hoehen[i] or i == hoehen.size() - 1:
			var anteil: float = clampf(inverse_lerp(hoehen[unten], hoehen[i], hoehe), 0.0, 1.0)
			return lerpf(werte[unten], werte[i], anteil)
		unten = i
	return werte[unten]
