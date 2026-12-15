"""Hollow Latch: three independent annular docks and a central traffic tower."""

from math import cos, radians, sin, tau

from studio import (
    OUT,
    assemble,
    black,
    block,
    brass,
    dark,
    disc,
    glass,
    groups,
    hatch,
    loft,
    machinery,
    material,
    red,
    render,
    reset,
    silver,
    steel,
    studio,
    tile,
    tube,
    vent,
    white,
)

WORLD = OUT.parents[1] / "world" / "renders"
WORLD.mkdir(exist_ok=True)
enamel = material("Pearl", "a3bece")
slate = material("Deep blue", "394f75")
amber = material("Promenade", "ff8b20", power=4)
lamp = material("Window", "ffcb72", power=8)
bronze = material("Habitat", "ff982b")


def arc(cx, cy, start, end, profile, paint, steps=5):
    """Sweep a clockwise radial/height cross section around a dock axis."""
    rings = []
    for j in range(steps + 1):
        a = start + (end - start) * j / steps
        rings.append([(cx + r * cos(a), cy + r * sin(a), z) for r, z in profile])
    loft(rings, paint)


def band(x, y, a, b, r, outer, z, top, paint, steps=4):
    arc(x, y, a, b, [(r, z), (r, top), (outer, top), (outer, z)], paint, steps)


def dock(x, y):
    arc(
        x,
        y,
        0,
        tau,
        [(4.4, -1.5), (4.4, 1), (6, 2.45), (10, 2.12), (11.55, 0.1), (11.2, -1.4), (9, -2.4), (6, -2.4)],
        slate,
        128,
    )
    for r, outer, z, top, mat in [
        (4.12, 4.52, -1.14, 0.73, amber),
        (4.06, 4.48, 0.67, 1.03, brass),
        (4.12, 4.48, -1.48, -1.12, black),
        (11.33, 11.62, -1.43, -0.34, amber),
        (11.25, 11.69, -1.62, -1.38, slate),
        (11.35, 11.76, -0.4, 0.08, dark),
        (6.83, 7.43, 2.25, 2.56, black),
        (7, 7.15, 2.51, 2.58, white),
    ]:
        band(x, y, 0, tau, r, outer, z, top, mat, 128)
    for i in range(32):
        a, b = tau * i / 32 + 0.007, tau * (i + 1) / 32 - 0.007
        arc(x, y, a, b, [(4.13, 0.95), (4.36, 1.38), (6.4, 2.86), (6.9, 2.86), (6.91, 2), (5, 1)], silver)
        arc(
            x,
            y,
            a,
            b,
            [
                (7.25, 2.37),
                (7.30, 2.83),
                (9.56, 2.57),
                (11.62, 0.64),
                (11.77, 0.1),
                (11.47, -0.15),
                (9.33, 1.86),
            ],
            enamel if i % 4 else steel,
        )
        band(x, y, a + 0.024, b - 0.024, 7.62, 9.15, 2.45, 2.84, dark)
        band(x, y, a + 0.032, b - 0.032, 7.69, 9.04, 2.71, 2.89, slate if i % 8 == 2 else enamel)
        if i % 2:
            for j in range(4):
                r = 7.8 + j * 0.29
                band(x, y, a + 0.05, b - 0.045, r, r + 0.14, 2.85, 2.93, steel if i % 4 == 1 else dark)
        else:
            band(x, y, a + 0.06, a + 0.1, 5.86, 6.43, 2.4, 2.91, dark)
            band(x, y, a + 0.06, b - 0.05, 9.86, 10.15, 1.88, 2.32, slate)
        for j in range(3):
            t = a + j * 0.062
            band(x, y, t, t + 0.023, 4.02, 4.21, -1.14, 0.65, dark if j == 0 else lamp, 1)
            band(x, y, t, t + 0.025, 11.55, 11.67, -1.38, -0.42, dark if j == 0 else lamp, 1)


