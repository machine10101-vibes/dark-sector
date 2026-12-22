"""Offline spherical relief, scattered light and nebular dust for Ashen Reach."""

import json
import sys
from math import cos, sin
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates

ROOT = Path(__file__).resolve().parents[2]
WORLD = ROOT / "world" / "renders"
WORLD.mkdir(exist_ok=True)
SYSTEM = json.loads((ROOT / "data/system.json").read_text())


def field(seed, x, y, frequency, levels=8, gain=0.57):
    """Sum octaves at a fixed world scale, with independent noise per seed."""
    rng = np.random.default_rng(seed)
    result = np.zeros(x.shape, np.float32)
    for i in range(levels):
        data = rng.standard_normal((512, 512), dtype=np.float32)
        result += gain**i * map_coordinates(data, [x * frequency, y * frequency], order=1, mode="grid-wrap")
        x, y = 0.8 * x - 0.6 * y, 0.6 * x + 0.8 * y
        frequency *= 2.07
    return result


def saturate(a):
    return np.clip(a, 0, 1)


def rgb(color):
    return np.array(color, np.float32)


def light(intensity, color):
    return intensity[..., None] * rgb(color)


def mix(a, b, t):
    return a + (b - a) * saturate(t)[..., None]


def save(name, color, alpha=None):
    if alpha is not None:
        color = np.dstack((color, saturate(alpha) * 255))
    img = Image.fromarray(np.clip(color, 0, 255).astype("uint8"))
    img.save(WORLD / (name + ".webp"), quality=94, method=6)
    print(name, img.size, flush=True)


def grid(size, extent):
    axis = np.linspace(-extent, extent, size, dtype=np.float32)
    return np.meshgrid(axis, axis)


def sky():
    x, y = np.meshgrid(
        np.linspace(-1.5, 1.5, 2400, dtype=np.float32), np.linspace(-1, 1, 1600, dtype=np.float32)
    )
    # Two turbulent fronts with cold dust in front of the ionised gas.
    # Bake fine structure here rather than running noise octaves per eye ray.
    warp = field(52, x, y, 1.9, 8)
    u = x + 0.092 * warp
    v = y + 0.085 * field(21, x, y, 2.4, 8)
    clouds = field(22, u, v, 4, 9, 0.67)
    filaments = field(3, u + 0.044 * clouds, v, 6, 8, 0.66)
    ridge = v - 0.25 * np.sin(u * 3 + 1.3) - 0.37 * u + 0.055 * filaments
    dust = ridge + 0.046 * clouds + 0.016 * warp
    gas = np.exp(-3.4 * np.abs(ridge)) * np.maximum(0.62 + 0.18 * clouds + 0.13 * filaments, 0)
    core = np.exp(-9 * np.abs(dust)) * np.maximum(0.85 + 0.28 * clouds, 0)
    warm = saturate(0.46 + 0.56 * np.sin(3.8 * u - 2.3 * v - 1) + 0.11 * clouds)
    color = rgb([3, 6, 14]) + light(np.exp(-1.7 * np.abs(ridge)), [11, 20, 35])
    color += mix(rgb([26, 97, 154]), rgb([162, 65, 48]), warm) * gas[..., None]
    color += mix(rgb([88, 166, 198]), rgb([237, 156, 86]), warm) * core[..., None]
    color *= np.exp(-2.9 * np.exp(-16 * np.abs(dust - 0.03)) * saturate(0.63 + 0.2 * filaments))[..., None]
    color += light(saturate(0.24 + 0.18 * warp - 0.08 * filaments), [12, 18, 32])
    color = 255 * (1 - np.exp(-color / 220))
    rng = np.random.default_rng(48291)
    for i in range(22600):
        radius = 48 if i < 40 else 9 if i < 820 else 2
        a, b = rng.integers(radius, 2400 - radius), rng.integers(radius, 1600 - radius)
        xx, yy = grid(2 * radius + 1, radius)
        d = xx**2 + yy**2
        strength = 310 if i < 40 else 168 if i < 820 else rng.uniform(15, 120)
        spot = np.exp(-d / (2.9 if i < 40 else 0.68))
        if i < 820:
            spot += 0.24 * np.exp(-np.sqrt(d) * (0.12 if i < 40 else 0.45))
        if i < 40:
            spot += 0.29 * np.exp(-np.abs(xx * yy) * 0.26 - d / 200)
        tint = mix(rgb([0.55, 0.79, 1.25]), rgb([1.32, 0.97, 0.61]), rng.random() ** 2)
        color[b - radius : b + radius + 1, a - radius : a + radius + 1] += light(
            spot * strength, tint
        )
    save("reach", color)


def sphere(size, extent):
    x, y = grid(size, extent)
    r = np.hypot(x, y)
    z = np.sqrt(saturate(1 - r * r))
    # A polar projection compresses terrain towards the limb.
    k = np.arccos(z) / np.maximum(r, 0.0001)
    return x, y, z, r, x * k, y * k


