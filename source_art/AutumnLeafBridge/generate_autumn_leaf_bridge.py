"""Build the editable Autumn Leaf Bridge from procedural geometry.

Run from the project root with:

    blender --background --python source_art/AutumnLeafBridge/generate_autumn_leaf_bridge.py

The script writes a small, self-contained Blender source file and an FBX at the
same production basename so the woodland exporter can consume it directly.
Only the bridge asset is generated.
"""

from __future__ import annotations

import json
import math
from pathlib import Path

import bpy
import bmesh
from mathutils import Vector


HERE = Path(__file__).resolve().parent
BLEND_OUTPUT = HERE / "AutumnLeafBridge.blend"
FBX_OUTPUT = HERE.parent / "FBX" / "Forest" / "SM_Forest_AutumnLeafBridge.fbx"

# Godot bounds of the current palette prop, mapped back through the woodland
# import axes: Blender (x, y, z) -> Godot (x, z, -y).
X_MIN, X_MAX = -0.93021, 0.93021
Y_MIN, Y_MAX = -3.23111, 2.59015
Z_MIN, Z_MAX = -0.10364, 0.61625

# This is the broad, gently asymmetric arch sampled from the existing source.
# Local Y values run from the narrow far tip toward the broader near landing.
ARCH_KNOTS = [
    (Y_MIN, Z_MIN + 0.040),
    (-3.00, 0.085),
    (-2.50, 0.184),
    (-2.00, 0.326),
    (-1.50, 0.450),
    (-1.00, 0.547),
    (-0.50, 0.609),
    (0.00, 0.630),
    (0.50, 0.609),
    (1.00, 0.547),
    (1.50, 0.450),
    (2.00, 0.342),
    (2.50, 0.390),
    (Y_MAX, 0.390),
]

GRID_T = 128
GRID_V = 32
TUBE_SIDES = 8
BODY_THICKNESS = 0.035


def smoothstep(a: float, b: float, value: float) -> float:
    if value <= a:
        return 0.0
    if value >= b:
        return 1.0
    x = (value - a) / (b - a)
    return x * x * (3.0 - 2.0 * x)


def catmull_rom(knots: list[tuple[float, float]], x: float) -> float:
    if x <= knots[0][0]:
        return knots[0][1]
    if x >= knots[-1][0]:
        return knots[-1][1]
    segment = 0
    while segment < len(knots) - 2 and knots[segment + 1][0] < x:
        segment += 1
    x0, y0 = knots[segment]
    x1, y1 = knots[segment + 1]
    xp, yp = knots[max(0, segment - 1)]
    xn, yn = knots[min(len(knots) - 1, segment + 2)]
    u = (x - x0) / (x1 - x0)
    d0 = (y1 - yp) / (x1 - xp) if x1 != xp else 0.0
    d1 = (yn - y0) / (xn - x0) if xn != x0 else 0.0
    span = x1 - x0
    h00 = 2.0 * u**3 - 3.0 * u**2 + 1.0
    h10 = u**3 - 2.0 * u**2 + u
    h01 = -2.0 * u**3 + 3.0 * u**2
    h11 = u**3 - u**2
    return h00 * y0 + h10 * span * d0 + h01 * y1 + h11 * span * d1


WIDTH_KNOTS = [
    (0.00, 0.003),
    (0.035, 0.11),
    (0.12, 0.57),
    (0.23, 0.86),
    (0.38, 0.95),
    (0.56, 1.00),
    (0.68, 0.90),
    (0.80, 0.67),
    (0.90, 0.39),
    (0.97, 0.19),
    (1.00, 0.003),
]


def half_width(t: float) -> float:
    return 0.93021 * max(0.003, catmull_rom(WIDTH_KNOTS, t))


