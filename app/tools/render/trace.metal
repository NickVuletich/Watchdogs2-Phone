#include <metal_stdlib>
using namespace metal;

constant int SCENE [[function_constant(0)]];

struct Params {
  uint2 size;
  uint frame, flags;
  float4 eye, at, set, color;
};

struct Mat {
  float3 base;
  float rough;   // of the specular part
  float metal;
  float coat;    // strength of the clear layer
  float3 glow;
};

static inline Mat mat(float3 b, float r = .5, float m = 0, float c = .5) { return Mat{b, r, m, c, float3(0)}; }

// Shapes --------------------------------------------------------------------
static inline float smin(float a, float b, float k) {
  float h = max(k - abs(a - b), 0.0) / k;
  return min(a, b) - h * h * k * .25;
}
static inline float smax(float a, float b, float k) { return -smin(-a, -b, k); }
static inline float box(float3 p, float3 b, float r = 0) {
  float3 q = abs(p) - b + r;
  return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0) - r;
}
static inline float box2(float2 p, float2 b, float r = 0) {
  float2 q = abs(p) - b + r;
  return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}
static inline float capsule(float3 p, float3 a, float3 b, float r) {
  float3 pa = p - a, ba = b - a;
  return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0)) - r;
}
/// Round cone from a (radius ra) to b (radius rb). Close enough for small differences.
static inline float limb(float3 p, float3 a, float3 b, float ra, float rb) {
  float3 pa = p - a, ba = b - a;
  float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
  return length(pa - ba * h) - mix(ra, rb, h);
}
static inline float ell(float3 p, float3 r) {
  float k0 = length(p / r), k1 = length(p / (r * r));
  return k0 * (k0 - 1) / max(k1, 1e-5);
}
/// Cylinder along z.
static inline float cylZ(float3 p, float r, float h, float e = 0) {
  float2 d = float2(length(p.xy) - r, abs(p.z) - h) + e;
  return min(max(d.x, d.y), 0.0) + length(max(d, 0.0)) - e;
}
static inline float cylY(float3 p, float r, float h, float e = 0) { return cylZ(p.xzy, r, h, e); }
static inline float cylX(float3 p, float r, float h, float e = 0) { return cylZ(p.zyx, r, h, e); }
static inline float torusZ(float3 p, float R, float r) { return length(float2(length(p.xy) - R, p.z)) - r; }
static inline float torusY(float3 p, float R, float r) { return torusZ(p.xzy, R, r); }
static inline float2 rot(float2 p, float a) {
  float c = cos(a), s = sin(a);
  return float2(c * p.x - s * p.y, s * p.x + c * p.y);
}
static inline float seg(float2 p, float2 a, float2 b) {
  float2 pa = p - a, ba = b - a;
  return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}
/// Smooth curve through points sorted by x.
template <int N> static float curve(float x, constant float2 (&p)[N]) {
  if (x <= p[0].x) return p[0].y;
  if (x >= p[N - 1].x) return p[N - 1].y;
  int i = 0;
  while (i < N - 2 && x > p[i + 1].x) i++;
  float2 a = p[i], b = p[i + 1];
  float h = b.x - a.x, t = (x - a.x) / h, s = (b.y - a.y) / h;
  float m0 = i > 0 ? (b.y - p[i - 1].y) / (b.x - p[i - 1].x) : s;
  float m1 = i < N - 2 ? (p[i + 2].y - a.y) / (p[i + 2].x - a.x) : s;
  float t2 = t * t, t3 = t2 * t;
  return (2 * t3 - 3 * t2 + 1) * a.y + (t3 - 2 * t2 + t) * h * m0 + (3 * t2 - 2 * t3) * b.y + (t3 - t2) * h * m1;
}
/// Signed distance to a polygon.
template <int N> static float poly(float2 p, constant float2 (&v)[N]) {
  float d = dot(p - v[0], p - v[0]), s = 1;
  for (int i = 0, j = N - 1; i < N; j = i, i++) {
    float2 e = v[j] - v[i], w = p - v[i], b = w - e * clamp(dot(w, e) / dot(e, e), 0.0, 1.0);
    d = min(d, dot(b, b));
    bool3 c = bool3(p.y >= v[i].y, p.y < v[j].y, e.x * w.y > e.y * w.x);
    if (all(c) || !any(c)) s = -s;
  }
  return s * sqrt(d);
}
static inline float hash21(float2 p) { return fract(sin(dot(p, float2(127.1, 311.7))) * 43758.5453); }
static inline float hash31(float3 p) { return fract(sin(dot(p, float3(127.1, 311.7, 74.7))) * 43758.5453); }
static float noise3(float3 p) {
  float3 i = floor(p), f = fract(p);
  f = f * f * (3 - 2 * f);
  return mix(mix(mix(hash31(i), hash31(i + float3(1, 0, 0)), f.x), mix(hash31(i + float3(0, 1, 0)), hash31(i + float3(1, 1, 0)), f.x), f.y),
             mix(mix(hash31(i + float3(0, 0, 1)), hash31(i + float3(1, 0, 1)), f.x), mix(hash31(i + float3(0, 1, 1)), hash31(i + float3(1, 1, 1)), f.x), f.y), f.z);
}

// A scene file provides these:
//   float map(float3 p)                    distance to the nearest surface
//   Mat look(float3 p, float3 n, Params)   its material
//   float3 sky(float3 d, Params)           light from outside
//   float4 haze(Params)                    colour and thickness of the air
//   constant bool CATCH                    true: invisible ground at y = 0 that only takes shadow
//   constant bool BACKDROP                 true: the sky is part of the picture
//   constant float FAR, STRIDE; constant int STEPS
//SCENES

