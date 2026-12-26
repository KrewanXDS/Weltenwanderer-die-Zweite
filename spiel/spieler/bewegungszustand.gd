class_name Bewegungszustand
extends RefCounted
## Alles, was die Bewegung von einem Takt zum nächsten weiß. Lässt sich kopieren und verschicken.

const FELDER: Array[StringName] = [
	&"ort", &"tempo", &"haltung", &"hoehe", &"wechsel_von", &"wechsel_zeit", &"wechsel_dauer",
	&"wechsel_ziel", &"anlauf", &"am_boden", &"untergrund", &"rutscht", &"rutsch_zeit",
	&"sprung_puffer", &"seit_boden", &"gesprungen", &"klettert", &"kletter_von", &"kletter_nach",
	&"kletter_zeit", &"kletter_dauer", &"laeuft", &"sprintet",
]

var ort: Vector3 = Vector3.ZERO
var tempo: Vector3 = Vector3.ZERO
var haltung: Bewegung.Haltung = Bewegung.Haltung.STEHEN
var hoehe: float = 1.8
var wechsel_von: float = 1.8
var wechsel_zeit: float = 0.0
var wechsel_dauer: float = 0.0
var wechsel_ziel: Bewegung.Haltung = Bewegung.Haltung.STEHEN
## Erlaubtes Wunschtempo, baut sich beim Losrennen auf.
var anlauf: float = 0.0
var am_boden: bool = false
var untergrund: StringName = &"boden"
var rutscht: bool = false
var rutsch_zeit: float = 0.0
## Restzeit, in der ein früher Tastendruck noch gilt.
var sprung_puffer: float = 0.0
var seit_boden: float = 0.0
var gesprungen: bool = false
var klettert: bool = false
var kletter_von: Vector3 = Vector3.ZERO
var kletter_nach: Vector3 = Vector3.ZERO
var kletter_zeit: float = 0.0
var kletter_dauer: float = 0.0
var laeuft: bool = false
var sprintet: bool = false


func packe() -> Array:
	return FELDER.map(func(feld: StringName) -> Variant: return get(feld))


func entpacke(werte: Array) -> void:
	for i: int in FELDER.size():
		set(FELDER[i], werte[i])


## Haltung, die der Körper gerade wirklich einnimmt. Sie zählt für Streuung und Rückstoß.
func echte_haltung() -> Bewegung.Haltung:
	if hoehe < 0.9:
		return Bewegung.Haltung.LIEGEN
	return Bewegung.Haltung.DUCKEN if hoehe < 1.5 else Bewegung.Haltung.STEHEN
