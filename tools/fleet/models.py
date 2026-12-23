"""Individual hull plans. Workboats are modelled at shipyard scale, then reduced."""

from math import cos, sin, tau

from studio import (
    black,
    block,
    blue,
    brass,
    canopy,
    dark,
    disc,
    engine,
    glass,
    groups,
    hatch,
    hot,
    hull,
    machinery,
    material,
    mint,
    red,
    silver,
    slab,
    stamp,
    steel,
    tile,
    tube,
    vent,
    white,
)

teal = material("Petrol", "598288", 0.34)
orange = material("Oxide", "ba6248", 0.38)
gold = material("Ochre", "cf9c52", 0.31)
scarlet = material("Crimson", "a73932", 0.41)
sage = material("Laurel", "728b81", 0.33)
navy = material("Cobalt", "4e6486", 0.42)
armor = material("Fleet grey", "aaaba9", 0.54)
decal = material("Stencil", "ffffff", 0.12, 0.19, 0.32)
sides = (-1, 1)


def wing(side, points, z, thickness, paint):
    slab([(x, side * y) for x, y in points], z, thickness, paint, 0.12)


def nav(x, y, z):
    disc(x, y, z, 0.34, 0.18, black)
    disc(x, y, z + 0.18, 0.23, 0.16, red if y > 0 else mint, 0.13)


def bridge(x, z, k, number, paint):
    """Stepped conning deck, slit windows, radomes and communication lattice."""
    for dx, h, l, w, d, mat in [
        (0, 0, 14, 7, 2, armor),
        (-0.6, 1.35, 11.6, 6, 1.14, silver),
        (-1, 2.2, 9.4, 5.6, 0.81, steel),
        (-1.7, 3.4, 6, 4.6, 1.86, armor),
        (2.1, 3.26, 4.6, 5.3, 1.52, silver),
        (2.5, 4.3, 4.5, 6, 0.65, glass),
        (2.45, 4.84, 4.9, 6.3, 0.48, silver),
        (-2.4, 4.96, 3.6, 3.8, 1.56, dark),
    ]:
        block(x + dx * k, 0, z + h * k, l * k, w * k, d * k, mat, 0.48)
    for s in sides:
        for i in range(6):
            block(x + (1.36 + 0.46 * i) * k, 3 * s * k, z + 4.31 * k, 0.085 * k, 0.1 * k, 0.68 * k, steel)
        block(x - 1.6 * k, s * 3.53 * k, z + 0.27 * k, 3 * k, 0.1 * k, 0.56 * k, paint)
        for i in range(3):
            disc(
                x + 3 * k,
                s * 1.75 * k,
                z + (5 + i * 0.34) * k,
                (0.84 - i * 0.13) * k,
                0.36 * k,
                white,
                (0.8 - i * 0.21) * k,
            )
    stamp(number, x - 2.34 * k, -1.92 * k, z + 5 * k, 1.61 * k, decal, tau / 4)
    vent(x - 5.44 * k, 0, z + 2 * k, 1.7 * k, 3.1 * k, 6)
    for i in range(3):
        block(x - 2.9 * k, 0, z + (6.2 + i * 1.51) * k, 1.14 * k, (7 - i) * k, 0.29 * k, steel)
        for s in sides:
            tube(
                (x - 2.9 * k, s * (3 - i * 0.5) * k, z + (6 + i * 1.51) * k),
                (x - 3.15 * k, s * (3 - i * 0.5) * k, z + (7.5 + i * 1.71) * k),
                0.09 * k,
                armor,
            )
    tube((x - 2.4 * k, 0, z + 5 * k), (x - 3.8 * k, 0, z + 12.6 * k), 0.65 * k, armor, 0.18 * k, 8)
    tube((x - 1.8 * k, 0, z + 5 * k), (x - 2.2 * k, 0, z + 10.8 * k), 0.18 * k, steel)
    block(x - 3.34 * k, 0, z + 9.96 * k, 0.55 * k, 3.5 * k, 1.2 * k, dark)
    for i in range(7):
        block(x - 3.05 * k, (i - 3) * 0.45 * k, z + 9.96 * k, 0.12 * k, 0.16 * k, k, silver)


def belt(start, end, beam, height, count, number, paint):
    """Stack independent sloped armour courses around a recessed docking seam."""
    length = (end - start) / count
    for i in range(count):
        x = start + length * (i + 0.5)
        w = beam * (1 if i in (0, count - 1) else 1.065)
        h = height * (0.86 if i in (0, count - 1) else 1)
        hull([(x + d * (length / 2 - 0.05), w - 0.25, h) for d in sides], dark)
        for s in sides:
            for tier in sides:
                # Build in panel coordinates, then pitch onto this flank.
                first = {b: len(items) for b, items in groups.items()}
                angle = -s * (1.32 if tier == 1 else 1.82)
                y0, z0 = s * (w - 0.36), tier * h * 0.52
                block(x, 0, -0.88, length - 0.2, h * 0.98, 1.76, silver if tier == 1 else armor, 0.18)
                for j in range(8):
                    xx = x + (j - 3.5) * length * 0.11
                    block(xx, 0, 0.02, 0.042, h * 0.89, 0.055, steel)
                for j in sides:
                    block(x + j * length * 0.415, 0.04 * h, 0.044, length * 0.068, h * 0.71, 0.085, armor)
                    for m in range(3):
                        block(
                            x + j * length * 0.415,
                            (m - 1) * h * 0.2,
                            0.102,
                            length * 0.054,
                            0.12 * h,
                            0.06,
                            paint if m == 1 else silver,
                        )
                if i == count - 1 or i % 3 == 0:
                    for j in sides:
                        block(
                            x + j * length * 0.236, 0.06 * h, 0.09, 0.154 * length, 0.42 * h, 0.19, dark, 0.58
                        )
                    block(x, 0, 0.08, 0.31 * length, 0.72 * h, 0.17, steel, 0.24)
                    if i == count - 1 and tier > 0 and s < 0:
                        stamp(number, x, y0 - 0.19, z0, min(length * 0.21, h * 0.63), decal, angle)
                    else:
                        vent(x, 0, 0.23, length * 0.2, h * 0.29, 5)
                else:
                    block(x, 0, 0.12, length * 0.68, h * 0.52, 0.46, armor, 0.65)
                    for j in range(3):
                        block(
                            x + (j - 1) * length * 0.13,
                            0,
                            0.48,
                            length * 0.078,
                            h * 0.35,
                            0.45,
                            paint if j == 1 else steel,
                        )
                    for j in sides:
                        block(x + j * 0.27 * length, 0, 0.42, length * 0.2, h * 0.46, 0.55, silver, 0.72)
                for b, items in groups.items():
                    for verts, _, _ in items[first.get(b, 0) :]:
                        for n, (u, v, t) in enumerate(verts):
                            verts[n] = (
                                u,
                                y0 + v * cos(angle) - t * sin(angle),
                                z0 + v * sin(angle) + t * cos(angle),
                            )
            tile(x, s * (w - 2.02), h + 0.11, length - 0.3, 3.28, armor, 1.48)
            vent(x - 1, s * (w - 2.02), h + 0.13, length * 0.34, 1.7, 6)
            for j in sides:
                for r, mat in [(0.51, steel), (0.34, black)]:
                    tube(
                        (x + j * 0.6, s * (w - 0.5), 0),
                        (x + j * 0.6, s * (w + (0.21 if mat == black else 0.2)), 0),
                        r,
                        mat,
                    )
        tile(x, 0, h + 0.07, length - 0.32, (w - 3.5) * 2, armor, 0.42)


