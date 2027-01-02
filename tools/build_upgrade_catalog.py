#!/usr/bin/env python3
"""Build the self-contained Dark Sector upgrade catalog from repo data."""

from __future__ import annotations

import base64
import html
import json
import re
from io import BytesIO
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "catalog" / "upgrade-catalog.html"

SHIPS = json.loads((ROOT / "data" / "ships.json").read_text())
MODULES = json.loads((ROOT / "data" / "modules.json").read_text())
CRAFT = json.loads((ROOT / "data" / "craft.json").read_text())
HARVEST = json.loads((ROOT / "data" / "harvest.json").read_text())
SYSTEM = json.loads((ROOT / "data" / "system.json").read_text())
CLAIM = json.loads((ROOT / "data" / "claim.json").read_text())
FACTIONS = json.loads((ROOT / "data" / "factions.json").read_text())

RECIPES = {row["module"]: row for row in HARVEST["recipes"] if "module" in row}
CRAFT_RECIPES = HARVEST["craft_recipes"]
PRICES = HARVEST["prices"]
MATERIALS = HARVEST["materials"]

# Atlas biomes and extras, copied from surface/atlas.gd
ATLAS_WORLDS = {
    "cinder": [
        {"label": "Basalt calderas", "id": "cinder_ore", "name": "Cinder-ore", "color": "a94529"},
        {"label": "Glass dunes", "id": "obsidian", "name": "Obsidian", "color": "e5a561", "amount": 14},
        {"label": "Sulfur vents", "id": "sulfur", "name": "Sulfur", "color": "dbc647", "amount": 12},
        {"label": "Ember steppe", "id": "ember_kale", "name": "Ember kale", "color": "963855", "amount": 9},
    ],
    "mire": [
        {"label": "Peat marsh", "id": "mire_peat", "name": "Mire peat", "color": "64864a"},
        {"label": "Flooded delta", "id": "blue_resin", "name": "Blue resin", "color": "2c94aa", "amount": 14},
        {"label": "Spore forest", "id": "lamp_lichen", "name": "Lamp lichen", "color": "246343", "amount": 9},
        {"label": "Reed terraces", "id": "glasswheat", "name": "Glasswheat", "color": "c5b35a", "amount": 10},
    ],
    "vellum": [
        {"label": "Rime shelf", "id": "vellum_rime", "name": "Vellum rime", "color": "b7d6e9"},
        {"label": "Brine fissures", "id": "cryosalt", "name": "Cryosalt", "color": "2583a5", "amount": 12},
        {"label": "Frost meadows", "id": "rime_reed", "name": "Rime reed", "color": "7fc5b0", "amount": 9},
        {"label": "Polar spires", "id": "aurora_quartz", "name": "Aurora quartz", "color": "927cca", "amount": 8},
    ],
}
ATLAS_EXTRAS = {
    "cinder": [
        {"id": "pumice", "name": "Pumice", "amount": 16, "color": "ff994b"},
        {"id": "scoria_plate", "name": "Scoria plate", "amount": 8},
    ],
    "mire": [
        {"id": "spore_silk", "name": "Spore silk", "amount": 14, "color": "73ef9b"},
        {"id": "venom_sac", "name": "Venom sac", "amount": 9},
    ],
    "vellum": [
        {"id": "glacier_opal", "name": "Glacier opal", "amount": 12, "color": "70e6ff"},
        {"id": "frost_pelt", "name": "Frost pelt", "amount": 8},
    ],
}
FAUNA = {
    "cinder": {"hunter": "Scoria ram", "grazer": "Ash newt", "attack": "Charge", "hp": 142, "speed": 2.3, "reach": 5.8, "wind": 1.05, "damage": 35.0, "area": 1.22, "cooldown": 2.4},
    "mire": {"hunter": "Bog mantis", "grazer": "Lantern moth", "attack": "Spore burst", "hp": 84, "speed": 2.05, "reach": 7.6, "wind": 1.32, "damage": 22.0, "area": 2.25, "cooldown": 2.15},
    "vellum": {"hunter": "Shard wolf", "grazer": "Rime hare", "attack": "Pounce", "hp": 108, "speed": 3.45, "reach": 4.6, "wind": 0.83, "damage": 28.0, "area": 1.65, "cooldown": 1.65},
}
PRINT_SOURCES = {"ember": "Red Keel 1", "prism": "Vellum Cutter 1", "grudge": "Old Grudge", "rust": "Mother Rust"}
LANDING_SITES = {"cinder": "Kiln Nine", "mire": "Floodworks", "vellum": "Pale Relay"}
GOOD_ART = {}
for _entries in list(ATLAS_WORLDS.values()) + list(ATLAS_EXTRAS.values()):
    for _entry in _entries:
        if _entry.get("art"):
            GOOD_ART[_entry["id"]] = _entry["art"]
TRAFFIC = {"cutter": ["cutter", "cutter_53"], "skiff": ["skiff", "skiff_18", "skiff_19"]}
PLATE = {"vesper": 21.0, "anvil": 42.0, "kestrel": 34.0, "cutter": 29.0, "skiff": 24.0}
ROUNDS = ["pivot", "broadside", "starfall", "arc", "seeker", "flak"]
STRIKE = [9.0, 17.0, 11.0, 32.0, 9.0, 5.0]
PIERCE = [27.0, 37.0, 32.0, 61.0, 40.0, 11.0]
WEAPON_NAMES = ["Main battery", "Broadside", "Starfall", "Arc lance", "Seeker", "Flak"]
WEAPON_GROUPS = {
    "pivot": "Main battery",
    "broadside": "Broadside",
    "starfall": "Starfall",
    "arc": "Arc lance",
    "seeker": "Seeker",
    "flak": "Point defense",
}
COOLDOWN = {"broadside": 5.0, "starfall": 6.5, "arc": 3.0, "aegis": 8.0, "boost": 4.5, "seeker": 8.0, "flak": 2.4}
SCREEN_BITE = {"arc": 1.8, "broadside": 0.8, "starfall": 0.8, "seeker": 0.6, "torpedo": 0.6, "flak": 0.7}
LIVERY = {"Frost": "#6aedff", "Ember": "#ff8954", "Iris": "#b297ff"}
MODULE_ART = {
    "sensor_mast": "ships/renders/mast.webp",
    "cargo_blister": "ships/renders/blister.webp",
    "gun_sponson": "ships/renders/sponson.webp",
    "coil_cannon": "ships/renders/coil.webp",
    "ion_booster": "ships/renders/booster.webp",
    "plate_belt": "ships/renders/plate.webp",
    "shard_lance": "ships/renders/lance.webp",
    "composite_belt": "ships/renders/composite.webp",
    "ember_relic": "ships/renders/coil.webp",
    "prism_relic": "ships/renders/composite.webp",
    "grudge_relic": "ships/renders/booster.webp",
}
ARMOR_MODULES = {"plate_belt", "composite_belt", "prism_relic", "bond_plate", "screen_projector", "aegis_frame"}
WEAPON_MODULES = {"ember_relic", "gun_sponson", "coil_cannon", "shard_lance", "pulse_relay"}


IMAGE_BANK: dict[str, str] = {}
THUMB_MAX = 160
THUMB_QUALITY = 55
MAX_HTML_CHARS = 1_000_000


def data_uri(rel: str) -> str | None:
    path = ROOT / rel
    if not path.is_file():
        return None
    mime = {
        ".webp": "image/webp",
        ".png": "image/png",
        ".ttf": "font/ttf",
        ".jpg": "image/jpeg",
    }.get(path.suffix.lower(), "application/octet-stream")
    return f"data:{mime};base64,{base64.b64encode(path.read_bytes()).decode('ascii')}"


