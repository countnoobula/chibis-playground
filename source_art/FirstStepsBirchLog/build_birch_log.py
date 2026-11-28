"""Build the editable Dry Crossing birch trunk and its Godot GLB with Blender 5.3."""

from math import cos, pi, sin, tau
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector


SOURCE = Path(__file__).resolve().parent
RUNTIME = SOURCE.parents[1] / "levels/first_steps/art/balance_log"
LENGTH = 8.0
RINGS = 121
SIDES = 56


def value_noise(u, v, seed, columns, rows):
    values = np.random.default_rng(seed).random((rows, columns)).astype(np.float32)
    x, y = u * columns, v * rows
    ix, iy = x.astype(int), y.astype(int)
    fx, fy = x - ix, y - iy
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a = values[iy % rows, ix % columns]
    b = values[iy % rows, (ix + 1) % columns]
    c = values[(iy + 1) % rows, ix % columns]
    d = values[(iy + 1) % rows, (ix + 1) % columns]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def image(name, pixels, color_space):
    height, width = pixels.shape[:2]
    texture = bpy.data.images.new(name, width=width, height=height, alpha=False)
    texture.colorspace_settings.name = color_space
    rgba = np.ones((height, width, 4), dtype=np.float32)
    rgba[:, :, :3] = np.clip(pixels, 0, 1)
    texture.pixels.foreach_set(rgba.ravel())
    texture.pack()
    return texture


def bark_textures():
    height, width = 512, 2048
    v, u = np.mgrid[0:height, 0:width]
    u, v = u / width, v / height
    wash = value_noise(u, v, 13, 26, 9) - .5
    fibers = value_noise(u, v, 614, 180, 111) - .5
    peel = value_noise(u, v, 32, 49, 5) - .5
    paper_rib = np.sin(tau * (u * 82 + .085 * np.sin(tau * v * 3) + peel * .28))
    paper = .078 * wash + .075 * fibers + .055 * peel + .021 * paper_rib
    pale = np.array([.85, .792, .70]) + paper[:, :, None] * np.array([.82, 1, 1.17])
    # A lengthwise strip of exposed wood wraps one end, with ragged papery margins.
    tear_noise = value_noise(u, v, 42, 96, 43)
    strip_fiber = value_noise(u, v, 31, 24, 94) - .5
    strip_begin = .79 + .023 * np.sin(tau * v * 2.5) + .010 * (tear_noise - .5)
    strip_side = .24 - np.abs((v - .77 + .5) % 1 - .5)
    mask = np.clip((u - strip_begin) * 280, 0, 1)
    mask *= np.clip((strip_side + .055 * np.sin(tau * u * 13) + .016 * (tear_noise - .5)) * 94, 0, 1)
    heartwood = np.array([.55, .363, .224]) + (.15 * strip_fiber + .14 * wash)[:, :, None]
    color = pale * (1 - mask[:, :, None]) + heartwood * mask[:, :, None]
    relief = .47 + .10 * paper_rib + .16 * fibers - .16 * mask
    scar_height = 1.0 - .20 * mask

    rng = np.random.default_rng(755)
    # Birch lenticels are short crosswise marks, interspersed with torn bark scars.
    for index in range(224):
        center_u, center_v = rng.uniform(.018, .982), rng.random()
        scar = index % 9 == 0
        half_u = rng.uniform(.0022, .0084) if scar else rng.uniform(.00065, .0021)
        half_v = rng.uniform(.024, .102) if scar else rng.uniform(.010, .046)
        left = max(0, int((center_u - half_u * 2.2) * width))
        right = min(width, int((center_u + half_u * 2.2) * width) + 1)
        dv = ((v[:, left:right] - center_v + .5) % 1 - .5) / half_v
        skew = rng.uniform(-.47, .47)
        du = (u[:, left:right] - center_u) / half_u + skew * dv
        jagged = (tear_noise[:, left:right] - .5) * (.85 if scar else .32)
        outline = du * du + np.square(dv) + jagged
        mark = np.clip((1.04 - outline) * 4.6, 0, 1)
        mark *= rng.uniform(.64, .95)
        mark *= 1 - .75 * mask[:, left:right]
        shade = np.array([.25, .163, .103]) if scar else np.array([.37, .271, .199])
        color[:, left:right] = color[:, left:right] * (1 - mark[:, :, None]) + mark[:, :, None] * shade
        relief[:, left:right] -= mark * (.46 if scar else .29)
        # Sink the dark centers into the bark, with shallower cuts for lenticels.
        recess = np.clip((1.04 - outline) * 1.28, 0, 1) * mark
        scar_height[:, left:right] -= recess * (.95 if scar else .38)
    dy = (np.roll(relief, -1, 0) - np.roll(relief, 1, 0)) * .82
    dx = (np.roll(relief, -1, 1) - np.roll(relief, 1, 1)) * 1.65
    normal = np.stack((-dx, -dy, np.ones_like(dx)), axis=2)
    normal = normal / np.linalg.norm(normal, axis=2, keepdims=True) * .5 + .5
    return (
        image("BirchBarkColor", color, "sRGB"),
        image("BirchBarkNormalGL", normal, "Non-Color"),
        image("BirchScarHeight", scar_height[:, :, None], "Non-Color"),
    )


