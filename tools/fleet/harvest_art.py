"""Bake inventory art and chartable deposits after resources.py.

Run with Python 3.13, bpy 5.3.1 and Pillow 13:
    python tools/fleet/harvest_art.py [steel lamp_lichen ...]
"""

import sys
from functools import cache
from math import cos, pi, sin, tau
from pathlib import Path
from tempfile import TemporaryDirectory

import flight  # Initializes bpy before importing mathutils.
from mathutils import Vector
from PIL import Image, ImageChops, ImageEnhance, ImageFilter
from resources import WORLD, goods
from studio import (
    assemble,
    block,
    loft,
    material,
    paints,
    render,
    reset,
    rng,
    studio,
    tube,
)


@cache
def finish(color, metal=0.2, glow=0):
    name = "Harvest " + color
    paint = material(name, color, metal, 0.19, glow)
    shader = paints[paint].node_tree.nodes["Principled BSDF"]
    shader.inputs["Roughness"].default_value = 0.26 if metal else 0.38
    shader.inputs["Coat Weight"].default_value = 0.18
    return paint


carbon = finish("182032", 0.8)
nickel = finish("627990", 1)
chrome = finish("c6e0eb", 1)
brass = finish("dc8626", 1)
heat = finish("ff480b", glow=1.8)
cyan = finish("00d5ff", glow=1.35)
lilac = finish("a54aff", glow=1.9)


def bar(x, y, z, length, width, height, paint):
    """Cast ingot, with drafted sides, cropped corners and polished bevels."""
    rings = []
    for h, inset in ((0, 0.12), (0.1, 0), (0.83, 0.27), (1, 0.46)):
        a, b = length / 2 - inset, width / 2 - inset
        c = min(b * 0.46, 0.42)
        rings.append(
            [
                (x + u, y + v, z + h * height)
                for u, v in (
                    (a - c, b),
                    (-a + c, b),
                    (-a, b - c),
                    (-a, c - b),
                    (c - a, -b),
                    (a - c, -b),
                    (a, c - b),
                    (a, b - c),
                )
            ]
        )
    loft(rings, paint, 0.045)


def steel():
    for i, j in ((0, -1), (0, 1), (1, 0)):
        x, y, z = i * 0.4, j * 1.37, i * 1.64
        bar(x, y, z, 8.1, 2.7, 1.64, nickel)
        block(x, y, z + 1.66, 6.7, 1.44, 0.07, chrome, 0.42)
        for s in (-1, 1):
            for w, d, paint in ((0.3, 0.05, carbon), (0.11, 0.08, heat)):
                rings = []
                for h, b in ((0, 1.35), (0.19, 1.35), (1.37, 1.08), (1.67 + d, 0.91)):
                    rings.append(
                        [
                            (x + s * 2.41 + u * w, y + v * (b + d), z + h)
                            for u, v in ((1, 1), (-1, 1), (-1, -1), (1, -1))
                        ]
                    )
                loft(rings, paint, 0.025)
        for k in range(3):
            block(x - 1.65 + k * 0.32, y, z + 1.71, 0.15, 1, 0.03, carbon)
        block(x + 0.8, y, z + 1.71, 1.82, 0.4, 0.03, nickel)


def platinum():
    iridium = finish("9e99c6", 1)
    mirror = finish("d5d4de", 1)
    stamp = finish("494263", 1)
    for i in range(2):
        y = 0.69 - 1.38 * i
        x = 0.62 * i
        z = i * 1.88
        bar(x, y, z, 8.2, 4.3, 1.6, iridium)
        bar(x, y, z + 1.59, 7.36, 3.46, 0.23, mirror)
        for s in (-1, 1):
            for j in range(2):
                block(x + (2.03 + j * 0.39) * s, y, z + 1.83, 0.21, 2, 0.05, stamp)
        for h, r, paint in (
            (1.81, 1.3, stamp),
            (1.89, 0.97, lilac),
            (1.97, 0.67, stamp),
            (2.04, 0.48, mirror),
        ):
            loft(
                [
                    [
                        (x + r * cos(a), y + r * sin(a), z + h + dz)
                        for a in (0, pi / 2, pi, 1.5 * pi)
                    ]
                    for dz in (0, 0.09)
                ],
                paint,
                0.035,
            )


