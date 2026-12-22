"""Small modelling kit on top of Blender (bpy). Everything is modelled in Godot's axes: Y is up.
Each model ends up as plain arrays that tools/bake.gd turns into res://models/*.res."""
import bpy, bmesh, math, json, os, sys
import numpy as np
from mathutils import Vector, Matrix, Euler, noise
from mathutils.bvhtree import BVHTree
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "raw", "models")
os.makedirs(OUT, exist_ok=True)
V = Vector

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
reset()

# ---------- colour: written as normal #rrggbb, stored linear ----------
def hexc(h):
    if not isinstance(h, str): return np.array(h[:3], float)
    h = h.lstrip("#"); c = np.array([int(h[i:i+2], 16) for i in (0, 2, 4)]) / 255.
    return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
def mix(a, b, t): return hexc(a) * (1 - t) + hexc(b) * t

# ---------- making objects ----------
def obj(bm, name="o"):
    me = bpy.data.meshes.new(name); bm.normal_update(); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); return o
def from_arrays(v, f, name="o"):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(map(float, p)) for p in v], [], [tuple(map(int, q)) for q in f]); me.update()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); return o
def xf(at=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    if not hasattr(scale, "__len__"): scale = (scale,) * 3
    return Matrix.LocRotScale(V(at), Euler(rot, "XYZ"), V(scale))
def aim(at, d, spin=0., scale=(1, 1, 1)):
    """Matrix that points local Y along d."""
    y = V(d).normalized(); q = V((0, 1, 0)).rotation_difference(y); return Matrix.Translation(V(at)) @ q.to_matrix().to_4x4() @ Matrix.Rotation(spin, 4, "Y") @ Matrix.Diagonal((*scale, 1))
def put(o, m): o.data.transform(m); o.data.update(); return o
def mod(o, kind, **kw):
    m = o.modifiers.new(kind, kind)
    for k, v in kw.items(): setattr(m, k, v)
    dg = bpy.context.evaluated_depsgraph_get(); me = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); o.modifiers.clear(); o.data = me; return o
def bevel(o, w, seg=1, ang=30): return mod(o, "BEVEL", width=w, segments=seg, limit_method="ANGLE", angle_limit=math.radians(ang), harden_normals=False) if w > 0 else o
def box(size, m=None, bev=.0, cuts=0, taper=(1, 1)):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.)
    if cuts: bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=cuts, use_grid_fill=True)
    for v in bm.verts:
        t = v.co.y + .5; v.co.x *= 1 + (taper[0] - 1) * t; v.co.z *= 1 + (taper[1] - 1) * t
        v.co = V((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    o = bevel(obj(bm), bev); return put(o, m) if m else o
def tube(a, b, r0, r1, n=8, bev=0., cap=True):
    a, b = V(a), V(b); L = (b - a).length; bm = bmesh.new()
    lo = [bm.verts.new((math.cos(t) * r0, 0, math.sin(t) * r0)) for t in np.arange(n) * 2 * math.pi / n]
    if r1 > 1e-5:
        hi = [bm.verts.new((math.cos(t) * r1, L, math.sin(t) * r1)) for t in np.arange(n) * 2 * math.pi / n]
        for i in range(n): bm.faces.new((lo[i], hi[i], hi[(i + 1) % n], lo[(i + 1) % n]))
        if cap: bm.faces.new(hi[::-1])
    else:
        t = bm.verts.new((0, L, 0)); [bm.faces.new((lo[i], t, lo[(i + 1) % n])) for i in range(n)]
    if cap: bm.faces.new(lo)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); return put(bevel(obj(bm), bev), aim(a, b - a))
def loft(path, rad, n=8, shape=None, caps=True, up=(0, 1, 0), closed=False, twist=0.):
    """Sweeps a cross-section along path. rad: number or (wide, high) per point. shape: list of 2D points or None for a circle."""
    P = [V(p) for p in path]; k = len(P); sh = shape or [(math.cos(t), math.sin(t)) for t in np.arange(n) * 2 * math.pi / n]; n = len(sh); bm = bmesh.new(); rings = []; ref = V(up)
    for i, p in enumerate(P):
        t = ((P[(i + 1) % k] - P[i - 1]) if closed else (P[min(i + 1, k - 1)] - P[max(i - 1, 0)])).normalized(); x = ref.cross(t)
        if x.length < 1e-4: x = V((1, 0, 0)).cross(t)
        x.normalize(); y = t.cross(x).normalized(); r = rad[i] if isinstance(rad, (list, np.ndarray)) else rad; r = r if hasattr(r, "__len__") else (r, r); a = twist * i / max(1, k - 1); ca, sa = math.cos(a), math.sin(a)
        rings.append([bm.verts.new(p + x * (u * ca - w * sa) * r[0] + y * (u * sa + w * ca) * r[1]) for u, w in sh])
    for i in range(k if closed else k - 1):
        A, B = rings[i], rings[(i + 1) % k]
        for j in range(n): bm.faces.new((A[j], A[(j + 1) % n], B[(j + 1) % n], B[j]))
    if caps and not closed: bm.faces.new(rings[0][::-1]); bm.faces.new(rings[-1])
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5); bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    if not caps and not closed:   # an open pipe has no inside Blender could know about: make it face away from its path
        bm.normal_update(); s = 0.
        for f in bm.faces: c = f.calc_center_median(); s += f.normal.dot(c - min(((c - a - (b - a) * min(1, max(0, (c - a).dot(b - a) / max((b - a).length_squared, 1e-12)))).length, k_, a + (b - a) * min(1, max(0, (c - a).dot(b - a) / max((b - a).length_squared, 1e-12)))) for k_, (a, b) in enumerate(zip(P, P[1:])))[2])
        if s < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    return obj(bm)
