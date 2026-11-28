"""Export the approved First Steps trees as compact, mobile-friendly GLBs.

Run from the project root with Blender 5.3:
    blender --background --python source_art/ValleyTrees/export_runtime_trees.py

Optional single-tree export:
    blender --background --python source_art/ValleyTrees/export_runtime_trees.py -- --only hollow_oak

The exporter uses the approved Blender master as its source of truth. It keeps
wood and moving foliage in separate meshes, reduces the dense source meshes,
and approximates their procedural shaders with per-face vertex colors so the
GLBs stay self-contained and require no manifest texture recipes.
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import bpy


PROJECT = Path(__file__).resolve().parents[2]
SOURCE = PROJECT / "source_art/ValleyTrees/FirstSteps_Tree_Collection.blend"
OUTPUT = PROJECT / "assets/environment/woodland/valley_trees/approved"

TREES = {
    "broad_elder": "Broad Elder",
    "forked_birch": "Forked Birch",
    "leaning_creek_tree": "Leaning Creek Tree",
    "tiered_hazel": "Tiered Hazel",
    "hollow_oak": "Hollow Oak",
    "weeping_willow": "Weeping Willow",
    "woodland_fir": "Woodland Fir",
    "berry_rowan": "Berry Rowan",
}

# Face targets after simplification. Trees are used repeatedly in the valley,
# so keep the source silhouettes but avoid its multi-million polygon sprays.
FACE_TARGETS = {"wood": 12_500, "foliage": 45_000, "moss": 5_000, "fruit": 1_500}
ROUGHNESS = {"wood": 0.82, "foliage": 0.72, "moss": 0.92, "fruit": 0.46}


def arguments() -> argparse.Namespace:
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--only", choices=tuple(TREES), help="export only one tree")
    parser.add_argument(
        "--diagnose", action="store_true",
        help="run the export preparation and report Blender mesh-validation changes without writing a GLB",
    )
    return parser.parse_args(argv)


def object_group(obj: bpy.types.Object) -> str:
    name = obj.name.lower()
    material_names = [mat.name.lower() for mat in obj.data.materials if mat]
    joined = " ".join(material_names)
    if "moss" in name or ("moss" in joined and "leaf" not in joined):
        return "moss"
    if any(token in joined for token in ("coral", "calyx", "berry")):
        return "fruit"
    if any(token in name for token in ("spray", "leader", "shoot")):
        return "foliage"
    if any(token in joined for token in ("leaf", "midrib", "shoot")):
        return "foliage"
    return "wood"


def material_color(material: bpy.types.Material) -> tuple[float, float, float, float]:
    """Sample color-ramp palettes into one representative linear color."""
    if material.node_tree:
        samples: list[tuple[float, float, float]] = []
        for node in material.node_tree.nodes:
            if node.type != "VALTORGB":
                continue
            ramp = node.color_ramp
            samples.extend(tuple(ramp.evaluate(i / 8.0)[:3]) for i in range(9))
        if samples:
            return tuple(sum(sample[i] for sample in samples) / len(samples) for i in range(3)) + (1.0,)
        bsdf = next((node for node in material.node_tree.nodes if node.type == "BSDF_PRINCIPLED"), None)
        if bsdf:
            socket = bsdf.inputs["Base Color"]
            if not socket.is_linked:
                return tuple(socket.default_value)
            rgba_nodes = [node for node in material.node_tree.nodes if node.type == "RGB"]
            if rgba_nodes:
                values = [tuple(node.outputs[0].default_value) for node in rgba_nodes]
                return tuple(sum(value[i] for value in values) / len(values) for i in range(4))
    return tuple(material.diffuse_color)


def make_vertex_color_material(name: str, roughness: float) -> bpy.types.Material:
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    material.diffuse_color = (1.0, 1.0, 1.0, 1.0)
    material.node_tree.nodes.clear()
    output = material.node_tree.nodes.new("ShaderNodeOutputMaterial")
    principled = material.node_tree.nodes.new("ShaderNodeBsdfPrincipled")
    vertex_color = material.node_tree.nodes.new("ShaderNodeVertexColor")
    vertex_color.layer_name = "Color"
    material.node_tree.links.new(vertex_color.outputs["Color"], principled.inputs["Base Color"])
    principled.inputs["Roughness"].default_value = roughness
    material.node_tree.links.new(principled.outputs["BSDF"], output.inputs["Surface"])
    return material


def color_mesh(mesh: bpy.types.Mesh, palette: dict[str, tuple[float, ...]]) -> None:
    layer = mesh.color_attributes.get("Color")
    if layer:
        mesh.color_attributes.remove(layer)
    layer = mesh.color_attributes.new(name="Color", type="BYTE_COLOR", domain="CORNER")
    for polygon in mesh.polygons:
        material = mesh.materials[polygon.material_index] if polygon.material_index < len(mesh.materials) else None
        color = palette.get(material.name if material else "", (0.42, 0.35, 0.23, 1.0))
        for loop_index in polygon.loop_indices:
            layer.data[loop_index].color = color


def set_group_material(obj: bpy.types.Object, group: str) -> int:
    mesh = obj.data
    if not mesh.polygons:
        return 0
    # Collapse identical source materials to one material per group. The
    # original procedural ramp variants are carried by COLOR_0 instead.
    material = make_vertex_color_material(f"tree_{group}", ROUGHNESS[group])
    for polygon in mesh.polygons:
        polygon.material_index = 0
    mesh.materials.clear()
    mesh.materials.append(material)
    try:
        mesh.color_attributes.active_color_index = mesh.color_attributes.find("Color")
    except (AttributeError, TypeError):
        pass
    return len(mesh.polygons)


def prepare_shared_mesh(
    source_obj: bpy.types.Object,
    group: str,
    ratio: float,
    palette: dict[str, tuple[float, ...]],
) -> bpy.types.Mesh:
    """Reduce one shared spray mesh once before its many placements are merged."""
    mesh = source_obj.data.copy()
    mesh.materials.clear()
    for slot in source_obj.material_slots:
        mesh.materials.append(slot.material)
    color_mesh(mesh, palette)

    face_count = len(mesh.polygons)
    if face_count >= 2_000:
        # The three approved spray meshes are instanced hundreds of times.
        # Keep at least a few dozen faces per spray even on the dense fir.
        ratio = max(ratio, 0.006)
    elif face_count >= 1_000:
        ratio = max(ratio, 0.04)
    elif face_count >= 300:
        ratio = max(ratio, 0.12)
    else:
        ratio = 1.0

    if ratio < 0.999:
        temp = bpy.data.objects.new("Prepared runtime mesh", mesh)
        bpy.context.scene.collection.objects.link(temp)
        bpy.ops.object.select_all(action="DESELECT")
        temp.select_set(True)
        bpy.context.view_layer.objects.active = temp
        modifier = temp.modifiers.new("Mobile mesh reduction", "DECIMATE")
        modifier.ratio = ratio
        modifier.decimate_type = "COLLAPSE"
        bpy.ops.object.modifier_apply(modifier=modifier.name)
        mesh = temp.data
        bpy.data.objects.remove(temp, do_unlink=True)
    return mesh


def export_tree(slug: str, collection_name: str, diagnose: bool = False) -> dict[str, object]:
    collection = bpy.data.collections.get(collection_name)
    if collection is None:
        raise RuntimeError(f"Missing approved tree collection: {collection_name}")
    bpy.context.view_layer.update()
    ground = next((obj for obj in collection.all_objects if obj.type == "EMPTY" and "ground origin" in obj.name.lower()), None)
    if ground is None:
        raise RuntimeError(f"Missing ground-origin empty in {collection_name}")

    inverse_ground = ground.matrix_world.inverted()
    palette: dict[str, tuple[float, ...]] = {}
    source_groups: dict[str, list[bpy.types.Object]] = {name: [] for name in FACE_TARGETS}
    for source_obj in collection.all_objects:
        if source_obj.type == "MESH" and source_obj.data.polygons:
            source_groups[object_group(source_obj)].append(source_obj)

    group_faces = {
        group: sum(len(obj.data.polygons) for obj in objects)
        for group, objects in source_groups.items()
    }
    group_ratios = {
        group: min(1.0, (FACE_TARGETS[group] * 0.5) / float(total)) if total else 1.0
        for group, total in group_faces.items()
    }
    for source_obj in collection.all_objects:
        if source_obj.type == "MESH" and source_obj.data.polygons:
            for slot in source_obj.material_slots:
                if slot.material and slot.material.name not in palette:
                    palette[slot.material.name] = material_color(slot.material)

    groups: dict[str, list[bpy.types.Object]] = {name: [] for name in FACE_TARGETS}
    prepared_meshes: dict[tuple[object, ...], bpy.types.Mesh] = {}
    for group, source_objects in source_groups.items():
        print(
            f"Preparing {collection_name} {group}: {len(source_objects)} objects, "
            f"{group_faces[group]:,} source faces, ratio {group_ratios[group]:.5f}",
            flush=True,
        )
        for source_obj in source_objects:
            material_names = tuple(slot.material.name if slot.material else "" for slot in source_obj.material_slots)
            key = (source_obj.data.as_pointer(), group, material_names)
            if key not in prepared_meshes:
                prepared_meshes[key] = prepare_shared_mesh(
                    source_obj, group, group_ratios[group], palette
                )
            obj = source_obj.copy()
            # Give each placed copy unique geometry after reduction so we can
            # apply its distinct authored transform before joining the tree.
            obj.data = prepared_meshes[key].copy()
            bpy.context.scene.collection.objects.link(obj)
            obj.parent = None
            obj.matrix_world = inverse_ground @ source_obj.matrix_world
            obj.name = source_obj.name
            bpy.ops.object.select_all(action="DESELECT")
            obj.select_set(True)
            bpy.context.view_layer.objects.active = obj
            bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
            obj.select_set(False)
            groups[group].append(obj)

    if not groups["wood"] or not groups["foliage"]:
        raise RuntimeError(f"Expected separate wood and foliage in {collection_name}")

    root = bpy.data.objects.new(collection_name.replace(" ", ""), None)
    bpy.context.scene.collection.objects.link(root)
    root.location = (0.0, 0.0, 0.0)
    root.rotation_euler = (0.0, 0.0, 0.0)
    root.scale = (1.0, 1.0, 1.0)
    exported: list[bpy.types.Object] = [root]
    counts: dict[str, dict[str, int]] = {}

    node_names = {"wood": "Wood", "foliage": "Foliage", "moss": "Moss", "fruit": "Fruit"}
    for group, objects in groups.items():
        if not objects:
            continue
        bpy.ops.object.select_all(action="DESELECT")
        for obj in objects:
            obj.select_set(True)
        active = objects[0]
        bpy.context.view_layer.objects.active = active
        bpy.ops.object.join()
        merged = bpy.context.view_layer.objects.active
        merged.name = node_names[group]
        reduced = set_group_material(merged, group)
        merged.parent = root
        merged.matrix_parent_inverse.identity()
        merged.location = (0.0, 0.0, 0.0)
        merged.rotation_euler = (0.0, 0.0, 0.0)
        merged.scale = (1.0, 1.0, 1.0)
        merged.data.name = f"{slug}_{group}"
        counts[group] = {"source_objects": len(objects), "polygons": reduced}
        exported.append(merged)

    if diagnose:
        validation = {}
        for obj in exported:
            if obj.type != "MESH":
                continue
            mesh = obj.data
            before = (len(mesh.vertices), len(mesh.edges), len(mesh.loops), len(mesh.polygons))
            changed = mesh.validate(verbose=True)
            after = (len(mesh.vertices), len(mesh.edges), len(mesh.loops), len(mesh.polygons))
            validation[obj.name] = {"changed": changed, "before": before, "after": after}
        print("RUNTIME_TREE_VALIDATE " + json.dumps(validation, separators=(",", ":")), flush=True)
        for obj in exported:
            bpy.data.objects.remove(obj, do_unlink=True)
        for mesh in prepared_meshes.values():
            if mesh.users == 0:
                bpy.data.meshes.remove(mesh)
        return {"slug": slug, "diagnose_only": True, "groups": counts, "validation": validation}

    OUTPUT.mkdir(parents=True, exist_ok=True)
    destination = OUTPUT / f"{slug}.glb"
    bpy.ops.object.select_all(action="DESELECT")
    for obj in exported:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = root
    bpy.ops.export_scene.gltf(
        filepath=str(destination),
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_normals=True,
        export_tangents=False,
        export_texcoords=True,
        export_vertex_color="ACTIVE",
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_animations=False,
        export_cameras=False,
        export_lights=False,
        export_extras=False,
    )
    size = destination.stat().st_size

    for obj in exported:
        bpy.data.objects.remove(obj, do_unlink=True)
    for mesh in prepared_meshes.values():
        if mesh.users == 0:
            bpy.data.meshes.remove(mesh)

    return {"slug": slug, "path": str(destination), "bytes": size, "groups": counts}


def main() -> None:
    args = arguments()
    if not SOURCE.exists():
        raise FileNotFoundError(SOURCE)
    bpy.ops.wm.open_mainfile(filepath=str(SOURCE))
    selected = {args.only: TREES[args.only]} if args.only else TREES
    results = [export_tree(slug, name, diagnose=args.diagnose) for slug, name in selected.items()]
    print("RUNTIME_TREE_EXPORT " + json.dumps(results, separators=(",", ":")), flush=True)


if __name__ == "__main__":
    main()