def titanium():
    anodized = finish("5377a5", 1)
    for i, j in ((0, 0), (2, 0), (-2, 0), (1, 1), (-1, 1), (1, -1), (-1, -1)):
        y, z = i * 0.96, j * 1.66 + 1.65
        x = -4 + (i != 0) * 0.32
        for a, b, r, paint in (
            (x, 4, 1.08, anodized),
            (x - 0.12, x, 1.04, chrome),
            (x - 0.16, x - 0.12, 0.84, carbon),
            (x - 0.2, x - 0.16, 0.6, cyan),
            (x - 0.22, x - 0.2, 0.39, nickel),
        ):
            tube((a, y, z), (b, y, z), r, paint, sides=6)
    for x in (-2.25, 2.45):
        for w, r, paint in (
            (0.43, 3.32, carbon),
            (0.28, 3.37, chrome),
            (0.09, 3.4, cyan),
        ):
            tube((x - w, 0, 1.65), (x + w, 0, 1.65), r, paint, sides=12)


def bud(start, end, radius, paint, sides=6):
    """A pointed seed with a short crown and a longer taper at the stalk."""
    a, b = Vector(start), Vector(end)
    axis = (b - a).normalized()
    u = axis.orthogonal().normalized()
    v = axis.cross(u)
    angles = [tau * i / sides for i in range(sides)]
    loft(
        [
            [a.lerp(b, t) + radius * r * (u * cos(j) + v * sin(j)) for j in angles]
            for t, r in ((0, 0.07), (0.46, 1), (0.74, 0.78), (1, 0.05))
        ],
        paint,
        0.012,
    )


def blade(angle, reach, height, width, paint, vein, bend=1.1):
    """A folded, arching leaf with a raised rib on the inner face."""
    out = Vector((cos(angle), sin(angle), 0))
    across = Vector((-sin(angle), cos(angle), 0))
    rings = []
    for t, r in ((0, 0.12), (0.34, 0.82), (0.62, 1), (0.86, 0.48), (1, 0.02)):
        p = out * reach * t**1.38 + Vector((0, 0, t * height + bend * sin(pi * t)))
        roll = across * width * r
        fold = Vector((0, 0, width * r * 0.26)) - out * width * r * 0.22
        rings.append([p - roll, p - fold * 0.38, p + roll, p + fold])
        if len(rings) > 1:
            tube(rings[-2][3], rings[-1][3], width * 0.057, vein, width * 0.04, 5)
    loft(rings, paint)


def lamp_lichen():
    moss, fern = finish("075149"), finish("35b887")
    violet, berry = finish("4b227f"), finish("912abf")
    spores = finish("f9a7ff", glow=2.9)
    for i in range(15):
        a = tau * i / 15
        blade(
            a,
            rng.uniform(3, 4.5),
            rng.uniform(0.5, 1.75),
            1.14,
            moss if i % 2 else fern,
            fern,
        )
    # Scalloped, flared cups. Their bright spore rims float above a darker mantle.
    for i in range(7):
        a = tau * i / 6 + 0.9
        x, y = (2.46 * cos(a), 2.46 * sin(a)) if i < 6 else (0, 0)
        z = rng.uniform(2.08, 3.22) if i < 6 else 4.38
        size = rng.uniform(1.18, 1.69) if i < 6 else 1.89
        tube((x * 0.5, y * 0.5, 0), (x, y, z), 0.46, violet, 0.3, 7)
        angles = [j * tau / 18 for j in range(18)]

        rings = []
        for r, h in ((0.17, -0.69), (0.51, -0.43), (1, -0.09), (1, 0), (0.15, -0.27)):
            rings.append(
                [
                    (
                        x + r * size * cos(t),
                        y + r * size * sin(t),
                        z + h * size + r * (0.15 * cos(5 * t + a) + 0.23 * cos(2 * t)),
                    )
                    for t in angles
                ]
            )
        rim, bed = rings[-2:]
        loft(rings, berry if i % 2 else violet)
        for j, t in enumerate(angles):
            tube(rim[j], rim[(j + 1) % len(angles)], 0.061, lilac, sides=4)
            if j % 3 == 0:
                p = Vector(rim[j]).lerp(Vector(bed[j]), 0.37)
                bud(
                    p,
                    p + Vector((0.04 * cos(t), 0.04 * sin(t), 0.32)),
                    0.115,
                    spores,
                    5,
                )
        bud((x, y, z - 0.39), (x, y, z + 0.41), size * 0.25, spores)


def glasswheat():
    amber, straw = finish("ec8d13", 0.62), finish("ffc646", 0.55)
    kernel, gleam = finish("ffdf85", 0.55), finish("ffb923", glow=2.8)
    for i in range(8):
        blade(
            i * tau / 8,
            rng.uniform(2.7, 3.86),
            rng.uniform(2.6, 4.9),
            0.59,
            brass,
            straw,
        )
    for x, y, z in ((-2.88, 0.19, 6.31), (2.72, 0.48, 6.6), (0.13, -0.39, 8.28)):
        tip = Vector((x, y, z))
        tube((0, 0, -0.42), tip, 0.19, straw, 0.08, 7)
        for i in range(6):
            for s in (-1, 1):
                p = tip * (0.41 + 0.09 * i + 0.018 * s)
                q = p + Vector((s * (0.89 - 0.055 * i) + x * 0.14, -0.19, 1.16))
                bud(p, q, 0.49 - i * 0.034, kernel if (s + i) % 3 else amber)
                tube(
                    q.lerp(p, 0.34),
                    q + Vector((s * 0.23, 0, 0.78)),
                    0.053,
                    gleam,
                    0.012,
                    5,
                )
        bud(tip * 0.91, tip * 1.16, 0.36, straw)


