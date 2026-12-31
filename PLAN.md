# Plan für den Neubau in Godot 4

Weltenwanderer entsteht neu als Windows-Programm in Godot 4. Das alte Spiel (`DerSigi/weltenwanderer-spiel`) ist nur Vorlage, dort wird nichts geändert. Werte und Regeln stehen in `SPIELREGELN.md`, hier steht der Aufbau.

**Leitbild von Torben:** Dieses Spiel (WW2) ist für das alte Weltenwanderer (WW1), was Counter-Strike 2 für seinen Vorgänger ist: dasselbe Spiel auf besserer Engine, mit mehr Leistung, besserer Grafik und von Anfang an sauberem Aufbau. Werte, Regeln, Klänge und Karten kommen aus WW1, Stand 3.0. Vor jeder Aufgabe wird dort nachgesehen, wie es gelöst ist. Eine Abweichung ist ein Fehler, außer sie ist hier begründet.

Drei Grundsätze:
1. **Wenig, aber richtig gut.** Eine Stufe wird fertig, bevor die nächste beginnt.
2. **Der Server entscheidet.** Der Spieler schickt nur, was er drückt und wohin er schaut.
3. **Werte stehen an einer Stelle.** Waffen, Haltungen und Modi sind Daten, kein Code.

## 1. Übersicht: übernommen, neu gebaut, weggelassen

### Übernommen
| Was | Woher |
|---|---|
| Bewegung: Haltungen, Tempo, Sprung, Rutschen, Klettern, Untergründe | `SPIELREGELN.md` 1 |
| Kamera, Zoom, Mausgefühl | `SPIELREGELN.md` 2 |
| Alle zehn Waffen und das Messer mit Namen, Schaden, Streuung, Rückstoß, Nachladen | `SPIELREGELN.md` 3 bis 5 |
| Regeln der Runden-Modi, Sprengsatz mit Kaufphase, Battle Royale mit Zone, Heilen, Aufhelfen | `SPIELREGELN.md` 6, 8, 9 |
| Persönlichkeiten und Reaktionszeiten der Bots | `SPIELREGELN.md` 7 |
| Echte Aufnahmen für Schüsse, Türen, Truhen (alle CC0) | `klaenge/`, Herkunft kommt nach `QUELLEN.md` |
| Maße der Waffen und die Karte Calvarienberg als Vorlage | Code unter MIT-Lizenz |

### Neu gebaut
| Was | Warum |
|---|---|
| Der ganze Code, in Godot mit GDScript | Das alte Spiel ist JavaScript im Browser |
| Netzwerk | Früher meldete der Client Position, Treffer und Schaden selbst. Damit war Schummeln leicht |
| Trefferberechnung auf dem Server | Folgt daraus |
| Schießen der Bots | Früher wurde gewürfelt, jetzt zielen sie wirklich und schießen wie Menschen |
| Alle Modelle: Waffen, Hände, Figuren, Karten | In Blender per Skript, als glTF. Die alten Modelle entstanden im Spielcode |
| Karten | Eigene Szenen mit gebackener Beleuchtung und Wegen für die Bots |
| Hauptmenü mit Lobby, Anzeigen, Einstellungen | Angelehnt an das Lager aus dem alten Spiel, neu in Godot gebaut |
| Bau der Exe und Selbst-Update | Ersetzt die Electron-App |

### Weggelassen
| Was | Warum |
|---|---|
| Erzähler, Panzer, Kampfjet | von Torben am 26.12.2026 ausgeschlossen |
| Eingebautes Tailscale („Spielrunde“) | Eine normal installierte Tailscale-Verbindung funktioniert weiter |
| Werkstatt (eigene Kosmetik hochladen) | erst sinnvoll, wenn es Outfits gibt |

### Zurückgeholt
Torben hat am 26.12.2026 zugesagt: Waffen-Skins, Shop mit Siegpunkten, Kisten, tägliche Aufgaben, Outfits, Emotes, Siegesposen, Clans, Surf und Browser-Version. Sie stehen im Fahrplan ab Stufe 15, Surf ruht mit den anderen Spielmodi. Bei Outfits nach echten Personen wird vorher einzeln gefragt.

