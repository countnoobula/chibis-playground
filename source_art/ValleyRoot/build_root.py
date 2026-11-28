"""Generate the rounded First Steps root arch and vault shell in Blender."""
import math
from pathlib import Path
import bpy
import numpy as np
from mathutils import Vector
from mathutils.noise import noise_vector
from math import sin, cos, pi

OUT = Path(__file__).resolve().parent
TEX = OUT / "Textures"
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.unit_settings.system = "METRIC"
scene.unit_settings.scale_length = 1.0
size = 1024
yy, xx = np.mgrid[0:size, 0:size] / size
def noise(seed, nx, ny):
    data = np.random.default_rng(seed).random((ny,nx)).astype("float32")
    x, y = xx*nx, yy*ny
    ix, iy = x.astype(int), y.astype(int)
    tx, ty = x-ix, y-iy
    tx, ty = tx*tx*(3-2*tx), ty*ty*(3-2*ty)
    def val(i,j): return data[(iy+j)%ny,(ix+i)%nx]
    return (val(0,0)*(1-tx)+val(1,0)*tx)*(1-ty)+(val(0,1)*(1-tx)+val(1,1)*tx)*ty

def texture(name, pixels, is_data, *, srgb_bytes=False):
    image = bpy.data.images.new(name, width=size, height=size, alpha=False)
    image.colorspace_settings.name = "Non-Color" if is_data else "sRGB"
    color = np.clip(pixels,0,1).astype('float32')
    if not is_data and not srgb_bytes:
        color = np.where(color < .04045,color/12.92,((color+.055)/1.055)**2.4)
    rgba = np.empty((size,size,4),dtype='float32')
    rgba[:,:,:3] = color
    rgba[:,:,3] = 1
    image.pixels.foreach_set(rgba.ravel())
    image.filepath_raw = str(TEX/(name+'.png'))
    image.file_format='PNG'
    image.save()
    # Textures on disk are the source of truth for FBX and packed blend.
    bpy.data.images.remove(image)
    img=bpy.data.images.load(str(TEX/(name+'.png')))
    img.colorspace_settings.name='Non-Color' if is_data else 'sRGB'
    return img


# Long axial fibers and sinuous fissures remain continuous around the trunk's circumference.
line=noise(801,4,4)*.50+noise(803,8,8)*.22
vwarp=yy+.010*np.sin(2*pi*xx)+.037*(line-.4)+.003*np.sin(6*pi*xx+2*pi*yy)
def vfield(freq,offset):
    return np.cos(2*pi*(vwarp*freq+offset+.08*np.sin(2*pi*xx+freq*.11)))
haze=noise(24,7,25); fleck=noise(52,40,155); micro=noise(9,140,410)
broad=vfield(12,.1)
fiss=np.clip((broad-.18)/.82,0,1)**3
secondary=np.clip((vfield(31,.2)-.46)/.54,0,1)**2
fiber=vfield(83,.43)
tone=.49*(haze-.46)+.18*(fleck-.5)+.13*(micro-.5)-.29*fiss-.12*secondary+.026*fiber
base=np.array([.45,.354,.285])+tone[:,:,None]*np.array([.59,.50,.47])
base+=(noise(38,4,9)-.49)[:,:,None]*np.array([.06,.063,.085])
height=.33*broad*-1+.25*(1-secondary)+.2*fleck+.09*micro+.07*fiber
du=(np.roll(height,-1,1)-np.roll(height,1,1))*2.5
dv=(np.roll(height,-1,0)-np.roll(height,1,0))*2.5
normal=np.stack([-du,-dv,np.ones_like(du)],axis=2)
normal=normal/np.linalg.norm(normal,axis=2)[:,:,None]*.5+.5
rough=np.clip(.82+.12*fiss+.04*micro,0,1)
texture('T_ValleyRootBark_BaseColor',base,False)
texture('T_ValleyRootBark_NormalGL',normal,True)
texture('T_ValleyRootBark_Roughness',np.repeat(rough[:,:,None],3,axis=2),True)

