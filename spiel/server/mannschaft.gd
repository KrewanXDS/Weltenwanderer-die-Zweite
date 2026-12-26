class_name Mannschaft
extends RefCounted
## Wer in welches Team kommt und wie viele Bots fehlen. Regeln: SPIELREGELN.md, Abschnitt 6.


## Plätze je Team. Bei mehr Menschen als Plätzen wachsen beide Teams, damit niemand draußen bleibt.
static func je_team(menschen: int, plaetze: int) -> int:
	return maxi(ceili(plaetze / 2.0), ceili(menschen / 2.0))


## Ohne Teams füllen Bots auf, bis alle Plätze besetzt sind.
static func fehlende_bots_ohne_teams(menschen: Array, plaetze: int) -> int:
	return maxi(0, plaetze - menschen.filter(func(t: Teilnehmer) -> bool: return t.eingeteilt).size())


## Seite für einen Menschen: die gewünschte, solange dort Platz ist, sonst die mit den meisten Menschen.
static func seite(wer: Teilnehmer, menschen: Array, plaetze: int) -> int:
	var fest: Array[int] = [0, 0, 0]
	var gewollt: Array[int] = [0, 0, 0]
	for t: Teilnehmer in menschen:
		if t != wer:
			fest[t.team] += 1
			gewollt[t.team if t.team > 0 else t.teamwunsch] += 1
	var platz: int = je_team(menschen.size(), plaetze)
	if wer.teamwunsch > 0 and fest[wer.teamwunsch] < platz:
		return wer.teamwunsch
	if plaetze == 0:
		return 1 if gewollt[1] <= gewollt[2] else 2  # ohne Bots gäbe es sonst keine Gegner
	var team: int = 2 if gewollt[2] > gewollt[1] else 1
	return team if fest[team] < platz and gewollt[team] < platz else 3 - team


static func fehlende_bots(team: int, menschen: Array, plaetze: int) -> int:
	if plaetze == 0:
		return 0
	var spielen: Array = menschen.filter(func(t: Teilnehmer) -> bool: return t.team > 0)
	var hier: int = spielen.filter(func(t: Teilnehmer) -> bool: return t.team == team).size()
	return maxi(0, je_team(spielen.size(), plaetze) - hier)
