# Spielregeln und Werte

Diese Datei legt fest, wie sich das Spiel verhält. Code und `.tres`-Dateien in `spiel/regeln/` richten sich nach ihr, nicht umgekehrt. Wer einen Wert ändert, ändert ihn hier, in den Spieldaten und im Test, und schreibt es in `NEUIGKEITEN.md`.

Alle Werte stammen aus dem alten Spiel (`DerSigi/weltenwanderer-spiel`, Stand `a295fc4` vom 25.12.2026). Was die danach veröffentlichte Version 3.0 anders macht, steht in `PLAN.md`, Abschnitt 11. Die Quelle steht jeweils dabei. Wo der Neubau bewusst abweicht, steht **Neu**. Die Stufen beziehen sich auf den Fahrplan in `PLAN.md`.

Einheiten: Meter, Sekunden, Grad, wenn nichts anderes dasteht. Vorn ist −Z, oben +Y, wie in Godot.

| Abschnitt | Gilt ab Stufe |
|---|---|
| 1 Bewegung, 2 Kamera, 3 Waffen, 4 Treffer und Schaden | 2 |
| 5 Messer | 7 |
| 6 Runden-Modi, 7 Bots | 5 |
| 8 Sprengsatz | 9 |
| 9 Battle Royale | 11 |
| 10 Vorgemerkt: Gadgets, Fahrzeuge, Zombies, Fortschritt | Fortschritt ab 10, der Rest danach |

## 1. Bewegung
Quelle: `src/game/bewegung.js`, `src/game/stufen.js`, `src/main.js` (`updateMovement`, `tryMantle`, `startSlide`).

### Körper und Haltung
Der Körper ist eine stehende Kapsel mit Radius 0,35.

| Haltung | Höhe | Augenhöhe | Tempo (m/s) |
|---|---|---|---|
| Stehen | 1,8 | 1,65 | 4,8 |
| Ducken | 1,2 | 1,1 | 2,4 |
| Liegen | 0,6 | 0,42 | 1,0 |
| Rutschen | 0,9 | 0,8 | siehe unten |
| Niedergeschlagen | 0,6 | 0,42 | 1,5 |

- Augenhöhe und Tempo folgen immer der echten Kapselhöhe, zwischen den Haltungen linear. Deckung schützt also genau dann, wenn auch die Kamera unten ist.
- Dauer des Wechsels: zwischen Stehen und Ducken 0,36 s, in die Rutsche 0,2 s, vom und zum Liegen 0,12 s + 0,6 s je Meter Höhenunterschied. Mindestens 0,12 s. Verlauf weich (Smoothstep).
- Fehlt nach oben der Platz, bleibt man geduckt oder liegen.

### Laufen
- Sprint = Gehtempo × 1,6, also 7,68 m/s. Nur stehend, nach vorn, ohne Zielen, Nachladen, Behandeln und ohne starke Blutung.
- Vom Gehtempo bis zum vollen Sprint dauert es 0,8 s (3,6 m/s²). Bis zum Gehtempo geht es mit 16 m/s², zurück mit 14 m/s².
- Bodenreibung 6 (1/s), mindestens gerechnet mit 1,6 m/s. Beschleunigung am Boden 11 (1/s) mal Wunschtempo. Höchsttempo waagerecht 16 m/s.

Faktoren auf das Tempo, sie multiplizieren sich:

| Lage | Faktor |
|---|---|
| Zielen | 0,6 |
| Behandeln (Verband und so weiter) | 0,45 |
| Unter 30 Leben | 0,75 |
| Messer in der Hand | 1,2 |

| Untergrund | Tempo | Reibung |
|---|---|---|
| Gebauter Boden, Straße | 1,05 | 1 |
| Weg | 1,1 | 1 |
| Wiese | 1,0 | 1 |
| Fels | 0,94 | 1 |
| Sand | 0,82 | 1,3 |
| Schnee | 0,7 | 0,7 |
| Seichtes Wasser | 0,55 | 1,6 |
| Wasser | 0,45 | 1 |

Hang im Gelände (Steigung = Höhe je Meter): bergauf × (1 − 0,95 · Steigung), mindestens 0,25, ab Steigung 1,5 geht nichts mehr. Bergab × (1 + 0,4 · Gefälle), höchstens 1,24. Ab Steigung 1,25 rutscht man ab.

### Springen, Rutschen, Klettern
- Schwerkraft 20 m/s², Absprung 6,6 m/s. Das ergibt rund 1,09 m Höhe und 0,66 s in der Luft.
- Ein Tastendruck gilt bis 0,15 s vor der Landung, springen kann man bis 0,1 s nach Verlassen einer Kante.
- Aus dem Liegen richtet die Sprungtaste nur auf, bis in die Hocke. Aus der Hocke springt man direkt.
- In der Luft: Beschleunigung 14, höchstens 0,9 m/s Zugewinn in Wunschrichtung. Unter 4,8 m/s etwas mehr Kontrolle (Beschleunigung 4). Über 7 m/s kostet jeder Sprung 2 % Tempo.
- **Rutschen:** Ducken im Sprint, ab 3 m/s und 20 % Anlauf. Aus vollem Anlauf startet es mit dem 1,3-Fachen, mindestens 9,5 m/s, aus halbem Anlauf entsprechend weniger (Faktor 1,12). Es bremst mit 6,5 m/s², Gefälle beschleunigt mit 14 · Gefälle, höchstens 22 m/s. Ende unter 2,5 m/s oder nach 1,3 s, wenn es nicht bergab geht. Danach ist man geduckt. Ein Sprung aus der Rutsche behält das Tempo.
- **Stufen** bis 0,45 m nimmt man ohne Sprung, bergab bleibt man bis 0,55 m am Boden.
- **Klettern:** Springen vor einer Kante zwischen 0,45 und 1,95 m Höhe, höchstens 1 m entfernt. Dauer 0,22 s + 0,12 s je Meter. Oben läuft man mit 3 m/s weiter. An geschlossenen Türen geht es nicht. Ist oben kein Platz zum Stehen, duckt man sich.
- **Schwimmen:** 2,6 m/s, gebraucht ab Stufe 11.
- Fallschaden gibt es nicht.