def textured_material(name, maps, normal_strength):
    material=bpy.data.materials.new(name);material.use_nodes=True
    nodes=material.node_tree.nodes
    links=material.node_tree.links
    shader=nodes.get('Principled BSDF')
    for i,img in enumerate(maps):
        node=nodes.new('ShaderNodeTexImage');node.image=img;node.location=(-600,250-260*i)
        if i==1:
            normal_map=nodes.new('ShaderNodeNormalMap')
            normal_map.inputs['Strength'].default_value=normal_strength
            links.new(node.outputs['Color'],normal_map.inputs['Color'])
            links.new(normal_map.outputs['Normal'],shader.inputs['Normal'])
        else:
            links.new(node.outputs['Color'],shader.inputs['Base Color' if i==0 else 'Roughness'])
    return material

# Both rounded roots use this bark palette. The separate log uses the maps above.
vault_bark_tone=.23*(haze-.46)+.075*(fleck-.5)+.058*(micro-.5)-.095*fiss-.045*secondary+.008*fiber
vault_bark_pixels=np.array([.72,.514,.328])+vault_bark_tone[:,:,None]*np.array([.70,.61,.47])
vault_bark_color=texture('T_ValleyVaultBark_BaseColor',vault_bark_pixels,False,srgb_bytes=True)

# Match the dark grain in the albedo with recessed channels and rounded ridges.
vault_bark_height=.58*(1-fiss)**.76+.22*(1-secondary)+.10*(haze-.5)+.05*(fleck-.5)+.02*fiber
height_low,height_high=np.percentile(vault_bark_height,(.5,99.5))
vault_bark_height=np.clip((vault_bark_height-height_low)/(height_high-height_low),0,1)
texture('T_ValleyVaultBark_Height',np.repeat(vault_bark_height[:,:,None],3,axis=2),True)
slope_u=(np.roll(vault_bark_height,-1,1)-np.roll(vault_bark_height,1,1))*5.5
slope_v=(np.roll(vault_bark_height,-1,0)-np.roll(vault_bark_height,1,0))*5.5
vault_bark_normals=np.stack([-slope_u,-slope_v,np.ones_like(slope_u)],axis=2)
vault_bark_normals=vault_bark_normals/np.linalg.norm(vault_bark_normals,axis=2)[:,:,None]*.5+.5
vault_bark_normal=texture('T_ValleyVaultBark_NormalGL',vault_bark_normals,True)
vault_bark=textured_material('M_ValleyVaultBark',[vault_bark_color,vault_bark_normal],.68)
vault_bark.node_tree.nodes.get('Principled BSDF').inputs['Roughness'].default_value=.91

def bake_root_moss(vertices, faces, uvs, material_name, placed_scale, resolution):
    # Bake the approved boulder shader in world units at each root's placed scale.
    source=OUT.parent/'FirstStepsMossReview'/'MossBoulder-OliveCushion.blend'
    with bpy.data.libraries.load(str(source),link=False) as (available,selected):
        selected.materials=['Velvet Moss']
    velvet=selected.materials[0]
    used=sorted({index for f in faces for index in f})
    remap={old:new for new,old in enumerate(used)}
    bake_mesh=bpy.data.meshes.new('Root moss bake surface')
    bake_mesh.from_pydata([Vector(vertices[i])*placed_scale for i in used],[],
                         [[remap[i] for i in f] for f in faces])
    bake_mesh.materials.append(velvet)
    bake_mesh.update()
    attr=bake_mesh.attributes.new('MossClump','FLOAT','POINT')
    attr.data.foreach_set('value',[
        .5+.40*noise_vector(vertex.co*43.0+Vector((7.3,-2.1,1.2)))[0]
        for vertex in bake_mesh.vertices
    ])
    uv=bake_mesh.uv_layers.new(name='Moss atlas')
    for poly,points in zip(bake_mesh.polygons,uvs):
        poly.use_smooth=True
        for index,point in zip(poly.loop_indices,points):
            uv.data[index].uv=point
    target=bpy.data.objects.new('Root moss bake surface',bake_mesh)
    scene.collection.objects.link(target)
    bpy.ops.object.select_all(action='DESELECT')
    target.select_set(True)
    bpy.context.view_layer.objects.active=target
    scene.render.engine='CYCLES'
    scene.cycles.samples=1
    scene.render.bake.use_pass_color=True
    scene.render.bake.use_pass_direct=False
    scene.render.bake.use_pass_indirect=False
    scene.render.bake.normal_space='TANGENT'
    outputs=[]
    nodes=velvet.node_tree.nodes
    prefix='T_'+material_name[2:]
    for suffix,kind,color_space in (
        ('BaseColor','DIFFUSE','sRGB'),
        ('NormalGL','NORMAL','Non-Color'),
    ):
        name=f'{prefix}_{suffix}'
        image=bpy.data.images.new(name,width=resolution,height=resolution,alpha=False)
        image.colorspace_settings.name=color_space
        for node in nodes:
            node.select=False
        node=nodes.new('ShaderNodeTexImage')
        node.image=image
        nodes.active=node
        node.select=True
        bpy.ops.object.bake(type=kind,margin=14)
        image.filepath_raw=str(TEX/(name+'.png'))
        image.file_format='PNG'
        image.save()
        nodes.remove(node)
        outputs.append(image)
    bpy.data.objects.remove(target,do_unlink=True)
    bpy.data.meshes.remove(bake_mesh)
    material=textured_material(material_name,outputs,1.0)
    material.node_tree.nodes.get('Principled BSDF').inputs['Roughness'].default_value=.98
    return material