### Zurückgestellt, nicht gestrichen
- Alle Karten des alten Spiels. Über jede entscheidet Torben einzeln, siehe Abschnitt 6. Der Modus Geldraub hängt an der Karte Notenbank und wartet mit ihr.
- Capture the Flag, King of the Hill, Herrschaft und Marken sammeln. Die Regeln sind gesichert.
- Gadgets, Autos, Boote, Hubschrauber, Zombies: nach dem Battle Royale.

## 2. Technik

| Punkt | Festlegung |
|---|---|
| Engine | Godot **4.7.2-stable**, Standardfassung ohne .NET. 4.8 ist erst seit dem 10.12.2026 draußen, Wechsel frühestens mit 4.8.1 |
| Sprache | GDScript mit festen Typen |
| Grafik | Forward+ |
| Physik | Jolt, 60 Takte je Sekunde |
| Modelle | Blender 5.3 als Python-Paket `bpy` (braucht Python 3.13), Ausgabe `.glb` |
| Version | `0.1.<Laufnummer>`, Stände beim Entwickeln tragen einen Bindestrich |
| Namen | deutsch, klein mit Unterstrich, ohne Umlaute. Klassen in PascalCase |

## 3. Ordnerstruktur

```
PLAN.md  SPIELREGELN.md  QUELLEN.md  NEUIGKEITEN.md  README.md
.github/workflows/      Tests, Bau der Exe, Release
modelle/skripte/        Blender-Skripte, je Modell eine Datei
werkzeuge/              Hilfsskripte für Bau und Prüfung
spiel/                  Godot-Projekt
  project.godot  export_presets.cfg
  start/                start.tscn: liest Argumente, prüft Updates, öffnet Menü oder Server
  aktualisierung/       Selbst-Update
  kern/                 Version, Startargumente, Einstellungen, Tastenbelegung, Klang
  regeln/               Werte als .tres: waffen/, haltungen, modi/, bots/
  netz/                 Verbindung, Nachrichten, Snapshots, Vorhersage, Zurückspulen
  server/               Ablauf einer Runde auf dem Server
  runde/                die laufende Runde beim Spieler
  spieler/              spieler.tscn, Bewegung, Trefferkörper, Kamera, Mitspieler
  figur/                sichtbarer Körper der anderen, Haltungen aus der Lage berechnet
  waffen/               Schusslogik, Ansicht in der Hand, Nahkampf
  bots/                 Wahrnehmen, Entscheiden, Zielen
  modi/                 Regeln der Spielarten, wer gewinnt
  karten/<id>/          je Karte eine Szene <id>.tscn mit ihren Dateien
  lager/                das nächtliche Lager hinter dem Menü
  oberflaeche/          Menü, Portal als Ladebildschirm, Anzeigen, Einstellungen
  assets/               modelle/, texturen/, klaenge/, musik/
  tests/                nicht in der Exe enthalten
```

- Was zusammengehört, liegt zusammen. Skript und Szene haben denselben Namen.
- `regeln/` enthält nur Zahlen. Wer den Schaden der P9 ändert, fasst keinen Code an.
- Nach `assets/` kommt nur, wovon Quelle und Lizenz in `QUELLEN.md` stehen.
- Fertige `.glb`-Dateien werden mit eingecheckt, damit der Bau der Exe kein Blender braucht.

## 4. Szenen

```
start.tscn
├─ Menü      → oberflaeche/hauptmenue.tscn mit lager/lager.tscn
└─ Runde
   ├─ Karte      karten/<id>/<id>.tscn
   ├─ Spieler    je Teilnehmer eine spieler.tscn
   ├─ Modus      Punktestand und Regeln
   └─ Anzeigen   nur beim Spieler, nicht auf dem Server
```

**`spieler.tscn`** ist für Menschen und Bots dieselbe Szene:

```
Spieler (CharacterBody3D)
└─ Koerper        Kapsel, Höhe folgt der Haltung
```

