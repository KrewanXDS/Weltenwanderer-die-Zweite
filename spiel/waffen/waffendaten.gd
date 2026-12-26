class_name Waffendaten
extends Resource
## Zahlen einer Waffe aus SPIELREGELN.md, Abschnitt 3 und 4. Je Waffe eine Datei in regeln/waffen/.

@export var kennung: StringName
@export var anzeigename: String
@export var munition: String
## Je Kugel oder Schrotkorn
@export var schaden: int
## Kugeln je Schuss, bei Schrot mehrere
@export var kugeln: int = 1
@export var schuss_je_sekunde: float
@export var dauerfeuer: bool
## Schüsse je Druck auf die Taste, mehr als einer ist ein Feuerstoß
@export var salve: int = 1
## Sekunden zwischen den Schüssen eines Feuerstoßes, danach gilt die normale Pause
@export var salvenpause: float = 0.07
@export var magazin: int
## Vorrat beim Start: sechs Magazine, bei weniger als zehn Schuss acht
@export var vorrat: int
@export var nachladen: float
## Ablauf des Nachladens, je Art eine Datei in waffen/ladeplaene/
@export var ladeart: StringName = &"magazin"
## Art der Ladeklänge, "gewehr" oder "pistole"
@export var ladeklang: StringName = &"gewehr"
## Halber Kegelwinkel aus der Hüfte in Grad
@export var streuung: float
@export var reichweite: float
## Geht die Kugel durch Holztüren? Dahinter bleibt der Schaden gleich.
@export var durchschlag: bool = true
@export var zoom: float
## Beim Zielen schaut man durch ein Fernrohr: Die Waffe verschwindet, der Schuss sitzt fast genau.
@export var fernrohr: bool = false
@export var kopf_faktor: float
## Der Blick hebt sich je Schuss um so viel rad.
@export var rueckstoss: float
## Mit dieser Waffe in der Hand läuft man so viel schneller.
@export var tempo: float = 1.0
## Nur bei Nahkampfwaffen: Angriff mit der linken und der rechten Maustaste. Sie schießen nicht.
@export var hieb: Schlag
@export var stich: Schlag


func ist_nahkampf() -> bool:
	return hieb != null


func schlag(ist_stich: bool) -> Schlag:
	return stich if ist_stich else hieb


func pause() -> float:
	return 1.0 / schuss_je_sekunde


## Voller Schaden bis zur halben Reichweite, dann linear bis 50 %. Außerhalb der Reichweite 0.
func schaden_bei(entfernung: float, kopf: bool) -> int:
	if entfernung > reichweite:
		return 0
	var halb: float = reichweite * 0.5
	var anteil: float = 1.0 - 0.5 * clampf((entfernung - halb) / halb, 0.0, 1.0)
	return maxi(1, roundi(schaden * anteil * (kopf_faktor if kopf else 1.0)))


func feuerart() -> String:
	if salve > 1:
		return "Feuerstoß mit %d Schuss" % salve
	return "Dauerfeuer" if dauerfeuer else "Einzelfeuer"


func bildwinkel(grundwinkel: float) -> float:
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(grundwinkel) * 0.5) / zoom))
