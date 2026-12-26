class_name Version
extends RefCounted
## Versionsnummer des Spiels. Der automatische Build trägt sie in project.godot ein.


static func aktuell() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0.0.0"))


## Nur Versionen aus drei Zahlen sind veröffentlicht, alles andere ist ein Entwicklungsstand.
static func ist_veroeffentlicht(version: String) -> bool:
	return not zahlen(version).is_empty()


## Zerlegt "0.1.12" in [0, 1, 12]. Bei ungültigem Text ist das Ergebnis leer.
static func zahlen(version: String) -> Array[int]:
	var ergebnis: Array[int] = []
	var teile: PackedStringArray = version.split(".")
	if teile.size() != 3:
		return ergebnis
	for teil: String in teile:
		if teil.is_empty() or teil.length() > 9:
			return []
		for zeichen: String in teil:
			if zeichen < "0" or zeichen > "9":
				return []
		ergebnis.append(teil.to_int())
	return ergebnis


## Wahr, wenn `neue` eine höhere Versionsnummer als `alte` hat.
static func ist_neuer(neue: String, alte: String) -> bool:
	var a: Array[int] = zahlen(neue)
	var b: Array[int] = zahlen(alte)
	if a.is_empty() or b.is_empty():
		return false
	return a > b
