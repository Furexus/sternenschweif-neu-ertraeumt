#!/usr/bin/env python3
"""
nltcodec.py - Kompressionsverfahren der Attic-Engine (Nordlandtrilogie)

Vier Verfahren, alle nachgebaut und verifiziert:

    0   roh
    1   RLE mit Escape 0x7F      7F <count> <value>
    2   PackBits (TIFF/Apple)    signed-char Steuerbyte
    3   LZ ("PP20-artig")        Bitstrom rueckwaerts

Das LZ-Verfahren ist eine Attic-Variante von PowerPacker PP20. Rahmen und
Bitreihenfolge sind identisch, die minimale Match-Laenge ist aber idx+2
statt idx+3. Verifiziert an 2065 Bloecken aus STAR.DAT: alle dekodieren auf
exakt w*h Byte und verbrauchen den Bitstrom bis aufs letzte Bit.

Blockaufbau LZ:
    u32   n            NVF/AIF: len(block)-4     ACE: len(block)+4
    u8[4] offlens      Offset-Bitbreiten fuer idx 0..3
    ...   bitstream    wird rueckwaerts gelesen, 32-Bit-Woerter big-endian
    u8[3] destlen      big-endian
    u8    skip         Bits, die am Anfang verworfen werden
"""

RAW, RLE7F, PACKBITS, LZ = 0, 1, 2, 3


# ---------------------------------------------------------------------------
# RLE mit Escape 0x7F
# ---------------------------------------------------------------------------

def rle7f_decode(data, dest_len):
    out = bytearray()
    i, n = 0, len(data)
    while i < n and len(out) < dest_len:
        if data[i] == 0x7F:
            out += bytes([data[i + 2]]) * data[i + 1]
            i += 3
        else:
            out.append(data[i])
            i += 1
    return bytes(out)


# ---------------------------------------------------------------------------
# PackBits
# ---------------------------------------------------------------------------

def packbits_decode(data, dest_len):
    out = bytearray()
    i, n = 0, len(data)
    while i < n and len(out) < dest_len:
        c = data[i]
        i += 1
        if c < 0x80:
            out += data[i:i + c + 1]
            i += c + 1
        elif c > 0x80:
            out += bytes([data[i]]) * (257 - c)
            i += 1
    return bytes(out)


def packbits_encode(data):
    out = bytearray()
    i, n = 0, len(data)
    while i < n:
        run = 1
        while i + run < n and data[i + run] == data[i] and run < 128:
            run += 1
        if run >= 2:
            out.append(257 - run)
            out.append(data[i])
            i += run
        else:
            j = i
            lit = bytearray()
            while j < n and len(lit) < 128:
                r = 1
                while j + r < n and data[j + r] == data[j] and r < 3:
                    r += 1
                if r >= 3:
                    break
                lit.append(data[j])
                j += 1
            out.append(len(lit) - 1)
            out += lit
            i = j
    return bytes(out)


# ---------------------------------------------------------------------------
# LZ ("PP20-artig")
# ---------------------------------------------------------------------------

def lz_decode(block, expect=None):
    """block = offlens(4) + bitstream + trailer(4)"""
    offlens = block[0:4]
    src = block[4:len(block) - 4]
    tr = block[-4:]
    dest_len = (tr[0] << 16) | (tr[1] << 8) | tr[2]
    skip = tr[3]

    pos = len(src)
    buf = 0
    cnt = 0

    def rd(k):
        nonlocal pos, buf, cnt
        r = 0
        for _ in range(k):
            if cnt == 0:
                pos -= 4
                if pos < 0:
                    raise ValueError("LZ: Bitstrom zu kurz")
                buf = (src[pos] << 24) | (src[pos + 1] << 16) | \
                      (src[pos + 2] << 8) | src[pos + 3]
                cnt = 32
            r = (r << 1) | (buf & 1)
            buf >>= 1
            cnt -= 1
        return r

    out = bytearray(dest_len)
    o = dest_len
    if skip:
        rd(skip)
    while o > 0:
        if rd(1) == 0:
            c = 0
            while True:
                t = rd(2)
                c += t
                if t != 3:
                    break
            for _ in range(c + 1):
                o -= 1
                out[o] = rd(8)
            if o == 0:
                break
        idx = rd(2)
        nb = offlens[idx]
        todo = idx + 1
        if idx == 3:
            if rd(1) == 0:
                nb = 7
            off = rd(nb)
            while True:
                t = rd(3)
                todo += t
                if t != 7:
                    break
        else:
            off = rd(nb)
        for _ in range(todo + 1):
            o -= 1
            out[o] = out[o + off + 1]
    if expect is not None and dest_len != expect:
        raise ValueError("LZ: %d Byte statt %d" % (dest_len, expect))
    return bytes(out)


DEFAULT_OFFLENS = (9, 10, 11, 12)