def hull(pts, bev=0.):
    bm = bmesh.new(); [bm.verts.new(p) for p in pts]; r = bmesh.ops.convex_hull(bm, input=bm.verts[:]); bmesh.ops.delete(bm, geom=[g for g in set(r["geom_interior"] + r["geom_unused"]) if isinstance(g, bmesh.types.BMVert)], context="VERTS")
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(7), verts=bm.verts[:], edges=bm.edges[:]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); return bevel(obj(bm), bev, 1, 18)
def rock(rng, size, m=None, n=16, bev=.012, flat=.0):
    """A chiselled stone: the hull of random points on a squashed ball."""
    p = rng.normal(size=(n, 3)); p /= np.linalg.norm(p, axis=1)[:, None]; p *= rng.uniform(.82, 1.08, (n, 1)); p = np.sign(p) * np.abs(p) ** .82
    if flat: p[:, 1] = np.maximum(p[:, 1], -flat)
    o = hull(p * np.array(size), bev); return put(o, m) if m else o
def gem(h, r, m=None, n=6, tip=.30, rng=None, bev=.006, lean=.12, foot=.80, cut=None):
    """A crystal: irregular prism with a slanted tip. cut < 1 snaps it off at that height."""
    rng = rng or np.random.default_rng(1); a = np.arange(n) * 2 * math.pi / n + rng.uniform(-.16, .16, n); q = r * rng.uniform(.86, 1.12, n); sh = h * (1 - tip); bm = bmesh.new()
    lo = [bm.verts.new((math.cos(t) * k * foot, 0, math.sin(t) * k * foot)) for t, k in zip(a, q)]
    if cut:
        hi = [bm.verts.new((math.cos(t) * k * (foot + (1 - foot) * cut), h * cut * rng.uniform(.72, 1.15), math.sin(t) * k * (foot + (1 - foot) * cut))) for t, k in zip(a, q)]; c = bm.verts.new((0, h * cut * .80, 0)); [bm.faces.new((hi[i], c, hi[(i + 1) % n])) for i in range(n)]
    else:
        off = rng.uniform(-lean, lean, 2) * r * 3; hi = [bm.verts.new((math.cos(t) * k, sh * rng.uniform(.90, 1.06), math.sin(t) * k)) for t, k in zip(a, q)]; top = bm.verts.new((off[0], h, off[1])); [bm.faces.new((hi[i], top, hi[(i + 1) % n])) for i in range(n)]
    for i in range(n): bm.faces.new((lo[i], hi[i], hi[(i + 1) % n], lo[(i + 1) % n]))
    bm.faces.new(lo); bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); o = bevel(obj(bm), bev, 1, 20); return put(o, m) if m else o