def thumb_uri(rel: str) -> str | None:
    path = ROOT / rel
    if not path.is_file():
        return None
    with Image.open(path) as im:
        im = im.convert("RGBA")
        im.thumbnail((THUMB_MAX, THUMB_MAX), Image.Resampling.LANCZOS)
        buf = BytesIO()
        im.save(buf, format="WEBP", quality=THUMB_QUALITY, method=6)
    return "data:image/webp;base64," + base64.b64encode(buf.getvalue()).decode("ascii")


def first_image(*candidates: str) -> str | None:
    for rel in candidates:
        if not rel:
            continue
        if rel in IMAGE_BANK:
            return rel
        uri = thumb_uri(rel)
        if uri:
            IMAGE_BANK[rel] = uri
            return rel
    return None


def fmt(value) -> str:
    if isinstance(value, bool):
        return "yes" if value else "no"
    if isinstance(value, float):
        return str(int(value)) if value == int(value) else f"{value:g}"
    if isinstance(value, (list, tuple)):
        return ", ".join(fmt(v) for v in value)
    if isinstance(value, dict):
        return ", ".join(f"{k} {fmt(v)}" for k, v in value.items())
    return str(value)


def fields_from(pairs) -> list[dict]:
    out = []
    for label, value in pairs:
        if value is None or value == "" or value == [] or value == {}:
            continue
        out.append({"label": label, "value": fmt(value)})
    return out


def recipe_fields(recipe: dict | None) -> list[tuple]:
    if not recipe:
        return []
    rows = [("Forge cost", recipe.get("cost"))]
    if "seconds" in recipe:
        rows.append(("Forge seconds", recipe["seconds"]))
    if "print" in recipe:
        rows.append(("Blueprint", recipe["print"]))
        rows.append(("Unlock", f"Defeat {PRINT_SOURCES[recipe['print']]}"))
    return rows


def item(tab, iid, name, kind, blurb, source, image, pairs, tags=None):
    return {
        "tab": tab,
        "id": iid,
        "name": name,
        "kind": kind,
        "blurb": blurb or "",
        "source": source,
        "image": image,
        "fields": fields_from(pairs),
        "tags": tags or [],
    }


def build_armor():
    rows = []
    for mid in ["plate_belt", "composite_belt", "prism_relic", "bond_plate", "screen_projector", "aegis_frame"]:
        mod = MODULES[mid]
        recipe = RECIPES.get(mid)
        pairs = [
            ("Id", mid),
            ("Family", mod["family"]),
            ("Slot", mod["slot"]),
            ("Shape", mod.get("shape") or "none"),
            ("Effects", mod["effects"]),
        ] + recipe_fields(recipe)
        rows.append(item("armor", mid, mod["name"], "Hull armor module", mod["blurb"], "data/modules.json", first_image(MODULE_ART.get(mid, ""), f"ships/renders/{mod.get('shape')}.webp"), pairs, [mod["slot"], mod["family"]]))

    rows.append(item("armor", "kit_stock", "Stock plating", "Proving-range armor kit", "Baseline plating used by the four-face armor model.", "world/penetration.gd", None, [
        ("Kit", "Stock"), ("Plate multiplier", 1.0), ("Speed multiplier", 1.0),
    ], ["kit"]))
    rows.append(item("armor", "kit_bulwark", "Bulwark", "Proving-range armor kit", "Trades thrust for armor.", "world/penetration.gd", None, [
        ("Kit", "Bulwark"), ("Plate multiplier", 1.22), ("Speed multiplier", 0.8),
    ], ["kit"]))
    rows.append(item("armor", "kit_runner", "Runner", "Proving-range armor kit", "Trades armor for thrust.", "world/penetration.gd", None, [
        ("Kit", "Runner"), ("Plate multiplier", 0.78), ("Speed multiplier", 1.2),
    ], ["kit"]))

    for hull, thickness in PLATE.items():
        ship = SHIPS[hull]
        rows.append(item("armor", f"plate_{hull}", f"{ship['class_name']} plate", "Hull plate thickness", "Base plate thickness in the four-face armor model. Faces: FRONT 1.00, STARBOARD 0.76, AFT 0.55, PORT 0.76.", "world/penetration.gd", first_image(f"ships/renders/{hull}_plate.webp", f"ships/renders/{hull}_portrait.webp", f"ships/renders/{hull}.webp"), [
            ("Hull", hull), ("Plate mm", thickness), ("Hull HP", ship["hp"]), ("Screen", ship.get("screen", 0)),
        ], ["plate", hull]))
    rows.append(item("armor", "plate_default", "Unlisted hull plate", "Hull plate thickness", "Fallback plate thickness when a hull is not in the PLATE table.", "world/penetration.gd", None, [
        ("Plate mm", 26.0),
    ], ["plate"]))

    rows.append(item("armor", "suit_scout", "Scout suit", "Jumper suit", "Faster Scout suit from the jumper Gear station.", "surface/hud.gd", None, [
        ("Speed", "5.2 m/s"), ("Shield bonus", 0), ("Base shield", 60),
    ], ["jumper", "suit"]))
    rows.append(item("armor", "suit_heavy", "Heavy suit", "Jumper suit", "Heavy jumper suit. Adds shield and walks slower.", "surface/hud.gd", None, [
        ("Speed", "4.6 m/s"), ("Shield bonus", 25), ("Base shield", 60),
    ], ["jumper", "suit"]))
    rows.append(item("armor", "aegis", "Aegis", "Defensive screen", "Covers the forward 120° for a short window. A perfect block refunds cooldown.", "world/salvo.gd", None, [
        ("Duration s", 2.2), ("Perfect window s", 0.35), ("Perfect refund s", 1.5), ("Cooldown s", COOLDOWN["aegis"]),
    ], ["defense"]))
    return rows


def gun_fields(gun: dict) -> list[tuple]:
    return [
        ("Damage", gun.get("damage")),
        ("Cooldown s", gun.get("cooldown")),
        ("Shot speed", gun.get("speed")),
        ("Range", gun.get("range")),
        ("TTL s", gun.get("ttl")),
    ]


