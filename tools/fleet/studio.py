"""Offline Cycles studio. Coordinates in metres: +X bow, +Y port, +Z dorsal."""

from collections import defaultdict
from math import cos, sin, tau
from pathlib import Path
from random import Random
from tempfile import TemporaryDirectory

import bpy
from mathutils import Quaternion, Vector
from PIL import Image, ImageFilter

OUT = Path(__file__).resolve().parents[2] / "ships" / "renders"
OUT.mkdir(exist_ok=True)
rng = Random()
groups = defaultdict(list)
jets = []
paints = {}


def material(name, color, metal=0.48, rough=0.36, power=0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    graph = mat.node_tree
    shader = graph.nodes.get("Principled BSDF")
    rgb = tuple((v / 255) ** 2.2 for v in bytes.fromhex(color)) + (1,)
    shader.inputs["Base Color"].default_value = rgb
    shader.inputs["Metallic"].default_value = metal * 0.55
    shader.inputs["Roughness"].default_value = rough
    if power:
        shader.inputs["Emission Color"].default_value = rgb
        shader.inputs["Emission Strength"].default_value = power
    elif rough > 0.2:
        # Object space keeps the grain the same size across the entire assembly.
        coord = graph.nodes.new("ShaderNodeTexCoord")
        noise = graph.nodes.new("ShaderNodeTexNoise")
        noise.inputs["Scale"].default_value = 5
        noise.inputs["Detail"].default_value = 6
        graph.links.new(coord.outputs["Object"], noise.inputs["Vector"])
        ramp = graph.nodes.new("ShaderNodeValToRGB")
        for stop, value, scale in zip(ramp.color_ramp.elements, (0.28, 0.72), (0.83, 0.99)):
            stop.position = value
            stop.color = tuple(c * scale for c in rgb[:3]) + (1,)
        graph.links.new(noise.outputs["Fac"], ramp.inputs[0])
        # Fine panel joints and an uneven enamel coat on the broad armoured faces.
        joints = graph.nodes.new("ShaderNodeTexBrick")
        graph.links.new(coord.outputs["Object"], joints.inputs["Vector"])
        joints.inputs["Scale"].default_value = 0.15
        joints.inputs["Mortar Size"].default_value = 0.0028
        joints.inputs["Mortar Smooth"].default_value = 0.55
        joints.inputs["Mortar"].default_value = (0.022, 0.026, 0.03, 1)
        graph.links.new(ramp.outputs[0], joints.inputs["Color1"])
        joints.inputs["Color2"].default_value = tuple(c * 0.88 for c in rgb[:3]) + (1,)
        graph.links.new(joints.outputs[0], shader.inputs["Base Color"])
        shader.inputs["Roughness"].default_value = 0.58
    paints[name] = mat
    return name


bpy.ops.wm.read_factory_settings(use_empty=True)
steel = material("Nickel", "969ba1", 0.72)
dark = material("Titanium", "535a62", 0.68)
black = material("Carbon", "131a25", 0.32)
white = material("Ceramic", "d8d7ca", 0.23)
silver = material("Bright alloy", "bcbdbb", 0.58)
brass = material("Copper", "af916e", 0.76)
glass = material("Polarised glass", "1a2e3b", 0.58, 0.19)
blue = material("Ice", "44dfff", power=6)
hot = material("Amber", "ff7120", power=6)
red = material("Port", "ff2610", power=5)
mint = material("Starboard", "2effaa", power=5)


def reset(name):
    groups.clear()
    jets.clear()
    rng.seed(name)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete()


def loft(rings, paint, bevel=0):
    """Bridge CCW cross sections. Batch parts by edge treatment, not object."""
    n = len(rings[0])
    faces = [tuple(reversed(range(n)))]
    for i in range(0, (len(rings) - 1) * n, n):
        for j in range(n):
            a, b = i + j, i + (j + 1) % n
            faces.append((a, b, b + n, a + n))
    faces.append(tuple(range((len(rings) - 1) * n, len(rings) * n)))
    groups[round(bevel, 3)].append(([v for ring in rings for v in ring], faces, paint))


def hull(sections, paint, y=0, z=0, bevel=0.08):
    """Longitudinal stations: x, half-beam, half-depth, optional sheer."""
    rings = []
    for x, w, h, *offset in sections:
        mid = z + (offset[0] if offset else 0)
        rings.append(
            [
                (x, y + w * u, mid + h * v)
                for u, v in (
                    (1, -0.35),
                    (1, 0.27),
                    (0.58, 1),
                    (-0.58, 1),
                    (-1, 0.27),
                    (-1, -0.35),
                    (-0.65, -1),
                    (0.65, -1),
                )
            ]
        )
    loft(rings, paint, bevel)


def slab(points, z, depth, paint, bevel=0.05):
    if sum(a[0] * b[1] - a[1] * b[0] for a, b in zip(points, points[1:] + points[:1])) < 0:
        points = points[::-1]
    loft(
        [[(x, y, h) for x, y in points] for h in (z - depth / 2, z + depth / 2)],
        paint,
        min(bevel, depth * 0.24),
    )


def block(x, y, z, length, width, depth, paint, chamfer=0.12):
    a, b = length / 2, width / 2
    c = min(a, b) * chamfer
    slab(
        [
            (x + u, y + v)
            for u, v in (
                (a - c, b),
                (-a + c, b),
                (-a, b - c),
                (-a, -b + c),
                (-a + c, -b),
                (a - c, -b),
                (a, -b + c),
                (a, b - c),
            )
        ],
        z,
        depth,
        paint,
        min(0.11, c * 0.45),
    )


def tube(a, b, radius, paint, end=None, sides=16):
    axis = (Vector(b) - Vector(a)).normalized()
    u = axis.orthogonal().normalized()
    v = axis.cross(u)
    circle = [u * cos(i * tau / sides) + v * sin(i * tau / sides) for i in range(sides)]
    loft(
        [
            [tuple(Vector(center) + p * r) for p in circle]
            for center, r in ((a, radius), (b, radius if end is None else end))
        ],
        paint,
    )


def disc(x, y, z, radius, depth, paint, end=None):
    tube((x, y, z), (x, y, z + depth), radius, paint, end, 32)


def engine(x, y, z, r, paint, glow=blue):
    """Origin is the exhaust plane. Export the same seats for live plumes."""
    jets.append([x, -y, r])
    for start, end, a, b, mat in (
        (0, 0.14, 1, 1, steel),
        (0.14, 0.76, 0.96, 0.72, dark),
        (0.76, 1, 0.78, 0.8, black),
        (1, 1.15, 0.87, 0.87, brass),
        (1.15, 3.7, 0.96, 1, steel),
        (3.7, 4.8, 1, 0.72, dark),
        (-0.05, 0.02, 0.83, 0.83, black),
        (-0.07, -0.05, 0.67, 0.67, glow),
        (0.18, 0.28, 0.96, 0.94, glow),
        (0.86, 0.94, 0.81, 0.81, glow),
    ):
        tube((x + start * r, y, z), (x + end * r, y, z), a * r, mat, b * r, 32)
    for i in range(16):
        dy, dz = cos(i * tau / 16) * r, sin(i * tau / 16) * r
        tube(
            (x + 0.31 * r, y + dy * 0.91, z + dz * 0.91),
            (x + 0.78 * r, y + dy * 0.73, z + dz * 0.73),
            0.048 * r,
            steel,
        )
        tube((x + 1.2 * r, y + dy, z + dz), (x + 3.6 * r, y + dy, z + dz), 0.085 * r, dark)
    for i in range(4):
        s = 1.35 + i * 0.48
        tube((x + s * r, y, z), (x + (s + 0.13) * r, y, z), 1.09 * r, steel)
    hull(
        [
            (x + 2.1 * r, 0.82 * r, 0.68 * r),
            (x + 3 * r, 1.18 * r, 1.14 * r),
            (x + 5.2 * r, 1.14 * r, 1.1 * r),
            (x + 6 * r, 0.72 * r, 0.7 * r),
        ],
        paint,
        y,
        z,
    )
    vent(x + 4 * r, y, z + 1.13 * r, 1.45 * r, 0.92 * r, 6)


def vent(x, y, z, length, width, count):
    block(x, y, z, length, width, 0.12, black)
    for i in range(count):
        block(
            x + length * ((i + 0.5) / count - 0.5),
            y,
            z + 0.074,
            length * 0.48 / count,
            width * 0.92,
            0.11,
            steel,
        )


def tile(x, y, z, length, width, paint, depth=0.26):
    block(x, y, z - depth / 2, length - 0.06, width - 0.06, depth, paint, 0.26)
    for i in (-1, 1):
        for j in (-1, 1):
            disc(x + i * length * 0.37, y + j * width * 0.35, z, 0.065, 0.025, dark)
    block(x - length * 0.24, y, z + 0.014, length * 0.14, width * 0.075, 0.035, dark)
    for i in range(3):
        block(
            x + length * (0.23 + i * 0.045),
            y + 0.14 * width,
            z + 0.012,
            0.02 * length,
            0.16 * width,
            0.03,
            white if paint != white else steel,
        )


def machinery(x, y, z, length, width):
    """Inset service trench: conduits, junction boxes, inspection lights."""
    block(x, y, z, length, width, 0.23, black)
    for i in range(4):
        yy = y + width * (i - 1.5) / 5
        tube(
            (x - length * 0.48, yy, z + 0.16),
            (x + length * 0.48, yy, z + 0.16),
            min(0.16, width * 0.087),
            [dark, brass, steel, dark][i],
            sides=8,
        )
    for i in range(max(2, int(length / 1.25))):
        xx = x + length * rng.uniform(-0.43, 0.43)
        yy = y + width * rng.uniform(-0.27, 0.27)
        block(xx, yy, z + 0.29, rng.uniform(0.22, 0.85), width * 0.42, 0.32, rng.choice([steel, dark, black]))
        if i % 5 == 0:
            block(xx, yy, z + 0.46, 0.11, width * 0.22, 0.05, hot)


def hatch(x, y, z, r, paint):
    for h, radius, mat in [(0, 1, black), (0.1, 0.91, steel), (0.2, 0.79, dark), (0.3, 0.65, paint)]:
        disc(x, y, z + h, r * radius, 0.15, mat, r * radius * 0.96)
    for i in range(12):
        disc(
            x + r * 0.845 * cos(i * tau / 12),
            y + r * 0.845 * sin(i * tau / 12),
            z + 0.25,
            0.05 * r,
            0.035,
            black,
        )
    block(x, y, z + 0.46, 0.84 * r, 0.12 * r, 0.08, dark)


def canopy(x, y, z, length, width, paint):
    """Raised segmented glazing, including the windscreen and sill lights."""
    shape = [(0, 0.62, 0.1), (0.22, 0.97, 0.58), (0.61, 1, 0.66), (0.83, 0.81, 0.51), (1, 0.35, 0.08)]
    for offset, scale, mat in [(-0.27, 1.14, paint), (0, 1, glass)]:
        hull([(x + a * length, b * width * scale, c * width) for a, b, c in shape], mat, y, z + offset, 0.03)
    for a, b, c in shape[1:-1]:
        hull(
            [(x + a * length + d, b * width + 0.055, c * width + 0.06) for d in (-0.09, 0.09)],
            dark,
            y,
            z,
            0.016,
        )
    for side in (-1, 1):
        block(x + length * 0.41, y + side * width, z, 0.28 * length, 0.09, 0.12, blue)


def stamp(text, x, y, z, size, paint, rotation=0):
    font = bpy.data.curves.new("Hull markings", "FONT")
    font.body = text
    font.align_x = "CENTER"
    font.align_y = "CENTER"
    font.size = size
    font.offset = size * 0.024
    font.space_character = 1.18
    font.materials.append(paints[paint])
    obj = bpy.data.objects.new("Registry", font)
    obj.location = (x, y, z + 0.012)
    obj.rotation_euler.x = rotation
    bpy.context.collection.objects.link(obj)


def assemble():
    for bevel, parts in groups.items():
        vertices, polygons, indices = [], [], []
        for coords, faces, paint in parts:
            base = len(vertices)
            vertices.extend(coords)
            polygons.extend(tuple(i + base for i in face) for face in faces)
            indices.extend([list(paints).index(paint)] * len(faces))
        mesh = bpy.data.meshes.new("Fleet")
        mesh.from_pydata(vertices, [], polygons)
        for mat in paints.values():
            mesh.materials.append(mat)
        mesh.polygons.foreach_set("material_index", indices)
        obj = bpy.data.objects.new("Fleet", mesh)
        bpy.context.collection.objects.link(obj)
        if bevel:
            edge = obj.modifiers.new("Machined edges", "BEVEL")
            edge.width = bevel
            edge.segments = 2
            edge.harden_normals = True
            obj.modifiers.new("Face normals", "WEIGHTED_NORMAL")


def studio(samples):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = samples
    scene.cycles.max_bounces = 3
    scene.cycles.use_denoising = True
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.look = "AgX - Medium High Contrast"
    scene.world = bpy.data.worlds.new("Hangar")
    scene.world.color = (0.28, 0.28, 0.3)
    for pos, color, power, size in (
        ((32, 48, 54), (1, 0.98, 0.94), 65000, 38),
        ((-42, 20, 15), (0.78, 0.86, 1), 29000, 24),
        ((-12, -50, 32), (1, 0.97, 0.95), 34000, 36),
        ((48, -16, -18), (1, 0.92, 0.87), 10500, 24),
    ):
        light = bpy.data.lights.new("Softbox", "AREA")
        light.energy, light.color, light.size = power, color, size
        obj = bpy.data.objects.new("Softbox", light)
        bpy.context.collection.objects.link(obj)
        obj.location = pos
        obj.rotation_euler = (-Vector(pos)).to_track_quat("-Z", "Y").to_euler()
    camera = bpy.data.cameras.new("Fleet")
    camera.type = "ORTHO"
    scene.camera = bpy.data.objects.new("Fleet", camera)
    bpy.context.collection.objects.link(scene.camera)
    return scene


def render(name, scene, direction, width, output=OUT):
    camera = scene.camera
    q = Quaternion() if direction == (0, 0, 1) else Vector(direction).to_track_quat("Z", "Y")
    points = [q.inverted() @ Vector(v) for parts in groups.values() for verts, _, _ in parts for v in verts]
    left, right = min(v.x for v in points) - 0.6, max(v.x for v in points) + 0.6
    low, high = min(v.y for v in points) - 0.6, max(v.y for v in points) + 0.6
    w, h = right - left, high - low
    camera.rotation_euler = q.to_euler()
    camera.location = q @ Vector(((left + right) / 2, (low + high) / 2, 180))
    camera.data.ortho_scale = max(w, h)
    scene.render.resolution_x = round(width * w / max(w, h))
    scene.render.resolution_y = round(width * h / max(w, h))
    with TemporaryDirectory() as tmp:
        scene.render.filepath = str(Path(tmp) / "render.png")
        bpy.ops.render.render(write_still=True)
        image = Image.open(scene.render.filepath).convert("RGBA")
        alpha = image.getchannel("A")
        image = image.convert("RGB").filter(ImageFilter.UnsharpMask(1.25, 65, 5))
        image.putalpha(alpha)
        image.save(output / (name + ".webp"), quality=96, method=6)
    return [round(n, 4) for n in (left, -high, w, h)]