## 2. Kamera
Quelle: `src/game/aim.js`, `sichtfeld.js`, `blickruhe.js`, `maus.js`, `src/main.js`.

- Nur Ich-Perspektive. Das Auge sitzt auf der Augenhöhe der Haltung.
- Bildwinkel **senkrecht** 72° (in Godot `keep_aspect = KEEP_HEIGHT`). Er ist einstellbar, die Zoomwerte bleiben dabei exakt.
- Zielen: Bildwinkel = 2 · atan(tan(36°) / Zoom). AR-556 (1,6) 48,8°, P9 (1,2) 62,4°. Hinein gleitet er mit exp(−22 · t), heraus mit exp(−28 · t).
- Beim Laufen weitet sich das Bild: + 9° zwischen 4,9 und 7,6 m/s, weitere + 5° bis 14,7 m/s, beim Rutschen + 1,5°, geduckt − 2,5°. Kritisch gedämpfte Feder mit 9 (1/s). Beim Zielen fällt der Zusatz weg. In der Einstellung abschaltbar.
- Maus: 0,0022 rad je Mausschritt bei Empfindlichkeit 1, beim Zielen geteilt durch den Zoom. Eigene Faktoren für Zielen und Fernrohr. Rohe Mauswerte ohne Beschleunigung.
- Blick nach oben bis 1,45 rad (83°), nach unten bis 1,5 rad (86°).
- Kopfwippen: 0,014 seitlich, 0,016 senkrecht bei vollem Lauf, beim Zielen nur ein Zehntel, abschaltbar.
- Über Stufen gleitet die Kamera, der Körper folgt hart: gedämpfte Feder mit 17 (1/s), höchstens 0,46 m tiefer und 0,6 m höher als der Körper.

## 3. Waffen
Quelle: `src/game/weapons.js`, `reloadAnim.js`, `src/main.js` (`fire`).

Man trägt zwei Schusswaffen und immer das Messer. Die Kennung bleibt wie im alten Spiel.

| Kennung | Name | Art | Munition | Seltenheit | Schaden | Schuss/s | Magazin | Nachladen (s) | Streuung (°) | Reichweite (m) | Zoom | Feuer |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| `stechling` | P9 Dienstpistole | Pistole | 9 mm | Gewöhnlich | 22 | 4,5 | 15 | 1,4 | 1,4 | 110 | 1,2 | Einzel |
| `flintbuechse` | Model 87 Pumpgun | Pump-Schrotflinte | 12 Gauge | Gewöhnlich | 9 × 11 | 1,1 | 5 | 0,55 je Patrone | 5,5 | 40 | 1,2 | Einzel |
| `wespe` | MPK-9 | Maschinenpistole | 9 mm | Ungewöhnlich | 15 | 11 | 30 | 1,9 | 2,6 | 75 | 1,3 | Dauerfeuer |
| `grenzer` | AR-556 | Sturmgewehr | 5,56 mm | Ungewöhnlich | 24 | 7,5 | 30 | 2,3 | 1,3 | 300 | 1,6 | Dauerfeuer |
| `dreischlag` | BR-7 Battle Rifle | Feuerstoß-Gewehr | 7,62 mm | Selten | 30 | 2,2 | 24 | 2,5 | 0,7 | 350 | 2,2 | 3er-Feuerstoß |
| `donnerhahn` | .44 Magnum | Revolver | .44 Magnum | Selten | 52 | 1,5 | 6 | 2,8 | 0,6 | 160 | 1,4 | Einzel |
| `hornisse` | LMG-249 | Leichtes MG | 5,56 mm | Episch | 23 | 9 | 100 | 5 | 2,4 | 300 | 1,6 | Dauerfeuer |
| `falkenauge` | AWR .300 | Scharfschützengewehr | .300 Magnum | Episch | 95 | 0,55 | 5 | 3,3 | 4 | 900 | 5 (Fernrohr) | Einzel |
| `doppelzorn` | SxS 12 Doppelflinte | Doppelflinte | 12 Gauge | Legendär | 12 × 12 | 3 | 2 | 2,4 | 5 | 45 | 1,2 | Einzel |
| `sternbrecher` | XM-E1 Energiegewehr | Energiegewehr | Energiezelle | Legendär | 27 | 7 | 40 | 2,4 | 0,6 | 600 | 2,2 | Dauerfeuer |

