#!/usr/bin/env python3
"""Count the pixels of one colour in a PNG, optionally inside a region.

    pixel_count.py PATH R G B [--tol N] [--region X0,Y0,X1,Y1]

The region is in fractions of the image (0..1, origin top left, X1/Y1
exclusive); the default is the whole frame. A colour matches when every channel
is within `--tol` (default 0) of the wanted one. Reads the PNG with the standard
library only (8-bit greyscale, RGB, grey+alpha or RGBA, all five row filters),
so the hosted runner needs no image package for the count.

Exit: 0 with the count on stdout; 2 when the file is not a readable 8-bit PNG.
"""

import struct
import sys
import zlib


def read_png(path):
    """The image as (width, height, channels, rows of raw bytes)."""
    with open(path, "rb") as handle:
        data = handle.read()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError("not a PNG")
    at = 8
    idat = b""
    width = height = depth = colour = None
    while at < len(data):
        length, kind = struct.unpack(">I4s", data[at : at + 8])
        at += 8
        body = data[at : at + length]
        at += length + 4  # the CRC
        if kind == b"IHDR":
            width, height, depth, colour = struct.unpack(">IIBB", body[:10])
            if body[10] != 0 or body[11] != 0:
                raise ValueError("interlaced PNGs are not read")
        elif kind == b"IDAT":
            idat += body
        elif kind == b"IEND":
            break
    channels = {0: 1, 2: 3, 4: 2, 6: 4}.get(colour or -1)
    if depth != 8 or channels is None or not width or not height:
        raise ValueError("only 8-bit greyscale/RGB/grey-alpha/RGBA PNGs are read")
    raw = zlib.decompress(idat)
    stride = width * channels
    rows = []
    previous = bytearray(stride)
    at = 0
    for _ in range(height):
        kind = raw[at]
        at += 1
        row = bytearray(raw[at : at + stride])
        at += stride
        if kind == 1:
            for x in range(channels, stride):
                row[x] = (row[x] + row[x - channels]) & 0xFF
        elif kind == 2:
            for x in range(stride):
                row[x] = (row[x] + previous[x]) & 0xFF
        elif kind == 3:
            for x in range(stride):
                left = row[x - channels] if x >= channels else 0
                row[x] = (row[x] + ((left + previous[x]) >> 1)) & 0xFF
        elif kind == 4:
            for x in range(stride):
                a = row[x - channels] if x >= channels else 0
                b = previous[x]
                c = previous[x - channels] if x >= channels else 0
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                near = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                row[x] = (row[x] + near) & 0xFF
        elif kind != 0:
            raise ValueError(f"unknown row filter {kind}")
        rows.append(row)
        previous = row
    return width, height, channels, rows


def count(path, wanted, tolerance, region):
    """Pixels within `tolerance` of `wanted` inside `region` (fractions)."""
    width, height, channels, rows = read_png(path)
    x0, y0, x1, y1 = region
    left, right = int(x0 * width), int(x1 * width)
    top, bottom = int(y0 * height), int(y1 * height)
    found = 0
    for y in range(top, bottom):
        row = rows[y]
        for x in range(left, right):
            at = x * channels
            if channels < 3:
                pixel = (row[at],) * 3
            else:
                pixel = (row[at], row[at + 1], row[at + 2])
            if all(abs(pixel[i] - wanted[i]) <= tolerance for i in range(3)):
                found += 1
    return found


def main(argv):
    if len(argv) < 5:
        print(__doc__.strip().splitlines()[2].strip(), file=sys.stderr)
        return 2
    path = argv[1]
    wanted = (int(argv[2]), int(argv[3]), int(argv[4]))
    tolerance = 0
    region = (0.0, 0.0, 1.0, 1.0)
    rest = argv[5:]
    while rest:
        flag = rest.pop(0)
        if flag == "--tol" and rest:
            tolerance = int(rest.pop(0))
        elif flag == "--region" and rest:
            region = tuple(float(v) for v in rest.pop(0).split(","))
            if len(region) != 4:
                print("--region takes X0,Y0,X1,Y1", file=sys.stderr)
                return 2
        else:
            print(f"unknown argument {flag}", file=sys.stderr)
            return 2
    try:
        print(count(path, wanted, tolerance, region))
    except (OSError, ValueError, zlib.error) as error:
        print(f"pixel_count: {error}", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
