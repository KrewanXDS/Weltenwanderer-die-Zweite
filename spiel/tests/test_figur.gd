extends Testfall
## Die sichtbare Figur muss zum Trefferkörper passen: Wer auf den Kopf zielt, trifft den Kopf.

const TAKT: float = 1.0 / 60.0


func test_kopf_und_haende_sitzen() -> void:
	for fall: Array in [
		["steht", 1.8, Vector3.ZERO, 0], ["läuft", 1.8, Vector3(0, 0, -5), 0], ["sprintet", 1.8, Vector3(0, 0, -7.7), Lage.Merkmal.SPRINTET],
		["seitwärts", 1.8, Vector3(4, 0, 0), Lage.Merkmal.ZIELT], ["geduckt", 1.2, Vector3(0, 0, -2), 0], ["liegt", 0.6, Vector3.ZERO, 0],
		["rutscht", 1.0, Vector3(0, 0, -9), Lage.Merkmal.RUTSCHT],
	]:
		for nr: int in range(Waffenregel.WAFFEN.size()).filter(Waffenmodell.gibt_es):
			for nick: float in [-0.8, 0.0, 0.8]:
				var figur: Figur = Mitspieler.FIGUR.instantiate()
				add_child(figur)
				var lage: Lage = Lage.new()
				lage.hoehe = fall[1]
				lage.tempo = fall[2]
				lage.nick = nick
				lage.waffe = nr
				lage.merkmale = Lage.Merkmal.LEBT | Lage.Merkmal.AM_BODEN | Lage.Merkmal.PATRONEN | fall[3]
				var kopf: float = 0.0
				var luecke: float = 0.0
				for i: int in 60:
					lage.ort += lage.tempo * TAKT
					figur.bild(TAKT, lage)
					if i > 30:
						kopf = maxf(kopf, figur.kopf_in_der_welt().distance_to(Trefferkoerper.kopf(lage)))
						luecke = maxf(luecke, maxf(figur.luecke("r"), figur.luecke("l")))
				pruefe(kopf < 0.05, "%s, %s, Blick %.1f: Kopf %.3f m neben dem Trefferkörper" % [fall[0], Waffenregel.WAFFEN[nr].kennung, nick, kopf])
				pruefe(luecke < 0.03, "%s, %s, Blick %.1f: Hand %.3f m neben dem Ärmel" % [fall[0], Waffenregel.WAFFEN[nr].kennung, nick, luecke])
				figur.free()


func test_faellt_und_steht_wieder() -> void:
	var figur: Figur = Mitspieler.FIGUR.instantiate()
	add_child(figur)
	var lage: Lage = Lage.new()
	lage.merkmale = Lage.Merkmal.LEBT | Lage.Merkmal.AM_BODEN
	figur.bild(TAKT, lage)
	lage.merkmale = 0
	figur.falle(Vector3(0, 1.6, -10))
	for i: int in 90:
		figur.bild(TAKT, lage)
	pruefe(figur.kopf_in_der_welt().y < 0.4, "liegt am Boden: %f" % figur.kopf_in_der_welt().y)
	lage.merkmale = Lage.Merkmal.LEBT | Lage.Merkmal.AM_BODEN
	figur.bild(TAKT, lage)
	pruefe(figur.kopf_in_der_welt().y > 1.5, "steht nach dem Wiedereinstieg")
	figur.free()