Dazu kommen beim Spieler `steuerung.tscn` mit Kamera und Waffe in der Hand und je anderem Teilnehmer ein `Mitspieler` mit der sichtbaren `Figur`. Der Trefferkörper ist kein Knoten: `trefferkoerper.gd` berechnet Kopf und Rumpf aus der Lage. So kann der Server jeden früheren Takt prüfen, ohne Körper zu verschieben.

Kollisionsebenen: 1 Welt, 2 Spieler, 3 Trefferkörper, 4 Türen, 5 Gegenstände.

Die Bewegung ist ein eigener Baustein: aus Zustand, Eingabe und Zeitschritt wird der neue Zustand. Server und Client benutzen genau denselben Code, sonst klappt die Vorhersage nicht.

## 5. Netzwerk

**Ein Programm, zwei Rollen.** Mit `Weltenwanderer.exe --headless -- --server` läuft dieselbe Exe als Server ohne Bild. Auch wer allein spielt, bekommt im Hintergrund einen eigenen Server, der nur vom eigenen Rechner erreichbar ist. So gibt es nur einen Weg durch den Code. Der Server beendet sich, wenn 30 Sekunden niemand mehr da ist, und sucht beim Start nie nach Updates.

| Richtung | Inhalt | Takt |
|---|---|---|
| Spieler → Server | Tasten, Blickrichtung, laufende Nummer, dazu die letzten zwei Eingaben noch einmal gegen Paketverlust | 60 je Sekunde |
| Server → Spieler | Snapshot: Ort, Blick, Haltung, Waffe aller sichtbaren Spieler, dazu die letzte verarbeitete Eingabe | 30 je Sekunde |
| Server → Spieler | Ereignisse: Treffer, Abschuss, Punktestand, Rundenende | sofort, zuverlässig |

- **Übertragung:** ENet über UDP. Eingaben und Snapshots dürfen verloren gehen, Ereignisse nicht.
- **Eigener Spieler:** bewegt sich sofort (Vorhersage). Weicht der Server mehr als wenige Zentimeter ab, wird ab dessen Stand neu gerechnet und das Bild weich angeglichen. Exakt gleich rechnen beide nie, das hat ein Probelauf gezeigt.
- **Andere Spieler:** werden 100 ms verzögert und dazwischen weich gezeichnet.
- **Treffer:** Der Server stellt die anderen dorthin zurück, wo der Schütze sie gesehen hat, höchstens 350 ms. Dann rechnet er Streuung, Strahl, Entfernung und Schaden.
- **Streuung:** kommt aus einem gemeinsamen Startwert und der Schussnummer. Die Leuchtspur beim Schützen stimmt dadurch mit dem echten Schuss überein.
- **Prüfungen:** Schusspause, Munition, Nachladen und Haltung führt der Server. Ungültige Eingaben verwirft er.
- **Beitreten:** Client und Server vergleichen zuerst die Protokollnummer. Passt sie nicht, erscheint eine verständliche Meldung. Danach: anmelden mit Namen, Raum annehmen (Karte, Spielart, Phase), im Lager stehen, Karte laden, Runde betreten.
- **Lager und Runde:** Der Server kennt drei Phasen: `LAGER`, `RUNDE` und `ENDE` (10 s Tabelle). Der Anführer wählt Karte und Spielart, startet und kann für alle beenden. Anführer ist der Gastgeber, auf einem festen Server, wer am längsten da ist. Die anderen melden sich bereit. Bereit ist nur ein Zeichen, gestartet werden darf immer. Wer später kommt, spielt über „Mitspielen“ mit. Sind alle aus der Runde gegangen, ist sie vorbei. Allein und mit `--sofort` läuft die Runde ab dem Start, ohne Lager.
- **Sitzung:** Der Autoload `Sitzung` hält Verbindung und Hintergrund-Server, unabhängig von der offenen Szene. Wer ein Lager eröffnet, ist Gastgeber, mit ihm endet es. Mit `--dauerhaft` läuft ein Server ohne Gastgeber weiter.
- **Freunde:** Ziel ist ein Server bei Kai, als zweites Programm mit eigenem UDP-Port neben dem alten Spiel. Kai muss zustimmen. Bis dahin und als Ersatz: im gleichen Netz oder über Tailscale per Adresse.

