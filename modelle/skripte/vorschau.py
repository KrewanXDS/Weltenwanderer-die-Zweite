"""Vorschaubild eines .glb mit Cycles.  python3 vorschau.py datei.glb bild.png [Winkel=60] [Höhe=15] [Breite=1000] [Proben=24]"""
import math
import sys

import bpy
from mathutils import Vector

datei, bild, winkel, hoehe, breite, proben = (sys.argv[1:] + ["60", "15", "1000", "24"][len(sys.argv) - 3:])[:6]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=datei)
s = bpy.context.scene
s.render.engine = "CYCLES"
s.cycles.samples = int(proben)
s.cycles.use_denoising = False
P = [o.matrix_world @ Vector(c) for o in s.objects if o.type == "MESH" for c in o.bound_box]
lo, hi = Vector(map(min, zip(*P))), Vector(map(max, zip(*P)))
mitte, r = (lo + hi) / 2, (hi - lo).length / 2
w, h = math.radians(float(winkel)), math.radians(float(hoehe))
kam = bpy.data.objects.new("k", bpy.data.cameras.new("k"))
kam.data.lens = 70
kam.data.clip_start = 0.001
kam.location = mitte + Vector((math.sin(w) * math.cos(h), math.cos(w) * math.cos(h), math.sin(h))) * r * 3.6
kam.rotation_euler = (mitte - kam.location).to_track_quat("-Z", "Y").to_euler()
s.collection.objects.link(kam)
s.camera = kam
for ort, kraft, g in (((2, 1, 3), 60, 2), ((-3, 1, 1.5), 25, 1.5), ((0, -3, 2), 40, 1)):
    l = bpy.data.objects.new("l", bpy.data.lights.new("l", "AREA"))
    l.data.energy = kraft * r * r * 4
    l.data.size = g * r
    l.location = mitte + Vector(ort) * r
    l.rotation_euler = (mitte - l.location).to_track_quat("-Z", "Y").to_euler()
    s.collection.objects.link(l)
s.world = bpy.data.worlds.new("w")
s.world.use_nodes = True
s.world.node_tree.nodes["Background"].inputs[0].default_value = (0.32, 0.34, 0.37, 1)
s.render.resolution_x = int(breite)
s.render.resolution_y = int(int(breite) * 0.6)
s.render.filepath = bild
bpy.ops.render.render(write_still=True)
