class_name Startargumente
extends RefCounted
## Liest die Argumente hinter "--", zum Beispiel: Weltenwanderer.exe -- --server


static func hat(name: String) -> bool:
	return OS.get_cmdline_user_args().has(name)


## Wert von "--name=wert", leer wenn das Argument fehlt.
static func wert(name: String) -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(name + "="):
			return argument.substr(name.length() + 1)
	return ""
