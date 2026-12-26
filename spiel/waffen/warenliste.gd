class_name Warenliste
extends RefCounted
## Was es im Shop gibt, nach src/net/shop.js des alten Spiels. Ein Platz für die Hauptwaffe, einer für die Pistole.
## Ohne Kaufphase kostet nichts etwas. Die Preise in Sold gelten erst im Modus Sprengsatz.

const PISTOLEN: String = "Pistolen"
## Gruppen in der Reihenfolge des Shops: Kennung und Preis
const GRUPPEN: Dictionary[String, Dictionary] = {
	PISTOLEN: {&"stechling": 0, &"donnerhahn": 700},
	"Nahkampf": {&"flintbuechse": 1100, &"wespe": 1500, &"doppelzorn": 1900},
	"Gewehre": {&"dreischlag": 2500, &"grenzer": 2800, &"hornisse": 3300, &"sternbrecher": 4200, &"falkenauge": 4600},
}
## Hauptwaffe und Pistole, so oft wie im alten Spiel. Dort hatten Pumpguns eine MPK-9 dabei, das geht mit einem Hauptplatz nicht mehr.
const FUER_BOTS: Array[Array] = [
	[&"grenzer", &"stechling"], [&"wespe", &"donnerhahn"], [&"flintbuechse", &"stechling"], [&"grenzer", &"stechling"],
	[&"dreischlag", &"stechling"], [&"wespe", &"donnerhahn"], [&"hornisse", &"stechling"],
]


## Auf welchen Platz die Waffe gehört: 0 = Hauptwaffe, 1 = Pistole, -1 = gibt es nicht
static func platz_von(kennung: StringName) -> int:
	for gruppe: String in GRUPPEN:
		if GRUPPEN[gruppe].has(kennung):
			return 1 if gruppe == PISTOLEN else 0
	return -1


## Darf man mit diesen beiden Nummern aus Waffenregel.WAFFEN in die Runde?
static func ist_erlaubt(haupt: Variant, pistole: Variant) -> bool:
	return _passt(haupt, 0) and _passt(pistole, 1)


static func _passt(nr: Variant, platz: int) -> bool:
	return nr is int and nr >= 0 and nr < Waffenregel.WAFFEN.size() and platz_von(Waffenregel.WAFFEN[nr].kennung) == platz
