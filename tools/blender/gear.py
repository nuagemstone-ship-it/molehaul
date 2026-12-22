"""Hands, pickaxes, backpacks and gadgets: the things you hold."""
from kit import *
# grip pose of the left controller: palm looks along +X, fingers point along F, index side is S
F, S, N_ = V((0, -.92, -.39)).normalized(), V((0, .39, -.92)).normalized(), V((1, 0, 0))
FR = Matrix((F, S, N_)).transposed()                      # (along, side, palm) -> model space
C0 = N_ * -.028 - F * .012
def h2m(p): return np.array(C0 + FR @ V(p))
FING = dict(th=((-.014, .034, .004), (.60, .74, .26), .043, .036, .0225, .0205), ix=((.036, .0255, 0), (1, .12, .02), .046, .037, .0240, .0215), ou=((.032, -.0275, 0), (1, -.15, .02), .044, .036, .0265, .0235))
OCT = [(.94, -.44), (.94, .44), (.52, .95), (-.52, .95), (-.94, .44), (-.94, -.44), (-.52, -.95), (.52, -.95)]
def hand():
    """A chunky mole hand from solid low-poly pieces. Every finger piece follows one bone, so it bends cleanly."""
    M = Model("hand", ink=.0032); H = Matrix.Translation(C0) @ FR.to_4x4(); FUR = dict(top="#a87350", low="#8a5a3c", wear=.22, dirt=.4, var=.05); PNK = dict(top="#ffb9bc", low="#ee8a94", wear=.15, var=.02, ink=0)
    def add(o, bone, col, **kw): M.add(paint(put(o, H), col, **kw)); o["bone"] = bone; return o
    add(loft([(-.088, 0, -.001), (-.052, 0, -.001), (-.020, .001, -.001), (.016, .001, -.002), (.044, 0, -.003), (.053, 0, -.003)], [(.030, .0255), (.0335, .0265), (.0485, .0290), (.0550, .0290), (.0515, .0250), (.0440, .0180)], shape=OCT, up=(0, 0, 1)), "palm", "#8f5f41", **FUR)
    pad = lambda at, s, bone, turn=0.: add(put(chunk(s, seed=2, n=12), Matrix.Translation(V(at)) @ Matrix.Rotation(turn, 4, "Z")), bone, "#ff9fa6", **PNK)
    pad((-.018, -.010, .0235), (.026, .030, .0095), "palm"); pad((-.010, .029, .0190), (.020, .016, .0100), "palm", .7); pad((.030, .0235, .0205), (.0150, .0190, .0080), "palm"); pad((.029, -.0235, .0205), (.0150, .0190, .0080), "palm")
    J = {}
    for k, (b, d, l1, l2, r0, r1) in FING.items():
        b, d = np.array(b, float), np.array(d, float); d /= np.linalg.norm(d); m, e = b + d * l1, b + d * (l1 + l2); J[k] = (b, m); P = lambda t: tuple(b + d * t); up = np.array([0, 0, 1.]); up = up - d * (up @ d); up /= np.linalg.norm(up)
        add(loft([P(-.012), P(.004), P(l1 * .72), P(l1 + .004)], [(r0 * .90,) * 2, (r0 * 1.04, r0), (r0, r0 * .97), (r0 * .84, r0 * .80)], shape=OCT, up=tuple(up)), k + "1", "#8f5f41", **FUR)
        add(loft([P(l1 - .012), P(l1 - .001), P(l1 + l2 * .66), P(l1 + l2 + .002)], [(r0 * .82, r0 * .80), (r0 * 1.03, r0 * .99), (r1 * 1.06, r1), (r1 * .70, r1 * .66)], shape=OCT, up=tuple(up)), k + "2", "#96654a", **FUR)
        q = b + d * (l1 + l2 * .56) + up * r1 * .80; pad(q, (.0145, r1 * .70, .0072), k + "2", math.atan2(d[1], d[0]))
        st = e - d * .004 - up * r1 * .12; add(loft([tuple(st + d * t * .036 + up * (.012 * t * t)) for t in (0, .55, 1)], [(r1 * .62, r1 * .52), (r1 * .48, r1 * .40), (r1 * .20, r1 * .18)], n=5, up=tuple(up)), k + "2", "#f3e2bd", top="#fffaf0", low="#d2b07e", shine=.7, wear=.2)
    add(loft([(-.072, 0, 0), (-.082, 0, 0), (-.108, 0, 0), (-.136, 0, .001), (-.156, 0, .002), (-.164, 0, .002)], [(.0335, .0305), (.0365, .0330), (.0345, .0312), (.0305, .0276), (.0225, .0205), (.0110, .0100)], shape=OCT, up=(0, 0, 1)), "palm", "#2f7f86", top="#5fbcb8", low="#1c4f58", wear=.3)
    add(loft([(-.066, 0, 0), (-.069, 0, 0), (-.085, 0, 0), (-.088, 0, 0)], [(.0365, .0330), (.0425, .0390), (.0425, .0390), (.0370, .0335)], shape=OCT, up=(0, 0, 1)), "palm", "#f2c25e", top="#ffe6a6", low="#b57c2c", wear=.3)
    IDS = dict(palm=0, th1=1, th2=2, ix1=3, ix2=4, ou1=5, ou2=6); M.finish(ao=.03, ao_k=.55, bones=lambda o, p: ((IDS[o["bone"]], 0, 0, 0), (1., 0., 0., 0.)))
    json.dump({k: dict(j1=[round(float(x), 5) for x in h2m(b)], j2=[round(float(x), 5) for x in h2m(m)]) for k, (b, m) in J.items()}, open(f"{OUT}/hand_joints.json", "w"))