def vesper():
    # Suspended radiator banks between the spine and outboard ion drives.
    hull(
        [(-33, 2.8, 2), (-19, 4.8, 3.6), (11, 5.3, 3.7), (27, 4, 2.7), (41, 1.5, 1.35), (52, 0.18, 0.24)],
        dark,
    )
    engine(-40, 0, 0, 3.22, teal)
    for s in sides:
        wing(s, [(-30, 1), (-32, 8), (-24, 10), (6, 6), (15, 2)], -0.25, 1.55, steel)
        for i in range(11):
            x = -26 + 2.5 * i
            wing(s, [(x, 3), (x - 3, 9 - i * 0.22), (x - 1.1, 9 - i * 0.22), (x + 2, 3)], 0.65, 0.8, black)
            tube((x, 3 * s, 1.08), (x - 2.5, (8.6 - i * 0.22) * s, 1.08), 0.115, brass)
        engine(-36, 8 * s, 0, 1.69, white)
        hull([(-30, 1.8, 1.65), (-24, 2, 2), (-14, 1.6, 1.6), (6, 0.28, 0.4)], silver, 8 * s)
        tile(-27, s * 8, 2.1, 3.6, 1.72, white, 0.5)
        nav(-26, 9 * s, 1.65)
        for i in range(3):
            x = 1 + 5 * i
            wing(s, [(x, 3), (x - 2, 9.6 - i), (x + 1.6, 9.6 - i), (x + 4.5, 3)], 0.6, 0.8, teal)
            wing(
                s,
                [(x - 1.8, 9 - i), (x - 2, 9.6 - i), (x + 1.6, 9.6 - i), (x + 1.9, 9 - i)],
                1.02,
                0.1,
                white,
            )
        for i in range(5):
            x = -23 + 7 * i
            hull(
                [(x, 1.45, 1.35), (x + 5.6, 1.42, 1.35), (x + 6.8, 1.2, 1)],
                teal if i != 1 else white,
                s * 3.55,
                1.68,
            )
            block(x + 2.1, 4.94 * s, 1.7, 2, 0.12, 0.18, blue)
        machinery(-7, 2.15 * s, 3.6, 27, 1.24)
        hull([(11, 1.78, 1.7), (23, 1.5, 1.5), (36, 0.15, 0.42, -1)], white, s * 3, 1.12)
        tube((22, 3.5 * s, 0.4), (43, 3.5 * s, 0.4), 0.165, steel, 0.055)
    hull([(-27, 2.6, 1.9), (-21, 2, 2.1), (8, 1.7, 2.1), (22, 1, 1.3)], teal, 0, 2.42)
    for i in range(5):
        tile(-18 + i * 5.5, 0, 4.68, 5.4, 1.94, white)
    hatch(-10, 0, 4.7, 1.2, teal)
    vent(-22, 0, 4.56, 3.4, 2.1, 7)
    hull([(6, 2, 1), (12, 3.5, 2.16), (24, 3, 2), (36, 1.9, 1, -0.76), (49, 0.22, 0.3, -1.45)], silver, 0, 2)
    belt(6, 34, 5.42, 4.26, 3, "07", teal)
    bridge(11, 3.96, 0.78, "07", teal)
    stamp("07", 29, 0, 3.85, 2.7, decal)
    tube((29, 0, 3.7), (48, 0, 0.94), 0.32, silver, 0.09)
    disc(50, 0, 0.39, 0.26, 0.19, blue)