def build_weapons():
    rows = []
    for mid in ["coil_cannon", "shard_lance", "gun_sponson", "ember_relic", "pulse_relay"]:
        mod = MODULES[mid]
        recipe = RECIPES.get(mid)
        pairs = [
            ("Id", mid), ("Family", mod["family"]), ("Slot", mod["slot"]),
            ("Shape", mod.get("shape") or "none"), ("Effects", mod["effects"]),
        ] + recipe_fields(recipe)
        rows.append(item("weapon", mid, mod["name"], "Ship weapon module", mod["blurb"], "data/modules.json", first_image(MODULE_ART.get(mid, "")), pairs, [mod["slot"], "module"]))

    for sid, ship in SHIPS.items():
        rows.append(item("weapon", f"gun_{sid}", f"{ship['class_name']} stock gun", "Hull gun", ship.get("select_blurb") or f"Stock gun on {ship['class_name']}.", "data/ships.json", first_image(f"ships/renders/{sid}_portrait.webp", f"ships/renders/{sid}.webp"), [
            ("Hull", sid), ("Role", ship["role"]), *gun_fields(ship["gun"]),
        ], ["stock gun", sid]))

    for cid, craft in CRAFT.items():
        if "gun" not in craft:
            continue
        rows.append(item("weapon", f"gun_{cid}", f"{craft['name']} gun", "Craft gun", craft["job"], "data/craft.json", first_image(f"ships/renders/{cid}_portrait.webp", f"ships/renders/{cid}.webp"), [
            ("Craft", cid), *gun_fields(craft["gun"]),
        ], ["craft gun", cid]))

    for i, key in enumerate(ROUNDS):
        pairs = [
            ("Id", key),
            ("Group", WEAPON_GROUPS[key]),
            ("Strike", STRIKE[i]),
            ("Pierce", PIERCE[i]),
        ]
        if key in COOLDOWN:
            pairs.append(("Cooldown s", COOLDOWN[key]))
        if key in SCREEN_BITE:
            pairs.append(("Screen bite", SCREEN_BITE[key]))
        if key == "pivot":
            pairs.append(("Note", "Uses the fitted hull gun. Proving-range strike and pierce are listed here."))
        if key == "broadside":
            pairs.append(("Pattern", "Six missiles, 38 m spacing"))
            pairs.append(("Missile damage", 17))
        if key == "starfall":
            pairs.append(("Pattern", "Six missiles in a tight cluster"))
            pairs.append(("Missile damage", 11))
        if key == "arc":
            pairs.append(("Charge s", 1.15))
            pairs.append(("Damage at full charge", 32))
            pairs.append(("Damage at zero charge", 8))
            pairs.append(("Ion time s", 2.2))
        if key == "seeker":
            pairs.append(("Rounds", 4))
            pairs.append(("Seeker range", 1125))
        if key == "flak":
            pairs.append(("Flak range", 390))
            pairs.append(("Flak arc", 0.44))
            pairs.append(("Damage vs hull < 30 HP", 17))
            pairs.append(("Damage vs larger hull", 5))
        rows.append(item("weapon", f"battery_{key}", WEAPON_NAMES[i], "Combat battery", WEAPON_GROUPS[key], "world/penetration.gd, world/salvo.gd, world/fire_control.gd", None, pairs, ["battery", key]))

    turret = CLAIM["defense"]
    rows.append(item("weapon", "stake_turret", turret["name"], "Homestead turret", "Claim defense bought with keel salvage.", "data/claim.json", None, [
        ("Cost", turret["cost"]), *gun_fields(turret),
    ], ["homestead"]))
    rows.append(item("weapon", "reaver_keel_gun", "Reaver keel gun", "Raider special", "Charges along a fixed bow, then fires.", "world/raiders.gd", first_image("ships/renders/reaver_portrait.webp"), [
        ("Charge s", 1.7), ("Reach", 820), ("Damage", 22),
    ], ["raider"]))
    rows.append(item("weapon", "maul_torpedo", "Maul torpedo", "Craft weapon", "Two heavy rounds a sortie, then home to reload.", "craft/wing.gd", first_image("ships/renders/maul_portrait.webp"), [
        ("Damage", 26), ("Speed", 330), ("Turn", 1.9), ("TTL s", 4.0), ("Ammo", 2), ("Fire range", 540),
    ], ["craft"]))
    rows.append(item("weapon", "brood_seeker", "Brood seeker", "Raider weapon", "Brood barges loose seekers. Enemy keel guns can also fire paired torpedoes.", "world/salvo.gd", first_image("ships/renders/brood_portrait.webp"), [
        ("Enemy torpedo damage", 10), ("Enemy torpedo speed", 182),
    ], ["raider"]))
    rows.append(item("weapon", "carbine", "Carbine", "Jumper weapon", "Surface carbine from the jumper armory.", "surface/sortie.gd", None, [
        ("Damage", 19), ("Barrel-kit damage", 24), ("Clip", 30), ("Reserve", 120), ("Cooldown s", 0.105), ("Range m", 26), ("Reload s", 1.12),
    ], ["jumper"]))
    rows.append(item("weapon", "scattergun", "Scattergun", "Jumper weapon", "Surface scattergun from the jumper armory.", "surface/sortie.gd", None, [
        ("Damage", 62), ("Barrel-kit damage", 78), ("Clip", 8), ("Reserve", 32), ("Cooldown s", 0.56), ("Range m", 10), ("Reload s", 1.55),
    ], ["jumper"]))
    rows.append(item("weapon", "jumper_grenade", "Jumper grenade", "Jumper weapon", "Surface grenade used on planetfall.", "surface/sortie.gd", None, [
        ("Damage", 110), ("Blast radius m", 3.75), ("Cooldown s", 7),
    ], ["jumper"]))
    return rows


def build_planets():
    rows = []
    for planet in SYSTEM["planets"]:
        rows.append(item("planets", planet["id"], planet["name"], "Planet", planet["layers"]["surface"], "data/system.json", first_image(f"world/renders/{planet['id']}.webp", f"world/renders/{planet['id']}_surface.webp"), [
            ("Id", planet["id"]),
            ("Angle", planet["angle"]),
            ("Distance", planet["distance"]),
            ("Radius", planet["radius"]),
            ("Radius km", planet["radius_km"]),
            ("Spin", planet["spin"]),
            ("Ring", planet["ring"]),
            ("Moon", planet["moon"]),
            ("Junk", planet["junk"]),
            ("Colors", planet["colors"]),
            ("Legal", planet["legal"]),
            ("Protected", planet["protected"]),
            ("Resource", planet["resource"]),
            ("Orbit", planet["layers"]["orbit"]),
            ("Atmosphere", planet["layers"]["atmosphere"]),
            ("Surface", planet["layers"]["surface"]),
            ("Crust", planet["layers"]["crust"]),
            ("Biosign", planet["layers"]["biosign"]),
            ("Ruins", planet["layers"]["ruins"]),
            ("Legal note", planet["layers"]["legal"]),
        ], ["planet", planet["id"]]))
    return rows