# ---------- pickaxes: same length as before (handle +0.12 .. -0.52, tips 0.29 from the middle) ----------
ZH = -.468
def stick(M, cols, r=(.0190, .0180, .0190, .0225, .0245), n=6, bend=.006, seed=1):
    z = [.125, .02, -.16, -.36, -.525]; M.add(paint(loft([(bend * math.sin(i * 1.7 + seed), bend * math.cos(i * 2.1), q) for i, q in enumerate(z)], list(r), n=n), cols[0], top=cols[1], low=cols[2], wear=.4, var=.22))
def ring(M, z, r, w, cols, n=8, axis=None, ink=.0025, **kw):   # a solid band around the handle (or around a blade)
    o = rings([[(math.cos(t) * r * k, math.sin(t) * r * k, z + y) for t in np.arange(n) * 2 * math.pi / n] for k, y in ((.88, -w), (1.12, -w * .6), (1.12, w * .6), (.88, w))], cap_lo=True); M.add(paint(put(o, axis) if axis else o, cols[0], top=cols[1], low=cols[2] if len(cols) > 2 else None, ink=ink, **kw))
def wrap(M, z0, z1, n, r, col, top): [ring(M, z0 + (z1 - z0) * i / max(1, n - 1), r * 1.06, .0125, (col, top), wear=.3) for i in range(n)]
def blade(M, side, pts, rad, cols, shape=None, **kw):   # half a pick head: a curved blade from the middle to the tip
    o = loft([(x, y * side, ZH + z) for x, y, z in pts], rad, shape=shape or [(-1, 0), (-.35, .9), (.35, .9), (1, 0), (.35, -.9), (-.35, -.9)], up=(1, 0, 0)); M.add(paint(o, cols[0], top=cols[1], low=cols[2], **kw)); return o
