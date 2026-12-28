"""Generates icon.tga (the addon-list and window icon), ring.tga (round a route's nodes on the maps) and the CurseForge logo. Pure Python, no dependencies.

    python tools/make_icon.py     # writes icon.tga and ring.tga next to the .toc, and media/logo.png (512x512)

The same dark tile and amber ring as Quest Mob Tracker's, with a herb in the middle. Drawn on a 64x64 grid.
"""
import math
import struct
import zlib
from pathlib import Path

GRID = 64
SS = 4  # supersampling per axis

BG = (14, 17, 23)
RIM = (130, 92, 32)
AMBER = (255, 184, 64)
LEAF = (92, 200, 92)
LEAF_LIGHT = (140, 228, 120)
LEAF_DARK = (22, 70, 34)

# leaves, from the stem to the tip, with their half-width
LEAVES = [((0, 7.5), (-13.0, -1.5), 4.0), ((0, 7.5), (13.0, -1.5), 4.0), ((0, 5.0), (0, -14.0), 4.9)]
STEM = ((0, 3.0), (0, 14.0), 1.3)


def inside_round_rect(x, y, r, inset=0.0):
    lo, hi = inset, GRID - inset
    cx, cy = min(max(x, lo + r), hi - r), min(max(y, lo + r), hi - r)
    return lo <= x <= hi and lo <= y <= hi and (x - cx) ** 2 + (y - cy) ** 2 <= r * r


def along(px, py, a, b):
    """Position along a-b (0 to 1), signed distance to its side, and its length."""
    vx, vy = b[0] - a[0], b[1] - a[1]
    n = math.hypot(vx, vy)
    return ((px - a[0]) * vx + (py - a[1]) * vy) / (n * n), ((px - a[0]) * vy - (py - a[1]) * vx) / n, n


def leaf(px, py, a, b, w, grow):
    """None outside the leaf, else the signed distance to its middle vein."""
    t, side, n = along(px, py, a, b)
    e = grow / n
    if not -e <= t <= 1 + e:
        return None
    u = (t + e) / (1 + 2 * e)
    # widest a little below the middle, pointed at the tip
    return side if abs(side) <= (w + grow) * math.sin(math.pi * u ** 0.85) ** 0.8 else None


def stem(px, py, grow):
    a, b, w = STEM
    t, side, _ = along(px, py, a, b)
    t = min(max(t, 0), 1)
    return math.hypot(px - a[0] - (b[0] - a[0]) * t, py - a[1] - (b[1] - a[1]) * t) <= w + grow


def sample(x, y):
    """Returns (r, g, b) for a point, or None if transparent."""
    if not inside_round_rect(x, y, 11):
        return None
    dx, dy = x - GRID / 2, y - GRID / 2
    d = math.hypot(dx, dy)
    color = BG if inside_round_rect(x, y, 9, inset=2.0) else RIM
    if 18.5 <= d <= 22:
        color = AMBER
    if (abs(dx) <= 1.6 and 24.5 <= abs(dy) <= 29) or (abs(dy) <= 1.6 and 24.5 <= abs(dx) <= 29):
        color = AMBER
    if stem(dx, dy, 1.1):
        color = LEAF_DARK
    if stem(dx, dy, 0):
        color = LEAF
    for a, b, w in LEAVES:
        if leaf(dx, dy, a, b, w, 1.1) is not None:
            color = LEAF_DARK
        side = leaf(dx, dy, a, b, w, 0)
        if side is not None:
            color = LEAF_DARK if abs(side) < 0.45 else (LEAF_LIGHT if side < 0 else LEAF)
    return color


def ring(x, y):
    """A white ring, coloured by the addon."""
    return (255, 255, 255) if 23 <= math.hypot(x - GRID / 2, y - GRID / 2) <= 30 else None


def render(size, sample=sample):
    k, rows = GRID / size, []
    for py in range(size):
        row = []
        for px in range(size):
            hits = [c for sy in range(SS) for sx in range(SS)
                    if (c := sample((px + (sx + 0.5) / SS) * k, (py + (sy + 0.5) / SS) * k))]
            if hits:
                row.append(tuple(round(sum(c[i] for c in hits) / len(hits)) for i in range(3))
                           + (round(255 * len(hits) / SS ** 2),))
            else:
                row.append((0, 0, 0, 0))
        rows.append(row)
    return rows


def write_tga(path, rows):
    n = len(rows)
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, n, n, 32, 8 | 0x20)
    path.write_bytes(header + b"".join(struct.pack("BBBB", b, g, r, a) for row in rows for (r, g, b, a) in row))


def write_png(path, rows):
    def chunk(tag, body):
        return struct.pack(">I", len(body)) + tag + body + struct.pack(">I", zlib.crc32(tag + body) & 0xFFFFFFFF)

    n = len(rows)
    raw = b"".join(b"\x00" + bytes(v for px in row for v in px) for row in rows)
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", n, n, 8, 6, 0, 0, 0))
                     + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


if __name__ == "__main__":
    root = Path(__file__).resolve().parent.parent
    (root / "media").mkdir(exist_ok=True)
    small = render(64)
    write_tga(root / "icon.tga", small)
    write_tga(root / "ring.tga", render(32, ring))
    write_png(root / "media" / "logo.png", render(512))
    print("wrote icon.tga, ring.tga and media/logo.png")
