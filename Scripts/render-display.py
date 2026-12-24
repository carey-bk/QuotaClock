# A 27-inch desk display with an aluminium stand, seen from the front. Units are centimetres.
import bpy, math, sys
out, width, samples = sys.argv[-3], int(sys.argv[-2]), int(sys.argv[-1])
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
W, H, D = 62.3, 36.2, 1.9          # the body
ABOVE = 48                         # the camera over the middle of the body
BEZEL = 1.27                       # black glass around the picture
BOTTOM = 11.6                      # desk to the lower edge
CZ = BOTTOM + H / 2

def rounded(name, w, h, r, y0, y1, bevel, seg=24, z=CZ):
    """A plate with round corners in the x/z plane, from y0 to y1."""
    verts = []
    for cx, cz, a0 in ((w/2-r, h/2-r, 0), (-w/2+r, h/2-r, 90), (-w/2+r, -h/2+r, 180), (w/2-r, -h/2+r, 270)):
        for i in range(seg+1):
            a = math.radians(a0 + 90*i/seg); verts.append((cx+r*math.cos(a), cz+r*math.sin(a)))
    n = len(verts)
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([(x, y0, zz+z) for x, zz in verts]+[(x, y1, zz+z) for x, zz in verts], [], [tuple(range(n)), tuple(reversed(range(n, 2*n)))]+[(i, i+n, (i+1) % n+n, (i+1) % n) for i in range(n)])
    mesh.update(); obj = bpy.data.objects.new(name, mesh); scene.collection.objects.link(obj)
    if bevel:
        m = obj.modifiers.new('b', 'BEVEL'); m.width = bevel; m.segments = 6; m.limit_method = 'ANGLE'; m.angle_limit = math.radians(50)
    for p in mesh.polygons: p.use_smooth = True
    m = obj.modifiers.new('w', 'WEIGHTED_NORMAL'); m.keep_sharp = True
    return obj

def material(name, color, metallic, rough, **more):
    mat = bpy.data.materials.new(name); mat.use_nodes = True
    b = mat.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*color, 1); b.inputs['Metallic'].default_value = metallic; b.inputs['Roughness'].default_value = rough
    for k, v in more.items(): b.inputs[k.replace('_', ' ')].default_value = v
    return mat
# Blasted aluminium: it spreads the light, no lamp shows as a stripe in the bend.
alu = material('aluminium', (.70, .70, .712), 1, .63)
glass = material('glass', (.002, .002, .0025), 0, .5, Specular_IOR_Level=.05)

body = rounded('body', W, H, 1.35, 0, D, .16); body.data.materials.append(alu)
front = rounded('glass', W-.22, H-.22, 1.24, -.03, .3, .02); front.data.materials.append(glass)

# The stand: one bent plate, down behind the display and forward along the desk. The bend is tight, the two front corners are round.
SW, T, REACH, R, CORNER = 20.4, .85, 16.6, 1.15, 1.45
back = D + 3.2
path = [(back, CZ-2, SW/2), (back, R+T/2, SW/2)]   # centre line in y/z with half the width, from the top down and forward
for i in range(1, 25):
    a = math.radians(90*i/24); path.append((back-R+R*math.cos(a), T/2+R-R*math.sin(a), SW/2))
for i in range(33):
    a = math.radians(90*i/32); path.append((back-REACH+CORNER-CORNER*math.sin(a), T/2, SW/2-CORNER+CORNER*math.cos(a)))
verts, faces, n = [], [], len(path)
for i, (y, z, half) in enumerate(path):
    a, b = path[max(0, i-1)], path[min(n-1, i+1)]
    dy, dz = b[0]-a[0], b[1]-a[1]; l = math.hypot(dy, dz); ny, nz = -dz/l*T/2, dy/l*T/2
    for x in (-half, half):
        verts += [(x, y+ny, z+nz), (x, y-ny, z-nz)]
for i in range(n-1):
    a, b = i*4, (i+1)*4
    faces += [(a, b, b+2, a+2), (a+1, a+3, b+3, b+1), (a, a+1, b+1, b), (a+2, b+2, b+3, a+3)]
