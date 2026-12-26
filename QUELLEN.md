# Quellen und Lizenzen

Alles, was nicht für dieses Spiel selbst gemacht wurde, steht hier mit Herkunft und Lizenz.
Neues Material kommt erst ins Spiel, wenn es hier eingetragen ist.

| Was | Herkunft | Lizenz |
|---|---|---|
| Godot Engine 4.7.2 (steckt in der Exe) | https://godotengine.org | MIT, Text unten. Mitgelieferte Bibliotheken: https://github.com/godotengine/godot/blob/4.7.2-stable/COPYRIGHT.txt |
| Symbol `spiel/icon.svg` | selbst gemacht | gehört zum Projekt |
| Bodenraster `spiel/karten/testkarte/boden.gdshader` | selbst gemacht | gehört zum Projekt |
| Schüsse `spiel/assets/klaenge/grenzer_*.mp3` (AR-15) und `stechling_*.mp3` (Walther PPQ) | [The Free Firearm Sound Library](https://opengameart.org/content/the-free-firearm-sound-library) von Ben Jaszczak, Brian Nelson, Kevin Heras und Matthew Nanney, geschnitten für das alte Weltenwanderer | CC0 1.0 |
| Übrige Klänge in `spiel/assets/klaenge` | selbst erzeugt mit `werkzeuge/klaenge_erzeugen.py` | gehört zum Projekt |
| Mündungsfeuer, Rauch, Einschüsse in `spiel/assets/texturen` | selbst erzeugt mit `werkzeuge/wirkungsbilder_erzeugen.py` | gehört zum Projekt |
| Oberflächen `modelle/texturen/` (Beton, Holz, Metall, Putz, Polymer), stecken auch in den Modellen | altes Weltenwanderer, https://github.com/DerSigi/weltenwanderer-spiel, Ordner `texturen/`, umgewandelt mit `werkzeuge/texturen_umwandeln.py` | MIT, Copyright (c) 2026 Kai, Text unten |
| Waffen, Hände, Testhalle, Zielscheiben (`.glb`) | selbst gebaut mit den Blender-Skripten in `modelle/skripte`, Maße der Waffen aus dem alten Weltenwanderer | gehört zum Projekt, Maße MIT |

## Altes Weltenwanderer

Copyright (c) 2026 Kai. Es gilt derselbe MIT-Lizenztext wie unten bei der Godot Engine.

## Godot Engine

Copyright (c) 2014-present Godot Engine contributors (see AUTHORS.md).
Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur.

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
