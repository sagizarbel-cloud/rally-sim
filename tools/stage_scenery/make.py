"""Paints SHAKEDOWN's flat scenery pictures into assets/stage: plants, people and boards .png (numpy, opencv).

    python3 tools/stage_scenery/make.py [plants] [people] [boards] [greece]

plants.png  4 x 2 tiles: grass, dry grass, fern, fireweed / blueberry, and a second grass, dry grass and fern
people.png  8 x 2 tiles: eight spectators, standing (top) and with their arms up (bottom). Each is a small solid
            figure, drawn with light and shade by stepping rays through it, so the flat card looks round
boards.png  4 x 1 tiles: 150, 100, 50, bare wood
greece.png  4 x 2 tiles for GREECE SHAKEDOWN: dry grass, gold seeded grass, hedge, oak / low scrub, bush, birch, young pine.
            Hedge, oak and pine are leafy down to the ground and as good as solid: they are there to hide what is behind them
Alpha is the outline. Colour runs on past it, so that the small mipmaps do not get dark rims."""
import os
import sys
import cv2
import numpy as np

OUT = os.path.join(os.path.dirname(__file__), "../../assets/stage")
rng = np.random.default_rng(4)


def bleed(img):
    """carry the colour out past the outline (blurred pyramid fill)"""
    a = img[..., 3:4].astype(np.float32) / 255
    c = img[..., :3].astype(np.float32) * a
    out, w = c.copy(), a.copy()
    for s in (2, 6, 20, 60):
        cb, wb = cv2.GaussianBlur(c, (0, 0), s), cv2.GaussianBlur(a, (0, 0), s)[..., None]
        k = np.clip(1 - w, 0, 1) * (wb > 1e-3)
        out += cb / np.maximum(wb, 1e-3) * k
        w += k
    rgb = np.where(w > 0, out / np.maximum(w, 1e-3), c.sum((0, 1)) / max(a.sum(), 1))
    return np.dstack([np.clip(rgb, 0, 255), img[..., 3]]).astype(np.uint8)


def save(name, img):                      # img is RGBA
    os.makedirs(OUT, exist_ok=True)
    cv2.imwrite(os.path.join(OUT, name), cv2.cvtColor(img, cv2.COLOR_RGBA2BGRA))
    print(name, img.shape)


# ------------------------------------------------------------------ plants
T, SS = 512, 2                            # tile, and how much larger it is painted


class Tile:
    def __init__(self):
        self.n = T * SS
        self.im = np.zeros((self.n, self.n, 4), np.uint8)

    def xy(self, p):                      # 0..1, y up
        return (np.asarray(p, np.float32) * [self.n, -self.n] + [0, self.n])

    def poly(self, pts, col):
        q = np.round(self.xy(pts) * 16).astype(np.int32)
        c = tuple(float(v) for v in np.clip(np.asarray(col) * 255, 0, 255)) + (255.0,)
        cv2.fillPoly(self.im, [q], c, cv2.LINE_8, 4)

    def blade(self, a, b, bend, w, c0, c1, seg=7):
        """a tapering, bending leaf from a to b; colour runs c0 (foot) to c1 (tip), one half lit"""
        a, b = np.asarray(a, float), np.asarray(b, float)
        t = np.linspace(0, 1, seg)[:, None]
        mid = (a + b) / 2 + np.array([-(b - a)[1], (b - a)[0]]) * bend
        p = (1 - t) ** 2 * a + 2 * t * (1 - t) * mid + t ** 2 * b
        d = np.gradient(p, axis=0)
        nn = np.stack([-d[:, 1], d[:, 0]], 1) / (np.linalg.norm(d, axis=1)[:, None] + 1e-9)
        ww = w * (1 - t ** 1.6) + w * .08
        for i in range(seg - 1):
            c = np.asarray(c0) * (1 - t[i]) + np.asarray(c1) * t[i]
            self.poly([p[i] - nn[i] * ww[i], p[i], p[i + 1], p[i + 1] - nn[i + 1] * ww[i + 1]], c * .78)
            self.poly([p[i], p[i] + nn[i] * ww[i], p[i + 1] + nn[i + 1] * ww[i + 1], p[i + 1]], c * 1.1)

    def leaf(self, p, ang, ln, wd, col):
        d = np.array([np.cos(ang), np.sin(ang)])
        q = np.array([-d[1], d[0]])
        p = np.asarray(p, float)
        m = p + d * ln * .45
        e = p + d * ln
        self.poly([p, m + q * wd, e], np.asarray(col) * 1.1)
        self.poly([p, m - q * wd, e], np.asarray(col) * .8)

    def done(self):
        a = cv2.resize(self.im.astype(np.float32) * np.dstack([self.im[..., 3:] / 255.] * 3 + [np.ones((self.n, self.n, 1))]),
                       (T, T), interpolation=cv2.INTER_AREA)
        a[..., :3] /= np.maximum(a[..., 3:] / 255, 1e-3)
        return bleed(np.clip(a, 0, 255).astype(np.uint8))


