extends Rundentest
## Der Shop in der Runde: öffnen mit B, Waffen wechseln. In der Testhalle hat man sie sofort.


func test_shop_in_der_testhalle() -> void:
	var vorher: Array[String] = [Einstellungen.hauptwaffe, Einstellungen.pistole]
	if not await starte(Sitzung.spiele_allein.bind("testhalle", Spielart.FREI)):
		return
	var shop: Shopfenster = runde.find_child("Shopfenster", true, false)
	druecke(&"shop", true)
	pruefe(await warte_bis(func() -> bool: return shop.visible, 60) and not runde.steuerung.bedienbar, "B öffnet den Shop, die Figur steht still")
	shop.waehle(&"falkenauge")
	shop.waehle(&"donnerhahn")
	pruefe(await warte_bis(func() -> bool: return runde.spieler.waffen.traegt == [7, 5, Waffenregel.MESSER], 300), "beide Waffen sind sofort da: %s" % [runde.spieler.waffen.traegt])
	shop.schliesse()
	pruefe(runde.steuerung.bedienbar and not shop.visible, "danach geht es weiter")
	Einstellungen.hauptwaffe = vorher[0]
	Einstellungen.pistole = vorher[1]
	Einstellungen.speichere()
	beende()