def color_srgb(t: float, v: float) -> tuple[float, float, float, float]:
    # Ember rust at the narrow tips, warm ochre through the broad walking span.
    palette = [
        (0.00, (0.62, 0.32, 0.205)),
        (0.14, (0.70, 0.39, 0.205)),
        (0.36, (0.78, 0.51, 0.235)),
        (0.58, (0.83, 0.59, 0.245)),
        (0.78, (0.76, 0.46, 0.225)),
        (1.00, (0.67, 0.36, 0.205)),
    ]
    base = [palette[0][1][i] for i in range(3)]
    for (t0, c0), (t1, c1) in zip(palette, palette[1:]):
        if t <= t1:
            u = smoothstep(t0, t1, t)
            base = [c0[i] * (1.0 - u) + c1[i] * u for i in range(3)]
            break
    edge = smoothstep(0.62, 1.0, abs(v))
    rust = (0.58, 0.30, 0.185)
    noise = (
        0.025 * math.sin(t * 21.0 + v * 5.0) * math.cos(v * 11.0 - t * 7.0)
        + 0.012 * math.sin(t * 67.0 + v * 17.0)
        + 0.008 * math.cos(t * 39.0 - v * 23.0)
    )
    return tuple(
        max(0.0, min(1.0, (base[i] * (1.0 - edge * 0.28) + rust[i] * edge * 0.28) * (1.0 + noise)))
        for i in range(3)
    ) + (1.0,)


def color_linear(srgb: tuple[float, float, float, float]) -> tuple[float, float, float, float]:
    def channel(v: float) -> float:
        return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4

    return channel(srgb[0]), channel(srgb[1]), channel(srgb[2]), srgb[3]


def surface_point(t: float, v: float) -> Vector:
    y = Y_MIN + (Y_MAX - Y_MIN) * t
    width = half_width(t)
    x = width * v
    arch = catmull_rom(ARCH_KNOTS, y)
    a = abs(v)
    center_cup = -0.022 * (1.0 - v * v)
    rolled_edge = 0.019 * smoothstep(0.78, 1.0, a) ** 2
    gentle_irregularity = 0.004 * math.sin(t * math.pi * 4.0 + v * 1.3) * math.sin(math.pi * t)
    z = arch + center_cup + rolled_edge + gentle_irregularity
    return Vector((x, y, z))


def append_vertex(vertices, colors, position: Vector, color) -> int:
    vertices.append(tuple(position))
    colors.append(color_linear(color))
    return len(vertices) - 1


def add_tube(vertices, faces, colors, points, radii, colors_by_point) -> None:
    if len(points) < 2:
        return
    first = len(vertices)
    for index, (point, radius, color) in enumerate(zip(points, radii, colors_by_point)):
        before = points[max(0, index - 1)]
        after = points[min(len(points) - 1, index + 1)]
        tangent = (after - before).normalized()
        side = tangent.cross(Vector((0.0, 0.0, 1.0)))
        if side.length < 1e-5:
            side = tangent.cross(Vector((1.0, 0.0, 0.0)))
        side.normalize()
        normal = side.cross(tangent).normalized()
        raised_center = point + Vector((0.0, 0.0, radius * 0.44))
        for side_index in range(TUBE_SIDES):
            angle = 2.0 * math.pi * side_index / TUBE_SIDES
            offset = side * (math.cos(angle) * radius) + normal * (math.sin(angle) * radius)
            append_vertex(vertices, colors, raised_center + offset, color)
    for point_index in range(len(points) - 1):
        for side_index in range(TUBE_SIDES):
            a = first + point_index * TUBE_SIDES + side_index
            b = first + point_index * TUBE_SIDES + (side_index + 1) % TUBE_SIDES
            c = first + (point_index + 1) * TUBE_SIDES + (side_index + 1) % TUBE_SIDES
            d = first + (point_index + 1) * TUBE_SIDES + side_index
            faces.append((a, b, c, d))
    # Small end caps keep all veins closed after FBX triangulation.
    start_cap = append_vertex(vertices, colors, points[0], colors_by_point[0])
    end_cap = append_vertex(vertices, colors, points[-1], colors_by_point[-1])
    for side_index in range(TUBE_SIDES):
        a = first + side_index
        b = first + (side_index + 1) % TUBE_SIDES
        c = first + (len(points) - 1) * TUBE_SIDES + side_index
        d = first + (len(points) - 1) * TUBE_SIDES + (side_index + 1) % TUBE_SIDES
        faces.append((start_cap, b, a))
        faces.append((end_cap, c, d))