def planet(name, angle, surface=False):
    if surface:
        # Periodic coordinates on a sphere: longitude wraps and both poles converge.
        height = 256 if name == "moon" else 1024
        lng, lat = np.meshgrid(
            np.linspace(-np.pi, np.pi, height * 2, dtype=np.float32),
            np.linspace(-np.pi / 2, np.pi / 2, height, dtype=np.float32),
        )
        x, y, z = np.cos(lat) * np.sin(lng), np.sin(lat), np.cos(lat) * np.cos(lng)
        u, v = x * 1.7 + z * 0.74, y * 1.7 + z * 0.26
    else:
        x, y, z, r, u, v = sphere(1440 if name != "moon" else 384, 1.14)
    sx, sy = -cos(angle), -sin(angle)
    day = (x * sx + y * sy) * 0.9 + 0.44 * z
    sun = saturate(day)
    seed = int(angle * 100)
    a = field(seed, u, v, 2.3, 7)
    b = field(2 + seed, u, v, 6.8, 8, 0.69)
    mountains = field(seed + 4, u + a * 0.05, v + b * 0.04, 11, 7, 0.72)
    ridge = np.abs(b + 0.4 * a)
    terrain = a + 0.37 * b + 0.14 * mountains
    shine = np.zeros_like(a)
    if name == "cinder":
        atmosphere = [255, 91, 32]
        base = mix(rgb([67, 28, 28]), rgb([204, 90, 41]), 0.38 + terrain * 0.41)
        base = mix(base, rgb([255, 164, 96]), 0.28 * mountains + 0.27 * ridge)
        fissures = np.exp(-np.abs(a + 0.22 * mountains) * 31) * saturate(0.5 + b * 0.95)
        shine = gaussian_filter(fissures, 3) * 2.8 + fissures * 1.4
        mist = saturate(0.12 + b * 0.12)
    elif name == "mire":
        atmosphere = [58, 222, 193]
        wet = saturate(0.62 - 6 * terrain)
        shelves = mix(rgb([189, 173, 86]), rgb([23, 88, 58]), terrain + 0.17 * mountains)
        base = mix(shelves, rgb([9, 42, 59]), wet)
        base += light(np.exp(-np.abs(terrain) * 10), [43, 96, 79])
        if not surface:
            base += light(
                wet * saturate(0.96 - 3 * ((x - 0.51 * sx) ** 2 + (y - 0.51 * sy) ** 2)) ** 9, [160, 210, 214]
            )
        terrain *= 1 - wet
        mist = saturate(0.11 + 0.33 * b + 0.12 * mountains)
    elif name == "vellum":
        atmosphere = [71, 168, 255]
        base = mix(rgb([29, 73, 139]), rgb([201, 231, 246]), 0.53 + 0.43 * terrain)
        base = mix(base, rgb([244, 252, 255]), 0.19 * mountains + np.abs(v) ** 3)
        base -= light(np.exp(-ridge * 23), [54, 44, 21])
        mist = saturate(0.12 + 0.21 * mountains + 0.19 * a)
        shine = saturate(1 - day * 8) * saturate((mountains - 1.48) * 3) * saturate((a - 1.1) * 3)
    else:
        atmosphere = [87, 111, 156]
        base = mix(rgb([90, 102, 117]), rgb([189, 201, 191]), 0.5 + terrain * 0.38)
        mist = np.zeros_like(a)
    dy, dx = np.gradient(terrain)
    relief = saturate(0.5 + (sx * dx + sy * dy) * 2.4)
    color = base * (0.075 + sun**0.68 * (0.55 + relief * 0.88))[..., None]
    color += light(1 - sun, [5, 7, 20])
    color += light(shine, [255, 94, 18] if name == "cinder" else [255, 206, 128])
    swirl = field(81, u + 0.21 * a, v * 2.3 + 0.21 * a, 4, 7, 0.67)
    clouds = saturate(mist + 0.24 * swirl - 0.1)
    if surface:
        color = base * (0.68 + 0.54 * relief[..., None])
        if name != "moon":
            color = mix(color, rgb([224, 234, 245]), clouds * 0.76)
        save(name + "_surface", color, 0.02 + 0.98 * saturate(shine))
        return
    if name != "moon":
        color = mix(color, light(0.14 + sun**0.56, [221, 226, 233]), clouds * 0.76)
    halo = np.exp(-np.abs(r - 1) * 31)
    strength = 0.08 + 0.92 * saturate(day + 0.35)
    color += light((0.62 * halo + 0.31 * (1 - z) ** 2) * strength, atmosphere)
    color += light(np.exp(-np.abs(r - 0.997) * 185) * strength, [126, 177, 206])
    edge = saturate((1 - r) * 720)
    alpha = edge + (1 - edge) * halo * strength
    color = np.where((r > 1)[..., None], rgb(atmosphere), color)
    save(name, color, alpha)


