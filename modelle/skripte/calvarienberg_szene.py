"""Schreibt spiel/karten/calvarienberg/calvarienberg.tscn: Licht, Modelle, Türen, Startplätze und Punkte der Karte.

Aufruf:  python3 modelle/skripte/calvarienberg_szene.py <Ordner aus auslesen.mjs>
Orte und Blickrichtungen kommen aus src/world/extra-maps/calvarienberg.mjs. Der Rest der Szene steht hier.
Danach einmal spiel/werkzeug/wege_backen.gd laufen lassen, wenn sich die Kollision geändert hat.
"""
import math
import pathlib
import sys

from alte_karte import AlteKarte

ZIEL = pathlib.Path(__file__).resolve().parents[2] / "spiel" / "karten" / "calvarienberg"
KOPF = """[gd_scene format=3]

[ext_resource type="Script" path="res://karten/calvarienberg/calvarienberg.gd" id="karte"]
[ext_resource type="PackedScene" path="res://karten/calvarienberg/haus.glb" id="haus"]
[ext_resource type="PackedScene" path="res://karten/calvarienberg/dinge.glb" id="dinge"]
[ext_resource type="PackedScene" path="res://karten/calvarienberg/gelaende.glb" id="gelaende"]
[ext_resource type="PackedScene" path="res://karten/calvarienberg/kollision.glb" id="kollision"]
[ext_resource type="PackedScene" path="res://karten/tuer.tscn" id="tuer"]
[ext_resource type="Texture2D" path="res://karten/calvarienberg/luftbild.webp" id="luftbild"]
[ext_resource type="Script" path="res://karten/pflanzen.gd" id="pflanzen"]
[ext_resource type="PackedScene" path="res://karten/calvarienberg/pflanzen.glb" id="pflanzenmodelle"]
[ext_resource type="Resource" path="res://karten/calvarienberg/pflanzen_orte.tres" id="pflanzenorte"]
[ext_resource type="Script" path="res://karten/gras.gd" id="gras"]
[ext_resource type="Material" path="res://karten/calvarienberg/stoffe/gras.tres" id="halme"]
[ext_resource type="Material" path="res://karten/calvarienberg/stoffe/wasser.tres" id="wasser"]
[ext_resource type="Shader" path="res://karten/calvarienberg/stoffe/himmel.gdshader" id="himmel"]
[ext_resource type="Texture2D" path="res://karten/calvarienberg/himmel.webp" id="rundbild"]
[ext_resource type="NavigationMesh" path="res://karten/calvarienberg/wege.res" id="wege"]

[sub_resource type="ShaderMaterial" id="himmelstoff"]
shader = ExtResource("himmel")
shader_parameter/rundbild = ExtResource("rundbild")

[sub_resource type="Sky" id="himmelsbild"]
sky_material = SubResource("himmelstoff")
radiance_size = 3

[sub_resource type="Environment" id="umgebung"]
background_mode = 2
sky = SubResource("himmelsbild")
ambient_light_source = 2
ambient_light_color = Color(0.7, 0.75, 0.85, 1)
ambient_light_energy = 0.6
reflected_light_source = 2
tonemap_mode = 3
tonemap_exposure = 0.94
ssao_enabled = true
ssao_radius = 0.9
ssao_intensity = 1.8
glow_enabled = true
glow_intensity = 0.4
glow_bloom = 0.02
glow_hdr_threshold = 1.6
fog_enabled = true
fog_light_color = Color(0.78, 0.76, 0.7, 1)
fog_light_energy = 0.75
fog_sun_scatter = 0.25
fog_density = 0.0016
fog_aerial_perspective = 0.5
fog_sky_affect = 0.0
adjustment_enabled = true
adjustment_contrast = 1.02
adjustment_saturation = 0.88

[sub_resource type="PlaneMesh" id="flaeche"]
size = Vector2(44, 400)
material = ExtResource("wasser")

[node name="Calvarienberg" type="Node3D"]
script = ExtResource("karte")
grenze = 66.0
hoechstens = 17.9
luftbild = ExtResource("luftbild")
luftbild_breite = 400.0
ortsnamen = Dictionary[String, Vector2]({"Klosterkirche": Vector2(-14, 26), "Kreuzgang": Vector2(1.5, -2), "Refektorium": Vector2(-23, -23), "Bibliotheksturm": Vector2(26, -26), "Kreuzweg": Vector2(21, -48), "Weinberg": Vector2(0, 57), "Ahrufer": Vector2(-54, 0)})

[node name="Umgebung" type="WorldEnvironment" parent="."]
environment = SubResource("umgebung")

"""


