class_name Schlag
extends Resource
## Zahlen eines Angriffs im Nahkampf aus SPIELREGELN.md, Abschnitt 5. Sie stehen in der Datei der Waffe.

@export var schaden: int
@export var schaden_ruecken: int
## Sekunden bis zum nächsten Angriff
@export var pause: float
## So lange nach dem Ausholen trifft die Klinge.
@export var treffer_nach: float
## Ab dem Auge
@export var reichweite: float
## Strahlen zur Seite in Grad. Der erste, der jemanden trifft, zählt.
@export var faecher: PackedFloat32Array