## 6. Karten

**Regel von Torben:** Vor jeder Karte aus dem alten Spiel wird einzeln gefragt, ob sie übernommen werden soll. Ohne Zusage wird keine gebaut. Mit Zusage richtet sich der Nachbau sehr genau nach dem Original: gleiche Maße, Gebäude, Räume, Wege, Deckungen und Startplätze. Neu sind Modelle, Texturen und Licht. Zum Abgleich entstehen Bilder aus denselben Blickwinkeln in beiden Spielen.

| Karte | Stufe | Zweck |
|---|---|---|
| `testkarte` | 1 | Laufen, Update prüfen |
| `testhalle` | 2 | Schießen auf Papier, Stahl und Klappscheiben in bekannten Entfernungen, Stufen, Kanten und Rampen |
| `calvarienberg` (Calvarienberg) | 5 | erste echte Karte, 132 × 132 m, von Torben am 26.12.2026 zugesagt |
| `lindenau` (Lindenau-Insel) | ruht | Vorschlag fürs Battle Royale, 1600 × 1600 m, noch nicht zugesagt |

Der **Calvarienberg** ist ein Klosterberg über der Ahr in Ahrweiler. Vorlage im alten Repo:
- `src/world/extra-maps/calvarienberg.mjs`: Gelände, Wege, Objekte, Startplätze, Flaggen, Punkte und Bombenplätze
- `src/buildings/orte/calvarienberg.js`: die Gebäude mit Innenräumen
- `src/buildings/orte/kreuzweg.js`: Kreuzweg und Außenanlagen

Dazu gehören Kreuzgang, Kirche mit Krypta, Refektorium, Weinkeller und Bibliotheksturm, draußen Kreuzweg, Klostergarten, Weinberg und Ahrufer. Team 1 kommt aus dem Tal im Norden, Team 2 aus dem Weinberg im Süden. Platz A liegt in der Kirche, Platz B in der Weinstube.

Zwei Dinge sind hier besonders: Die Karte hat echtes Gefälle und mehrere Etagen, das müssen Bewegung und Wege der Bots von Anfang an können. Und Lage und Maße stammen aus OpenStreetMap und Overture Maps, beide müssen in `QUELLEN.md` und im Spiel genannt werden.

Aufbau jeder Karte:
- Modelle aus Blender als glTF. Einfache Kollisionskörper sind im Modell mit `-colonly` benannt, Godot übernimmt sie beim Import.
- `NavigationRegion3D` für die Wege der Bots, vorab berechnet.
- Startplätze, Bombenplätze und Punkte sind Markierungen in der Szene und damit im Editor sichtbar.
- Der Untergrund (Straße, Wiese, Sand) hängt als Eigenschaft an der Kollision.
- Licht: Die Sonne ist echt, das Umgebungslicht kommt aus zwei vorab gerechneten Raumgittern (außen 1 m, innen 0,5 m). Lightmaps bräuchten für diese Karte ein Vielfaches an Speicher. Für die Insel wird das vor dem Battle Royale neu entschieden.
- Ein Test je Karte prüft Startplätze, Wege zwischen allen Zielen und Löcher im Boden.

Eine Karte aus dem alten Spiel neu bauen (Beispiel Calvarienberg, braucht das alte Repo, Node mit Playwright und `bpy`):
1. `werkzeuge/alte_karte/auslesen.mjs` liest Netze, Farben, Möbel, Türen, Startplätze und Himmel aus dem laufenden alten Spiel.
2. `modelle/skripte/calvarienberg.py`, `calvarienberg_stoffe.py`, `calvarienberg_licht.py` und `calvarienberg_szene.py` bauen daraus Modelle, Oberflächen, Licht und die Szene. Die Aufrufe stehen oben in den Dateien.
3. `godot --headless --path spiel -s res://werkzeug/wege_backen.gd -- calvarienberg` rechnet das Wegenetz der Bots.
4. `werkzeuge/alte_karte/luftbild.mjs` zeichnet das Bild für die Minikarte. Bild, Breite in Metern und Ortsnamen stehen als Eigenschaften an der Karte. Ohne Luftbild bleibt die Minikarte weg.

