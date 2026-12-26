class_name BereichGrafik
extends Einstellungsbereich


func _init() -> void:
	super()
	_schalter(&"vollbild", "Vollbild")
	_regler(&"bildwinkel", "Sichtfeld", "Senkrechter Bildwinkel", 55.0, 90.0, 1.0, func(wert: float) -> String: return "%d°" % roundi(wert))
	_schalter(&"kopfwippen", "Kopfwippen", "Das Bild bewegt sich beim Gehen leicht mit.")
	_schalter(&"tempoeffekt", "Bild weitet sich beim Laufen", "Je schneller du bist, desto weiter wird das Sichtfeld.")