def anvil():
    hull([(-28, 12, 4), (-19, 19, 5), (12, 19, 5), (22, 12, 4), (25, 7, 2)], dark)
    belt(-19, 14, 23.1, 5.46, 3, "31", gold)
    for y in (-12, -4, 4, 12):
        engine(-34, y, 0, 3.43, orange, hot)
        machinery(-18, y, 4.88, 6, 5)
    for s in sides:
        hull([(-24, 3.5, 3), (-17, 3.9, 4.4), (11, 3.9, 4.4), (18, 2.9, 3.1)], steel, 17.5 * s)
        for i in range(3):
            x = -12 + i * 10
            # Cargo pods with transverse straps, recessed doors and lift points.
            block(x, 11.9 * s, 4, 9.6, 14.5, 6.8, black, 0.25)
            block(x, 11.9 * s, 5, 9.22, 14, 5.8, armor if i != 1 else gold, 0.24)
            tile(x, 11.9 * s, 8.08, 6.6, 10.8, silver if i != 1 else armor)
            for j in sides:
                block(x + 3.48 * j, 11.9 * s, 5.1, 0.58, 14.54, 6.3, dark)
                block(x + 3.48 * j, 11.9 * s, 8.31, 0.43, 13.3, 0.2, silver)
            for j in range(5):
                block(x + 1, (9 + j) * s, 8.16, 2.8, 0.37, 0.17, dark)
            stamp("B" + str(i + 1), x, 15.3 * s, 8.11, 1.65, white)
            tile(x, 21 * s, 4.64, 9.5, 4.25, white if i == 0 else orange, 0.6)
            vent(x, 21 * s, 4.68, 5.6, 2.48, 9)
        nav(11, 22 * s, 4.64)
        hull([(14, 3.5, 3), (17, 4.1, 4.5), (21, 3.9, 4), (23, 2, 2)], gold, s * 12, 1)
        block(18, 12 * s, 5.38, 3.9, 3.4, 0.62, dark)
        for j in range(3):
            block(18, (11 + j) * s, 5.71, 3, 0.45, 0.11, white)
        for i in range(7):
            block(24, (2 + i) * s, 2, 0.68, 0.64, 0.74, blue)
    block(-2, 0, 5, 32, 7.64, 2.24, steel)
    machinery(-4, 0, 6.2, 26, 5.4)
    for i in range(12):
        block(-15 + 2 * i, 0, 6.7, 1.2, 2.5, 0.28, silver)
    hatch(-19, 0, 5.2, 3.15, gold)
    hull([(8, 6, 3), (14, 9, 4), (21, 9, 3.5), (26, 6, 1.5, -1)], white, 0, 4)
    hull([(13, 6, 1), (18, 8, 2), (22, 7, 1), (24, 4, 0.3, -0.7)], glass, 0, 7)
    bridge(14, 8.84, 1, "31", gold)
    for i in range(6):
        block(22, (i - 2.5) * 1.95, 7.8, 0.3, 1.25, 0.3, blue)
    # Offset loading derrick.
    hatch(-16, -5, 8.32, 1.74, dark)
    tube((-16, -5, 8.55), (-16, -5, 12), 0.74, steel)
    for i in sides:
        tube((-16, -5 + i * 0.5, 12), (-8, -16 + i * 0.5, 11), 0.32, gold)
    tube((-16, -5, 12), (-11, -11, 13), 0.18, dark)
    tube((-11, -11, 13), (-8, -16, 11), 0.18, dark)
    tube((-8, -16, 11), (-8, -16, 8.65), 0.14, black)


def kestrel():
    hull([(-17, 6, 2), (-9, 10, 4.6), (9, 8, 4.8), (29, 4, 2), (48, 0.24, 0.3)], dark)
    belt(-16, 12, 13.3, 5.1, 2, "09", orange)
    belt(12, 41, 7.48, 5.25, 2, "09", orange)
    for s in sides:
        wing(s, [(-19, 1), (-25, 13), (-7, 17), (25, 4), (14, 1)], 0, 3.2, dark)
        engine(-28, 9 * s, 0, 3.46, steel)
        hull([(-19, 4, 3), (-13, 5.3, 4), (-5, 5.3, 4), (16, 1, 1)], silver, s * 9)
        wing(s, [(-21, 13), (-26, 18), (-10, 16), (6, 11), (-8, 10)], 2, 1.2, armor)
        wing(s, [(-16, 5), (-19, 11), (-8, 14), (13, 8), (22, 3)], 3.7, 1.48, steel)
        wing(s, [(-14, 5), (-16, 10), (-8, 12.5), (14, 6), (16, 4)], 4.49, 0.42, silver)
        wing(s, [(-11, 5), (-13, 11), (-9, 12), (-7, 5)], 4.76, 0.14, orange)
        wing(s, [(-6, 5), (-8, 12), (-7.25, 12), (-5.25, 5)], 4.76, 0.14, white)
        vent(-1, 7.5 * s, 4.73, 6, 2.6, 9)
        nav(-16, 12 * s, 4.35)
        machinery(-6, 4 * s, 4.63, 16, 1.4)
        hull([(4, 2, 1), (10, 2.36, 2), (22, 1.52, 1, -0.8), (34, 0.25, 0.35, -1.9)], silver, 4.8 * s, 2.55)
        tube((8, 7.15 * s, 1.62), (28, 7.15 * s, 1.62), 0.54, dark, 0.35)
        tube((16, 7.15 * s, 1.62), (23, 7.15 * s, 1.62), 0.72, orange)
    hull(
        [(-16, 3, 1.3), (-6, 4, 2.45), (14, 3.6, 2.45), (30, 2, 1, -2), (47, 0.26, 0.2, -3.3)], silver, 0, 3.6
    )
    bridge(4, 6, 1.14, "09", orange)
    for i in range(4):
        tile(-10 + 3.4 * i, 0, 6.22, 3.34, 4.4, steel if i else orange, 0.66)
    hatch(-4, 0, 6.26, 1.76, orange)
    stamp("09", 35, 0, 4.61, 3.68, decal)
    for s in sides:
        machinery(0, 7 * s, 5.2, 18, 3.5)
        tile(-6, 10 * s, 5.48, 4, 2.36, orange)
        block(19, s * 2, 5.5, 10, 2.68, 1.06, silver, 0.5)
        tube((18, s * 2, 6), (32, s * 2, 6), 0.52, dark, 0.31)
    hatch(-11, 0, 5.8, 2.5, steel)


