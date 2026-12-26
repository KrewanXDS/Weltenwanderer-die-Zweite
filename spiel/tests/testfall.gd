class_name Testfall
extends Node
## Grundlage aller Tests. Jede Methode, die mit "test_" beginnt, ist ein Test.

var fehler: PackedStringArray = []


func pruefe(bedingung: bool, text: String) -> void:
	if not bedingung:
		fehler.append(text)