def rings():
    # The near half of the ring crosses the planet, the far half passes behind it.
    x, y = np.meshgrid(
        np.linspace(-2, 2, 2048, dtype=np.float32), np.linspace(-0.64, 0.64, 656, dtype=np.float32)
    )
    radius = np.hypot(x, y / 0.32)
    bands = (
        np.sin(94 * radius)
        + 0.77 * np.sin(273 * radius)
        + 0.62 * np.cos(416 * radius)
        + 0.42 * np.sin(803 * radius)
    )
    ice = 0.23 + 0.11 * bands + 0.22 * np.sin(radius * 14.8)
    ice += 0.45 * np.exp(-(((radius - 1.51) / 0.097) ** 2))
    ice += 0.36 * np.exp(-(((radius - 1.13) / 0.035) ** 2))
    ice *= (radius > 1.08) & (radius < 1.94) & (np.abs(radius - 1.67) > 0.037)
    shade = 1 - 0.68 * saturate((-y - 0.28) * 30) * saturate((0.91 - np.abs(x)) * 14)
    color = light(shade, [181, 214, 249]) + light(bands, [13, 10, 6])
    save("rings", color, ice)


def lamp():
    x, y, z, r, u, v = sphere(1792, 1.66)
    turbulence = field(1, u, v, 4, 7)
    plasma = field(5, u + turbulence * 0.09, v + turbulence * 0.09, 18, 7, 0.75)
    grain = field(7, u, v, 138, 4, 0.68)
    streams = field(44, x / (r + 0.08), y / (r + 0.08), 14, 6, 0.69)
    flares = np.exp(-np.abs(r - 1) * (10 + 5 * np.tanh(streams))) * (0.73 + 0.22 * plasma + 0.2 * streams)
    heat = 0.54 * z + 0.16 * plasma + 0.12 * grain + 0.08 * turbulence
    color = mix(rgb([227, 60, 8]), rgb([255, 241, 144]), heat + 0.41)
    color += light(flares, [154, 112, 37])
    glow = np.exp(-np.maximum(r - 1, 0) * 5) * saturate((1.66 - r) * 8)
    color = np.where((r > 1)[..., None], rgb([255, 88, 15]) + light(flares, [0, 110, 46]), color)
    save("ash_lamp", color, np.where(r < 1, 1, 0.38 * glow + flares))


def rocks():
    x, y = grid(704, 1.16)
    for i in range(6):
        seed = 845 + i * 4
        rng = np.random.default_rng(seed)
        faults = field(seed, x, y, 2.6, 7, 0.61)
        grit = field(seed + 1, x, y, 12, 6, 0.68)
        slope = field(seed + 2, x, y, 1.5, 4)
        radius = np.hypot(x, y * (1.03 + 0.08 * (i % 3))) + 0.086 * faults + 0.014 * grit
        z = np.sqrt(saturate(0.83 - radius**2)) + 0.17 * slope + 0.065 * faults + 0.02 * grit
        for j in range(37):
            cx, cy = rng.uniform(-0.78, 0.78, 2)
            r = rng.uniform(0.14, 0.32) if j < 4 else rng.uniform(0.015, 0.09)
            d = np.hypot(x - cx, y - cy) / r + 0.075 * grit
            z += r * (0.21 * np.exp(-(((d - 0.95) * 6) ** 2)) - 0.55 * saturate(1 - d * d))
        # Blend broad face normals with the much sharper fractured surface.
        dy, dx = np.gradient(0.68 * gaussian_filter(z, 3.5) + 0.32 * z)
        sun = saturate((0.7 * dx + 0.58 * dy + 0.0016) / np.sqrt(0.0033**2 + dx**2 + dy**2))
        occlusion = saturate(0.85 + 6 * (z - gaussian_filter(z, 10)))
        rock = mix(rgb([72, 76, 94]), rgb([181, 156, 137]), 0.5 + 0.3 * faults + 0.18 * grit)
        color = rock * light(0.11 + 1.34 * sun * occlusion, [1, 0.99, 0.98])
        color += light(saturate(radius - 0.67) * saturate(x + y), [91, 146, 238])
        save(f"rock_{i}", color, saturate((0.915 - radius) * 200) * saturate((1.16 - np.hypot(x, y)) * 15))


def surfaces():
    for body in SYSTEM["planets"]:
        planet(body["id"], body["angle"], True)
    planet("moon", 2.45, True)


if __name__ == "__main__":
    tasks = {
        "surfaces": surfaces,
        "rocks": rocks,
        "reach": sky,
        "ash_lamp": lamp,
        "rings": rings,
        "moon": lambda: planet("moon", 2.45),
    }
    for body in SYSTEM["planets"]:
        tasks[body["id"]] = lambda p=body: planet(p["id"], p["angle"])
    for key in sys.argv[1:] or tasks:
        tasks[key]()
