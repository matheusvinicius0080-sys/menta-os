#!/usr/bin/env python3
"""Desenha o logotipo do Menta OS (quadrado arredondado verde com uma folha branca).

Uso: make-logo.py SAIDA.png [TAMANHO]
"""
import math, struct, sys, zlib

def logo(n):
    rad = n * 0.23
    rows = []
    # folha: interseção de dois círculos, girada 45 graus
    R = n * 0.36
    off = n * 0.22
    c = n / 2
    for y in range(n):
        row = bytearray(b'\x00')
        for x in range(n):
            # quadrado arredondado com antisserrilhado simples
            dx = max(rad - x - .5, 0, x + .5 - (n - rad))
            dy = max(rad - y - .5, 0, y + .5 - (n - rad))
            d = math.hypot(dx, dy) - rad
            a = max(0.0, min(1.0, .5 - d))
            t = (x + y) / (2 * n)
            r = int(0x5f + (0x1e - 0x5f) * t)
            g = int(0xe0 + (0x8a - 0xe0) * t)
            b = int(0xa6 + (0x5d - 0xa6) * t)
            # coordenadas giradas
            u = ((x - c) + (y - c)) / math.sqrt(2)
            v = (-(x - c) + (y - c)) / math.sqrt(2)
            d1 = math.hypot(u, v - off) - R
            d2 = math.hypot(u, v + off) - R
            leaf = max(0.0, min(1.0, .5 - max(d1, d2)))
            # nervura central
            vein = max(0.0, min(1.0, (n * 0.012) - abs(v) + .5)) if abs(u) < R * .8 else 0
            leaf = leaf * (1 - vein * .55)
            r = int(r + (255 - r) * leaf)
            g = int(g + (255 - g) * leaf)
            b = int(b + (255 - b) * leaf)
            row += bytes((r, g, b, int(a * 255)))
        rows.append(bytes(row))
    raw = zlib.compress(b''.join(rows), 9)
    ch = lambda t, d: struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
    return b'\x89PNG\r\n\x1a\n' + ch(b'IHDR', struct.pack('>IIBBBBB', n, n, 8, 6, 0, 0, 0)) + ch(b'IDAT', raw) + ch(b'IEND', b'')

if __name__ == '__main__':
    size = int(sys.argv[2]) if len(sys.argv) > 2 else 256
    with open(sys.argv[1], 'wb') as f:
        f.write(logo(size))
