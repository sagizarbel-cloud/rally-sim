"""Makes the ground's detail pictures in assets/ground: gravel, verge, asphalt and concrete .png (needs numpy and opencv).

    python3 tools/ground_detail/make.py

Each picture tiles without a seam and holds four numbers per pixel, all from one height field:
  R, G  slope of the surface along world x and z (0.5 = flat), the ground's normal map
  B     how light or dark the surface is there (0.5 = the ground's own colour)
  A     height (0 = lowest)
gravel.png is 4 m of packed gravel road, verge.png 4 m of short grass and needles, asphalt.png 2.5 m of rolled
chippings, concrete.png 4 m of cast wall, bark.png 1 m of trunk. All 1024 pixels. In concrete.png and
bark.png the slopes run along and up."""
import sys
import numpy as np, cv2
N, M = 1024, 4.0                     # pixels, metres
PX = N / M
rng = np.random.default_rng(97)


def wrap_blur(a, s):
    k = int(s * 4) + 2
    return cv2.GaussianBlur(np.pad(a, k, mode="wrap"), (0, 0), s)[k:-k, k:-k]


def noise(s):
    a = wrap_blur(rng.standard_normal((N, N)).astype(np.float32), s)
    return a / a.std()


def put(dst, patch, x, y, fn):
    """fn(old, patch) into dst at x, y (top left), wrapping round the edges"""
    h, w = patch[0].shape
    iy, ix = np.ix_((np.arange(h) + y) % N, (np.arange(w) + x) % N)
    for d, v in zip(dst, fn([d[iy, ix] for d in dst], patch)):
        d[iy, ix] = v


def stones(h, tone, count, lo, hi, sink):
    """angular stones, lo..hi metres across, many small and few large, sitting `sink` deep in the surface"""
    size = lo * (hi / lo) ** (rng.random(count) ** 2.2)
    for d in np.sort(size):
        r = d / 2 * PX
        k = int(np.ceil(r * 1.5)) + 1
        yy, xx = np.mgrid[-k:k + 1, -k:k + 1].astype(np.float32)
        a = rng.random() * np.pi
        u, v = xx * np.cos(a) + yy * np.sin(a), -xx * np.sin(a) + yy * np.cos(a)
        v = v * rng.uniform(1.0, 1.6)
        # a stone is what is left inside a handful of flat cuts
        f = np.full_like(u, -1e9)
        n = rng.integers(5, 8)
        for t in (np.arange(n) + rng.uniform(-.3, .3, n)) * 2 * np.pi / n:
            f = np.maximum(f, (u * np.cos(t) + v * np.sin(t)) / (r * rng.uniform(.82, 1.08)))
        top = np.clip((1 - f) * rng.uniform(1.2, 2.6), 0, 1) ** .7          # flat crown, steep sides
        tilt = (u * rng.uniform(-.25, .25) + v * rng.uniform(-.25, .25)) / r
        z = d * .42 * (top + tilt * top) - d * .42 * sink
        shade = rng.normal(0, .12)
        x, y = rng.integers(0, N, 2)

        def fn(old, p):
            on = (p[0] > old[0]) & (p[1] > 0)
            return np.where(on, p[0], old[0]), np.where(on, shade, old[1])
        put([h, tone], [z + 0.0, top], x, y, fn)


def save(path, h, tone, slope):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * PX / 2
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * PX / 2
    pit = h - wrap_blur(h, 6)                                                # crevices see less sky
    tone = tone + np.clip(pit / (pit.std() * 3), -1, .6) * .22
    tone -= tone.mean()
    enc = lambda g: np.clip(.5 + g / slope / 2, 0, 1)
    lo, hi = np.percentile(h, [.5, 99.5])
    out = np.dstack([enc(gx), enc(gy), np.clip(.5 + tone, 0, 1), np.clip((h - lo) / (hi - lo), 0, 1)])
    cv2.imwrite(path, (out[..., [2, 1, 0, 3]] * 255).round().astype(np.uint8))
    print(path, "slope used %.2f of %.1f, clipped %.1f%%" % (np.abs(gx).mean(), slope, 100 * (np.abs(gx) > slope).mean()))


def gravel():
    h = (noise(60) * .0060 + noise(20) * .0040 + noise(7) * .0018 + noise(1.6) * .0006).astype(np.float32)
    tone = (noise(1.2) * .035 + noise(30) * .04).astype(np.float32)
    stones(h, tone, 15000, .010, .028, .35)
    stones(h, tone, 3200, .024, .060, .42)
    stones(h, tone, 160, .055, .110, .55)
    save("assets/ground/gravel.png", h, tone, 1.2)