Die ersten beiden in Stufe 2 sind **AR-556** (`grenzer`) und **P9** (`stechling`). Danach folgen in den Stufen 7 und 8 die übrigen acht. Schaden gilt je Kugel oder Schrotkorn.

### Schießen
- Der Schuss geht vom Auge in Blickrichtung, nicht von der Mündung. Die Leuchtspur beginnt an der Mündung.
- Treffer gelten sofort (kein Geschossflug, kein Abfallen der Kugel).
- Dauerfeuer schießt, solange die Taste gedrückt ist, Einzelfeuer einmal je Druck. Der Feuerstoß hat 0,07 s zwischen den Schüssen, danach gilt die normale Pause.
- Pause zwischen zwei Schüssen = 1 / Schuss je Sekunde: AR-556 0,133 s, P9 0,222 s.

Streuung: Wert aus der Tabelle, gleichmäßig verteilt in einem Kegel mit diesem halben Winkel. Faktoren multiplizieren sich:

| Lage | Faktor |
|---|---|
| Zielen | 0,35 |
| Zielen mit Fernrohr | 0,01 |
| In Bewegung | 1,6 |
| Geduckt | 0,75 |
| Liegend | 0,55 |
| In der Luft | 2,5 |

Beispiel AR-556: stehend aus der Hüfte 1,3°, gezielt 0,455°, gezielt und geduckt 0,34°, gezielt im Gehen 0,73°.

Rückstoß: Jeder Schuss hebt den Blick dauerhaft, er sinkt nicht von selbst zurück. Geduckt × 0,75, liegend × 0,5.

| Waffenart | rad je Schuss | Grad |
|---|---|---|
| Pistole (P9) | 0,012 | 0,69 |
| Sturmgewehr, Battle Rifle (AR-556, BR-7) | 0,009 | 0,52 |
| Maschinenpistole | 0,006 | 0,34 |
| Leichtes MG | 0,008 | 0,46 |
| Revolver | 0,04 | 2,29 |
| Schrotflinten | 0,05 | 2,86 |
| Scharfschützengewehr | 0,07 | 4,01 |
| Energiegewehr | 0,004 | 0,23 |

### Nachladen
- Ist noch Munition im Magazin, dauert es nur 82 % der Zeit: AR-556 1,89 statt 2,3 s, P9 1,15 statt 1,4 s. Gilt nicht für Revolver, Doppelflinte und Pumpgun.
- Die Pumpgun lädt Patrone für Patrone. Ein Schuss bricht das ab.
- Waffenwechsel und Behandeln brechen das Nachladen ab. Nachladen beendet den Sprint.
- Schießen geht auch im Sprint, aber nicht beim Nachladen, Behandeln, Klettern, Schwimmen, Aufhelfen und am Boden liegend nach dem Niederschlagen.
- Zielen geht nicht beim Rutschen, Klettern, Schwimmen, Nachladen und Behandeln.
- Restmunition im Magazin geht nie verloren.

### Munition
| Munition | Paket am Boden | Höchstmenge |
|---|---|---|
| .44 Magnum | 12 | 72 |
| .300 Magnum | 8 | 40 |
| 5,56 mm | 30 | 300 |
| 7,62 mm | 30 | 240 |
| 9 mm | 30 | 240 |
| 12 Gauge | 10 | 60 |
| Energiezelle | 20 | 160 |

In den Runden-Modi beginnt man mit vollem Magazin und sechs Magazinen Vorrat, bei weniger als zehn Schuss je Magazin mit acht.

### Testhalle
**Neu**, gilt nur in der Testhalle (`spiel/karten/testhalle`):
- Der Munitionsvorrat ist endlos, das Magazin muss man trotzdem nachladen.
- Papierscheiben auf 10, 25 und 50 m haben zehn Ringe mit je 2,5 cm Breite, die Zehn hat 2,5 cm Radius.
- Klappscheiben auf 10, 25 und 50 m haben 100 Leben wie ein Spieler, der Kopf zählt doppelt. Sie fallen um und stehen nach 3 s wieder auf.
- Stahlscheiben auf 15 und 35 m halten jeden Treffer aus.

### Durchschuss
Kugeln gehen mit vollem Schaden durch Holztüren und Scheunentore, außer aus der P9. Stahltüren, Gitter, Palisaden und Wände halten alles auf. Das Messer geht nicht durch eine Tür.

### Waffe ansehen
Mit der Taste I sieht man sich die Waffe oder das Messer an, mit vollem Magazin und beim Messer auch mit R. Das geht auch im Laufen. Schießen, Zielen, Nachladen, Zustechen und Wechseln brechen ab. Es ist nur im eigenen Bild zu sehen und ändert keine Werte.

## 4. Treffer und Schaden
Quelle: `src/main.js` (`hitRemote`, `fire`), `src/net/gamelogic.js`, `src/game/field/vitals.mjs`.

- 100 Leben, höchstens 100 Schild. Schild fängt Treffer zuerst ab. Gas und Blutung gehen direkt aufs Leben.
- Kopftreffer × 2, beim AWR .300 × 2,5. Andere Körperzonen gibt es nicht.
- Entfernung: bis zur halben Reichweite voller Schaden, danach linear bis 50 % an der Reichweite. Darüber hinaus trifft die Kugel nicht.
- Schaden wird je Kugel auf ganze Punkte gerundet, mindestens 1.
- Kein Teambeschuss.

