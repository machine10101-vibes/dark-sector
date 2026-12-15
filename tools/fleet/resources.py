"""Loose plate, unrefined ore, goods and dock modules, rendered with the fleet rig."""

from math import cos, sin, tau

from latch import WORLD, amber, bronze, enamel, slate
from models import gold, navy, orange, sage
from studio import (
    assemble,
    black,
    block,
    blue,
    brass,
    dark,
    disc,
    glass,
    hatch,
    hot,
    loft,
    machinery,
    material,
    mint,
    render,
    reset,
    rng,
    silver,
    slab,
    steel,
    studio,
    tile,
    tube,
    vent,
    white,
)

rust = material("Red iron", "a13918", 0.72)
patina = material("Verdigris", "2bba8d")
ore_gold = material("Raw gold", "ffbb14", 0.86, 0.19)
copper = material("Copper ore", "fd7c35", 0.83, 0.2)
ice = material("Rime", "66bdff", 0.5, 0.18)
leaf = material("Kale", "94c839")
bark = material("Peat", "694828")


def crystals(palette, rough):
    for i in range(32):
        a = i * 2.4
        d = (i / 32) ** 0.6 * 4.2
        x, y = cos(a) * d, sin(a) * d * 0.74
        r = rng.uniform(0.74, 1.8) * (1.32 - d * 0.16)
        h = r * rng.uniform(1.2, 2.3) * (1.7 if not rough else 1)
        n = rng.choice((4, 5, 6))
        profile = [(j * tau / n + a, rng.uniform(0.62, 1.2)) for j in range(n)]
        rings = []
        for z, scale in [(-0.34, 0.67), (0.32, 1), (0.78, 0.82), (1, 0.43 if rough else 0.08)]:
            rings.append(
                [
                    (
                        x * (1 + 0.18 * z) + r * scale * k * cos(t),
                        y * (1 + 0.18 * z) + r * scale * k * sin(t),
                        z * h + rng.uniform(-0.22, 0.22) * r,
                    )
                    for t, k in profile
                ]
            )
        loft(rings, rng.choice(palette), 0.028)


def wreck(i):
    # Broken endcaps expose bundled conduits, ribs and fragments of the outer skin.
    if i == 0:
        slab([(-7, 3), (-7, -4), (2, -4), (5, -3), (3, -2), (6, -1), (2, 0.3), (3, 2), (6, 3)], 0, 0.68, dark)
        for j in range(3):
            tile(-4 + j * 2.25, -0.37, 0.73, 2.21, 6.67, (steel, enamel, steel)[j], 0.48)
        machinery(2, -1, 0.5, 5.42, 2.4)
        vent(-3, 1.5, 0.79, 3, 1.4, 6)
        for j in range(4):
            tube((1, j - 1, 0), (rng.uniform(5, 7), j - 1.46, 0.13 * j), 0.17, brass if j == 1 else steel)
    elif i == 1:
        for s in (-1, 1):
            tube((-10, 1.5 * s, 0), (4, s, 0), 0.48, steel, sides=8)
            tube((4, s, 0), (9, s - 2, 0.5), 0.47, brass, sides=8)
        for j in range(7):
            tube((-9 + j * 2, (-1) ** j, 0), (-7 + j * 2, (-1) ** (j + 1), 0), 0.21, steel, sides=6)
        block(-6, 0, 0, 4, 4.3, 1.35, dark)
        tile(-6, 0, 0.94, 3.6, 4, enamel)
        vent(-6, 0, 1, 2, 2.5, 5)
        block(3.2, 0, 0, 1, 3.35, 1.5, silver)
    else:
        slab([(-5, 2), (-3, -4), (1, -3), (4, -4), (2, -1), (4, 0), (2, 1), (3, 4)], 0, 1.5, steel)
        slab([(-5, 2), (-3, -4), (1, -3), (-1, -1), (1, 3)], 0.82, 0.38, slate)
        hatch(-2, -0.5, 1.1, 1.85, orange)
        for j in range(3):
            block(0.6 + j * 0.65, 0, 0.86, 0.39, 4 - j * 0.6, 0.22, dark)


def dome():
    disc(0, 0, 0, 5, 1, dark)
    for i in range(12):
        a, b = tau * i / 12, tau * (i + 1) / 12
        for j in range(4):

            def point(t, k):
                r = 4.7 * cos(k * 0.345)
                return (r * cos(t), r * sin(t), 1 + 4.7 * sin(k * 0.345))

            coords = [point(a, j), point(b, j), point(b, j + 1), point(a, j + 1)]
            loft([[(x, y, z - 0.08) for x, y, z in coords], coords], ice if j > 1 else glass)
            for end in coords[1:]:
                tube(coords[0], end, 0.081, enamel, sides=8)
    disc(0, 0, 5.52, 1, 0.2, steel)
    disc(0, 0, 5.72, 0.67, 0.2, blue)