ARC = [(0, .030, .000), (0, .110, -.014), (0, .200, .000), (0, .292, .050)]
BR = ("#e0a040", "#ffe09a", "#8e5a1c")
def picks():
    HEX4 = lambda *r: [(a, b) for a, b in r]; SOCK = lambda M, cols, s=(.072, .096, .092), **kw: M.add(paint(box(s, xf((0, 0, ZH)), bev=.013), cols[0], top=cols[1], low=cols[2], **kw))
    M = Model("pick_1", ink=.0048); stick(M, ("#8a5c38", "#c08c5a", "#5a3a22"), bend=.009)   # two knapped stones lashed to a branch
    for s in (-1, 1): g = np.random.default_rng(s + 5); M.add(paint(hull([(x * w * g.uniform(.85, 1.15), (.018 + .274 * t) * s, ZH + z * w * 1.25 * g.uniform(.85, 1.15) + .058 * t * t - .010) for t, w in ((0, .036), (.34, .046), (.72, .032), (1, .009)) for x, z in ((-1, 0), (1, 0), (0, -1), (0, 1))]), "#978b84", top="#d6cabd", low="#5f5552", wear=.35, var=.10))
    for s in (-1, 1): ring(M, 0, .052, .0105, ("#d8b274", "#f7e0b0", "#8f6a38"), n=7, axis=xf((0, .040 * s, ZH), (math.pi / 2, 0, 0)), wear=.3)
    ring(M, ZH + .064, .029, .012, ("#d8b274", "#f7e0b0", "#8f6a38"), wear=.3); wrap(M, .095, .005, 3, .0195, "#6e4a34", "#a37552"); M.finish(ao=.06)
    M = Model("pick_2", ink=.0048); stick(M, ("#7c4a2c", "#b87a45", "#4c2b1a"))   # forged iron
    for s in (-1, 1): blade(M, s, ARC, HEX4((.032, .042), (.034, .044), (.025, .031), (.007, .009)), ("#76839c", "#cbd7ea", "#434a60"), shine=1., wear=.45)
    SOCK(M, ("#525c74", "#a2b0c8", "#363c4e"), shine=1., wear=.5); wrap(M, .100, -.050, 4, .0200, "#a8443a", "#e07a68"); M.add(paint(rings([[(math.cos(t) * r, math.sin(t) * r, z) for t in np.arange(6) * math.pi / 3] for r, z in ((.020, .112), (.029, .120), (.029, .138), (.018, .148))], cap_lo=True), "#59637a", top="#a2b0c8", shine=1., wear=.5)); M.finish(ao=.06)
    M = Model("pick_3", ink=.0048); stick(M, ("#4b3a5e", "#8a70aa", "#2c2140"))   # blunt cyan crystals in a brass socket
    for s in (-1, 1):
        blade(M, s, ARC, HEX4((.028, .040), (.034, .050), (.026, .036), (.009, .012)), ("#3fc4dc", "#c4fbff", "#1e6f9c"), shine=1., wear=.4, glow=.42, fn=lambda P, n, c: (mix("#1f86b8", "#d6fdff", min(1., abs(P[1]) / .28)), .28 + 1.0 * abs(P[1])))
        ring(M, 0, .053, .011, BR, n=7, axis=xf((0, .050 * s, ZH - .003), (math.pi / 2, 0, 0)), shine=1., wear=.4); M.add(paint(prism(.075, .021, aim((0, .088 * s, ZH - .028), (0, .45 * s, -1)), n=5, seed=3), "#7be6f2", top="#eaffff", low="#2b8cb4", shine=1., glow=.55, wear=.3, ink=.0032))
    SOCK(M, BR, shine=1., wear=.45); M.add(paint(prism(.062, .024, aim((0, 0, ZH - .036), (0, 0, -1)), n=6, seed=1), "#a5f4fb", top="#ffffff", shine=1., glow=.75, wear=.3, ink=.0032)); wrap(M, .095, -.045, 4, .0200, "#d09a4a", "#ffdf9e"); M.add(paint(prism(.046, .024, aim((0, 0, .112), (0, 0, 1)), n=5, seed=2), "#5bd6e8", top="#e0fdff", shine=1., glow=.6, wear=.3, ink=.0032)); M.finish(ao=.06)
    M = Model("pick_4", ink=.0048); stick(M, ("#33283f", "#66527c", "#1c1526"))   # starheart: crescent horns around a glowing star
    for s in (-1, 1):
        blade(M, s, [(0, .030, 0), (0, .115, -.022), (0, .215, -.002), (0, .292, .066)], HEX4((.029, .038), (.035, .048), (.027, .036), (.009, .012)), ("#f05ab4", "#ffd4ee", "#8a1f74"), shine=1., wear=.4, glow=.5, fn=lambda P, n, c: (mix("#b52f92", "#ffe6b8", min(1., abs(P[1]) / .27) ** 1.6), .35 + .8 * abs(P[1])))
        [ring(M, 0, .055 - .010 * i, .0095, ("#f2b84a", "#fff0b8", "#a4681c"), n=7, axis=xf((0, (.052 + .062 * i) * s, ZH - .006 - .006 * i), (math.pi / 2, 0, 0)), shine=1., wear=.4) for i in range(2)]
    SOCK(M, ("#f2b84a", "#fff0b8", "#a4681c"), shine=1., wear=.45)
    for sx in (-1, 1): M.add(paint(put(rings([[(math.cos(t) * (.052 if i % 2 == 0 else .025) * k, y, math.sin(t) * (.052 if i % 2 == 0 else .025) * k) for i, t in enumerate(np.arange(10) * math.pi / 5)] for k, y in ((1, 0), (1, .012))] + [[(0, .030, 0)]]), xf((.032 * sx, 0, ZH), (math.pi / 2, 0, -math.pi / 2 * sx))), "#ff7fcb", top="#fff2fa", shine=1., glow=.85, wear=.4, ink=.003))
    wrap(M, .095, -.045, 4, .0200, "#a83a86", "#ff9ad4"); M.add(paint(chunk((.027,) * 3, xf((0, 0, .134)), seed=4, n=12), "#ff7fcb", top="#ffe6f6", shine=1., glow=.8, ink=.0032)); M.finish(ao=.06)

