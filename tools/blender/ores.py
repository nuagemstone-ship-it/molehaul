"""Ore nodes and the loose pieces they drop. Clean chunky low-poly: flat colours, big facets, no veins, cracks or glow lines.
Large nodes: a tight cluster of crystals set in a small dark rock base. Small nodes (ore_x_s): just the ore, stuck in the wall."""
from kit import *
ROCK = dict(top="#6a6074", low="#211c28", wear=.22, var=.10, dirt=.3)
up = lambda o, y: put(o, Matrix.Translation((0, y, 0)))
def shard(h, r, seed, n=6, top=.62, sh=.66, slant=.20, foot=.86, m=None):
    """A fat blunt crystal: uneven sides, chamfered top. The hull keeps every facet flat and clean."""
    g = np.random.default_rng((91, seed)); a = np.arange(n) * 2 * math.pi / n + g.uniform(-.20, .20, n); q = r * g.uniform(.86, 1.12, n); t0 = g.uniform(0, 6.28); P = []
    for k, y, s in ((foot, 0., 0.), (1., sh, .10), (top, 1. - slant * .4, slant)): P += [(math.cos(t) * w * k, h * (y + s * math.cos(t - t0)), math.sin(t) * w * k) for t, w in zip(a, q)]
    o = hull(P); return put(o, m) if m else o
# where the pieces of a large node stand (x, z), which way they lean, how big they are: close together, all growing from one spot
BIG = [((.00, .00), (.05, -.03), 1.00), ((-.150, .045), (-.50, .15), .74), ((.155, .040), (.52, .14), .70), ((.030, .160), (.08, .62), .58), ((-.030, -.150), (-.12, -.58), .66)]
SMALL = [((.00, .00), (.06, .05), .74), ((-.115, .050), (-.60, .25), .54), ((.110, .055), (.62, .30), .50)]
def base(M, seed):
    g = np.random.default_rng((5, seed)); a0 = g.uniform(0, 6.28)
    for i in range(5):   # low blocks shoulder to shoulder around the crystals, rooted deep in the wall
        a = a0 + i * 1.257 + g.uniform(-.14, .14); s = g.uniform(.125, .155); o = chunk((s * 1.15, .115 + .03 * (i % 2), s), seed=seed * 10 + i, n=11, flat=.35)
        for v in o.data.vertices:
            if v.co.y < .0: v.co = V((v.co.x * .92, v.co.y - .30, v.co.z * .92))
        put(o, aim((math.cos(a) * .205, .010, math.sin(a) * .195), (math.cos(a) * .30, 1, math.sin(a) * .30), g.uniform(0, 6))); M.add(paint(o, "#443b4e", **ROCK, ink=.011))
def ore(name, big=True):
    M = Model(f"ore_{name}" + ("" if big else "_s"), ink=.012 if big else .010); make = KINDS[name][0]; i0 = list(KINDS).index(name)
    if big: base(M, i0 + 1)
    for i, ((x, z), (lx, lz), k) in enumerate(BIG if big else SMALL):
        o, kw = make(k, i + (0 if big else 7) + i0 * 20); put(o, aim((x, -.04, z), (lx, 1, lz), i * 1.1)); M.add(paint(o, **{**look(name, i), **kw}))
    return M.finish(ao=.14, ao_k=.42)
def look(name, i=0): c = KINDS[name][1]; c = c[min(i, len(c) - 1)] if isinstance(c[0], tuple) else c; return dict(col=c[0], top=c[1], low=c[2], wear=.22, var=.03, dirt=.25, glow=.07)
crystal = lambda h, r, **q: lambda k, s: (shard(h * (.25 + .75 * k), r * (.45 + .55 * k), s, **q), {})
def nugget(k, s): r = .185 * (.35 + .65 * k); return up(chunk((r * 1.12, r * .98, r * .94), seed=s + 100, n=12), r * .62), {}
def cube(k, s): r = .27 * (.35 + .65 * k); return up(put(box((r, r * 1.05, r * .92), bev=r * .14), xf((0, 0, 0), (.10 * (s % 3 - 1), .3 * s, .08))), r * .52), {}
def drop(k, s): r = .150 * (.40 + .60 * k); h = .44 * (.25 + .75 * k); return hull([(math.cos(t) * r * q, h * y, math.sin(t) * r * q) for q, y in ((.86, 0), (1.05, .30), (.92, .62), (.42, .97)) for t in np.arange(6) * math.pi / 3 + q]), {}
KINDS = dict(copper=(nugget, (("#e07a3e", "#ffae70", "#9c4422"), ("#e07a3e", "#ffae70", "#9c4422"), ("#4fb39c", "#96e0c8", "#256e64"), ("#e07a3e", "#ffae70", "#9c4422"))), iron=(cube, ("#7484a4", "#b9c8e4", "#404b66")), gold=(nugget, ("#f6bb20", "#ffe76a", "#b06c10")), amber=(drop, ("#ff9a26", "#ffc860", "#b85208")),
    frost=(crystal(.56, .135), ("#2fc0f2", "#9cecff", "#1672b4")), opal=(crystal(.46, .160, top=.74, sh=.74, slant=.16), ("#4fd05c", "#a8f593", "#1f8a48")), ruby=(crystal(.48, .155, n=5, top=.56, sh=.56), ("#ee3a34", "#ff8a78", "#941626")), star=(crystal(.58, .130, n=5, top=.50, sh=.70, slant=.26), ("#7c38e4", "#bd8cff", "#431a94")), moon=(crystal(.50, .150, top=.60, sh=.62, slant=.24), ("#efe6ff", "#ffffff", "#a493cf")))