def lz_encode(data, offlens=DEFAULT_OFFLENS):
    """Erzeugt einen Block, den lz_decode() wieder exakt herstellt."""
    if len(data) >= 1 << 24:
        raise ValueError("LZ: Daten zu gross (max 16 MB)")
    R = data[::-1]
    N = len(R)
    maxd = [1 << b for b in offlens]
    window = max(1 << offlens[3], 1 << 7)

    bits = []                      # in Lesereihenfolge des Decoders

    def put(val, k):
        for i in range(k - 1, -1, -1):
            bits.append((val >> i) & 1)

    def flush_literals(lits, with_flag=True):
        if with_flag:
            bits.append(0)
        c = len(lits) - 1
        while c >= 3:
            put(3, 2)
            c -= 3
        put(c, 2)
        for v in lits:
            put(v, 8)

    # Hash-Ketten ueber 3-Byte-Praefixe
    heads = {}
    prevpos = [-1] * N

    lits = bytearray()
    i = 0
    while i < N:
        best_len, best_d = 0, 0
        if i >= 2:
            key = R[i:i + 3]
            if len(key) == 3:
                cand = heads.get(bytes(key), -1)
                tries = 0
                while cand >= 0 and tries < 96:
                    d = i - cand
                    if d >= window:
                        break
                    L = 0
                    lim = min(N - i, 300)
                    while L < lim and R[cand + L] == R[i + L]:
                        L += 1
                    if L > best_len and _fits(L, d, offlens, maxd):
                        best_len, best_d = L, d
                    cand = prevpos[cand]
                    tries += 1
            # Match der Laenge 2 lohnt sich nur bei kleinem Abstand
            if best_len < 2 and i >= 1:
                for d in range(1, min(i, maxd[0]) + 1):
                    if R[i - d] == R[i] and i + 1 < N and R[i - d + 1] == R[i + 1]:
                        best_len, best_d = 2, d
                        break

        if best_len >= 2:
            L, d = _clamp(best_len, best_d, offlens, maxd)
            if lits:
                flush_literals(lits)
                lits = bytearray()
            else:
                bits.append(1)
            off = d - 1
            if L <= 4:
                idx = L - 2
                put(idx, 2)
                put(off, offlens[idx])
            else:
                put(3, 2)
                if off < 128:
                    bits.append(0)
                    put(off, 7)
                else:
                    bits.append(1)
                    put(off, offlens[3])
                v = L - 5
                while v >= 7:
                    put(7, 3)
                    v -= 7
                put(v, 3)
            for k in range(L):
                if i + k + 2 < N:
                    kk = bytes(R[i + k:i + k + 3])
                    prevpos[i + k] = heads.get(kk, -1)
                    heads[kk] = i + k
            i += L
        else:
            if i + 2 < N:
                kk = bytes(R[i:i + 3])
                prevpos[i] = heads.get(kk, -1)
                heads[kk] = i
            lits.append(R[i])
            i += 1
    if lits:
        flush_literals(lits)

    # Bits in den Puffer schreiben: Leseindex r -> Wort (r//32) vom Ende,
    # Bitposition r%32 (LSB zuerst).
    total = (len(bits) + 31) // 32 * 32
    skip = total - len(bits)
    words = [0] * (total // 32)
    for j, b in enumerate(bits):
        if b:
            r = skip + j          # der Decoder verwirft zuerst skip Bits
            words[r // 32] |= 1 << (r % 32)
    src = bytearray()
    for w in reversed(words):
        src += bytes(((w >> 24) & 0xFF, (w >> 16) & 0xFF,
                      (w >> 8) & 0xFF, w & 0xFF))
    block = bytes(offlens) + bytes(src) + bytes(
        ((N >> 16) & 0xFF, (N >> 8) & 0xFF, N & 0xFF, skip))
    return block


def _fits(L, d, offlens, maxd):
    off = d - 1
    if L == 2:
        return off < maxd[0]
    if L == 3:
        return off < maxd[1]
    if L == 4:
        return off < maxd[2]
    return off < 128 or off < maxd[3]


def _clamp(L, d, offlens, maxd):
    """Laenge ggf. kuerzen, damit sie mit dem Abstand kodierbar bleibt."""
    while L >= 2 and not _fits(L, d, offlens, maxd):
        L -= 1
    return L, d


# ---------------------------------------------------------------------------
# Gemeinsame Ein-/Ausgabe
# ---------------------------------------------------------------------------

def decompress(kind, data, dest_len):
    if kind == RAW:
        return bytes(data[:dest_len])
    if kind == RLE7F:
        return rle7f_decode(data, dest_len)
    if kind == PACKBITS:
        return packbits_decode(data, dest_len)
    if kind == LZ:
        return lz_decode(data, dest_len)
    raise ValueError("unbekanntes Verfahren %r" % kind)


def compress(kind, data, offlens=DEFAULT_OFFLENS):
    if kind == RAW:
        return bytes(data)
    if kind == RLE7F:
        return rle7f_encode(data)
    if kind == PACKBITS:
        return packbits_encode(data)
    if kind == LZ:
        return lz_encode(data, offlens)
    raise ValueError("unbekanntes Verfahren %r" % kind)


def rle7f_encode(data):
    out = bytearray()
    i, n = 0, len(data)
    while i < n:
        v = data[i]
        run = 1
        while i + run < n and data[i + run] == v:
            run += 1
        if run >= 4 or v == 0x7F:
            left = run
            while left > 0:
                k = min(left, 255)
                out += bytes((0x7F, k, v))
                left -= k
            i += run
        else:
            out += bytes([v]) * run
            i += run
    return bytes(out)
