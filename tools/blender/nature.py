"""Mushrooms, crystals, plants, ropes, lanterns and the odds and ends of the caves."""
from kit import *
R7 = lambda r, y, x=0., z=0., n=7, a0=0.: [(math.cos(t) * r + x, y, math.sin(t) * r + z) for t in a0 + np.arange(n) * 2 * math.pi / n]
def shrooms():
    """Smooth shading (tint=1 tells the shader to skip the tone steps), colour runs from the middle of the cap to its rim, and the gills light the stem softly."""
    ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(min(1., max(0., (x - a) / (b - a))))
    for k, (tall, wide, mid, rim, gill) in enumerate(((1., 1., "#4fdcc0", "#1fa596", "#a4ffea"), (.82, 1.2, "#74a4fa", "#4a78e6", "#b4d6ff"), (1.15, .8, "#b48cf8", "#8456e0", "#e0c8ff"))):
        M = Model(f"shroom_{k}", ink=.0065); y = .70 * tall; n = 14; S = dict(flat=False, tint=1., wear=0, var=0, dirt=.15)
        M.add(paint(rings([R7(.185, -.25, n=9), R7(.150, .02, n=9), R7(.108, .24 * tall, .015, n=9), R7(.092, .48 * tall, .03, n=9), R7(.096, .66 * tall, .045, n=9), R7(.130, y + .05, .05, n=9)]), "#ded9c4", fn=lambda p, nn, c: (mix(mix("#a79f8c", "#f0ead6", ss(-.05, .30 * tall, p[1])), gill, .55 * ss(.40 * tall, y, p[1])), .05 + .16 * ss(.42 * tall, y, p[1])), **S))
        M.add(paint(rings([R7(.098, .545 * tall, .036, n=9), R7(.180, .468 * tall, .034, n=9), R7(.165, .492 * tall, .034, n=9), R7(.095, .575 * tall, .036, n=9)], cap_hi=False), "#e6dfc8", top="#f6f0dc", low="#b8b09a", ink=.005, glow=.05, **S))
        C = lambda r, h: R7(r * wide, y + h, .05, 0, n); cap = lambda p, nn, c: (lambda q: (mix(mix(mid, rim, ss(.05, .72, q)), gill, .62 * ss(.80, 1.0, q)), .30 + .14 * ss(.80, 1., q)))(math.hypot(p[0] - .05, p[2]) / (.54 * wide))
        M.add(paint(rings([C(.43, -.014), C(.515, .008), C(.540, .055), C(.505, .125), C(.415, .200), C(.280, .262), C(.130, .296), C(.040, .304)]), mid, fn=cap, **S))
        o = rings([C(.10, .040), C(.24, .022), C(.43, -.014)], cap_hi=False); M.add(paint(o, gill, fn=lambda p, nn, c: (lambda q: (mix(mix(rim, gill, .35), gill, ss(.25, .80, q)), .10 + .34 * ss(.25, .85, q)))(math.hypot(p[0] - .05, p[2]) / (.43 * wide)), **{**S, "dirt": 0}, ink=0))
        if sum(q.normal.y for q in o.data.polygons) > 0: o.data.flip_normals()
        for i, (a, r) in enumerate(((.3, .20), (1.5, .34), (2.7, .22), (3.7, .37), (4.6, .25), (5.6, .36), (0, 0))): h = .302 - .86 * r * r; M.add(paint(put(ball(None, 9, 5), aim((.05 + math.cos(a) * r * wide, y + h, math.sin(a) * r * wide), (math.cos(a) * r * 1.7, 1, math.sin(a) * r * 1.7), 0, (.052 if i % 2 else .040, .012, .050 if i % 2 else .038))), "#fffbe6", top="#ffffff", low="#f2ecd0", glow=.30, ink=0, **S))
        M.finish(ao=.22, ao_k=.28)