def build_terrain():
    rows = []
    for planet in SYSTEM["planets"]:
        rows.append(item("terrain", planet["id"], planet["name"], "Planet", planet["layers"]["surface"], "data/system.json", first_image(f"world/renders/{planet['id']}.webp", f"world/renders/{planet['id']}_surface.webp"), [
            ("Id", planet["id"]),
            ("Distance", planet["distance"]),
            ("Radius", planet["radius"]),
            ("Radius km", planet["radius_km"]),
            ("Spin", planet["spin"]),
            ("Ring", planet["ring"]),
            ("Moon", planet["moon"]),
            ("Junk", planet["junk"]),
            ("Legal", planet["legal"]),
            ("Protected", planet["protected"]),
            ("Orbital resource", planet["resource"]),
            ("Orbit", planet["layers"]["orbit"]),
            ("Atmosphere", planet["layers"]["atmosphere"]),
            ("Crust", planet["layers"]["crust"]),
            ("Biosign", planet["layers"]["biosign"]),
            ("Ruins", planet["layers"]["ruins"]),
            ("Legal note", planet["layers"]["legal"]),
        ], ["planet", planet["id"]]))
        rows.append(item("terrain", f"{planet['id']}_surface", f"{planet['name']} surface map", "Surface texture", "Spherical surface texture used by the orbital globe.", "world/renders", first_image(f"world/renders/{planet['id']}_surface.webp"), [
            ("Asset", f"world/renders/{planet['id']}_surface.webp"),
        ], ["surface", planet["id"]]))
        site = LANDING_SITES.get(planet["id"])
        if site:
            rows.append(item("terrain", f"site_{planet['id']}", site, "Landing site", f"Named landing site on {planet['name']}.", "surface/sortie.gd, ui/compass_catalog.gd", first_image(f"world/renders/{planet['id']}_surface.webp", f"world/renders/{planet['id']}.webp"), [
                ("World", planet["name"]),
                ("World id", planet["id"]),
                ("Planet radius km", planet["radius_km"]),
            ], ["landing", planet["id"]]))

    rows.append(item("terrain", "mire_moon", "Mire moon", "Moon", "Airless moon above Mire.", "data/system.json, ui/compass_catalog.gd", first_image("world/renders/moon.webp", "world/renders/moon_surface.webp"), [
        ("Parent", "Mire"), ("Moon flag", True),
    ], ["moon"]))
    rows.append(item("terrain", "moon_surface", "Moon surface map", "Surface texture", "Surface texture for the airless moon.", "world/renders", first_image("world/renders/moon_surface.webp"), [
        ("Asset", "world/renders/moon_surface.webp"),
    ], ["surface"]))

    for world, biomes in ATLAS_WORLDS.items():
        planet = next(p for p in SYSTEM["planets"] if p["id"] == world)
        for biome in biomes:
            amount = biome.get("amount", planet["resource"]["amount"])
            rows.append(item("terrain", f"biome_{world}_{biome['id']}", biome["label"], "Biome", f"{planet['name']} habitat. Harvest: {biome['name']}.", "surface/atlas.gd", first_image(f"world/renders/{biome['id']}.webp", f"world/renders/{biome.get('art', '')}.webp"), [
                ("World", planet["name"]),
                ("Resource id", biome["id"]),
                ("Resource", biome["name"]),
                ("Stock", amount),
                ("Price", PRICES.get(biome["id"])),
                ("Color", biome["color"]),
            ], ["biome", world]))

    for belt in HARVEST["belts"]:
        rows.append(item("terrain", belt["id"], belt["name"], "Ore belt", "Named harvest belt.", "data/harvest.json", first_image("world/renders/rock_0.webp"), [
            ("Radius", belt["radius"]), ("Width", belt["width"]), ("Angle", belt["angle"]),
            ("Arc", belt["arc"]), ("Count", belt["count"]), ("Mix", belt["mix"]),
        ], ["belt"]))
    slat = SYSTEM["belt"]
    rows.append(item("terrain", slat["id"], slat["name"], "Ore belt", "System belt recorded in the Reach chart.", "data/system.json", first_image("world/renders/rock_1.webp"), [
        ("Radius", slat["radius"]), ("Width", slat["width"]), ("Count", slat["count"]),
    ], ["belt"]))
    for field in HARVEST["fields"]:
        rows.append(item("terrain", field["id"], field["name"], "Debris field", "Torn-plate field.", "data/harvest.json", first_image("world/renders/wreck_plate.webp"), [
            ("Angle", field["angle"]), ("Distance", field["distance"]), ("Spread", field["spread"]), ("Count", field["count"]),
        ], ["debris"]))
    for i in range(6):
        rows.append(item("terrain", f"rock_{i}", f"Asteroid surface {i}", "Asteroid texture", "One of six asteroid surfaces used on belt rocks.", "world/renders", first_image(f"world/renders/rock_{i}.webp"), [
            ("Asset", f"world/renders/rock_{i}.webp"),
        ], ["rock"]))

    climates = [
        ("cinder-heat", CLAIM["climate_line"], CLAIM["crop"]),
        ("ash-shade", "Lee of the ash dome.", CLAIM["shade"]),
        ("kiln-glass", "Kiln under the dome.", CLAIM["kiln"]),
        ("rime-cold", "Windward face of the ash dome.", CLAIM["rime"]),
    ]
    for cid, note, crop in climates:
        rows.append(item("terrain", f"climate_{cid}", cid, "Homestead climate", note, "data/claim.json", first_image(f"world/renders/{crop['id']}.webp"), [
            ("Crop", crop["name"]), ("Grow seconds", crop["grow_seconds"]), ("Pocket", CLAIM["pocket_id"]),
        ], ["climate", "homestead"]))
    return rows


