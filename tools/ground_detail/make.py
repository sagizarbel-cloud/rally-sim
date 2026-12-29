"""Makes the ground's detail pictures: assets/ground/gravel.png and verge.png (needs numpy and opencv).

    python3 tools/ground_detail/make.py

Each picture tiles without a seam and holds four numbers per pixel, all from one height field:
  R, G  slope of the surface along world x and z (0.5 = flat), the ground's normal map
  B     how light or dark the surface is there (0.5 = the ground's own colour)
  A     height (0 = lowest)
gravel.png is 4 m of packed gravel road, verge.png 4 m of short grass and needles, both 1024 pixels."""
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


if __name__ == "__main__":
    gravel()
    verge()