Schadensbeispiele:

| Waffe | nah, Körper / Kopf | Beginn des Abfalls | an der Reichweite, Körper / Kopf |
|---|---|---|---|
| AR-556 | 24 / 48 | 150 m | 12 / 24 bei 300 m |
| P9 | 22 / 44 | 55 m | 11 / 22 bei 110 m |

Nötige Schüsse ohne Schild und aus der Nähe, bei Schrot mit allen Körnern:

| Waffe | Schüsse bis 0 Leben, Körper | Zeit bis dahin (s) | Schüsse, Kopf |
|---|---|---|---|
| P9 Dienstpistole | 5 | 0,89 | 3 |
| Model 87 Pumpgun | 2 | 0,91 | 1 |
| MPK-9 | 7 | 0,55 | 4 |
| AR-556 | 5 | 0,53 | 3 |
| BR-7 Battle Rifle | 4 | 0,59 | 2 |
| .44 Magnum | 2 | 0,67 | 1 |
| LMG-249 | 5 | 0,44 | 3 |
| AWR .300 | 2 | 1,82 | 1 |
| SxS 12 Doppelflinte | 1 | 0 | 1 |
| XM-E1 Energiegewehr | 4 | 0,43 | 2 |

Trefferkörper: Der Kopf ist eine Kugel mit Radius 0,2, ihre Mitte liegt 0,15 unter dem Scheitel. Der Körper ist im Stehen und Ducken 0,32 breit im Radius, von den Füßen bis unter den Kopf. Im Liegen liegt der Kopf 0,75 m vor der Körpermitte in 0,35 m Höhe, der Körper hat Radius 0,3. In Godot sind das eine Kugel und eine Kapsel statt vieler Kugeln.

**Neu: Der Server entscheidet.** Im alten Spiel meldete der Client Treffer samt Schaden, der Server deckelte nur bei 400. Jetzt schickt der Client nur Tasten und Blickrichtung. Der Server prüft Munition, Schusspause, Nachladen und Haltung, rechnet Streuung, Strahl, Entfernung und Schaden selbst und meldet das Ergebnis.

## 5. Messer
Quelle: `src/game/nahkampf.js`, `src/net/gamelogic.js`.

| Angriff | Schaden | Von hinten | Pause | Treffer nach | Reichweite | Fächer |
|---|---|---|---|---|---|---|
| Hieb (Linksklick) | 55 | 200 | 0,5 s | 0,13 s | 1,95 m | ± 27° |
| Stich (Rechtsklick) | 100 | 200 | 1,1 s | 0,26 s | 1,8 m | ± 7° |

- Von hinten heißt: Der Angriff kommt aus dem Rücken, Kosinus über 0,55 zur Blickrichtung des Opfers. 200 Schaden schalten auch mit vollem Schild aus.
- Nach dem Ziehen 0,35 s warten.
- Mit Messer läuft man 20 % schneller. Es wird nie fallen gelassen.

## 6. Runden-Modi auf kleinen Karten
Quelle: `src/net/modi.js`.

Gemeinsam: 5 s Vorlauf, Wiedereinstieg nach 4 s, danach 2,5 s Schutz, der mit dem ersten eigenen Schuss endet. 5 s nach dem letzten Treffer heilt man 20 Leben je Sekunde. Keine Blutung, kein Niederschlagen, keine Beute, kein Schild. **Neu:** Es spielen immer zehn mit, in Teams 5 gegen 5, Bots füllen auf. Im veröffentlichten alten Spiel war die Zahl der Bots frei wählbar, Version 3.0 macht es wie hier. Menschen kommen zusammen in ein Team, wenn sie nichts anderes wählen.

| Modus | Teams | Sieg | Zeit | Stufe |
|---|---|---|---|---|
| Team-Deathmatch | 2 | 60 Abschüsse | 10 min | 5 |
| Deathmatch | keine | 25 Abschüsse | 10 min | 7 |
| Duell (neu, nur Menschen, ohne Bots) | keine | 25 Abschüsse | 10 min | 4 |
| Gungame | keine | alle 10 Waffen, je 2 Abschüsse | 12 min | 8 |
| Capture the Flag | 2 | 3 Eroberungen | 12 min | später |
| King of the Hill | 2 | 150 Sekunden | 10 min | später |
| Herrschaft | 2 | 200 Punkte | 12 min | später |
| Marken sammeln | 2 | 40 Marken | 10 min | später |

