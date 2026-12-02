"""살목지 아이콘·썸네일용 장면 렌더 (게임에 쓰는 귀신·고목 모델로 구성). 사용: python -I art_scene.py <assets/import> <moon.jpg> <out_dir> <shot>"""
import bpy, sys, math, os
from mathutils import Vector
a = sys.argv[sys.argv.index("--") + 1:]
assets, moon_img, out, shot = a[0], a[1], a[2], a[3]
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.render.engine = "BLENDER_EEVEE"

def load(name, height):
    before = set(bpy.data.objects)
    bpy.ops.wm.obj_import(filepath=os.path.join(assets, name + ".obj"), forward_axis="NEGATIVE_Z", up_axis="Y")
    obs = [o for o in bpy.data.objects if o not in before and o.type == "MESH"]
    o = obs[0]
    bpy.context.view_layer.objects.active = o
    lo = min((o.matrix_world @ Vector(c)).z for c in o.bound_box); hi = max((o.matrix_world @ Vector(c)).z for c in o.bound_box)
    s = height / (hi - lo)
    o.scale = (s, s, s); bpy.context.view_layer.update()
    lo = min((o.matrix_world @ Vector(c)).z for c in o.bound_box)
    cx = sum((o.matrix_world @ Vector(c)).x for c in o.bound_box) / 8; cy = sum((o.matrix_world @ Vector(c)).y for c in o.bound_box) / 8
    o.location = (o.location.x - cx, o.location.y - cy, o.location.z - lo)
    for p in o.data.polygons: p.use_smooth = True
    for m in o.data.materials:
        if m and m.node_tree:
            b = m.node_tree.nodes.get("Principled BSDF")
            if b:
                b.inputs["Roughness"].default_value = 0.85
                if "Specular IOR Level" in b.inputs: b.inputs["Specular IOR Level"].default_value = 0.2
    return o

def emit_mat(name, color, strength, image=None):
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear()
    out_n = nt.nodes.new("ShaderNodeOutputMaterial"); em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Strength"].default_value = strength; em.inputs["Color"].default_value = (*color, 1)
    if image:
        tex = nt.nodes.new("ShaderNodeTexImage"); tex.image = bpy.data.images.load(image)
        mix = nt.nodes.new("ShaderNodeMixRGB"); mix.blend_type = "MULTIPLY"; mix.inputs[0].default_value = 1
        mix.inputs[2].default_value = (*color, 1)
        nt.links.new(tex.outputs["Color"], mix.inputs[1]); nt.links.new(mix.outputs[0], em.inputs["Color"])
    nt.links.new(em.outputs[0], out_n.inputs["Surface"]); return m

def plain_mat(name, color, rough, metallic=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metallic; return m

def light(kind, loc, energy, color, size=1.0, rot=None):
    d = bpy.data.lights.new(kind, kind); d.energy = energy; d.color = color
    if kind == "AREA": d.size = size
    if kind == "SUN": d.angle = math.radians(2)
    o = bpy.data.objects.new(kind, d); o.location = loc
    if rot: o.rotation_euler = rot
    sc.collection.objects.link(o); return o

def look(o, target):
    o.rotation_euler = (Vector(target) - o.location).to_track_quat("-Z", "Y").to_euler()

# 물
bpy.ops.mesh.primitive_plane_add(size=1200, location=(0, 200, 0)); water = bpy.context.object
wm = plain_mat("water", (0.012, 0.016, 0.022), 0.16, 0.0)
nt_w = wm.node_tree; noise = nt_w.nodes.new("ShaderNodeTexNoise"); noise.inputs["Scale"].default_value = 0.9; noise.inputs["Detail"].default_value = 6
mapn = nt_w.nodes.new("ShaderNodeMapping"); mapn.inputs["Scale"].default_value = (1, 4, 1); tc = nt_w.nodes.new("ShaderNodeTexCoord")
bump = nt_w.nodes.new("ShaderNodeBump"); bump.inputs["Strength"].default_value = 0.25
nt_w.links.new(tc.outputs["Object"], mapn.inputs[0]); nt_w.links.new(mapn.outputs[0], noise.inputs["Vector"])
nt_w.links.new(noise.outputs[0], bump.inputs["Height"]); nt_w.links.new(bump.outputs[0], nt_w.nodes["Principled BSDF"].inputs["Normal"])
water.data.materials.append(wm)
# 달
MOON = (9, 300, 58) if shot == "thumb" else (0.0, 60, 9.0)
MR = 50 if shot == "thumb" else 9.5
bpy.ops.mesh.primitive_plane_add(size=MR * 2, location=MOON); moon = bpy.context.object
moon.rotation_euler = (math.radians(90), 0, 0)
moon.data.materials.append(emit_mat("moon", (1.0, 0.16, 0.10), 6.0, moon_img))
# 산 능선
for i, (x, w, h) in enumerate([(-260, 240, 46), (-70, 200, 30), (120, 260, 40), (330, 220, 54), (-420, 200, 60)]):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=1, location=(x, 420, -6)); hill = bpy.context.object
    hill.scale = (w, 60, h); hill.data.materials.append(plain_mat("hill%d" % i, (0.004, 0.004, 0.006), 1.0))