## 7. Waffen

- Jede Waffe ist eine Datei in `regeln/waffen/`, zum Beispiel `grenzer.tres` für das AR-556. Die Kennungen bleiben wie im alten Spiel.
- `Waffenregel.WAFFEN` listet alle Waffen. Ihre Nummer dort steht in Lagen und Nachrichten, neue kommen deshalb ans Ende. Jeder trägt zwei davon (`traegt`), Magazin und Vorrat zählen je Platz.
- Das Messer liegt bei jedem zusätzlich auf Platz 3. Es schießt nicht: `Waffenregel.klinge` sagt je Takt, ob es ausholt oder trifft, `server/nahkampf.gd` rechnet den Treffer. Die Zahlen von Hieb und Stich stehen in `messer.tres`.
- Eine Waffe erscheint im Spiel, sobald es ihr Modell gibt. Dazu gehören: `assets/modelle/waffen/<kennung>.glb` mit Händen (auch die der Figur), `waffen/bauarten/<kennung>.tres` (wie sie in der Hand liegt), mehrere Schussklänge `<kennung>_1.wav` und so weiter und ein Ablauf zum Nachladen in `waffen/ladeplaene/<ladeart>.gd`.
- **Drei getrennte Teile:** Die *Regel* (Pause, Magazin, Nachladen, Streuung) läuft auf Server und Client. Der *Treffer* läuft nur auf dem Server. Die *Ansicht* (Hände, Mündungsfeuer, Hülsen, Klang) läuft nur beim Spieler.
- Modelle entstehen in Blender im echten Maß. Magazin, Schlitten und Abzug sind eigene Teile, damit das Nachladen glaubwürdig aussieht.
- Wie sich eine Waffe beim Schießen aus der Hüfte bewegt, steht mit den Zahlen aus dem alten Spiel in ihrer Bauart (`anschlag_…` bis `nach`), gerechnet wird in `waffen/hueftschuss.gd`. Beim Zielen wirkt davon nichts.
- Alle Hände haben lose Ärmel (`aermel_rechts`, `aermel_links`): Die Ellbogen bleiben am Körper, die Unterarme folgen den Händen.
- Waffe ansehen: Die Bewegungen stehen als Spuren in `waffen/ansehablaeufe.gd`, `waffen/ansehen.gd` spielt sie ab. Jede neue Waffe braucht dort einen Eintrag. Wirbelt sie um den Finger, bekommt sie mit `offen` in `HAND` eine geöffnete rechte Hand.
- Haltungswechsel im Bild (Ducken, Hinlegen, Rutschen, Neigung der Kamera) rechnet `waffen/haltungsbild.gd`.
- `werkzeuge/waffenbilder.gd` nimmt Bildfolgen der Waffe in der Hand auf, zum Vergleich mit `tools/bewegung-bilder.mjs` im alten Spiel.
- Klänge kommen aus den alten CC0-Aufnahmen, nah und fern getrennt.
- Reihenfolge: AR-556 und P9 in Stufe 2, MPK-9, Model 87, .44 Magnum und SxS 12 in Stufe 7, die übrigen vier und das Messer in den Stufen 7 und 8.

## 8. Bots

Ein Bot ist auf dem Server ein Spieler, dessen Eingaben nicht aus dem Netz kommen, sondern aus einem Skript. Er läuft, zielt und schießt nach denselben Regeln und kann nichts, was ein Mensch nicht kann.

1. **Wahrnehmen:** Sichtlinie, Blickwinkel, Gehör, Reaktionszeit. Die Sicht wird verteilt über mehrere Takte geprüft, damit der Server nicht stockt.
2. **Entscheiden:** angreifen, Deckung suchen, zurückziehen, Ziel des Modus verfolgen. Die Persönlichkeit gewichtet das.
3. **Handeln:** Weg über die Navigation, mit begrenztem Tempo drehen, mit Fehlwinkel zielen, abdrücken.

