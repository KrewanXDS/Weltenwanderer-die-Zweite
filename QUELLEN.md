# Quellen und Lizenzen

Alles, was nicht für dieses Spiel selbst gemacht wurde, steht hier mit Herkunft und Lizenz.
Neues Material kommt erst ins Spiel, wenn es hier eingetragen ist.

| Was | Herkunft | Lizenz |
|---|---|---|
| Godot Engine 4.7.2 (steckt in der Exe) | https://godotengine.org | MIT, Text unten. Mitgelieferte Bibliotheken: https://github.com/godotengine/godot/blob/4.7.2-stable/COPYRIGHT.txt |
| Symbol `spiel/icon.svg` | selbst gemacht | gehört zum Projekt |
| Bodenraster `spiel/karten/testkarte/boden.gdshader` | selbst gemacht | gehört zum Projekt |
| Schüsse `spiel/assets/klaenge/grenzer_*.wav` (AR-15) `stechling_*.wav` (Walther PPQ), `wespe_*.wav` (Carl Gustav M/45), `flintbuechse_*.wav` (Mossberg), `donnerhahn_*.wav` (Smith & Wesson 642) und `doppelzorn_*.wav` (Winchester Model 12) | [The Free Firearm Sound Library](https://opengameart.org/content/the-free-firearm-sound-library) von Ben Jaszczak, Brian Nelson, Kevin Heras und Matthew Nanney, geschnitten mit `werkzeuge/klaenge_schneiden.py` und `klaenge_nahdistanz.py` | CC0 1.0 |
| Schüsse `dreischlag_*.wav` (Mosin-Nagant), `hornisse_*.wav` (AK-47), `falkenauge_*.wav` (Tikka T3) und der Druck in `sternbrecher_*.wav` (AR-15) | [The Free Firearm Sound Library](https://opengameart.org/content/the-free-firearm-sound-library), geschnitten mit `werkzeuge/klaenge_lange_waffen.py` | CC0 1.0 |
| Eigene Treffer `spiel/assets/klaenge/treffer_*.mp3` | Sammlungen von [rubberduck](https://opengameart.org/users/rubberduck): [100 CC0 metal and wood SFX](https://opengameart.org/content/100-cc0-metal-and-wood-sfx), [75 CC0 breaking / falling / hit SFX](https://opengameart.org/content/75-cc0-breaking-falling-hit-sfx), [100 CC0 SFX](https://opengameart.org/content/100-cc0-sfx), [100 CC0 SFX #2](https://opengameart.org/content/100-cc0-sfx-2), gemischt für das alte Weltenwanderer | CC0 1.0 |
| Übrige Klänge in `spiel/assets/klaenge` | Aufnahmen von Freesound, Liste unter „Klänge von Freesound“, geschnitten und gemischt mit `werkzeuge/klaenge_schneiden.py` | CC0 1.0 |
| Schriften `spiel/assets/schriften` | [Barlow Condensed](https://github.com/jpt/barlow) von Jeremy Tribby und [Archivo](https://github.com/Omnibus-Type/Archivo) von Omnibus-Type, übernommen aus dem alten Weltenwanderer | SIL OFL 1.1, Texte liegen daneben |
| Zeichen und Symbole in `spiel/oberflaeche/symbole.gd` | altes Weltenwanderer, `src/ui/logo.js` und `symbole.js` | MIT |
| Umrisse der Waffen in `spiel/oberflaeche/waffensymbole.gd` | altes Weltenwanderer, `src/ui/waffenSymbole.js` | MIT |
| Lager `spiel/lager` | selbst gebaut mit `modelle/skripte/lager.py`, Aufbau und Kamerafahrt nach dem Basislager im alten Weltenwanderer | gehört zum Projekt, Aufbau MIT |
| Boden und Laub im Lager `spiel/assets/texturen` (`erde_*`, `gras_*`, `laub.png`) | altes Weltenwanderer, Ordner `texturen/` | MIT |
| Karte Calvarienberg `spiel/karten/calvarienberg` | altes Weltenwanderer, Stand `5257757`: Maße, Grundrisse, Möbel, Pflanzen, Farben und Himmel, ausgelesen mit `werkzeuge/alte_karte/`, neu gebaut mit `modelle/skripte/calvarienberg*.py` | MIT, Copyright (c) 2026 Kai, Text unten |
| Lage und Umriss des Klosters | Kartendaten © [OpenStreetMap-Mitwirkende](https://www.openstreetmap.org/copyright), [Overture Maps Foundation](https://overturemaps.org). Steht auch im Spiel bei der Karte | ODbL 1.0 |
| Oberflächen `spiel/assets/texturen/kacheln` | altes Weltenwanderer, Ordner `texturen/` | MIT |
| Türen `spiel/assets/klaenge/tuer_*.mp3` | altes Weltenwanderer, `klaenge/tuer_holz_*`, geschnitten aus [GOLD TAPE: 31 Doors](https://archive.org/details/GOLD_TAPE_31_Doors) (USC School of Cinematic Arts) und [SSE Library: DOORS](https://archive.org/details/SSE_Library_DOORS) (Sunset Editorial) | CC0 1.0 |
| Namen der Bots in `spiel/bots/bot.gd` | altes Weltenwanderer, `src/net/botNamen.js` | MIT |
| Musik `spiel/assets/musik` | altes Weltenwanderer, `klaenge/musik/`, umgewandelt mit `werkzeuge/musik_umwandeln.py`. Melodie aus „Der Wanderer“, D 489, von Franz Schubert (gemeinfrei), eigene Bearbeitung ohne fremde Aufnahme, Instrumente aus dem SoundFont MuseScore_General | MIT, Texte unten |
| Klicks der Knöpfe `spiel/assets/klaenge/knopf*.wav` | erzeugt mit `werkzeuge/bedienklaenge_erzeugen.py`, Werte aus dem alten Weltenwanderer | gehört zum Projekt, Werte MIT |
| Mündungsfeuer, Rauch, Einschüsse in `spiel/assets/texturen` | selbst erzeugt mit `werkzeuge/wirkungsbilder_erzeugen.py` | gehört zum Projekt |
| Oberflächen `modelle/texturen/` (Beton, Holz, Metall, Putz, Polymer, Fels, Stein, Rinde, Stoff, Leder), stecken auch in den Modellen | altes Weltenwanderer, https://github.com/DerSigi/weltenwanderer-spiel, Ordner `texturen/`, umgewandelt mit `werkzeuge/texturen_umwandeln.py` | MIT, Copyright (c) 2026 Kai, Text unten |
| Spielfigur und ihre Hände `spiel/assets/modelle/figur` | selbst gebaut mit `modelle/skripte/figur.py` und `haende.py`, Kopfform nach dem alten Weltenwanderer | gehört zum Projekt, Kopfform MIT |
| Waffen, Hände, Testhalle, Zielscheiben (`.glb`) | selbst gebaut mit den Blender-Skripten in `modelle/skripte`, Maße der Waffen aus dem alten Weltenwanderer | gehört zum Projekt, Maße MIT |

## Klänge von Freesound

Alle Aufnahmen stehen unter CC0 1.0 (gemeinfrei). Die Nennung ist freiwillig.

| Klang im Spiel | Aufnahme | Von |
|---|---|---|
| `magazin_*_gewehr`, `schlitten_gewehr` (AR-15), Mechanik der Klappscheiben | [AR15 Various Sounds](https://freesound.org/s/263513/) | wadaltmon |
| `magazin_*_pistole` (Glock 17) | [Glock17_Magazine](https://freesound.org/s/842729/) | Stoniac |
| `schlitten_pistole` (Glock 17) | [Glock17_Slide](https://freesound.org/s/842731/) | Stoniac |
| `schlitten_pistole` (Sig Sauer P229) | [Sig Sauer P229 Handgun slide rack](https://freesound.org/s/442560/) | nikkolaus |
| `patrone_schrot_*`, `durchladen_schrot` (SPAS-12) | [A SPAS 12 shotgun being loaded with 3 shells and cocked](https://freesound.org/s/882671/) | serøutōnin//deprivəd |
| `auf_schrot`, `zu_schrot` | [Single Barreled Shotgun Loading](https://freesound.org/s/52202/) | sentryx86 |
| `patrone_revolver_*`, `auf_revolver`, `zu_revolver` | [A .22LR Revolver being reloaded individually with bullets](https://freesound.org/s/881371/) | serøutōnin//deprivəd |
| `auf_revolver` | [22lr revolver handling clicking foley](https://freesound.org/s/677159/) | serøutōnin//deprivəd |
| `deckel_*`, `kasten_*`, `durchladen_kasten` (M60) | [An M60 machine gun being fully reloaded with the chain being replaced and top clamped shut](https://freesound.org/s/881369/) | serøutōnin//deprivəd |
| `kammer_auf`, `kammer_zu`, `kammer_repetiert` (Mosin-Nagant) | [Mosin Nagant Bolt (fast).wav](https://freesound.org/s/267895/) | rammbostein |
| `kammer_magazin_*`, `zelle_raus`, `zelle_rein` | [AR15 Various Sounds](https://freesound.org/s/263513/) | wadaltmon |
| `zelle_raus`, `zelle_rein` | [Camera SD Card and Battery Inserting and Removing](https://freesound.org/s/840869/) | justamudkip |
| `sternbrecher_*`, `zelle_laedt` | [Civilian Stun Gun 1/2 second zap](https://freesound.org/s/265247/) | AnthonyChan0 |
| `sternbrecher_*`, `zelle_laedt` | [Electrical Discharge of the Capacitor of the Amplifier when Turned Off](https://freesound.org/s/831913/) | bassimat |
| `leer` | [Glock 17 Trigger Pull](https://freesound.org/s/842748/) | qubodup |
| `leer` | [A rifle being dry fired once](https://freesound.org/s/725402/) | serøutōnin//deprivəd |
| `waffe_ziehen` | [A rifle being moved around and handled w/ magazine removals](https://freesound.org/s/725403/) | serøutōnin//deprivəd |
| `beton_*` | [ROCKImpt_Brick25](https://freesound.org/s/702860/) | InMotionAudio |
| `beton_*` | [Concrete Hit 2](https://freesound.org/s/321478/) | dslrguide |
| `beton_*` | [Bullet impact ground (subsonic) SFX](https://freesound.org/s/789388/) | modusmogulus |
| `stahl_*`, `klapp_faellt` | [S31-15 Shooting gallery; hitting metal targets](https://freesound.org/s/675951/) | craigsmith |
| `stahl_*`, `klapp_*` | [Metal Plate Hit 5](https://freesound.org/s/784156/) | loganzsound |
| `klapp_faellt` | [Hard steel chain plate drop](https://freesound.org/s/167917/) | ani_music |
| `papier_*` | [Paper impacts indoor](https://freesound.org/s/855035/) | pushkin |
| `papier_*`, `koerper_*` | [Paper-covered Cardboard Impacts](https://freesound.org/s/625306/) | HECKFRICKER |
| `koerper_*` | [Three Flesh Impacts](https://freesound.org/s/344409/) | jawbutch |
| `schritt_*`, `landung_*` | [Concrete Footsteps](https://freesound.org/s/465299/) | SoftDistortionFX |
| `schritt_*` | [footsteps on surfaced road in boots](https://freesound.org/s/456428/) | Frigus_XIII |
| `landung_*` | [Footsteps_Mountain_Boots_Rock_Jump_Sequence_Mono](https://freesound.org/s/558477/) | Nox_Sound |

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
