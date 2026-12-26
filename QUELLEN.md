# Quellen und Lizenzen

Alles, was nicht für dieses Spiel selbst gemacht wurde, steht hier mit Herkunft und Lizenz.
Neues Material kommt erst ins Spiel, wenn es hier eingetragen ist.
Klänge kommen nur aus dem alten Weltenwanderer.

| Was | Herkunft | Lizenz |
|---|---|---|
| Godot Engine 4.7.2 (steckt in der Exe) | https://godotengine.org | MIT, Text unten. Mitgelieferte Bibliotheken: https://github.com/godotengine/godot/blob/4.7.2-stable/COPYRIGHT.txt |
| Symbol `spiel/icon.svg` | selbst gemacht | gehört zum Projekt |
| Bodenraster `spiel/karten/testkarte/boden.gdshader` | selbst gemacht | gehört zum Projekt |
| Schüsse `spiel/assets/klaenge/<Waffe>_*.wav` | altes Weltenwanderer, Ordner `klaenge/`, umgewandelt mit `werkzeuge/alte_klaenge.py`. Aufnahmen aus [The Free Firearm Sound Library](https://opengameart.org/content/the-free-firearm-sound-library) von Ben Jaszczak, Brian Nelson, Kevin Heras und Matthew Nanney | CC0 1.0 |
| Eigene Treffer `spiel/assets/klaenge/treffer_*.wav` | Sammlungen von [rubberduck](https://opengameart.org/users/rubberduck): [100 CC0 metal and wood SFX](https://opengameart.org/content/100-cc0-metal-and-wood-sfx), [75 CC0 breaking / falling / hit SFX](https://opengameart.org/content/75-cc0-breaking-falling-hit-sfx), [100 CC0 SFX](https://opengameart.org/content/100-cc0-sfx), [100 CC0 SFX #2](https://opengameart.org/content/100-cc0-sfx-2), gemischt für das alte Weltenwanderer, umgewandelt mit `werkzeuge/alte_klaenge.py` | CC0 1.0 |
| Schritte, Landung, Schaden, Stahl- und Klappscheiben (`schritt_*`, `landung`, `schaden_*`, `stahl`, `klapp_*`) und Nachladen (`laden_*`), Waffe ansehen (`ansehen_*`), Schuss des Energiegewehrs (`sternbrecher_*`) in `spiel/assets/klaenge` | nachgerechnet mit `werkzeuge/alte_klaenge.py` und `werkzeuge/ladeklaenge_erzeugen.py`, Zahlen und Rechenweg aus dem alten Weltenwanderer (`src/game/sound.js`, `schadenklang.js`, `schiessstand.js`) | MIT |
| Schriften `spiel/assets/schriften` | [Barlow Condensed](https://github.com/jpt/barlow) von Jeremy Tribby und [Archivo](https://github.com/Omnibus-Type/Archivo) von Omnibus-Type, übernommen aus dem alten Weltenwanderer | SIL OFL 1.1, Texte liegen daneben |
| Zeichen und Symbole in `spiel/oberflaeche/symbole.gd` | altes Weltenwanderer, `src/ui/logo.js` und `symbole.js` | MIT |
| Umrisse der Waffen in `spiel/oberflaeche/waffensymbole.gd` | altes Weltenwanderer, `src/ui/waffenSymbole.js` | MIT |
| Lager `spiel/lager` | selbst gebaut mit `modelle/skripte/lager.py`, Aufbau und Kamerafahrt nach dem Basislager im alten Weltenwanderer | gehört zum Projekt, Aufbau MIT |
| Boden und Laub im Lager `spiel/assets/texturen` (`erde_*`, `gras_*`, `laub.png`) | altes Weltenwanderer, Ordner `texturen/` | MIT |
| Karte Calvarienberg `spiel/karten/calvarienberg` | altes Weltenwanderer, Stand `5257757`: Maße, Grundrisse, Möbel, Pflanzen, Farben und Himmel, ausgelesen mit `werkzeuge/alte_karte/`, neu gebaut mit `modelle/skripte/calvarienberg*.py` | MIT, Copyright (c) 2026 Kai, Text unten |
| Luftbild `spiel/karten/calvarienberg/luftbild.webp` | altes Weltenwanderer, gezeichnet mit dessen `src/game/kartenbild.js` über `werkzeuge/alte_karte/luftbild.mjs` | MIT |
| Lage und Umriss des Klosters | Kartendaten © [OpenStreetMap-Mitwirkende](https://www.openstreetmap.org/copyright), [Overture Maps Foundation](https://overturemaps.org). Steht auch im Spiel bei der Karte | ODbL 1.0 |
| Oberflächen `spiel/assets/texturen/kacheln` | altes Weltenwanderer, Ordner `texturen/` | MIT |
| Türen `spiel/assets/klaenge/tuer_*.mp3` | altes Weltenwanderer, `klaenge/tuer_holz_*`, geschnitten aus [GOLD TAPE: 31 Doors](https://archive.org/details/GOLD_TAPE_31_Doors) (USC School of Cinematic Arts) und [SSE Library: DOORS](https://archive.org/details/SSE_Library_DOORS) (Sunset Editorial) | CC0 1.0 |
| Namen der Bots in `spiel/bots/bot.gd` | altes Weltenwanderer, `src/net/botNamen.js` | MIT |
| Musik `spiel/assets/musik` | altes Weltenwanderer, `klaenge/musik/`, umgewandelt mit `werkzeuge/musik_umwandeln.py`. Melodie aus „Der Wanderer“, D 489, von Franz Schubert (gemeinfrei), eigene Bearbeitung ohne fremde Aufnahme, Instrumente aus dem SoundFont MuseScore_General | MIT, Texte unten |
| Klicks der Knöpfe `spiel/assets/klaenge/knopf*.wav` | erzeugt mit `werkzeuge/bedienklaenge_erzeugen.py`, Werte aus dem alten Weltenwanderer | gehört zum Projekt, Werte MIT |
| Messer `spiel/assets/klaenge/messer_*.wav` | altes Weltenwanderer, `Sound.messer` in `src/game/sound.js`. Dort rechnet das Spiel sie beim Abspielen, hier `werkzeuge/messerklaenge_erzeugen.py` mit denselben Werten | MIT, Copyright (c) 2026 Kai, Text unten |
| Mündungsfeuer, Rauch, Einschüsse in `spiel/assets/texturen` | selbst erzeugt mit `werkzeuge/wirkungsbilder_erzeugen.py` | gehört zum Projekt |
| Oberflächen `modelle/texturen/` (Beton, Holz, Metall, Putz, Polymer, Fels, Stein, Rinde, Stoff, Leder), stecken auch in den Modellen | altes Weltenwanderer, https://github.com/DerSigi/weltenwanderer-spiel, Ordner `texturen/`, umgewandelt mit `werkzeuge/texturen_umwandeln.py` | MIT, Copyright (c) 2026 Kai, Text unten |
| Spielfigur und ihre Hände `spiel/assets/modelle/figur` | selbst gebaut mit `modelle/skripte/figur.py` und `haende.py`, Kopfform nach dem alten Weltenwanderer | gehört zum Projekt, Kopfform MIT |
| Bilder im Shop `spiel/assets/shop` | aufgenommen von den eigenen Modellen mit `werkzeuge/shopbilder.gd`, Aufbau des Fensters nach `src/ui/shop.js` im alten Weltenwanderer | gehört zum Projekt, Aufbau MIT |
| Waffen, Hände, Testhalle, Zielscheiben (`.glb`) | selbst gebaut mit den Blender-Skripten in `modelle/skripte`, Maße der Waffen aus dem alten Weltenwanderer | gehört zum Projekt, Maße MIT |

## Altes Weltenwanderer

Copyright (c) 2026 Kai. Es gilt derselbe MIT-Lizenztext wie unten bei der Godot Engine.

## MuseScore_General (Instrumente der Musik)

Adaptation for MuseScore_General Copyright © 2018-2021 S. Christian Collins ·
Fluid (R3) Mono GM: Copyright © 2014-2017 Michael Cowgill, Temple Blocks Copyright © 2002 Ethan Winer, Drumline Cymbals Copyright © 2016 Michael Schorsch ·
Fluid (R3) GM: Copyright © 2000-2002, 2008 Frank Wen

Es gilt derselbe MIT-Lizenztext wie unten bei der Godot Engine.

## Godot Engine

Copyright (c) 2014-present Godot Engine contributors (see AUTHORS.md).
Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur.

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
