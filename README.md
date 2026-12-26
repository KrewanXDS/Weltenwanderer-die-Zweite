# Weltenwanderer – die Zweite

Der Neubau von Weltenwanderer in Godot 4 als Windows-Programm.

**Spielen:** [Weltenwanderer.exe herunterladen](https://github.com/KrewanXDS/Weltenwanderer-die-Zweite/releases/latest/download/Weltenwanderer.exe), in einen eigenen Ordner legen und starten. Updates kommen danach von selbst.
Beim allerersten Start warnt Windows vor einem unbekannten Herausgeber, weil die Datei nicht signiert ist: „Weitere Informationen“, dann „Trotzdem ausführen“.

## Entwickeln

Gebraucht wird Godot 4.7.2 (Standardfassung). Das Projekt liegt in `spiel/`.

```
godot --headless --path spiel --import                      # einmal nach dem Herunterladen
godot --headless --path spiel -s res://tests/lauf.gd         # alle Tests
godot --path spiel                                          # Spiel starten
python3 werkzeuge/bauen.py 0.0.1 bau/a                       # Windows-Exe bauen (braucht die Exportvorlagen)
python werkzeuge/test_update.py bau/a bau/b                  # Update von A auf B testen, nur unter Windows
```

Zum Ausprobieren zu zweit auf einem Rechner: `godot --headless --path spiel -- --server` in einem Fenster und zweimal `godot --path spiel -- --verbinde=127.0.0.1`.

Argumente hinter `--`: `--verbinde=Adresse[:Port]` tritt gleich bei. Für den Server: `--server`, dazu `--port=27420` (UDP), `--karte=testhalle`, `--spielart=duell` und `--dauerhaft`, damit er auch leer weiterläuft. Mit `--sofort` läuft die Runde ohne Lager gleich los. `--abschuesse=5` und `--dauer=120` (Sekunden) ändern das Ende der Runde.

Modelle, Klänge und Einschussbilder entstehen aus Skripten in `modelle/skripte/` (Python 3.13, `pip install bpy==5.3.1`) und `werkzeuge/`. Klänge kommen nur aus dem alten Weltenwanderer, `werkzeuge/alte_klaenge.py` wandelt sie um. Die Ergebnisse sind eingecheckt, zum Spielen und Bauen braucht man die Skripte nicht.

## Release und Updates

- Jeder Merge auf `main` baut die Exe, testet das Update damit unter Windows und veröffentlicht sie als Release `v0.1.<Laufnummer>` (`.github/workflows/bau.yml`).
- Der oberste Abschnitt aus `NEUIGKEITEN.md` wird zum Text des Releases. Alle Abschnitte stehen im Hauptmenü unter Neuigkeiten, Version und Uhrzeit ergänzt `werkzeuge/bauen.py` aus den Releases.
- Bilder dazu: 800 × 450 als WebP in `spiel/assets/neuigkeiten/`, zum Beispiel mit `ffmpeg -i bild.png -vf "scale=800:450:force_original_aspect_ratio=increase,crop=800:450" -quality 80 name.webp`. In `NEUIGKEITEN.md` steht der Name unter der Überschrift: `<!-- Art: Neu · Bild: name -->`.
- Das Spiel liest beim Start `version.json` aus dem neuesten Release, vergleicht Größe und SHA-256 der neuen Exe, tauscht sie gegen die laufende aus und startet neu (`spiel/aktualisierung/aktualisierer.gd`). Klappt etwas nicht, läuft die vorhandene Version weiter.
- Stände aus dem Editor und eigene Bauten mit Bindestrich in der Version aktualisieren sich nicht.
