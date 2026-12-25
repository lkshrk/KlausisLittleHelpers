"""The 8-yard walkability mask of Data/Maps/Terrain.lua, stored where it differs from the coarse region grid."""
import numpy as np

from paths import DIGITS

FINE = 2
NEED = 2
PER = 4
LONG = len(DIGITS) - 1


def number(n):
    """One character under LONG, else the LONG character and two more."""
    if n < LONG:
        return DIGITS[n]
    if n >= len(DIGITS) ** 2:
        raise SystemExit(f"a run of {n} coarse cells does not fit three characters")
    return DIGITS[LONG] + DIGITS[n // len(DIGITS)] + DIGITS[n % len(DIGITS)]


def digits(v, count):
    out = []
    for _ in range(count):
        out.append(DIGITS[v % len(DIGITS)])
        v //= len(DIGITS)
    return "".join(reversed(out))


def packed(values):
    """Five characters for two 16-bit masks, three for a last single one."""
    out = [digits(a + b * 65536, 5) for a, b in zip(values[0::2], values[1::2])]
    if len(values) % 2:
        out.append(digits(values[-1], 3))
    return "".join(out)


def rows(lab, coarse):
    """Per coarse row (run lengths of cells alike and unlike the coarse grid, starting alike; the unlike cells' masks).

    A fine cell is FINE by FINE grid cells and open with NEED of them walkable; a coarse cell holds PER by PER fine
    cells, bit row * PER + column. A cell alike the coarse grid is all open on a region and all closed off one.
    """
    nr, nc = coarse.shape
    side = FINE * PER
    cells = (lab[:nr * side, :nc * side] > 0).reshape(nr * PER, FINE, nc * PER, FINE).sum((1, 3)) >= NEED
    bits = cells.reshape(nr, PER, nc, PER).transpose(0, 2, 1, 3).reshape(nr, nc, PER * PER)
    masks = (bits * (1 << np.arange(PER * PER))).sum(2)
    unlike = masks != np.where(coarse > 0, (1 << PER * PER) - 1, 0)
    out = []
    for r in range(nr):
        row = unlike[r]
        if not row.any():
            out.append(("", ""))
            continue
        cut = np.flatnonzero(np.r_[True, row[1:] != row[:-1], True])
        lengths = np.diff(cut).tolist()
        if row[0]:
            lengths = [0] + lengths
        if len(lengths) % 2:
            lengths.pop()
        out.append(("".join(number(n) for n in lengths), packed(masks[r][row].tolist())))
    return out