def all_ores(): [ore(k, b) for b in (True, False) for k in KINDS]
RG = lambda n, r, h, prof, squash=1., a0=0.: [[(math.cos(t) * r * q, y * h, math.sin(t) * r * q * squash) for t in a0 + np.arange(n) * 2 * math.pi / n] for q, y in prof]
def loot():
    """What you carry. Every ore comes small, normal and big: one, two or three solid lumps grown together. 20-200 triangles."""
    def one(name, *parts, ink=.0060): M = Model("loot_" + name, ink=ink); M.add(*parts); M.finish(ao=.05, ao_k=.35)
    one("pebble", paint(chunk((.092, .070, .082), seed=3), "#b3a392", top="#d8cab8", low="#75685c", wear=.25)); one("smooth", paint(chunk((.105, .056, .080), seed=9, n=16), "#5f9aa6", top="#a8dce0", low="#33606e", wear=.25))
    one("geode", paint(chunk((.092, .070, .086), xf((0, -.014, 0)), seed=5, flat=1.), "#77687a", top="#a698a8", low="#463a48", wear=.25), *[paint(shard(h, r, i, n=5, m=aim((x, .025, z), (x * 7, 1, z * 7), i)), "#f07ab8", top="#ffc4e2", low="#9c3a80", glow=.07, wear=.2, ink=.004) for i, (x, z, h, r) in enumerate(((0, 0, .080, .031), (.038, .012, .058, .025), (-.030, .026, .056, .025), (-.012, -.036, .054, .024)))])
    AT = [((0, 0, 0), (0, 0, 0), 1.), ((.060, .020, .016), (.3, .9, -.5), .74), ((-.050, .030, .034), (.5, 2.1, .6), .82)]
    def sizes(name, make):
        for tag, cnt, k in (("_s", 1, .80), ("", 2, .92), ("_b", 3, 1.14)): one(name + tag, *[paint(put(make(i + cnt * 3), xf(tuple(np.array(AT[i][0]) * k), AT[i][1], AT[i][2] * k)), **look(name, 2 if name == "copper" and i == 1 else 0)) for i in range(cnt)])
    sizes("copper", lambda i: chunk((.078, .062, .066), seed=i + 200, n=12)); sizes("gold", lambda i: chunk((.086, .058, .062), seed=i + 220, n=13)); sizes("iron", lambda i: put(box((.104, .094, .092), bev=.014), xf((0, 0, 0), (.2, .4 + i, .1)))); sizes("amber", lambda i: up(rings(RG(7, .062, .130, ((.55, 0), (1., .28), (.94, .56), (.62, .86), (.26, 1.))), cap_lo=True), -.064))
    sizes("ruby", lambda i: up(rings(RG(6, .076, .116, ((.36, 0), (1., .50), (.90, .70), (.50, 1.)), .92), cap_lo=True), -.058)); two = lambda h, r, n, i, top, sh: up(rings(RG(n, r, h, ((top, 0), (1., 1 - sh), (1., sh), (top, 1.)), 1., i), cap_lo=True), -h / 2)
    sizes("frost", lambda i: two(.170, .043, 6, i, .50, .74)); sizes("opal", lambda i: two(.128, .056, 6, i, .76, .84)); sizes("star", lambda i: chunk((.052, .092, .048), seed=i + 260, n=14)); sizes("moon", lambda i: chunk((.062, .082, .056), seed=i + 240, n=13))