def skiff(number="17"):
    # A salvaged central pod with two deliberately mismatched outriggers.
    engine(-16, 0, 0, 2.75, scarlet, hot)
    hull([(-11, 4, 2.3), (-4, 5.6, 3.1), (6, 4, 2.55), (17, 1.45, 1), (22, 0.12, 0.2)], scarlet)
    canopy(2, 0, 2.63, 8.4, 2.3, brass)
    for s in sides:
        wing(s, [(-9, 2), (-14, 9), (-1, 8), (12, 2)], 0, 1.45, dark)
        for i in range(5):
            tube((-8 + i * 2, 3 * s, 1.1), (-11 + i * 2, 8 * s, 1.1), 0.29, steel)
        wing(s, [(-8, 7), (-3, 10), (15, 6), (8, 4)], 1.26, 0.97, scarlet if s > 0 else steel)
        for i in range(3):
            x = -3 + 2 * i
            wing(
                s, [(x, 6), (x + 1, 8.7 - i * 0.36), (x + 2, 8.5 - i * 0.36), (x + 0.7, 6)], 1.8, 0.15, white
            )
        tube((3, 5 * s, 1.1), (18, 5 * s, 0.6), 0.69, black, 0.06, 8)
        nav(10, 6 * s, 1.75)
    machinery(-3, 0, 3, 8, 4.8)
    for i in range(4):
        block(-7 + i * 2, 0, 3.54, 0.65, 5, 0.48, scarlet)
    engine(-15, -8, 0, 1.86, steel, hot)
    hull([(-9, 1, 1), (-7, 1.9, 2), (-3, 1.7, 1.7), (4, 0.2, 0.2)], scarlet, -8)
    hatch(-2, 2.3, 3.53, 1.34, brass)
    tube((-12, 8, 1), (-3, 8, 1), 1.28, brass)
    for i in range(4):
        tube((-12 + 2 * i, 8, 1), (-11.4 + 2 * i, 8, 1), 1.41, black)
    wing(1, [(-10, 4), (-12, 7), (-4, 6), (4, 3)], 2, 0.74, scarlet)
    belt(-8, 9, 5.3, 3.4, 2, number, scarlet)
    bridge(-2, 3.72, 0.51, number, scarlet)
    if number == "18":
        # Twin split vanes with a stripped-back central service well.
        for side in sides:
            wing(side, [(-12, 7), (-14, 13), (-2, 11), (12, 5)], 2, 1.25, black)
            wing(side, [(-11, 7), (-13, 12.6), (-4, 10.7), (8, 5)], 2.68, 0.22, scarlet)
            wing(side, [(-9, 7), (-11, 12), (-9, 11.6), (-7, 7)], 2.82, 0.14, white)
            vent(-4, side * 8, 2.86, 3.9, 1.44, 6)
            nav(-12, side * 12, 2.7)
        machinery(11, 0, 2.14, 6, 2.85)
    elif number == "19":
        # A heavy scavenger's welded port pontoon and patched bow.
        hull([(-11, 1.4, 1), (-7, 3, 2.5), (8, 3, 2.5), (14, 1.4, 1)], dark, 9, 1)
        tile(0, 9, 3.7, 14, 3.8, scarlet, 0.82)
        for x in (-4, 0, 4):
            hatch(x, 9, 3.72, 1.56, brass)
        hull([(8, 2.2, 1), (11, 4, 1.62), (18, 2.25, 0.92), (21, 0.72, 0.35)], silver, 0, 1.1)
        tile(12, 0, 2.81, 4.5, 3.85, scarlet, 0.62)
        vent(12, 0, 2.83, 3, 2, 5)
        block(-5, -8, 2.34, 8, 2.2, 0.6, scarlet)


def cutter(number="52"):
    hull([(-18, 6, 3), (-12, 10, 4.5), (7, 10, 4.5), (23, 6, 3), (30, 2, 1.3)], sage)
    belt(-15, 16, 12.3, 4.86, 3, number, sage)
    engine(-24, 0, 0, 3.6, sage)
    for s in sides:
        engine(-21, 8 * s, 0, 2.22, white)
        hull([(-14, 3, 2), (-8, 4.4, 3.1), (9, 4.1, 3), (18, 1.2, 1)], white, 8 * s)
        for i in range(4):
            tile(-10 + i * 5, 8 * s, 3.43, 4.92, 4.38, sage if i != 1 else white, 0.65)
            block(-10 + i * 5, 12.36 * s, 0, 3.2, 0.18, 0.32, blue)
        machinery(-2, 5 * s, 4.5, 18, 1.9)
        wing(s, [(7, 4), (10, 10), (23, 4), (26, 1)], 2.83, 0.9, sage)
        wing(s, [(11, 4), (13, 8), (15, 7), (13, 4)], 3.34, 0.15, white)
        nav(8, 10 * s, 3.32)
    hull([(-17, 4, 2), (-9, 5.4, 2.71), (5, 5.4, 2.7), (17, 4, 1.3), (24, 1, 0.4, -1)], white, 0, 3.32)
    hatch(1, 0, 6, 4.6, sage)
    for i in range(8):
        disc(1, 0, 6.4 + i * 0.3, (9 - i) ** 0.5, 0.31, glass, (8 - i) ** 0.5)
    vent(-9, 0, 6.1, 6, 4, 8)
    bridge(-7, 5.88, 0.81, number, sage)
    canopy(11, 0, 5.1, 7, 3, sage)
    block(24, 0, 3, 4.5, 4, 1.1, dark, 0.42)
    hatch(24, 0, 3.55, 1.76, white)
    disc(24, 0, 4.02, 0.8, 0.32, blue, 0.64)
    stamp("VC  " + number, 6.7, 0, 6.04, 1.2, dark)
    if number == "53":
        # Long-range patrol refit: swept aerial pods and blue identification bars.
        for side in sides:
            wing(side, [(-14, 9), (-11, 16), (2, 15), (17, 8)], 1.28, 2.4, navy)
            hull([(-12, 1, 1), (-6, 2.5, 2.2), (1, 2.2, 2.2), (12, 0.86, 0.86)], white, side * 14, 2.12)
            tile(-3, side * 14, 4.5, 7, 2.3, navy, 0.56)
            tube((7, side * 14, 2.2), (21, side * 14, 2.2), 0.38, silver, 0.09)
            block(0, side * 9, 5.22, 9.6, 3.68, 0.67, navy)
            for i in range(3):
                block(2 * i - 2, side * 9, 5.6, 0.92, 3, 0.17, white)
            nav(10, side * 14, 3.12)
        hatch(19, 0, 4.28, 2.76, navy)


