"""Bolt-ons rendered on transparent layers. The drive origin follows the stern."""

from models import armor, gold, navy, orange, sides, teal, wing
from studio import (
    block,
    blue,
    brass,
    dark,
    engine,
    hatch,
    hot,
    hull,
    machinery,
    silver,
    steel,
    tile,
    tube,
    vent,
)


def mast():
    tube((42, 0, 0), (86, 0, 0), 0.8, silver, 0.23)
    for x, r in [(48, 1.66), (57, 1.22), (72, 0.94), (82, 0.72)]:
        tube((x, 0, 0), (x + 2, 0, 0), r, teal)
        tube((x + 2, 0, 0), (x + 2.4, 0, 0), r, blue)
    for s in sides:
        tube((54, 0, 0), (64, s * 3, 0), 0.24, steel, 0.08)


def blister():
    for s in sides:
        block(-4, 21 * s, 0, 14, 12, 4, dark)
        block(-4, 32 * s, 0, 21, 21, 8, steel, 0.74)
        hatch(-4, 32 * s, 4, 10, armor)
        hatch(-4, 32 * s, 4.48, 6.1, gold)
        vent(-4, 32 * s, 5, 6, 4, 9)
        for dx in sides:
            tile(-4 + 8 * dx, 32 * s, 4.64, 1.87, 9, silver, 1.1)


def sponson():
    for s in sides:
        wing(s, [(-12, 8), (-8, 23), (16, 27), (6, 9)], 0, 3, dark)
        wing(s, [(-9, 12), (-6, 21), (13, 25), (6, 12)], 1.6, 0.8, armor)
        hatch(0, 19 * s, 2, 3.4, orange)
        for j in sides:
            tube((0, 19 * s + j, 2.53), (18, 19 * s + j, 2.53), 0.6, steel, 0.39)
        tile(3, 19 * s, 3.48, 7, 4, silver, 1.21)


def booster():
    block(1, 0, 0, 8, 18, 4, dark)
    for s in sides:
        engine(-20, 8 * s, 0, 3.8, silver)
        tile(-5, 8 * s, 4.5, 7, 4, teal, 0.7)
        vent(-5, 8 * s, 4.56, 5, 3, 7)


def spinal(lance):
    y = -4.5
    end = 124 if lance else 100
    tube((17, y, 0), (end, y, 0), 1.67, steel, 0.72)
    for x in range(28, end - 4, 8):
        tube((x, y, 0), (x + 6, y, 0), 2.16 if lance else 2.54, navy if lance else brass)
        for i in range(4):
            a = x + i * 1.46
            tube((a, y, 0), (a + 0.42, y, 0), 2.3 if lance else 2.71, silver if lance else dark)
        tube((x + 6, y, 0), (x + 6.5, y, 0), 1.65, blue if lance else hot)
    hull([(14, 1, 1), (18, 3, 3), (31, 2, 2)], armor, y)
    vent(22, y, 2.84, 6, 2.12, 9)


def belt(composite):
    width = 27 if composite else 22
    for s in sides:
        wing(s, [(-25, 4), (-21, width), (14, width - 1), (22, 5)], 0, 3, dark)
        for i in range(5):
            x = -17 + 7 * i
            tile(x, s * (width - 5), 2.1, 6.87, 9.7, silver if composite else steel, 1.2)
            tile(x, s * (width - 2), 2.26, 6.76, 2.6, navy if composite else armor)
            vent(x, s * (width - 6), 2.12, 3.82, 3.2, 6)
        if composite:
            machinery(0, 15 * s, 1.6, 34, 3)


fittings = {
    "mast": mast,
    "blister": blister,
    "sponson": sponson,
    "booster": booster,
    "lance": lambda: spinal(True),
    "coil": lambda: spinal(False),
    "plate": lambda: belt(False),
    "composite": lambda: belt(True),
}