def rime_reed():
    teal, blue = finish("027592"), finish("3bb9d7")
    ice, frost = finish("a5ebff"), finish("dafbff", glow=1.1)
    for i in range(13):
        blade(
            i * tau / 13,
            rng.uniform(2.2, 4.32),
            rng.uniform(2.55, 5.42),
            0.62,
            teal if i % 2 else blue,
            ice,
            0.47,
        )
    for x, y, z in ((-2.45, 0, 6.7), (0.32, 0.16, 8.51), (2.66, 0.53, 5.68)):
        tip = Vector((x, y, z))
        tube((0, 0, 0), tip, 0.2, blue, 0.14, 8)
        tube(tip * 0.57, tip, 0.36, cyan, 0.24, 6)
        for i in range(19):
            a = i * 2.4
            p = tip * (0.56 + 0.02 * i)
            r = 0.53 + 0.21 * sin(i * pi / 19)
            q = p + tip * 0.11 + Vector((r * cos(a), r * sin(a), 0))
            bud(p, q, 0.37, ice if i % 4 else blue, 5)
        for j in range(5):
            a = j * tau / 5
            bud(
                tip * 0.96,
                tip + Vector((0.66 * cos(a), 0.66 * sin(a), rng.uniform(0.48, 1))),
                0.23,
                frost if j % 2 else ice,
                5,
            )


# Body colour, inclusion, vein light, crystal habit (sides, height, crown width).
MINERALS = {
    "iron": ("b64316", "483c46", "ff480b", 5, 3.2, 0.62),
    "aluminum": ("c2d5df", "7990ac", "c7e5ff", 4, 4.5, 0.33),
    "copper": ("f37029", "168771", "ff893d", 6, 3.7, 0.72),
    "gold": ("ffb113", "eda131", "ffd42b", 4, 3.4, 0.73),
    "cinder_ore": ("652928", "242339", "ff3200", 5, 4.6, 0.25),
    "vellum_rime": ("4b9de7", "7bd9fb", "56edff", 6, 5.9, 0.03),
    "mire_peat": ("69452e", "74643d", "becb35", 6, 2.5, 0.62),
}


def mineral(name):
    body, inclusion, vein, sides, height, crown = MINERALS[name]
    ore = finish(body, 1)
    oxide = finish(inclusion, 0.42)
    seam = finish(vein, glow=2.2)
    shale = finish("2b2937")
    # Large silhouettes at the center; angled growth and splinters around the foot.
    for i in range(32):
        a = i * 2.4
        d = (i / 32) ** 0.56
        r = rng.uniform(0.83, 1.22) * (1.81 - 1.29 * d)
        h = height * rng.uniform(0.73, 1.16) * (1.31 - 1.04 * d)
        x, y = d * 3.32 * cos(a), d * 2.71 * sin(a)
        paint = oxide if i % 4 == 2 or i in (3, 7, 12) else ore
        if i > 20 and i % 2:
            paint = shale
        phase = rng.random()
        profile = [
            (phase + j * tau / sides, rng.uniform(0.83, 1.16), rng.uniform(-0.09, 0.09))
            for j in range(sides)
        ]

        layers = [(-0.3, 0.76), (0.2, 1), (0.73, 0.92), (1, crown)]
        if i % 3 == 1 or name == "cinder_ore":
            cut = rng.uniform(0.34, 0.6)
            layers.extend(
                [(cut, 1), (cut + (0.11 if name == "cinder_ore" else 0.033), 1)]
            )
        rings = []
        for z, scale in layers:
            rings.append(
                [
                    (
                        x * (1 + z * 0.34) + r * scale * k * cos(t),
                        y * (1 + z * 0.34) + r * scale * k * sin(t),
                        h * (z + tilt),
                    )
                    for t, k, tilt in profile
                ]
            )
        loft(rings[:4], paint, 0.036)
        if len(rings) > 4:
            loft(rings[4:], seam, 0.008)
        if name == "mire_peat":
            for j in range(3):
                p = Vector((x * 1.34, y * 1.34, h * 0.84))
                bud(
                    p,
                    p
                    + Vector(
                        (0.58 * cos(a + j), 0.62 * sin(a + j), rng.uniform(0.47, 1.21))
                    ),
                    0.28,
                    finish("7ca73b") if j else finish("369466"),
                    4,
                )
        elif i < 16:
            p = Vector((x * 1.39, y * 1.39, h * 0.72))
            bud(
                p,
                p + Vector((cos(a), sin(a), 1.03)) * r * 0.8,
                r * 0.22,
                seam if i % 3 == 0 else ore,
                5,
            )