def survey_probe():
    # Solar vanes and a segmented spectrometer.
    engine(-19, 0, 0, 2.8, white)
    tube((-11, 0, 0), (14, 0, 0), 3.14, brass, 1.65)
    for i in range(6):
        x = -9 + i * 3.32
        tube((x, 0, 0), (x + 2.72, 0, 0), 3.6 - i * 0.21, white if i % 3 else teal)
    for s in sides:
        tube((-3, 0, 0), (-3, 13 * s, 0), 0.84, steel)
        block(-3, 9.7 * s, 0, 12.5, 7.5, 0.66, silver)
        for i in range(6):
            for j in range(3):
                block(-8 + i * 2, (7.36 + j * 2.34) * s, 0.38, 1.87, 2.23, 0.24, navy)
        nav(-8, 13 * s, 0.49)
        tube((1, 3 * s, 0), (19, 3 * s, 0), 0.29, brass, 0.07)
    hatch(-5, 0, 3.36, 2.31, black)
    disc(-5, 0, 3.84, 1, 0.66, blue, 0.7)
    for x, r, mat in [(10, 2, steel), (12, 3.7, teal), (13, 4, white), (14, 3.1, glass), (15, 1.77, blue)]:
        tube((x, 0, 0), (x + 1, 0, 0), r, mat)
    tube((16, 0, 0), (27, 0, 0), 0.38, silver, 0.12)
    stamp("P3", 2, 0, 3.01, 1.83, dark)


def harvest_drone():
    hull([(-15, 7, 3), (-9, 10, 5), (4, 9, 5), (9, 5, 3)], silver)
    belt(-10, 5, 10, 3.25, 2, "28", gold)
    for s in sides:
        engine(-19, s * 6, 0, 3.1, dark, hot)
        block(-1, 9 * s, 1, 15, 4.1, 4.8, dark, 0.54)
        tile(-1, 9 * s, 3.62, 12.7, 3.5, gold, 0.4)
        vent(0, 9 * s, 3.62, 6, 2, 7)
        for x, y in [(6, 9), (15, 11)]:
            tube((x, y * s, -2), (x, y * s, 3), 2.21, steel)
            hatch(x, y * s, 3, 2, gold)
        wing(s, [(5, 7.5), (5, 10.4), (16, 12.2), (16, 9.8)], 0, 4, orange)
        wing(s, [(13, 11), (18, 11), (22, 4), (18, 5), (15, 8)], 0, 3.4, dark)
        wing(s, [(17, 10), (18, 10), (21, 5), (19, 6)], 1.76, 0.34, gold)
        tube((8, s * 7, 2), (14, s * 9, 2), 0.42, silver)
    machinery(-6, 0, 5, 6, 8)
    hatch(1, 0, 5, 4.6, dark)
    disc(1, 0, 5.46, 2.56, 1.24, glass, 1.8)
    disc(1, 0, 6.72, 1.34, 0.24, hot)
    block(9, 0, 0, 2.6, 8, 4, black)
    for i in range(4):
        block(10.2, i * 1.8 - 2.7, 1, 0.34, 1.26, 0.46, hot)


def salvage_tender():
    block(-9, 0, 0, 20, 25, 6, dark, 0.52)
    block(4, 0, -2, 21, 17, 2, black)
    for i in range(10):
        block(-2 + i * 1.8, 0, -0.92, 1, 17, 0.36, steel)
    for s in sides:
        engine(-23, 8 * s, 0, 3.6, orange, hot)
        hull([(-14, 3, 3), (-6, 4, 4), (13, 3.4, 3.8), (22, 2, 2)], silver, 11 * s)
        for i in range(4):
            tile(-5 + i * 5, 11 * s, 4.2, 4.88, 4.2, orange if i == 2 else armor, 0.78)
        block(19, s * 10, 0, 5, 7, 6, steel, 0.35)
        vent(19, 10 * s, 3, 3, 4, 6)
        tube((-6, s * 7, 3), (17, s * 7, 3), 0.42, brass)
        nav(20, s * 13, 3)
    block(-9, 0, 3, 12, 14, 4.32, white, 0.45)
    canopy(-10, 0, 5.12, 7, 5, dark)
    bridge(-12, 5.58, 0.53, "86", orange)
    hatch(-12, -8, 4, 3, orange)
    tube((-12, -8, 4), (-12, -8, 10), 1.1, steel)
    for s in sides:
        tube((-12, -8 + s, 10), (9, 0 + s, 8), 0.66, gold)
    tube((-12, -8, 10), (-8, -6, 14), 0.61, steel)
    tube((-8, -6, 14), (9, 0, 8), 0.23, dark)
    tube((9, 0, 8), (9, 0, 2), 0.21, steel)
    disc(9, 0, 1, 2.1, 1, gold)