def build_environment():
    rows = []
    rows.append(item("environment", SYSTEM["id"], SYSTEM["name"], "Star system", "Playable Reach. The sky render is the sector backdrop.", "data/system.json, world/renders/reach.webp", first_image("world/renders/reach.webp"), [
        ("Id", SYSTEM["id"]), ("Seed", SYSTEM["seed"]),
    ], ["reach"]))
    star = SYSTEM["star"]
    rows.append(item("environment", star["id"], star["name"], "Star", "Ashen Reach star.", "data/system.json", first_image("world/renders/ash_lamp.webp"), [
        ("Radius", star["radius"]), ("Color", star["color"]),
    ], ["star"]))
    city = SYSTEM["city"]
    rows.append(item("environment", city["id"], city["name"], "City", "Spindle city. Upgrades are fitted here.", "data/system.json", None, [
        ("Angle", city["angle"]), ("Distance", city["distance"]), ("Radius", city["radius"]),
    ], ["city"]))
    pocket = SYSTEM["pocket"]
    rows.append(item("environment", pocket["id"], pocket["name"], "Station", "Claim pocket and market.", "data/system.json", first_image("world/renders/latch.webp"), [
        ("Anchor", pocket["anchor"]), ("Angle", pocket["angle"]), ("Distance", pocket["distance"]), ("Radius", pocket["radius"]),
    ], ["station"]))
    nest = SYSTEM["nest"]
    rows.append(item("environment", nest["id"], nest["name"], "Stronghold", "Red Keel nest.", "data/system.json", None, [
        ("Angle", nest["angle"]), ("Distance", nest["distance"]),
    ], ["stronghold"]))
    rows.append(item("environment", "vellum_rings", "Vellum rings", "Planetary ring", "Tilted ring system around Vellum.", "data/system.json, world/renders/rings.webp", first_image("world/renders/rings.webp"), [
        ("World", "Vellum"),
    ], ["ring"]))
    for zid, zone in SYSTEM["zones"].items():
        rows.append(item("environment", f"zone_{zid}", f"{zid.capitalize()} zone", "Rule zone", "Faction rule layer.", "data/system.json", None, [
            ("Anchor", zone["anchor"]), ("Radius", zone["radius"]),
        ], ["zone"]))
    for fid, faction in FACTIONS.items():
        rows.append(item("environment", fid, faction["name"], "Faction", faction["blurb"], "data/factions.json", None, [
            ("Kind", faction["kind"]), ("Temper", faction["temper"]), ("Heat to engage", faction["heat_to_engage"]), ("Color", faction["color"]),
        ], ["faction"]))

    rows.append(item("environment", "claim_core", CLAIM["core"]["name"], "Homestead structure", "Printed from cinder-ore and planted in Hollow Latch.", "data/claim.json", first_image("world/renders/claim_core.webp"), [
        ("Cargo id", CLAIM["core"]["cargo_id"]), ("Cost", CLAIM["core"]["cost"]), ("Integrity max", CLAIM["integrity_max"]),
        ("Crack range", CLAIM["crack_range"]), ("Crack DPS", CLAIM["crack_dps"]),
    ], ["homestead"]))
    rows.append(item("environment", "ash_dome", CLAIM["dome"]["name"], "Homestead structure", "Dome raised over the claim.", "data/claim.json", first_image("world/renders/dome.webp"), [
        ("Cost", CLAIM["dome"]["cost"]),
    ], ["homestead"]))
    rows.append(item("environment", "lamp_ward", CLAIM["ward"]["name"], "Homestead structure", "Ward that slows a core crack.", "data/claim.json", first_image("world/renders/lamp_lichen.webp"), [
        ("Cost", CLAIM["ward"]["cost"]),
    ], ["homestead"]))
    rows.append(item("environment", "core_patch", CLAIM["patch"]["name"], "Homestead structure", "Repairs a damaged live core.", "data/claim.json", first_image("world/renders/alloy_billet.webp"), [
        ("Cost", CLAIM["patch"]["cost"]), ("Restore", CLAIM["patch"]["restore"]),
    ], ["homestead"]))

    listed_goods = set()
    for key in ["crop", "shade", "kiln", "rime"]:
        crop = CLAIM[key]
        mat = MATERIALS.get(crop["id"], {})
        listed_goods.add(crop["id"])
        rows.append(item("environment", crop["id"], crop["name"], "Homestead crop", f"Grows in {crop['climate']}.", "data/claim.json, data/harvest.json", first_image(f"world/renders/{crop['id']}.webp"), [
            ("Climate", crop["climate"]), ("Grow seconds", crop["grow_seconds"]), ("Yield", crop["yield_name"]),
            ("Price", PRICES.get(crop["yield_id"])), ("Hardness", mat.get("hardness")),
        ], ["crop"]))
    for key in ["animal", "moth", "newt", "hare"]:
        animal = CLAIM[key]
        rows.append(item("environment", animal["id"], animal["name"], "Homestead animal", "Claim livestock. Dies if unfed.", "data/claim.json", first_image(f"world/renders/{animal['id']}.webp"), [
            ("Cost", animal["cost"]), ("Feed", animal["feed_id"]), ("Hunger seconds", animal["hunger_seconds"]),
        ], ["animal"]))

    for world, spec in FAUNA.items():
        rows.append(item("environment", f"hunter_{world}", spec["hunter"], "Surface hunter", f"{spec['attack']} predator on {world}.", "surface/fauna.gd", None, [
            ("World", world), ("Attack", spec["attack"]), ("HP", spec["hp"]), ("Speed", spec["speed"]),
            ("Reach", spec["reach"]), ("Wind-up s", spec["wind"]), ("Damage", spec["damage"]),
            ("Area", spec["area"]), ("Cooldown s", spec["cooldown"]),
        ], ["fauna", world]))
        grazer_art = {"cinder": "cinder_newt", "mire": "lamp_moth", "vellum": "rime_hare"}[world]
        grazer_name = spec["grazer"] if spec["grazer"] != CLAIM["hare"]["name"] else f"{spec['grazer']} (surface)"
        rows.append(item("environment", f"grazer_{world}", grazer_name, "Surface grazer", f"Harmless wildlife on {world}.", "surface/fauna.gd, README.md", first_image(f"world/renders/{grazer_art}.webp"), [
            ("World", world),
        ], ["fauna", world]))

    synth_by_id = {row["id"]: row for row in HARVEST["synthetics"]}
    for mid, mat in MATERIALS.items():
        if mid in listed_goods:
            continue
        synth = synth_by_id.get(mid)
        pairs = [
            ("Hardness", mat.get("hardness")), ("Synthetic", mat.get("synthetic", False)),
            ("Price", PRICES.get(mid)), ("Albedo", mat.get("albedo")), ("Gloss", mat.get("gloss")),
        ]
        if synth:
            pairs += [("Pour seconds", synth["seconds"]), ("Pour cost", synth["cost"])]
        rows.append(item("environment", f"mat_{mid}", mat["name"], "Harvest material", "Belt, wreck, or refined material.", "data/harvest.json", first_image(f"world/renders/{mid}.webp"), pairs, ["material"]))
        listed_goods.add(mid)
    extra_goods = [
        "cinder_ore", "mire_peat", "vellum_rime", "salvage_parts", "scrap",
        "ember_kale", "obsidian", "sulfur", "blue_resin", "cryosalt", "aurora_quartz",
        "pumice", "scoria_plate", "spore_silk", "venom_sac", "glacier_opal", "frost_pelt",
    ]
    for gid in extra_goods:
        name = gid.replace("_", " ").capitalize()
        for planet in SYSTEM["planets"]:
            if planet["resource"]["id"] == gid:
                name = planet["resource"]["name"]
        for extras in list(ATLAS_WORLDS.values()) + list(ATLAS_EXTRAS.values()):
            for entry in extras:
                if entry["id"] == gid:
                    name = entry["name"]
        if gid in listed_goods:
            continue
        listed_goods.add(gid)
        art = GOOD_ART.get(gid, "")
        rows.append(item("environment", f"good_{gid}", name, "Harvest good", "Priced cargo good from harvest or planetfall.", "data/harvest.json, surface/atlas.gd", first_image(f"world/renders/{gid}.webp", f"world/renders/{art}.webp" if art else ""), [
            ("Price", PRICES.get(gid)),
            ("Art", art or gid),
        ], ["good"]))

    for job in HARVEST["forge"]:
        cost_label = ", ".join(f"{k} {v}" for k, v in job["cost"].items())
        rows.append(item("environment", f"forge_{job['id']}", f"Forge {job['out']} ({cost_label})", "Spindle forge recipe", "City-only metal recipe.", "data/harvest.json", first_image(f"world/renders/{job['out']}.webp"), [
            ("Output", job["out"]), ("Seconds", job["seconds"]), ("Yield", job.get("yield", 1)), ("Cost", job["cost"]),
        ], ["forge"]))

    clutter = HARVEST["clutter"]
    rows.append(item("environment", "reach_clutter", "Reach clutter", "World clutter", "Loose ore, latch plates, drift, and lamps seeded through the Reach.", "data/harvest.json", first_image("world/renders/scrap.webp"), [
        ("Loose rocks", HARVEST["loose"]), ("Derelicts", HARVEST["derelict_count"]),
        ("Latch count", clutter["latch_count"]), ("Latch giants", clutter["latch_giants"]),
        ("Latch plates", clutter["latch_plates"]), ("Drift count", clutter["drift_count"]),
        ("Drift giants", clutter["drift_giants"]), ("Drift plates", clutter["drift_plates"]),
        ("Outer", clutter["outer"]), ("Lamp count", clutter["lamp_count"]),
    ], ["clutter"]))
    rows.append(item("environment", "sentinel", "Sentinel", "World model", "Sentinel mesh and render used in the Reach.", "world/models, world/renders", first_image("world/renders/sentinel.webp"), [
        ("Model", "world/models/sentinel.glb"),
    ], ["model"]))
    rows.append(item("environment", "shard", "Shard", "World debris", "Debris mesh and render used with scrap and wreck plate.", "world/body_render.gd, world/renders", first_image("world/renders/shard.webp"), [
        ("Model", "world/models/shard.glb"), ("Asset", "world/renders/shard.webp"),
    ], ["debris"]))
    for hull, label in [("vesper", "Abandoned courier"), ("anvil", "Cold hauler"), ("skiff", "Dead skiff"), ("cutter", "Quiet cutter"), ("kestrel", "Broken beak")]:
        rows.append(item("environment", f"hulk_{hull}", label, "Derelict hull", "Abandoned hull type used as salvage.", "world/plasma_harvest.gd", first_image(f"ships/renders/{hull}.webp"), [
            ("Class", hull),
        ], ["derelict"]))
    return rows


def ship_stat_fields(ship: dict) -> list[tuple]:
    gun = ship["gun"]
    return [
        ("Id", ship["id"]),
        ("Playable", ship["playable"]),
        ("Callsign", ship.get("callsign")),
        ("Role", ship["role"]),
        ("Mass", ship["mass"]),
        ("Thrust", ship["thrust"]),
        ("Turn", ship["turn"]),
        ("Strafe", ship["strafe"]),
        ("HP", ship["hp"]),
        ("Screen", ship.get("screen", 0)),
        ("Cargo", ship["cargo"]),
        ("Power", ship["power"]),
        ("Power draw", ship["power_draw"]),
        ("Signature", ship["signature"]),
        ("Sensor", ship["sensor"]),
        ("Radius", ship["radius"]),
        ("Hangar", ship.get("hangar")),
        ("Slots", ship.get("slots")),
        ("Yard", ship.get("yard")),
        ("Gun damage", gun["damage"]),
        ("Gun cooldown s", gun["cooldown"]),
        ("Gun speed", gun["speed"]),
        ("Gun range", gun["range"]),
        ("Bounty", ship.get("bounty")),
        ("Starting craft", ship.get("starting_craft")),
        ("Plate mm", PLATE.get(ship["id"], 26.0)),
    ]


