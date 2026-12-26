class_name Symbole
extends RefCounted
## Gezeichnete Zeichen aus dem alten Weltenwanderer: helle Form, dazu genau ein Teil im Licht der Karte.

## Name -> [heller Teil, Teil im Licht], Raster 24 × 24
const FORMEN: Dictionary[StringName, Array] = {
	&"frei": ["M20.5 12a8.5 8.5 0 1 1-17 0a8.5 8.5 0 1 1 17 0M16.5 12a4.5 4.5 0 1 1-9 0a4.5 4.5 0 1 1 9 0", "M12.7 12a.7.7 0 1 1-1.4 0a.7.7 0 1 1 1.4 0"],
	&"dm": ["M18.5 12a6.5 6.5 0 1 1-13 0a6.5 6.5 0 1 1 13 0", "M12 2.5v5M12 16.5v5M2.5 12h5M16.5 12h5"],
	&"duell": ["M4.5 4.5l12 12M19.5 4.5l-12 12", "M13.5 19.5l6-6M17.5 17.5l3 3M10.5 19.5l-6-6M6.5 17.5l-3 3"],
	&"tdm": ["M12.2 8.2a3.2 3.2 0 1 1-6.4 0a3.2 3.2 0 1 1 6.4 0M3 19.5c0-3.6 2.6-6 6-6s6 2.4 6 6", "M14.2 5.3a3.2 3.2 0 1 1 1.6 5.9M17 13.7c2.4.6 4 2.8 4 5.8"],
	&"einstellungen": ["M4 6.5h9M19 6.5h1M4 12h2M12 12h8M4 17.5h7M17 17.5h3", "M18.3 6.5a2.3 2.3 0 1 1-4.6 0a2.3 2.3 0 1 1 4.6 0M11.3 12a2.3 2.3 0 1 1-4.6 0a2.3 2.3 0 1 1 4.6 0M16.3 17.5a2.3 2.3 0 1 1-4.6 0a2.3 2.3 0 1 1 4.6 0"],
	&"neuigkeiten": ["M4 10v5h3l8 4.5v-14L7 10zM7 15l1.5 5.5", "M18.5 9.5a4 4 0 0 1 0 6"],
	&"beenden": ["M7 5.5a8.5 8.5 0 1 0 10 0", "M12 2.5v9"],
	&"kopf": ["M17 9.5a5 5 0 1 1-10 0a5 5 0 1 1 10 0M4 21.5c0-8 16-8 16 0", "M12 1.5v5M4.5 9.5h5M14.5 9.5h5"],
}
## Der Ring des Zeichens leuchtet, das W mit der Kompassnadel bleibt hell. Quadrat 0 bis 100
const RING: String = "M60.4 8.28A43 43 0 1 1 39.6 8.28"
const BUCHSTABE: String = "M17 34H27L37 60 50 2 63 60 73 34H83L64.5 80 50 38 35.5 80Z"
const HELL: String = "eef4ef"

static var _fertig: Dictionary[String, Texture2D] = {}


static func symbol(name: StringName, licht: Color, groesse: int = 32) -> Texture2D:
	var inhalt: String = '<g fill="none" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path stroke="#%s" d="%s"/><path stroke="#%s" d="%s"/></g>' % [HELL, FORMEN[name][0], licht.to_html(false), FORMEN[name][1]]
	return _zeichne('viewBox="0 0 24 24" width="24" height="24"', inhalt, groesse / 24.0)


static func zeichen(licht: Color, groesse: int = 48) -> Texture2D:
	var inhalt: String = '<path fill="none" stroke-width="7" stroke-linecap="round" stroke="#%s" d="%s"/><path fill="#%s" d="%s"/>' % [licht.to_html(false), RING, HELL, BUCHSTABE]
	return _zeichne('viewBox="0 0 100 100" width="100" height="100"', inhalt, groesse / 100.0)


## Doppelt so groß gezeichnet wie gezeigt, damit es auf großen Bildschirmen scharf bleibt.
static func _zeichne(rahmen: String, inhalt: String, mal: float) -> Texture2D:
	var text: String = '<svg xmlns="http://www.w3.org/2000/svg" %s>%s</svg>' % [rahmen, inhalt]
	var schluessel: String = "%s %s" % [mal, text]
	if not _fertig.has(schluessel):
		var bild: Image = Image.new()
		if bild.load_svg_from_string(text, mal * 2.0) != OK:
			return null
		bild.generate_mipmaps()
		_fertig[schluessel] = ImageTexture.create_from_image(bild)
	return _fertig[schluessel]