def u(a, b):
    return rng.uniform(a, b)


def grass(dry):
    t = Tile()
    for i in range(150 if not dry else 110):
        k = i / 150.                       # back to front: front is lighter and shorter
        x = .5 + rng.normal(0, .13)
        h = u(.45, .97) * (1 - .35 * k)
        tip = (np.clip(x + (x - .5) * 1.1 + rng.normal(0, .09), .03, .97), h)
        if dry:
            c1 = np.array([.64, .58, .38]) * u(.78, 1.1)
            c0 = np.array([.36, .37, .21])
        else:
            c1 = np.array([.49, .53, .29]) * u(.78, 1.15) + [u(0, .08), 0, 0]
            c0 = np.array([.31, .34, .18])           # near the ground's own colour, so a tuft grows out of it
        t.blade((x, 0), tip, rng.normal(0, .12), u(.005, .010), c0, c1)
        if dry and rng.random() < .45:
            for j in range(9):
                t.leaf((tip[0] + rng.normal(0, .006), h - j * .011), np.pi / 2 + rng.normal(0, .7), .03, .006, np.array([.56, .45, .29]) * u(.8, 1.1))
    return t.done()


def fern():
    t = Tile()
    fr = sorted([(u(.12, .88)) for _ in range(11)], key=lambda a: -abs(a - .5))
    fr = list(np.linspace(.04, .96, 7)) + list(np.linspace(.12, .88, 6))
    for n, f in enumerate(fr):
        ang = np.pi * (1 - f)
        ln = u(.46, .56) if n < 7 else u(.34, .44)
        a = np.array([.5, .03])
        b = a + np.array([np.cos(ang) * ln * .98, np.sin(ang) * ln * 1.25 + .06])
        mid = (a + b) / 2 + np.array([0, .24 * abs(np.cos(ang)) + .03])
        base = np.array([.31, .41, .19]) * (u(.72, .9) if n < 7 else u(.95, 1.15))
        s = np.linspace(0, 1, 34)
        p = ((1 - s) ** 2)[:, None] * a + (2 * s * (1 - s))[:, None] * mid + (s ** 2)[:, None] * b
        d = np.gradient(p, axis=0)
        for i in range(3, 34):
            an = np.arctan2(d[i, 1], d[i, 0])
            L = .115 * np.sin(np.pi * min(1, (s[i] * .88 + .12))) ** .7
            c = base * (.6 + .5 * s[i])
            for sg in (-1, 1):
                t.leaf(p[i], an + sg * 1.15, L, .0085, c * (1.05 if sg > 0 else .85))
        t.blade(a, b, 0, .003, [.2, .2, .08], [.3, .38, .14]) if abs(f - .5) < .08 else None
    return t.done()


def fireweed():
    t = Tile()
    for i in range(7):
        x0 = .5 + rng.normal(0, .07)
        x1 = np.clip(.5 + (i - 3) * .115 + rng.normal(0, .03), .08, .92)
        h = u(.72, .97)
        p = lambda s: np.array([x0 + (x1 - x0) * s ** 1.3, h * s])
        t.blade(p(0), p(1), 0, .005, [.24, .17, .10], [.42, .22, .2])
        for s in np.linspace(.08, .66, 34):
            sg = rng.choice([-1, 1])
            t.leaf(p(s), np.pi / 2 + sg * u(.7, 1.4), u(.07, .12), .010, np.array([.24, .36, .14]) * u(.7, 1.15))
        for s in np.linspace(.66, .99, 42):
            r = .034 * (1.06 - s) / .4 + .006
            q = p(s) + rng.normal(0, 1, 2) * [r, .006]
            for k in range(3):
                t.leaf(q, u(0, 6.28), .020, .008, np.array([.62, .30, .49]) * u(.75, 1.2))
    return t.done()