def build_mesh() -> tuple[list[tuple[float, float, float]], list[tuple[int, ...]], list[tuple[float, float, float, float]]]:
    vertices: list[tuple[float, float, float]] = []
    faces: list[tuple[int, ...]] = []
    colors: list[tuple[float, float, float, float]] = []
    row_size = GRID_V + 1
    top_start = len(vertices)
    for row in range(GRID_T + 1):
        t = row / GRID_T
        for column in range(row_size):
            v = -1.0 + 2.0 * column / GRID_V
            surface = surface_point(t, v)
            append_vertex(vertices, colors, surface, color_srgb(t, v))
    bottom_start = len(vertices)
    for row in range(GRID_T + 1):
        t = row / GRID_T
        for column in range(row_size):
            v = -1.0 + 2.0 * column / GRID_V
            surface = surface_point(t, v)
            surface.z -= BODY_THICKNESS
            append_vertex(vertices, colors, surface, color_srgb(t, v))

    for row in range(GRID_T):
        for column in range(GRID_V):
            a = top_start + row * row_size + column
            b = a + 1
            d = a + row_size
            c = d + 1
            faces.append((a, b, c, d))
            ba = bottom_start + row * row_size + column
            bb = ba + 1
            bd = ba + row_size
            bc = bd + 1
            faces.append((ba, bd, bc, bb))

    # Close both long curled edges and the narrow leaf ends.
    for row in range(GRID_T):
        for column in (0, GRID_V):
            a = top_start + row * row_size + column
            b = top_start + (row + 1) * row_size + column
            c = bottom_start + (row + 1) * row_size + column
            d = bottom_start + row * row_size + column
            faces.append((a, b, c, d))
    for row in (0, GRID_T):
        for column in range(GRID_V):
            a = top_start + row * row_size + column
            b = top_start + row * row_size + column + 1
            c = bottom_start + row * row_size + column + 1
            d = bottom_start + row * row_size + column
            faces.append((a, b, c, d))

    # One long, fine raised midrib.
    points = []
    radii = []
    vein_colors = []
    for step in range(101):
        s = step / 100.0
        t = 0.025 + 0.95 * s
        radius = 0.020 * (0.18 + 0.82 * math.sin(math.pi * s) ** 0.7)
        p = surface_point(t, 0.0)
        p.z += 0.001
        points.append(p)
        radii.append(radius)
        vein_colors.append(color_linear((0.94, 0.73, 0.36, 1.0)))
    add_tube(vertices, faces, colors, points, radii, vein_colors)

    # Ten pairs of branching side veins fan toward the narrow end of the blade.
    for root_index in range(10):
        t_root = 0.17 + root_index * 0.073
        for sign in (-1.0, 1.0):
            points = []
            radii = []
            vein_colors = []
            for step in range(17):
                s = step / 16.0
                t = max(0.045, t_root - 0.067 * s)
                v = sign * (0.93 * s)
                p = surface_point(t, v)
                p.z += 0.001
                radius = 0.0085 * (0.16 + 0.84 * (1.0 - s) ** 0.8)
                points.append(p)
                radii.append(radius)
                vein_colors.append(color_linear((0.83, 0.58, 0.30, 1.0)))
            add_tube(vertices, faces, colors, points, radii, vein_colors)

    # Clamp the model to the authored palette footprint. The center and yaw
    # remain at the origin; the low arch stays broad and walkable.
    xs = [vertex[0] for vertex in vertices]
    x_extent = max(abs(min(xs)), abs(max(xs)))
    x_scale = ((X_MAX - X_MIN) * 0.5) / x_extent
    for index, (x, y, z) in enumerate(vertices):
        vertices[index] = (x * x_scale, y, z)
    xs = [vertex[0] for vertex in vertices]
    x_shift = (X_MIN + X_MAX - min(xs) - max(xs)) * 0.5
    if abs(x_shift) > 1e-9:
        vertices = [(x + x_shift, y, z) for x, y, z in vertices]

    zs = [vertex[2] for vertex in vertices]
    current_min, current_max = min(zs), max(zs)
    z_scale = (Z_MAX - Z_MIN) / (current_max - current_min)
    vertices = [(x, y, Z_MIN + (z - current_min) * z_scale) for x, y, z in vertices]

    return vertices, faces, colors