def rings(R, cap_lo=False, cap_hi=True, m=None):
    """Stacks rings of points into one closed low-poly shape. A ring with one point makes a tip."""
    bm = bmesh.new(); B = [[bm.verts.new(p) for p in r] for r in R]; n = len(B[0])
    for a, b in zip(B, B[1:]):
        if len(b) == 1: [bm.faces.new((a[i], b[0], a[(i + 1) % n])) for i in range(n)]
        elif len(a) == 1: [bm.faces.new((a[0], b[i], b[(i + 1) % n])) for i in range(n)]
        else: [bm.faces.new((a[i], b[i], b[(i + 1) % n], a[(i + 1) % n])) for i in range(n)]
    if cap_lo and len(B[0]) > 2: bm.faces.new(B[0])
    if cap_hi and len(B[-1]) > 2: bm.faces.new(B[-1][::-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); me = bm; vol = bm.calc_volume(signed=True)
    if not (cap_lo and cap_hi):   # open shapes: make sure they face outwards
        c = V((0, 0, 0)); [c.__iadd__(v.co) for v in bm.verts]; c /= len(bm.verts); bm.normal_update()
        if sum((f.calc_center_median() - c).dot(f.normal) for f in bm.faces) < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    o = obj(bm); return put(o, m) if m else o
def prism(h, r, m=None, n=6, top=.52, shoulder=.70, foot=.86, cut=None, seed=0, slant=.16, base=False, squash=1.):
    """A fat crystal with a blunt tip. cut: broken off at that height, with a rough hollow top."""
    g = np.random.default_rng((77, seed)); a = np.arange(n) * 2 * math.pi / n + g.uniform(-.12, .12, n); q = r * g.uniform(.92, 1.08, n); P = lambda k, y: [(math.cos(t) * w * k, yy, math.sin(t) * w * k * squash) for t, w, yy in zip(a, q, y)]; tilt = g.uniform(0, 6.28); sl = lambda k, amt: [k + amt * math.cos(t - tilt) for t in a]
    if cut: return rings([P(foot, [0] * n), P(foot + (1 - foot) * min(1, cut / shoulder), list(h * cut * g.uniform(.72, 1.22, n))), [(0, h * cut * .62, 0)]], cap_lo=base, m=m)
    return rings([P(foot, [0] * n), P(1., [h * v for v in sl(shoulder, .05)]), P(top, [h * v for v in sl(1 - slant * .25, slant * .25)])], cap_lo=base, m=m)
def chunk(size, m=None, seed=0, n=11, flat=None):
    """A blocky boulder with few, big facets."""
    g = np.random.default_rng((31, seed)); p = np.array(fib(n)) + g.normal(0, .16, (n, 3)); p /= np.linalg.norm(p, axis=1)[:, None]; p = np.sign(p) * np.abs(p) ** .72; p /= np.abs(p).max(0)
    if flat is not None: p[:, 1] = np.maximum(p[:, 1], -flat)
    o = hull(p * np.array(size)); return put(o, m) if m else o
def ball(m=None, seg=10, rings=7, sub=None):
    bm = bmesh.new()
    if sub is not None: bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1)
    else: bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=1, matrix=Matrix.Rotation(math.pi / 2, 4, "X"))
    o = obj(bm); return put(o, m) if m else o