def lage(x, y, z, w=0.0):
    c, s = math.cos(w), math.sin(w)
    return "Transform3D(" + ", ".join(f"{v:.6g}" for v in (c, 0, s, 0, 1, 0, -s, 0, c, x, y, z)) + ")"


def marken(eltern, gruppe, liste):
    aus = f'[node name="{gruppe}" type="Node3D" parent="{eltern}"]\n\n'
    for i, p in enumerate(liste):
        aus += f'[node name="{gruppe}{i + 1}" type="Marker3D" parent="{gruppe if eltern == "." else eltern + "/" + gruppe}"]\ntransform = {lage(p[0], p[1] + 0.03, p[2], p[3] + math.pi if len(p) > 3 else 0)}\n\n'
    return aus


if __name__ == "__main__":
    k = AlteKarte(sys.argv[1])
    t = KOPF
    # Sonne: scheint aus Richtung k.sonne
    x, y, z = k.sonne
    gier, nick = math.atan2(x, z), -math.asin(y)
    cg, sg, cn, sn = math.cos(gier), math.sin(gier), math.cos(nick), math.sin(nick)
    basis = (cg, sg * sn, sg * cn, 0, cn, -sn, -sg, cg * sn, cg * cn)
    t += f"""[node name="Sonne" type="DirectionalLight3D" parent="."]
transform = Transform3D({", ".join(f"{v:.6g}" for v in basis)}, 0, 40, 0)
light_color = Color(1, 0.851, 0.659, 1)
light_energy = 1.88
light_angular_distance = 0.4
shadow_enabled = true
shadow_bias = 0.04
shadow_normal_bias = 1.2
directional_shadow_split_1 = 0.07
directional_shadow_split_2 = 0.2
directional_shadow_split_3 = 0.45
directional_shadow_blend_splits = true
directional_shadow_max_distance = 130.0

"""
    for n in ("Gelaende", "Haus", "Dinge", "Kollision"):
        t += f'[node name="{n}" parent="." instance=ExtResource("{n.lower()}")]\n\n'
    t += f"""[node name="Ahr" type="MeshInstance3D" parent="."]
transform = {lage(-64, 0, 0)}
cast_shadow = 0
mesh = SubResource("flaeche")

[node name="Pflanzen" type="Node3D" parent="."]
script = ExtResource("pflanzen")
modelle = ExtResource("pflanzenmodelle")
orte = ExtResource("pflanzenorte")

[node name="Gras" type="Node3D" parent="."]
script = ExtResource("gras")
stoff = ExtResource("halme")

[node name="Wege" type="NavigationRegion3D" parent="."]
navigation_mesh = ExtResource("wege")

[node name="Tueren" type="Node3D" parent="."]

"""
    for i, d in enumerate(k.tueren):
        t += f'[node name="Tuer{i + 1}" parent="Tueren" instance=ExtResource("tuer")]\ntransform = {lage(d["x"], d["y"], d["z"], d["ry"])}\nbreite = {d["b"]}\nhoehe = {d["h"]}\nfluegel = {d["fluegel"]}\n\n'
    s = k.arena["spawns"]
    t += marken(".", "Startplaetze", s["frei"]) + marken(".", "Team1", s["1"]) + marken(".", "Team2", s["2"])
    t += marken(".", "Orte", [p[:3] for p in k.arena["huegel"] + k.arena["punkte"][1:2]] + [s["frei"][i][:3] for i in range(15, 35)])
    (ZIEL / "calvarienberg.tscn").write_text(t)