def suns():
    """The big crystals in the roof that light the camp and the lake. They hang down, rooted deep in the rock."""
    for name, c0, c1 in (("sun_gold", "#ff9a24", "#fff0a8"), ("sun_frost", "#2f9ae6", "#dcf8ff")):
        M = Model(name, ink=.020)
        for i, (x, z, lx, lz, h, r) in enumerate(((0, 0, .04, .02, 2.9, .44), (.52, .10, .42, .10, 2.0, .30), (-.46, .24, -.40, .20, 2.2, .32), (.10, -.52, .08, -.46, 1.8, .29), (-.14, .58, -.12, .56, 1.6, .27), (-.60, -.36, -.62, -.36, 1.4, .24), (.66, -.40, .66, -.40, 1.3, .22))): H = h; M.add(paint(prism(h, r, aim((x, .60, z), (lx, -1, lz), i), n=6, top=.46, shoulder=.80, foot=.95, seed=i + 3, slant=.2), c0, shine=.6, wear=.3, fn=lambda p, nn, c, H=H: (mix(c0, c1, float(np.clip(-p[1] / 1.7, 0, 1))), .50 + .35 * float(np.clip(-p[1] / 1.7, 0, 1)))))
        for i in range(7): a = i * .898; M.add(paint(chunk((.42, .30, .40), xf((math.cos(a) * .95, .16, math.sin(a) * .95), (0, a, 0)), seed=i + 70, n=11), "#6a5560", top="#8a7480", low="#4a3a46", wear=.25))
        M.finish(ao=.4, ao_k=.3)
def crystals():
    for name, c0, c1, n, topk in (("frost", "#2f78c8", "#dcf6ff", 6, .46), ("opal", "#2aa886", "#c0ffe4", 6, .72), ("star", "#cf3a98", "#ffd6f0", 5, .44), ("violet", "#6a3fd0", "#dccaff", 6, .50)):
        M = Model("crys_" + name, ink=.016); M.g = np.random.default_rng(len(name))
        for i, (x, z, lx, lz, h, r) in enumerate(((0, 0, .06, .02, 1.42, .185), (.22, .05, .55, .10, .92, .125), (-.19, .11, -.52, .28, 1.02, .135), (.03, -.21, .08, -.62, .80, .120), (-.04, .24, -.10, .85, .66, .110), (-.24, -.13, -.80, -.45, .62, .100))):
            kk = lambda P, nn, c, h=h: (mix(c0, c1, float(np.clip((P[1] + .1) / 1.1, 0, 1))), .22 + .30 * float(np.clip((P[1] + .1) / 1.1, 0, 1))); M.add(paint(prism(h, r, aim((x, -.30, z), (lx, 1, lz), i), n=n, top=topk, shoulder=.80, foot=.90, seed=i + 3, slant=.20), c0, shine=1., wear=.4, fn=kk))
        M.finish(ao=.25, ao_k=.45)