def wobble(o, amp, freq=6., seed=0):
    for v in o.data.vertices: v.co += V(noise.noise_vector(v.co * freq + V((seed * 7.3, seed * 1.7, 0)))) * amp
    o.data.update(); return o
def copy(o): c = o.copy(); c.data = o.data.copy(); bpy.context.scene.collection.objects.link(c); return c

# ---------- soft shapes: blended distance fields turned into meshes, then cleaned up in Blender ----------
def smin(a, b, k): h = np.clip(.5 + .5 * (b - a) / k, 0, 1); return b * (1 - h) + a * h - k * h * (1 - h)
def smax(a, b, k): return -smin(-a, -b, k)
def ell(P, c, r):
    c, r = np.array(c, float), np.array(r, float); q = P - c; k0 = np.linalg.norm(q / r, axis=-1); k1 = np.linalg.norm(q / (r * r), axis=-1); return k0 * (k0 - 1) / np.maximum(k1, 1e-9)
def cap(P, a, b, r0, r1=None):
    a, b = np.array(a, float), np.array(b, float); r1 = r0 if r1 is None else r1; d = b - a; t = np.clip(((P - a) @ d) / (d @ d), 0, 1); return np.linalg.norm(P - a - t[..., None] * d, axis=-1) - (r0 + (r1 - r0) * t)
def rbox(P, c, h, r):
    q = np.abs(P - np.array(c, float)) - (np.array(h, float) - r); return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - r
def sculpt(fn, lo, hi, step, faces=None, smooth=2):
    from skimage.measure import marching_cubes
    ax = [np.arange(l, h + step, step) for l, h in zip(lo, hi)]; P = np.stack(np.meshgrid(*ax, indexing="ij"), -1); F = fn(P); v, f, _, _ = marching_cubes(F, 0, spacing=(step,) * 3); o = from_arrays(v + np.array(lo), f[:, ::-1])
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); bm.to_mesh(o.data); bm.free()
    if smooth: mod(o, "SMOOTH", factor=.5, iterations=smooth)
    if faces and len(o.data.polygons) > faces: mod(o, "DECIMATE", ratio=faces / len(o.data.polygons))
    return o

# ---------- paint ----------
def paint(o, col, top=None, low=None, wear=.18, dirt=.35, shine=0., glow=0., flat=True, ink=None, var=.06, sway=None, fn=None, tint=0., vein=0., dark=0., alt=None):
    """col: main colour. top / low: colours where it faces up / at its foot. wear: lighter edges. fn(p, n, c) -> colour (and glow) for patterns.
    vein: glowing veins inside. dark: share of facets that stay nearly black. alt: (colour, share) for facets of another colour."""
    o["p"] = json.dumps(dict(shine=shine, glow=glow, flat=flat, ink=ink, wear=wear, dirt=dirt, var=var, tint=tint, vein=vein, dark=dark, alt=None if alt is None else [list(map(float, hexc(alt[0]))), alt[1]])); o["col"] = list(hexc(col)); o["top"] = list(hexc(top if top is not None else col)); o["low"] = list(hexc(low if low is not None else hexc(col) * .72)); FN[o.name] = fn; SW[o.name] = sway; return o
FN, SW = {}, {}
ALL = {}

