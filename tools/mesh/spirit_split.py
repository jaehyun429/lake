import bpy, bmesh, sys, os
from mathutils import Vector
src, outdir, target, ITER, LAM = sys.argv[-5], sys.argv[-4], int(sys.argv[-3]), int(sys.argv[-2]), float(sys.argv[-1])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
o = [x for x in bpy.context.scene.objects if x.type == "MESH"][0]
bpy.context.view_layer.objects.active = o; o.select_set(True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
# 텍스처 꺼내기
for img in bpy.data.images:
    print("INFO image", img.name, img.size[:], [n.label for n in []])
base = None
for mat in o.data.materials:
    for n in mat.node_tree.nodes:
        if n.type == "BSDF_PRINCIPLED":
            l = n.inputs["Base Color"].links
            if l and l[0].from_node.type == "TEX_IMAGE": base = l[0].from_node.image
if base:
    base.filepath_raw = os.path.join(outdir, "Spirit_full.png"); base.file_format = "PNG"; base.save()
    print("INFO saved basecolor", base.name, base.size[:])
bm0 = bmesh.new(); bm0.from_mesh(o.data); nv = len(bm0.verts)
bmesh.ops.remove_doubles(bm0, verts=bm0.verts[:], dist=1e-5); print("INFO weld", nv, "->", len(bm0.verts)); bm0.to_mesh(o.data); bm0.free()
if LAM > 0:
    # 가는 가닥·잔주름을 없앰: 복셀로 다시 떠서(LAM = 복셀 크기) 그보다 가는 것은 사라지게 하고, 살짝 다듬은 뒤 원래 메시에서 UV 를 옮겨 옴
    srcob = o.copy(); srcob.data = o.data.copy(); bpy.context.scene.collection.objects.link(srcob)
    o.data.remesh_voxel_size = LAM
    bpy.ops.object.voxel_remesh()
    if ITER > 0:
        sm = o.modifiers.new("sm", "SMOOTH"); sm.factor = 0.5; sm.iterations = ITER; bpy.ops.object.modifier_apply(modifier="sm")
    # 떨어져 나온 작은 덩어리(끊긴 가닥 조각)를 지움
    bmi = bmesh.new(); bmi.from_mesh(o.data); seen = set(); comps = []
    for v in bmi.verts:
        if v.index in seen: continue
        st = [v]; seen.add(v.index); comp = [v]
        while st:
            x = st.pop()
            for e in x.link_edges:
                y = e.other_vert(x)
                if y.index not in seen: seen.add(y.index); st.append(y); comp.append(y)
        comps.append(comp)
    comps.sort(key=len, reverse=True); print("INFO islands", [len(c) for c in comps][:8])
    bmesh.ops.delete(bmi, geom=[v for c in comps[1:] for v in c], context="VERTS"); bmi.to_mesh(o.data); bmi.free()
    o.data.calc_loop_triangles(); n0 = len(o.data.loop_triangles); print("INFO remeshed tris", n0)
    m0 = o.modifiers.new("dec0", "DECIMATE"); m0.ratio = min(1, target / n0); bpy.ops.object.modifier_apply(modifier="dec0")
    if not o.data.uv_layers: o.data.uv_layers.new(name=srcob.data.uv_layers[0].name)
    dt = o.modifiers.new("dt", "DATA_TRANSFER"); dt.object = srcob; dt.use_loop_data = True; dt.data_types_loops = {"UV"}; dt.loop_mapping = "POLYINTERP_NEAREST"
    bpy.ops.object.datalayout_transfer(modifier="dt"); bpy.ops.object.modifier_apply(modifier="dt")
    for mm in srcob.data.materials:
        if mm.name not in [x.name for x in o.data.materials]: o.data.materials.append(mm)
    bpy.data.objects.remove(srcob)
o.data.calc_loop_triangles(); n = len(o.data.loop_triangles)
m = o.modifiers.new("dec", "DECIMATE"); m.ratio = min(1, target / n); bpy.ops.object.modifier_apply(modifier="dec")
XL, YR = -0.03, -0.19
bm = bmesh.new(); bm.from_mesh(o.data)
# 왼팔: x = XL 평면으로 자름. 오른팔: x > 0 쪽만 y = YR 평면으로 자름
bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(XL, 0, 0), plane_no=(1, 0, 0))
g = [f for f in bm.faces if f.calc_center_median().x > 0]
gs = set(g); ge = {e for f in g for e in f.edges}; gv = {v for f in g for v in f.verts}
bmesh.ops.bisect_plane(bm, geom=list(gv) + list(ge) + list(gs), plane_co=(0, YR, 0), plane_no=(0, 1, 0))
def kind(f):
    c = f.calc_center_median()
    if c.x < XL: return "ArmL"
    if c.x > 0 and c.y < YR: return "ArmR"
    return "Body"
