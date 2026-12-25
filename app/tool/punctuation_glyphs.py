"""Makes assets/map/glyphs/NotoSans/8192-8447.pbf, the curly quotes and dashes
of the map labels, out of the plain ones in 0-255.pbf (Noto Sans, OFL).
Without that file the map engine drops every label that has one of them."""

import os

here = os.path.join(os.path.dirname(__file__), "../assets/map/glyphs/NotoSans/")
same = {0x2018: 39, 0x2019: 39, 0x201C: 34, 0x201D: 34, 0x2010: 45, 0x2011: 45, 0x2013: 45, 0x2014: 45, 0x2022: 183}


def read(b, o):
    r = s = 0
    while True:
        x = b[o]
        o += 1
        r |= (x & 127) << s
        s += 7
        if x < 128:
            return r, o


def write(n):
    out = b""
    while n > 127:
        out += bytes([n & 127 | 128])
        n >>= 7
    return out + bytes([n])


def fields(b):
    o = 0
    while o < len(b):
        k, o = read(b, o)
        if k & 7 == 2:
            n, o = read(b, o)
            yield k >> 3, b[o : o + n]
            o += n
        else:
            v, o = read(b, o)
            yield k >> 3, v


def part(k, v):
    return write(k << 3 | 2) + write(len(v)) + v if isinstance(v, bytes) else write(k << 3) + write(v)


stack = next(v for k, v in fields(open(here + "0-255.pbf", "rb").read()) if k == 1)
name = next(v for k, v in fields(stack) if k == 1)
glyphs = {dict(fields(v))[1]: v for k, v in fields(stack) if k == 3}
out = part(1, name) + part(2, b"8192-8447")
for new, old in sorted(same.items()):
    out += part(3, b"".join(part(k, new if k == 1 else v) for k, v in fields(glyphs[old])))
open(here + "8192-8447.pbf", "wb").write(part(1, out))
print(len(same), "glyphs")