def ember_kale():
    greens = (finish("287e48"), finish("93c134"), finish("64a71b"))
    for i in range(23):
        spread = i / 23
        blade(
            i * 2.4,
            spread * 3.8 + 0.68,
            5.72 - spread * 5.13,
            1.03,
            greens[i % 3],
            heat if i < 14 else brass,
            1.42,
        )
    for i in range(7):
        a = tau * i / 7
        bud(
            (0, 0, 1),
            (cos(a), sin(a), 4.83 + 1.1 * sin(a)),
            0.45,
            heat if i % 2 else brass,
        )


DEPOSITS = {
    "steel": steel,
    "platinum": platinum,
    "titanium": titanium,
    "glasswheat": glasswheat,
    "lamp_lichen": lamp_lichen,
    "rime_reed": rime_reed,
    "alloy_billet": lambda: goods("alloy_billet"),
    "circuit_lace": lambda: goods("circuit_lace"),
    "hull_resin": lambda: goods("hull_resin"),
}
PORTRAITS = {**DEPOSITS, "ember_kale": ember_kale}
for item in MINERALS:
    PORTRAITS[item] = lambda item=item: mineral(item)


def portrait(name, build):
    reset(name)
    build()
    assemble()
    scene = studio(12)
    scene.world.color = (0.12, 0.16, 0.23)
    if name == "iron":
        scene.view_settings.exposure = 0.85
    lamps = [obj.data for obj in scene.objects if obj.type == "LIGHT"]
    lamps[0].color = (0.58, 0.82, 1)
    lamps[1].energy *= 1.5
    lamps[1].size *= 0.42
    lamps[2].color = (1, 0.86, 0.67)
    lamps[3].color = (0.42, 0.62, 1)
    view = {
        "steel": (0.77, -1, 0.82),
        "platinum": (-0.71, -1, 0.92),
        "titanium": (-1, -0.91, 0.71),
        "glasswheat": (0.04, -1, 0.32),
        "rime_reed": (0.09, -1, 0.43),
        "lamp_lichen": (0.23, -1, 0.93),
    }.get(name, (0.45, -1, 0.96))
    with TemporaryDirectory() as directory:
        render(name, scene, view, 512, Path(directory))
        image = Image.open(Path(directory) / f"{name}.webp").convert("RGBA")
    # Grade the highlights and add a narrow bloom. Keep a clear margin for mipmaps.
    rgb = ImageEnhance.Color(image.convert("RGB")).enhance(1.24)
    rgb = ImageEnhance.Contrast(rgb).enhance(1.08)
    rgb.putalpha(image.getchannel("A"))
    icon = Image.new("RGBA", (512, 512))
    icon.paste(rgb, ((512 - rgb.width) // 2, (512 - rgb.height) // 2))
    glow = icon.copy()
    mask = icon.convert("L").point(lambda v: max(0, v - 176) * 1.6)
    glow.putalpha(ImageChops.multiply(mask, icon.getchannel("A")))
    bloom = glow.convert("RGBa").filter(ImageFilter.GaussianBlur(11)).convert("RGBA")
    icon = Image.alpha_composite(bloom, icon)
    # Godot can rescan during a bake. Publish only complete WebPs.
    with TemporaryDirectory(dir=WORLD, prefix=".bake-") as tmp:
        path = Path(tmp) / f"{name}.webp"
        icon.resize((384, 384), Image.Resampling.LANCZOS).save(
            path, quality=96, method=6
        )
        path.replace(WORLD / path.name)


if __name__ == "__main__":
    names = sys.argv[1:] or list(PORTRAITS)
    for name in names:
        portrait(name, PORTRAITS[name])
    # Chart edits can make *any* harvest material a meteor, including synthetics.
    # Use the fleet's single-mesh exporter, omitting the portrait-only bevels.
    flight.models.update({name: (build, 1) for name, build in DEPOSITS.items()})
    flight.GOODS += tuple(DEPOSITS)
    for mat in paints.values():
        graph = mat.node_tree
        for link in list(graph.nodes["Principled BSDF"].inputs["Base Color"].links):
            graph.links.remove(link)
        mat.use_backface_culling = True
    for name in names:
        if name in DEPOSITS:
            flight.export(name)
