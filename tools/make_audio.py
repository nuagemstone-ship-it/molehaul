"""Mixes the game's sounds from real recordings by Kenney (kenney.nl, public domain / CC0), layered so every hit has a body,
a texture and a tail, with several takes each so nothing sounds like a machine gun. Water, wind and fire are built from noise and bubbles.
    python tools/make_audio.py <folder with the Kenney packs>      (needs numpy, scipy, ffmpeg)"""
import numpy as np, subprocess, sys, os, glob, wave
from scipy.signal import butter, sosfilt, fftconvolve, resample
SR = 44100; ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); OUT = ROOT + "/audio"; SRC = sys.argv[1] if len(sys.argv) > 1 else "/tmp/snd"
rng = np.random.default_rng(12); os.makedirs(OUT, exist_ok=True); [os.remove(f) for f in glob.glob(OUT + "/*.wav")]
FILES = {os.path.splitext(os.path.basename(p))[0]: p for e in ("ogg", "wav") for p in glob.glob(f"{SRC}/**/*.{e}", recursive=True)}; CACHE = {}
def rec(n):   # one recording, mono, trimmed, peak 1
    if n not in CACHE:
        a = np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", FILES[n], "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True).stdout, "<f4").astype(float); a = a / max(1e-9, np.abs(a).max()); i = np.flatnonzero(np.abs(a) > .012); CACHE[n] = a[max(0, i[0] - 40):i[-1] + 400] if len(i) else a
    return CACHE[n]
def lp(a, f, o=2): return sosfilt(butter(o, f, "low", fs=SR, output="sos"), a)
def hp(a, f, o=2): return sosfilt(butter(o, f, "high", fs=SR, output="sos"), a)
def bp(a, lo, hi, o=2): return sosfilt(butter(o, (lo, hi), "band", fs=SR, output="sos"), a)
def pit(a, k): n = max(8, int(len(a) / k)); return np.interp(np.linspace(0, len(a) - 1, n), np.arange(len(a)), a)   # k > 1 = higher
def env(a, att=.001, rel=.05, hold=None):
    n = len(a) if hold is None else min(len(a), int(hold * SR)); a = a[:n].copy(); k = int(att * SR) + 1; a[:k] *= np.linspace(0, 1, k); r = min(n, int(rel * SR)); a[-r:] *= np.linspace(1, 0, r) ** 1.5; return a
def dec(a, t): return a * np.exp(-np.arange(len(a)) / (t * SR))
def mix(*L):   # (sound, volume, start in seconds)
    n = max(int(s * SR) + len(a) for a, v, s in L); o = np.zeros(n)
    for a, v, s in L: i = int(s * SR); o[i:i + len(a)] += a * v
    return o
def warm(a, drive=1.6): return np.tanh(a / max(1e-9, np.abs(a).max()) * drive) / np.tanh(drive)   # soft glue, no harsh peaks
def room(a, secs=.35, wet=.12, dark=3200): t = np.arange(int(secs * SR)); ir = rng.normal(size=len(t)) * np.exp(-t / (secs * .28 * SR)); ir = lp(ir, dark); ir /= np.sqrt((ir ** 2).sum()); w = fftconvolve(a, ir); o = np.zeros(len(w)); o[:len(a)] += a; return o + w * wet
def tame(a, loud=.21):
    """Nothing may hurt your ears: too much hiss gets rolled off, clicks are rounded, and everything ends up equally loud."""
    F = np.abs(np.fft.rfft(a)) ** 2; fr = np.fft.rfftfreq(len(a), 1 / SR); hf = F[fr > 5200].sum() / F.sum()
    if hf > .10: k = min(1., (hf - .10) / .35); a = a * (1 - k) + lp(a, 4600, 1) * k
    a = lp(a, 10500, 2); w = int(.030 * SR); e = np.sqrt(np.convolve(a * a, np.ones(w) / w, "same").max()) if len(a) > w else np.sqrt((a * a).mean()); a = a / max(e, 1e-9) * loud; return .86 * np.tanh(a / .86)