def away_shuttle():
    hull([(-17, 6, 3), (-12, 8, 4.8), (8, 8, 5), (15, 6, 3.8), (19, 3, 2)], white)
    belt(-10, 8, 9, 3.38, 2, "12", sage)
    for s in sides:
        wing(s, [(-12, 4), (-19, 16), (-12, 16), (7, 6)], -1, 1.6, sage)
        wing(s, [(-17, 13), (-19, 16), (-12, 16), (-7, 13)], -0.12, 0.28, white)
        engine(-21, 7 * s, 0, 2.88, sage)
        hull([(-11, 2, 2), (-7, 2.4, 2.55), (5, 2.4, 2.55), (10, 0.9, 0.84)], silver, 8 * s)
        for i in range(5):
            block(-8 + 3 * i, 7.9 * s, 2.56, 2, 2, 0.32, glass, 0.62)
            block(-8 + 3 * i, 7.9 * s, 2.74, 1.5, 0.38, 0.14, blue)
        nav(-13, 15 * s, 0.03)
    for i in range(4):
        tile(-10 + i * 4, 0, 5.12, 3.9, 8.56, white, 0.54)
    hatch(-7, 0, 5.2, 3.16, sage)
    stamp("A-12", 0, 0, 5.13, 2, dark)
    canopy(5, 0, 4.85, 11, 5.16, black)
    block(17, 0, 2.44, 2.25, 4.7, 0.65, sage)


def fighter():
    engine(-18, 0, 0, 3.4, orange)
    hull([(-11, 4, 3), (-2, 6, 4), (9, 4, 3), (26, 0.21, 0.33)], steel)
    for s in sides:
        wing(s, [(-9, 2), (-18, 21), (-10, 20), (16, 2)], 0, 1.64, dark)
        wing(s, [(-6, 4), (-16, 19), (-11, 18), (12, 4)], 0.9, 0.62, silver)
        wing(s, [(-12, 14), (-14, 17), (-9, 16), (-5, 13)], 1.26, 0.26, orange)
        hull([(-12, 1.1, 1), (-6, 2, 2), (3, 1.3, 1.4), (14, 0.24, 0.26)], dark, 7 * s, 0.62)
        vent(-6, 7 * s, 2.65, 4, 2, 6)
        tube((0, 7 * s, 0.2), (18, 7 * s, 0.2), 0.48, silver, 0.18)
        nav(-13, 19 * s, 0.92)
    canopy(-2, 0, 3.84, 12, 3.1, orange)
    machinery(-7, 0, 3.74, 6, 4.46)
    stamp("14", -8, -11, 1.22, 2.41, dark)
    hull([(11, 2, 1), (23, 0.32, 0.2, -2)], orange, 0, 2.66)


def pathfinder():
    # Paired interferometer booms surrounding the gold iris.
    engine(-20, 0, 0, 3.3, navy)
    hull([(-11, 4, 3), (-5, 7, 4), (8, 7, 4), (17, 4, 2.55)], white)
    for s in sides:
        wing(s, [(-13, 2), (-19, 11), (-1, 12), (14, 5)], 0, 2, navy)
        engine(-17, 9 * s, 0, 1.68, white)
        hull([(-10, 2.7, 2), (2, 3, 2.5), (10, 2.2, 2), (22, 0.32, 0.34)], armor, 9 * s)
        machinery(-3, 9 * s, 2.4, 9, 3.44)
        for i in range(3):
            block(4 + i * 1.3, 9 * s, 2.42, 0.64, 3, 0.3, white)
        tube((8, 9 * s, 0), (26, 9 * s, 0), 0.42, brass, 0.14)
        nav(19, 9 * s, 0.41)
    bridge(-3, 4, 0.65, "08", navy)
    hatch(9, 0, 4, 4.54, brass)
    disc(9, 0, 4.52, 2.2, 1.1, glass, 1.7)
    disc(9, 0, 5.66, 1, 0.31, blue)
    for i in range(12):
        angle = tau * i / 12
        tube(
            (9 + 2.7 * cos(angle), 2.7 * sin(angle), 4.4),
            (9 + 4 * cos(angle), 4 * sin(angle), 6),
            0.21,
            brass,
        )
    tube((16, 0, 0), (32, 0, 0), 0.6, silver, 0.1)


def prospector():
    block(-4, 0, 0, 25, 21, 8, dark, 0.74)
    engine(-20, 0, 0, 4.1, orange, hot)
    for s in sides:
        hull([(-13, 2, 2), (-9, 4, 4), (4, 4, 4), (10, 2, 2)], silver, 9 * s)
        tile(-3, 9 * s, 4.26, 10.76, 4, orange, 0.44)
        vent(-4, 9 * s, 4.32, 6, 3, 7)
        tube((-10, 5 * s, 4), (8, 5 * s, 4), 0.47, brass)
        tube((4, 8 * s, 0), (14, 6 * s, 0), 1.36, steel)
        nav(7, 10 * s, 2.7)
    machinery(-6, 0, 4, 11, 8)
    hatch(3, 0, 4, 3.64, gold)
    disc(3, 0, 4.5, 1.6, 0.52, hot, 1.3)
    tube((7, 0, 0), (16, 0, 0), 5, black, 6)
    for i in range(4):
        x, r = 13 + i * 2.6, 7.4 - i * 1.42
        tube((x, 0, 0), (x + 2.5, 0, 0), r, orange if i == 0 else steel, r - 0.86)
        tube((x - 0.46, 0, 0), (x, 0, 0), r - 0.4, hot)
        for j in range(10):
            a = (j + i * 0.5) * tau / 10
            tube(
                (x, r * cos(a), r * sin(a)), (x + 3, r * 0.8 * cos(a), r * 0.8 * sin(a)), 0.91, dark, 0.18, 6
            )