def plants():
    sw = lambda H: (lambda p: float(np.clip(p[1] / H, 0, 1)) ** 1.5 * .05); g = np.random.default_rng(3); M = Model("plant_0", ink=0)   # grass
    for i in range(8): a = i * 2.4; l = (.30, .21, .26)[i % 3]; d = V((math.cos(a), 0, math.sin(a))); s = V((-d.z, 0, d.x)); b = d * .035 * (i % 3); w = .020; P = lambda c, k: [tuple(c + s * w * k), tuple(c - s * w * k), tuple(c + d * w * k * .8)]; M.add(paint(rings([P(b - V((0, .04, 0)), 1), P(b + d * .035 + V((0, l * .55, 0)), .85), [tuple(b + d * .105 + V((0, l, 0)))]]), ("#6fae3e", "#8cc650", "#5c9a3a")[i % 3], top="#c2e87a", low="#3f7034", glow=.04, wear=.1, sway=sw(.3)))
    M.finish(ao=.1, ao_k=.4); M = Model("plant_1", ink=.0026)   # fern
    for i in range(5):
        a = i * 2 * math.pi / 5 + .3; d = V((math.cos(a), 0, math.sin(a))); L = (.34, .28, .31, .26, .33)[i]; pth = [d * (.02 + L * t) + V((0, L * (1.15 * t - .95 * t * t) * 1.25 - .02, 0)) for t in (0, .28, .58, .84, 1.)]; M.add(paint(loft([tuple(p) for p in pth], [(.010, .010), (.040, .010), (.052, .010), (.034, .008), (.004, .004)], shape=[(-1, 0), (0, 1), (1, 0), (0, -.6)], up=(0, 1, 0)), ("#3f9a5c", "#52b06a")[i % 2], top="#a0e69a", low="#1f6048", glow=.05, wear=.35, sway=sw(.4)))
    M.finish(ao=.1, ao_k=.4); M = Model("plant_2", ink=.0026)   # bellflowers
    for i, (x, z, h, c) in enumerate(((0, 0, .30, "#ff9ad8"), (.07, .03, .21, "#ffb86a"), (-.05, .05, .24, "#ff9ad8"))):
        top = V((x * 1.7 + .02, h, z * 1.7)); M.add(paint(tube((x * .5, -.03, z * .5), tuple(top), .010, .007, 4), "#5aa056", top="#a6dc86", ink=0, sway=sw(.3))); q = lambda r, y: R7(r, y, top.x, top.z, 5); M.add(paint(rings([q(.012, h + .022), q(.036, h + .004), q(.046, h - .040), q(.034, h - .036)]), c, top="#fff0dc", low=c, glow=.75, wear=.2, sway=sw(.3)))
    for i in range(3): a = i * 2.1 + .5; d = V((math.cos(a), 0, math.sin(a))); M.add(paint(loft([tuple(d * .01), tuple(d * .07 + V((0, .045, 0))), tuple(d * .14 + V((0, .020, 0)))], [(.010, .006), (.032, .008), (.003, .003)], shape=[(-1, 0), (0, 1), (1, 0), (0, -.6)], up=(0, 1, 0)), "#4aa060", top="#a0e69a", low="#1f6048", wear=.3))
    M.finish(ao=.1, ao_k=.4); M = Model("plant_3", ink=.007)   # loose rocks, coloured like the cave they lie in
    for i, (x, z, s) in enumerate(((0, 0, .15), (.19, .07, .10), (-.12, .15, .085), (.08, -.15, .070))): M.add(paint(chunk((s, s * .74, s * .92), xf((x, s * .22, z), (0, i * 1.3, .1)), seed=i + 40, n=11), "#e8e2de", top="#ffffff", low="#b4aeb0", wear=.2, tint=1.))
    M.finish(ao=.1, ao_k=.5)
def leaf(M, at, d, L, w, col, up=(0, 1, 0), bend=.25, **kw):
    d = V(d).normalized(); u = V(up); M.add(paint(loft([tuple(V(at) + d * L * t - u * bend * L * t * t) for t in (0, .30, .68, 1.)], [(w * .16, w * .12), (w, w * .20), (w * .74, w * .16), (w * .06, w * .05)], shape=[(-1, 0), (0, 1), (1, 0), (0, -.7)], up=up), col[0], top=col[1], low=col[2], wear=.35, **kw))