def save(n, a, peak=None, tail=.02):
    a = tame(np.asarray(a, float)); peak = min(.86, np.abs(a).max()) if peak is None else peak; a = a - a.mean() if len(a) > SR else a; i = np.flatnonzero(np.abs(a) > .004 * np.abs(a).max()); a = a[:i[-1] + 200]; a = env(a, .0008, min(tail, len(a) / SR * .3)); a = a / np.abs(a).max() * peak
    with wave.open(f"{OUT}/{n}.wav", "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((a * 32767).astype("<i2").tobytes())
def takes(n, k, fn, **kw): [save(f"{n}_{i}", fn(i), **kw) for i in range(k)]
R = lambda f, i, k=5, z=3: rec(f"{f}_{i % k:0{z}d}"); r = lambda a, b: rng.uniform(a, b)
# ---- mining: a heavy knock underneath, the material on top, grit falling after it ----
def grit(n=7, spread=.28, lo=1.2, hi=2.1, src="impactMining"): return mix(*[(dec(hp(pit(R(src, rng.integers(5)), r(lo, hi)), 700), .03), r(.10, .34) * (1 - j / n * .6), .03 + spread * (j / n) ** 1.3 + r(0, .02)) for j in range(n)])
thump = lambda i, k=.62: dec(lp(pit(R("impactPunch_heavy", i), k), 420), .09)
takes("hit_rock", 4, lambda i: warm(mix((R("impactMining", i), 1., 0), (thump(i), .75, 0), (grit(5), .55, .01)), 1.7)); takes("hit_low", 3, lambda i: mix((thump(i, .5), 1., 0), (lp(R("impactSoft_heavy", i), 900), .5, 0)))
takes("hit_metal", 4, lambda i: warm(mix((R("impactMining", i + 1), .9, 0), (dec(R("impactMetal_medium", i), .16), .55, .002), (dec(pit(R("impactBell_heavy", i), 1.9), .10), .13, .002), (thump(i), .6, 0), (grit(4), .4, .02)), 1.6))
takes("hit_glass", 4, lambda i: warm(mix((R("impactMining", i + 2), .7, 0), (dec(R("impactGlass_medium", i), .20), .62, .001), (dec(pit(R("impactGlass_light", i), 1.25), .16), .38, .014), (thump(i), .6, 0)), 1.5))
takes("hit_wood", 4, lambda i: warm(mix((R("impactPlank_medium", i), .9, 0), (R("impactSoft_medium", i), .6, 0), (R("impactMining", i), .35, .002), (thump(i), .5, 0)), 1.5))
takes("break_rock", 3, lambda i: room(warm(mix((R("impactMining", i), 1., 0), (R("impactMining", i + 2), .7, .035), (lp(R("impactSoft_heavy", i), 1500), .9, 0), (thump(i, .42), 1., 0), (grit(16, .62, .8, 1.7), .85, .03), (grit(9, .7, .7, 1.2, "footstep_concrete"), .5, .06)), 2.0), .4, .10))
takes("break_glass", 3, lambda i: room(warm(mix((R("impactGlass_heavy", i), 1., 0), (dec(R("impactGlass_medium", i + 1), .22), .6, .03), *[(dec(pit(R("impactGlass_light", rng.integers(5)), r(1.0, 1.9)), .09), r(.14, .36), .05 + .5 * (j / 11) ** 1.2) for j in range(11)]), 1.6), .5, .14, 6000))
takes("grow", 3, lambda i: mix((grit(12, .30, .8, 1.5, "footstep_concrete"), .8, 0), (dec(pit(R("impactSoft_medium", i), 1.3), .06), 1., .16), (dec(pit(R("impactWood_light", i), 1.2), .06), .45, .17)))
takes("pop", 3, lambda i: mix((dec(pit(R("impactSoft_medium", i), 1.7), .05), 1., 0), (dec(pit(R("impactWood_light", i), 1.35), .05), .5, 0)))
takes("tink", 4, lambda i: warm(mix((dec(pit(R("impactMining", i), 1.25), .07), .9, 0), (dec(pit(R("impactMetal_light", i), 1.15), .06), .40, 0), (grit(4, .2), .35, .02)), 1.3)); takes("too_hard", 3, lambda i: warm(mix((dec(R("impactMetal_heavy", i), .28), .8, 0), (dec(pit(R("impactBell_heavy", i), 1.45), .22), .28, 0), (R("impactMining", i), .5, 0)), 1.4))
# ---- hands and feet ----
def step(src, lo, i, v=.8): return mix((lp(R("impactSoft_medium", i), 1100), v, 0), (R(src, i), lo, 0), (thump(i, .8), .25, 0))
takes("step_rock", 5, lambda i: step("footstep_concrete", .75, i)); takes("step_grass", 5, lambda i: step("footstep_grass", .9, i, .55)); takes("step_soil", 5, lambda i: step("footstep_carpet", .7, i)); takes("step_snow", 5, lambda i: step("footstep_snow", 1., i, .5)); takes("step_wood", 5, lambda i: step("footstep_wood", .85, i, .5))
takes("grab", 4, lambda i: mix((dec(pit(R("footstep_concrete", i), 1.3), .07), .8, 0), (lp(R("impactSoft_medium", i), 1800), .7, 0), (hp(rec(f"cloth{i % 4 + 1}")[:int(.16 * SR)], 500), .25, .01))); takes("clap", 3, lambda i: warm(mix((R("impactPunch_medium", i), .8, 0), (hp(R("impactSoft_medium", i), 600), .7, 0), (dec(pit(R("impactPlank_medium", i), 1.6), .03), .5, 0)), 1.6))
# ---- things you carry ----
takes("pocket", 4, lambda i: mix((env(rec(f"cloth{i % 4 + 1}"), .004, .08, .22), .55, 0), (lp(R("impactSoft_medium", i), 1500), .9, .03), (dec(pit(rec(f"die-throw-{i % 4 + 1}"), .85), .06), .45, .05), (rec(f"handleSmallLeather{'2' if i % 2 else ''}")[:int(.25 * SR)], .30, .02))) if "handleSmallLeather" in FILES else None
takes("clack", 5, lambda i: mix((dec(pit(R("impactMining", i), 1.45), .045), .7, 0), (dec(pit(rec(f"die-throw-{i % 4 + 1}"), r(.7, .9)), .07), .6, .002))); takes("grab_stone", 3, lambda i: mix((dec(pit(R("impactMining", i), 1.2), .05), .5, 0), (lp(R("impactSoft_medium", i), 2200), .8, 0)))
LE = [n for n in ("handleSmallLeather", "handleSmallLeather2", "dropLeather", "beltHandle1", "beltHandle2", "clothBelt", "clothBelt2") if n in FILES]; takes("leather", 4, lambda i: mix((env(rec(LE[i % len(LE)]), .002, .1, .5), .9, 0), (env(rec(f"cloth{i % 4 + 1}"), .004, .1, .35), .4, .02)))
takes("tool_out", 3, lambda i: mix((env(rec(f"drawKnife{i + 1}"), .002, .12, .42), .55, 0), (rec("beltHandle1" if "beltHandle1" in FILES else LE[0]), .5, 0), (R("impactWood_light", i), .5, .10))); takes("tool_away", 3, lambda i: mix((R("impactWood_light", i + 1), .6, 0), (rec("metalLatch"), .35, .05), (env(rec(LE[-1]), .002, .1, .3), .5, .01))); takes("tool_grab", 3, lambda i: mix((R("impactWood_medium", i), .8, 0), (lp(R("impactSoft_medium", i), 2000), .6, 0)))
takes("thud_soft", 3, lambda i: mix((lp(R("impactSoft_heavy", i), 1400), 1., 0), (env(rec(f"cloth{i + 1}"), .002, .1, .3), .35, .01))); takes("thud_metal", 4, lambda i: mix((R("impactPlank_medium", i), .8, 0), (dec(R("impactMetal_medium", i), .12), .42, .003), (dec(R("impactMining", i), .05), .3, 0)))
# ---- money, buttons, praise: wood blocks, coins and plucked strings, no beeps ----
chip = lambda i: rec(["chip-lay-1", "chip-lay-2", "chip-lay-3", "chips-collide-1", "chips-collide-2"][i % 5]); coins = lambda i: rec("handleCoins" if i % 2 == 0 else "handleCoins2")
takes("sell", 4, lambda i: warm(mix((chip(i), .9, 0), (dec(pit(R("impactGlass_light", i), .92), .10), .22, 0), (dec(pit(R("impactWood_light", i), 1.5), .05), .45, 0)), 1.2)); takes("coin", 3, lambda i: lp(env(coins(i), .001, .15, .6), 5200)); takes("coin_drop", 4, lambda i: lp(mix((chip(i + 1), 1., 0), (dec(pit(R("impactMetal_light", i), 1.3), .05), .2, 0)), 4800))
wood = lambda semis, i=0: dec(pit(R("impactWood_light", i), 2 ** (semis / 12)), .13); note = lambda semis: mix((wood(semis), .8, 0), (dec(pit(R("impactGlass_light", 1), .7 * 2 ** (semis / 12)), .14), .20, 0))
save("no", mix((dec(pit(R("impactWood_medium", 0), .80), .07), 1., 0), (dec(pit(R("impactWood_medium", 1), .68), .09), 1., .13))); takes("click", 3, lambda i: mix((rec(f"switch{[2, 7, 12][i]}") if f"switch{[2, 7, 12][i]}" in FILES else rec("metalClick"), .7, 0), (dec(pit(R("impactPlank_medium", i), 1.3), .04), .7, 0), (dec(lp(R("impactSoft_medium", i), 1500), .05), .6, 0)))
save("ok", mix((note(7), 1., 0), (note(12), 1., .085))); save("done", mix((note(5), 1., 0), (note(9), 1., .085), (note(12), 1., .17), (note(17), 1.1, .26)))
buy = mix((rec("chips-stack-1"), .8, 0), (coins(0)[:int(.7 * SR)], .55, .08), (note(5), .8, .05), (note(9), .8, .14), (note(12), .9, .23), (dec(rec("doorClose_1") if "doorClose_1" in FILES else R("impactPlank_medium", 2), .2), .5, 0)); save("buy", room(buy, .4, .10))
J = sorted(n for n in FILES if n.startswith("jingles_PIZZI")); S_ = sorted(n for n in FILES if n.startswith("jingles_STEEL")); pick = lambda L, a, b: sorted(L, key=lambda n: abs(len(rec(n)) / SR - (a + b) / 2))[0]
save("levelup", room(mix((rec(pick(S_, 1.4, 2.2)), .9, .02), (rec(pick(J, 1.2, 2.0)), .5, .02), (coins(1)[:int(.8 * SR)], .35, .1), (rec("chips-stack-3"), .4, .0)), .6, .12), tail=.2); save("fanfare", room(rec(pick(J, 1.8, 2.8)), .5, .12), tail=.2)
takes("bell", 2, lambda i: room(mix((pit(R("impactBell_heavy", i), .72), .9, 0), (dec(R("impactMetal_heavy", i), .1), .2, 0)), .9, .2, 5000), tail=.3)
# ---- moles: creaky doors sped up make very good moles ----
squeak = lambda i, k, d: env(bp(pit(rec(f"creak{i % 3 + 1}"), k), 500, 5200), .01, .06, d); takes("mole_hi", 3, lambda i: mix((squeak(i, 2.7 + .2 * i, .16), .9, 0), (squeak(i + 1, 3.3, .20), 1., .19))); takes("mole_happy", 3, lambda i: mix(*[(squeak(i + j, 2.8 + .32 * j, .13), .9, .13 * j) for j in range(4)]))
# ---- gadgets ----
noise = lambda s: rng.normal(size=int(s * SR)); sweep = lambda a, f0, f1, q=.5: sum(bp(a, f0 * (f1 / f0) ** (j / 7) * (1 - q * .4), f0 * (f1 / f0) ** (j / 7) * (1 + q * .5)) * np.exp(-((np.linspace(0, 1, len(a)) - j / 7) / .11) ** 2) for j in range(8))
takes("whoosh", 3, lambda i: sweep(noise(.42), 380 + 80 * i, 1500, .8) * np.sin(np.linspace(0, np.pi, int(.42 * SR))) ** 2); boom_n = lp(noise(1.7), 240) * np.exp(-np.linspace(0, 1.7, int(1.7 * SR)) / .34)
save("boom", room(warm(mix((pit(R("impactPunch_heavy", 0), .32), 1., 0), (boom_n / np.abs(boom_n).max(), 1.1, .0), (pit(R("impactSoft_heavy", 1), .5), .9, .01), (bp(noise(.5), 300, 3000) * np.exp(-np.linspace(0, .5, int(.5 * SR)) / .07) * .3, .8, 0), (grit(26, 1.3, .6, 1.4), .8, .12), (R("impactMining", 3), .7, .03)), 2.6), 1.2, .22, 1800), tail=.5)
fz = hp(noise(3.3), 2600) * (.35 + .25 * np.repeat(rng.uniform(0, 1, 331), int(3.3 * SR) // 331 + 1)[:int(3.3 * SR)]); save("fuse", mix((fz * .22, 1., 0), *[(dec(hp(noise(.02), 1500), .004), r(.2, .8), t) for t in rng.uniform(0, 3.2, 70)]), peak=.5)
save("hook_fire", mix((dec(R("impactMetal_medium", 1), .08), .7, 0), (env(rec("drawKnife2"), .001, .2, .5), .5, .01), (sweep(noise(.35), 900, 300) * .3, 1., .01), (thump(1), .6, 0))); takes("hook_hit", 2, lambda i: warm(mix((R("impactMining", i), 1., 0), (dec(R("impactMetal_heavy", i), .15), .5, 0), (thump(i), .6, 0)))); save("hook_back", mix((rec("metalLatch"), .8, 0), (dec(R("impactMetal_light", 2), .05), .4, .02)))
def pluck(f0, f1, s, damp=.995):   # a real string model: soft and springy
    n = int(s * SR); o = np.zeros(n); L = 1200; buf = lp(rng.normal(size=L), 2500); pos = 0.; prev = 0.
    for i in range(n): f = f0 * (f1 / f0) ** (i / n); d = SR / f; k = i - d; j = int(k); v = (o[j] * (1 - (k - j)) + o[j + 1] * (k - j)) if k >= 0 else buf[int(i) % L] * .5; prev = .5 * v + .5 * prev; o[i] = prev * damp
    return o
save("boing", warm(mix((pluck(95, 210, .55), 1., 0), (lp(R("impactSoft_heavy", 0), 700), .6, 0)), 1.4))
# ---- water: thousands of tiny bubbles, each a short rising tone, which is what water really is ----
def bubbles(secs, rate, lo, hi, loud=1., loop=False):
    n = int(secs * SR); o = np.zeros(n + SR); m = int(secs * rate)
    for _ in range(m):
        f = np.exp(r(np.log(lo), np.log(hi))); d = r(.010, .05) * (900 / f) ** .4; k = int(d * 5 * SR); t = np.arange(k) / SR; a = np.sin(2 * np.pi * (f * t * (1 + r(.3, 2.2) * t / (d * 5)))) * np.exp(-t / d) * rng.random() ** 2.2; s = rng.integers(0, n); o[s:s + k] += a * np.minimum(1, t / .0015)
    if loop: o[:SR] += o[n:n + SR]
    return o[:n] * loud
splash_n = lambda s, t: bp(noise(s), 350, 5200) * np.exp(-np.linspace(0, s, int(s * SR)) / t); takes("splash", 3, lambda i: warm(mix((splash_n(.9, .16), .16, 0), (lp(R("impactSoft_heavy", i), 600), .8, 0), (dec(bubbles(1.1, 420, 380, 2600), .4), .42, .03), (dec(bubbles(1.2, 90, 160, 700), .5), .7, .08)), 1.5)); takes("paddle", 4, lambda i: mix((splash_n(.4, .10) * np.sin(np.linspace(0, np.pi, int(.4 * SR))), .10, 0), (bubbles(.42, 260, 300, 1700) * np.sin(np.linspace(0, np.pi, int(.42 * SR))), .5, 0)))
def loop(a, x=.6):   # crossfade the ends so it repeats without a seam
    k = int(x * SR); f = np.sqrt(np.linspace(0, 1, k)); b = a[:-k].copy(); b[:k] = a[:k] * f + a[-k:] * f[::-1]; return b
def savel(n, a, peak): a = np.asarray(a); a = a / np.abs(a).max() * peak; w = wave.open(f"{OUT}/{n}.wav", "wb"); w.setnchannels(1); w.setsampwidth(2); w.setframerate(22050); w.writeframes((resample(a, len(a) // 2) * 32767).clip(-32767, 32767).astype("<i2").tobytes()); w.close()
slow = lambda s, k, lo=.6: np.interp(np.arange(int(s * SR)), np.linspace(0, s * SR, k), rng.uniform(lo, 1, k)); wind = lambda s, lo, hi: bp(noise(s), lo, hi) * slow(s, int(s * 1.2), .25)
savel("loop_fall", loop(lp(noise(6), 2600) * .5 * slow(6, 30, .8) + bp(noise(6), 90, 420) * 1.2 + bubbles(6, 380, 250, 1500) * .5), .8); savel("loop_fire", loop(lp(noise(6), 260) * .7 * slow(6, 40) + mix(*[(dec(bp(noise(.03), 900, 6000), r(.002, .008)), r(.3, 2.6), t) for t in rng.uniform(0, 5.9, 90)], (np.zeros(6 * SR), 0, 0))[:6 * SR]), .7)
savel("loop_lava", loop(lp(noise(6), 170) * 2.2 * slow(6, 20) + bubbles(6, 9, 55, 170, 3.2) + bubbles(6, 14, 120, 320, 1.0)), .8); dr = mix(*[(dec(R("impactMining", j % 5), .02), r(.6, 1.), j / 26) for j in range(26 * 2)], (bp(noise(2.1), 90, 900) * .22, 1., 0)); tt = np.arange(len(dr)) / SR; savel("loop_drill", loop(warm(dr + .35 * np.sign(np.sin(2 * np.pi * 58 * tt)) * .4 + .3 * np.sin(2 * np.pi * 116 * tt), 2.), .1), .8)
# ---- the air of each cave: drips with a long echo, wind, deep rumble ----
def hall(a, secs, dark): t = np.arange(int(secs * SR)); ir = lp(rng.normal(size=len(t)), dark) * np.exp(-t / (secs * .22 * SR)); ir /= np.sqrt((ir ** 2).sum()); w = fftconvolve(a, ir); n = len(a); o = a * .35 + w[:n]; k = min(n, len(w) - n); o[:k] += w[n:n + k]; return o
def drips(s, num, lo, hi, dark=2600, echo=2.6):
    o = np.zeros(int(s * SR))
    for t in rng.uniform(0, s - .6, num): f = r(lo, hi); k = int(.22 * SR); q = np.arange(k) / SR; d = np.sin(2 * np.pi * f * q * (1 + 1.6 * q)) * np.exp(-q / r(.012, .035)); i = int(t * SR); o[i:i + k] += d * r(.3, 1.)
    return hall(o, echo, dark)
nz = lambda a, v: a / max(1e-9, np.abs(a).max()) * v
savel("amb_cave", loop(nz(drips(16, 15, 700, 1900), .55) + nz(lp(noise(16), 130), .30) + nz(wind(16, 200, 500), .10)), .75); savel("amb_lake", loop(nz(drips(16, 14, 600, 1700), .40) + nz(bubbles(16, 34, 190, 760) * slow(16, 20, .1), .42) + nz(lp(noise(16), 220) * slow(16, 9, .2), .30)), .75); savel("amb_grotto", loop(nz(drips(16, 20, 900, 2600, 3600), .50) + nz(wind(16, 260, 700), .14) + nz(bubbles(16, 6, 240, 620), .22)), .7)
gl = mix(*[(dec(pit(R("impactGlass_light", rng.integers(5)), k), .5), r(.2, .7), t) for t, k in zip(rng.uniform(0, 15, 13), rng.choice([.375, .5, .5625, .75, .84375], 13))], (np.zeros(16 * SR), 0, 0))[:16 * SR]; savel("amb_crystal", loop(nz(hall(gl, 3.6, 5200), .52) + nz(drips(16, 7, 900, 2200), .25) + nz(wind(16, 300, 800), .10)), .65); savel("amb_deep", loop(nz(lp(noise(16), 95), .60) + nz(drips(16, 8, 420, 1100, 1500, 3.4), .40) + nz(wind(16, 120, 340), .22)), .75)
savel("amb_ice", loop(nz(wind(16, 420, 1300), .34) + nz(wind(16, 160, 420), .34) + nz(hall(gl[::-1].copy(), 3.2, 6500), .26)), .65); savel("amb_forge", loop(nz(lp(noise(16), 120), .55) + nz(bubbles(16, 7, 50, 160, 3.), .50) + nz(wind(16, 150, 380), .20)), .75)
cr = mix(*[(dec(bp(noise(.03), 700, 3800), r(.002, .007)), r(.2, 1.3), t) for t in rng.uniform(0, 15.8, 130)], (np.zeros(16 * SR), 0, 0))[:16 * SR]; savel("amb_camp", loop(nz(cr, .20) + nz(lp(noise(16), 150) * slow(16, 24, .3), .40) + nz(drips(16, 6, 600, 1500, 2000, 3.0), .32) + nz(wind(16, 180, 460), .10)), .62)
import json; names = [os.path.basename(f)[:-4] for f in glob.glob(OUT + "/*.wav")]; idx = {}
for n in names: b = n.rsplit("_", 1); idx[b[0] if b[1:] and b[1].isdigit() else n] = idx.get(b[0], 0) + 1 if b[1:] and b[1].isdigit() else 0
json.dump(idx, open(OUT + "/takes.json", "w"), indent=0, sort_keys=True)
print("sounds:", len(glob.glob(OUT + "/*.wav")), "%.1f MB" % (sum(os.path.getsize(f) for f in glob.glob(OUT + "/*.wav")) / 1e6))