# ---------- backpacks: opening looks along +Y, straps on -Z ----------
def bag(name, w, h, d, cloth, trim, metal, build):
    M = Model(name, ink=.0060); y1 = h / 2; hw, hd = w / 2, d / 2; sup = [(math.copysign(abs(math.cos(t)) ** .62, math.cos(t)), math.copysign(abs(math.sin(t)) ** .62, math.sin(t))) for t in np.arange(12) * math.pi / 6]
    prof = [(-.50, .78), (-.40, 1.03), (-.10, 1.13), (.24, 1.00), (.50, .92)]
    o = loft([(0, y * h, .012 * math.sin(i)) for i, (y, _) in enumerate(prof)], [(hw * k, hd * k) for _, k in prof], shape=sup, up=(0, 0, 1), caps=False); bm = bmesh.new(); bm.from_mesh(o.data)
    low = sorted(bm.verts, key=lambda v: v.co.y)[:12]; c = V((0, 0, 0))
    for v in low: c += v.co / 12
    cv = bm.verts.new(c); ed = [e for e in bm.edges if e.is_boundary and e.verts[0].co.y < -h * .45]; [bm.faces.new((e.verts[0], e.verts[1], cv)) for e in ed]; bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); bm.to_mesh(o.data); bm.free(); wobble(o, .010, 7, len(name) + w * 100)
    seam = lambda P, n, c: c * (.72 if abs((P[1] / h * 3.2) % 1 - .5) < .02 else 1.)
    M.add(paint(o, cloth[0], top=cloth[1], low=cloth[2], wear=.30, dirt=.7, var=.10))
    inn = loft([(0, y * h, 0) for y in (.49, .30, .08)], [(hw * .86, hd * .86), (hw * .84, hd * .84), (hw * .80, hd * .80)], shape=sup, up=(0, 0, 1)); bm = bmesh.new(); bm.from_mesh(inn.data); top = max(bm.faces, key=lambda f: f.calc_center_median().y); bmesh.ops.delete(bm, geom=[top], context="FACES"); bmesh.ops.reverse_faces(bm, faces=bm.faces[:]); bm.to_mesh(inn.data); bm.free(); M.add(paint(inn, hexc(cloth[2]) * .45, top=hexc(cloth[2]) * .5, low="#0d080c", ink=0, wear=0))
    M.add(paint(loft([(a * hw * .97, y1 - .004 + .010 * math.sin(3 * i), b * hd * .97) for i, (a, b) in enumerate(sup)], (.0200, .0235), n=5, closed=True, up=(0, 1, 0)), trim[0], top=trim[1], low=trim[2], wear=.3))   # rolled rim
    for s in (-1, 1): M.add(paint(loft([(s * hw * .55, h * .40, -hd * .92), (s * hw * .62, h * .30, -hd * 1.30), (s * hw * .66, h * .02, -hd * 1.48), (s * hw * .60, -h * .26, -hd * 1.30), (s * hw * .50, -h * .40, -hd * .95)], [(.021, .008)] * 5, shape=[(-1, -1), (-1, 1), (1, 1), (1, -1)], up=(0, 0, 1)), trim[0], top=trim[1], low=trim[2], wear=.4))
    M.add(paint(loft([(-.045, y1 - .010, -hd * .95), (-.038, y1 + .045, -hd * 1.02), (0, y1 + .062, -hd * 1.04), (.038, y1 + .045, -hd * 1.02), (.045, y1 - .010, -hd * .95)], .0135, n=5, up=(0, 0, 1)), trim[0], top=trim[1], low=trim[2], wear=.3)); build(M, w, h, d); M.finish(ao=.10); json_[name] = dict(w=w, h=h, d=d)