def leaves(t, centre, rad, count, size, col, flat=1.0, light=(-.4, .8)):
    """a ball of leaves: the ones on the lit side lighter, the ones underneath dark"""
    for k in np.linspace(0, 1, count):
        a, r = u(0, 6.283), np.sqrt(rng.random())
        o = np.array([np.cos(a) * r, np.sin(a) * r * flat])
        p = np.asarray(centre) + o * rad
        if not (.02 < p[0] < .98 and .005 < p[1] < .98):
            continue
        sh = .62 + .34 * float(np.dot(o, light)) + .30 * k
        t.leaf(p, u(0, 6.28), size * u(.7, 1.3), size * .30, np.asarray(col) * sh * u(.85, 1.15))


def blueberry():
    t = Tile()
    for i in range(26):
        x = u(.14, .86)
        t.blade((.5 + (x - .5) * .8, 0), (x, u(.2, .45)), u(-.1, .1), .004, [.17, .12, .07], [.22, .2, .1])
    for i in range(40):
        x = u(.12, .88)
        top = .58 * (1 - (abs(x - .5) / .5) ** 2.4) + .08
        leaves(t, (x, u(.04, top)), .11, 60, .030, [.27, .36, .14] if rng.random() < .8 else [.44, .25, .13], .8)
    return t.done()


def plants():
    row = lambda *f: np.hstack(f)
    save("plants.png", np.vstack([row(grass(False), grass(True), fern(), fireweed()),
                                  row(blueberry(), grass(False), grass(True), fern())]))


def sward(gold):
    """grass right across the tile, so that a few wide cards make a closed verge"""
    t = Tile()
    for i in range(330):
        k = i / 330.
        x = u(.06, .94)
        edge = min(1, 5 * min(x - .02, .98 - x)) ** .5
        h = u(.45, .97) * (1 - .45 * k) * edge
        tip = (np.clip(x + rng.normal(0, .07), .02, .98), h)
        c1 = np.array([.66, .58, .34] if gold else [.55, .55, .28]) * u(.78, 1.12)
        t.blade((x, 0), tip, rng.normal(0, .12), u(.003, .006), np.array([.35, .34, .18]), c1)
        if gold and k > .2 and rng.random() < .4:
            for j in range(8):
                t.leaf((tip[0] + rng.normal(0, .004), h - j * .012), np.pi / 2 + rng.normal(0, .6), .026, .005, np.array([.64, .50, .29]) * u(.8, 1.1))
    return t.done()


def solid(t, prof, col, n, rad, size):
    """leaf balls filling everything under the outline prof(x), back to front, lower ones darker"""
    for i in range(n):
        x = u(.07, .93)
        top = prof(x) - rad * .6
        if top < .03:
            continue
        y = u(.02, top)
        c = np.asarray(col) * (.58 + .55 * y / max(top, .1)) * u(.88, 1.12)
        leaves(t, (x, y), rad, 62, size, c, 1.0)
    return t.done()


def hedge():
    # kermes oak and lentisk: waist-deep holes at the sides only, so that neighbours close up
    f = lambda x: (.80 + .10 * np.sin(x * 11) + .06 * np.sin(x * 23 + 1)) * min(1, 9 * min(x, 1 - x)) ** .4
    return solid(Tile(), f, [.30, .36, .17], 300, .085, .026)


def oak():
    t = Tile()
    for i in range(9):
        t.blade((.5 + rng.normal(0, .02), 0), (u(.25, .75), u(.5, .85)), u(-.1, .1), .009, [.20, .16, .11], [.22, .19, .12])
    f = lambda x: .97 * max(0., 1 - (abs(x - .5) / .47) ** 2.6) ** .6 + .03 * np.sin(x * 31)
    return solid(t, f, [.27, .36, .15], 330, .080, .022)


def pine():
    t = Tile()
    t.blade((.5, 0), (.5, .97), 0, .014, [.24, .17, .11], [.26, .2, .12])
    f = lambda x: .98 * max(0., 1 - abs(x - .5) / .44) ** .62
    for i in range(330):
        x = u(.08, .92)
        top = f(x) - .03
        if top < .05:
            continue
        y = u(.03, top)
        c = np.array([.20, .30, .15]) * (.55 + .6 * y / top) * u(.85, 1.15)
        for k in range(46):                # tufts of needles, turned up at the ends
            a = u(0, 6.283)
            q = np.array([x, y]) + np.array([np.cos(a), np.sin(a) * .6]) * .055 * np.sqrt(rng.random())
            t.leaf(q, np.pi / 2 + rng.normal(0, 1.1), .036, .0034, c * u(.75, 1.25) * (1.1 if np.sin(a) > 0 else .8))
    return t.done()