def verge():
    h = (noise(45) * .022 + noise(14) * .008).astype(np.float32)
    tone = (noise(18) * .05).astype(np.float32)
    clump = noise(16)
    for _ in range(26000):                                                  # blades, thicker where the clumps are
        x, y = rng.integers(0, N, 2)
        if clump[y, x] < rng.normal(-.5, .8):
            continue
        n = int(rng.uniform(.05, .15) * PX)
        a = rng.random() * 2 * np.pi
        bend = rng.uniform(-.9, .9)
        t = np.linspace(0, 1, n)
        an = a + bend * t
        X = (x + np.cumsum(np.cos(an))).astype(int) % N
        Y = (y + np.cumsum(np.sin(an))).astype(int) % N
        z = h[y, x] + .004 + np.sin(t * 2.4) * rng.uniform(.006, .020)
        s = rng.normal(0, .10) + t * .10
        for ox, oy, dz in ((0, 0, 0), (1, 0, -.002), (0, 1, -.002)):
            xx, yy = (X + ox) % N, (Y + oy) % N
            on = z + dz > h[yy, xx]
            h[yy[on], xx[on]] = (z + dz)[on]
            tone[yy[on], xx[on]] = s[on]
    h = wrap_blur(h, .9)
    save("assets/ground/verge.png", h, tone, 3.0)


def scale(m):
    """the next picture covers m metres"""
    global M, PX
    M, PX = m, N / m


def asphalt():
    scale(2.5)
    # the road's own unevenness: wheel dents and roller waves, then binder, then the chippings pressed into it
    dents = noise(90) * .0005 + noise(34) * .0005
    h = (noise(5) * .0004 + noise(1.3) * .0003).astype(np.float32)
    tone = (noise(1.0) * .03 - .06).astype(np.float32)                      # bare binder is darker than stone
    stones(h, tone, 42000, .007, .016, .30)
    top = np.percentile(h, 72)                                              # the roller leaves the tops level
    h = np.where(h > top, top + (h - top) * .25, h)
    # patches where the binder has come up and drowned the chippings: smoother and darker
    drowned = np.clip(noise(70) * .6 - .35, 0, .75).astype(np.float32)
    h = h * (1 - drowned) + top * drowned * .8 + dents
    tone = tone * (1 - drowned * .6) - drowned * .07
    save("assets/ground/asphalt.png", h.astype(np.float32), tone.astype(np.float32), .6)


def concrete():
    scale(4.0)
    h = (noise(80) * .0030 + noise(22) * .0008 + noise(2.0) * .00022).astype(np.float32)
    tone = (noise(50) * .045 + noise(9) * .02 + noise(1.0) * .012).astype(np.float32)
    streak = rng.standard_normal((N, N)).astype(np.float32)                 # water stains run down the wall
    streak = wrap_blur(cv2.blur(np.pad(streak, ((400, 400), (0, 0)), mode="wrap"), (1, 401))[400:-400], 3)
    tone += streak / streak.std() * .025
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32) / PX
    ring = lambda a, at: np.abs((a - at + M / 2) % M - M / 2)               # distance round the tile
    for at in np.arange(0, 4, .5):                                          # faint edges between formwork boards
        d = ring(yy, at)
        h += (.0012 * np.exp(-(d / .006) ** 2)).astype(np.float32)
        h += ((d < .25) * rng.normal(0, .0005)).astype(np.float32)
    for d in (ring(xx, 0), ring(yy, 0), ring(yy, 2)):                       # the joints between castings
        g = np.exp(-(d / .014) ** 4)
        h -= (.010 * g).astype(np.float32)
        tone -= (.16 * g).astype(np.float32)
    for x in (1.0, 3.0):                                                    # the plugged holes of the form ties
        for y in (1.0, 3.0):
            g = np.clip((.031 - np.hypot(ring(xx, x), ring(yy, y))) / .006, 0, 1)
            h -= (.008 * g).astype(np.float32)
            tone -= (.10 * g).astype(np.float32)
    for _ in range(900):                                                    # air bubbles in the cast face
        r = .003 + .007 * rng.random() ** 3
        k = int(r * PX) + 3
        v, u = np.mgrid[-k:k + 1, -k:k + 1] / PX
        dip = np.clip(1 - (u * u + v * v) / (r * r), 0, 1).astype(np.float32) ** .5
        x, y = rng.integers(0, N, 2)
        put([h, tone], [dip, dip], x, y, lambda old, q: (old[0] - q[0] * r * .7, old[1] - q[1] * .12))
    save("assets/ground/concrete.png", wrap_blur(h, .7), tone, .35)


def bark():
    """1 m of trunk: long plates with deep cracks between them, running up the picture"""
    scale(1.0)
    up = lambda s, along: cv2.resize(wrap_blur(rng.standard_normal((N // along, N)).astype(np.float32), s), (N, N))
    tall = lambda s, along: blend_ends(up(s, along))
    a, b = tall(14, 8), tall(5, 6)
    a, b = a / a.std(), b / b.std()
    plate = np.clip(np.abs(a + b * .35) * 1.5, 0, 1) ** .6                  # cracks where the noise crosses zero
    h = plate * .016 + noise(5) * .0012 + b * .0010
    tone = (plate - plate.mean()) * .30 + noise(3) * .03
    save("assets/ground/bark.png", h.astype(np.float32), tone.astype(np.float32), 1.5)


def blend_ends(a):
    """makes a picture that was stretched upward tile again, by fading its last fifth into what comes before its start"""
    k = N // 5
    t = np.linspace(0, 1, k, dtype=np.float32)[:, None]
    out = a.copy()
    out[-k:] = a[-k:] * np.sqrt(1 - t) + np.flipud(a[:k]) * np.sqrt(t)
    return out


if __name__ == "__main__":
    gravel()
    verge()
    asphalt()
    concrete()
    bark()