// Tracing --------------------------------------------------------------------
struct Rng {
  uint s;
  float next() {
    s = s * 747796405u + 2891336453u;
    uint w = ((s >> ((s >> 28u) + 4u)) ^ s) * 277803737u;
    return float((w >> 22u) ^ w) * 2.3283064365e-10;
  }
};

static float march(float3 o, float3 d, float tmax) {
  float t = .002;
  for (int i = 0; i < STEPS && t < tmax; i++) {
    float r = map(o + d * t);
    if (r < .0004 * max(1.0, t * .25)) return t;
    t += r * STRIDE;
  }
  return -1;
}
static float3 slope(float3 p) {
  const float e = .0007;
  const float2 k = float2(1, -1);
  return normalize(k.xyy * map(p + k.xyy * e) + k.yyx * map(p + k.yyx * e) + k.yxy * map(p + k.yxy * e) + k.xxx * map(p + k.xxx * e));
}
static float3 around(float3 n, float2 u, float power) {
  float c = pow(1 - u.x, 1 / (power + 1)), s = sqrt(max(0.0, 1 - c * c)), f = 6.2831853 * u.y;
  float3 t = normalize(abs(n.y) < .99 ? cross(n, float3(0, 1, 0)) : cross(n, float3(1, 0, 0))), b = cross(n, t);
  return normalize(t * (s * cos(f)) + b * (s * sin(f)) + n * c);
}

kernel void trace(device float4 *light [[buffer(0)]], device float4 *shade [[buffer(1)]],
                  constant Params &P [[buffer(2)]], uint2 id [[thread_position_in_grid]]) {
  Rng r{(id.x * 1973u + id.y * 9277u + P.frame * 26699u) | 1u};
  r.next();
  uint at = id.y * P.size.x + id.x;
  float2 uv = (float2(id) + float2(r.next(), r.next()) - .5 * float2(P.size)) / float(P.size.y);
  // The camera walks around the object. Lights stay with the camera.
  float cy = cos(P.set.x), sy = sin(P.set.x);
  float3x3 turn = float3x3(float3(cy, 0, -sy), float3(0, 1, 0), float3(sy, 0, cy));
  float3 eye = P.eye.xyz, fw = normalize(P.at.xyz - eye), rt = normalize(cross(fw, float3(0, 1, 0))), up = cross(rt, fw);
  float z = .5 / tan(P.set.y * .00872665);
  float3 d = normalize(rt * uv.x - up * uv.y + fw * z);
  float3 o = turn * eye;
  float3x3 back = transpose(turn);
  d = turn * d;

  float3 sum = 0, thr = 1;
  float cover = 0;
  float2 ground = 0;
  float seen = 0, far = FAR;
  for (int b = 0; b < 6; b++) {
    float t = march(o, d, FAR);
    if (CATCH && b == 0 && d.y < -1e-4) {
      float g = -o.y / d.y;
      if (g > 0 && g < FAR && (t < 0 || g < t)) {
        float3 q = o + d * g;
        float3 l = around(float3(0, 1, 0), float2(r.next(), r.next()), 1);
        float e = dot(sky(back * l, P), float3(.3, .6, .1)) + .02;
        ground = float2(march(q + float3(0, .003, 0), l, 8) > 0 ? e : 0, e);
        seen = 1;
        break;
      }
    }
    if (t < 0) {
      if (b > 0 || BACKDROP) {
        if (b == 0) cover = 1;
        float3 s = sky(back * d, P);
        // The ground is there for reflections, as a plain floor.
        if (CATCH && d.y < 0) s = FLOOR;
        sum += thr * min(s, 12.0);
      }
      break;
    }
    cover = 1;
    if (b == 0) far = t;
    float3 p = o + d * t, n = slope(p);
    if (dot(n, d) > 0) n = -n;
    Mat m = look(p, n, P);
    sum += thr * m.glow;
    float cosi = clamp(dot(-d, n), 0.0, 1.0), fres = pow(1 - cosi, 5.0);
    // Clear layer, then metal, then matt.
    float pc = m.coat * (.04 + .96 * fres);
    float u = r.next();
    float3 nd;
    if (u < pc) {
      nd = reflect(d, around(n, float2(r.next(), r.next()), 60000));
    } else {
      float pm = m.metal;
      if (r.next() < pm) {
        float pw = 2 / max(m.rough * m.rough * m.rough * m.rough, 1e-5) - 2;
        nd = reflect(d, around(n, float2(r.next(), r.next()), pw));
        thr *= mix(m.base, float3(1), fres);
      } else {
        nd = around(n, float2(r.next(), r.next()), 1);
        thr *= m.base;
      }
    }
    if (dot(nd, n) <= 0) nd = normalize(nd - 2 * dot(nd, n) * n);
    o = p + n * .0016;
    d = nd;
    if (b > 2) {
      float q = max(thr.x, max(thr.y, thr.z));
      if (r.next() > q) break;
      thr /= max(q, 1e-3);
    }
  }
  sum = min(sum, 5.0);
  float4 hz = haze(P);
  if (hz.w > 0 && cover > 0 && far < FAR) sum = mix(sum, hz.rgb, 1 - exp(-far * hz.w));
  light[at] += float4(sum * cover, cover);
  shade[at] += float4(ground, seen, 1);
}