def scrub():
    f = lambda x: .62 * max(0., 1 - (abs(x - .5) / .48) ** 2.2) ** .6
    return solid(Tile(), f, [.35, .37, .20], 120, .075, .022)


def greece():
    row = lambda *f: np.hstack(f)
    save("greece.png", np.vstack([row(sward(False), sward(True), hedge(), oak()),
                                  row(scrub(), bush(), birch(), pine())]))


def bough():
    """one clump of an oak's crown, ragged all the way round: GREECE SHAKEDOWN's oaks that reach over the road"""
    t = Tile()
    for i in range(7):
        t.blade((.5, .42), (u(.12, .88), u(.35, .8)), u(-.1, .1), .010, [.20, .16, .11], [.22, .19, .12])
    for i in range(150):
        a, r = u(0, 6.283), np.sqrt(rng.random())
        k = 1 + .16 * np.sin(a * 3 + .6) + .10 * np.sin(a * 7)
        p = np.array([.5 + .37 * k * r * np.cos(a), .53 + .33 * k * r * np.sin(a)])
        c = np.array([.27, .36, .15]) * (.62 + .55 * (p[1] - .2)) * u(.88, 1.12)
        leaves(t, p, .085, 42, .034, c, 1.0)
    save("bough.png", t.done())


# ------------------------------------------------------------------ people
PW, PH, PS = 256, 512, 2                  # tile, supersampling. 1 tile = 1.1 m wide, 2.2 m high
SKIN = [(.78, .58, .46), (.86, .66, .54), (.55, .38, .28)]
#        height  build jacket            band             trousers         hat              kind      turn  skin
WHO = [(1.80, 1.0, (.72, .12, .10), None, (.16, .18, .24), (.10, .10, .12), "beanie", .35, 0),
       (1.68, .88, (.95, .62, .08), None, (.13, .13, .15), (.34, .20, .11), "long", -.45, 1),
       (1.86, 1.12, (.13, .24, .46), (.80, .80, .78), (.34, .30, .24), (.72, .10, .10), "cap", -.15, 0),
       (1.76, 1.02, (.82, .92, .10), (.85, .87, .88), (.14, .18, .30), (.88, .88, .86), "cap", .20, 2),
       (1.72, .95, (.18, .34, .20), None, (.22, .21, .20), (.24, .17, .11), "hair", .60, 1),
       (1.78, 1.08, (.62, .64, .66), (.20, .22, .26), (.17, .21, .32), (.90, .52, .08), "beanie", -.60, 0),
       (1.34, .78, (.14, .48, .66), None, (.20, .20, .26), (.80, .16, .30), "beanie", .15, 1),
       (1.82, 1.0, (.11, .11, .13), (.70, .12, .12), (.27, .32, .42), (.55, .42, .22), "hair", -.25, 1)]


