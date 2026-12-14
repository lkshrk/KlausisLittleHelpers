"""Reads root ADT tiles into one height, hole, area, water and liquid type grid of 128 x 128 cells per tile."""
import struct

import numpy as np

import liquid
from extract import chunks

TILE = 1600.0 / 3.0
CELL = TILE / 128
HIRES_HOLES = 0x10000
OUTER = np.array([r * 17 + c for r in range(9) for c in range(9)])
INNER = np.array([r * 17 + 9 + c for r in range(8) for c in range(8)])
LOW_HOLES = np.repeat(np.repeat(np.arange(16).reshape(4, 4), 2, 0), 2, 1)


def mcvt(data, o, size):
    so = o + 128
    end = o + size
    while so + 8 <= end:
        tag = data[so:so + 4][::-1].decode("latin1")
        n = struct.unpack_from("<I", data, so + 4)[0]
        if tag == "MCVT":
            return np.frombuffer(data, "<f4", 145, so + 8)
        so += 8 + n
    return None


def read(tiles, folder):
    tx0 = min(t[0] for t in tiles)
    ty0 = min(t[1] for t in tiles)
    nr = (max(t[1] for t in tiles) - ty0 + 1) * 128
    nc = (max(t[0] for t in tiles) - tx0 + 1) * 128
    outer = np.full((nr + 1, nc + 1), np.nan, np.float32)
    inner = np.full((nr, nc), np.nan, np.float32)
    hole = np.zeros((nr, nc), bool)
    area = np.zeros((nr, nc), np.int32)
    water = np.full((nr, nc), np.nan, np.float32)
    kind = np.zeros((nr, nc), np.uint16)
    for tx, ty, fid in tiles:
        data = (folder / f"{fid}.bin").read_bytes()
        for tag, o, size in chunks(data):
            if tag == "MH2O":
                tr, tc = (ty - ty0) * 128, (tx - tx0) * 128
                liquid.read(data, o, water[tr:tr + 128, tc:tc + 128], kind[tr:tr + 128, tc:tc + 128])
            if tag != "MCNK":
                continue
            flags, ix, iy = struct.unpack_from("<3I", data, o)
            r0 = (ty - ty0) * 128 + iy * 8
            c0 = (tx - tx0) * 128 + ix * 8
            if flags & HIRES_HOLES:
                bits = np.unpackbits(np.frombuffer(data, np.uint8, 8, o + 0x14)[:, None], axis=1, bitorder="little")
                hole[r0:r0 + 8, c0:c0 + 8] = bits.astype(bool)
            else:
                low = struct.unpack_from("<H", data, o + 0x3C)[0]
                hole[r0:r0 + 8, c0:c0 + 8] = (low >> LOW_HOLES) & 1 == 1
            area[r0:r0 + 8, c0:c0 + 8] = struct.unpack_from("<I", data, o + 0x34)[0]
            v = mcvt(data, o, size)
            if v is None:
                continue
            z = v + struct.unpack_from("<f", data, o + 0x70)[0]
            outer[r0:r0 + 9, c0:c0 + 9] = z[OUTER].reshape(9, 9)
            inner[r0:r0 + 8, c0:c0 + 8] = z[INNER].reshape(8, 8)
    return {"outer": outer, "inner": inner, "hole": hole, "area": area, "water": water, "liquid": kind, "origin": (tx0, ty0)}