verts=[];faces=[];materials=[];texcoords=[]
def vert(p):
    verts.append(tuple(p));return len(verts)-1
def face(ids,mat,uv):
    faces.append(tuple(ids));materials.append(mat);texcoords.append(uv)

def centerline(x):
    t=x/5.27
    angle=.5*pi*t
    belly=cos(angle)
    return Vector((
        4.61*sin(angle)+.22*t+.18*belly,
        .16*sin(1.05*x+.1)+.095*cos(.85*x),
        .04+3.43*belly+.20*t*belly+.095*sin(1.07*x)*belly,
    ))

def frame(x):
    center=centerline(x)
    tangent=(centerline(x+.002)-centerline(x-.002)).normalized()
    outer=tangent.cross(Vector((0,1,0))).normalized()
    return center,outer.cross(tangent).normalized(),outer

def surface(x,a,detail=True,crown_clearance=.24):
    t=x/5.27
    center,across,outer=frame(x)
    foot=abs(t)**5
    ry=.67+.09*sin(x*1.39+.4)+.22*foot+.035*cos(x*2.6)
    rz=.52+.071*cos(x*.95)+.23*foot
    # Mild spiral, folded bark ridges, and a local grain vortex around a weather knot.
    w=a+.105*sin(.85*x+a*.8)+.06*sin(1.82*x+a*2)
    knot=math.exp(-((x+.7)/.85)**2)*math.exp(-((a-2.95)/.60)**2)
    w+=.30*knot*sin(3*(a-2.95))
    folds=.024*sin(18*w+.26*x)+.013*sin(31*w-.18*x)+.037*cos(8*w+.43*x)
    crawl=(1+folds if detail else 1)
    point=center+crawl*(across*(ry*cos(a))+outer*(rz*sin(a)))
    # Lift only the underside of the central trail arch, leaving the crown height.
    point.z+=crown_clearance*min(0.0,sin(a))**2*cos(.5*pi*t)**4
    return point
N=152;M=112;rings=[]
for i in range(N+1):
    x=-5.27+10.54*i/N;rings.append([vert(surface(x,j*2*pi/M)) for j in range(M)])
for i in range(N):
    for j in range(M):
        k=(j+1)%M
        ids=(rings[i][j],rings[i][k],rings[i+1][k],rings[i+1][j])
        u0=i/N*5.8;u1=(i+1)/N*5.8;v0=j/M*2.3;v1=(j+1)/M*2.3
        face(ids,0,[(u0,v0),(u0,v1),(u1,v1),(u1,v0)])
for i in (0,N):
    ids=rings[i][::-1] if i==0 else rings[i]
    face(ids,0,[(verts[k][1]*.65,verts[k][2]*.65) for k in ids])
