"""Bake the dome's livestock: python tools/fleet/fauna.py [lamp_moth ...].

Same Python/bpy environment as harvest_art.py. +X is forward, +Z up before
glTF conversion. Keep feet at Z=0 and silhouettes legible from above.
"""

import itertools
import sys
from functools import partial
from math import cos, sin, tau

import flight
from harvest_art import finish, portrait
from mathutils import Quaternion, Vector
from studio import groups, loft, tube

ink = finish("150f2a")
glint = finish("ffffeb", glow=0.7)


def oval(x, y, z, a, b, c, paint, lean=(0, 0), sides=8):
    """Faceted ovoid; shear the profile for swept ears, paws and tails."""
    rings = []
    for h, r in ((-1, 0.28), (-0.55, 0.85), (0, 1), (0.66, 0.76), (1, 0.23)):
        rings.append(
            [
                (
                    x + h * lean[0] + a * r * cos(i * tau / sides),
                    y + h * lean[1] + b * r * sin(i * tau / sides),
                    z + h * c,
                )
                for i in range(sides)
            ]
        )
    loft(rings, paint)


def eye(x, y, z, r):
    oval(x, y, z, r, r, r * 1.14, ink)
    oval(
        x + r * 0.62, y * 1.09, z + r * 0.74, r * 0.3, r * 0.3, r * 0.28, glint, sides=5
    )


def lamp_moth():
    velvet, wing = finish("442377"), finish("a248ef")
    pearl, nectar = finish("f9c2fa"), finish("ffab39", glow=1.5)
    oval(-0.85, 0, 1.05, 1.83, 0.65, 0.61, velvet)
    oval(-2.26, 0, 1.05, 0.65, 0.49, 0.46, nectar)
    oval(0.55, 0, 1.25, 1, 0.83, 0.9, pearl)
    oval(1.58, 0, 1.55, 0.82, 0.91, 0.78, velvet)
    # Two pairs of tilted wings with a dark border and bright eye spots.
    fore = [
        (0, 0.36),
        (1.1, 0.46),
        (2.36, 3.41),
        (1.58, 3.89),
        (0.2, 3.52),
        (-0.69, 2.25),
    ]
    hind = [
        (0, 0.43),
        (-0.21, 2.45),
        (-1.33, 3.27),
        (-2.28, 3),
        (-3.27, 1.65),
        (-1.48, 1.1),
    ]
    for s in (-1, 1):
        for points, x, y, r, slope in (
            (fore, 0.92, 2.54, 0.69, 0.68),
            (hind, -1.44, 2.17, 0.51, 0.36),
        ):
            rings = []
            for scale, dz in ((1, 0), (1, 0.16), (0.84, 0.18), (0.84, 0.23)):
                ring = []
                for u, v in points:
                    t = y + (v - y) * scale
                    ring.append((x + (u - x) * scale, s * t, 1 + slope * t + dz))
                rings.append(ring)
            loft(rings[:2], velvet)
            loft(rings[2:], wing)
            z = 1 + slope * y + 0.21
            for size, paint in ((1, pearl), (0.73, velvet), (0.42, nectar)):
                spots = []
                for dz in (0, 0.08):
                    spots.append(
                        [
                            (
                                x + r * size * cos(a),
                                s * (y + r * size * sin(a)),
                                z + dz + slope * r * size * sin(a),
                            )
                            for a in (j * tau / 8 for j in range(8))
                        ]
                    )
                loft(spots, paint)
                z += 0.07
        eye(1.92, s * 0.66, 1.73, 0.36)
        tip = (3.21, s * 1.37, 2.89)
        tube((1.78, s * 0.32, 1.97), tip, 0.116, velvet, 0.06, 5)
        oval(*tip, 0.19, 0.19, 0.23, nectar)
        for x in (-0.48, 0.82):
            tube((x, 0, 1.04), (x + 0.33, s * 0.83, 0.06), 0.17, velvet, 0.1, 5)