def figure(w, up):
    H, B, jac, band, trs, hat, kind, turn, sk = w
    sc = H / 1.8
    N, M = PW * PS, PH * PS
    gx, gy = np.meshgrid((np.arange(N) + .5) / N * 1.1 - .55, 2.2 - (np.arange(M) + .5) / M * 2.2)
    ca, sa = np.cos(turn), np.sin(turn)
    parts = []                                                      # (a, b, ra, rb, colour id)
    add = lambda a, b, ra, rb, c: parts.append((np.array(a, float), np.array(b, float), ra, rb, c))
    st = .11 + .02 * B
    for s in (-1, 1):
        k = (s * (st + .005), .50, .04 if s > 0 else .01)
        add((s * .09, .92, 0), k, .092 * B, .072 * B, 1)
        add(k, (s * (st + .02), .12, -.02), .070 * B, .060 * B, 1)
        add((s * (st + .02), .05, -.03), (s * (st + .05), .04, .15), .055, .048, 2)
        sh = (s * .195 * B, 1.42, 0)
        if up:
            el = (s * (.34 * B), 1.66, .06)
            ha = (s * (.24 if s > 0 else .31), 1.93, .12)
        elif turn > .3 or kind == "cap":                            # hands at the chest: a phone or a cup
            el = (s * .27 * B, 1.16, .05)
            ha = (s * .07, 1.27, .27)
        else:
            el = (s * .265 * B, 1.14, -.03)
            ha = (s * .245 * B, .90, .08)
        add(sh, el, .068 * B, .056 * B, 0)
        hv = np.array(ha) - np.array(el)
        add(el, np.array(el) + hv * .86, .056 * B, .046 * B, 0)
        add(np.array(el) + hv * .94, np.array(el) + hv * 1.1, .040, .034, 3)
    add((-.085 * B, 1.36, 0), (.085 * B, 1.36, 0), .125 * B, .125 * B, 0)
    add((-.06 * B, 1.12, .01), (.06 * B, 1.12, .01), .130 * B, .130 * B, 0)
    add((-.065 * B, .93, 0), (.065 * B, .93, 0), .128 * B, .128 * B, 0)
    for s in (-1, 1):                                               # one jacket from shoulder to hem
        add((s * .075 * B, 1.36, 0), (s * .055 * B, .95, 0), .120 * B, .128 * B, 0)
    add((0, 1.46, 0), (0, 1.56, .01), .058, .054, 3)
    add((0, 1.635, .02), (0, 1.715, .005), .084, .098, 3)
    add((0, 1.655, .115), (0, 1.63, .118), .014, .018, 3)            # nose
    if kind == "beanie":
        add((0, 1.745, -.005), (0, 1.775, -.01), .106, .098, 4)
    elif kind == "cap":
        add((0, 1.745, 0), (0, 1.755, -.01), .104, .098, 4)
        add((-.04, 1.735, .12), (.04, 1.735, .12), .030, .030, 4)
    else:
        add((0, 1.735, -.025), (0, 1.745, -.03), .107, .103, 4)
        if kind == "long":
            add((0, 1.68, -.06), (0, 1.50, -.07), .095, .075, 4)

    def sdf(p, want_id=False):
        q = np.stack([p[..., 0] * ca + p[..., 2] * sa, p[..., 1], -p[..., 0] * sa + p[..., 2] * ca], -1) / sc
        by = {}
        ids, best = None, None
        for a, b, ra, rb, c in parts:
            ab = b - a
            t = np.clip(((q - a) @ ab) / max(ab @ ab, 1e-9), 0, 1)
            d = np.linalg.norm(q - a - t[..., None] * ab, axis=-1) - (ra + (rb - ra) * t)
            if c in by:
                k = .05 if c == 0 else .02
                h = np.clip(.5 + .5 * (by[c] - d) / k, 0, 1)
                by[c] = by[c] * (1 - h) + d * h - k * h * (1 - h)
            else:
                by[c] = d
        ks = list(by)
        al = np.stack([by[k] for k in ks], -1)
        if want_id:
            return al.min(-1) * sc, np.array(ks)[al.argmin(-1)], q
        return al.min(-1) * sc

    p = np.stack([gx, gy, np.full_like(gx, .9)], -1).reshape(-1, 3)
    live = np.arange(len(p))
    for _ in range(44):
        d = sdf(p[live])
        p[live, 2] -= d * .95
        live = live[(d > .0008) & (p[live, 2] > -.6)]
        if not len(live):
            break
    hit = p[:, 2] > -.55
    pts = p[hit]
    _, ids, q = sdf(pts, True)
    # cloth folds: the surface is pushed about by a few waves before its slope is taken
    fold = lambda v: .0035 * np.sin(v[:, 1] * 46 + np.sin(v[:, 0] * 30) * 2.2) + .002 * np.sin(v[:, 0] * 70 + v[:, 1] * 31)
    f = lambda v: sdf(v) + fold(v) * (ids < 2)
    e = .004
    n = np.stack([f(pts + np.eye(3)[i] * e) - f(pts - np.eye(3)[i] * e) for i in range(3)], -1)
    n /= np.linalg.norm(n, axis=1)[:, None] + 1e-9
    ao = np.ones(len(pts))
    for r, k in ((.03, 7), (.08, 3.2), (.18, 1.3)):
        ao -= np.clip(r - sdf(pts + n * r), 0, None) * k
    ao = np.clip(ao, .25, 1)
    sky = .55 + .45 * n[:, 1]
    key = np.clip(n @ (np.array([-.45, .65, .62]) / 1.005), 0, 1)
    light = (.34 + .42 * sky) * ao + .52 * key * (.35 + .65 * ao)
    pal = np.array([jac, trs, (.12, .10, .09), SKIN[sk], hat], float)
    y = q[:, 1]
    ids = np.where((ids == 1) & (y > .84), 0, ids)                  # the jacket hangs over the hips
    col = pal[ids] * .9 + .03
    if band is not None:
        on = (ids == 0) & (((y > 1.20) & (y < 1.27)) | ((y > 1.02) & (y < 1.07) & (jac[1] > .9)))
        col[on] = band
    front = q[:, 2] > .03
    col[(ids == 0) & front & (abs(q[:, 0]) < .006) & (y < 1.47)] *= .45       # the zip
    col[(ids == 3) & front & (abs(y - 1.688) < .010) & (abs(abs(q[:, 0]) - .034) < .014)] *= .3
    col[(ids == 3) & front & (abs(y - 1.600) < .005) & (abs(q[:, 0]) < .024)] *= .55
    if kind == "beanie":
        col[(ids == 4) & (y < 1.745)] *= .8
    rgb = np.zeros((M * N, 4), np.float32)
    rgb[hit, :3] = np.clip(col * light[:, None] * 1.12, 0, 1) * 255
    rgb[hit, 3] = 255
    im = cv2.resize(rgb.reshape(M, N, 4), (PW, PH), interpolation=cv2.INTER_AREA)
    im[..., :3] /= np.maximum(im[..., 3:] / 255, 1e-3)
    return bleed(np.clip(im, 0, 255).astype(np.uint8))