def build_ships():
    rows = []
    for sid, ship in SHIPS.items():
        rows.append(item("ship", sid, ship["class_name"], "Hull", ship.get("select_blurb") or f"{ship['role']} hull.", "data/ships.json", first_image(f"ships/renders/{sid}_portrait.webp", f"ships/renders/{sid}.webp"), ship_stat_fields(ship), ["hull", ship["role"]]))
    for base, variants in TRAFFIC.items():
        ship = SHIPS[base]
        for vid in variants:
            if vid == base:
                continue
            rows.append(item("ship", vid, f"{ship['class_name']} ({vid})", "Traffic livery", "Local-traffic art variant. Combat stats come from the parent hull class.", "ships/silhouette.gd, data/ships.json", first_image(f"ships/renders/{vid}_portrait.webp", f"ships/renders/{vid}.webp"), [
                ("Parent hull", base), *ship_stat_fields(ship),
            ], ["traffic", base]))
    for cid, craft in CRAFT.items():
        pairs = [
            ("Id", cid), ("Speed", craft["speed"]), ("Battery", craft["battery"]),
            ("Drain", craft["drain"]), ("HP", craft["hp"]), ("Work", craft["work"]), ("Radius", craft["radius"]),
        ]
        if "gun" in craft:
            pairs += [("Gun damage", craft["gun"]["damage"]), ("Gun cooldown s", craft["gun"]["cooldown"]), ("Gun range", craft["gun"]["range"])]
        recipe = next((r for r in CRAFT_RECIPES if r["craft"] == cid and "print" not in r), None)
        pairs += recipe_fields(recipe)
        rows.append(item("ship", cid, craft["name"], "Hangar craft", craft["job"], "data/craft.json", first_image(f"ships/renders/{cid}_portrait.webp", f"ships/renders/{cid}.webp"), pairs, ["craft"]))
    for recipe in CRAFT_RECIPES:
        if "print" not in recipe:
            continue
        craft = CRAFT[recipe["craft"]]
        hp = craft["hp"] + 12
        speed = craft["speed"] * 1.15
        pairs = [
            ("Blueprint id", recipe["id"]),
            ("Base craft", craft["name"]),
            ("HP", hp),
            ("Speed", round(speed, 2)),
            ("Unlock", f"Defeat {PRINT_SOURCES[recipe['print']]}"),
            ("Forge seconds", recipe.get("seconds")),
            ("Cost", recipe["cost"]),
        ]
        if "gun" in craft:
            pairs.append(("Gun damage", craft["gun"]["damage"] + 2))
        rows.append(item("ship", recipe["id"], recipe["name"], "Rare fleet variant", "Rare wing hull. Gains 12 hull and 15% speed; armed boats also gain 2 gun damage.", "data/harvest.json, world/plasma_harvest.gd", first_image(f"ships/renders/{recipe['craft']}_portrait.webp"), pairs, ["rare", "craft"]))
    return rows


def build_upgrades():
    rows = []
    for mid, mod in MODULES.items():
        recipe = RECIPES.get(mid)
        yard_on = [sid for sid, ship in SHIPS.items() if mid in ship.get("yard", [])]
        pairs = [
            ("Id", mid), ("Family", mod["family"]), ("Slot", mod["slot"]),
            ("Shape", mod.get("shape") or "none"), ("Effects", mod["effects"]),
            ("Starter yard", yard_on or None),
        ] + recipe_fields(recipe)
        if mid == "rust_relic":
            pairs.append(("Mining", "Cuts ore 50% faster while fitted and not sheared"))
        rows.append(item("upgrade", mid, mod["name"], "Ship module", mod["blurb"], "data/modules.json, data/harvest.json", first_image(MODULE_ART.get(mid, ""), f"ships/renders/{mod.get('shape')}.webp"), pairs, [mod["family"], mod["slot"]]))

    rows.append(item("upgrade", "paint_factory", "Factory paint", "Livery", "Default finish. Paint is free in the upgrade dock.", "ui/upgrade_dock.gd", None, [
        ("Paint", "Factory"),
    ], ["paint"]))
    for name, color in LIVERY.items():
        rows.append(item("upgrade", f"paint_{name.lower()}", f"{name} paint", "Livery", "Free paint finish.", "world/penetration.gd", None, [
            ("Color", color),
        ], ["paint"]))

    rows.append(item("upgrade", "upgrade_scout", "Scout suit", "Jumper upgrade", "Default jumper suit.", "surface/hud.gd", None, [
        ("Speed", "5.2 m/s"),
    ], ["jumper"]))
    rows.append(item("upgrade", "upgrade_heavy", "Heavy suit", "Jumper upgrade", "Adds 25 shield and walks at 4.6 m/s.", "surface/hud.gd", None, [
        ("Shield bonus", 25), ("Speed", "4.6 m/s"),
    ], ["jumper"]))
    rows.append(item("upgrade", "barrel_kit", "Barrel kit", "Jumper upgrade", "Permanent barrel upgrade. Costs one local material.", "surface/hud.gd, surface/sortie.gd", None, [
        ("Damage bonus", "+26%"), ("Carbine damage", 24), ("Scattergun damage", 78), ("Cost", "1 local material"),
    ], ["jumper"]))
    techs = {
        "cinder": ("Bore lining", "Faster reloads on both weapons", "Reload multiplier 0.7"),
        "mire": ("Biocatalyst", "Medkits heal 90 instead of 60", "Medkit heal 90"),
        "vellum": ("Cryocells", "Increase maximum shield by 20", "Shield +20"),
    }
    for site, (name, blurb, effect) in techs.items():
        rows.append(item("upgrade", f"tech_{site}", name, "Jumper research", blurb, "surface/jumper.gd", first_image(f"world/renders/{site}.webp"), [
            ("Planet", site), ("Effect", effect), ("Cost", "1 local material"),
        ], ["jumper", "research"]))

    projects = {
        "cinder": ("Ammo harness", "+50% ammunition reserve", "Reserve 180 and 48"),
        "mire": ("Field panniers", "+4 field pack slots", "Pack capacity 12"),
        "vellum": ("Dash regulator", "Dash cooldown drops to 1.8 s", "Dash cooldown 1.8 s"),
    }
    mastery = {
        "cinder": ("Fuse regulator", "Grenade cooldown drops to 5 s", "Grenade cooldown 5 s"),
        "mire": ("Trauma pouch", "Carry 3 medkits from the jumper", "Medkit capacity 3"),
        "vellum": ("Flux coil", "Passive shield recovery rises to 13/s", "Shield recovery 13/s"),
    }
    for site, (name, blurb, effect) in projects.items():
        extras = ATLAS_EXTRAS[site]
        cost = ", ".join(f"{entry['name']} 1" for entry in extras)
        rows.append(item("upgrade", f"project_{site}", name, "Jumper project", blurb, "surface/jumper.gd", first_image(f"world/renders/{site}.webp"), [
            ("Planet", site), ("Effect", effect), ("Cost", cost), ("Requires", techs[site][0]),
        ], ["jumper", "project"]))
    for site, (name, blurb, effect) in mastery.items():
        biomes = ATLAS_WORLDS[site]
        cost = f"{biomes[1]['name']} 2, {biomes[2]['name']} 1"
        rows.append(item("upgrade", f"mastery_{site}", name, "Jumper mastery", blurb, "surface/jumper.gd", first_image(f"world/renders/{site}.webp"), [
            ("Planet", site), ("Effect", effect), ("Cost", cost), ("Requires", projects[site][0]),
        ], ["jumper", "mastery"]))

    for recipe in CRAFT_RECIPES:
        craft = CRAFT[recipe["craft"]]
        name = recipe.get("name", craft["name"])
        pairs = [
            ("Recipe id", recipe["id"]),
            ("Craft", recipe["craft"]),
            ("Seconds", recipe.get("seconds")),
            ("Cost", recipe["cost"]),
        ] + recipe_fields(recipe)
        if "print" in recipe:
            pairs += [("HP", craft["hp"] + 12), ("Speed", round(craft["speed"] * 1.15, 2))]
            if "gun" in craft:
                pairs.append(("Gun damage", craft["gun"]["damage"] + 2))
        rows.append(item("upgrade", f"plan_{recipe['id']}", name, "Fleet build plan", craft["job"], "data/harvest.json", first_image(f"ships/renders/{recipe['craft']}_portrait.webp"), pairs, ["craft plan"]))
    return rows