- Bei Gleichstand nach Ablauf der Zeit endet die Runde unentschieden. Ohne Teams zählen erst Punkte, dann Abschüsse.
- **Gungame:** AR-556, MPK-9, LMG-249, BR-7, XM-E1, SxS 12, Model 87, AWR .300, .44 Magnum, P9.
- **Capture the Flag:** Wiedereinstieg nach 7 s. Umkreis 1,7 m. Eine verlorene Flagge liegt 20 s, das eigene Team bringt sie durch Berühren zurück. Punkten nur, wenn die eigene Flagge daheim ist.
- **King of the Hill:** Der Hügel wechselt alle 60 s. Ein Punkt je Sekunde, solange nur ein Team darin steht.
- **Herrschaft:** drei Punkte A, B, C. Erobern 5 s, jeder weitere Mitspieler + 40 %, höchstens zwei. Fremder Fortschritt wird doppelt so schnell abgebaut. Alle 2 s ein Punkt je gehaltenem Ort.
- **Marken:** Eine Marke liegt 25 s, Umkreis 1,5 m. Eigene Marken aufheben verhindert nur den Punkt.
- **Startplatz:** möglichst weit weg von Gegnern (bis 45 m zählt), nicht in deren Sicht, nah am eigenen Team, nicht zweimal in 2,5 s derselbe.
- **Rundenende:** bei Teamsieg 9 s Siegerehrung, dann 12 s Tabelle mit der eigenen Auswertung, dann Lobby. Drücken alle Menschen Enter, geht es sofort zurück.
- **Zuschauen:** Nach dem Ausscheiden sieht man 1,6 s den eigenen Sturz (früher 3,2 s, bei 4 s Wartezeit blieb kaum etwas zu sehen), dann durch die Augen eines Mitspielers. In Teams nur dem eigenen Team, sonst allen.

**Shop:** Jeder stellt sich eine Hauptwaffe und eine Pistole zusammen, alles ist frei. Das Fenster öffnet sich im Lager und in der Runde mit B und ist wie im Modus Sprengsatz gebaut (Abschnitt 8), dort kommen später die Preise dazu. Die Wahl gilt ab dem nächsten Einstieg, in der Testhalle sofort.

| Gruppe | Waffen |
|---|---|
| Pistolen | P9, .44 Magnum |
| Nahkampf | Model 87, MPK-9, SxS 12 |
| Gewehre | BR-7, AR-556, LMG-249, XM-E1, AWR .300 |

**Neu:** Im alten Spiel gab es in diesen Modi fünf feste Ausrüstungen. Bots tragen weiter etwa diese: AR-556, MPK-9, Model 87, BR-7 oder LMG-249, dazu eine Pistole.

## 7. Bots
Quelle: `src/net/botTypen.js`, `botZielen.js`, `botKampf.js`, `botsArena.js`, `botWege.js`.

**Neu:** Im alten Spiel würfelten Bots, ob sie treffen. Jetzt zielen sie mit einem Winkelfehler und schießen über denselben Weg wie Menschen, mit denselben Waffen, Pausen und Magazinen. Die Werte unten sind der Startpunkt, abgestimmt wird auf die Zeiten aus dem alten Spiel.

- Tempo: schleichen 2, gehen 2,9, laufen 4,7, sprinten 6,6 m/s.
- Sicht: 70 m auf kleinen Karten, 135 m auf großen. Ohne freie Sichtlinie sehen sie nichts, auch nicht durch Rauch. Hinter ihrem Rücken bemerken sie nur, wer näher als 6 m ist oder gerade auf sie trifft.
- Bemerken: Reaktionszeit aus der Tabelle × 0,7 bis 1,2 auf kleinen Karten. Unter Beschuss oder im laufenden Gefecht × 0,7.
- Anlegen: danach (280 ms + 8 ms je Meter, höchstens 60 m) / Können × 0,8 bis 1,3, mit Fernrohr × 1,35.
- Drehen: höchstens 5,2 rad/s × Können. Sie schießen erst, wenn der Gegner weniger als 0,14 rad neben der Blickrichtung ist.
- Zielfehler (Grad): (1,15 + 2,4 · exp(−1,5 · Sekunden seit dem Anlegen) + 0,3 · Streuung der Waffe) / Können. Im Lauf × 1,7, im Gehen × 1,15, geduckt oder liegend × 0,85. Rennt das Ziel, × 1,35. Mit Fernrohr ist der Grundfehler 0,5 statt 1,15, und die Streuung der Waffe zählt nicht.
- Feuerstöße: unter 12 m 7 bis 13 Schuss, unter 38 m 4 bis 7, sonst 2 bis 4.

Acht Persönlichkeiten, je Bot leicht abgewandelt. Werte von 0 bis 1, außer `flucht` (Leben + Schild), `weite` und `koennen` (Faktor) und `reaktion` (ms):

| Art | mut | druck | flucht | weite | deckung | lauer | gier | neugier | koennen | reaktion | hilfe |
|---|---|---|---|---|---|---|---|---|---|---|---|
| vorsichtig | 0,15 | 0,05 | 70 | 1,35 | 0,95 | 0,7 | 0,8 | 0,02 | 0,85 | 650 | 0,5 |
| stürmisch | 0,8 | 0,95 | 22 | 0,55 | 0,25 | 0,05 | 0,35 | 0,8 | 0,98 | 450 | 0,7 |
| aggressiv | 1 | 0,75 | 8 | 0,75 | 0,15 | 0,02 | 0,2 | 0,95 | 0,95 | 490 | 0,35 |
| passiv | 0,45 | 0,05 | 45 | 1,1 | 0,85 | 0,95 | 0,55 | 0,05 | 1,02 | 520 | 0,5 |
| taktisch | 0,6 | 0,45 | 45 | 1 | 0,75 | 0,3 | 0,6 | 0,4 | 1,08 | 470 | 0,85 |
| Scharfschütze | 0,5 | 0,08 | 50 | 1,6 | 0,8 | 0,7 | 0,6 | 0,2 | 1,15 | 540 | 0,5 |
| Sammler | 0,45 | 0,2 | 50 | 1 | 0,6 | 0,15 | 1 | 0,15 | 0,92 | 560 | 0,55 |
| Teamspieler | 0,6 | 0,35 | 40 | 0,95 | 0,6 | 0,1 | 0,5 | 0,3 | 1 | 500 | 1 |

