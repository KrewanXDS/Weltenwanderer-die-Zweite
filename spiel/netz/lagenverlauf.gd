class_name Lagenverlauf
extends RefCounted
## Die letzten Lagen eines Teilnehmers mit ihrem Takt. Beim Spieler entstehen daraus die Zwischenbilder,
## auf dem Server der Stand, den ein Schütze gesehen hat.

const HOECHSTENS: int = 40

var _takte: PackedInt64Array = []
var _lagen: Array[Lage] = []


func merke(takt: int, lage: Lage) -> void:
	if not _takte.is_empty() and takt <= _takte[-1]:
		return
	_takte.append(takt)
	_lagen.append(lage)
	if _takte.size() > HOECHSTENS:
		_takte.remove_at(0)
		_lagen.pop_front()


func leere() -> void:
	_takte.clear()
	_lagen.clear()


func letzter_takt() -> int:
	return _takte[-1] if not _takte.is_empty() else -1


## Lage zu diesem Takt, auch zwischen zwei Takten. Außerhalb gilt die älteste oder neueste. Leer = null.
func bei(takt: float) -> Lage:
	if _takte.is_empty():
		return null
	var i: int = _takte.size() - 1
	if takt >= _takte[i]:
		return _lagen[i]
	while i > 0 and _takte[i - 1] > takt:
		i -= 1
	if i == 0:
		return _lagen[0]
	var a: Lage = _lagen[i - 1]
	var b: Lage = _lagen[i]
	# Nach einem Wiedereinstieg nicht quer durch die Karte gleiten
	if a.hat(Lage.Merkmal.LEBT) != b.hat(Lage.Merkmal.LEBT):
		return a
	return Lage.zwischen(a, b, (takt - _takte[i - 1]) / float(_takte[i] - _takte[i - 1]))