faces += [(0, 2, 3, 1), ((n-1)*4, (n-1)*4+1, (n-1)*4+3, (n-1)*4+2)]
mesh = bpy.data.meshes.new('stand'); mesh.from_pydata(verts, [], faces); mesh.update()
stand = bpy.data.objects.new('stand', mesh); scene.collection.objects.link(stand); stand.data.materials.append(alu)
bpy.context.view_layer.objects.active = stand; stand.select_set(True)
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode='OBJECT')
m = stand.modifiers.new('b', 'BEVEL'); m.width = .13; m.segments = 5; m.limit_method = 'ANGLE'; m.angle_limit = math.radians(40)
for p in mesh.polygons: p.use_smooth = True
m = stand.modifiers.new('w', 'WEIGHTED_NORMAL'); m.keep_sharp = True
# The arm between the plate and the display, only seen as a shade.
bpy.ops.mesh.primitive_cube_add(location=(0, D+1.7, CZ-1)); arm = bpy.context.object; arm.scale = (7, 1.7, 5); arm.data.materials.append(alu)

# The desk only takes the shadow.
bpy.ops.mesh.primitive_plane_add(size=400, location=(0, 0, 0)); desk = bpy.context.object; desk.visible_camera = False; desk.data.materials.append(material('desk', (.86, .85, .82), 0, .8))

def light(loc, size, power, target, color=(1, 1, 1)):
    data = bpy.data.lights.new('l', 'AREA'); data.shape = 'RECTANGLE'; data.size, data.size_y = size; data.energy = power; data.color = color
    obj = bpy.data.objects.new('l', data); obj.location = loc; scene.collection.objects.link(obj)
    from mathutils import Vector
    obj.rotation_euler = (Vector(target)-Vector(loc)).to_track_quat('-Z', 'Y').to_euler(); return obj
light((0, -60, 150), (190, 110), 95000, (0, 0, 15), (1, .985, .96))
light((-150, -90, 60), (70, 120), 56000, (0, 0, 15))
light((150, -90, 60), (70, 120), 40000, (0, 0, 15))
world = bpy.data.worlds.new('w'); scene.world = world; world.use_nodes = True
world.node_tree.nodes['Background'].inputs[0].default_value = (.93, .92, .90, 1); world.node_tree.nodes['Background'].inputs[1].default_value = .62

# Far away with a long lens, a hand's width above the middle, so that the foot shows its top.
from mathutils import Vector
cam = bpy.data.cameras.new('c'); cam.lens = 268; cam.sensor_width = 36; obj = bpy.data.objects.new('c', cam); scene.collection.objects.link(obj)
# Looking straight ahead and shifting the picture down instead of tilting keeps the display a true rectangle.
obj.location = (0, -470, CZ+ABOVE); obj.rotation_euler = (math.radians(90), 0, 0); cam.shift_y = -(ABOVE+7)/(470*36/268); scene.camera = obj
scene.render.engine = 'CYCLES'; scene.cycles.samples = samples; scene.cycles.use_denoising = True
prefs = bpy.context.preferences.addons['cycles'].preferences
try:
    prefs.compute_device_type = 'METAL'; prefs.get_devices()
    for d in prefs.devices: d.use = True
    scene.cycles.device = 'GPU'
except Exception as e: print('CPU', e)
scene.render.film_transparent = True
scene.render.resolution_x, scene.render.resolution_y = width, round(width*.81)
scene.view_settings.view_transform = 'Standard'; scene.view_settings.exposure = -.1
scene.render.image_settings.file_format = 'PNG'; scene.render.image_settings.color_mode = 'RGBA'
scene.render.filepath = out
bpy.context.view_layer.update()
from bpy_extras.object_utils import world_to_camera_view as project
for name, (x, z) in {'tl': (-W/2+BEZEL, CZ+H/2-BEZEL), 'tr': (W/2-BEZEL, CZ+H/2-BEZEL), 'bl': (-W/2+BEZEL, CZ-H/2+BEZEL), 'br': (W/2-BEZEL, CZ-H/2+BEZEL)}.items():
    p = project(scene, obj, Vector((x, -.03, z))); print('SCREEN', name, round(p.x, 5), round(1-p.y, 5))
bpy.ops.render.render(write_still=True)
