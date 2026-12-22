#!/usr/bin/env python3
"""Gera os papéis de parede do Menta OS (PNG, sem dependências externas).

Uso: make-wallpapers.py PASTA_DE_SAIDA [LARGURA ALTURA]
Cada fundo é uma soma de manchas radiais suaves sobre um degradê,
o mesmo desenho dos fundos da versão web.
"""
import math, struct, sys, zlib, os

def hexrgb(h):
    h = h.lstrip('#')
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))

# nome: (degradê início, degradê fim, ângulo, [(cor, cx, cy, raio_x, raio_y, força)])
WALLS = {
    'aurora': ('#5fd3a3', '#14614e', 160, [('#a8f0cf', .10, .00, 1.2, .8, .9), ('#2bb3a0', 1.0, .3, .9, .7, .8), ('#0d5c4a', .4, 1.1, 1.2, .9, .9)]),
    'oceano': ('#3aa0e8', '#122a6b', 170, [('#9be3ff', .2, .1, 1.0, .7, .9), ('#1b3f9e', .9, .8, 1.1, .8, .8)]),
    'amanhecer': ('#f06d8c', '#ffd59a', 180, [('#ffd27a', .5, 1.05, .9, .6, .9), ('#ff8a7a', .0, .0, .9, .8, .8)]),
    'floresta': ('#12392f', '#050f0c', 170, [('#2f7f6a', .7, .1, .8, .6, .8), ('#07261f', .0, 1.0, 1.0, .8, .8)]),
    'grafite': ('#3a3f47', '#0f1114', 160, [('#6b7280', .15, .1, .9, .7, .8), ('#111317', 1.0, 1.0, 1.0, .8, .8)]),
}

def render(spec, w, h):
    a, b, ang, blobs = spec
    a, b = hexrgb(a), hexrgb(b)
    blobs = [(hexrgb(c), cx, cy, rx, ry, k) for c, cx, cy, rx, ry, k in blobs]
    th = math.radians(ang - 90)
    dx, dy = math.cos(th), math.sin(th)
    rows = []
    for y in range(h):
        v = y / (h - 1)
        row = bytearray(b'\x00')
        for x in range(w):
            u = x / (w - 1)
            t = min(1, max(0, (u - .5) * dx + (v - .5) * dy + .5))
            r, g, bl = (a[i] + (b[i] - a[i]) * t for i in range(3))
            for (cr, cg, cb), cx, cy, rx, ry, k in blobs:
                d = math.hypot((u - cx) / rx, (v - cy) / ry)
                m = k * max(0.0, 1 - d) ** 1.6
                r += (cr - r) * m
                g += (cg - g) * m
                bl += (cb - bl) * m
            # leve granulado para evitar faixas no degradê
            n = ((x * 7919 + y * 104729) % 7) - 3
            row += bytes((max(0, min(255, int(r + n))), max(0, min(255, int(g + n))), max(0, min(255, int(bl + n)))))
        rows.append(bytes(row))
    raw = zlib.compress(b''.join(rows), 9)
    chunk = lambda t, d: struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
    return b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0)) + chunk(b'IDAT', raw) + chunk(b'IEND', b'')

def main():
    out = sys.argv[1]
    w, h = (int(sys.argv[2]), int(sys.argv[3])) if len(sys.argv) > 3 else (1920, 1080)
    os.makedirs(out, exist_ok=True)
    for name, spec in WALLS.items():
        path = os.path.join(out, name + '.png')
        if not os.path.exists(path):
            with open(path, 'wb') as f:
                f.write(render(spec, w, h))
        print(path)

if __name__ == '__main__':
    main()