LF = (("#4c9a44", "#9ade70", "#2a6236"), ("#5fae48", "#b0ea7c", "#33703a"))
def ropes():
    ROPE = dict(top="#f2d8a4", low="#8a6638", wear=.4, var=.08); M = Model("rope", ink=.0034); star = [(math.cos(t) * (1. if i % 2 == 0 else .74), math.sin(t) * (1. if i % 2 == 0 else .74)) for i, t in enumerate(np.arange(6) * math.pi / 3)]
    M.add(paint(loft([(0, y, 0) for y in np.linspace(0, -1, 9)], .033, shape=star, caps=False, up=(0, 0, 1), twist=math.pi * 2), "#c9a062", **ROPE)); M.add(paint(chunk((.056, .044, .056), xf((0, -.5, 0)), seed=2, n=12), "#b98c50", **ROPE)); M.finish(ao=.05, ao_k=.4)
    M = Model("rope_top", ink=.008); [M.add(paint(tube((-.20 * math.cos(a), -.18 + .03 * s, -.20 * math.sin(a)), (.20 * math.cos(a), -.30 - .03 * s, .20 * math.sin(a)), .040, .032, 6), "#7c4f30", top="#b9844f", low="#4a2c1a", wear=.5)) for a, s in ((.3, 1), (1.9, -1))]
    for y in (-.21, -.26, -.31): M.add(paint(loft([(math.cos(t) * .062, y + .006 * math.sin(t + y * 40), math.sin(t) * .062) for t in np.arange(7) * 2 * math.pi / 7], .021, n=5, closed=True), "#c9a062", **ROPE))
    M.finish(ao=.08); M = Model("rope_end", ink=.0034); M.add(paint(chunk((.052, .040, .052), xf((0, -.01, 0)), seed=4, n=12), "#b98c50", **ROPE)); [M.add(paint(tube((math.cos(a) * .018, -.03, math.sin(a) * .018), (math.cos(a) * .046, -.15, math.sin(a) * .046), .017, .010, 4), "#d8b47a", **ROPE)) for a in np.arange(5) * 1.257]; M.finish(ao=.05)
    M = Model("vine", ink=.0036); M.add(paint(loft([(0, 0, 0), (.030, -.27, .012), (-.020, -.55, .022), (.012, -.80, -.016), (0, -1., 0)], [.034, .038, .034, .037, .034], n=5, caps=False, up=(0, 0, 1)), "#4a7a3c", top="#8cc060", low="#2c5030", wear=.35))
    for i in range(5): a = 2.4 * i; leaf(M, (math.cos(a) * .025, -.10 - .19 * i, math.sin(a) * .025), (math.cos(a), -.10, math.sin(a)), .17 + .03 * (i % 2), .058, LF[i % 2], bend=.55, glow=.05, ink=.005)
    M.finish(ao=.08, ao_k=.4); M = Model("vine_top", ink=.007); M.add(paint(chunk((.12, .09, .12), xf((0, -.24, 0)), seed=1, n=12), "#4a7a3c", top="#7cae58", low="#2c5030", wear=.3)); [leaf(M, (math.cos(a) * .05, -.27, math.sin(a) * .05), (math.cos(a), -.18 - .1 * (i % 2), math.sin(a)), .26 + .05 * (i % 2), .085, LF[i % 2], bend=.45, glow=.05) for i, a in enumerate(np.arange(7) * .898)]; M.finish(ao=.1, ao_k=.4)
    M = Model("vine_end", ink=.006); M.add(paint(rings([R7(.030, .02, n=6), R7(.056, -.045, n=6), R7(.050, -.10, n=6), R7(.016, -.15, n=6)]), "#ffd65e", top="#fff4b8", low="#ff9a4a", glow=1.05, wear=.2)); [leaf(M, (math.cos(a) * .02, .015, math.sin(a) * .02), (math.cos(a), -.5, math.sin(a)), .13, .040, LF[i % 2], bend=.5) for i, a in enumerate(np.arange(4) * 1.57)]; M.finish(ao=.05, ao_k=.3)
