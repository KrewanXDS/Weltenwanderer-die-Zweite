class_name Pflanzenorte
extends Resource
## Wo auf einer Karte welche Pflanze steht. Je Pflanze fünf Zahlen: Ort (3), Drehung, Größe.

@export var orte: Dictionary[String, PackedFloat32Array]
