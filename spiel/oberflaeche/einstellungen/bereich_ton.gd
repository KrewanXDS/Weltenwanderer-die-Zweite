class_name BereichTon
extends Einstellungsbereich
## Lautstärke gesamt und je Gruppe, Geräusch-Anzeige. Nach src/ui/audioSettings.js.

const GRUPPEN: Array[Array] = [
	[&"lautstaerke", "Gesamt", ""],
	[&"laut_schuesse", "Schüsse", ""],
	[&"laut_umgebung", "Umgebung", "Schritte, Türen und Nachladen anderer"],
	[&"laut_eigenes", "Eigene Aktionen und Menü", ""],
	[&"musik", "Musik", "Im Lager, bei der Ankunft und am Rundenende"],
]
const TESTPAUSE: float = 0.5


func _init() -> void:
	super()
	for gruppe: Array in GRUPPEN:
		_regler(gruppe[0], gruppe[1], gruppe[2], 0.0, 1.0, 0.01, prozent)
	_schalter(&"geraeuschanzeige", "Geräusch-Anzeige (F2)", "Ein Ring um das Fadenkreuz zeigt, woher Schüsse, Schritte und Türen kommen.")
	add_child(_knopf("Testton abspielen", _spiele_testton))


## Aus jeder Gruppe einer: ein Schuss, ein fremder Schritt, ein Treffer
func _spiele_testton() -> void:
	var baum: SceneTree = get_tree()
	Klang.spiele(&"grenzer", baum.root, 0.0, 0.0, Klang.SCHUESSE)
	baum.create_timer(TESTPAUSE).timeout.connect(Klang.spiele.bind(&"schritt_fremd", baum.root, 0.0, 0.0, Klang.UMGEBUNG))
	baum.create_timer(TESTPAUSE * 2.0).timeout.connect(Klang.spiele.bind(&"treffer_leben", baum.root))