`mut` = wie schlecht es stehen darf, bevor er flieht · `druck` = rückt vor · `flucht` = zieht sich darunter zurück · `weite` = Wunschabstand · `deckung` = sucht Deckung · `lauer` = legt sich auf die Lauer · `gier` = Beute vor Kampf · `neugier` = geht Schüssen nach · `koennen` = Treffsicherheit · `hilfe` = eilt dem Team zu Hilfe.

Eingebaut sind drei davon: stürmisch, taktisch, vorsichtig. Jeder Bot weicht leicht davon ab: Werte von 0 bis 1 um höchstens 0,1, `flucht` um 15 %, `weite` und `koennen` um 12 %, `reaktion` um 20 %. **Neu:** Der Name bestimmt den Charakter, und jedes Team ist gemischt.

**Taktik im Gefecht**, nach `botKampf.js`: vorrücken, halten, Deckung, von der Seite angreifen oder zurückziehen. Neu gewählt wird alle 2 bis 7 s und bei leerem Magazin.

- Lage: (Leben − 85) / 100 + 0,35 je Freund in 45 m (höchstens zwei), − 0,35 je weiterem Gegner, den er in den letzten 4 s bemerkt hat (nur mit Teams), − 0,25 beim Nachladen, + 0,3, wenn der Gegner nachlädt.
- Rückzug: Leben unter `flucht` und Lage unter 0,25, oder Lage unter −1,1 · `mut` − 0,35. Hinter der Deckung lädt er nach und bleibt bis 85 Leben, höchstens 12 s.
- Deckung: geduckt verdeckt, bis 11 m entfernt. Unten 0,7 bis 1,4 s, oben oder um die Ecke 1,3 bis 2,4 s.

**Gehör (neu, im alten Spiel hörten Bots nur im Battle Royale):** Schüsse bis 60 m, Sprinten bis 18 m, Gehen bis 11 m, Schritte hinter Wänden 40 % weniger weit. Schleichen und Stehen ist lautlos. Der gehörte Ort liegt bis zu 12 % der Entfernung daneben. Sieht ein Bot einen Gegner, erfahren es Bots im eigenen Team in 35 m Umkreis.

## 8. Sprengsatz
Quelle: `src/net/bombe.js`, `shop.js`.

- 5 gegen 5, Bots füllen auf. Ein Leben je Runde. Sieben Rundensiege gewinnen, Seitenwechsel nach sechs Runden, bei 6:6 entscheidet eine letzte Runde.
- Kaufphase 20 s, zu Beginn und nach Seitenwechsel 30 s. In dieser Zeit bleibt man im Startkreis. Kampf 100 s, Pause danach 6 s.
- Legen 3,5 s an Platz A oder B, Zünder 40 s. Entschärfen 7 s, mit Zange 4 s, aus höchstens 1,9 m. Wer sich mehr als 0,8 m bewegt oder loslässt, bricht ab. Es entschärft immer nur einer.
- Der Träger verliert den Sprengsatz beim Tod, Angreifer heben ihn im Umkreis von 1,4 m auf.
- Explosion: 260 Schaden in der Mitte, linear abnehmend bis 17 m.
- Angreifer gewinnen durch Explosion oder Ausschalten. Verteidiger durch Entschärfen, Zeitablauf oder Ausschalten, solange nichts gelegt ist.
- Überlebende behalten ihre Ausrüstung, wer stirbt, verliert alles.

| Sold | Betrag |
|---|---|
| Start, auch nach Seitenwechsel | 800 |
| Entscheidungsrunde | 5000 |
| Höchstbetrag | 9000 |
| Abschuss | 250 |
| Legen, Entschärfen | je 300 |
| Rundensieg | 3000 |
| Niederlage, 1. / 2. / ab der 3. in Folge | 1900 / 2400 / 2900 |

| Ware | Preis |
|---|---|
| P9 | 0, immer dabei |
| .44 Magnum | 700 |
| Model 87 | 1100 |
| MPK-9 | 1500 |
| SxS 12 | 1900 |
| BR-7 | 2500 |
| AR-556 | 2800 |
| LMG-249 | 3300 |
| XM-E1 | 4200 |
| AWR .300 | 4600 |
| Leichte Weste, 25 Schild | 400 |
| Plattenträger, 50 Schild | 1000 |
| Entschärfzange, nur Verteidiger | 400 |
| Rauchtopf (2 Wolken) | 400 |
| Wurfanker | 500 |
| Heilquelle | 700 |
| Späherdrohne | 1000 |

Wurfanker, Heilquelle und Späherdrohne kommen erst mit den Gadgets, Rauch schon mit diesem Modus.

## 9. Battle Royale
Quelle: `src/net/gamelogic.js`, `revive.js`, `heilmittel.js`, `src/main.js` (`updateAirborne`).

