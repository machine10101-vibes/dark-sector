"""Transparent yard layers and their matching flight meshes, in ship metres."""

from models import armor, gold, navy, orange, sides, teal, wing
from studio import (
    black,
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
    white,
)


def mast():
    hull([(43, 1, 1), (46, 2, 1.6), (52, 1.3, 1.2)], teal)
    tile(47, 0, 1.72, 4, 2.2, white, 0.55)
    vent(47, 0, 1.75, 2.4, 1.3, 5)
    tube((50, 0, 0), (78, 0, 0), 0.94, silver, 0.23)
    for x, r in [(51, 1.48), (57, 1.22), (67, 0.94), (75, 0.72)]:
        tube((x, 0, 0), (x + 1.6, 0, 0), r, teal)
        tube((x + 1.6, 0, 0), (x + 2, 0, 0), r, blue)
        tube((x, 0, 0), (x + 0.35, 0, 0), r * 1.1, brass)
    for s in sides:
        wing(s, [(53, 0.5), (57, 2.5), (63, 2.5), (58, 0.5)], 0, 0.58, dark)
        tube((57, s * 2.5, 0), (67, s * 2.5, 0), 0.46, silver, 0.13)
        tube((57, s * 2.5, 0), (58, s * 2.5, 0), 0.48, teal)


def blister():
    # Two raised saddles clear the Barn's widest composite rails.
    for s in sides:
        y = 43 * s
        for x in (-10, 4):
            block(x, 30 * s, 4.25, 4, 17, 2.1, dark)
            tile(x, 30 * s, 5.62, 3.6, 15, gold, 0.6)
            vent(x, 29 * s, 5.67, 2.4, 5, 5)
        block(-3, y, 0, 24, 18, 9, dark, 0.52)
        block(-3, y, 0, 23.6, 17.5, 10.2, steel, 0.52)
        # Ribbed loading doors face outboard; inspection lights on both ends.
        block(-3, y + s * 9, 0, 13, 0.64, 7.6, black)
        for i in range(7):
            block(-3, y + s * 9.3, i - 3, 11.6, 0.34, 0.78, armor if i else gold)
        for dx in sides:
            x = -3 + dx * 8.6
            block(x, y, 0, 2.7, 17.8, 10.6, gold, 0.85)
            tile(x, y, 5.51, 2.3, 11, silver)
            block(-3 + dx * 12, y, 0, 0.48, 8, 7, dark)
            for i in range(-2, 3):
                block(-3 + dx * 12.25, y + 1.35 * i, 0, 0.35, 0.98, 5.8, silver)
                block(-3 + dx * 12.45, y + 1.35 * i, 1.95, 0.13, 0.68, 0.42, hot if i else gold)
            for dy in sides:
                block(x, y + dy * 7, 5.32, 1.9, 0.5, 0.18, hot)
        hatch(-3, y, 5.1, 7, armor)
        hatch(-3, y, 5.56, 4.6, gold)
        vent(-3, y, 6.06, 4, 2.8, 8)
        for dy in sides:
            machinery(-3, y + dy * 7.55, 5.14, 13, 1.6)


def sponson():
    # Forward of the corvette's wide aft belt, below the existing deck details.
    for s in sides:
        wing(s, [(13, 6), (15, 22), (33, 26), (26, 6)], -0.9, 3, dark)
        wing(s, [(14, 9), (16, 21), (32, 25), (26, 9)], 0.92, 0.82, armor)
        wing(s, [(16, 21), (16, 19), (31, 22), (32, 25)], 1.36, 0.18, orange)
        vent(18, s * 11, 1.37, 4, 2.4, 8)
        hatch(21, 16 * s, 1.33, 4.4, orange)
        for j in sides:
            y = 16 * s + j
            tube((21, y, 2.48), (39, y, 2.48), 0.72, steel, 0.42)
            tube((26, y, 2.48), (31, y, 2.48), 0.8, dark)
            tube((37, y, 2.48), (39, y, 2.48), 0.62, orange)
        tile(23, 16 * s, 3.46, 8, 4.2, silver, 1.8)
        vent(22, 16 * s, 3.5, 3, 1.6, 5)