def end_grain_texture():
    size = 512
    v, u = np.mgrid[0:size, 0:size] / size
    x, y = (u - .474) * 2, (v - .512) * 2
    angle = np.arctan2(y, x)
    radius = np.hypot(x, .96 * y)
    radius += .021 * np.sin(angle * 5 + radius * 7) + .012 * np.sin(angle * 8 - radius * 16)
    spacing = radius * 14.5 + .16 * np.sin(radius * 18) + .10 * np.sin(angle * 3)
    latewood = np.clip((np.cos(tau * spacing) - .24) / .76, 0, 1) ** 2
    wash = value_noise(u, v, 831, 21, 26) - .5
    grain = value_noise(u, v, 97, 70, 92) - .5
    rim = np.clip((radius - .875) * 16, 0, 1)
    pith = np.exp(-np.square(radius * 42))
    tone = -.16 * latewood + .11 * wash + .072 * grain - .24 * rim - .30 * pith
    for crack_angle in (-2.4, .38, 2.16):
        arc = (angle - crack_angle + .073 * np.sin(radius * 15) + pi) % tau - pi
        crack = np.exp(-np.square(arc / .028)) * np.clip((radius - .62) * 4, 0, 1)
        tone -= .28 * crack
    pixels = np.array([.71, .51, .32]) + tone[:, :, None] * np.array([1, .85, .68])
    return image("BirchEndGrain", pixels, "sRGB")


def material(name, color, roughness, normal=None):
    result = bpy.data.materials.new(name)
    result.use_nodes = True
    nodes, links = result.node_tree.nodes, result.node_tree.links
    shader = nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = roughness
    albedo = nodes.new("ShaderNodeTexImage")
    albedo.image = color
    links.new(albedo.outputs["Color"], shader.inputs["Base Color"])
    if normal is not None:
        texture = nodes.new("ShaderNodeTexImage")
        texture.image = normal
        normal_node = nodes.new("ShaderNodeNormalMap")
        normal_node.inputs["Strength"].default_value = .55
        links.new(texture.outputs["Color"], normal_node.inputs["Color"])
        links.new(normal_node.outputs["Normal"], shader.inputs["Normal"])
    return result


def mesh_object(name, verts, faces, uv_faces, slots, bark, wood):
    data = bpy.data.meshes.new(name)
    data.from_pydata(verts, [], faces)
    data.materials.append(bark)
    data.materials.append(wood)
    data.update()
    uv = data.uv_layers.new(name="Birch UV")
    for poly, coords, slot in zip(data.polygons, uv_faces, slots, strict=True):
        poly.use_smooth = slot == 0
        poly.material_index = slot
        for loop, coord in zip(poly.loop_indices, coords, strict=True):
            uv.data[loop].uv = coord
    obj = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(obj)
    triangulate = obj.modifiers.new("Export triangles", "TRIANGULATE")
    triangulate.keep_custom_normals = True
    return obj


def body_point(t, angle):
    # Blender +Y is the beam top after the Dry Crossing instance transform.
    x_center = .017 * sin(pi * t) * sin(2.4 * pi * t + .3)
    top = .140 + .0038 * sin(2.7 * pi * t) * sin(pi * t)
    width = .195 - .033 * t + .010 * sin(6.1 * pi * t + .7)
    depth = .188 - .018 * t + .008 * sin(8.4 * pi * t)
    irregularity = .0053 * (cos(5 * angle + 4 * t) + .48 * sin(9 * angle - 9 * t))
    x = x_center + (width + irregularity) * cos(angle)
    y = top - (depth + irregularity) * (1 - sin(angle))
    end_cut = .008 * (sin(angle * 3 + t * 2) + .58 * sin(angle * 8))
    z = LENGTH * (t - .5) + end_cut * (abs(2 * t - 1) ** 19)
    return Vector((x, y, z))