- Alle fliegen im Luftschiff quer über die Karte (34 m/s, mindestens 240 m hoch), 4 s nach dem Start geht es los. Alle beginnen ohne Schusswaffe.
- Teamgröße 1 bis 4. Das letzte Team gewinnt. Kein Wiedereinstieg.
- **Freier Fall** 19 m/s, mit Blick nach unten bis etwa 52 m/s. Seitlich 29 bis 36 m/s. Der Schirm öffnet sich spätestens 48 m über dem Boden.
- **Schirm:** sinken 5 m/s bei 12 m/s Fahrt, mit W 7 und 16, mit S 3,5 und 7. Seitlich 6 m/s.

Zone auf der 1600-m-Insel. Auf anderen Karten werden die Radien mit Kartengröße / 1600 multipliziert. Der Startradius ist 900 m.

| Phase | Warten (s) | Schrumpfen (s) | Zielradius (m) | Schaden je Sekunde |
|---|---|---|---|---|
| 1 | 75 | 50 | 430 | 1 |
| 2 | 50 | 40 | 240 | 2 |
| 3 | 45 | 35 | 130 | 4 |
| 4 | 40 | 30 | 65 | 6 |
| 5 | 30 | 25 | 25 | 8 |
| 6 | 20 | 20 | 0 | 12 |

Der neue Mittelpunkt liegt immer in der alten Zone und möglichst auf Land.

### Beute
- **Truhe:** zu 60 % eine Waffe mit vollem Magazin und zwei Paketen passender Munition, dazu zu 35 % ein weiteres Paket. Sonst ein Gadget mit einem Paket. Dazu zu 60 % ein Heilmittel und zu 55 % ein bis zwei Versorgungspakete.
- **Munitionskiste:** zwei bis drei Pakete, zu 35 % zwei Verbände, zu 20 % ein Versorgungspaket, zu 8 % ein Gadget.
- Waffen nach Seltenheit: Gewöhnlich 40, Ungewöhnlich 28, Selten 17, Episch 10, Legendär 5 (Prozent).
- Zufällige Munition, Gewichte: 9 mm 5, 5,56 mm 5, 12 Gauge 3, 7,62 mm 3, .44 Magnum 2, .300 Magnum 1, Energiezelle 1.
- Kisten stehen jede Runde an denselben Plätzen, der Inhalt ist neu. Wer ausscheidet, lässt alles fallen.
- **Neu:** Bis es Gadgets gibt, enthält jede Truhe eine Waffe.

### Heilen und Blutung

| Mittel | Dauer | Wirkung | Höchstens dabei |
|---|---|---|---|
| Verband | 2,5 s | stoppt leichte Blutung, + 5 Leben | 8 |
| Aderpresse | 3,5 s | stoppt starke Blutung, + 5 Leben | 4 |
| Medkit | 6 s | stoppt leichte Blutung, + 50 Leben | 3 |
| Versorgungspaket | 1,8 s | 50 Punkte, erst Leben, der Rest wird Schild | 5 |

- Zufälliges Heilmittel aus der Truhe: 55 % Verband, 25 % Aderpresse, 20 % Medkit.
- Ein Treffer, der Leben kostet, löst mit 12 % + Schaden / 400 eine starke Blutung aus (3 Leben je Sekunde, kein Sprint). Liegt der Wurf darüber, aber unter 45 %, ist es eine leichte (1 Leben je Sekunde).

### Niederschlagen und Aufhelfen
- In Teams geht man bei 0 Leben zu Boden, solange noch jemand aus dem Team steht. Nach 40 s ist man ausgeblutet, jeder Schadenspunkt kostet 0,25 s.
- Aufhelfen: 5 s halten, höchstens 2,6 m entfernt. Danach 25 Leben. Ein Treffer auf den Helfer bricht ab, die Ausblutzeit steht währenddessen still.
- Fällt der Letzte, scheiden alle am Boden aus.

## 10. Vorgemerkt für später
Diese Werte sind gesichert, werden aber erst gebaut, wenn der Kern steht.

### Gadgets
Quelle: `src/game/gear.js`. Je ein Platz für Füße, Rücken und Spezial (Taste X).

| Gadget | Platz | Stufen | Werte je Stufe |
|---|---|---|---|
| Federstiefel | Füße | Ungewöhnlich, Selten, Episch, Legendär | v 8,5 / 9,5 / 10,5 / 12; jumps 1 / 1 / 2 / 2; push 1,5 / 2,5 / 3,5 / 5 |
| Windsohlen | Füße | Gewöhnlich, Ungewöhnlich, Selten, Episch, Legendär | speed 1,08 / 1,12 / 1,16 / 1,2 / 1,25 |
| Lastenkraxe | Rücken | Gewöhnlich, Ungewöhnlich, Selten, Episch | cap 1,25 / 1,5 / 1,75 / 2 |
| Sanitasche | Rücken | Ungewöhnlich, Selten, Episch, Legendär | heal 0,8 / 0,65 / 0,5 / 0,35 |
| Pulsorter | Spezial | Selten, Episch, Legendär | range 35 / 50 / 70; n 30 / 45 / 60 |
| Späherdrohne | Spezial | Selten, Episch, Legendär | range 120 / 170 / 260; time 12000 / 18000 / 25000; n 1 / 1 / 1 |
| Glutregen-Funk | Spezial | Episch, Legendär | shells 5 / 8; n 1 / 1 |
| Wurfanker | Spezial | Ungewöhnlich, Selten, Episch, Legendär | range 30 / 35 / 42 / 50; n 2 / 3 / 4 / 6 |
| Rauchtopf | Spezial | Gewöhnlich, Ungewöhnlich, Selten, Episch | radius 5 / 6 / 7 / 8,5; n 1 / 2 / 3 / 4 |
| Sprungplatte | Spezial | Ungewöhnlich, Selten, Episch, Legendär | v 16 / 19 / 22 / 26; n 1 / 2 / 2 / 3 |
| Heilquelle | Spezial | Selten, Episch, Legendär | hps 3 / 4 / 6; n 1 / 1 / 1 |
| Tarnumhang | Spezial | Selten, Episch, Legendär | time 6 / 9 / 12; n 1 / 1 / 1 |

