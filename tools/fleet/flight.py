"""Export the same shipyard assemblies as lit +X-forward, Y-up Godot meshes."""

import sys
from pathlib import Path

import bpy
import resources
from fittings import fittings
from latch import latch
from models import models
from studio import assemble, paints, reset

OUT = Path(__file__).resolve().parents[2] / "world" / "models"
OUT.mkdir(exist_ok=True)
GOODS = (
    "iron",
    "aluminum",
    "copper",
    "gold",
    "wreck_plate",
    "scrap",
    "shard",
    "claim_core",
    "dome",
    "sentinel",
    "ember_kale",
    "ash_hen",
)


def export(name):
    reset(name)
    scale = 1
    if name in models:
        build, scale = models[name]
        build()
    elif name in fittings:
        fittings[name]()
    elif name == "latch":
        latch()
    else:
        resources.build(name)
    assemble()
    # Join by hull, not by part: fast instancing and one surface per paint.
    scene = bpy.context.scene
    for obj in scene.objects:
        for modifier in list(obj.modifiers):
            if modifier.type == "BEVEL":
                modifier.segments = 1
            if name in GOODS or name == "latch":
                obj.modifiers.remove(modifier)
    bpy.ops.object.select_all(action="SELECT")
    bpy.context.view_layer.objects.active = next(o for o in scene.objects if o.type == "MESH")
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.join()
    hull = bpy.context.object
    hull.name = name
    hull.data.name = name
    hull.scale *= scale
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.material_slot_remove_unused()
    bpy.ops.object.editmode_toggle()
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.editmode_toggle()
    bpy.ops.export_scene.gltf(
        filepath=str(OUT / (name + ".glb")), export_animations=False, export_texcoords=False
    )
    print(name, len(hull.data.polygons), flush=True)


if __name__ == "__main__":
    # Cycles' procedural enamel graph isn't part of glTF; retain the underlying PBR paint.
    for mat in paints.values():
        graph = mat.node_tree
        for link in list(graph.nodes["Principled BSDF"].inputs["Base Color"].links):
            graph.links.remove(link)
        mat.use_backface_culling = True
    for key in sys.argv[1:] or [*models, *fittings, "latch", *GOODS]:
        export(key)