def thread(center, width, count, mat,seed, add_vertex=vert, add_face=face):
    points=[Vector(v) for v in center];rows=[]
    for i,p in enumerate(points):
        tangent=(points[min(i+1,len(points)-1)]-points[max(0,i-1)]).normalized()
        ref=Vector((0,0,1)) if abs(tangent.z)<.88 else Vector((1,0,0))
        across=tangent.cross(ref).normalized()
        normal=tangent.cross(across).normalized()
        row=[];rs=width[i]
        for j in range(count):
            a=2*pi*j/count
            r=rs*(1+.09*sin(a*5+.06*i+seed)+.06*cos(3*a-.035*i))
            row.append(add_vertex(p+r*(across*cos(a)+normal*sin(a))))
        rows.append(row)
    for i in range(len(rows)-1):
        for j in range(count):
            k=(j+1)%count
            ids=(rows[i][j],rows[i][k],rows[i+1][k],rows[i+1][j])
            add_face(ids,mat,[(i*.06,j/count*.52),(i*.06,(j+1)/count*.52),((i+1)*.06,(j+1)/count*.52),((i+1)*.06,j/count*.52)])
    add_face(rows[0][::-1],mat,[(0,0)]*count);add_face(rows[-1],mat,[(.5,.5)]*count)
# Subordinate root flutes hug the structural arch rather than drawing uniform bands over it.
for j in range(13):
    a0=(j+.4)*2*pi/13
    if .64<a0<2.48:continue
    pts=[];r=[]
    for i in range(85):
        t=i/84;x=-5.24+10.45*t;a=a0+.24*sin(x*.7+j)+.09*cos(x*1.6-j)
        p=surface(x,a)
        rr=.072+.045*(.5+.5*sin(x*1.6+j))+.097*abs(2*t-1)**1.6
        p-=(p-centerline(x)).normalized()*(rr*.67)
        pts.append(p);r.append(rr*(.26+.74*min(1,t*10,(1-t)*10)))
    thread(pts,r,10,0,j)

# Buttress roots peel away from the shoulders and taper into the banks.
for side in (-1,1):
    for direction in (-1,1):
        start=centerline(side*(3.80 if direction<0 else 4.17))
        start.y+=direction*.36
        end=centerline(side*5.23)
        end.x-=side*(.52 if direction<0 else .14)
        end.y+=direction*(.86 if direction<0 else .74)
        end.z=-.36
        points=[];radii=[]
        for i in range(33):
            t=i/32
            p=start.lerp(end,t)
            p.y+=direction*.17*sin(pi*t)
            p.z-=.21*sin(pi*t)
            points.append(p)
            radii.append((.34 if direction<0 else .27)*(1-t)**.77+.025)
        thread(points,radii,14,0,20+side+direction)

patch_spans=((-5.01,-3.17),(-3.08,-.91),(-.76,1.28),(1.43,3.45),(3.63,4.94))

def crown(x,t,u):
    left=.68+.22*sin(1.7*x)+.12*cos(3.7*x)-.13*max(0,sin(5.4*x))**4
    right=2.60+.22*sin(1.3*x+.7)+.14*cos(3.4*x)+.12*max(0,cos(6*x))**4
    taper=sin(pi*u)**.46
    middle=.5*(left+right)
    a=middle+(left+(right-left)*t-middle)*(.2+.8*taper)
    p=surface(x,a)
    rim=sin(pi*t)**.48
    dome=taper*rim
    grain=noise_vector(p*15.0)[0]+.37*noise_vector(p*34.0)[1]
    cushion=-.020+.23*dome+.053*grain*min(1.0,4*dome)
    return p+(p-centerline(x)).normalized()*cushion

