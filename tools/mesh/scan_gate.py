"""스캔한 대문 GLB → 풀·잔조각 제거, 텍스처 3장을 한 장으로, 삼각형 줄여 OBJ. 사용: python -I gate_process.py in.glb out.obj tris xmin xmax ymin ymax zmin"""
import bpy, bmesh, sys, os, math
import numpy as np
from mathutils import Vector
a = sys.argv[sys.argv.index("--") + 1:]
src, dst, target = a[0], os.path.abspath(a[1]), int(a[2])
xmin, xmax, ymin, ymax, zmin = [float(v) for v in a[3:8]]
name = os.path.splitext(os.path.basename(dst))[0]; out_dir = os.path.dirname(dst)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
ms = [o for o in bpy.data.objects if o.type == "MESH"]
bpy.ops.object.select_all(action="DESELECT")
for m in ms: m.select_set(True)
bpy.context.view_layer.objects.active = ms[0]
bpy.ops.object.join()
obj = bpy.context.view_layer.objects.active
bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
me = obj.data
# 용마루(가장 높은 띠)의 방향을 재서 X 축에 맞춤
co = np.array([v.co[:] for v in me.vertices])
top = co[(co[:, 2] > co[:, 2].max() - 3.0) & (np.abs(co[:, 0]) < 13) & (np.abs(co[:, 1]) < 6)][:, :2]
top = top - top.mean(axis=0)
w, vec = np.linalg.eigh(top.T @ top)
ax = vec[:, 1]; ang = math.atan2(ax[1], ax[0])
if ang > math.pi / 2: ang -= math.pi
if ang < -math.pi / 2: ang += math.pi
print("ridge angle", math.degrees(ang), len(top))
from mathutils import Matrix
me.transform(Matrix.Rotation(-ang, 4, 'Z'))
# 재질 → 이미지
imgs = []
for slot in obj.material_slots:
    im = None
    for n in slot.material.node_tree.nodes:
        if n.type == "TEX_IMAGE" and n.image: im = n.image; break
    imgs.append(im)
S = 1024
arrs = []
for im in imgs:
    if im.size[0] != S or im.size[1] != S: im.scale(S, S)
    arrs.append(np.array(im.pixels[:], dtype=np.float32).reshape(S, S, 4))  # 아래→위