class Model:
    def __init__(s, name, ink=.006): s.name, s.ink, s.parts = name, ink, []
    def add(s, *o): s.parts += o; return o[0] if len(o) == 1 else o
    def turn(s, m): [put(o, m) for o in s.parts]; return s
    def finish(s, ao=.16, ao_k=.55, bones=None, keep=False):
        VV, NN, CC, UU, TT, II, HV, HN, HC, HU, HI, WB, WW, HB, HW, EE = [[] for _ in range(16)]; base = 0; hb = 0
        polys = []; pv = []; k = 0
        for o in s.parts:
            pv += [v.co.copy() for v in o.data.vertices]; polys += [[i + k for i in p.vertices] for p in o.data.polygons]; k += len(o.data.vertices)
        tree = BVHTree.FromPolygons(pv, polys); zs = [p.y for p in pv]; y0, y1 = min(zs), max(zs); dirs = fib(20)
        for o in s.parts:
            P = json.loads(o["p"]); me = o.data; me.calc_loop_triangles(); nv = len(me.vertices); co = np.array([v.co for v in me.vertices]); vn = np.array([v.normal for v in me.vertices]).reshape(-1, 3)
            # curvature: + on edges that stick out, - in grooves
            cur = np.zeros(nv); cnt = np.zeros(nv)
            for e in me.edges:
                a, b = e.vertices; d = co[b] - co[a]; L = np.linalg.norm(d) + 1e-9; cur[a] -= d @ vn[a] / L; cur[b] += d @ vn[b] / L; cnt[a] += 1; cnt[b] += 1
            cur /= np.maximum(cnt, 1)
            occ = np.zeros(nv)
            for i in range(nv):
                p, nn = V(co[i]), V(vn[i]); q = p + nn * 1e-3; h = 0.; w = 0.
                for d in dirs:
                    c = nn.x * d[0] + nn.y * d[1] + nn.z * d[2]
                    if c <= .08: continue
                    w += c; r = tree.ray_cast(q, V(d), ao)
                    if r[0] is not None: h += c * (1 - r[3] / ao)
                occ[i] = h / max(w, 1e-6)
            col, top, low = np.array(o["col"]), np.array(o["top"]), np.array(o["low"]); fn = FN.get(o.name); sw = SW.get(o.name); yy0, yy1 = co[:, 1].min(), co[:, 1].max()
            T = np.array([t.vertices for t in me.loop_triangles]).reshape(-1, 3); fnrm = np.array([t.normal for t in me.loop_triangles]).reshape(-1, 3)
            pn = {}; pc = {}
            for q in me.polygons:
                for e in q.edge_keys: pn.setdefault(e, []).append((np.array(q.normal), np.array(q.center)))
            def crease(a, b):
                r = pn.get((min(a, b), max(a, b)))
                if r is None or len(r) != 2: return 0
                (n1, c1), (n2, c2) = r
                if n1 @ n2 > .88: return 0
                return 1 if (c2 - c1) @ n1 < 0 else -1
            def shade(i, nrm):
                g = (co[i, 1] - yy0) / max(yy1 - yy0, 1e-6); u = max(0., nrm[1]); c = col * (1 - u * .55) + top * u * .55; f = max(0., 1 - g * 1.6) * .8; c = c * (1 - f) + low * f; gl = P["glow"]
                if fn is not None:
                    r = fn(co[i], nrm, c); c, gl = (r if isinstance(r, tuple) else (r, gl))
                c = np.asarray(c, float) * (1 + P["var"] * noise.noise(V(co[i]) * 9.)); e = cur[i]
                c = c * (1 + P["wear"] * 2.2 * np.clip(e - .12, 0, .5)) + P["wear"] * .10 * np.clip(e - .12, 0, .5); c = c * (1 - P["dirt"] * np.clip(-e * 1.6, 0, .6)); c = c * (1 - ao_k * occ[i]); return np.clip(c, 0, 1), gl
            pi_ = [t.polygon_index for t in me.loop_triangles]; hs = lambda i, k: (math.sin((i + 1) * 12.9898 + k * 78.233 + nv * 3.1) * 43758.5453) % 1.
            if P["flat"]:
                n_ = len(T) * 3
                for t, nrm, pg in zip(T, fnrm, pi_):
                    dk = P["dark"] > 0 and hs(pg, 1) < P["dark"] * (1.5 if nrm[1] < .5 else .5); al = P["alt"] is not None and not dk and hs(pg, 2) < P["alt"][1]
                    A_ = np.linalg.norm(np.cross(co[t[1]] - co[t[0]], co[t[2]] - co[t[0]])); ek = []
                    for k_ in range(3): a_, b_ = t[(k_ + 1) % 3], t[(k_ + 2) % 3]; ek.append((crease(a_, b_), A_ / max(np.linalg.norm(co[a_] - co[b_]), 1e-9)))
                    for j_ in range(3): EE.append([9. if s_ == 0 else (s_ * h_ if j_ == k_ else 0. * s_ + s_ * 1e-6) for k_, (s_, h_) in enumerate(ek)])
                    for i in t:
                        c, gl = shade(i, nrm)
                        if al: c = np.array(P["alt"][0]) * (.75 + .5 * max(0., nrm[1])); gl *= .5
                        if dk: c = c * .10; gl = 0.
                        VV.append(co[i]); NN.append(nrm); CC.append([*c, gl]); UU.append([P["shine"], sw(co[i]) if sw else 0.]); TT.append([P["tint"], 0. if dk else P["vein"] * (.4 if al else 1.)])
                II.append(np.arange(n_).reshape(-1, 3) + base); base += n_
                if bones: 
                    for t in T:
                        for i in t: b, w = bones(o, co[i]); WW.append((b, w))
            else:
                EE += [[9.] * 3] * nv
                for i in range(nv): c, gl = shade(i, vn[i]); VV.append(co[i]); NN.append(vn[i]); CC.append([*c, gl]); UU.append([P["shine"], sw(co[i]) if sw else 0.]); TT.append([P["tint"], P["vein"]])
                II.append(T + base); base += nv
                if bones: WW += [bones(o, co[i]) for i in range(nv)]
            th = s.ink if P["ink"] is None else P["ink"]
            if th > 0:
                for i in range(nv): HV.append(co[i]); HN.append(vn[i]); c = col * .06 + np.array([.006, .003, .007]); HC.append([*np.clip(c, 0, 1), 0]); HU.append([-1., th]); 
                if bones: HW += [bones(o, co[i]) for i in range(nv)]
                HI.append(T[:, ::-1] + hb); hb += nv
        n_main = len(VV); v = np.array(VV + HV, "<f4"); nr = np.array(NN + HN, "<f4"); c = np.array(CC + HC, float); c[:, :3] = np.sqrt(np.clip(c[:, :3], 0, 1)); u = np.array(UU + HU, "<f4"); idx = np.concatenate(II + [h + n_main for h in HI]).astype("<i4"); tint = np.array(TT + [[0., 0.]] * len(HV), "<f4")
        idx = idx[:, ::-1]   # Godot wants clockwise fronts
        dat = dict(v=v, n=nr, c=c.astype("<f4"), uv=u, i=idx.reshape(-1), t=tint, e=np.array(EE + [[9.] * 3] * len(HV), "<f4"))
        if bones: W = WW + HW; dat["b"] = np.array([w[0] for w in W], "<i4"); dat["w"] = np.array([w[1] for w in W], "<f4")
        with open(f"{OUT}/{s.name}.bin", "wb") as fh:
            head = {k: len(a.reshape(-1)) for k, a in dat.items()}; j = json.dumps(head).encode(); fh.write(np.array([len(j)], "<i4").tobytes() + j + b" " * (-len(j) % 4))
            for a in dat.values(): fh.write(a.reshape(-1).tobytes())
        ALL[s.name] = dict(tris=sum(len(q) for q in II), ink=sum(len(q) for q in HI), verts=len(v), size=[round(float(q), 3) for q in v.max(0) - v.min(0)])
        if not keep: [bpy.data.objects.remove(o, do_unlink=True) for o in s.parts]
        return s
def fib(n):
    i = np.arange(n) + .5; ph = np.arccos(1 - 2 * i / n); th = np.pi * (1 + 5 ** .5) * i; return np.stack([np.cos(th) * np.sin(ph), np.cos(ph), np.sin(th) * np.sin(ph)], 1)
def report(): print(" ".join(f"{k}:{v['tris']}" for k, v in ALL.items()))