# 고목 (호수 가운데 섬)
TH = 26 if shot == "thumb" else 13
tree = load("DeadTree", TH)
tree.location = Vector(tree.location) + Vector((7, 62 if shot == "thumb" else 46, -0.4))
bpy.ops.mesh.primitive_uv_sphere_add(radius=1, location=(7, 62 if shot == "thumb" else 46, -0.9)); isl = bpy.context.object
isl.scale = (11, 11, 1.4); isl.data.materials.append(plain_mat("isl", (0.01, 0.009, 0.008), 1.0))
# 귀신
ghost = load("Wraith", 2.7)
cam_d = bpy.data.cameras.new("cam"); cam = bpy.data.objects.new("cam", cam_d); sc.collection.objects.link(cam); sc.camera = cam
if shot == "thumb":
    from mathutils import Matrix
    ghost.matrix_world = Matrix.Translation((-1.25, -5.0, 0.03)) @ Matrix.Rotation(math.radians(16), 4, "Z") @ ghost.matrix_world
    bpy.context.view_layer.update()
    cam.location = (0.5, -9.6, 1.2); cam_d.lens = 30; look(cam, (1.2, 30, 5.6))
    sc.render.resolution_x, sc.render.resolution_y = 1920, 1080
    light("AREA", (-4.2, -8.5, 2.6), 120, (0.55, 0.7, 1.0), 3, None); look(bpy.data.objects["AREA"], Vector((-1.25, -5.0, 1.9)))
    l2 = light("POINT", (-0.6, -7.6, 0.7), 14, (1.0, 0.62, 0.3))
    back = light("AREA", (-0.5, 3, 5), 1400, (1.0, 0.12, 0.08), 6, None); look(back, Vector((-1.25, -5.0, 1.9)))
else:
    head = ghost.location + Vector((0, 0, 2.42))
    cam.location = head + Vector((0.12, -1.55, -0.16)); cam_d.lens = 62; look(cam, head + Vector((0, 0, -0.03)))
    sc.render.resolution_x, sc.render.resolution_y = 1024, 1024
    k = light("AREA", head + Vector((-0.9, -1.4, -0.9)), 26, (0.6, 0.75, 1.0), 1.2, None); look(k, head)
    back = light("AREA", head + Vector((0.6, 2.2, 0.9)), 260, (1.0, 0.1, 0.06), 2.5, None); look(back, head)
    back2 = light("AREA", head + Vector((-1.4, 1.6, 0.3)), 120, (1.0, 0.1, 0.06), 2, None); look(back2, head)
sun = light("SUN", (0, 0, 50), 0.35, (1.0, 0.2, 0.14), 1, None); look(sun, (-3, -80, 10))
# 하늘·안개
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; nt = w.node_tree
nt.nodes["Background"].inputs[0].default_value = (0.02, 0.004, 0.006, 1); nt.nodes["Background"].inputs[1].default_value = 1.0
vol = nt.nodes.new("ShaderNodeVolumePrincipled"); vol.inputs["Density"].default_value = 0.0035 if shot == "thumb" else 0.006
vol.inputs["Color"].default_value = (0.9, 0.5, 0.45, 1); nt.links.new(vol.outputs[0], nt.nodes["World Output"].inputs["Volume"])
ee = sc.eevee
for attr, val in [("use_raytracing", True), ("taa_render_samples", 96), ("volumetric_end", 500.0), ("volumetric_tile_size", "4"), ("use_volumetric_shadows", True)]:
    try: setattr(ee, attr, val)
    except Exception as e: print("skip", attr, e)
cam_d.clip_end = 2000
sc.view_settings.view_transform = "Filmic" if "Filmic" in [i.identifier for i in type(sc.view_settings).bl_rna.properties["view_transform"].enum_items] else sc.view_settings.view_transform
sc.render.image_settings.file_format = "PNG"
sc.render.filepath = os.path.join(out, shot + "_raw.png")
bpy.ops.render.render(write_still=True)
print("rendered", sc.render.filepath)