def radial_arm(angle):
    first = {b: len(items) for b, items in groups.items()}
    block(11, 0, -1.2, 13, 8.6, 2.8, slate)
    for s in (-1, 1):
        machinery(11, s * 3, 0.24, 8, 1.94)
        block(33, s * 1.6, 0, 6, 1.82, 3.45, steel)
        block(39, s * 1.6, 0, 10, 0.97, 0.9, slate)
        block(39, s * 1.6, 0.46, 9.2, 0.54, 0.27, silver)
        block(44, s * 1.6, 0, 0.53, 0.57, 0.72, red)
        # Peripheral service ports and inset strip lights.
        block(22, s * 11.3, -0.62, 5, 2.14, 2.2, dark)
        tile(22, s * 11.6, 0.62, 4.65, 1.95, enamel, 0.55)
        block(22, s * 12.41, -0.6, 3.84, 0.15, 0.53, amber)
        disc(20, s * 12.5, 0.25, 0.22, 0.24, red)
    block(33.7, 0, 0.12, 4.6, 6, 2.48, slate, 0.4)
    tile(34, 0, 1.54, 3.48, 5.4, enamel, 0.61)
    vent(34, 0, 1.58, 2.34, 3.08, 6)
    for bevel, items in groups.items():
        for verts, _, _ in items[first.get(bevel, 0) :]:
            for j, (u, v, z) in enumerate(verts):
                verts[j] = (u * cos(angle) - v * sin(angle), u * sin(angle) + v * cos(angle), z)
    dock(22.5 * cos(angle), 22.5 * sin(angle))


def latch():
    for angle in (140, 3, 252):
        radial_arm(radians(angle))
    disc(0, 0, -5, 6, 4, slate, 9)
    disc(0, 0, -2, 10.5, 5, dark)
    disc(0, 0, 2.85, 10.42, 1.06, amber)
    for i in range(28):
        a, b = tau * i / 28 + 0.008, tau * (i + 1) / 28 - 0.008
        arc(
            0,
            0,
            a,
            b,
            [(5.6, 3), (6.6, 5.5), (8.11, 5.47), (11.35, 3.54), (11.58, 2.6), (10.1, 1.9)],
            silver if i % 5 else steel,
        )
        band(0, 0, a + 0.023, b - 0.023, 6.92, 7.67, 5.42, 5.54, slate if i % 4 == 0 else enamel)
        band(0, 0, a + 0.042, b - 0.04, 8.3, 8.7, 4.81, 5.33, steel)
    for z, r, h, top, mat in [
        (2.8, 6.2, 1.5, 6.2, bronze),
        (4.3, 5.9, 0.4, 5.8, lamp),
        (4.7, 4.4, 3.4, 3.14, bronze),
        (8, 3.45, 0.72, 3.18, slate),
        (8.72, 3, 0.92, 2.82, glass),
        (9.64, 3.16, 0.55, 2.83, enamel),
        (10.18, 2.65, 1.74, 1.82, slate),
        (11.84, 1.77, 0.48, 1.6, silver),
    ]:
        disc(0, 0, z, r, h, mat, top)
    for i in range(16):
        a = i * tau / 16
        band(0, 0, a, a + 0.064, 2.85, 3.1, 8.7, 9.65, silver)
        band(0, 0, a, a + 0.24, 3.52, 3.99, 6.38, 6.82, amber if i % 3 else dark)
        if i % 2 == 0:
            hatch(5 * cos(a), 5 * sin(a), 4.6, 0.67, brass)
    for x, y, h in [
        (0, 0, 25),
        (-1, 0.5, 22),
        (1.48, 0.5, 18),
        (-2, -0.68, 16),
        (0.24, -1.84, 14),
        (1.4, 1.45, 15),
    ]:
        tube((x, y, 9.5), (x, y, 13), 0.51, steel, 0.31)
        tube((x, y, 13), (x, y, h), 0.22, slate, 0.092)
        disc(x, y, h - 0.24, 0.17, 0.48, red)
        disc(x, y, h - 1, 0.19, 0.58, silver)


if __name__ == "__main__":
    reset("latch")
    latch()
    assemble()
    scene = studio(12)
    scene.world.color = (0.18, 0.22, 0.4)
    for light in scene.objects:
        if light.type == "LIGHT" and light.location.x < 0:
            light.data.color = (0.36, 0.63, 1)
    print(render("latch", scene, (0.25, -1, 0.99), 1920, WORLD))