def goods(name):
    if name == "alloy_billet":
        for i in range(3):
            block(0, (i - 1) * 2.25, 0, 9, 2, 1.68, silver, 0.32)
            for j in (-1, 1):
                block(j * 2.64, (i - 1) * 2.25, 0, 0.64, 2.12, 1.92, navy)
    elif name == "circuit_lace":
        block(0, 0, 0, 9, 7, 0.68, sage)
        for i in range(9):
            x = i - 4
            block(x, 0, 0.4, 0.43, 6.8, 0.12, brass)
            block(x, 3, 0.56, 0.67, 0.91, 0.24, gold)
        block(0, 0, 0.7, 4, 4, 0.82, black)
        tile(0, 0, 1.3, 3.5, 3.5, brass)
        hatch(0, 0, 1.36, 1.17, mint)
    elif name == "hull_resin":
        for x in (-2, 2):
            disc(x, 0, 0, 1.83, 5.8, bronze)
            for z in (0, 1.2, 4.3, 5.6):
                disc(x, 0, z, 1.88, 0.36, steel)
            disc(x, 0, 5.96, 1.4, 0.48, slate)
            disc(x, 0, 6.44, 0.84, 0.18, amber)
    elif name == "salvage_parts":
        for x, y in ((0, 0), (-2, 3), (3, -1)):
            disc(x, y, 0, 2.8, 1.23, steel)
            hatch(x, y, 1.23, 2.66, brass)
            disc(x, y, 1.72, 0.92, 0.12, black)
    elif name == "claim_core":
        for z, r, h, mat in [
            (0, 4, 0.77, slate),
            (0.76, 3.38, 1, bronze),
            (1.7, 3.06, 0.7, black),
            (2.4, 2.9, 1.72, amber),
            (4.1, 3, 0.64, enamel),
            (4.74, 2, 0.62, slate),
        ]:
            disc(0, 0, z, r, h, mat)
        hatch(0, 0, 5.4, 1.67, blue)
    elif name == "sentinel":
        disc(0, 0, 0, 4.7, 1.4, slate)
        disc(0, 0, 1.4, 4.3, 0.4, amber)
        disc(0, 0, 1.8, 4.3, 2.4, enamel, 2.7)
        hatch(0, 0, 4.2, 2.1, orange)
        for s in (-1, 1):
            block(s * 3.2, 0, 3.6, 1.36, 5.7, 1.7, steel)
            vent(s * 3.2, 0, 4.5, 1.2, 4.2, 4)
    elif name == "ember_kale":
        for i in range(18):
            a = i * 2.4
            d = (i / 18) ** 0.5 * 5
            tube((0, 0, 0), (d * cos(a), d * sin(a), 6 - d * 0.59), 1.25, leaf if i % 2 else sage, 0.2, 7)
    elif name == "ash_hen":
        for x, y, z, r, h, mat in [
            (0, 0, 0, 2.6, 2.6, white),
            (1.7, 0, 2, 1.6, 2.2, orange),
            (1.7, 0, 4.2, 1, 0.64, rust),
        ]:
            disc(x, y, z, r, h, mat, r * 0.67)
        for s in (-1, 1):
            tube((1, 2 * s, 1), (-3, 2 * s, 1.9), 1.24, brass, 0.36, 8)
            tube((2.3, 1.12 * s, 3.45), (2.5, 1.16 * s, 3.51), 0.23, black)
        tube((2.7, 0, 3), (4.64, 0, 2.87), 0.7, gold, 0.05, 6)


def build(name):
    ores = {
        "iron": ([rust, orange, rust, brass], True),
        "aluminum": ([silver, white, steel], False),
        "copper": ([copper, copper, patina, brass], True),
        "gold": ([ore_gold, ore_gold, gold], True),
        "cinder_ore": ([rust, dark, hot, orange], False),
        "mire_peat": ([leaf, bark, bark, sage], True),
        "vellum_rime": ([blue, silver, ice, ice], False),
    }
    if name in ores:
        crystals(*ores[name])
    elif name in ("wreck_plate", "scrap", "shard"):
        wreck(("wreck_plate", "scrap", "shard").index(name))
    elif name == "dome":
        dome()
    else:
        goods(name)


def bake():
    for name in [
        "iron",
        "aluminum",
        "copper",
        "gold",
        "cinder_ore",
        "mire_peat",
        "vellum_rime",
        "wreck_plate",
        "scrap",
        "shard",
        "dome",
        "alloy_billet",
        "circuit_lace",
        "hull_resin",
        "salvage_parts",
        "claim_core",
        "ember_kale",
        "ash_hen",
        "sentinel",
    ]:
        reset(name)
        build(name)
        assemble()
        render(
            name,
            studio(8),
            (0.37, -1, 1.55),
            512 if name in ("wreck_plate", "scrap", "shard") else 320,
            WORLD,
        )


if __name__ == "__main__":
    bake()