def cinder_newt():
    lava, coal = finish("ef4110"), finish("33233a")
    ember = finish("ff9d16", glow=0.9)
    oval(0.1, 0, 1.05, 2.23, 1.15, 0.86, lava)
    oval(2.25, 0, 1.51, 1.54, 1.5, 1.06, lava)
    tail = [
        (-1.25, 0, 0.9),
        (-2.78, 0.13, 0.67),
        (-3.62, 0.96, 0.5),
        (-3.65, 2.17, 0.63),
        (-2.71, 2.9, 0.97),
    ]
    for i, (p, q) in enumerate(itertools.pairwise(tail)):
        tube(p, q, 0.83 - i * 0.19, lava if i < 3 else ember, 0.64 - i * 0.19, 8)
        oval(
            *q,
            0.65 - i * 0.19,
            0.65 - i * 0.19,
            0.64 - i * 0.19,
            lava if i < 2 else ember,
        )
    for i in range(5):
        x = 1.22 - i * 0.75
        tube((x, 0, 1.37), (x - 0.61, 0, 2.96 - i * 0.24), 0.46, ember, 0.06, 5)
    for s in (-1, 1):
        eye(2.93, s * 1.09, 1.93, 0.42)
        for i in range(3):
            oval(0.82 - i * 0.78, s * 0.76, 1.55, 0.27, 0.31, 0.26, coal, sides=6)
        for x in (1.29, -1.21):
            wrist = (x - 0.64, s * 1.78, 0.54)
            palm = (x + 0.12, s * 2.12, 0.18)
            tube((x, s * 0.58, 1.12), wrist, 0.49, lava, 0.34, 6)
            tube(wrist, palm, 0.35, lava, 0.22, 6)
            for j in (-1, 0, 1):
                tube(
                    palm, (x + 0.72, s * (2.22 + j * 0.39), 0.11), 0.14, ember, 0.08, 5
                )


def rime_hare():
    snow, shadow = finish("eef8ff"), finish("80b1dc")
    ice, nose = finish("01bcef", glow=0.44), finish("c04c86")
    oval(-0.71, 0, 1.55, 1.93, 1.56, 1.54, shadow)
    oval(0.44, 0, 1.72, 1.49, 1.37, 1.58, snow)
    oval(-2.72, 0, 1.57, 0.79, 0.79, 0.83, snow)
    oval(1.57, 0, 2.71, 1.46, 1.36, 1.21, snow)
    for s in (-1, 1):
        oval(-0.93, s * 1.05, 1.02, 1.3, 0.91, 1.02, snow)
        oval(-0.2, s * 1.45, 0.38, 1.29, 0.51, 0.38, shadow)
        oval(1.48, s * 0.68, 0.66, 0.53, 0.46, 0.66, snow, (-0.3, 0))
        oval(2.59, s * 0.46, 2.32, 0.72, 0.58, 0.51, snow)
        eye(2.43, s * 0.97, 2.99, 0.31)
        lean = (-1.02, s * 0.58)
        oval(0.42, s * 1.01, 4.16, 0.69, 0.5, 1.42, snow, lean)
        oval(0.83, s * 1.11, 4.29, 0.4, 0.32, 1.13, ice, (-0.81, s * 0.46))
    oval(3.26, 0, 2.55, 0.2, 0.27, 0.18, nose, sides=6)


def pose(build, bank):
    """Bank toward the portrait camera only, exposing the far wing and feet."""
    build()
    turn = Quaternion((1, 0, 0), bank)
    for parts in groups.values():
        for verts, _, _ in parts:
            verts[:] = [turn @ Vector(v) for v in verts]


if __name__ == "__main__":
    fauna = {"lamp_moth": lamp_moth, "cinder_newt": cinder_newt, "rime_hare": rime_hare}
    flight.GOODS += tuple(fauna)
    for name in sys.argv[1:] or fauna:
        bank = {"lamp_moth": 0.64, "cinder_newt": 0.32, "rime_hare": 0}[name]
        portrait(name, partial(pose, fauna[name], bank))
        flight.models[name] = (fauna[name], 1)
        flight.export(name)