def build_trunk(bark, wood):
    verts = [body_point(i / (RINGS - 1), tau * j / SIDES - pi * .5)
             for i in range(RINGS) for j in range(SIDES)]
    faces, uvs, slots = [], [], []
    for i in range(RINGS - 1):
        u0, u1 = i / (RINGS - 1), (i + 1) / (RINGS - 1)
        for j in range(SIDES):
            k = (j + 1) % SIDES
            v0, v1 = j / SIDES, (j + 1) / SIDES
            faces.append((i * SIDES + j, i * SIDES + k, (i + 1) * SIDES + k, (i + 1) * SIDES + j))
            uvs.append([(u0, v0), (u0, v1), (u1, v1), (u1, v0)])
            slots.append(0)
    for i, reverse in ((0, True), (RINGS - 1, False)):
        indices = list(range(i * SIDES, (i + 1) * SIDES))
        if reverse:
            indices.reverse()
        faces.append(indices)
        phase = -.18 if reverse else .51
        uvs.append([(.5 + .48 * cos(tau * (index % SIDES) / SIDES + phase),
                     .5 + .48 * sin(tau * (index % SIDES) / SIDES + phase)) for index in indices])
        slots.append(1)
    return mesh_object("Birch trunk", verts, faces, uvs, slots, bark, wood)


def build_stub(index, t, angle, reach, radius, bark, wood):
    radial = Vector((cos(angle), sin(angle), 0.0))
    base = body_point(t, angle) - radial * .026
    direction = (radial + Vector((0, .23, .22 if index % 2 else -.29))).normalized()
    across = direction.cross(Vector((0, 0, 1))).normalized()
    other = direction.cross(across)
    rings, sides = 7, 15
    verts, faces, uvs, slots = [], [], [], []
    for i in range(rings):
        progress = i / (rings - 1)
        center = base + direction * (reach * progress)
        center.z += .038 * sin(pi * progress) * (1 if index % 2 else -1)
        for j in range(sides):
            theta = tau * j / sides
            uneven = 1 + .095 * sin(3 * theta + index) + .055 * cos(6 * theta - 2 * progress)
            width = radius * (1.19 - .72 * progress) * uneven
            p = center + width * (across * cos(theta) + other * sin(theta))
            if i == rings - 1:
                p += direction * (.007 * cos(3 * theta + .8 * index) + .003 * sin(5 * theta))
            verts.append(p)
    v_start = (angle / tau + .25) % 1
    for i in range(rings - 1):
        u0, u1 = t + .019 * i / (rings - 1), t + .019 * (i + 1) / (rings - 1)
        for j in range(sides):
            k = (j + 1) % sides
            v0, v1 = v_start + .21 * j / sides, v_start + .21 * (j + 1) / sides
            faces.append((i * sides + j, i * sides + k, (i + 1) * sides + k, (i + 1) * sides + j))
            uvs.append([(u0, v0), (u0, v1), (u1, v1), (u1, v0)])
            slots.append(0)
    faces.append(tuple(range((rings - 1) * sides, rings * sides)))
    uvs.append([(.5 + .43 * cos(tau * j / sides), .5 + .43 * sin(tau * j / sides)) for j in range(sides)])
    slots.append(1)
    return mesh_object(f"Broken branch {index:02d}", verts, faces, uvs, slots, bark, wood)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.name = "Fallen Birch BalanceLog"
    bpy.context.scene.unit_settings.system = "METRIC"
    bark_color, bark_normal, scar_height = bark_textures()
    bark = material("Birch paper bark", bark_color, .87, bark_normal)
    wood = material("Birch end grain", end_grain_texture(), .94)
    trunk = build_trunk(bark, wood)
    # All stubs point outward from the walking strip around local X = 0.
    for index, spec in enumerate(
        ((.061, .29, .139, .057), (.166, 2.85, .163, .059), (.317, .47, .143, .054),
         (.446, 3.21, .104, .041), (.594, 2.66, .172, .063), (.726, .26, .117, .045),
         (.886, 2.94, .166, .052), (.955, -.17, .099, .041)), start=1,
    ):
        build_stub(index, *spec, bark, wood)
    bpy.context.view_layer.objects.active = trunk
    bpy.ops.object.select_all(action="SELECT")
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE / "FirstSteps-BalanceLog.blend"), compress=True)
    RUNTIME.mkdir(parents=True, exist_ok=True)
    scar_height.save(filepath=str(RUNTIME / "birch_scar_height.png"))
    bpy.ops.export_scene.gltf(
        filepath=str(RUNTIME / "fallen_birch.glb"), export_format="GLB",
        use_selection=True, export_yup=True, export_animations=False,
        export_lights=False, export_cameras=False, export_texcoords=True,
        export_normals=True, export_tangents=True, export_apply=True,
    )


if __name__ == "__main__":
    main()