`v` = Tempo in m/s, `jumps` = Zusatzsprünge, `push` = Schub nach vorn in m/s, `speed` und `cap` = Faktor, `heal` = Faktor auf die Heildauer, `n` = Ladungen (Pulsorter: Akku in Sekunden), `range` und `radius` in m, `time` bei der Drohne in ms, beim Tarnumhang in s, `hps` = Leben je Sekunde, `shells` = Einschläge.

- Glutregen: bis 250 m, 3,5 s Vorlauf, alle 0,26 s ein Einschlag mit 110 Schaden in der Mitte, am Rand 30 %, und 7 m Radius.
- Rauch 18 s, Wurfweite 35 m. Sprungplatte 90 s. Heilquelle 12 s in 6 m Umkreis. Getarnte sieht man ab 5 m.

Kombinationen:

- **Luftakrobat:** Federstiefel + Wurfanker. Wurfanker +30 % Reichweite, nach dem Zug ein Zusatzsprung mehr
- **Himmelsstürmer:** Federstiefel + Sprungplatte. Sprungplatten schleudern dich 25 % höher, danach ein Zusatzsprung mehr
- **Schattenläufer:** Windsohlen + Tarnumhang. Tarnung hält 50 % länger, getarnt +15 % Tempo
- **Nebelwind:** Windsohlen + Rauchtopf. Rauchwolke 25 % größer, in deinem Rauch +15 % Tempo
- **Fährtenleser:** Windsohlen + Pulsorter. Pulsorter +30 % Reichweite, Akku hält doppelt so lang
- **Feldlazarett:** Sanitasche + Heilquelle. Heilquelle heilt 50 % mehr pro Sekunde
- **Stille Pflege:** Sanitasche + Tarnumhang. Getarnt heilst du doppelt so schnell
- **Feuerleitstelle:** Lastenkraxe + Glutregen-Funk. +3 Einschläge beim Glutregen
- **Funkrelais:** Lastenkraxe + Späherdrohne. Späherdrohne 50 % länger und 25 % weiter
- **Packesel:** Lastenkraxe + Rauchtopf oder Wurfanker oder Sprungplatte. Verbrauchte Ladungen kommen alle 40 s zurück
- **Gleichklang:** Alle drei Plätze in derselben Seltenheit: +6 % Tempo, Heilen 15 % schneller

### Fahrzeuge
Quelle: `src/game/fahrzeugDaten.js`. Nur auf großen Karten.

| Fahrzeug | Leben | Sitze | Höchsttempo (m/s) | Rückwärts | Beschleunigung | Bremse |
|---|---|---|---|---|---|---|
| Geländewagen „Wiesel“ | 800 | 4 | 27 | 8 | 8,5 | 15 |
| Geländemaschine „Hornisse“ | 350 | 2 | 33 | 3 | 11 | 14 |
| Schlauchboot „Kormoran“ | 600 | 4 | 21 | 5 | 6,5 | 5 |
| Leichthubschrauber „Libelle“ | 900 | 4 | 40 | 12 | 10 | – |

### Zombies
Quelle: `src/net/zombies.js`, `zombieArten.js`. Alle Menschen spielen zusammen, Bots füllen bis vier auf. Zehn überstandene Wellen zählen als Sieg.

| Art | Leben | Tempo (m/s) | Schaden | Ausholen (ms) | Takt (ms) | Sold |
|---|---|---|---|---|---|---|
| Schlurfer | 70 | 2,5 | 14 | 480 | 1300 | 90 |
| Läufer | 45 | 5 | 11 | 320 | 950 | 110 |
| Spucker | 80 | 2,6 | 18 | 480 | 1300 | 140 |
| Brocken | 330 | 2,2 | 34 | 650 | 1700 | 260 |
| Koloss | 1200 | 2,9 | 48 | 750 | 1800 | 900 |

- Je Welle: Leben + 13 %, Schaden + 6 % (höchstens × 2,4), Tempo + 3 % (höchstens × 1,45).
- Anzahl: (6 + 3 · Welle) × (0,6 + 0,4 · Spieler). Gleichzeitig höchstens 8 + Welle + 4 · Spieler, nie mehr als 36.
- Läufer ab Welle 3, Spucker ab 4, Brocken ab 5, in jeder fünften Welle ein Koloss.
- Erste Pause 12 s, danach 28 s. Lohn je Welle 350 + 60 · Welle. Ausgeschiedene sind ab der nächsten Welle zurück.

### Fortschritt
Quelle: `src/game/fortschritt.js`. 10 EP je Spielminute, 100 je Runde, 50 je Abschuss, 10 je Zombie, 250 je Sieg. Von Stufe n zur nächsten braucht man 300 + 50 · n EP.