In `spiel/bots/`: `botsinne.gd` nimmt wahr, `bottaktik.gd` entscheidet im Gefecht, `botdeckung.gd` findet Deckung mit Sichtstrahlen auf dem Wegenetz, `botweg.gd` führt, `bot.gd` macht daraus Eingaben. Neue Karten brauchen für die Deckung keine Angaben. Die drei Charaktere stürmisch, taktisch und vorsichtig stehen in `spiel/regeln/bots/`. Zehn Teilnehmer sind dort das Maß. Für das Battle Royale sind 100 das Ziel. Wir messen vor dem Battle Royale, wie viele Bots ein normaler Rechner trägt. In einem Probelauf brauchten 90 bewegte Körper auf leerer Fläche etwa 1,7 ms je Takt, das Denken und die Sichtprüfung kommen noch dazu. Auf dem Calvarienberg brauchen zehn Bots mit allem etwa 2 ms je Takt.

Für die Fehlersuche spielt `tests/botrunde.tscn` eine Runde nur mit Bots im Zeitraffer und meldet, wer wo hängen bleibt.

## 9. Tests, Bau und Release

- Tests laufen ohne Zusatzpaket: `godot --headless --path spiel -s res://tests/lauf.gd`. Schlägt einer fehl, endet der Aufruf mit einem Fehler und der Bau stoppt.
- Zu jeder Änderung gehört ein Test. Werte werden gegen die Zahlen aus `SPIELREGELN.md` geprüft, zum Beispiel: AR-556 schaltet mit fünf Körpertreffern aus, der Sprung ist 1,09 m hoch.
- Für das Netzwerk startet der Test einen Server und einen Client als eigene Prozesse, auch mit künstlicher Verzögerung und Paketverlust.
- Zu jeder Änderung gehört ein Eintrag in `NEUIGKEITEN.md`, auf Deutsch und aus Sicht der Spieler, mit Art und möglichst einem Bild. Er erscheint auch im Hauptmenü.
- Jeder Merge auf `main` baut die Windows-Exe und veröffentlicht sie als Release. Das Spiel aktualisiert sich beim Start selbst und startet ohne Internet einfach die vorhandene Version.

## 10. Fahrplan

