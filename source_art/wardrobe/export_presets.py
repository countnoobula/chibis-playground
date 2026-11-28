"""Export wardrobe parts in metres on the original Chibi skeleton.

Open ChibiRunner.blend in background and run this script with -- --chibi,
-- --jade or -- --shaun. Runtime animations come from the production runner.
"""
import sys
from pathlib import Path

import bpy

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_fit import (
    PROJECT_ROOT, _apply_game_unit_scale, _compact_material_slots,
    _copy_mesh_object, _fit_native_mouth, _make_role_faces,
    _remove_fixed_mouth, _retain_faces, split_native_wardrobe,
)
from fit_parts import (
    JADE_OBJECTS, _add_hair_sway_shape_keys, _append_objects, _apply_hair_review_decimate,
    _assign_weights, _convert_renderable, _fit_hair_rest_shape, _parts_collection,
    _role_for, add_shaun_parts,
)


def native_parts(source):
    known = _make_role_faces(source)
    groups = {
        "face": set(), "hair": set(), "eyewear": set(), "top": known["hoodie"] | known["hands"],
        "bottoms": set(), "shoes": set(), "scarf": known["scarf"],
    }
    for face in source.data.polygons:
        if face.index in groups["top"] or face.index in groups["scarf"]:
            continue
        vertex = face.vertices[0]
        if vertex < 8484:
            slot = "face"
        elif vertex < 11866:
            slot = "hair"
        elif vertex < 15090:
            slot = "eyewear"
        elif 23018 <= vertex < 24300 or 26858 <= vertex < 27310:
            slot = "bottoms"
        elif vertex >= 24300:
            slot = "shoes"
        else:
            raise RuntimeError(f"Unassigned native face {face.index}")
        groups[slot].add(face.index)
    if sum(map(len, groups.values())) != len(source.data.polygons):
        raise RuntimeError("Chibi bundle must preserve every surface")
    parts = []
    for slot, faces in groups.items():
        part = _copy_mesh_object(source, slot + " | Chibi")
        _retain_faces(part, faces)
        _compact_material_slots(part, "M_Chibi_ScarfPeach" if slot == "scarf" else None)
        parts.append(part)
    bpy.data.objects.remove(source, do_unlink=True)
    return parts


def jade_parts(rig):
    collection = _parts_collection(bpy.context.scene)
    source = PROJECT_ROOT / "source_art" / "Jade.blend"
    outfit = ("Jade couture", "Blouse |", "Torso |", "Hand |", "Leg", "Boot |", "Gold necklace", "Pendant")
    appended = _append_objects(source, JADE_OBJECTS + outfit, "Jade", collection)
    parts = []
    for original in appended:
        obj = _convert_renderable(original)
        name = obj.name.split(" | ", 1)[1]
        if name.startswith("Boot |"):
            slot, role, weights = "shoes", "sneaker", "Shaun"
        elif name.startswith("Leg"):
            slot, role, weights = "bottoms", "leg", "Shaun"
        elif "fluted skirt" in name or "hem band" in name:
            slot, role, weights = "bottoms", "skirt", "Shaun"
        elif name.startswith(outfit):
            slot, weights = "top", "Shaun"
            role = "arm" if name.startswith("Hand |") or any(
                prefix in name for prefix in (" left ", " right ")
            ) else "shirt"
        else:
            role, weights = _role_for("Jade", name), "Jade"
            slot = {"hair": "hair", "glasses": "eyewear"}.get(role, "face")
        if slot == "hair":
            _apply_hair_review_decimate(obj)
            _fit_hair_rest_shape(obj)
            _add_hair_sway_shape_keys(obj)
        _assign_weights(obj, rig, weights, role)
        parts.append((slot, obj))
    return parts


def shaun_slot(obj):
    match obj["wardrobe_role"]:
        case "hair":
            return "hair"
        case "arm" | "shirt":
            return "top"
        case "trousers" | "cuff" | "calf":
            return "bottoms"
        case "sneaker":
            return "shoes"
        case _:
            return "face"


def unwrap_missing_uvs(parts):
    """Give unwrapped export meshes tangents without replacing authored UV maps."""
    for obj in parts:
        if obj.type != "MESH" or obj.data.uv_layers:
            continue
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.mode_set(mode="EDIT")
        try:
            bpy.ops.mesh.select_all(action="SELECT")
            result = bpy.ops.uv.smart_project(island_margin=0.02)
        finally:
            bpy.ops.object.mode_set(mode="OBJECT")
        if "FINISHED" not in result or not obj.data.uv_layers:
            raise RuntimeError(f"Failed to unwrap {obj.name}")


def main():
    character = next(name for name in ("chibi", "jade", "shaun") if "--" + name in sys.argv)
    rig = bpy.data.objects["Armature"]
    if character == "chibi":
        parts = native_parts(bpy.data.objects["SKM_ChibiRunner"])
    else:
        scarf, hoodie, hands, mouth = split_native_wardrobe(rig)
        for obj in (scarf, hoodie, hands):
            bpy.data.objects.remove(obj, do_unlink=True)
        slots = jade_parts(rig) if character == "jade" else [
            (shaun_slot(obj), obj) for obj in add_shaun_parts(PROJECT_ROOT, rig)
        ]
        originals = [obj for _, obj in slots]
        _fit_native_mouth(mouth, originals)
        slots = [(slot, obj) for slot, obj in slots if " | Smile | " not in obj.name]
        _remove_fixed_mouth(originals)
        for slot, obj in slots + [("face", mouth)]:
            obj.name = f"{slot} | {obj.name}"
        parts = [obj for _, obj in slots] + [mouth]
    _apply_game_unit_scale(rig, parts)
    if character == "shaun":
        unwrap_missing_uvs(parts)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in parts + [rig]:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = rig
    destination = PROJECT_ROOT / "assets" / "characters" / "wardrobe"
    destination.mkdir(parents=True, exist_ok=True)
    result = bpy.ops.export_scene.gltf(
        filepath=str(destination / (character + ".glb")), export_format="GLB",
        use_selection=True, export_animations=False, export_skins=True,
        export_morph=True, export_morph_normal=False,
    )
    if "FINISHED" not in result:
        raise RuntimeError(f"Failed to export {character}")


if __name__ == "__main__":
    main()
