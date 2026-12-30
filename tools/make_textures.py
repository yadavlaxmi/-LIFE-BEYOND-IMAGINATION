#!/usr/bin/env python3
"""Bakes the game's surface maps and skies. Usage: make_textures.py [folder with the two Poly Haven .hdr files]

Surface maps come from seamless procedural noise (no photos). One RGBA image holds everything a
material needs: R, G = normal map, B = roughness, A = ambient occlusion.
Skies are photographed HDRIs, cut at the horizon and with the sun itself dimmed, because the game draws its own.
"""
import os, sys
import numpy as np
from PIL import Image
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "game", "textures")
rng = np.random.default_rng(7)

def noise(n, lo, hi, slope=1.0, stretch=(1, 1)):
    """Seamless noise with detail between lo and hi waves per tile, scaled to 0..1."""
    f = np.fft.fftfreq(n) * n
    fx, fy = np.meshgrid(f * stretch[0], f * stretch[1])
    r = np.hypot(fx, fy)
    amp = np.where((r >= lo) & (r <= hi), 1 / np.maximum(r, 1) ** slope, 0)
    v = np.fft.ifft2(amp * np.exp(2j * np.pi * rng.random((n, n)))).real
    v = (v - v.mean()) / v.std()
    return np.clip(v / 5 + 0.5, 0, 1)

def blur(h, s):
    f = np.fft.fftfreq(h.shape[0])
    g = np.exp(-2 * (np.pi * s) ** 2 * (f[:, None] ** 2 + f[None, :] ** 2))
    return np.fft.ifft2(np.fft.fft2(h) * g).real

def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

def bake(name, h, rough, strength, ao=3.0):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    l = np.sqrt(dx * dx + dy * dy + 1)
    occ = np.clip(1 - ao * np.maximum(blur(h, 5) - h, 0), 0.25, 1)      # Hollows see less of the sky.
    save(name, np.dstack([-dx / l * .5 + .5, dy / l * .5 + .5, np.clip(rough, 0, 1), occ]))

def save(name, a, mip=True):
    Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8), "RGBA").save(f"{OUT}/{name}.png", optimize=True)
    with open(f"{OUT}/{name}.png.import", "w") as f:    # Lossless, and never treated as a two-channel normal map.
        f.write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\nsource_file="res://textures/%s.png"\n\n[params]\n\n'
                'compress/mode=0\ncompress/normal_map=2\nmipmaps/generate=%s\nprocess/fix_alpha_border=false\ndetect_3d/compress_to=0\n' % (name, str(mip).lower()))

def surfaces():
    n = 512
    # Painted plaster: trowel waves, grain and hairline cracks.
    cracks = 1 - smooth(0, .012, np.abs(noise(n, 2, 24, 1.2) - .5))
    cracks *= smooth(.5, .62, noise(n, 1, 6))
    h = .5 * noise(n, 2, 14, 1.4) + .22 * noise(n, 24, 160, .4) - .3 * cracks
    bake("plaster", h, .8 + .3 * (noise(n, 3, 60, .8) - .5), 5)
    # Asphalt: stones pressed into tar, with fine cracks.
    stones = smooth(.45, .72, noise(n, 50, 130, .2))
    cracks = (1 - smooth(0, .01, np.abs(noise(n, 2, 30, 1.1) - .5))) * smooth(.48, .6, noise(n, 1, 5))
    bake("asphalt", .42 * stones + .2 * noise(n, 2, 20) - .5 * cracks, .93 - .22 * stones, 3.2, 2)
    # Trodden soil: clods, pebbles and dust.
    peb = smooth(.66, .74, noise(n, 18, 46, .3))
    bake("soil", .7 * noise(n, 2, 40, 1.1) + .28 * peb + .14 * noise(n, 60, 200, .3), .97 - .25 * peb, 6)
    # Plain random dots. The shaders read them smoothly, which is far cheaper than computing noise per pixel.
    save("noise", np.dstack([rng.random((256, 256)) for _ in range(3)] + [np.ones((256, 256))]), mip=False)
    n = 256
    # Cloth: a visible weave over soft folds.
    y, x = np.mgrid[0:n, 0:n] / n * 2 * np.pi
    weave = .25 * (np.sin(x * 64) * np.sign(np.sin(y * 32)) + np.sin(y * 64) * np.sign(np.sin(x * 32)))
    bake("cloth", .5 + .1 * weave + 1.1 * (noise(n, 1, 7, 1.3, (1, .45)) - .5), .88 + .1 * weave, 4.5, 1.2)
    # Skin: pores and fine lines.
    bake("skin", .5 * noise(n, 40, 110, .2) + .4 * noise(n, 3, 20, 1), .5 + .28 * (noise(n, 2, 40, .7) - .5), 1.1, 1)
    # Hair: long strands along V.
    st = .6 * noise(n, 6, 120, .4, (1, 14)) + .4 * noise(n, 2, 30, .7, (1, 10))
    bake("hair", st, .42 + .35 * (st - .5), 5, 2)

def read_hdr(path):
    d = open(path, "rb").read(); i = d.index(b"\n\n") + 2; j = d.index(b"\n", i)
    q = d[i:j].split(); H, W = int(q[1]), int(q[3]); p = j + 1; out = np.zeros((H, W, 4), np.uint8)
    for y in range(H):
        assert d[p] == 2 and d[p + 1] == 2; p += 4
        for c in range(4):
            x = 0
            while x < W:
                k = d[p]; p += 1
                if k > 128: out[y, x:x + k - 128, c] = d[p]; p += 1; x += k - 128
                else: out[y, x:x + k, c] = np.frombuffer(d, np.uint8, k, p); p += k; x += k
    return out[..., :3].astype(np.float32) * np.ldexp(1.0, out[..., 3].astype(int) - 136)[..., None]

def write_hdr(path, a):
    m = np.maximum(a.max(2), 1e-9); f, e = np.frexp(m)
    b = np.dstack([np.clip(a * (f * 256 / m)[..., None], 0, 255), np.where(m > 1e-8, e + 128, 0)]).astype(np.uint8)
    with open(path, "wb") as o: o.write(b"#?RADIANCE\nFORMAT=32-bit_rle_rgbe\n\n-Y %d +X %d\n" % a.shape[:2] + b.tobytes())

def sky(src, name, level):
    a = read_hdr(src); H, W = a.shape[:2]; lum = a @ np.array([.21, .72, .07], np.float32)
    y, x = np.unravel_index(np.argmax(lum), lum.shape)
    print(f"{name}: sun at height {90 - (y + .5) * 180 / H:.0f} degrees")
    a = np.roll(a, W // 2 - x, 1)[:H // 2 + H // 32]          # Sun in the middle column; nothing below the horizon.
    a *= level / np.median(lum[:H // 2])
    m = a.max(2, keepdims=True); a *= np.where(m > 2, (2 + 2 * (1 - np.exp(-(m - 2) / 6))) / np.maximum(m, 1e-9), 1)
    write_hdr(f"{OUT}/{name}.hdr", a)
    with open(f"{OUT}/{name}.hdr.import", "w") as f:
        f.write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\nsource_file="res://textures/%s.hdr"\n\n[params]\n\ncompress/mode=3\nmipmaps/generate=false\ndetect_3d/compress_to=0\n' % name)

os.makedirs(OUT, exist_ok=True)
surfaces()
if len(sys.argv) > 1:
    sky(sys.argv[1] + "/kloofendal_48d_partly_cloudy_puresky_2k.hdr", "sky_day", .34)
    sky(sys.argv[1] + "/belfast_sunset_puresky_2k.hdr", "sky_dusk", .3)
