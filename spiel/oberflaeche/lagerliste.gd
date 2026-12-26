class_name Lagerliste
extends PanelContainer
## Wer im Lager ist und wie Freunde dazukommen. Nur zu sehen, wenn man verbunden ist.

const GRUEN: Color = Color(0.62, 0.92, 0.6)

var _gezeigt: Array = []


## Neu gezeichnet wird nur bei einer Änderung, sonst verlöre der Knopf "Kopieren" jede Sekunde seinen Zustand.
func zeige() -> void:
	(%Anzahl as Label).text = "Im Lager: %d" % Sitzung.leute.size() if Sitzung.leute.size() > 1 else "Dein Lager"
	for kind: Node in %Leute.get_children():
		kind.free()
	for t: Array in Sitzung.leute:
		%Leute.add_child(_zeile(t))
	var sieger: Array = Sitzung.zeile_von(Sitzung.raum.get("sieger", 0))
	(%Letzte as Label).visible = not sieger.is_empty() and Sitzung.phase() == Spielserver.Phase.LAGER
	if (%Letzte as Label).visible:
		(%Letzte as Label).text = "Letzte Runde: " + Anzeige.ergebnis(sieger[Teilnehmer.Spalte.NR], Sitzung.nr, sieger[Teilnehmer.Spalte.NAME])
	var einladungen: Array = Sitzung.einladungen()
	(%Einladung as Control).visible = Sitzung.ist_gastgeber
	if einladungen == _gezeigt and %Adressen.get_child_count() == einladungen.size():
		return
	_gezeigt = einladungen
	for kind: Node in %Adressen.get_children():
		kind.free()
	(%Erklaerung as Label).text = "Schick ihnen eine Adresse. Heimnetz gilt am selben Router, Tailscale von überall." if not einladungen.is_empty() else "Dieser PC ist gerade mit keinem Netz verbunden."
	for eintrag: Array in einladungen:
		%Adressen.add_child(_adresse(eintrag[0], eintrag[1]))


## Was hinter dem Namen steht.
static func status(t: Array, anfuehrer: int) -> String:
	if t[Teilnehmer.Spalte.DRIN]:
		return "in der Runde"
	if t[Teilnehmer.Spalte.NR] == anfuehrer:
		return "wählt und startet"
	return "bereit" if t[Teilnehmer.Spalte.BEREIT] else "noch nicht bereit"


func _zeile(t: Array) -> Control:
	var zeile: HBoxContainer = HBoxContainer.new()
	var name_feld: Label = Label.new()
	name_feld.text = t[Teilnehmer.Spalte.NAME]
	name_feld.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_feld.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var stand: Label = Label.new()
	stand.theme_type_variation = &"Leise"
	stand.text = status(t, Sitzung.raum.get("anfuehrer", 0))
	if t[Teilnehmer.Spalte.BEREIT]:
		stand.modulate = GRUEN
	zeile.add_child(name_feld)
	zeile.add_child(stand)
	return zeile


func _adresse(netz: String, text: String) -> Control:
	var zeile: HBoxContainer = HBoxContainer.new()
	var angabe: Label = Label.new()
	angabe.text = "%s\n%s" % [netz, text]
	angabe.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var knopf: Button = Button.new()
	knopf.text = "Kopieren"
	knopf.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	knopf.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(text)
		knopf.text = "Kopiert")
	zeile.add_child(angabe)
	zeile.add_child(knopf)
	return zeile
