"""Placed building (WMO) and doodad (M2) models: their placements with rotation and their collision triangles in world space."""
import math
import struct

import numpy as np

import extract
import tools

EDGE = 32 * 1600 / 3
WALKABLE = 50
NO_COLLISION = 0x04
M2_COLLISION = 0xD8
M2_VERTICES = 0x3C


def placements(folder, ids):
    """(kind, file id, position, rotation in degrees, scale, placed box or None) of every placement, each once."""
    seen, out = set(), []
    for i in ids:
        data = (folder / f"{i}.bin").read_bytes()
        for tag, o, size in extract.chunks(data):
            if tag == "MODF":
                for k in range(0, size, 64):
                    v = struct.unpack_from("<2I3f3f6f4H", data, o + k)
                    if ("wmo", v[1]) not in seen:
                        seen.add(("wmo", v[1]))
                        out.append(("wmo", v[0], v[2:5], v[5:8], v[17] / 1024 if v[14] & 4 else 1.0, v[8:14]))
            if tag == "MDDF":
                for k in range(0, size, 36):
                    v = struct.unpack_from("<2I3f3f2H", data, o + k)
                    if ("m2", v[1]) not in seen:
                        seen.add(("m2", v[1]))
                        out.append(("m2", v[0], v[2:5], v[5:8], v[8] / 1024, None))
    return out


def fetch(cx, folder, file_id):
    extract.fetch(cx, tools.storage(), folder, [file_id])
    return (folder / f"{file_id}.bin").read_bytes()


def wmo_groups(cx, folder, root):
    """One (n, 3, 3) array of collision triangles per group of the building, in model space."""
    data = fetch(cx, folder, root)
    count, ids = 0, []
    for tag, o, size in extract.chunks(data):
        if tag == "MOHD":
            count = struct.unpack_from("<I", data, o + 4)[0]
        if tag == "GFID":
            ids = list(struct.unpack_from(f"<{size // 4}I", data, o))[:count]
    for group in ids:
        if not group:
            continue
        d = fetch(cx, folder, group)
        vertices = indices = flags = None
        for tag, o, size in extract.chunks(d):
            if tag != "MOGP":
                continue
            for inner, o2, s2 in extract.chunks(d[o + 68:o + size]):
                at = o + 68 + o2
                if inner == "MOVT":
                    vertices = np.frombuffer(d, "<f4", s2 // 4, at).reshape(-1, 3)
                if inner == "MOVI":
                    indices = np.frombuffer(d, "<u2", s2 // 2, at).reshape(-1, 3)
                if inner == "MOPY":
                    flags = np.frombuffer(d, "u1", s2, at).reshape(-1, 2)
        if vertices is None or indices is None:
            continue
        keep = np.ones(len(indices), bool)
        if flags is not None and len(flags) == len(indices):
            keep = (flags[:, 0] & NO_COLLISION) == 0
        yield vertices[indices[keep]].astype(np.float64)


def m2_triangles(cx, folder, file_id):
    """The doodad's collision triangles in model space, and whether it has a collision mesh at all."""
    d = fetch(cx, folder, file_id)
    at = d.find(b"MD20")
    nt, ot, nv, ov = struct.unpack_from("<4I", d, at + M2_COLLISION)
    if nt and nv:
        v = np.frombuffer(d, "<f4", nv * 3, at + ov).reshape(-1, 3)
        t = np.frombuffer(d, "<u2", nt, at + ot)
        return v[t[:len(t) // 3 * 3].reshape(-1, 3)].astype(np.float64), True
    n, o = struct.unpack_from("<2I", d, at + M2_VERTICES)
    v = np.frombuffer(d, "u1", n * 48, at + o).reshape(-1, 48)[:, :12].copy().view("<f4").reshape(-1, 3)
    return v[:len(v) // 3 * 3].reshape(-1, 3, 3).astype(np.float64), False


def _turn(axis, degrees):
    c, s = math.cos(math.radians(degrees)), math.sin(math.radians(degrees))
    if axis == "x":
        return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
    if axis == "y":
        return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])


def place(triangles, position, rotation, scale=1.0):
    """Model space (z up) to (world x, world y, height), the frame of maps.Frame.cell."""
    m = _turn("y", rotation[1] - 270) @ _turn("z", -rotation[0]) @ _turn("x", rotation[2] - 90)
    v = (triangles.reshape(-1, 3) * scale) @ m.T
    out = np.empty_like(v)
    out[:, 0] = (EDGE - position[0]) + v[:, 0]
    out[:, 1] = (EDGE - position[2]) + v[:, 2]
    out[:, 2] = position[1] + v[:, 1]
    return out.reshape(-1, 3, 3)


def flat(triangles):
    """Which triangles lie under the walkable slope, whichever way they face (the winding is not reliable)."""
    n = np.cross(triangles[:, 1] - triangles[:, 0], triangles[:, 2] - triangles[:, 0])
    size = np.linalg.norm(n, axis=1)
    level = np.abs(n[:, 2]) / np.maximum(size, 1e-9)
    return (size > 1e-6) & (level > math.cos(math.radians(WALKABLE))), (size > 1e-6) & (level < 0.5)


def samples(triangles, spacing):
    """Points on the triangles no farther apart than spacing."""
    if not len(triangles):
        return np.zeros((0, 3))
    a, b, c = triangles[:, 0], triangles[:, 1], triangles[:, 2]
    edge = np.maximum(np.linalg.norm(b - a, axis=1), np.maximum(np.linalg.norm(c - a, axis=1), np.linalg.norm(c - b, axis=1)))
    steps = np.maximum(1, np.ceil(edge / spacing)).astype(int)
    out = []
    for k in np.unique(steps):
        t = triangles[steps == k]
        i, j = np.meshgrid(np.arange(k + 1), np.arange(k + 1), indexing="ij")
        keep = i + j <= k
        u, v = (i[keep] / k)[None, :, None], (j[keep] / k)[None, :, None]
        out.append((t[:, None, 0] + u * (t[:, 1] - t[:, 0])[:, None] + v * (t[:, 2] - t[:, 0])[:, None]).reshape(-1, 3))
    return np.concatenate(out)