def reaver():
    # A breaker's gunship: split prow around one keel gun, plate hung like ribs.
    engine(-34, 0, 0, 4.1, scarlet, hot)
    hull([(-28, 7, 3), (-19, 10.5, 5), (4, 9.5, 5), (18, 6, 3.6), (27, 4, 2.2)], dark)
    belt(-22, 11, 11.4, 4.7, 3, "44", scarlet)
    for s in sides:
        engine(-30, 11.5 * s, 0, 2.7, steel, hot)
        hull([(-24, 3, 2.4), (-17, 4.2, 3.4), (-2, 4, 3.4), (12, 2, 1.8)], black, 12 * s)
        # Forward claws leave the coil of the main gun open between them.
        wing(s, [(6, 5), (3, 15), (19, 17), (41, 9.5), (45, 6), (27, 7)], -1.5, 3.4, dark)
        wing(s, [(8, 7), (6, 14), (19, 15.6), (38, 9), (28, 7.8)], 1.5, 1.1, scarlet)
        wing(s, [(13, 8), (12, 14), (15, 14.6), (16, 8)], 2.5, 0.16, white)
        wing(s, [(18, 8), (17.6, 14), (19.2, 14.1), (20, 8)], 2.5, 0.16, white)
        for i in range(5):
            x = -20 + i * 5.4
            wing(s, [(x, 9), (x - 5, 21 - i * 0.9), (x - 1.6, 21 - i * 0.9), (x + 3.4, 9)], 1.1, 1.5, steel)
            wing(
                s,
                [(x - 3.4, 17 - i * 0.7), (x - 5, 21 - i * 0.9), (x - 1.6, 21 - i * 0.9), (x, 17 - i * 0.7)],
                2.55,
                0.3,
                scarlet,
            )
        machinery(-8, 6.4 * s, 5, 20, 2.6)
        nav(-18, 19 * s, 2.7)
        nav(36, 9 * s, 2.7)
        vent(-9, 11.8 * s, 3.5, 7, 3, 8)
        tube((24, 8.6 * s, 0.4), (49, 7.4 * s, 0.4), 0.5, silver, 0.2)
    tube((8, 0, 0.4), (40, 0, 0.4), 2.1, black, 1.1)
    for i in range(6):
        tube((14 + i * 4.2, 0, 0.4), (16 + i * 4.2, 0, 0.4), 2.9 - i * 0.14, brass if i % 2 else steel)
        tube((16.4 + i * 4.2, 0, 0.4), (16.9 + i * 4.2, 0, 0.4), 2.5 - i * 0.14, hot)
    hull([(-23, 3.4, 2), (-12, 5, 2.5), (6, 4.4, 2.3), (16, 1.6, 0.8, -1)], scarlet, 0, 4)
    bridge(-7, 6, 0.86, "44", scarlet)
    hatch(6, 0, 6, 2.3, black)
    disc(6, 0, 6.5, 1.15, 0.6, hot, 0.8)
    stamp("44", 25, -10.8, 2.6, 2.7, decal)


def brood():
    # A gutted ore barge. Two rows of open launch cells feed off one spine.
    hull([(-46, 13, 5), (-36, 19, 7), (22, 18, 7), (39, 11, 5), (52, 4, 2)], dark)
    belt(-36, 24, 21, 7, 4, "02", scarlet)
    for y in (-14, -5, 5, 14):
        engine(-51, y, 0, 3.7, scarlet, hot)
        machinery(-39, y, 6.4, 6, 5)
    for s in sides:
        hull([(-42, 4, 4), (-33, 6, 6), (16, 6, 6), (31, 3, 3)], steel, 25 * s)
        for i in range(5):
            x = -29 + i * 10.6
            block(x, 13.4 * s, 6.6, 9.6, 12.6, 3, black, 0.3)
            block(x, 13.4 * s, 8.02, 6.6, 9.4, 0.4, hot)
            block(x, 13.4 * s, 8.2, 6.1, 8.8, 0.3, black)
            for j in range(4):
                block(x - 2.3 + j * 1.55, 13.4 * s, 8.42, 0.36, 9, 0.24, steel)
            for j in sides:
                block(x + 4.1 * j, 13.4 * s, 8.4, 1.2, 12.4, 1.3, armor if i != 2 else scarlet, 0.3)
                block(x, (13.4 + 5.5 * j) * s, 8.3, 7, 1.2, 1.1, silver)
            tile(x, 26 * s, 6.1, 10, 5, scarlet if i in (1, 4) else armor, 0.6)
            vent(x, 26 * s, 6.16, 5.4, 2.4, 8)
            # Cradle arms reaching past the flank.
            wing(s, [(x - 2, 29), (x - 5, 37), (x - 2.4, 37), (x + 2, 29)], 0, 2.2, dark)
            wing(s, [(x - 4, 34), (x - 5, 37), (x - 2.4, 37), (x - 1, 34)], 1.6, 0.4, brass)
        nav(-38, 27 * s, 6)
        nav(24, 25 * s, 6)
        wing(s, [(22, 9), (21, 23), (33, 21), (60, 9), (58, 5), (36, 6)], -2, 4.6, dark)
        wing(s, [(25, 11), (24, 21), (32, 19.5), (54, 9), (40, 8)], 2.2, 1.2, scarlet)
        for i in range(3):
            tube((36 + i * 4, (15 - i * 2) * s, 3), (47 + i * 4, (14 - i * 2) * s, 3), 0.7, black, 0.4)
    block(-7, 0, 7.6, 64, 7.4, 3.6, steel)
    machinery(-10, 0, 9.4, 40, 5.6)
    for i in range(5):
        hatch(-30 + i * 9, 0, 9.4, 2.7, brass if i % 2 else dark)
        disc(-30 + i * 9, 0, 9.9, 1.2, 0.6, hot, 0.8)
    hull([(8, 5, 2), (15, 8, 4), (30, 7, 3.4), (43, 2.6, 1, -2)], armor, 0, 6)
    bridge(18, 9.6, 1.3, "02", scarlet)
    stamp("02", 39, 0, 7.2, 4, decal)


def mite():
    # Three fused engine stubs and a cutting bar; no crew space at all.
    engine(-13, 0, 0, 3.4, dark, hot)
    hull([(-9, 4, 3), (-3, 6, 4), (6, 4, 3), (14, 1.6, 1.2)], scarlet)
    for s in sides:
        engine(-11, 7 * s, 0, 2, steel, hot)
        wing(s, [(-7, 3), (-10, 12), (-2, 13), (17, 10), (21, 7), (6, 7), (4, 3)], 0, 1.8, dark)
        wing(s, [(-5, 6), (-7, 11.4), (-2, 12), (12, 9.6), (4, 8)], 1.2, 0.6, scarlet)
        tube((8, 9 * s, 0.4), (24, 8 * s, 0.4), 0.55, silver, 0.1)
        nav(-6, 11 * s, 1.7)
    hatch(0, 0, 4, 3, black)
    disc(0, 0, 4.5, 1.7, 1, hot, 1.2)
    vent(-5, 0, 3.8, 3, 3.6, 5)


