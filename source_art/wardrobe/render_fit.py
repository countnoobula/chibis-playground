"""Render the three checkpoint poses from the saved mixed-fit Blender scene.

Run Blender in background on "Mixed fit.blend" with --python render_fit.py.
The generated review scene is disposable. The opened blend is never saved.
"""
import math
from pathlib import Path

import bpy
from mathutils import Matrix, Vector


def snapshot_pose(scene, rig, action_name, frame, yaw, x_position):
    animation = rig.animation_data
    animation.use_nla = False
    action = bpy.data.actions[action_name]
    animation.action = action
    if action.slots:
        animation.action_slot = action.slots[0]
    rig.data.pose_position = 'POSE'
    scene.frame_set(frame)
    graph = bpy.context.evaluated_depsgraph_get()
    meshes = []
    for original in scene.objects:
        if original.type not in {'MESH', 'CURVE'} or original.hide_render:
            continue
        evaluated = original.evaluated_get(graph)
        data = bpy.data.meshes.new_from_object(evaluated, depsgraph=graph,
                                              preserve_all_data_layers=True)
        obj = bpy.data.objects.new(original.name + ' review', data)
        obj.matrix_world = Matrix.Rotation(math.radians(yaw), 4, 'Z') @ evaluated.matrix_world
        meshes.append(obj)
    if not meshes:
        raise ValueError(f'No renderable outfit meshes for {action_name}')
    # Center the rotated pose horizontally while preserving ground contact.
    low = min((obj.matrix_world @ p.co).x for obj in meshes for p in obj.data.vertices)
    high = max((obj.matrix_world @ p.co).x for obj in meshes for p in obj.data.vertices)
    for obj in meshes:
        obj.location.x += x_position - (low + high) / 2
    return meshes


def studio(scene):
    world = bpy.data.worlds.new('Soft daylight')
    scene.world = world
    world.use_nodes = True
    background = world.node_tree.nodes['Background']
    background.inputs['Color'].default_value = (.69, .72, .76, 1)
    background.inputs['Strength'].default_value = .55
    for name, loc, power, size, color in (
        ('Key', (-138, -163, 224), 540000, 146, (1, .93, .85)),
        ('Fill', (152, -136, 162), 330000, 130, (.85, .92, 1)),
        ('Rim', (75, 84, 218), 470000, 106, (1, .88, .76)),
    ):
        light = bpy.data.lights.new(name, 'AREA')
        light.energy, light.shape, light.size, light.color = power, 'DISK', size, color
        obj = bpy.data.objects.new(name, light)
        scene.collection.objects.link(obj)
        obj.location = loc
        obj.rotation_euler = (Vector((0, 0, 52)) - obj.location).to_track_quat('-Z', 'Y').to_euler()
    camera = bpy.data.cameras.new('Fit review camera')
    cam = bpy.data.objects.new('Fit review camera', camera)
    scene.collection.objects.link(cam)
    cam.location = (0, -440, 82)
    cam.rotation_euler = (Vector((0, 0, 53)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
    camera.type, camera.ortho_scale, camera.clip_end = 'ORTHO', 262, 1800
    scene.camera = cam
    profile = [(-350, -1.7), (64, -1.7)]
    for i in range(1, 17):
        angle = i * math.pi / 32
        profile.append((64 + 65 * math.sin(angle), -1.7 + 65 * (1 - math.cos(angle))))
    profile.append((129, 290))
    data = bpy.data.meshes.new('Studio sweep')
    data.from_pydata([(x, y, z) for y, z in profile for x in (-350, 350)], [],
                     [(2*i, 2*i+1, 2*i+3, 2*i+2) for i in range(len(profile)-1)])
    ground = bpy.data.objects.new('Studio sweep', data)
    scene.collection.objects.link(ground)
    for poly in data.polygons:
        poly.use_smooth = True
    material = bpy.data.materials.new('Warm stone')
    material.diffuse_color = (.64, .64, .58, 1)
    ground.data.materials.append(material)
    return cam


def add_label(scene, cam, x, title):
    curve = bpy.data.curves.new(title, 'FONT')
    curve.body, curve.align_x, curve.size = title, 'CENTER', 4
    obj = bpy.data.objects.new(title, curve)
    scene.collection.objects.link(obj)
    obj.parent = cam
    obj.location = (x, -62, -20)
    material = bpy.data.materials.new(title + ' ink')
    material.use_nodes = True
    emission = material.node_tree.nodes.new('ShaderNodeEmission')
    emission.inputs['Color'].default_value = (.068, .063, .058, 1)
    material.node_tree.links.new(emission.outputs[0], material.node_tree.nodes['Material Output'].inputs[0])
    curve.materials.append(material)


def main():
    path = Path(bpy.data.filepath).with_name('Mixed fit poses.png')
    source = bpy.context.scene
    rig = next(obj for obj in source.objects if obj.type == 'ARMATURE')
    poses = [('Standing', 'Anim_Chibi_Idle', 1, 4, -83),
             ('Sprint', 'Anim_Chibi_Sprint', 6, -58, 0),
             ('Ledge hang', 'Anim_Chibi_LedgeHang', 45, 66, 83)]
    snapshots = [snapshot_pose(source, rig, action, frame, yaw, x)
                 for _, action, frame, yaw, x in poses]
    scene = bpy.data.scenes.new('Wardrobe fit review')
    bpy.context.window.scene = scene
    for pose in snapshots:
        for obj in pose:
            scene.collection.objects.link(obj)
    cam = studio(scene)
    for label, _, _, _, x in poses:
        add_label(scene, cam, x, label)
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 24
    scene.cycles.use_denoising = True
    scene.render.resolution_x, scene.render.resolution_y = 1500, 830
    scene.render.resolution_percentage = 100
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)


if __name__ == '__main__':
    main()
