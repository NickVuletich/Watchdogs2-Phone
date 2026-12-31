#!/usr/bin/env python3
"""Builds assets/map/roads.bin, the street graph for offline directions.

    python3 tools/make_roads.py assets/map/sf.pmtiles assets/map/roads.bin

Reads the deepest zoom of a Protomaps street pack with the `pmtiles` command.
Needs no Python packages. One-way rules are not kept, so routes suit walking.

File: 'RDS1', node count, edge count (uint32), then nodes (lon, lat as
int32 x 1e6), then edges: from, to (uint32), kind (uint8), point count (uint8),
points (int32 pairs).
"""
import collections, gzip, json, math, struct, subprocess, sys

KINDS = {"highway": 3, "major_road": 2, "minor_road": 1, "path": 0}


def varint(b, i):
    r = s = 0
    while True:
        c = b[i]; i += 1
        r |= (c & 127) << s
        if c < 128: return r, i
        s += 7


def fields(b):
    i = 0
    while i < len(b):
        k, i = varint(b, i)
        if k & 7 == 0: v, i = varint(b, i)
        elif k & 7 == 2:
            n, i = varint(b, i); v = b[i:i + n]; i += n
        elif k & 7 == 5: v = b[i:i + 4]; i += 4
        else: v = b[i:i + 8]; i += 8
        yield k >> 3, v


def roads(tile):
    for f, layer in fields(tile):
        if f != 3: continue
        parts = collections.defaultdict(list)
        for k, v in fields(layer): parts[k].append(v)
        if parts[1][0] != b"roads": continue
        keys = [x.decode() for x in parts[3]]
        vals = []
        for v in parts[4]:
            kind, x = next(fields(v)); vals.append(x.decode() if kind == 1 else x)
        extent = parts[5][0] if parts[5] else 4096
        for feat in parts[2]:
            d = dict(fields(feat)); tags = []; i = 0
            while i < len(d.get(2, b"")): x, i = varint(d[2], i); tags.append(x)
            t = {keys[a]: vals[b] for a, b in zip(tags[::2], tags[1::2])}
            if t.get("kind") not in KINDS: continue
            if t["kind"] == "path" and t.get("kind_detail") not in ("pedestrian", "footway", "cycleway"): continue
            level = 1 if t.get("is_bridge") else -1 if t.get("is_tunnel") else 0
            g = []; i = 0
            while i < len(d[4]): x, i = varint(d[4], i); g.append(x)
            i = x = y = 0; line = []
            while i < len(g):
                op, n = g[i] & 7, g[i] >> 3; i += 1
                for _ in range(n):
                    if op == 7: continue
                    x += (g[i] >> 1) ^ -(g[i] & 1); y += (g[i + 1] >> 1) ^ -(g[i + 1] & 1); i += 2
                    if op == 1 and line:
                        yield t["kind"], level, [(a / extent, b / extent) for a, b in line]; line = []
                    line.append((x, y))
            if line: yield t["kind"], level, [(a / extent, b / extent) for a, b in line]


def clip(line):
    """Cuts at the tile edge, so the next tile meets it at the same point."""
    out = []
    for (x0, y0), (x1, y1) in zip(line, line[1:]):
        t0, t1 = 0.0, 1.0; dx, dy = x1 - x0, y1 - y0; ok = True
        for p, q in ((-dx, x0), (dx, 1 - x0), (-dy, y0), (dy, 1 - y0)):
            if p == 0:
                if q < 0: ok = False
            elif p < 0: t0 = max(t0, q / p)
            else: t1 = min(t1, q / p)
        if ok and t0 < t1: out.append(((x0 + t0 * dx, y0 + t0 * dy), (x0 + t1 * dx, y0 + t1 * dy)))
    return out


def join(segs, reach):
    """Splits segments where they cross or touch at the same level."""
    cell = collections.defaultdict(list); size = 1 / 24
    for i, (_, _, a, b) in enumerate(segs):
        for cx in range(int(min(a[0], b[0]) / size), int(max(a[0], b[0]) / size) + 1):
            for cy in range(int(min(a[1], b[1]) / size), int(max(a[1], b[1]) / size) + 1): cell[cx, cy].append(i)
    cuts = collections.defaultdict(set)
    for ids in cell.values():
        for n, i in enumerate(ids):
            _, li, a, b = segs[i]; rx, ry = b[0] - a[0], b[1] - a[1]; ln = math.hypot(rx, ry)
            for j in ids[n + 1:]:
                _, lj, c, d = segs[j]; sx, sy = d[0] - c[0], d[1] - c[1]; lm = math.hypot(sx, sy)
                k = rx * sy - ry * sx
                if abs(k) < 1e-3 * ln * lm: continue
                t = ((c[0] - a[0]) * sy - (c[1] - a[1]) * sx) / k
                u = ((c[0] - a[0]) * ry - (c[1] - a[1]) * rx) / k
                et, eu = reach / ln, reach / lm
                if not (-et <= t <= 1 + et and -eu <= u <= 1 + eu): continue
                # Different levels only meet at an end, such as a ramp.
                if li != lj and et < t < 1 - et and eu < u < 1 - eu: continue
                q = (a[0] + t * rx, a[1] + t * ry); cuts[i].add((t, q)); cuts[j].add((u, q))
    for i, (kind, _, a, b) in enumerate(segs):
        line = [a, *(q for _, q in sorted(cuts[i])), b]
        for p, q in zip(line, line[1:]): yield kind, p, q