json_ = {}
def pocket(M, at, s, cols, flap, metal):
    x, y, z = at; M.add(paint(bevel(box((s[0], s[1], s[2]), xf(at)), .018, 1), cols[0], top=cols[1], low=cols[2], wear=.45, dirt=.5)); M.add(paint(bevel(box((s[0] * 1.10, s[1] * .46, s[2] * 1.06), xf((x, y + s[1] * .33, z + .006), (.10, 0, 0))), .016, 1), flap[0], top=flap[1], low=flap[2], wear=.45)); M.add(paint(box((.026, .032, .012), xf((x, y + s[1] * .10, z + s[2] * .56 + .008)), bev=.004), metal[0], top=metal[1], shine=1., wear=.6, ink=.002))
def bags():
    CAN, LEA, GRN, BLU = ("#d9ab5e", "#f6d596", "#8a6230"), ("#a4553a", "#d98560", "#5c2a1e"), ("#5e8a4c", "#93bd74", "#33522c"), ("#4a6fae", "#84a8dc", "#28406e"); ROPE = ("#c8a068", "#ecd0a0", "#7e5e34"); DL = ("#6e3f2c", "#a0664a", "#3c2018")
    def b1(M, w, h, d):
        pocket(M, (0, -h * .16, d * .54), (w * .56, h * .36, .050), CAN, ("#c98f45", "#eebe78", "#7c5424"), BR); M.add(paint(box((.075, .070, .006), xf((-w * .30, h * .20, d * .535), (.05, -.12, .22)), bev=.003), "#b5563f", top="#dd8064", wear=.4, ink=.002))
        for s in (-1, 1): M.add(paint(loft([(s * .012, h * .47, d * .47), (s * .030, h * .36, d * .56), (s * .022, h * .22, d * .585)], .0060, n=6, up=(0, 0, 1)), *ROPE[:1], top=ROPE[1], low=ROPE[2], ink=.0018)); M.add(paint(ball(xf((s * .022, h * .20, d * .588), scale=.013), 6, 4), "#8a5c38", top="#c08c5c", wear=.3, ink=.0018))
    bag("bag_1", .29, .34, .20, CAN, ("#a8713c", "#d8a368", "#66401e"), BR, b1)
    def b2(M, w, h, d):
        for s in (-1, 1): pocket(M, (s * w * .24, -h * .18, d * .55), (w * .37, h * .34, .058), LEA, DL, BR)
        M.add(paint(tube((-w * .60, -h * .50 - .030, .010), (w * .60, -h * .50 - .030, .010), .058, .058, 8, .012), "#4f8f8a", top="#86c4ba", low="#2b5552", wear=.3)); [M.add(paint(put(loft([(0, math.cos(t) * .061, math.sin(t) * .061) for t in np.linspace(0, 2 * math.pi, 9)[:-1]], (.012, .006), n=4, closed=True, up=(1, 0, 0)), xf((s * w * .36, -h * .50 - .030, .010))), DL[0], top=DL[1], low=DL[2], wear=.4)) for s in (-1, 1)]
        for s in (-1, 1): M.add(paint(box((.024, h * .52, .012), xf((s * w * .24, h * .17, d * .535), (.04, 0, 0)), bev=.004), DL[0], top=DL[1], low=DL[2], wear=.4)); M.add(paint(box((.036, .030, .016), xf((s * w * .24, h * .22, d * .55)), bev=.005), *BR[:1], top=BR[1], shine=1., wear=.6, ink=.002))
    bag("bag_2", .34, .39, .24, LEA, DL, BR, b2)
    def b3(M, w, h, d):
        pocket(M, (0, -h * .10, d * .56), (w * .52, h * .42, .072), GRN, ("#4c7440", "#7fae66", "#294424"), BR)
        for s in (-1, 1):
            M.add(paint(bevel(box((.066, h * .40, d * .62), xf((s * w * .60, -h * .14, 0))), .022, 1), "#d08a3c", top="#f4bd74", low="#7e4c1c", wear=.45)); M.add(paint(loft([(s * w * .42, -h * .56, -d * .60), (s * w * .44, h * .10, -d * .64), (s * w * .40, h * .64, -d * .62)], .016, n=7, up=(0, 0, 1)), "#9a683e", top="#cf9a66", low="#5a3a22", wear=.5))
        [M.add(paint(tube((-w * .46, h * y, -d * .62), (w * .46, h * y, -d * .62), .012, .012, 7), "#9a683e", top="#cf9a66", wear=.5)) for y in (-.40, .05, .52)]
        [M.add(paint(put(loft([(math.cos(t) * .062, math.sin(t) * .062, 0) for t in np.linspace(0, 2 * math.pi, 9)[:-1]], .0135, n=5, closed=True, up=(0, 0, 1)), xf((.012 * k, h * .20 + .004 * k, d * .57 + .015 * k), (.1 * k, .06 * k, 0))), *ROPE[:1], top=ROPE[1], low=ROPE[2], ink=.002)) for k in range(3)]
    bag("bag_3", .40, .46, .28, GRN, ("#8a5a34", "#c08a58", "#4e301a"), BR, b3)
    def b4(M, w, h, d):
        for y in (-.34, .02, .36): M.add(paint(loft([(math.cos(t) * w * .59, h * y, math.sin(t) * d * .60) for t in np.linspace(0, 2 * math.pi, 13)[:-1]], (.010, .022), shape=[(-1, -1), (-1, 1), (1, 1), (1, -1)], closed=True, up=(0, 1, 0)), *BR[:1], top=BR[1], low=BR[2], shine=1., wear=.7))
        for i in range(8): t = i * math.pi / 4 + .39; M.add(paint(box((.030, h * .98, .022), xf((math.cos(t) * w * .605, 0, math.sin(t) * d * .615), (0, math.pi / 2 - t, 0)), bev=.005), "#7a4a30", top="#b5795a", low="#452618", wear=.5))
        pocket(M, (0, -h * .16, d * .70), (w * .46, h * .32, .066), BLU, ("#c8503e", "#f08a70", "#7a2a20"), BR); r = np.random.default_rng(3); [M.add(paint(gem(.075, .020, aim((s * w * .52, h * .50, -d * .30), (s * .3, 1, -.2), 1), rng=r, bev=.002), "#ff6cc4", top="#ffe0f4", shine=1., glow=.6, ink=.002)) for s in (-1, 1)]
    bag("bag_4", .46, .52, .33, BLU, ("#c8503e", "#f08a70", "#7a2a20"), BR, b4); json.dump(json_, open(f"{OUT}/bags.json", "w"))

