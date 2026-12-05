"""Render the cabinet reflection environment for Midnight Dispatch.

Builds the inside of the cabinet and the arcade around it, then renders an
equirectangular HDR panorama from the middle of the playfield. Chrome parts
and the glossy playfield reflect this panorama in game.

    /Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup \
        --python art/source/cabinet_environment.py -- art/cabinet_environment.exr

Blender is Z-up with the backbox toward +Y. Godot reads the panorama with
its center toward the player (Godot +Z, Blender -Y). The lower hemisphere is
black because the game traces those rays to the printed playfield itself.
"""

import math
import sys

import bpy

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
output = args[0] if args else "cabinet_environment.exr"
markers = "--markers" in args
width = 1024

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.samples = 192
scene.cycles.use_denoising = True
scene.render.resolution_x = width
scene.render.resolution_y = width // 2
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "OPEN_EXR"
scene.render.image_settings.color_depth = "16"
scene.render.image_settings.exr_codec = "ZIP"
scene.render.film_transparent = False
scene.view_settings.view_transform = "Standard"
scene.world = bpy.data.worlds.new("Arcade")
scene.world.use_nodes = True
scene.world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.004, 0.005, 0.007, 1)
scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value = 1.0


def material(name, color, strength=0.0, roughness=0.6, metallic=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes["Principled BSDF"]
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metallic
    if strength > 0.0:
        shader.inputs["Emission Color"].default_value = (*color, 1)
        shader.inputs["Emission Strength"].default_value = strength
    return mat


def box(name, center, size, mat):
    bpy.ops.mesh.primitive_cube_add(location=center)
    obj = bpy.context.object
    obj.name = name
    obj.scale = (size[0] / 2, size[1] / 2, size[2] / 2)
    obj.data.materials.append(mat)
    return obj


def tube(name, start, end, radius, mat):
    sx, sy, sz = start
    ex, ey, ez = end
    dx, dy, dz = ex - sx, ey - sy, ez - sz
    length = math.sqrt(dx * dx + dy * dy + dz * dz)
    bpy.ops.mesh.primitive_cylinder_add(radius=radius, depth=length, location=((sx + ex) / 2, (sy + ey) / 2, (sz + ez) / 2))
    obj = bpy.context.object
    obj.name = name
    obj.rotation_euler = (0, math.acos(dz / length), math.atan2(dy, dx))
    obj.data.materials.append(mat)
    return obj


black = material("Black", (0.0, 0.0, 0.0), roughness=1.0)
lacquer = material("Lacquer", (0.018, 0.045, 0.05), roughness=0.35)
side_art = material("Side art", (0.03, 0.09, 0.095), roughness=0.4)
pinstripe = material("Pinstripe", (0.9, 0.6, 0.28), strength=0.35, roughness=0.4)
speaker = material("Speaker panel", (0.012, 0.014, 0.016), roughness=0.55)
led = material("Backbox LED strip", (1.0, 0.9, 0.76), strength=42.0)
backglass = material("Backglass", (1.0, 0.42, 0.2), strength=2.6)
backglass_edge = material("Backglass frame", (0.07, 0.18, 0.2), strength=0.8)
tube_light = material("Ceiling tube", (0.86, 0.93, 1.0), strength=14.0)
neon_teal = material("Neon teal", (0.15, 0.95, 0.8), strength=5.0)
neon_amber = material("Neon amber", (1.0, 0.55, 0.18), strength=4.0)
room = material("Room", (0.03, 0.03, 0.035), roughness=0.9)
person = material("Player", (0.01, 0.01, 0.012), roughness=0.8)

# The wood itself: black here, traced to the real artwork in game.
box("Playfield", (0, 0, -0.01), (8, 8, 0.02), black)
# Cabinet side walls and their pinstripes. The playfield is about 0.51 m by 1.07 m.
for side in (-1, 1):
    box(f"Side {side}", (side * 0.275, 0.0, 0.07), (0.02, 1.1, 0.14), side_art)
    box(f"Stripe {side}", (side * 0.264, 0.0, 0.11), (0.002, 1.1, 0.004), pinstripe)
    box(f"Rail {side}", (side * 0.285, 0.0, 0.145), (0.03, 1.12, 0.012), lacquer)
box("Backboard", (0, 0.545, 0.12), (0.57, 0.02, 0.24), lacquer)
# Speaker panel overhang with the bright strip light that washes the field.
box("Speaker panel", (0, 0.66, 0.36), (0.6, 0.26, 0.24), speaker)
box("LED strip", (0, 0.528, 0.236), (0.5, 0.012, 0.006), led)
box("Backglass", (0, 0.636, 0.78), (0.6, 0.012, 0.56), backglass)
box("Backglass frame", (0, 0.65, 0.78), (0.66, 0.012, 0.62), backglass_edge)
# Warm GI bulbs along the inside of the cabinet light the lower side walls.
for side in (-1, 1):
    for y in (-0.38, -0.1, 0.18, 0.42):
        bpy.ops.object.light_add(type="POINT", location=(side * 0.235, y, 0.035))
        bulb = bpy.context.object
        bulb.data.energy = 0.9
        bulb.data.color = (1.0, 0.78, 0.5)
        bulb.data.shadow_soft_size = 0.01
box("Front lock bar", (0, -0.55, 0.06), (0.6, 0.04, 0.03), lacquer)
# The arcade: a dark room, two ceiling tubes and a couple of distant signs.
room_box = box("Room", (0, -0.6, 1.4), (7.0, 8.0, 3.2), room)
room_box.data.flip_normals()
for y in (0.6, -1.6):
    tube("Ceiling tube", (-0.9, y, 2.7), (0.9, y, 2.7), 0.03, tube_light)
box("Teal sign", (-1.6, -4.4, 1.7), (1.2, 0.04, 0.18), neon_teal)
box("Amber sign", (3.4, -1.0, 1.5), (0.04, 1.4, 0.16), neon_amber)
box("Player", (0, -0.95, 0.75), (0.5, 0.3, 1.8), person)

if markers:
    marker_red = material("Marker +X", (1, 0, 0), strength=60)
    marker_green = material("Marker +Y", (0, 1, 0), strength=60)
    box("Marker +X", (2.0, 0, 0.6), (0.3, 0.3, 0.3), marker_red)
    box("Marker +Y", (0, 2.0, 0.6), (0.3, 0.3, 0.3), marker_green)

camera_data = bpy.data.cameras.new("Panorama")
camera_data.type = "PANO"
camera_data.panorama_type = "EQUIRECTANGULAR"
camera = bpy.data.objects.new("Panorama", camera_data)
scene.collection.objects.link(camera)
camera.location = (0, 0, 0.03)
# Center the panorama on the player (Blender -Y), horizon level.
camera.rotation_euler = (math.pi / 2, 0, math.pi)
scene.camera = camera

scene.render.filepath = output
bpy.ops.render.render(write_still=True)
print(f"Wrote {output}")