def simplify(p, tol=4.0):
    if len(p) < 3: return p
    (x0, y0), (x1, y1) = p[0], p[-1]; k = math.cos(math.radians(y0)) * 111320
    ax, ay = (x1 - x0) * k, (y1 - y0) * 110540; n = math.hypot(ax, ay) or 1e-9; best = (0, 0)
    for i, (x, y) in enumerate(p[1:-1], 1):
        px, py = (x - x0) * k, (y - y0) * 110540
        d = abs(ax * py - ay * px) / n if n > 1 else math.hypot(px, py)
        best = max(best, (d, i))
    if best[0] <= tol: return [p[0], p[-1]]
    return simplify(p[:best[1] + 1], tol)[:-1] + simplify(p[best[1]:], tol)


def main(src, dst):
    head = json.loads(subprocess.check_output(["pmtiles", "show", "--header-json", src]))
    z = head["maxzoom"] if "maxzoom" in head else head["max_zoom"]
    w, s, e, n = head["bounds"]; N = 1 << z
    tx = lambda lon: int((lon + 180) / 360 * N)
    ty = lambda lat: int((1 - math.asinh(math.tan(math.radians(lat))) / math.pi) / 2 * N)
    nodes, index = [], {}; adj = collections.defaultdict(dict)

    def node(gx, gy):
        key = (round(gx * 600), round(gy * 600))  # about 1.6 m at zoom 15
        for kx in (0, -1, 1):
            for ky in (0, -1, 1):
                if (key[0] + kx, key[1] + ky) in index: return index[key[0] + kx, key[1] + ky]
        index[key] = len(nodes)
        nodes.append((gx / N * 360 - 180, math.degrees(math.atan(math.sinh(math.pi * (1 - 2 * gy / N))))))
        return index[key]

    segs = []
    for x in range(tx(w), tx(e) + 1):
        for y in range(ty(n), ty(s) + 1):
            raw = subprocess.run(["pmtiles", "tile", src, str(z), str(x), str(y)], capture_output=True).stdout
            if not raw: continue
            if raw[:2] == b"\x1f\x8b": raw = gzip.decompress(raw)
            for kind, level, line in roads(raw):
                for a, b in clip(line): segs.append((kind, level, (x + a[0], y + a[1]), (x + b[0], y + b[1])))
    for kind, p, q in join(segs, 1 / 500):
        a, b = node(*p), node(*q)
        if a != b:
            k = max(KINDS[kind], adj[a].get(b, 0)); adj[a][b] = adj[b][a] = k
    # Keep the largest connected part, so every route has an answer.
    best, seen = [], set()
    for start in list(adj):
        if start in seen: continue
        part, todo = [], [start]; seen.add(start)
        while todo:
            v = todo.pop(); part.append(v)
            for u in adj[v]:
                if u not in seen: seen.add(u); todo.append(u)
        if len(part) > len(best): best = part
    keep = set(best); hubs = [v for v in best if len(adj[v]) != 2]; num = {v: i for i, v in enumerate(hubs)}
    edges, done = [], set()
    for v in hubs:
        for u, k in adj[v].items():
            if (v, u) in done: continue
            path, prev, at = [v, u], v, u
            while at not in num:
                nxt = next(q for q in adj[at] if q != prev); prev, at = at, nxt; path.append(at)
            done.add((v, u)); done.add((path[-1], path[-2]))
            if v == path[-1]: continue
            pts = simplify([nodes[q] for q in path])
            while len(pts) > 257: pts = pts[::2] + pts[-1:]
            edges.append((num[v], num[path[-1]], k, pts[1:-1]))
    with open(dst, "wb") as f:
        f.write(b"RDS1" + struct.pack("<II", len(hubs), len(edges)))
        for v in hubs: f.write(struct.pack("<ii", *(round(c * 1e6) for c in nodes[v])))
        for a, b, k, pts in edges:
            f.write(struct.pack("<IIBB", a, b, k, len(pts)))
            for p in pts: f.write(struct.pack("<ii", *(round(c * 1e6) for c in p)))
    print(f"{len(adj)} points, {len(best)} connected, {len(hubs)} junctions, {len(edges)} edges")


main(*sys.argv[1:3])
