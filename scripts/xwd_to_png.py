#!/usr/bin/env python3
"""Zero-dependency X11 XWD (24/32-bit ZPixmap TrueColor) to PNG converter."""
import struct
import sys
import zlib
from pathlib import Path


def write_rgb_png(out_path: Path, width: int, height: int, rgb_rows: list):
    raw = bytearray()
    for row in rgb_rows:
        raw.append(0)
        raw.extend(row)

    def chunk(tag: bytes, payload: bytes) -> bytes:
        crc = zlib.crc32(tag + payload) & 0xFFFFFFFF
        return struct.pack(">I", len(payload)) + tag + payload + struct.pack(">I", crc)

    with open(out_path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n")
        f.write(chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)))
        f.write(chunk(b"IDAT", zlib.compress(bytes(raw), 6)))
        f.write(chunk(b"IEND", b""))


def convert_xwd_to_png(xwd_path: Path, png_path: Path):
    data = xwd_path.read_bytes()
    if len(data) < 100:
        raise ValueError("Invalid XWD file (too small)")
    (
        hdr_size, file_ver, pix_fmt, pix_depth, width, height, xoff,
        byte_order, bitmap_unit, bit_order, bitmap_pad, bpp, bpl,
        vis_class, rmask, gmask, bmask
    ) = struct.unpack_from(">17I", data, 0)
    if file_ver != 7 or pix_fmt != 2 or bpp not in (24, 32):
        raise ValueError(f"Unsupported XWD format: ver={file_ver}, fmt={pix_fmt}, bpp={bpp}")
    ncolors = struct.unpack_from(">I", data, 76)[0]
    pixel_offset = hdr_size + ncolors * 12
    step = bpp // 8

    def mask_shift(mask: int) -> int:
        s = 0
        while mask and (mask & 1) == 0:
            mask >>= 1
            s += 1
        return s

    rshift = mask_shift(rmask or 0xFF0000)
    gshift = mask_shift(gmask or 0x00FF00)
    bshift = mask_shift(bmask or 0x0000FF)
    rows = []
    for y in range(height):
        row_start = pixel_offset + y * bpl
        row_rgb = bytearray(width * 3)
        for x in range(width):
            p = row_start + x * step
            if step == 4:
                val = struct.unpack_from(">I" if byte_order == 1 else "<I", data, p)[0]
            else:
                b0, b1, b2 = data[p], data[p + 1], data[p + 2]
                val = (b0 << 16 | b1 << 8 | b2) if byte_order == 1 else (b2 << 16 | b1 << 8 | b0)
            row_rgb[x * 3] = (val >> rshift) & 0xFF
            row_rgb[x * 3 + 1] = (val >> gshift) & 0xFF
            row_rgb[x * 3 + 2] = (val >> bshift) & 0xFF
        rows.append(row_rgb)

    png_path.parent.mkdir(parents=True, exist_ok=True)
    write_rgb_png(png_path, width, height, rows)
    return width, height


if __name__ == "__main__":
    if len(sys.argv) != 3:
        print("Usage: xwd_to_png.py <in.xwd> <out.png>", file=sys.stderr)
        sys.exit(1)
    w, h = convert_xwd_to_png(Path(sys.argv[1]), Path(sys.argv[2]))
    print(f"Converted {sys.argv[1]} -> {sys.argv[2]} ({w}x{h})")
