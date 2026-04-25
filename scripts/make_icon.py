#!/usr/bin/env python3
import os
import struct
import zlib


def chunk(kind, data):
    return (
        struct.pack(">I", len(data))
        + kind
        + data
        + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)
    )


def write_png(path, size):
    rows = []
    center = (size - 1) / 2.0
    radius = size * 0.44
    inner_radius = size * 0.25

    for y in range(size):
        row = bytearray([0])
        for x in range(size):
            dx = x - center
            dy = y - center
            dist = (dx * dx + dy * dy) ** 0.5
            alpha = 255 if dist <= radius else 0

            if alpha == 0:
                row.extend((0, 0, 0, 0))
                continue

            t = max(0.0, min(1.0, (y / max(1, size - 1))))
            r = int(36 + 16 * (1 - t))
            g = int(92 + 88 * (1 - t))
            b = int(138 + 82 * t)

            if abs(dx) < size * 0.055 or abs(dy) < size * 0.055:
                r, g, b = 245, 248, 252

            if dist < inner_radius and abs(dx) > size * 0.08 and abs(dy) > size * 0.08:
                r = int(r * 0.58)
                g = int(g * 0.58)
                b = int(b * 0.58)

            edge = radius - dist
            if edge < 2:
                alpha = max(0, min(255, int(alpha * edge / 2)))

            row.extend((r, g, b, alpha))
        rows.append(bytes(row))

    raw = b"".join(rows)
    png = (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(raw, 9))
        + chunk(b"IEND", b"")
    )

    with open(path, "wb") as f:
        f.write(png)


def main():
    out_dir = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "Resources", "AppIcon.iconset"))
    os.makedirs(out_dir, exist_ok=True)

    sizes = [
        ("icon_16x16.png", 16),
        ("icon_16x16@2x.png", 32),
        ("icon_32x32.png", 32),
        ("icon_32x32@2x.png", 64),
        ("icon_128x128.png", 128),
        ("icon_128x128@2x.png", 256),
        ("icon_256x256.png", 256),
        ("icon_256x256@2x.png", 512),
        ("icon_512x512.png", 512),
        ("icon_512x512@2x.png", 1024),
    ]

    for name, size in sizes:
        write_png(os.path.join(out_dir, name), size)


if __name__ == "__main__":
    main()