IRON, WOOD, DARK, BRASS = ("#5a5668", "#9a96b0", "#343040"), ("#a06a3c", "#d8a068", "#6a4022"), ("#6e4528", "#a4744a", "#40261a"), ("#e0a040", "#ffe09a", "#8e5a1c")
def P(M, o, c, **kw): M.add(paint(o, c[0], top=c[1], low=c[2], **{**dict(wear=.4), **kw})); return o
def lantern():
    M = Model("lantern", ink=.009); P(M, box((.17, .32, .12), xf((0, -.01, .0)), bev=.02), DARK); P(M, box((.080, .080, .46), xf((0, .06, .22), (-.07, 0, 0)), bev=.014), WOOD); P(M, box((.070, .24, .070), xf((0, -.05, .14), (.80, 0, 0)), bev=.012), DARK); P(M, tube((0, .05, .40), (0, -.09, .40), .013, .013, 5), IRON, ink=.005)
    hx = lambda r, y: [(math.cos(t) * r, y, .40 + math.sin(t) * r) for t in np.arange(6) * math.pi / 3]; P(M, rings([hx(.135, -.185), hx(.150, -.165), hx(.060, -.085), hx(.030, -.070)], cap_lo=True), IRON, shine=.8); P(M, rings([hx(.100, -.455), hx(.120, -.440), hx(.120, -.405), hx(.095, -.395)], cap_lo=True), IRON, shine=.8)
    M.add(paint(rings([hx(.080, -.40), hx(.104, -.34), hx(.100, -.24), hx(.080, -.18)]), "#ffbf5a", top="#fff0b0", low="#ff9a3a", glow=1.5, ink=0, wear=0, dirt=0, fn=lambda p, n, c: (mix("#ff9a3a", "#fff2b8", float(np.clip(1 - abs(p[1] + .30) / .10, 0, 1))), 1.35)))
    [P(M, tube((math.cos(a) * .112, -.40, .40 + math.sin(a) * .112), (math.cos(a) * .112, -.17, .40 + math.sin(a) * .112), .0105, .0105, 4), IRON, ink=.004) for a in np.arange(3) * 2.094 + .52]; M.finish(ao=.1, ao_k=.4)
def extras():
    M = Model("icicles", ink=.012)   # hang from the roof of Frost Hollow
    for i, (x, z, h, r) in enumerate(((0, 0, 1.30, .15), (.20, .06, .80, .105), (-.18, .10, .95, .115), (.05, -.20, .62, .095), (-.12, -.15, .50, .085))): q = lambda k, y: [(math.cos(t) * r * k + x, y, math.sin(t) * r * k + z) for t in np.arange(6) * math.pi / 3 + i]; M.add(paint(rings([q(1.15, .20), q(1., -.10 * h), q(.62, -.62 * h), q(.20, -h)]), "#8fd0f4", top="#e8fbff", low="#d8f6ff", shine=1., glow=.22, wear=.4))
    M.finish(ao=.2, ao_k=.4); M = Model("basalt", ink=.014); g = np.random.default_rng(4)   # six-sided columns of the Ember Forge
    for i, (x, z, h) in enumerate(((0, 0, 1.10), (.30, .02, .74), (-.29, .06, .86), (.14, .27, .52), (-.15, .29, .40), (.13, -.27, .92), (-.17, -.26, .62))): q = lambda k, y: [(math.cos(t) * .172 * k + x, y, math.sin(t) * .172 * k + z) for t in np.arange(6) * math.pi / 3 + .52]; M.add(paint(rings([q(1., -.35), q(1., h - .03), q(.86, h)]), "#5a4654", top="#a08898", low="#c8482c", wear=.4, var=.12, fn=lambda p, n, c: (mix(c, "#ff7a2c", float(np.clip(.22 - p[1], 0, .4)) * 1.9), float(np.clip(.22 - p[1], 0, .5)) * 1.0)))
    M.finish(ao=.25, ao_k=.5); M = Model("fish", ink=.006); o = loft([(0, 0, .15), (0, .004, .09), (0, .006, .0), (0, .002, -.09), (0, 0, -.13)], [(.010, .014), (.034, .046), (.040, .058), (.020, .030), (.007, .012)], n=6, up=(0, 1, 0)); M.add(paint(o, "#ff9a4c", top="#ffd07a", low="#fff0dc", glow=.12, wear=.3, shine=.4))
    bm = bmesh.new(); vs = [bm.verts.new(p) for p in ((0, 0, -.11), (0, .066, -.21), (0, .012, -.175), (0, -.056, -.205))]; bm.faces.new(vs); o = obj(bm); mod(o, "SOLIDIFY", thickness=.010, offset=0); M.add(paint(o, "#ff7a3c", top="#ffc06a", glow=.12, wear=.3)); [M.add(paint(ball(xf((s * .030, .014, .085), scale=.010), 5, 4), "#1a1018", ink=0, shine=1.)) for s in (-1, 1)]; M.finish(ao=.03, ao_k=.3)
def all_nature(): shrooms(); suns(); crystals(); plants(); ropes(); lantern(); extras()