gate_moss_start=len(faces)
for patch,(start,end) in enumerate(patch_spans):
    rows=[]
    steps=round((end-start)*32)
    for i in range(steps+1):
        u=i/steps
        row=[]
        for j in range(29):
            t=j/28
            x=start+(end-start)*u+.081*sin(pi*u)*sin(pi*t)*sin(12*t+6*u)
            row.append(vert(crown(x,t,u)))
        rows.append(row)
    for i in range(steps):
        for j in range(28):
            ids=(rows[i][j],rows[i][j+1],rows[i+1][j+1],rows[i+1][j])
            u0=(patch%3+.07+.86*i/steps)/3
            u1=u0+.86/(3*steps)
            v0=(patch//3+.07+.86*j/28)/2
            v1=v0+.86/(2*28)
            face(ids,1,[(u0,v0),(u0,v1),(u1,v1),(u1,v0)])
name='SM_Valley_MossRootArch'
# Use the authored rounded-root normalization for the bark geometry and vault.
# New moss can extend above this envelope without shifting either placed root.
bounds=[(-5.2854,5.2796),(-.9268,1.0394),(-.7642,4.18)]
spans=[(-5.613119125366211,5.624969482421875),
       (-1.2046153545379639,.9930146932601929),
       (-.36713093519210815,4.273684978485107)]
def matched(p):
    return tuple(bounds[i][0]+(p[i]-spans[i][0])*(bounds[i][1]-bounds[i][0])/(spans[i][1]-spans[i][0]) for i in range(3))
verts=[matched(p) for p in verts]
gate_moss=bake_root_moss(verts,faces[gate_moss_start:],texcoords[gate_moss_start:],
                        'M_ValleyGateMoss',.85,2048)
mesh=bpy.data.meshes.new(name);mesh.from_pydata(verts,[],faces)
mesh.materials.append(vault_bark);mesh.materials.append(gate_moss)
mesh.update();uv=mesh.uv_layers.new(name='SurfaceUV')
for poly,m,uvs in zip(mesh.polygons,materials,texcoords):
    poly.material_index=m;poly.use_smooth=True
    for idx,pt in zip(poly.loop_indices,uvs):uv.data[idx].uv=pt
obj=bpy.data.objects.new(name,mesh);scene.collection.objects.link(obj)
obj.select_set(True);bpy.context.view_layer.objects.active=obj
bpy.ops.export_scene.fbx(filepath=str(OUT/(name+'.fbx')),use_selection=True,object_types={'MESH'},axis_forward='-Y',axis_up='Z',apply_unit_scale=True,apply_scale_options='FBX_SCALE_NONE',bake_anim=False,add_leaf_bones=False,mesh_smooth_type='FACE',path_mode='RELATIVE')
# The lightweight vault shell has its own grounded feet. Godot supplies vault
# collision on the parent StaticBody3D at the authored crossing height.
cv=[];cf=[];vault_uvs=[];vault_slots=[]

def vault_surface(x,a):
    foot=max(0.0,(abs(x)/5.27-.86)/.14)**1.55
    p=surface(x,a,False,0.0)
    radial=(p-centerline(x)).normalized()
    shoulder=.35+.65*sin(pi*abs(x)/5.27)**2
    groove=.036*sin(7*a+.63*x+.24*sin(x*1.16))+.018*sin(13*a-.77*x)
    p+=(shoulder*groove+.12*foot*cos(a)**2)*radial
    p.z-=2.58*foot
    p.y+=.17*sin(x)*foot
    return p

def vault_vert(p):
    cv.append(matched(p))
    return len(cv)-1

def vault_face(ids,slot,uv_points):
    cf.append(tuple(ids))
    vault_uvs.append(uv_points)
    vault_slots.append(slot)

for i in range(81):
    x=-5.27+10.54*i/80
    for j in range(52):
        vault_vert(vault_surface(x,j*2*pi/52))
for i in range(80):
    for j in range(52):
        k=(j+1)%52
        u0,u1=i/80*5.8,(i+1)/80*5.8
        v0,v1=j/52*2.3,(j+1)/52*2.3
        vault_face((i*52+j,i*52+k,(i+1)*52+k,(i+1)*52+j),0,[(u0,v0),(u0,v1),(u1,v1),(u1,v0)])
vault_face(reversed(range(52)),0,[(0,0)]*52)
vault_face(range(80*52,81*52),0,[(0,0)]*52)

# Long, partially buried strands follow the limbs and peel into tapered toes.
for side in (-1,1):
    for lane,direction in enumerate((-1,1)):
        points=[];radii=[]
        for i in range(37):
            t=i/36
            x=side*(.86+.44*lane+(4.24-.44*lane)*t)
            a=(.37 if direction>0 else 2.82)+.16*sin(2.1*t+side+.4*lane)
            p=vault_surface(x,a)
            radius=(.18+.16*sin(pi*t)+.12*t)*min(1.0,4*t)*max(.07,(1-t)**.46)
            p-=radius*.72*(surface(x,a,False,0)-centerline(x)).normalized()
            flare=max(0.0,(t-.69)/.31)**1.7
            p.y+=direction*(.91 if lane==0 else .67)*flare
            p.x+=side*(.57 if lane==0 else .42)*flare
            p.z-=.77*flare
            points.append(p)
            radii.append(max(.01,radius))
        thread(points,radii,12,0,50+side+lane,vault_vert,vault_face)

# Plush islands wrap the two shoulders and crown. Their edges sit in the bark.
moss_start=len(cf)
for patch,(start,end,tilt,width) in enumerate(((-4.81,-2.27,.39,1.11),(-2.39,.38,-.14,1.15),(.42,2.68,.14,1.01),(2.71,4.84,-.27,1.22))):
    start_index=len(cv)
    rows,columns=45,29
    for i in range(rows):
        u=i/(rows-1)
        falloff=sin(pi*u)**.46
        for j in range(columns):
            t=j/(columns-1)
            x=start+(end-start)*u+.078*sin(pi*t)*sin(pi*u)*sin(12*t+6*u+tilt)
            rim=.93+.08*sin(15*u+tilt*6)+.05*sin(27*u+1)
            a=pi*.5+tilt+.16*sin(6*u+tilt)+(2*t-1)*width*rim*(.17+.83*falloff)
            p=vault_surface(x,a)
            radial=(surface(x,a,False,0)-centerline(x)).normalized()
            dome=(sin(pi*t)**.49)*falloff
            grain=noise_vector(p*9.4)[0]
            grain+=.42*noise_vector(p*18.1)[1]
            p+=radial*(-.018+.201*dome+.068*grain*min(1.0,4*dome))
            vault_vert(p)
    for i in range(rows-1):
        for j in range(columns-1):
            index=start_index+i*columns+j
            u0=.5*(patch%2)+.027+.446*i/(rows-1)
            u1=u0+.446/(rows-1)
            v0=.5*(patch//2)+.027+.446*j/(columns-1)
            v1=v0+.446/(columns-1)
            vault_face((index,index+1,index+1+columns,index+columns),1,[(u0,v0),(u0,v1),(u1,v1),(u1,v0)])

vault_moss=bake_root_moss(cv,cf[moss_start:],vault_uvs[moss_start:],
                         'M_ValleyVaultMoss',.2,1024)
collision_mesh=bpy.data.meshes.new('RootWalkShell');collision_mesh.from_pydata(cv,[],cf)
collision_mesh.materials.append(vault_bark);collision_mesh.materials.append(vault_moss);collision_mesh.update()
cu=collision_mesh.uv_layers.new(name='SurfaceUV')
for poly,poly_uvs,slot in zip(collision_mesh.polygons,vault_uvs,vault_slots):
    poly.use_smooth=len(poly.vertices)==4
    poly.material_index=slot
    for index,uv_coords in zip(poly.loop_indices,poly_uvs):
        cu.data[index].uv=uv_coords
collision=bpy.data.objects.new('SM_Valley_RootWalkShell',collision_mesh);scene.collection.objects.link(collision)
obj.select_set(False);collision.select_set(True);bpy.context.view_layer.objects.active=collision
bpy.ops.export_scene.fbx(filepath=str(OUT/'SM_Valley_RootWalkShell.fbx'),use_selection=True,object_types={'MESH'},axis_forward='-Y',axis_up='Z',apply_unit_scale=True,apply_scale_options='FBX_SCALE_NONE',bake_anim=False,add_leaf_bones=False,mesh_smooth_type='FACE',path_mode='RELATIVE')
collision.hide_render=True;collision.hide_set(True);collision.hide_viewport=True
obj.select_set(True);bpy.context.view_layer.objects.active=obj
print('ROOT',list(obj.dimensions),len(faces))
bpy.context.preferences.filepaths.save_version=0;bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'ValleyRoot.blend'))
