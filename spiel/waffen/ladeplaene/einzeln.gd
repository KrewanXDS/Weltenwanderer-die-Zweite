extends Ladeplan
## Pumpgun: eine Patrone je Durchlauf. Die Waffe bleibt gekippt, bis das Rohr voll ist oder ein Schuss fällt.

## Weg der Hand von der Ladeöffnung zur Tasche
const ZUR_TASCHE: Vector3 = Vector3(-0.12, -0.2, 0.08)
## So weit schiebt der Daumen die Patrone nach vorn ins Rohr.
const SCHUB: float = 0.05


func klaenge() -> Dictionary[float, StringName]:
	return {0.6: StringName("patrone_" + klangart)}


func haltung(k: float) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(0.2, 0.3, -0.7)), Vector3(-0.05, 0.035 + 0.01 * _buckel(0.58, 0.8, k), -0.05))


func bewege(m: Waffenmodell, k: float) -> void:
	var weit: float = 1.0 - smoothstep(0.2, 0.56, k) if k < 0.72 else smoothstep(0.74, 1.0, k)
	var schub: float = SCHUB * smoothstep(0.58, 0.69, k) * (1.0 - smoothstep(0.74, 0.88, k))
	var weg: Vector3 = ZUR_TASCHE * weit + Vector3(0, 0, -schub)
	var anteil: float = 1.0 if folge else smoothstep(0.0, 0.2, k)
	var hand: Transform3D = m.art.griff(&"patrone")
	hand.origin += weg
	m.versetze(Waffenmodell.LOSE, Transform3D(Basis.IDENTITY, weg))
	m.zeige(Waffenmodell.LOSE, k < 0.7 and anteil > 0.5)
	m.greife_patrone(anteil > 0.5)
	m.fuehre_hand([[hand, anteil]])