Die ausführliche Fassung für Spieler steht in der [Roadmap](https://claude.ai/artifact/V14n5DEVAnmDNH28jWffXz). Stufe 3 ist dort Update 1.

| Stufe | Inhalt | Fertig, wenn |
|---|---|---|
| 1 | Grundprojekt, Testkarte, Exe, Selbst-Update | erledigt |
| 2 | Bewegung, Kamera, AR-556, P9, Testhalle | erledigt |
| 3 | Netzwerk mit Vorhersage und Zurückspulen, Figuren, Leben, Beitreten | erledigt, `tests/test_zu_zweit.gd` prüft es bei 100 ms Verzögerung |
| 4 | Hauptmenü und Lobby als Lager, angelehnt an das alte Spiel | erledigt, `tests/test_menue.gd` und `test_lobby.gd` gehen den Weg ab |
| 5 | Calvarienberg, Team-Deathmatch 5 gegen 5, einfache Bots | erledigt, `tests/test_bots.gd` spielt eine ganze Runde im Zeitraffer |
| 6 | kluge Bots, Rundenanzeige, Auswertung, Zuschauen | erledigt |
| 7 | MPK-9, Model 87, .44 Magnum, SxS 12, Messer, Deathmatch | erledigt |
| 8 | BR-7, LMG-249, AWR .300, XM-E1 und Shop | erledigt, Gungame ruht |
| 9 | Waffen wie in WW1: Schussverhalten, Handhaltung, Durchschuss durch Holztüren, Waffe ansehen | jede Waffe im direkten Vergleich mindestens so gut ist wie in WW1 |
| 10 | Bild und Leistung: Messung auf echtem Windows, Grafikstufen, Bildratenanzeige, Licht und Texturen | das Spiel auf Torbens PC schneller läuft als WW1 und besser aussieht |
| 11 | Patch Notes im Menü, Tastenbelegung, Lautstärke je Gruppe, Tastenhinweise, Geräusch-Anzeige | erledigt, es fehlen nur 3D-Raumklang für Kopfhörer (kann Godot nicht von Haus aus) und die Erzählerstimme |
| 12 | Killcam, Markierungen, Chat, Serie, Siegerszene | eine Runde Team-Deathmatch so vollständig ist wie in WW1 |
| 13 | Stufen, Statistiken, Reisepass, Werkbank mit Aufsätzen | es sich lohnt, noch eine Runde zu spielen |
| 14 | zweite Karte nach Rückfrage, Reisekarte, Abstimmung | die Karte im Bildvergleich dem Original entspricht |
| 15 | Waffen-Skins, Siegpunkte, Shop, Kisten, tägliche Aufgaben | man einen Skin verdienen, anlegen und bei Freunden sehen kann |
| 16 | Outfits, Emotes, Siegesposen | jedes Outfit zu allen Bewegungen passt und Gegner erkennbar bleiben |
| 17 | Clans mit Konten, braucht einen dauerhaften Server | ein Clan den Neustart des Servers übersteht |
| 18 | Browser-Version, zuerst als Versuch: dort gibt es nur den Renderer „Compatibility“ und kein ENet über UDP | Browser und Exe zusammen in einer Runde spielen |
| ruht | Sprengsatz, Gungame, Capture the Flag, King of the Hill, Herrschaft, Marken sammeln, Geldraub, Zombies, Surf, Battle Royale | Torben nimmt sie einzeln wieder auf |

**Keine neuen Spielmodi:** Das hat Torben am 26.12.2026 festgelegt. Vorarbeiten dafür, etwa Preise im Shop und Bombenplätze, bleiben erhalten.

**Durchschuss:** `Trefferrechnung.verfolge()` führt eine Kugel durch Türen aus Holz (Gruppe `tuer`, Meta `stoff`), wenn die Waffe `durchschlag` hat. Ein- und Austritt stehen in `loecher`. Für fremde Schüsse rechnet der Client die Löcher selbst nach, in der Nachricht stehen sie nicht.

**Hauptmenü und Lobby:** Vorlage ist das Lager aus Version 3.0 (`src/ui/basislager.js`, `lagerKamera.js`, `spielarten.js`, `lobby.js`). Die Figur steht in der Mitte, dahinter das Portal mit dem Bild der gewählten Karte. Zu jedem Reiter fährt die Kamera an einen Ort: Spielen (Portal), Ausrüstung (Werkbank), Karriere (Tisch am Feuer). Der Shop liegt als Fenster darüber und lässt sich mit B auch in der Runde öffnen. Freunde stehen mit im Lager. Der Rundenstart führt durch das Portal, das zugleich Ladebildschirm ist.

**Anzeige in der Runde:** Vorlage ist `src/ui/hud.js`, `hud.css` und `modusHud.js` aus Version 3.0. Jeder Teil hat in `oberflaeche/` eine eigene Datei: `lebensanzeige`, `waffenanzeige`, `ladeanzeige`, `rundenstand`, `abschussliste`, `punktetabelle`, `kompass` und `minikarte`. Schriften und Farben kommen aus `anzeigestil.gd`, die Umrisse der Waffen aus `waffensymbole.gd`. `anzeige.gd` setzt sie nur zusammen. Rundenstand und Tabelle lesen Teams und Ziel aus der Spielart, neue Spielarten brauchen dort nichts.

**Einstellungen und Tasten:** Vorlage sind `src/ui/steuerung.js`, `audioSettings.js`, `anzeige.js` und `src/game/tasten.js`. Die Werte stehen in `kern/einstellungen.gd`, die Bereiche in `oberflaeche/einstellungen/`, gemeinsam für Lager und Pause. Eine neue Einstellung braucht einen Eintrag in `NAMEN` und eine Zeile in ihrem Bereich. Eine neue Taste bekommt ihre Vorgabe in `project.godot` und ihren Namen in `kern/tastenbelegung.gd`. Texte nennen Tasten nie fest, sondern mit `Tastenbelegung.name_von()`. Neue Klänge gehören in eine der Gruppen aus `kern/klang.gd`. Was andere hören lassen, meldet `runde.gd` zusätzlich der `geraeuschanzeige`.

**Grafik und Leistung:** Vorlage sind `src/render/grafikWerte.js`, `src/ui/grafikSettings.js` und `fps.js`. Alle Stufen stehen in `kern/grafik.gd`. Sonne und Umgebung einer neuen Karte stellt es von selbst ein. „Auto“ entscheidet in `kern/bildautomatik.gd` und kann anders als früher auch wieder höher gehen. Abweichungen vom alten Spiel: Die Schattenkarte ist größer, weil sie hier vier statt zwei Abschnitte hat. „Niedrig“ hat schnelle Kantenglättung, weil sie fast nichts kostet. Von den 35 Einzelwerten fehlen Bildfarben und Kamera-Effekte.

Was ein Bild kostet, misst `tests/leistung.tscn` (Aufruf steht oben in `leistung.gd`). Calvarienberg auf „Hoch“, drei Stellen, 640 × 360, vorher und nachher:

| | Zeichenaufrufe | davon Schatten | Dreiecke |
|---|---|---|---|
| vorher (Schatten bis 130 m, Gras bis 60 m) | 2083 | 1034 | 2,4 Mio. |
| nachher (Schatten bis 170 m, Gras bis 96 m) | 1342 | 397 | 1,9 Mio. |

Dafür sorgen: ein gemeinsames Schattennetz je Bauteil (`karten/nachbereiten.gd`, entsteht beim Import), Gras in sechs statt drei Stufen und nur dort, wo etwas wächst (`karten/gras.gd`), größere Gegenden für Pflanzen. Die Bildrate auf einem echten PC ist noch nicht gemessen.

**Neue Karte im Menü:** in `karten/kartenliste.gd` eintragen und ein Bild `bild.jpg` (1280 × 720) in ihren Ordner legen. Ab zwei Karten erscheinen die Pfeile zum Blättern von selbst.

## 11. Was Version 3.0 des alten Spiels anders macht

Version 3.0 ist seit dem 26.12.2026 im alten Spiel veröffentlicht. `SPIELREGELN.md` entstand kurz davor aus dem Stand `a295fc4`.

**Gleich geblieben** sind die Werte für Bewegung, Kamera, Waffen, Messer, Kaufpreise, Zone, Gadgets, Fahrzeuge und Zombies. `SPIELREGELN.md` gilt dafür also unverändert.

| Neu in 3.0 | Umgang im Neubau |
|---|---|
| Feste Teilnehmerzahl: 5 gegen 5, ohne Teams zehn, Battle Royale 100, Bots füllen auf | 5 gegen 5 und zehn übernehmen wir gleich. Die 100 sind das Ziel, vor dem Battle Royale wird gemessen, was ein PC schafft |
| Westen und Helme in drei Stufen, Reparatursatz | mit dem Battle Royale, ruht |
| Zwölf Waffenaufsätze, nie mehr Schaden | Stufe 13, denn über die Werkbank gelten sie auch im Team-Deathmatch. Das Waffenmodell bekommt dafür feste Ansatzpunkte |
| Inventarfenster, Aufträge, Händler, Rückkehrportal, Lieferungen, mehr Truhen | mit dem Battle Royale, ruht |
| Basislager-Menü | erledigt in Stufe 4 |
| Rundenauswertung | erledigt in Stufe 6. Der Server zählt mit (`server/rundenwerte.gd`), Rekorde liegen beim Spieler (`kern/rekorde.gd`) |
| Reisepass | Stufe 13 |
| Reisekarte, Kartenabstimmung | Stufe 14 |
| Musik | im Lager, am Portal und zum Rundenende seit Stufe 4. Eine Karte bekommt ihr eigenes Stück, sobald `assets/musik/welt_<id>.ogg` da ist |
| Waffen-Skins | Stufe 15 |
| Erzähler | wird nicht übernommen |
