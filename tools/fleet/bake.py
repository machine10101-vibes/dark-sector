"""Run with Python 3.13, bpy 5.3.1 and Pillow 13.0.0. Pass IDs for a partial bake."""

import json
import sys

from fittings import fittings
from models import models
from studio import OUT, assemble, jets, render, reset, studio


def bake(names):
    catalog = OUT / "fleet.json"
    entries = json.loads(catalog.read_text()) if catalog.exists() else {}
    for name in names:
        reset(name)
        build, scale = models[name] if name in models else (fittings[name], 1)
        build()
        assemble()
        scene = studio(8)
        size = (1280 if scale == 1 else 896) if name in models else 768
        bounds = render(name, scene, (0, 0, 1), size)
        entries[name] = {
            "bounds": [round(v * scale, 4) for v in bounds],
            "jets": [[round(v * scale, 4) for v in jet] for jet in jets],
        }
        catalog.write_text(json.dumps(entries, indent=2, sort_keys=True) + "\n")
        if name in models:
            render(name + "_portrait", scene, (0.51, -1, 0.47), 1600)


if __name__ == "__main__":
    bake(sys.argv[1:] or [*models, *fittings])