HTML = r"""<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Dark Sector Upgrade Catalog</title>
<style>
@font-face { font-family: Orbitron; src: url("__ORBITRON__") format("truetype"); font-display: swap; }
@font-face { font-family: Rajdhani; src: url("__RAJDHANI__") format("truetype"); font-display: swap; }
:root {
  --bg: #071018;
  --panel: #0d1b27;
  --line: #2d5366;
  --cyan: #69def2;
  --gold: #ffc076;
  --text: #e7f7ff;
  --muted: #8fb0bf;
  --card: #102433;
}
* { box-sizing: border-box; }
html, body { margin: 0; background: var(--bg); color: var(--text); font-family: Rajdhani, "Segoe UI", sans-serif; }
body { min-height: 100vh; }
header { padding: 22px 22px 10px; border-bottom: 1px solid var(--line); background: linear-gradient(#0b1a26, #071018); }
h1 { margin: 0; font-family: Orbitron, sans-serif; font-size: 26px; letter-spacing: .08em; color: var(--cyan); }
.sub { color: var(--muted); margin: 8px 0 0; max-width: 980px; }
.toolbar { display: flex; flex-wrap: wrap; gap: 10px; padding: 14px 22px; align-items: center; }
.tabs { display: flex; flex-wrap: wrap; gap: 8px; }
.tab, .chip, button.search-clear {
  border: 1px solid var(--line); background: #0b1822; color: var(--text);
  padding: 8px 12px; cursor: pointer; font: inherit; font-size: 16px;
}
.tab-radio { position: absolute; opacity: 0; pointer-events: none; }
.tab[aria-selected="true"], .chip.on { border-color: var(--gold); color: #17120b; background: var(--gold); }
#tab-armor:checked ~ .toolbar label[for="tab-armor"],
#tab-weapon:checked ~ .toolbar label[for="tab-weapon"],
#tab-terrain:checked ~ .toolbar label[for="tab-terrain"],
#tab-planets:checked ~ .toolbar label[for="tab-planets"],
#tab-environment:checked ~ .toolbar label[for="tab-environment"],
#tab-ship:checked ~ .toolbar label[for="tab-ship"],
#tab-upgrade:checked ~ .toolbar label[for="tab-upgrade"] { border-color: var(--gold); color: #17120b; background: var(--gold); }
input[type="search"] {
  flex: 1; min-width: 220px; background: #08141d; color: var(--text);
  border: 1px solid var(--line); padding: 9px 12px; font: inherit; font-size: 16px;
}
.meta { padding: 0 22px 10px; color: var(--muted); }
.grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(280px, 1fr)); gap: 14px; padding: 8px 22px 28px; }
.panel { display: none; }
#tab-armor:checked ~ main #panel-armor,
#tab-weapon:checked ~ main #panel-weapon,
#tab-terrain:checked ~ main #panel-terrain,
#tab-planets:checked ~ main #panel-planets,
#tab-environment:checked ~ main #panel-environment,
#tab-ship:checked ~ main #panel-ship,
#tab-upgrade:checked ~ main #panel-upgrade { display: grid; }
.card { background: var(--card); border: 1px solid var(--line); display: flex; flex-direction: column; min-height: 100%; }
.card img, .thumb { width: 100%; height: 150px; object-fit: contain; background: #07131c center / contain no-repeat; }
.card[hidden] { display: none; }
.card .body { padding: 12px 12px 14px; display: flex; flex-direction: column; gap: 8px; flex: 1; }
.kind { color: var(--gold); font-size: 13px; letter-spacing: .08em; text-transform: uppercase; }
.card h2 { margin: 0; font-size: 22px; font-family: Orbitron, sans-serif; font-weight: 500; }
.blurb { color: var(--muted); margin: 0; }
.stats { display: grid; grid-template-columns: 1fr 1fr; gap: 6px 10px; margin: 0; }
.stats div { border-top: 1px solid #1d3a4a; padding-top: 4px; }
.stats dt { color: var(--muted); font-size: 12px; text-transform: uppercase; letter-spacing: .06em; }
.stats dd { margin: 0; overflow-wrap: anywhere; }
.source { color: #6f93a0; font-size: 13px; margin-top: auto; overflow-wrap: anywhere; }
.status { display: flex; flex-wrap: wrap; gap: 6px; }
.status button {
  border: 1px solid var(--line); background: #0b1822; color: var(--text);
  padding: 6px 8px; cursor: pointer; font: inherit; font-size: 14px;
}
.status button[aria-pressed="true"] { border-color: var(--gold); color: #17120b; background: var(--gold); }
.card[data-status="progress"] { border-color: #d7a15a; }
.card[data-status="done"] { border-color: #69def2; }
.card[data-status="done"] .status button[aria-pressed="true"] { border-color: var(--cyan); background: var(--cyan); }
.empty { padding: 40px 22px; color: var(--muted); }
footer { padding: 16px 22px 28px; color: var(--muted); border-top: 1px solid var(--line); }
@media (max-width: 720px) {
  header { padding: 10px 12px 8px; }
  h1 { font-size: 18px; }
  .toolbar, .meta, .grid, footer { padding-left: 12px; padding-right: 12px; }
  .toolbar { padding-top: 10px; padding-bottom: 8px; }
  .tab { padding: 6px 8px; font-size: 14px; }
  .thumb, .card img { height: 96px; }
  .card h2 { font-size: 18px; }
  .stats { grid-template-columns: 1fr; }
  input[type="search"] { min-width: 0; width: 100%; }
}
__IMAGE_CSS__
</style>
</head>
<body>
__TAB_RADIOS__
<header>
  <h1>DARK SECTOR UPGRADE CATALOG</h1>
</header>
<div class="toolbar">
  <div class="tabs" id="tabs">__TAB_LABELS__</div>
  <input id="q" type="search" placeholder="Search name, id, slot, material, or stat">
</div>
<p class="meta" id="meta">__META__</p>
<main id="grid">
__PANELS__
</main>
<p class="empty" id="empty" hidden>No items match this search.</p>
<footer>
  Sources: data/ships.json, data/modules.json, data/craft.json, data/harvest.json, data/system.json, data/claim.json, data/factions.json, surface/atlas.gd, surface/fauna.gd, surface/sortie.gd, surface/jumper.gd, world/penetration.gd, world/salvo.gd, world/raiders.gd, craft/wing.gd, ships/renders, world/renders.
</footer>
<script>
const TABS = [
  ["armor", "Armor"],
  ["weapon", "Weapon"],
  ["terrain", "Terrain"],
  ["planets", "Planets"],
  ["environment", "Environment asset"],
  ["ship", "Ship"],
  ["upgrade", "Ship upgrade"]
];
const STATUS_KEY = "dark-sector-upgrade-catalog-status";
const STATUSES = ["todo", "progress", "done"];
const meta = document.getElementById("meta");
const empty = document.getElementById("empty");
const q = document.getElementById("q");
let statusMap = loadStatus();

function loadStatus() {
  try {
    const raw = localStorage.getItem(STATUS_KEY);
    const parsed = raw ? JSON.parse(raw) : {};
    return parsed && typeof parsed === "object" ? parsed : {};
  } catch (err) {
    return {};
  }
}
function saveStatus() {
  try { localStorage.setItem(STATUS_KEY, JSON.stringify(statusMap)); } catch (err) {}
}
function statusOf(key) {
  const value = statusMap[key];
  return STATUSES.includes(value) ? value : "todo";
}
function activeTab() {
  const checked = document.querySelector('input[name="catalog-tab"]:checked');
  return checked ? checked.id.replace("tab-", "") : "armor";
}
function applyCardStatus(card) {
  const status = statusOf(card.dataset.key);
  card.dataset.status = status;
  card.querySelectorAll(".status [data-status]").forEach(btn => {
    btn.setAttribute("aria-pressed", btn.dataset.status === status ? "true" : "false");
  });
}
function applyAllStatus() {
  document.querySelectorAll(".card").forEach(applyCardStatus);
}
function refresh() {
  const tab = activeTab();
  const query = q.value.trim().toLowerCase();
  const panel = document.getElementById("panel-" + tab);
  const cards = [...panel.querySelectorAll(".card")];
  let shown = 0;
  let progressCount = 0;
  let doneCount = 0;
  cards.forEach(card => {
    const match = !query || (card.dataset.search || "").includes(query);
    card.hidden = !match;
    if (match) shown += 1;
    if (card.dataset.status === "progress") progressCount += 1;
    if (card.dataset.status === "done") doneCount += 1;
  });
  const label = TABS.find(entry => entry[0] === tab)[1];
  const total = document.querySelectorAll(".card").length;
  meta.textContent = `${label} · ${shown} shown · ${cards.length} in category · ${progressCount} in progress · ${doneCount} complete · ${total} catalogued`;
  empty.hidden = shown !== 0;
  document.documentElement.dataset.shown = String(shown);
}
document.querySelectorAll('input[name="catalog-tab"]').forEach(input => {
  input.addEventListener("change", refresh);
});
q.addEventListener("input", refresh);
document.getElementById("grid").addEventListener("click", (e) => {
  const btn = e.target.closest(".status [data-status]");
  if (!btn) return;
  const card = btn.closest(".card");
  if (!card) return;
  statusMap[card.dataset.key] = btn.dataset.status;
  saveStatus();
  applyCardStatus(card);
  refresh();
});
const initialTab = location.hash.replace("#", "");
const initialInput = document.getElementById("tab-" + initialTab);
if (initialInput) initialInput.checked = true;
applyAllStatus();
refresh();
</script>
</body>
</html>
"""