uv = bm.loops.layers.uv.active
parts = {}
for name in ("Body", "ArmL", "ArmR"):
    b2 = bm.copy()
    bmesh.ops.delete(b2, geom=[f for f in b2.faces if kind(f) != name], context="FACES")
    edges = [e for e in b2.edges if e.is_boundary]
    bmesh.ops.holes_fill(b2, edges=edges, sides=0)
    bmesh.ops.triangulate(b2, faces=b2.faces[:])
    me = bpy.data.meshes.new(name); b2.to_mesh(me); b2.free()
    ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
    for mm in o.data.materials: me.materials.append(mm)
    for p in me.polygons: p.use_smooth = True
    parts[name] = ob
    vs = [v.co for v in me.vertices]
    print("INFO", name, "tris", len(me.polygons), "min", [round(min(c[i] for c in vs), 3) for i in range(3)], "max", [round(max(c[i] for c in vs), 3) for i in range(3)])
bm.free()
# 어깨 축 표시용 작은 조각 (가져온 뒤 위치만 읽고 숨김)
def marker(name, co):
    me = bpy.data.meshes.new(name); s = 0.006
    me.from_pydata([(co[0] + s, co[1], co[2] - s), (co[0] - s, co[1] + s, co[2] - s), (co[0] - s, co[1] - s, co[2] - s), (co[0], co[1], co[2] + s)], [], [(0, 1, 2), (0, 3, 1), (1, 3, 2), (2, 3, 0)])
    me.uv_layers.new()
    ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob); parts[name] = ob
marker("PivotL", (-0.035, 0.02, 0.50)); marker("PivotR", (0.15, -0.08, 0.44))
bpy.data.objects.remove(o)
bpy.ops.object.select_all(action="DESELECT")
for ob in parts.values(): ob.select_set(True)
out = os.path.join(outdir, "Spirit.obj")
bpy.ops.wm.obj_export(filepath=out, export_selected_objects=True, export_materials=False, export_triangulated_mesh=True, export_normals=True, export_uv=True, export_object_groups=False)
txt = [l for l in open(out).read().split("\n") if not (l.startswith("mtllib") or l.startswith("usemtl"))]
res = ["mtllib Spirit.mtl"]
for l in txt:
    res.append(l)
    if l.startswith("o "): res.append("usemtl Spirit")
open(out, "w").write("\n".join(res))
open(os.path.join(outdir, "Spirit.mtl"), "w").write("newmtl Spirit\nKd 1 1 1\nmap_Kd Spirit.png\n")
# 조각별 색으로 미리 보기
sc = bpy.context.scene; sc.render.engine = "BLENDER_WORKBENCH"; sc.display.shading.light = "STUDIO"; sc.display.shading.color_type = "OBJECT"
for name, col in (("Body", (0.5, 0.5, 0.5, 1)), ("ArmL", (0.9, 0.2, 0.2, 1)), ("ArmR", (0.2, 0.4, 0.95, 1)), ("PivotL", (1, 1, 0, 1)), ("PivotR", (1, 1, 0, 1))): parts[name].color = col
sc.render.resolution_x = 520; sc.render.resolution_y = 520
sc.world = bpy.data.worlds.new("w"); sc.world.color = (0.75, 0.75, 0.78)
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.type = "ORTHO"; cam.data.ortho_scale = 1.25
ctr = Vector((0, 0, 0.34))
for name, d in (("front", (0, -3, 0)), ("side", (3, 0, 0)), ("top", (0, 0, 3)), ("q", (-2, -2.2, 1.6))):
    cam.location = ctr + Vector(d); cam.rotation_euler = (ctr - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = os.path.join(outdir, "view", name + ".png"); bpy.ops.render.render(write_still=True)

sc.display.shading.color_type = "TEXTURE"; sc.display.shading.light = "STUDIO"
for name, d in (("t_front", (0, -3, 0)), ("t_side", (3, 0, 0)), ("t_q", (-2, -2.2, 1.6)), ("t_back", (1.5, 2.6, 1.2))):
    cam.location = ctr + Vector(d); cam.rotation_euler = (ctr - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = os.path.join(outdir, "view", name + ".png"); bpy.ops.render.render(write_still=True)
sc.display.shading.color_type = "SINGLE"; sc.display.shading.single_color = (0.6, 0.6, 0.6); sc.display.shading.show_cavity = True
for name, d in (("g_front", (0, -3, 0)), ("g_q", (-2, -2.2, 1.6)), ("g_back", (1.5, 2.6, 1.2))):
    cam.location = ctr + Vector(d); cam.rotation_euler = (ctr - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = os.path.join(outdir, "view", name + ".png"); bpy.ops.render.render(write_still=True)
