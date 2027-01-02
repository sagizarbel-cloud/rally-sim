"""Tileable snow pillows, crystals and drooping sprays of needles. Stdlib only."""
from pathlib import Path
import math
import random
import struct
import zlib

rng = random.Random(2827)
size = 512
pixels = size * size
needles = bytearray(pixels)


def twig(x, y, dx, dy, light):
    steps = math.ceil(math.hypot(dx, dy))
    for i in range(steps):
        k = int(x + dx * i / steps) % size + size * (int(y + dy * i / steps) % size)
        needles[k] = max(needles[k], light)


for _ in range(430):
    x, y = rng.randrange(size), rng.randrange(size)
    direction = rng.choice([-1, 1])
    for i in range(rng.randrange(13, 46)):
        x += direction
        y += i * 0.036
        for side in [-1, 1]:
            length = rng.uniform(3, 11)
            twig(x, y, direction * length, length * (side * 0.8 + 0.8), rng.randrange(60, 240))


def noise(n):
    lattice = [rng.gauss(0, 1) for _ in range(n * n)]
    for y in range(size):
        a = y * n / size
        r = int(a) * n
        s = (r + n) % (n*n)
        v = a % 1
        v = v*v*(3-2*v)
        for x in range(size):
            b = x * n / size
            i, j = int(b), (int(b)+1) % n
            u = b % 1
            u = u*u*(3-2*u)
            yield ((1-v)*((1-u)*lattice[r+i]+u*lattice[r+j]) +
                   v*((1-u)*lattice[s+i]+u*lattice[s+j]))


def chunk(tag, data):
    return struct.pack('>I', len(data)) + tag + data + struct.pack('>I', zlib.crc32(tag+data))


field = zip(noise(7), noise(18), noise(42), noise(106))
rows = bytearray()
for i, (a, b, c, d) in enumerate(field):
    if i % size == 0:
        rows.append(0)
    rows.extend((min(255,max(0,int(128+35*a+25*b+17*c+12*d))), needles[i], rng.randrange(256)))
out = Path(__file__).resolve().parents[2] / 'assets/stage/snow.png'
out.write_bytes(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>2I5B',size,size,8,2,0,0,0))
                + chunk(b'IDAT', zlib.compress(rows)) + chunk(b'IEND', b''))
