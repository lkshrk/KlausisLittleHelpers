"""Reads the _tex0 terrain tiles and marks the fine cells the game paints with a road texture."""
import struct

import numpy as np

import extract
import tools

ROADS = {
    186766: "aeriepeaksrockroadbase", 186772: "aeriepeakstrolltile", 188542: "alphahyjalroad", 186802: "alteracrockroadbase",
    186813: "arathihighlandscityfloor", 186839: "ashenvaleroad", 186883: "ashzararoad", 186918: "barrensroad01",
    188911: "blastedlandsroad", 186939: "burningsteppsbrick01", 186962: "burningsteppsspireroad01", 186975: "darkshoreroad",
    187000: "desolacecracks", 187035: "durotarroad", 187046: "duskwallowbrickfloor", 187066: "duskwallowstoneroad",
    187074: "duskwoodcobblestone", 187073: "duskwoodcobblestone2", 188727: "eastplaguedroadbase", 187100: "elwynncobblestonebase",
    187104: "elwynncobblestonedock", 187106: "elwynncobblestonedockdirt", 188478: "felwoodroad", 188508: "feralasroad",
    304640: "gn_cobblestonef", 304663: "gn_cobblestoneg", 304665: "gn_cobblestoneh", 188566: "ironforgerock06road2",
    188584: "kalidardarnroad", 188598: "kalidarroad", 188610: "lochmodanbrickroadbase", 188665: "mullgoreroad01",
    365792: "orgrim_road_01", 188763: "redridgerockroadbase", 188796: "silverpineroad", 188818: "stranglethorncobblestoneroad",
    188854: "swampsorrowsstoneroad07", 188964: "tirisfallstoneroad01", 188982: "westfallcobblestonebase", 189026: "wetlandsroad01",
    189030: "winterspringdirt", 189071: "zulgurubroad01",
}
SHARE = 0.2
MIN_CELLS = 8
PIXELS = 16
SIDE = 64
HAS_ALPHA = 0x100
PACKED = 0x200
TEX_FIELD = 3


def tex_ids(folder, wdt):
    data = (folder / f"{wdt}.bin").read_bytes()
    out = []
    for tag, o, _ in extract.chunks(data):
        if tag == "MAID":
            for ty in range(64):
                for tx in range(64):
                    v = struct.unpack_from("<8I", data, o + (ty * 64 + tx) * 32)
                    if v[0] and v[TEX_FIELD]:
                        out.append((tx, ty, v[TEX_FIELD]))
    return out


def inner(data, o, end):
    while o + 8 <= end:
        yield data[o:o + 4][::-1].decode("latin1"), o + 8, struct.unpack_from("<I", data, o + 4)[0]
        o += 8 + struct.unpack_from("<I", data, o + 4)[0]


def alpha(data, o, flags):
    if not flags & PACKED:
        return np.frombuffer(data, np.uint8, SIDE * SIDE, o).reshape(SIDE, SIDE)
    out = np.empty(SIDE * SIDE, np.uint8)
    n = 0
    while n < len(out):
        head = data[o]
        o += 1
        count = min(head & 0x7F, len(out) - n)
        if head & 0x80:
            out[n:n + count] = data[o]
            o += 1
        else:
            out[n:n + count] = np.frombuffer(data, np.uint8, count, o)
            o += count
        n += count
    return out.reshape(SIDE, SIDE)


def painted(data, layers, mcal, ids):
    """The alpha pixels of one chunk whose strongest layer is a road texture, or None."""
    road = np.array([t < len(ids) and ids[t] in ROADS for t, _, _, _ in layers])
    if not road.any():
        return None
    upper = [alpha(data, mcal + off, flags).astype(np.float32) if flags & HAS_ALPHA and mcal is not None
             else np.zeros((SIDE, SIDE), np.float32) for _, flags, off, _ in layers[1:]]
    base = np.clip(255 - sum(upper), 0, 255) if upper else np.full((SIDE, SIDE), 255, np.float32)
    return road[np.argmax(np.stack([base] + upper), axis=0)]


def tile(data):
    """Road share of each fine cell of one tile, 64 x 64."""
    per = SIDE // PIXELS
    out = np.zeros((16 * per, 16 * per), np.float32)
    ids, index = [], 0
    for tag, o, size in extract.chunks(data):
        if tag == "MDID":
            ids = struct.unpack_from(f"<{size // 4}I", data, o)
        if tag != "MCNK":
            continue
        layers, mcal = [], None
        for sub, so, ss in inner(data, o, o + size):
            if sub == "MCLY":
                layers = [struct.unpack_from("<4I", data, so + 16 * k) for k in range(ss // 16)]
            if sub == "MCAL":
                mcal = so
        mask = painted(data, layers, mcal, ids) if layers else None
        if mask is not None:
            r, c = (index // 16) * per, (index % 16) * per
            out[r:r + per, c:c + per] = mask.reshape(per, PIXELS, per, PIXELS).mean((1, 3))
        index += 1
    return out


def strips(mask):
    """Drops the 8-connected pieces under MIN_CELLS cells."""
    seen = np.zeros(mask.shape, bool)
    out = np.zeros(mask.shape, bool)
    rows, cols = mask.shape
    for r, c in zip(*(v.tolist() for v in np.nonzero(mask))):
        if seen[r, c]:
            continue
        seen[r, c] = True
        piece, at = [(r, c)], 0
        while at < len(piece):
            y, x = piece[at]
            at += 1
            for yy in range(max(y - 1, 0), min(y + 2, rows)):
                for xx in range(max(x - 1, 0), min(x + 2, cols)):
                    if mask[yy, xx] and not seen[yy, xx]:
                        seen[yy, xx] = True
                        piece.append((yy, xx))
        if len(piece) >= MIN_CELLS:
            ys, xs = zip(*piece)
            out[ys, xs] = True
    return out


def mask(build, cx, spec, origin, shape):
    """Fine cells (two grid cells a side) painted as road, on the frame of the height grid."""
    folder = tools.CACHE / build / "tiles" / str(spec["instance"])
    found = tex_ids(folder, spec["wdt"])
    fetched = extract.fetch(cx, tools.storage(), folder, [t[2] for t in found])
    cache = tools.CACHE / build / f"roads-{spec['instance']}-{tools.source_hash('roads.py', 'extract.py')}.npz"
    if cache.exists() and not fetched:
        with np.load(cache) as z:
            return z["road"]
    tx0, ty0 = origin
    share = np.zeros((shape[0] // 2, shape[1] // 2), np.float32)
    for tx, ty, fid in found:
        r, c = (ty - ty0) * 64, (tx - tx0) * 64
        if 0 <= r < share.shape[0] and 0 <= c < share.shape[1]:
            share[r:r + 64, c:c + 64] = tile((folder / f"{fid}.bin").read_bytes())
    road = strips(share >= SHARE)
    cache.parent.mkdir(parents=True, exist_ok=True)
    np.savez(cache, road=road)
    return road