def people():
    save("people.png", np.vstack([np.hstack([figure(w, k) for w in WHO]) for k in (False, True)]))


# ------------------------------------------------------------------ boards
def boards():
    S = 1024
    out = []
    for txt in ("150", "100", "50", ""):
        im = np.full((S, S, 3), 236, np.float32)
        im += cv2.GaussianBlur(rng.standard_normal((S, S)).astype(np.float32), (0, 0), 60)[..., None] * 260
        if txt:
            cv2.rectangle(im, (28, 28), (S - 28, S - 28), (196, 30, 26), 46)
            # digits from strokes, so that no font file is needed
            w = 210 if len(txt) == 3 else 300
            gap = 50
            x = (S - w * len(txt) - gap * (len(txt) - 1)) // 2
            for ch in txt:
                y0, y1, th, k = 250, 774, 76, (22, 22, 24)
                if ch == "1":
                    cv2.line(im, (x + 130, y0), (x + 130, y1), k, th)
                    cv2.line(im, (x + 122, y0 + 4), (x + 40, y0 + 92), k, th - 14)
                elif ch == "0":
                    cv2.ellipse(im, (x + w // 2, y0 + w // 2), (w // 2 - 20, w // 2 - 20), 0, 180, 360, k, th)
                    cv2.ellipse(im, (x + w // 2, y1 - w // 2), (w // 2 - 20, w // 2 - 20), 0, 0, 180, k, th)
                    for xx in (x + 20, x + w - 20):
                        cv2.line(im, (xx, y0 + w // 2), (xx, y1 - w // 2), k, th)
                else:
                    cv2.line(im, (x + 24, y0 + 10), (x + w - 10, y0 + 10), k, th)
                    cv2.line(im, (x + 24, y0 + 10), (x + 24, y0 + 235), k, th)
                    ry = (y1 - (y0 + 200)) // 2
                    cv2.ellipse(im, (x + w // 2 - 20, y0 + 200 + ry), (w // 2, ry), 0, -128, 140, k, th)
                x += w + gap
            # mud thrown up from the road
            g = cv2.GaussianBlur(rng.standard_normal((S, S)).astype(np.float32), (0, 0), 7)
            g = g / g.std() + np.linspace(-3.4, .9, S)[:, None]
            m = np.clip(g - .6, 0, 1)[..., None] * .75
            im = im * (1 - m) + np.array([112, 92, 66]) * m
        else:
            g = cv2.GaussianBlur(rng.standard_normal((S, S)).astype(np.float32), (0, 0), sigmaX=3, sigmaY=90)
            im = np.array([132, 104, 72]) * (1 + g / g.std() * .13)[..., None]
        im = cv2.resize(np.clip(im, 0, 255).astype(np.float32), (256, 256), interpolation=cv2.INTER_AREA)
        out.append(np.dstack([im, np.full((256, 256), 255)]).astype(np.uint8))
    save("boards.png", np.hstack(out))


if __name__ == "__main__":
    for k in sys.argv[1:] or ["plants", "people", "boards"]:
        globals()[k]()