TABS = [
    ("armor", "Armor"),
    ("weapon", "Weapon"),
    ("terrain", "Terrain"),
    ("planets", "Planets"),
    ("environment", "Environment asset"),
    ("ship", "Ship"),
    ("upgrade", "Ship upgrade"),
]
STATUSES = [("todo", "Not started"), ("progress", "In progress"), ("done", "Complete")]


def esc(value) -> str:
    return html.escape(str(value), quote=True)


def image_class(rel: str) -> str:
    return "img-" + re.sub(r"[^a-z0-9]+", "-", rel.lower()).strip("-")


def search_blob(item: dict) -> str:
    parts = [item["name"], item["id"], item["kind"], item["blurb"], item["source"], *item.get("tags", [])]
    parts.extend(f"{field['label']} {field['value']}" for field in item["fields"])
    return " ".join(parts).lower()


def render_card(item: dict) -> str:
    thumb = ""
    if item.get("image"):
        thumb = f'<div class="thumb {image_class(item["image"])}" role="img" aria-label="{esc(item["name"])}"></div>'
    fields = "".join(
        f"<div><dt>{esc(field['label'])}</dt><dd>{esc(field['value'])}</dd></div>"
        for field in item["fields"]
    )
    buttons = "".join(
        f'<button type="button" data-status="{status}" aria-pressed="{"true" if status == "todo" else "false"}">{label}</button>'
        for status, label in STATUSES
    )
    key = f"{item['tab']}:{item['id']}"
    return (
        f'<article class="card" data-key="{esc(key)}" data-status="todo" data-search="{esc(search_blob(item))}">'
        f"{thumb}<div class=\"body\">"
        f"<div class=\"kind\">{esc(item['kind'])}</div>"
        f"<h2>{esc(item['name'])}</h2>"
        f"<div class=\"status\" role=\"group\" aria-label=\"Upgrade status for {esc(item['name'])}\">{buttons}</div>"
        f"<p class=\"blurb\">{esc(item['blurb'])}</p>"
        f"<dl class=\"stats\">{fields}</dl>"
        f"<div class=\"source\">{esc(item['source'])}</div>"
        f"</div></article>"
    )


def render_image_css() -> str:
    rules = []
    for rel, uri in IMAGE_BANK.items():
        rules.append(f".{image_class(rel)}{{background-image:url(\"{uri}\")}}")
    return "\n".join(rules)


def render_shell(catalog: list[dict]) -> dict[str, str]:
    counts = {tab: 0 for tab, _ in TABS}
    for item in catalog:
        counts[item["tab"]] = counts.get(item["tab"], 0) + 1
    radios = []
    labels = []
    panels = []
    for index, (tab, label) in enumerate(TABS):
        checked = " checked" if index == 0 else ""
        radios.append(f'<input class="tab-radio" type="radio" name="catalog-tab" id="tab-{tab}"{checked}>')
        labels.append(f'<label class="tab" for="tab-{tab}">{esc(label)} ({counts[tab]})</label>')
        cards = "".join(render_card(item) for item in catalog if item["tab"] == tab)
        panels.append(f'<section class="grid panel" id="panel-{tab}" data-tab="{tab}">{cards}</section>')
    armor_count = counts["armor"]
    return {
        "radios": "\n".join(radios),
        "labels": "".join(labels),
        "panels": "\n".join(panels),
        "meta": f"Armor · {armor_count} shown · {armor_count} in category · 0 in progress · 0 complete · {len(catalog)} catalogued",
        "image_css": render_image_css(),
    }


def main() -> None:
    IMAGE_BANK.clear()
    catalog = (
        build_armor()
        + build_weapons()
        +         build_terrain()
        + build_planets()
        + build_environment()
        + build_ships()
        + build_upgrades()
    )
    shell = render_shell(catalog)
    html = (
        HTML.replace("__ORBITRON__", data_uri("ui/fonts/orbitron.ttf") or "")
        .replace("__RAJDHANI__", data_uri("ui/fonts/rajdhani.ttf") or "")
        .replace("__IMAGE_CSS__", shell["image_css"])
        .replace("__TAB_RADIOS__", shell["radios"])
        .replace("__TAB_LABELS__", shell["labels"])
        .replace("__PANELS__", shell["panels"])
        .replace("__META__", shell["meta"])
    )
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(html)
    counts = {}
    for row in catalog:
        counts[row["tab"]] = counts.get(row["tab"], 0) + 1
    env_ids = [row["id"] for row in catalog if row["tab"] == "environment"]
    if len(env_ids) != len(set(env_ids)):
        raise SystemExit("environment tab has duplicate ids")
    chars = len(html)
    if chars >= MAX_HTML_CHARS:
        raise SystemExit(f"catalog HTML is {chars} characters; must stay under {MAX_HTML_CHARS}")
    print(f"wrote {OUT}")
    print(json.dumps(counts, indent=2))
    print("total", len(catalog))
    print("chars", chars)
    print("bytes", OUT.stat().st_size)


if __name__ == "__main__":
    main()