def make_material():
    material = bpy.data.materials.new("MI_Forest_AutumnLeaf")
    material.use_nodes = True
    material.diffuse_color = (0.78, 0.50, 0.22, 1.0)
    material.roughness = 0.88
    nodes = material.node_tree.nodes
    principled = nodes.get("Principled BSDF")
    if principled is None:
        principled = nodes.new("ShaderNodeBsdfPrincipled")
    output = nodes.get("Material Output")
    if output is None:
        output = nodes.new("ShaderNodeOutputMaterial")
    principled.inputs["Base Color"].default_value = (1.0, 1.0, 1.0, 1.0)
    principled.inputs["Roughness"].default_value = 0.88
    attribute = nodes.new("ShaderNodeVertexColor")
    attribute.layer_name = "Col"
    material.node_tree.links.new(attribute.outputs["Color"], principled.inputs["Base Color"])
    material.node_tree.links.new(principled.outputs["BSDF"], output.inputs["Surface"])
    return material


def save_source_and_fbx() -> dict:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    scene.unit_settings.length_unit = "METERS"

    collection = bpy.data.collections.new("Autumn Leaf Bridge")
    scene.collection.children.link(collection)
    vertices, faces, colors = build_mesh()
    mesh = bpy.data.meshes.new("SM_Forest_AutumnLeafBridge_Mesh")
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    color_attribute = mesh.color_attributes.new(name="Col", type="BYTE_COLOR", domain="POINT")
    color_attribute.data.foreach_set("color", [channel for color in colors for channel in color])
    mesh.color_attributes.active_color = color_attribute
    for polygon in mesh.polygons:
        polygon.use_smooth = True
    mesh.materials.append(make_material())

    bridge = bpy.data.objects.new("SM_Forest_AutumnLeafBridge", mesh)
    collection.objects.link(bridge)
    bridge.location = (0.0, 0.0, 0.0)
    bridge.rotation_euler = (0.0, 0.0, 0.0)
    bridge.scale = (1.0, 1.0, 1.0)

    xs = [vertex.co.x for vertex in mesh.vertices]
    ys = [vertex.co.y for vertex in mesh.vertices]
    zs = [vertex.co.z for vertex in mesh.vertices]
    bounds = {
        "min": [min(xs), min(zs), -max(ys)],
        "max": [max(xs), max(zs), -min(ys)],
        "dimensions": [max(xs) - min(xs), max(zs) - min(zs), max(ys) - min(ys)],
    }
    if max(abs(bounds["min"][axis] - target) for axis, target in enumerate((X_MIN, Z_MIN, -Y_MAX))) > 2e-4:
        raise RuntimeError(f"Unexpected bridge minimum bounds: {bounds}")
    if max(abs(bounds["max"][axis] - target) for axis, target in enumerate((X_MAX, Z_MAX, -Y_MIN))) > 2e-4:
        raise RuntimeError(f"Unexpected bridge maximum bounds: {bounds}")

    bpy.ops.object.select_all(action="DESELECT")
    bridge.select_set(True)
    bpy.context.view_layer.objects.active = bridge
    BLEND_OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    FBX_OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND_OUTPUT))
    bpy.ops.export_scene.fbx(
        filepath=str(FBX_OUTPUT),
        use_selection=True,
        object_types={"MESH"},
        apply_unit_scale=True,
        apply_scale_options="FBX_SCALE_UNITS",
        axis_forward="-Z",
        axis_up="Y",
        mesh_smooth_type="FACE",
        use_mesh_modifiers=True,
        add_leaf_bones=False,
        path_mode="AUTO",
    )
    return {
        "blend": str(BLEND_OUTPUT),
        "fbx": str(FBX_OUTPUT),
        "objects": [obj.name for obj in bpy.context.scene.objects],
        "origin": list(bridge.location),
        "yaw_degrees": math.degrees(bridge.rotation_euler.z),
        "vertices": len(mesh.vertices),
        "faces": len(mesh.polygons),
        "color_attribute": color_attribute.name,
        "bounds_godot": bounds,
    }


result = save_source_and_fbx()
print(json.dumps(result, indent=2))