def picket():
    # A collar of short barrels around a tracking dome.
    engine(-15, 0, 0, 3, sage)
    hull([(-10, 5, 3), (-4, 8, 4.6), (6, 8, 4.6), (12, 5, 3)], white)
    for s in sides:
        hull([(-9, 2, 2), (-4, 3.4, 3.2), (6, 3.4, 3.2), (11, 2, 2)], navy, 9.4 * s)
        tile(1, 9.4 * s, 3.4, 9, 3.4, white, 0.5)
        for i in range(3):
            tube((9, (7.8 + i * 1.6) * s, 0.6), (19, (7.8 + i * 1.6) * s, 0.6), 0.55, black, 0.36)
        tube((14, 7 * s, 0.6), (14, 12.4 * s, 0.6), 0.9, steel)
        wing(s, [(-7, 10), (-13, 17), (-8, 17), (2, 11)], 0, 1.3, sage)
        nav(-10, 16 * s, 0.8)
    hatch(1, 0, 4.6, 5, navy)
    for i in range(6):
        disc(1, 0, 5.1 + i * 0.4, (8 - i) ** 0.5 * 1.35, 0.42, glass, (7 - i) ** 0.5 * 1.35)
    vent(-7, 0, 4.4, 3, 4.6, 6)
    tube((-5, 4, 4), (-7, 5, 12), 0.3, silver, 0.1)
    stamp("PK", 8.6, 0, 4.7, 2, dark)


def maul():
    # Two torpedoes with just enough boat between them to carry the pair.
    engine(-23, 0, 0, 3.6, orange, hot)
    hull([(-17, 5, 3), (-8, 7, 5), (8, 6, 4.4), (17, 2.4, 1.6)], steel)
    belt(-13, 6, 8, 3.6, 2, "21", orange)
    for s in sides:
        engine(-19, 7 * s, 0, 2, dark, hot)
        wing(s, [(-12, 5), (-17, 18), (-7, 19), (9, 8)], -0.4, 2.2, dark)
        wing(s, [(-9, 7), (-13, 17), (-8, 17.4), (5, 8)], 1, 0.6, silver)
        tube((-12, 12.5 * s, -1.4), (17, 12.5 * s, -1.4), 2.9, white)
        tube((17, 12.5 * s, -1.4), (22, 12.5 * s, -1.4), 2.9, orange, 1.1)
        tube((-14, 12.5 * s, -1.4), (-12, 12.5 * s, -1.4), 2.2, black)
        for x in (-8, 0, 8, 14):
            tube((x, 12.5 * s, -1.4), (x + 1, 12.5 * s, -1.4), 3.1, black)
        block(-3, 12.5 * s, 1.8, 6, 2.2, 0.9, steel)
        nav(-14, 17 * s, 1.2)
    canopy(4, 0, 4.4, 9, 4, dark)
    machinery(-8, 0, 4.8, 9, 6)
    stamp("21", -1, 0, 5.1, 2.2, decal)


def mender():
    # A folded pair of welding arms on a tank of hull foam.
    engine(-17, 0, 0, 3, white)
    hull([(-12, 5, 3), (-6, 8, 5), (5, 8, 5), (10, 5, 3)], white)
    for s in sides:
        tube((-11, 9.4 * s, 0), (6, 9.4 * s, 0), 3.4, sage)
        for x in (-9, -3, 3):
            tube((x, 9.4 * s, 0), (x + 1, 9.4 * s, 0), 3.62, silver)
        hatch(5, 6 * s, 4.6, 1.8, brass)
        tube((5, 6 * s, 5), (15, 11 * s, 6), 0.95, gold)
        disc(15, 11 * s, 5.2, 1.4, 1.6, dark)
        tube((15, 11 * s, 6), (24, 4 * s, 2), 0.7, gold, 0.4)
        tube((24, 4 * s, 2), (27, 3 * s, 1), 0.44, blue, 0.16)
        nav(-9, 11 * s, 3.2)
    for i in range(3):
        tile(-7 + i * 4, 0, 5.1, 3.9, 7, white if i != 1 else sage, 0.5)
    # Service cross.
    block(1, 0, 5.4, 6, 1.7, 0.4, mint)
    block(1, 0, 5.4, 1.7, 6, 0.4, mint)
    canopy(9, 0, 3, 4, 4, sage)
    block(12, 0, 0, 2, 6, 3, dark)
    for i in range(4):
        block(13.1, i * 1.4 - 2.1, 0.8, 0.3, 0.9, 0.4, blue)


models = {
    "vesper": (vesper, 1),
    "anvil": (anvil, 1),
    "kestrel": (kestrel, 1),
    "skiff": (skiff, 1),
    "skiff_18": (lambda: skiff("18"), 1),
    "skiff_19": (lambda: skiff("19"), 1),
    "cutter": (cutter, 1),
    "cutter_53": (lambda: cutter("53"), 1),
    "survey_probe": (survey_probe, 0.43),
    "harvest_drone": (harvest_drone, 0.4),
    "salvage_tender": (salvage_tender, 0.41),
    "away_shuttle": (away_shuttle, 0.42),
    "fighter": (fighter, 0.42),
    "pathfinder": (pathfinder, 0.44),
    "prospector": (prospector, 0.34),
    "reaver": (reaver, 1),
    "brood": (brood, 1),
    "mite": (mite, 0.42),
    "picket": (picket, 0.4),
    "maul": (maul, 0.44),
    "mender": (mender, 0.38),
}