# ---------- gadgets ----------
def gadgets():
    r = np.random.default_rng(1); ST = ("#76839c", "#c3d0e6", "#434a60")
    M = Model("hook", ink=.003)   # hookshot: a brass crossbow-pistol with a claw on the front
    M.add(paint(bevel(box((.046, .062, .20), xf((0, .018, -.075))), .010, 1), "#7c4a2c", top="#b0733f", low="#4c2b1a", wear=.5)); M.add(paint(tube((0, .024, -.04), (0, .024, -.215), .027, .024, 10, .003), *BR[:1], top=BR[1], low=BR[2], shine=1., wear=.7)); M.add(paint(loft([(0, .01, .02), (0, -.03, .035), (0, -.085, .055)], [(.018, .022), (.018, .021), (.020, .024)], n=8, up=(1, 0, 0)), "#9c3f35", top="#d2695a", low="#5a201a", wear=.3))
    M.add(paint(tube((-.034, .040, -.02), (.034, .040, -.02), .034, .034, 12, .005), "#59637a", top="#a2b0c8", shine=1., wear=.8)); M.add(paint(put(loft([(0, math.cos(t) * .036, math.sin(t) * .036) for t in np.linspace(0, 2 * math.pi, 9)[:-1]], (.020, .006), n=5, closed=True, up=(1, 0, 0)), xf((0, .040, -.02))), "#d8b274", top="#f3d9a4", wear=.2, ink=.001))
    M.add(paint(tube((0, .024, -.215), (0, .024, -.262), .011, .009, 7), *ST[:1], top=ST[1], shine=1., wear=.8))
    for i in range(3): a = i * 2.094 + .5; c, s = math.cos(a), math.sin(a); M.add(paint(loft([(c * .008, .024 + s * .008, -.255), (c * .038, .024 + s * .038, -.262), (c * .052, .024 + s * .052, -.292), (c * .034, .024 + s * .034, -.318)], [(.009, .007), (.010, .008), (.008, .006), (.001, .001)], n=5, up=(0, 0, 1)), *ST[:1], top=ST[1], low=ST[2], shine=1., wear=.8))
    M.finish(ao=.05)
    M = Model("hook_tip", ink=.003); M.add(paint(tube((0, 0, .02), (0, 0, -.05), .010, .012, 7), *ST[:1], top=ST[1], shine=1., wear=.8))
    for i in range(3): a = i * 2.094 + .5; c, s = math.cos(a), math.sin(a); M.add(paint(loft([(c * .008, s * .008, -.03), (c * .055, s * .055, -.035), (c * .068, s * .068, -.070), (c * .040, s * .040, -.105)], [(.010, .008), (.011, .009), (.009, .007), (.001, .001)], n=5, up=(0, 0, 1)), *ST[:1], top=ST[1], low=ST[2], shine=1., wear=.8))
    M.finish(ao=.05)
    M = Model("drill", ink=.0035)   # chunky mole drill
    M.add(paint(bevel(box((.098, .118, .20), xf((0, .022, -.085))), .026, 1), "#e8a02c", top="#ffd874", low="#9c5c14", wear=.5)); M.add(paint(box((.104, .030, .206), xf((0, .022, -.085)), bev=.006), "#3c3f50", top="#6d738c", shine=.6, wear=.6)); M.add(paint(loft([(0, -.01, .02), (0, -.05, .035), (0, -.105, .05)], [(.020, .024), (.019, .022), (.021, .025)], n=8, up=(1, 0, 0)), "#3c3f50", top="#6d738c", wear=.4)); M.add(paint(tube((0, .022, -.185), (0, .022, -.225), .058, .050, 12, .006), *ST[:1], top=ST[1], low=ST[2], shine=1., wear=.8))
    [M.add(paint(tube((s * .030, .080, -.02), (s * .030, .122, .015), .011, .014, 7, .002), "#59637a", top="#a2b0c8", shine=1., wear=.6)) for s in (-1, 1)]; [M.add(paint(ball(xf((s * .052, .050, -.05), scale=(.006, .013, .013)), 6, 4), "#7be6f2", top="#eaffff", glow=.8, ink=.0015)) for s in (-1, 1)]; M.finish(ao=.06)
    M = Model("drill_bit", ink=.003); M.add(paint(tube((0, 0, 0), (0, 0, -.24), .046, .006, 8), "#59637a", top="#a2b0c8", low="#363c4e", shine=1., wear=.8)); sp = [(math.cos(a * 9) * .047 * (1 - a), math.sin(a * 9) * .047 * (1 - a), -.24 * a) for a in np.linspace(.02, .93, 20)]; M.add(paint(loft(sp, [(.012 * (1 - .75 * a), .009 * (1 - .75 * a)) for a in np.linspace(0, 1, 20)], n=4, up=(0, 0, 1)), *ST[:1], top=ST[1], low=ST[2], shine=1., wear=1.)); M.finish(ao=.04)
    M = Model("dynamite", ink=.003)
    for i, (x, y) in enumerate(((0, .022), (-.020, -.012), (.020, -.012))): M.add(paint(tube((x, y, .075), (x, y, -.075), .0195, .0195, 10, .003), "#d8402f", top="#ff7d62", low="#8a1f18", wear=.3)); M.add(paint(tube((x, y, -.074), (x, y, -.080), .016, .013, 10), "#f3dcae", top="#fff2d6", ink=.001))
    [M.add(paint(put(loft([(math.cos(t) * .045, math.sin(t) * .042, 0) for t in np.linspace(0, 2 * math.pi, 9)[:-1]], (.0055, .010), n=4, closed=True, up=(0, 0, 1)), xf((0, -.001, z))), "#3a2f38", top="#6a5a66", wear=.3, ink=.0015)) for z in (-.035, .035)]; M.add(paint(loft([(0, .022, -.078), (.004, .030, -.098), (-.004, .046, -.112), (.004, .060, -.118)], .0045, n=5), "#d8b274", top="#f3d9a4", ink=.001)); M.finish(ao=.04)
    M = Model("magnet", ink=.004); RED = ("#e8403a", "#ff8a78", "#8e1c1e"); arc = [(math.cos(t) * .075, math.sin(t) * .075 + .02, 0) for t in np.linspace(0, math.pi, 8)]; M.add(paint(loft([(.075, -.055, 0)] + arc + [(-.075, -.055, 0)], [(.026, .026)] * 10, shape=[(-1, -.6), (-1, .6), (-.6, 1), (.6, 1), (1, .6), (1, -.6), (.6, -1), (-.6, -1)], up=(0, 0, 1)), RED[0], top=RED[1], low=RED[2], wear=.3, shine=.4)); [M.add(paint(box((.056, .045, .056), xf((s * .075, -.075, 0)), bev=.008), "#c8d0e0", top="#ffffff", low="#7a8498", shine=1., wear=.4)) for s in (-1, 1)]; M.finish(ao=.05)
    M = Model("springs", ink=.004); M.add(paint(loft([(math.cos(t) * .060, -.080 + t * .0072, math.sin(t) * .060) for t in np.linspace(0, 18.8, 26)], .0125, n=5), "#c8d0e0", top="#ffffff", low="#7a8498", shine=1., wear=.4)); [M.add(paint(box((.17, .030, .17), xf((0, y, 0)), bev=.012), "#ffb52e", top="#ffe08a", low="#a86a14", wear=.4)) for y in (-.095, .070)]; M.add(paint(chunk((.060, .030, .060), xf((0, .098, 0)), seed=3), "#ff9fa6", top="#ffc8cc", low="#d87a84")); M.finish(ao=.05)
    M = Model("clawset", ink=.004); M.add(paint(loft([(-.095, 0, 0), (-.05, .022, .0), (.05, .022, 0), (.095, 0, 0)], [(.045, .016)] * 4, shape=[(-1, -1), (-1, 1), (1, 1), (1, -1)], up=(0, 0, 1)), "#7a4a30", top="#b87a50", low="#43271a", wear=.4)); [M.add(paint(loft([(x, .02, -.03), (x, .055, -.085), (x, .030, -.150), (x, -.020, -.185)], [(.018, .018), (.017, .016), (.011, .011), (.003, .003)], n=6, up=(1, 0, 0)), "#c8d0e0", top="#ffffff", low="#7a8498", shine=1., wear=.5)) for x in (-.055, 0, .055)]; M.finish(ao=.05)
    M = Model("leaf", ink=.004); g = ("#58b03c", "#a4e06a", "#2f6e28")   # glider, one metre from hand to hand
    T_ = np.linspace(-.5, .5, 11); w = lambda x: .46 * math.sin(math.pi * (.10 + .86 * (x + .5))) ** .8; bm = bmesh.new(); rows = [[bm.verts.new((x, .17 * math.cos(math.pi * x) - .10 * (z ** 2) + .012 * math.sin(9 * x) * abs(z), z * w(x))) for z in (-1, -.62, -.28, 0, .28, .62, 1)] for x in T_]
    for a, b in zip(rows, rows[1:]): [bm.faces.new((a[i], a[i + 1], b[i + 1], b[i])) for i in range(6)]
    o = obj(bm); mod(o, "SOLIDIFY", thickness=.014, offset=0); M.add(paint(o, g[0], top=g[1], low=g[2], wear=.5, fn=lambda P, n, c: c * (1.28 if abs((abs(P[2]) * 1.1 - P[0]) * 7 % 1 - .5) < .07 else 1.)))
    M.add(paint(loft([(x, .17 * math.cos(math.pi * x) + .010, 0) for x in np.linspace(-.54, .5, 11)], [.010 + .009 * (1 - i / 10) for i in range(11)], n=6), "#c9e88a", top="#f2ffc4", low="#6f9c3c", wear=.3)); M.finish(ao=.10)
def all_gear(): hand(); picks(); bags(); gadgets()