atlas = np.zeros((2 * S, 2 * S, 4), dtype=np.float32); atlas[..., 3] = 1
offs = [(i % 2, i // 2) for i in range(len(arrs))]
for ar, (ox, oy) in zip(arrs, offs):
    atlas[oy * S:(oy + 1) * S, ox * S:(ox + 1) * S] = ar
bm = bmesh.new(); bm.from_mesh(me); uvl = bm.loops.layers.uv.active
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
kill = []
umin = 9; umax = -9
for f in bm.faces:
    mi = f.material_index
    c = f.calc_center_median()
    u = sum(l[uvl].uv.x for l in f.loops) / len(f.loops); v = sum(l[uvl].uv.y for l in f.loops) / len(f.loops)
    umin = min(umin, u, v); umax = max(umax, u, v)
    px = arrs[mi][int(min(max(v % 1.0, 0), 0.999) * S), int(min(max(u % 1.0, 0), 0.999) * S)]
    r, g, b = px[0], px[1], px[2]
    green = g > r * 1.07 and g > b * 1.18 and g > 0.12
    low = c.z < 4
    out = c.x < xmin or c.x > xmax or (low and (c.y < ymin or c.y > ymax)) or c.z < zmin
    out = out or (low and ((c.x < -14.3 and c.y < -5.3) or (c.x > 15.3 and c.y < -4.5)))
    if green or out: kill.append(f)
print("uv range", umin, umax, "kill", len(kill), "of", len(bm.faces))
bmesh.ops.delete(bm, geom=kill, context="FACES")
# 떨어져 나간 작은 조각 제거
bm.faces.index_update(); bm.faces.ensure_lookup_table()
seen = set(); small = []
for f in bm.faces:
    if f.index in seen: continue
    stack = [f]; comp = []; seen.add(f.index)
    while stack:
        x = stack.pop(); comp.append(x)
        for e in x.edges:
            for y in e.link_faces:
                if y.index not in seen: seen.add(y.index); stack.append(y)
    if len(comp) < 1500: small += comp
print("small islands faces", len(small))
bmesh.ops.delete(bm, geom=small, context="FACES")
# UV 를 아틀라스 칸으로
for f in bm.faces:
    ox, oy = offs[f.material_index]
    for l in f.loops:
        uv = l[uvl].uv
        uv.x = (min(max(uv.x, 0.001), 0.999) + ox) / 2; uv.y = (min(max(uv.y, 0.001), 0.999) + oy) / 2
    f.material_index = 0
bm.to_mesh(me); bm.free()
before = sum(len(p.vertices) - 2 for p in me.polygons)
if before > target:
    mod = obj.modifiers.new("Decimate", "DECIMATE"); mod.ratio = target / before * 0.98; mod.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier=mod.name)
print("tris", before, "->", sum(len(p.vertices) - 2 for p in me.polygons))
# 기둥 위치 재기: 허리 높이의 단면에서 x, y 분포
co = np.array([v.co[:] for v in me.vertices])
band = co[(co[:, 2] > -3) & (co[:, 2] < 2) & (np.abs(co[:, 0]) < 13)]
hx, ex = np.histogram(band[:, 0], bins=52, range=(-13, 13)); print("x hist", [(round(float(ex[i]), 1), int(h)) for i, h in enumerate(hx) if h > 8])
hy, ey = np.histogram(band[:, 1], bins=40, range=(-10, 10)); print("y hist", [(round(float(ey[i]), 1), int(h)) for i, h in enumerate(hy) if h > 8])
fl = co[(np.abs(co[:, 0] - 1) < 2) & (np.abs(co[:, 1] + 1) < 5)][:, 2]; print("floor z under center", float(np.percentile(fl, 2)), "lintel?", float(np.percentile(fl, 60)))
me.transform(Matrix.Translation((-0.75, 1.7, 6.54)))  # 가운데 칸 중심·기단 윗면을 원점으로
lo = Vector((min(v.co.x for v in me.vertices), min(v.co.y for v in me.vertices), min(v.co.z for v in me.vertices)))
hi = Vector((max(v.co.x for v in me.vertices), max(v.co.y for v in me.vertices), max(v.co.z for v in me.vertices)))
print("bounds", lo, hi)
im = bpy.data.images.new(name, 2 * S, 2 * S); im.pixels = atlas.ravel(); im.filepath_raw = os.path.join(out_dir, name + ".png"); im.file_format = "PNG"; im.save()
# 미리보기용 재질
mat = bpy.data.materials.new(name); mat.use_nodes = True
tex = mat.node_tree.nodes.new("ShaderNodeTexImage"); tex.image = im
mat.node_tree.links.new(tex.outputs[0], mat.node_tree.nodes["Principled BSDF"].inputs[0])
me.materials.clear(); me.materials.append(mat)
obj.name = name; me.name = name
bpy.ops.object.shade_smooth()
bpy.ops.object.select_all(action="DESELECT"); obj.select_set(True)
bpy.ops.wm.obj_export(filepath=dst, export_selected_objects=True, export_uv=True, export_normals=True, export_materials=True, export_triangulated_mesh=True, forward_axis="NEGATIVE_Z", up_axis="Y", path_mode="RELATIVE")
open(os.path.join(out_dir, name + ".mtl"), "w").write(f"newmtl {name}\nKd 1 1 1\nmap_Kd {name}.png\n")
lines = open(dst).read().splitlines()
with open(dst, "w") as f:
    for ln in lines:
        f.write((f"mtllib {name}.mtl" if ln.startswith("mtllib") else f"usemtl {name}" if ln.startswith("usemtl") else ln) + "\n")
# 렌더
sc = bpy.context.scene
sc.render.engine = "BLENDER_WORKBENCH"; sc.display.shading.light = "FLAT"; sc.display.shading.color_type = "TEXTURE"
sc.render.resolution_x = 900; sc.render.resolution_y = 600
cd = bpy.data.cameras.new("c"); cd.lens = 30; cam = bpy.data.objects.new("c", cd); sc.collection.objects.link(cam); sc.camera = cam
w = bpy.data.worlds.new("w"); sc.world = w; w.color = (0.2, 0.2, 0.22)
ctr = (lo + hi) / 2; span = max(hi - lo)
for i, (yaw, h) in enumerate([(0, 0.15), (180, 0.15), (40, 0.6), (0, 3.0)]):
    r = math.radians(yaw); d = Vector((math.sin(r), -math.cos(r), 0))
    if h > 2:
        cd.type = "ORTHO"; cd.ortho_scale = 45; cam.location = Vector((0, 0, 60)); cam.rotation_euler = (0, 0, 0)
    else:
        cam.location = ctr + d * span * 1.25 + Vector((0, 0, span * h))
        cam.rotation_euler = (ctr - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = os.path.join(out_dir, f"view_{i}.png"); bpy.ops.render.render(write_still=True)
