"""Reads the MH2O chunk of a root ADT tile into a surface height (NaN for dry cells) and a liquid type per cell."""
import struct

import numpy as np

HEIGHT_FORMATS = (0, 1, 3)
MAGMA = "2"
LAVA_NAMES = ("magma", "lava")


def lava_types(rows):
    return sorted(int(r["ID"]) for r in rows
                  if r["SoundBank"] == MAGMA and any(word in r["Name"].lower() for word in LAVA_NAMES))


def surface(data, o, lvf, level, width, height, vertex):
    if not vertex or lvf not in HEIGHT_FORMATS:
        return np.full((height, width), level, np.float32)
    grid = np.frombuffer(data, "<f4", (width + 1) * (height + 1), o + vertex).reshape(height + 1, width + 1)
    return (grid[:-1, :-1] + grid[:-1, 1:] + grid[1:, :-1] + grid[1:, 1:]) / 4


def read(data, o, out, kind):
    for index in range(256):
        instances, layers, _ = struct.unpack_from("<3I", data, o + index * 12)
        r0, c0 = index // 16 * 8, index % 16 * 8
        for k in range(layers):
            liquid, lvf, level, _, x, y, width, height, exists, vertex = struct.unpack_from(
                "<HHffBBBBII", data, o + instances + k * 24)
            wet = np.ones((height, width), bool)
            if exists:
                bits = np.frombuffer(data, np.uint8, (width * height + 7) // 8, o + exists)
                wet = np.unpackbits(bits, bitorder="little")[:width * height].reshape(height, width).astype(bool)
            top = np.where(wet, surface(data, o, lvf, level, width, height, vertex), np.nan)
            part = out[r0 + y:r0 + y + height, c0 + x:c0 + x + width]
            above = wet & ~(part >= top)
            kind[r0 + y:r0 + y + height, c0 + x:c0 + x + width][above] = liquid
            part[:] = np.fmax(part, top)