def booster():
    # The origin is the original jet plane. Keep the centre drives unobstructed.
    for s in sides:
        y = 10 * s
        engine(-15, y, 0, 2.85, silver)
        tube((-1.4, y, 0), (1.5, y, 0), 3.96, dark, 3.45)
        tube((-1, y, 0), (-0.6, y, 0), 3.98, brass)
        tile(-4.5, y, 3.45, 5.6, 3.7, teal, 0.8)
        vent(-4.5, y, 3.51, 3.7, 2.5, 7)
        for j in sides:
            block(-4.5, y + j * 2.28, 2.56, 5.2, 0.46, 0.63, brass)
            block(-4.5, y + j * 2.28, 2.9, 3.6, 0.22, 0.13, blue)


def spinal(lance):
    # Local origin on the dorsal shoe. Shorter than the first generation so
    # the ship, not the fitting, remains the biggest shape in the bay.
    end = 72 if lance else 56
    color, light = (navy, blue) if lance else (brass, hot)
    block(6, 0, -1.65, 12, 5.8, 2.7, dark, 0.52)
    hull([(0, 1.6, 1), (3, 3.4, 2.6), (12, 3, 2.4), (17, 1.8, 1.7)], armor)
    tile(7, 0, 2.71, 8, 3.4, color, 0.67)
    vent(6, 0, 2.76, 4.2, 2.1, 7)
    for s in sides:
        tube((4, s * 3, 0), (14, s * 2.28, 0), 0.47, color)
        block(7, s * 2.46, 1.55, 5, 0.26, 0.29, light)
    tube((14, 0, 0), (end, 0, 0), 1.67, steel, 0.84)
    for x in range(16, end - 4, 8):
        r = (2.12 if lance else 2.42) - (x - 16) * 0.013
        tube((x, 0, 0), (x + 6, 0, 0), r, color)
        for i in range(4):
            a = x + i * 1.46
            tube((a, 0, 0), (a + 0.42, 0, 0), r + 0.13, silver if lance else dark)
        tube((x + 6, 0, 0), (x + 6.5, 0, 0), r - 0.15, light)
    tube((end - 1.5, 0, 0), (end + 1, 0, 0), 1.42, dark, 1.15)
    tube((end + 1, 0, 0), (end + 1.1, 0, 0), 0.84, light)


def belt(start, end, inside, outside, count, trim, composite):
    """Each ship has a different run of clear flank between drives and bow."""
    width = outside + (2 if composite else 0)
    pitch = (end - start) / count
    for s in sides:
        wing(s, [(start - 2, inside), (start, width - 2), (end, width - 2), (end + 3, inside)], -0.6, 2.8, dark)
        for i in range(count):
            x = start + (i + 0.5) * pitch
            y = s * (width - 3.1)
            if trim == teal:
                # The Needle has a longer gap between radiator and armor.
                block(x, s * 10.6, 0.93, pitch - 0.6, 5.1, 0.48, steel)
                for j in sides:
                    block(x + j * 1.7, s * 10.6, 1.22, 0.68, 5.1, 0.31, brass)
            block(x, y, 0, pitch - 0.1, 6.2, 4.2, steel, 0.42)
            tile(x, y, 2.32, pitch - 0.36, 5.6, silver if composite else armor, 0.44)
            tile(x, y + s * 1.64, 2.46, pitch - 0.55, 1.62, navy if composite else trim)
            vent(x, y - s * 0.93, 2.38, pitch * 0.52, 1.85, 6)
            block(x, y + s * 3.1, 0, pitch * 0.74, 0.36, 2.3, dark)
            for j in (-1, 0, 1):
                block(x + j * 1.3, y + s * 3.3, 0, 0.87, 0.24, 1.85, trim if j == 0 else silver)
        if composite:
            machinery((start + end) / 2, (width - 7.18) * s, 0.85, end - start, 1.8)


fittings = {
    "mast": mast,
    "blister": blister,
    "sponson": sponson,
    "booster": booster,
    "lance": lambda: spinal(True),
    "coil": lambda: spinal(False),
}

for prefix, profile in {
    "": (-22, 13, 4, 19, 5, teal),  # Needle
    "anvil_": (-18, 14, 20, 31, 4, gold),
    "kestrel_": (-16, 9, 10, 22, 4, orange),
}.items():
    fittings[prefix + "plate"] = lambda p=profile: belt(*p, False)
    fittings[prefix + "composite"] = lambda p=profile: belt(*p, True)
