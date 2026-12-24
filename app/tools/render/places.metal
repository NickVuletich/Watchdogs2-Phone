// Small models of the places in Photo Scout. One unit is about ten metres.
// Real landmarks are simplified from general knowledge, not from photographs.
constant bool CATCH = false;
constant bool BACKDROP = true;
constant float FAR = 90;
constant float STRIDE = .72;
constant int STEPS = 260;
constant float3 FLOOR = float3(.2);

enum { FERRY, COIT, PALACE, DOLORES, CITYHALL, TWINPEAKS, ALAMO, LOMBARD, BALLPARK, PAGODA, DEYOUNG, CONSERVATORY, LANDSEND, OCEANBEACH,
       FORTPOINT, DRAGONGATE, GRACE, PYRAMID, MISSION, BERNAL, TILES, BALMY, CABLECAR, EXPLORE, PRESS, RELAY, GARAGE, TOWER, DOCK };
enum { GRASS, PAVE, WATER, STONE, BRICK, WALL, GLASS, ROOF, RED, WOOD, LEAF, METAL, COPPER, SAND, MURAL, HOUSE, WHITE, DARK, LIT, TILE, GOLD, CITY, GREENROOF, TRUNK, ROCK };
/// Light: 0 day, 1 golden evening, 2 night, 3 fog.
static constexpr constant int LIGHT[29] = {1, 0, 1, 0, 0, 2, 1, 0, 1, 0, 1, 0, 1, 1, 3, 2, 0, 0, 1, 1, 0, 0, 0, 1, 2, 2, 2, 2, 3};
#define T_ LIGHT[SCENE]

static inline float2 U(float2 a, float2 b) { return a.x < b.x ? a : b; }
static inline float2 M(float d, int m) { return float2(d, m); }
static inline float rep(float x, float s) { return x - s * round(x / s); }
static inline float repN(float x, float s, float n) { return x - s * clamp(round(x / s), -n, n); }
/// Roof along x: a prism.
static inline float prism(float3 p, float3 b) {
  float2 n = normalize(float2(b.y, b.z));
  return max(max(dot(float2(p.y, abs(p.z)), n) - b.y * n.x, -p.y), abs(p.x) - b.x);
}
/// Opening with a round top, in the xy plane.
static inline float arc(float2 p, float w, float h) { return p.y > h ? length(p - float2(0, h)) - w : max(abs(p.x) - w, -p.y); }

static float2 tree(float3 p, float h, float r) {
  float2 o = M(capsule(p, float3(0), float3(0, h, 0), .05 * r + .02), TRUNK);
  float3 q = p - float3(0, h + r * .45, 0);
  float d = length(q * float3(1, 1.12, 1)) - r * (.80 + .42 * noise3(p * 3.1 / r + h * 7));
  return U(o, M(d * .7, LEAF));
}
static float2 palm(float3 p, float h) {
  float2 o = M(capsule(p, float3(0), float3(0, h, 0), .045), TRUNK);
  float3 q = p - float3(0, h, 0);
  float a = atan2(q.z, q.x), w = 6.2831853 / 9, r = length(q.xz);
  a = (fract(a / w + .5) - .5) * w;
  float3 f = float3(r * cos(a), q.y, r * sin(a));
  float y = f.y - .20 * sin(f.x * 3.2) + .50 * f.x * f.x;
  float d = max(max(abs(y) - .012, abs(f.z) - .11 * (1 - f.x / .85) * (.55 + .45 * step(.4, fract(f.x * 16)))), f.x - .82);
  return U(o, M(min(d * .6, length(q) - .09), LEAF));
}
static float2 cypress(float3 p, float h) {
  // Bent by the wind.
  p.x -= .16 * p.y * p.y;
  float2 o = M(capsule(p, float3(0), float3(0, h, 0), .06), TRUNK);
  for (int i = 0; i < 4; i++) {
    float3 q = p - float3(.24 * i - .1, h * (.62 + .14 * i), .10 * sin(i * 2.4));
    o = U(o, M((ell(q, float3(.62 - .07 * i, .15, .42)) - .13 * noise3(p * 7)) * .7, LEAF));
  }
  return o;
}
static float hillY(float2 p) {
  switch (SCENE) {
    case COIT: return 1.7 * exp(-dot(p, p) * .055) - .25 + .06 * noise3(float3(p * 1.3, 1));
    case DOLORES: return .09 * max(0.0, p.y + 1.5) + .05 * noise3(float3(p * .7, 2));
    case TWINPEAKS: return 3.0 * exp(-(p.x + 4.2) * (p.x + 4.2) * .09 - p.y * p.y * .06) + 3.5 * exp(-(p.x - 3.4) * (p.x - 3.4) * .08 - (p.y + 1.5) * (p.y + 1.5) * .07) + .10 * noise3(float3(p * 1.6, 3)) - .1;
    case ALAMO: return -.03 * max(0.0, p.y - 1.0) + .02 * noise3(float3(p * 2, 1));
    case LANDSEND: { float e = p.x * .55 + p.y * .25 + 1.6 * noise3(float3(p * .34, 7)); return 2.1 * smoothstep(-.9, .5, e) * (1 + .12 * noise3(float3(p * 2.2, 2))) - .35; }
    case BERNAL: return 1.9 * exp(-p.x * p.x * .035 - (p.y - .5) * (p.y - .5) * .07) + .07 * noise3(float3(p * 1.5, 4)) - .2;
    default: return 0;
  }
}
/// A city far away: boxes on a grid. Safe to march because every step stays inside its cell.
static float2 skyline(float3 p, float cell, float tall, float2 mid) {
  float2 id = round(p.xz / cell);
  float d = 9;
  for (int i = -1; i <= 1; i++) for (int j = -1; j <= 1; j++) {
    float2 c = id + float2(i, j);
    if (c.y * cell > mid.y + 7.0) continue;
    float h = hash21(c), g = exp(-dot((c * cell - mid) / tall, (c * cell - mid) / tall) * .10);
    float2 q = p.xz - c * cell;
    float H = tall * (.10 + h * h * g);
    d = min(d, box(float3(q.x, p.y - H, q.y), float3(cell * (.26 + .12 * h), H, cell * (.26 + .12 * fract(h * 7))), .01));
  }
  return M(d, CITY);
}
static float2 house(float3 p, float w, float h, float k) {
  // A painted house: bay window, gable, steps.
  float2 o = M(box(p - float3(0, h * .5, 0), float3(w, h * .5, .75)), HOUSE);
  o = U(o, M(prism((p - float3(0, h, .05)).zyx * float3(1, 1, 1), float3(.82, .52, w + .05)), HOUSE));
  o = U(o, M(max(prism((p - float3(0, h + .05, .02)).zyx, float3(.88, .56, w + .10)), -prism((p - float3(0, h - .02, .05)).zyx, float3(.99, .52, w + .05))), ROOF));
  float3 b = p - float3(-w * .38, h * .40, .80);
  float bay = max(box(b, float3(w * .48, h * .40, .16)), dot(float2(abs(b.x), b.z), normalize(float2(1, 1))) - w * .36);
  o = U(o, M(bay, HOUSE));
  for (int i = 0; i < 3; i++) o = U(o, M(box(p - float3(0, h * (.02 + .47 * i) + .02, .10), float3(w + .025, .022, .80 + (i < 2 ? .0 : .03))), WHITE));
  o = U(o, M(box(p - float3(w * .55, .16, 1.05), float3(w * .28, .16 - .10 * smoothstep(-.1, .35, p.z - 1.0), .32)), STONE));
  o = U(o, M(max(abs(length(p.xy - float2(0, h + .20)) - .085) - .012, p.z - .84), WHITE));
  return o;
}
static float2 dome(float3 p, float r, int m) { return M(max(length(p) - r - .006 * abs(sin(atan2(p.x, p.z) * 12)), -p.y), m); }

static float2 scene(float3 p) {
  float2 o = M(p.y, PAVE);
  switch (SCENE) {
    case FERRY: {
      float3 b = p - float3(0, .75, 0);
      float w = box(b, float3(7.5, .75, .8));
      w = max(w, -max(arc(float2(repN(p.x, .62, 11), p.y - .08), .20, .66), .72 - p.z));
      o = U(o, M(w, WALL));
      o = U(o, M(box(p - float3(0, 1.54, 0), float3(7.6, .05, .9)), STONE));
      o = U(o, M(prism(p - float3(0, 1.58, 0), float3(7.4, .35, .75)), ROOF));
      o = U(o, M(box(p - float3(0, .6, 0), float3(7.3, .5, .70)), LIT));
      // Tower.
      float3 t = p - float3(0, 0, .2);
      float tw = box(t - float3(0, 2.3, 0), float3(.55, 2.3, .55));
      o = U(o, M(tw, WALL));
      float cl = max(length(t.xy - float2(0, 3.65)) - .40, abs(t.z) - .575);
      cl = min(cl, max(length(t.zy - float2(0, 3.65)) - .40, abs(t.x) - .575));
      o = U(o, M(cl, WHITE));
      float2 hd = t.xy - float2(0, 3.65);
      o = U(o, M(max(min(seg(hd, 0, float2(-.16, .16)), seg(hd, 0, float2(.05, .29))) - .022, abs(t.z) - .60), DARK));
      o = U(o, M(max(abs(length(hd) - .40) - .03, abs(t.z) - .60), STONE));
      o = U(o, M(box(t - float3(0, 4.55, 0), float3(.66, .06, .66)), STONE));
      float up = max(box(t - float3(0, 4.95, 0), float3(.42, .40, .42)), -min(arc(float2(rep(t.x, .28), t.y - 4.62), .075, .42), 9.0));
      o = U(o, M(up, WALL));
      o = U(o, M(box(t - float3(0, 5.38, 0), float3(.50, .05, .50)), STONE));
      o = U(o, M(cylY(t - float3(0, 5.68, 0), .26, .28), WALL));
      o = U(o, M(max(length(t.xz) - .30 * (1 - (t.y - 5.95) / .6), max(5.95 - t.y, t.y - 6.5)) * .8, ROOF));
      o = U(o, M(capsule(t, float3(0, 6.4, 0), float3(0, 7.1, 0), .018), METAL));
      for (int i = 0; i < 2; i++) { float3 q = p - float3(0, 0, 2.6 + i * 2.2); q.x = repN(q.x - .9 * i, 1.8, 3); o = U(o, palm(q, 1.7)); }
      break;
    }
    case COIT: {
      o = M((p.y - hillY(p.xz)) * .6, GRASS);
      float3 t = p - float3(0, 1.35, 0);
      float a = atan2(t.x, t.z), r = length(t.xz);
      float c = max(r - .48 - .014 * abs(cos(a * 12)), abs(t.y - 2.3) - 2.3);
      float2 g = float2((fract(a * 8 / 6.2831853) - .5) * r * 6.2831853 / 8, t.y);
      c = max(c, -max(arc(g - float2(0, 3.7), .11, .42), .30 - r));
      c = max(c, -max(arc((float2(fract(a * 16 / 6.2831853) - .5, t.y - 4.33) * float2(.19, 1)), .045, .10), .30 - r));
      o = U(o, M(c, WHITE));
      o = U(o, M(max(r - .53, abs(t.y - 3.56) - .035), WHITE));
      o = U(o, M(max(max(r - .40, abs(t.y - 4.70) - .12), -max(r - .34, 4.6 - t.y)), WHITE));
      o = U(o, M(box(t - float3(0, .16, 0), float3(.85, .20, .85)), WHITE));
      for (int i = 0; i < 9; i++) {
        float2 q = float2(sin(i * 2.39996), cos(i * 2.39996)) * (1.7 + .42 * i);
        o = U(o, tree(p - float3(q.x, hillY(q) - .05, q.y), .20, .55 + .2 * hash21(q)));
      }
      o = U(o, skyline(p - float3(0, -.3, -12), .8, 2.6, float2(-4, -6)));
      break;
    }
    case PALACE: {
      o = M(p.y + (p.z > 1.9 ? .10 : 0), p.z > 1.95 ? WATER : GRASS);
      float r = length(p.xz), a = atan2(p.x, p.z), w = 6.2831853 / 8;
      float k = (fract(a / w + .5) - .5) * w;
      float2 s = float2(sin(k), cos(k)) * r;
      float body = max(r * cos(k) - 1.45, abs(p.y - 1.25) - 1.25);
      body = max(body, -max(arc(float2(s.x, p.y - .02), .36, 1.45), .4 - r));
      body = max(body, -max(r - 1.10, p.y - 2.3));
      o = U(o, M(body, SAND));
      // Pairs of columns.
      float2 c = float2(abs(s.x) - .50, s.y - 1.60);
      o = U(o, M(max(length(c) - .088 + .008 * abs(sin(atan2(c.x, c.y) * 8)), abs(p.y - 1.12) - 1.0), COPPER));
      o = U(o, M(max(box2(c, float2(.13)), abs(abs(p.y - 1.10) - 1.02) - .07), SAND));
      o = U(o, M(max(r * cos(k) - 1.76, abs(p.y - 2.36) - .17), SAND));
      o = U(o, M(max(r * cos(k) - 1.84, abs(p.y - 2.52) - .035), SAND));
      o = U(o, M(max(r * cos(k) - 1.45, abs(p.y - 2.74) - .20), SAND));
      o = U(o, dome((p - float3(0, 2.90, 0)) * float3(1, 1.15, 1), 1.38, RED));
      // Long colonnade behind.
      float3 q = p - float3(0, 0, -2.4);
      q.x = abs(q.x);
      float ang = q.x * .10;
      q.z -= -q.x * ang * .6 + .3;
      float3 l = float3(rep(q.x - 2.9, .7), q.y, q.z);
      float in = max(2.6 - q.x, q.x - 9.0);
      o = U(o, M(max(length(l.xz) - .085, max(p.y - 1.55, in)), COPPER));
      o = U(o, M(max(box(q - float3(5.8, 1.66, 0), float3(3.3, .13, .20)), in), SAND));
      for (int i = 0; i < 6; i++) {
        float3 t = p - float3((i - 2.5) * 2.4 + (i > 2 ? 1.4 : -1.4), 0, -3.8 + .8 * (i % 2));
        o = U(o, tree(t, .6, 1.0 + .3 * (i % 3)));
      }
      break;
    }
    case DOLORES: {
      o = M((p.y - hillY(p.xz)) * .8, GRASS);
      float path = abs(p.x + .8 * sin(p.z * .5) - 1.0) - .28;
      if (path < 0) o.y = PAVE;
      for (int i = 0; i < 6; i++) {
        float2 q = float2(-6.5 + i * 2.6 + .8 * (i % 2), -2.5 - 1.6 * (i % 3));
        o = U(o, palm(p - float3(q.x, hillY(q), q.y), 1.7 + .25 * (i % 3)));
      }
      o = U(o, tree(p - float3(-3.9, hillY(float2(-3.9, 1.8)), 1.8), .55, .95));
      o = U(o, tree(p - float3(4.7, hillY(float2(4.7, .8)), .8), .45, .8));
      for (int i = 0; i < 5; i++) {
        float2 q = float2(-1.6 + i * .62, 3.0 + .7 * (i % 2));
        o = U(o, M(box(p - float3(q.x, hillY(q) + .012, q.y), float3(.20, .012, .13)), i % 2 ? MURAL : RED));
        o = U(o, M(ell(p - float3(q.x + .05, hillY(q) + .08, q.y), float3(.05, .09, .05)), i % 2 ? HOUSE : DARK));
      }
      o = U(o, skyline(p - float3(3, -1.2, -15), .95, 4.2, float2(1, -6)));
      break;
    }
    case CITYHALL: {
      float w = box(p - float3(0, .75, 0), float3(5.6, .75, 1.3));
      o = M(p.y, p.z > 2.2 && abs(p.x) > .8 ? GRASS : PAVE);
      o = U(o, M(w, WALL));
      o = U(o, M(box(p - float3(0, 1.54, 0), float3(5.72, .06, 1.42)), STONE));
      o = U(o, M(box(p - float3(0, 1.85, 0), float3(1.7, .35, 1.1)), WALL));
      o = U(o, M(max(length(float2(repN(p.x, .42, 6), p.z - 1.50)) - .070, abs(p.y - .92) - .55), WHITE));
      o = U(o, M(box(p - float3(0, 1.52, 1.45), float3(2.85, .08, .20)), STONE));
      o = U(o, M(prism((p - float3(0, 1.60, 1.35)).zyx, float3(.22, .42, 1.5)), STONE));
      o = U(o, M(box(p - float3(0, .12, 1.75), float3(2.9, .28 - .30 * smoothstep(1.3, 2.3, p.z), .55)), STONE));
      float r = length(p.xz), a = atan2(p.x, p.z);
      o = U(o, M(max(r - .92, abs(p.y - 2.75) - .60), WALL));
      float k = (fract(a * 16 / 6.2831853) - .5) * 6.2831853 / 16;
      o = U(o, M(max(length(float2(sin(k), cos(k)) * r - float2(0, 1.06)) - .050, abs(p.y - 2.72) - .52), WHITE));
      o = U(o, M(max(r - 1.16, abs(p.y - 3.30) - .055), STONE));
      o = U(o, M(max(r - .98, abs(p.y - 3.48) - .16), STONE));
      float3 d = (p - float3(0, 3.62, 0)) * float3(1, .82, 1);
      o = U(o, M(max(length(d) - .97 - .018 * abs(sin(a * 8)), -d.y), GREENROOF));
      o = U(o, M(max(length(d) - .985 - .012, max(-d.y, abs(sin(a * 8)) * length(d.xz) * .125 - .006)), GOLD));
      o = U(o, M(cylY(p - float3(0, 5.0, 0), .17, .26), GOLD));
      o = U(o, M(max(length(p.xz) - .17 * (1 - (p.y - 5.26) / .7), max(5.26 - p.y, p.y - 5.9)) * .8, GOLD));
      for (int i = 0; i < 2; i++) { float3 q = p - float3(0, 0, 3.4 + 1.6 * i); q.x = abs(q.x) - 1.5; q.x = q.x - 1.15 * clamp(round(q.x / 1.15), 0.0, 3.0); o = U(o, tree(q, .32, .42)); }
      break;
    }
    case TWINPEAKS: {
      float h = hillY(p.xz);
      o = M((p.y - h) * .55, GRASS);
      float road = abs(p.z - 2.6 - 1.1 * sin(p.x * .55)) - .16;
      if (road < 0 && h < 2.6) o.y = PAVE;
      if (abs(road + .16) < .012 && fract(p.x * 2) < .5) o.y = LIT;
      float3 t = p - float3(3.4, 3.35, -1.5);
      o = U(o, skyline(p - float3(0, -.7, -14), .62, 3.6, float2(3, -5)));
      break;
    }
    case ALAMO: {
      o = M((p.y - hillY(p.xz)) * .9, p.z > 1.9 ? GRASS : PAVE);
      float i = clamp(round(p.x / 1.36), -3.0, 3.0);
      float3 q = p - float3(i * 1.36, .05, 0);
      o = U(o, house(q, .62, 1.75 + .10 * fract(sin(i * 12.9) * 43.7), i));
      o = U(o, skyline(p - float3(-3, -1, -15), 1.2, 6.0, float2(3, -3)));
      o = U(o, tree(p - float3(-5.6, 0, 3.0), .8, 1.1));
      o = U(o, tree(p - float3(5.9, 0, 2.2), .9, 1.2));
      break;
    }
    case LOMBARD: {
      float s = .40;
      float base = p.y - (-p.z * s + 1.4);
      o = M(base * .92, GRASS);
      float x = 1.15 * sin(p.z * 1.45);
      float road = (abs(p.x - x) - .52) * .55;
      float2 r = M(max(base - .03, road) * .9, BRICK);
      o = U(o, r);
      // Hedges on both sides, with flowers.
      float hz = (abs(abs(p.x - x) - .66) - .10) * .6;
      o = U(o, M((max(max(hz, base - .13), abs(p.x) - 2.0) - .05 * noise3(p * 13)) * .7, LEAF));
      float3 f = p; 
      float2 c = round(f.xz / .33);
      float3 g = float3(f.x - c.x * .33 + .10 * (hash21(c) - .5), base - .20, f.z - c.y * .33);
      if (abs(p.x) < 1.9) o = U(o, M(max(max(length(g) - .060 * step(.35, hash21(c + 3)), .02 - road), hz - .16) * .6, MURAL));
      float zz = clamp(round(p.z / 1.5), -4.0, 2.0) * 1.5;
      float3 q = float3(abs(p.x) - 3.0, p.y - (-zz * s + 1.4) + .3, p.z - zz);
      q = float3(-q.z * (p.x > 0 ? 1 : -1), q.y, -q.x);
      o = U(o, house(q, .66, 1.9, 0));
      break;
    }
    case BALLPARK: {
      o = M(p.y + (p.z > 5.2 ? .2 : 0), p.z > 5.2 ? WATER : GRASS);
      float2 c = p.xz - float2(0, 1.0);
      float r = length(c * float2(.80, 1)), a = atan2(c.x, -c.y);
      float dirt = length(p.xz - float2(0, -.6)) - 1.15;
      if (o.y == GRASS && dirt < 0 && box2(rot(p.xz - float2(0, -.7), .785), float2(.52)) > 0) o.y = SAND;
      if (o.y == GRASS && r > 3.35) o.y = SAND;
      // Rising stands around home plate, open to the water.
      float open_ = abs(a) - 2.15;
      for (int i = 0; i < 2; i++) {
        float rr = r - (3.6 + i * 1.0), top = .25 + i * 1.05 + max(0.0, rr) * .75;
        float st = max(max(p.y - top + .05 * step(.5, fract(rr * 7)), -rr), rr - (1.0 + .4 * i));
        o = U(o, M(max(max(st, open_ * r * .7), (i ? .85 : .0) - p.y) * .7, i ? GREENROOF : MURAL));
      }
      o = U(o, M(max(max(abs(r - 5.15) - .12, abs(p.y - 1.05) - 1.05), open_ * r * .7) * .8, BRICK));
      for (int i = 0; i < 4; i++) {
        float t = (i % 2 ? 1 : -1) * (i < 2 ? 1.15 : 2.0);
        float3 q = p - float3(sin(t) * 5.2 / .8, 0, 1.0 - cos(t) * 5.2);
        o = U(o, M(capsule(q, float3(0), float3(0, 4.0, 0), .05), METAL));
        q.xz = rot(q.xz, -t);
        o = U(o, M(box(q - float3(0, 4.2, .05), float3(.62, .34, .04)), LIT));
      }
      o = U(o, M(box(p - float3(0, 1.15, 5.0), float3(1.5, .62, .10)), LIT));
      break;
    }
    case PAGODA: {
      o = M(p.y, PAVE);
      float r = length(p.xz);
      o = U(o, M(max(r - 2.0, abs(p.y - .08) - .08), STONE));
      o = U(o, M(max(r - 1.6, abs(p.y - .20) - .06), STONE));
      o = U(o, M(max(r - .30 + .02 * p.y, abs(p.y - 2.4) - 2.3), STONE));
      for (int i = 0; i < 5; i++) {
        float y = 1.25 + i * .78, R = 1.42 - i * .17;
        float3 q = p - float3(0, y, 0);
        float d = max(length(float2(r, max(q.y, 0.0) * 4.2)) - R, -q.y - .05);
        o = U(o, M(d * .62, STONE));
        o = U(o, M(max(r - R * .52, abs(q.y + .16) - .12), DARK));
      }
      o = U(o, M(max(r - .10, abs(p.y - 5.4) - .75), GOLD));
      for (int i = 0; i < 5; i++) o = U(o, M(max(r - .24 + .03 * i, abs(p.y - 5.0 - .20 * i) - .022), GOLD));
      o = U(o, M(length(p - float3(0, 6.2, 0)) - .11, GOLD));
      for (int i = 0; i < 6; i++) o = U(o, tree(p - float3((i - 2.5) * 2.1 + (i > 2 ? 1.0 : -1.0), 0, -3.6 - .5 * (i % 2)), .5, .85 + .2 * (i % 2)));
      break;
    }
    case DEYOUNG: {
      o = M(p.y, p.z > 2.6 || p.x < -4 ? GRASS : PAVE);
      float3 q = p - float3(.8, .75, 0);
      float b = box(q, float3(4.6, .75, 1.6));
      b = max(b, -box(q - float3(.4, -.35, 1.7), float3(1.6, .42, .7)));
      o = U(o, M(b + .012 * noise3(p * 11), COPPER));
      o = U(o, M(box(q - float3(1.4, .86, .7), float3(4.6, .06, 1.6)), COPPER));
      float3 t = p - float3(-3.3, 0, -.3);
      float tw = clamp((t.y - .8) / 3.2, 0.0, 1.0);
      t.xz = rot(t.xz, tw * .62);
      float s = box(t - float3(0, 2.2, 0), float3(.75 + .40 * tw, 2.2, .52 + .06 * tw));
      o = U(o, M(s * .8, COPPER));
      for (int i = 0; i < 4; i++) o = U(o, palm(p - float3(-1.8 + i * 1.9, 0, 3.4 + .3 * (i % 2)), 1.4 + .3 * (i % 3)));
      o = U(o, tree(p - float3(-5.9, 0, 1.4), .6, 1.15));
      o = U(o, tree(p - float3(6.4, 0, -1.0), .8, 1.3));
      break;
    }
    case CONSERVATORY: {
      o = M(p.y, abs(p.x) < .5 ? PAVE : GRASS);
      // Flower beds.
      float2 f = float2(abs(p.x) - 2.0, p.z - 4.0);
      float bed = max(abs(length(f * float2(.7, 1)) - .62) - .24, p.y - .07);
      o = U(o, M((bed - .03 * noise3(p * 16)) * .8, MURAL));
      float r = length(p.xz);
      o = U(o, M(max(r - 1.25, abs(p.y - .65) - .65), GLASS));
      o = U(o, M(max(length(p - float3(0, 1.3, 0)) - 1.25, 1.3 - p.y), GLASS));
      o = U(o, M(cylY(p - float3(0, 2.65, 0), .26, .18), GLASS));
      o = U(o, M(max(length((p - float3(0, 2.82, 0)) * float3(1, .8, 1)) - .30, 2.8 - p.y), WHITE));
      o = U(o, M(capsule(p, float3(0, 3.0, 0), float3(0, 3.6, 0), .02), WHITE));
      float3 q = p; q.x = abs(q.x);
      float wing = max(length(float2(q.y * .92, q.z)) - .78, max(q.x - 4.0, 1.0 - q.x));
      o = U(o, M(max(wing, -p.y), GLASS));
      float3 e = q - float3(4.2, 0, .0);
      o = U(o, M(max(length(e * float3(1, .85, 1)) - .98, -p.y), GLASS));
      o = U(o, M(max(box(p - float3(0, .55, 1.35), float3(.42, .55, .35)), -9.0), GLASS));
      o = U(o, M(prism((p - float3(0, 1.1, 1.35)).zyx, float3(.38, .26, .46)), WHITE));
      // White ribs.
      float a = atan2(p.x, p.z);
      float rib = abs(sin(a * 10)) * r * .10 - .012;
      o = U(o, M(max(max(length(p - float3(0, 1.3, 0)) - 1.272, 1.3 - p.y), rib) * .8, WHITE));
      o = U(o, M(max(max(r - 1.272, abs(p.y - .65) - .65), rib) * .8, WHITE));
      o = U(o, M(max(r - 1.30, abs(p.y - 1.30) - .045), WHITE));
      o = U(o, M(max(max(length(float2(q.y * .92, q.z)) - .80, max(q.x - 4.0, 1.0 - q.x)), abs(rep(p.x, .27)) - .013) * .9, WHITE));
      for (int i = 0; i < 2; i++) o = U(o, palm(p - float3(i ? 3.1 : -3.1, 0, 2.3), 1.2));
      for (int i = 0; i < 6; i++) o = U(o, tree(p - float3((i - 2.5) * 2.6, 0, -3.8), .8, 1.35 + .25 * (i % 3)));
      break;
    }
    case LANDSEND: {
      o = M((p.y - hillY(p.xz)) * .42, ROCK);
      if (hillY(p.xz) > 1.45) o.y = GRASS;
      o = U(o, M(p.y - .015 * sin(p.x * 3 + p.z * 2) , WATER));
      for (int i = 0; i < 4; i++) {
        float2 q = float2(1.9 + i * 1.25, 1.2 - .9 * i);
        o = U(o, cypress(p - float3(q.x, hillY(q) - .05, q.y), 1.15 + .2 * (i % 2)));
      }
      o = U(o, M((ell(p - float3(-4.6, 0, -4.5), float3(.8, .75, .6)) - .22 * noise3(p * 3)) * .7, ROCK));
      o = U(o, M((ell(p - float3(-2.9, 0, -6.4), float3(.45, .50, .4)) - .18 * noise3(p * 4)) * .7, ROCK));
      break;
    }
    case OCEANBEACH: {
      float shore = -1.2 + .35 * sin(p.x * .5);
      float z = p.z - shore;
      o = M(p.y - .02 - .035 * max(0.0, z) * .5 - .014 * noise3(float3(p.xz * 5, 0)), SAND);
      float w = 0;
      for (int i = 0; i < 4; i++) {
        float c = z + 1.3 + i * 1.6 + .25 * sin(p.x * .7 + i * 2);
        w += (.16 + .05 * i) * exp(-c * c * 14) * (.6 + .4 * sin(p.x * .4 + i));
      }
      o = U(o, M((p.y - .04 - w - .02 * noise3(p * float3(2, 1, 5))) * .6, WATER));
      for (int i = 0; i < 5; i++) {
        float3 q = p - float3(-2.4 + i * 1.3, .02, 1.6 + 1.2 * (i % 2));
        if (i == 2) { o = U(o, M(max(abs(length(q - float3(0, -.35, 0)) - .85) - .008, .28 - q.y), MURAL)); o = U(o, M(capsule(q, float3(0), float3(0, .5, 0), .012), WOOD)); }
        else if (i % 2) o = U(o, M((ell(q, float3(.30, .06, .06)) - .03 * noise3(q * 8)) * .8, WOOD));
      }
      break;
    }
    case FORTPOINT: {
      o = M(p.y, p.z > 1.8 || p.x < -4.6 ? WATER : PAVE);
      float3 q = p - float3(-.6, .7, 0);
      float f = max(box(q, float3(3.2, .7, 1.4)), -box(q - float3(0, .3, 0), float3(2.6, .9, .9)));
      f = max(f, -max(arc(float2(repN(q.x, .62, 4), q.y + .30), .13, .20), .9 - q.z));
      f = max(f, -max(arc(float2(repN(q.x, .62, 4), q.y - .20), .11, .14), .9 - q.z));
      o = U(o, M(f, BRICK));
      o = U(o, M(box(q - float3(0, .73, 1.32), float3(3.28, .04, .14)), STONE));
      // The bridge above it.
      float3 b = p - float3(0, 4.2, -2.6);
      o = U(o, M(box(b, float3(30, .06, .55)), RED));
      o = U(o, M(max(min(min(box2(b.yz - float2(-.42, .5), float2(.035)), box2(b.yz - float2(-.42, -.5), float2(.035))), 9.0), abs(b.x) - 30), RED));
      float u = rep(b.x, .8);
      float tr = min(seg(float2(abs(u), b.y), float2(0, 0), float2(.4, -.42)), abs(abs(u) - .4) + max(0.0, abs(b.y + .21) - .21));
      o = U(o, M(max(tr - .03, abs(abs(b.z) - .5) - .03) * .9, RED));
      float ar = length(p.xy - float2(-.6, -.6)) - 4.3;
      o = U(o, M(max(abs(ar) - .09, abs(abs(p.z + 2.6) - .5) - .05), RED));
      o = U(o, M(max(max(abs(rep(p.x + .6, .8)) - .025, abs(abs(p.z + 2.6) - .5) - .03), max(p.y - 3.8, -ar)), RED));
      for (int i = 0; i < 2; i++) {
        float3 t = p - float3(i ? 26 : 9.5, 0, -2.6 - 0 * i);
        t.z = abs(t.z);
        o = U(o, M(box(t - float3(0, 4.6, .52), float3(.30, 5.6, .16)), RED));
        for (int j = 0; j < 4; j++) o = U(o, M(box(t - float3(0, 5.2 + j * 1.55, 0), float3(.24, .24, .52)), RED));
      }
      float s = p.x - 9.5;
      float cab = p.y - (4.5 + 5.5 * pow(abs(clamp(s, -16.0, 8.2)) / 16.5 * (s > 0 ? 2.0 : 1.0) - 1, 2.0));
      o = U(o, M(max(length(float2(cab * .55, abs(p.z + 2.6) - .5)) - .035, -9.0) * .7, RED));
      o = U(o, M(max(max(length(float2(rep(p.x, .5), abs(p.z + 2.6) - .5)) - .010, cab * .7), 4.2 - p.y), RED));
      break;
    }
    case DRAGONGATE: {
      o = M(p.y, PAVE);
      float3 q = p; q.x = abs(q.x);
      o = U(o, M(box(q - float3(1.05, .85, 0), float3(.13, .85, .16)), STONE));
      o = U(o, M(box(q - float3(2.35, .70, 0), float3(.12, .70, .15)), STONE));
      o = U(o, M(box(p - float3(0, 1.72, 0), float3(1.3, .13, .13)), GREENROOF));
      o = U(o, M(box(p - float3(0, 1.72, .14), float3(.60, .085, .02)), GOLD));
      o = U(o, M(box(q - float3(1.75, 1.42, 0), float3(.75, .10, .11)), GREENROOF));
      for (int i = 0; i < 2; i++) {
        float3 r = i ? q - float3(1.85, 1.66, 0) : p - float3(0, 2.08, 0);
        float w = i ? .95 : 1.55, h = i ? .34 : .44, dz = i ? .42 : .55;
        float lift = .10 * pow(abs(r.x) / w, 4.0);
        float2 n = float2(r.y - lift, abs(r.z));
        float sag = h * pow(max(0.0, 1 - n.y / dz), 1.6);
        float d = max(max(n.x - sag, -n.x - .05), max(n.y - dz, abs(r.x) - w));
        o = U(o, M(d * .55 - .012 * abs(sin(r.x * 26)) * .5, GREENROOF));
        o = U(o, M(max(length(float2(r.y - lift - h, r.z)) - .045, abs(r.x) - w), GOLD));
        o = U(o, M(length(float3(abs(r.x) - w + .06, r.y - lift - h - .06, r.z)) - .085, GOLD));
      }
      // Lanterns across the street.
      for (int j = 0; j < 4; j++) {
        float3 l = p - float3(0, 2.75 + .15 * j, -1.6 - 1.7 * j);
        float x = clamp(round(l.x / .62), -5.0, 5.0) * .62;
        l.x -= x; l.y -= .035 * x * x - .4;
        o = U(o, M(ell(l, float3(.14, .115, .14)) - .004 * sin(atan2(l.x, l.z) * 12), LIT));
        o = U(o, M(max(length(l.xz) - .055, abs(l.y) - .13), GOLD));
      }
      float z = clamp(round((p.z + 4.2) / 2.0), -4.0, 1.0) * 2.0 - 4.2;
      float hh = 2.6 + 1.6 * hash21(float2(z, p.x > 0 ? 1 : 2));
      o = U(o, M(box(float3(abs(p.x) - 4.4, p.y - hh * .5, p.z - z), float3(1.3, hh * .5, .95)), CITY));
      for (int k = 0; k < 2; k++) o = U(o, M(box(float3(abs(p.x) - 3.0, p.y - .95 - k * .8, p.z - z), float3(.10, .26, .5)), LIT));
      break;
    }
    case GRACE: {
      o = M(p.y, PAVE);
      float3 q = p; q.x = abs(q.x);
      float b = box(p - float3(0, 1.5, -2.5), float3(1.0, 1.5, 3.4));
      o = U(o, M(b, STONE));
      o = U(o, M(prism((p - float3(0, 3.0, -2.5)).zyx, float3(3.4, .8, 1.05)), ROOF));
      float t = box(q - float3(1.45, 2.3, .7), float3(.55, 2.3, .55));
      t = max(t, -max(arc(float2(abs(q.x - 1.45) - .20, p.y - 3.2), .10, .85), abs(p.z - .7) - .70 - (p.z > .9 ? 9.0 : 0)) );
      o = U(o, M(t, STONE));
      for (int i = 0; i < 2; i++) for (int j = 0; j < 2; j++) {
        float3 s = q - float3(1.45 + (i ? .48 : -.48), 4.6, .7 + (j ? .48 : -.48));
        o = U(o, M(max(length(s.xz) - .11 * (1 - max(s.y, 0.0) / .75), max(-s.y - 4.6, s.y - .75)) * .8, STONE));
      }
      float3 f = p - float3(0, 0, 1.0);
      float g = box(f - float3(0, 1.7, 0), float3(1.0, 1.7, .22));
      float rose = length(f.xy - float2(0, 2.45)) - .62;
      float a = atan2(f.x, f.y - 2.45), rr = length(f.xy - float2(0, 2.45));
      float pet = length(float2((fract(a * 10 / 6.2831853) - .5) * rr * .628, rr - .43)) - .115;
      g = max(g, -max(min(pet, rr - .16), .05 - f.z));
      for (int i = 0; i < 3; i++) g = max(g, -max(arc(float2(f.x - (i - 1) * .62, f.y), i == 1 ? .25 : .18, i == 1 ? .75 : .55), .02 + .0 - f.z));
      o = U(o, M(g, STONE));
      o = U(o, M(max(abs(rose) - .03, abs(f.z - .22) - .03), STONE));
      o = U(o, M(box(f - float3(0, 2.4, -.05), float3(.7, .7, .08)), MURAL));
      o = U(o, M(box(f - float3(0, .5, -.02), float3(.9, .5, .06)), WOOD));
      o = U(o, M(prism((f - float3(0, 3.4, 0)).zyx, float3(.22, .75, 1.0)), STONE));
      o = U(o, M(box(p - float3(0, .10, 2.0), float3(2.4, .20 - .20 * smoothstep(1.4, 2.6, p.z), .7)), STONE));
      break;
    }
    case PYRAMID: {
      o = M(p.y, PAVE);
      float h = 8.6, w = 1.02;
      float k = w * (1 - p.y / h);
      float py = (max(abs(p.x), abs(p.z)) - k) * .99;
      o = U(o, M(max(py, .45 - p.y), WALL));
      o = U(o, M(max(max((max(abs(p.x), abs(p.z)) - k) * .99 - .010, 6.9 - p.y), -9.0), METAL));
      o = U(o, M(max(box(p - float3(0, 4.6, 0), float3(.62 , 1.9, .17)), -9.0), WHITE));
      float3 q = float3(rep(abs(p.x), .42), p.y, abs(p.z) - .88);
      o = U(o, M(max(min(seg(float2(q.x, q.y), float2(0, 0), float2(.20, .55)), seg(float2(q.x, q.y), float2(0, 0), float2(-.20, .55))) - .035, max(abs(q.z) - .05, max(abs(p.x) - 1.0, p.y - .55))), WHITE));
      for (int i = 0; i < 5; i++) o = U(o, M((max(length(p.xz - float2(1.75 + .42 * i, 1.0 - .5 * (i % 2))) - .28 * (1 - p.y / (1.9 + .3 * (i % 3))) - .05 * noise3(p * 8), -p.y)) * .7, LEAF));
      float2 c = round(p.xz / 3.0);
      c = select(c, sign(p.xz + .001), c == 0 && false);
      if (any(c != 0)) {
        float2 l = p.xz - c * 3.0;
        float H = 1.0 + 2.6 * hash21(c + 9) + (p.z < -1 ? 1.2 : 0.0);
        if (!(c.y > 0)) o = U(o, M(box(float3(l.x, p.y - H, l.y), float3(1.0, H, 1.0)), CITY));
      } 
      o.x = min(o.x, max(.35, max(abs(p.x), abs(p.z)) < 1.5 ? 9.0 : .35));
      break;
    }
    case MISSION: {
      o = M(p.y, PAVE);
      // The old chapel.
      float3 q = p - float3(-1.7, 0, 0);
      float b = box(q - float3(0, .75, -1.6), float3(1.05, .75, 1.6));
      o = U(o, M(b, WHITE));
      o = U(o, M(prism((q - float3(0, 1.5, -1.5)).zyx, float3(1.8, .72, 1.25)), ROOF));
      o = U(o, M(max(box(q - float3(0, .85, .05), float3(1.1, .85, .12)), -max(arc(float2(q.x, q.y), .22, .50), -.0 - q.z)), WHITE));
      float3 c = float3(abs(q.x) - .62, q.y, q.z - .26);
      c.x = abs(c.x) - .16;
      o = U(o, M(max(length(c.xz) - .085, abs(q.y - .60) - .42), WHITE));
      o = U(o, M(box(q - float3(0, 1.08, .24), float3(1.0, .05, .16)), WHITE));
      c = float3(repN(q.x, .36, 2), q.y, q.z - .26);
      o = U(o, M(max(length(c.xz) - .055, abs(q.y - 1.38) - .26), WHITE));
      o = U(o, M(box(q - float3(0, .35, .02), float3(.24, .38, .09)), WOOD));
      for (int i = -1; i < 2; i++) o = U(o, M(length(q - float3(i * .36, 1.36, .22)) - .06, GOLD));
      // The basilica beside it.
      float3 r = p - float3(1.6, 0, -.4);
      float f = box(r - float3(0, 1.5, 0), float3(1.35, 1.5, .5));
      f = max(f, -max(arc(float2(repN(r.x, .8, 1), r.y), .22, .75), .2 - r.z));
      o = U(o, M(f, SAND));
      o = U(o, M(max(length(float2(r.x, r.y - 3.0)) - .75, max(abs(r.z) - .4, 2.9 - r.y)), SAND));
      o = U(o, M(max(length(r.xy - float2(0, 2.35)) - .30, abs(r.z) - .53), MURAL));
      for (int i = 0; i < 2; i++) {
        float H = i ? 4.6 : 3.7;
        float3 t = r - float3(i ? 1.45 : -1.40, 0, .05);
        float w = box(t - float3(0, H * .5, 0), float3(.42, H * .5, .42));
        w = max(w, -max(arc(float2(t.x, t.y - H + .85), .16, .35), -9.0));
        o = U(o, M(w, SAND));
        o = U(o, M(box(t - float3(0, H, 0), float3(.50, .05, .50)), SAND));
        o = U(o, dome((t - float3(0, H + .05, 0)) * float3(1, .8, 1), .38, ROOF));
        o = U(o, M(length(t - float3(0, H + .62, 0)) - .06, GOLD));
      }
      for (int i = 0; i < 3; i++) o = U(o, palm(p - float3(-4.2 + i * 4.0, 0, 1.7), 1.5 + .4 * (i % 2)));
      break;
    }
    case BERNAL: {
      o = M((p.y - hillY(p.xz)) * .6, GRASS);
      float2 t = float2(1.6, .8);
      o = U(o, tree(p - float3(t.x, hillY(t), t.y), .55, .62));
      float2 b = float2(.2, 1.4);
      float3 q = p - float3(b.x, hillY(b), b.y);
      o = U(o, M(box(q - float3(0, .15, 0), float3(.26, .012, .07)), WOOD));
      o = U(o, M(box(q - float3(0, .25, -.07), float3(.26, .05, .01)), WOOD));
      o = U(o, M(box(float3(abs(q.x) - .20, q.y - .07, q.z), float3(.012, .08, .06)), DARK));
      float pa = abs(p.x + 1.4 - .6 * sin(p.z * 1.2)) - .10;
      if (pa < 0) o.y = SAND;
      o = U(o, skyline(p - float3(0, -1.0, -11), .60, 2.6, float2(-2, -10)));
      break;
    }
    case TILES: {
      float s = .55, st = .30;
      float z = p.z / st;
      float d = 9;
      for (int k = -2; k < 2; k++) { float q = floor(z) + k; d = min(d, max(p.y - (-q * st * s) - 1.2, p.z - (q + 1) * st)); }
      d = max(d, abs(p.x) - 1.05);
      float slope_ = p.y + p.z * s - 1.2;
      o = M(max((slope_ + .02) * .85, -9.0), GRASS);
      o = U(o, M(max(d, slope_ - .24), TILE));
      o = U(o, M(max(abs(abs(p.x) - 1.16) - .09, slope_ - .30) * .85, STONE));
      float zz = clamp(round(p.z / 2.0), -5.0, 1.0) * 2.0;
      float3 q = float3(abs(p.x) - 3.3, p.y - (-zz * s + .95), p.z - zz);
      q = float3(-q.z * (p.x > 0 ? 1 : -1), q.y, -q.x);
      o = U(o, house(q, .80, 1.7, 0));
      float2 c = float2(abs(p.x) - 1.75, rep(p.z, .9));
      o = U(o, M((ell(float3(c.x, slope_ - .12, c.y), float3(.36, .34, .36)) - .12 * noise3(p * 7)) * .55, LEAF));
      break;
    }
    case BALMY: {
      o = M(p.y, PAVE);
      float w = 1.55 - abs(p.x);
      o = U(o, M(max(w, p.y - 1.75 - .30 * step(.5, fract(p.z * .37 + (p.x > 0 ? .3 : 0)))), MURAL));
      float3 q = float3(abs(p.x) - 1.50, p.y - .62, rep(p.z, 1.9));
      o = U(o, M(box(q, float3(.05, .62, .62)) - .004 * sin(p.y * 40), MURAL));
      o = U(o, M(box(float3(q.x + .02, q.y - .02, abs(q.z) - .66), float3(.06, .66, .04)), WHITE));
      o = U(o, M(box(float3(q.x + .02, q.y - .66, q.z), float3(.06, .04, .70)), WHITE));
      float z = clamp(round(p.z / 3.0), -5.0, 1.0) * 3.0;
      o = U(o, M(box(float3(abs(p.x) - 2.7, p.y - 1.6, p.z - z), float3(.9, 1.6, 1.3)), HOUSE));
      o = U(o, M(length(float2(abs(p.x) - .9, p.y - 2.7 + .02 * p.z * p.z * 0)) - .008, DARK));
      for (int i = 0; i < 3; i++) o = U(o, tree(p - float3(i % 2 ? 1.7 : -1.7, 1.3, -2 - 3.0 * i), .5, .6));
      o = U(o, M(box(p - float3(-1.25, .22, 1.2), float3(.16, .22, .16), .02), GREENROOF));
      break;
    }
    case CABLECAR: {
      float s = .16;
      float y = p.y + p.z * s;
      o = M(y * .98, PAVE);
      o = U(o, M(max(abs(abs(p.x) - .32) - .022, y - .012), METAL));
      o = U(o, M(max(abs(p.x) - .012, y - .008), DARK));
      float3 q = p - float3(0, 0, .3);
      q.yz = rot(q.yz, -.158);
      q.y -= .02;
      // Car body: open front, closed cabin, clerestory roof.
      float cab = box(q - float3(0, .72, -.55), float3(.46, .44, .85), .03);
      cab = max(cab, -box(float3(abs(q.x) - .46, q.y - .86, repN(q.z + .55, .40, 1)), float3(.05, .20, .15), .02));
      cab = max(cab, -box(float3(q.x, q.y - .86, q.z - .30), float3(.34, .20, .06), .02));
      cab = max(cab, -box(q - float3(0, .74, -.55), float3(.41, .38, .78)));
      o = U(o, M(cab, RED));
      o = U(o, M(box(q - float3(0, .80, -.55), float3(.36, .30, .70)), LIT));
      o = U(o, M(box(q - float3(0, .22, .05), float3(.50, .045, 1.55), .02), DARK));
      o = U(o, M(box(q - float3(0, .36, .85), float3(.30, .11, .62), .02), WOOD));
      o = U(o, M(max(length(float2(abs(q.x) - .43, repN(q.z - .88, .38, 1))) - .016, abs(q.y - .72) - .46), GOLD));
      float rf = max(box(q - float3(0, 1.21, .10), float3(.56, .035, 1.55), .03), -9.0);
      o = U(o, M(rf, WHITE));
      o = U(o, M(box(q - float3(0, 1.31, .0), float3(.30, .07, 1.25), .02), RED));
      o = U(o, M(box(q - float3(0, 1.40, .0), float3(.35, .022, 1.32), .02), WHITE));
      o = U(o, M(box(q - float3(0, .50, 1.50), float3(.40, .26, .03), .02), RED));
      o = U(o, M(cylZ(q - float3(0, .56, 1.55), .075, .03, .01), LIT));
      o = U(o, M(box(q - float3(0, 1.10, 1.46), float3(.34, .06, .02)), GOLD));
      o = U(o, M(max(length(float2(q.y - .10, abs(abs(q.z) - .72) - .22)) - .10, abs(abs(q.x) - .34) - .04), DARK));
      float zz = clamp(round((p.z + 1) / 1.7), -6.0, 1.0) * 1.7 - 1;
      float3 h = float3(abs(p.x) - 3.15, p.y + zz * s + .12, p.z - zz);
      h = float3(-h.z * (p.x > 0 ? 1 : -1), h.y, -h.x);
      o = U(o, house(h, .78, 2.0, 0));
      o = U(o, skyline(p - float3(0, 1.2, -19), 1.1, 5.0, float2(2, -4)));
      break;
    }
    case EXPLORE: {
      o = M(p.y - .012 * sin(p.x * 4 + p.z * 7), WATER);
      o = U(o, M(box(p - float3(0, .28, -1.5), float3(3.6, .10, 5.0)), PAVE));
      o = U(o, M(max(length(float2(repN(p.x, .8, 4), repN(p.z + 1.5, .8, 6))) - .07, p.y - .3), WOOD));
      float3 q = p - float3(0, .38, -2.0);
      float b = box(q - float3(0, .75, 0), float3(2.6, .75, 4.0));
      b = max(b, -max(arc(float2(q.x, q.y), .85, .45), 3.7 - q.z));
      b = max(b, -max(box2(float2(repN(abs(q.x) - 1.8, .5, 1), q.y - .85), float2(.17, .36)), 3.8 - q.z));
      b = max(b, -max(box2(float2(rep(q.z, .75), q.y - .75), float2(.26, .48)), 2.45 - abs(q.x)));
      o = U(o, M(b, WHITE));
      o = U(o, M(box(q - float3(0, .7, 0), float3(2.42, .68, 3.78)), LIT));
      float ped = max(max(abs(q.x) - 2.7 + max(0.0, q.y - 1.5) * 1.2, abs(q.y - 1.75) - .33), abs(q.z - 3.9) - .14);
      o = U(o, M(ped, WHITE));
      o = U(o, M(prism((q - float3(0, 1.5, 0)).zyx, float3(3.9, .5, 2.6)), GLASS));
      for (int i = 0; i < 4; i++) o = U(o, M(ell(p - float3(-1.9 + 1.2 * i, .50, 3.0 - .4 * (i % 2)), float3(.05, .15, .05)), i % 2 ? RED : DARK));
      o = U(o, skyline(p - float3(-9, -.2, -15), .9, 4.5, float2(-3, -4)));
      break;
    }
    case PRESS: {
      // An iron hand press in a cellar.
      o = M(p.y, WOOD);
      o = U(o, M(p.z + 2.0 - .012 * noise3(p * 4), BRICK));
      o = U(o, M(3.4 - p.x, BRICK));
      float3 q = p; q.x = abs(q.x);
      o = U(o, M(box(q - float3(.62, 1.0, 0), float3(.11, 1.0, .14), .03), DARK));
      o = U(o, M(box(p - float3(0, 2.0, 0), float3(.80, .16, .18), .04), DARK));
      o = U(o, M(box(p - float3(0, .52, .1), float3(.50, .07, 1.0), .02), DARK));
      o = U(o, M(box(p - float3(0, 1.08, 0), float3(.48, .06, .42), .02), METAL));
      o = U(o, M(cylY(p - float3(0, 1.5, 0), .10, .42, .01) - .012 * sin(p.y * 60 + atan2(p.x, p.z)), METAL));
      o = U(o, M(capsule(p, float3(0, 1.52, 0), float3(-.95, 1.60, .55), .032), METAL));
      o = U(o, M(length(p - float3(-.97, 1.60, .56)) - .07, WOOD));
      o = U(o, M(box(p - float3(0, .62, .62), float3(.42, .03, .40), .01), WOOD));
      o = U(o, M(box(p - float3(0, .665, .62), float3(.33, .012, .30)), MURAL));
      o = U(o, M(max(abs(length(p.xy - float2(0, 2.34)) - .20) - .035, abs(p.z) - .05), GOLD));
      // Posters drying on a line, a lamp, tins of ink.
      float3 l = p - float3(0, 2.05, -1.4);
      float k = clamp(round(l.x / .82), -3.0, 3.0);
      o = U(o, M(box(float3(l.x - k * .82, l.y - .02 * k * k, l.z - .03 * sin(l.y * 6)), float3(.31, .42, .006)), MURAL));
      o = U(o, M(capsule(p, float3(-.1, 3.6, .7), float3(-.1, 2.95, .7), .012), DARK));
      float3 s = p - float3(-.1, 2.85, .7);
      o = U(o, M(max(abs(length(s.xz) - .10 + (s.y - .12) * 1.1) - .012, abs(s.y) - .12) * .7, GREENROOF));
      o = U(o, M(length(s + float3(0, .06, 0)) - .075, LIT));
      for (int i = 0; i < 4; i++) o = U(o, M(cylY(p - float3(1.35 + .30 * (i % 2), .14 + .28 * (i / 2), .5 - .2 * (i % 2)), .13, .13, .02), i % 3 ? RED : TILE));
      o = U(o, M(box(p - float3(-1.7, .45, -.6), float3(.42, .45, .32), .02), WOOD));
      for (int i = 0; i < 3; i++) o = U(o, M(box(p - float3(-1.7, .93 + .05 * i, -.6), float3(.34, .02, .24)), WHITE));
      break;
    }
    case RELAY: {
      o = M(p.y, PAVE);
      float b = box(p - float3(0, 1.3, -.6), float3(2.3, 1.3, 1.5));
      o = U(o, M(b, STONE));
      o = U(o, M(box(p - float3(0, 2.64, -.6), float3(2.4, .07, 1.6)), DARK));
      o = U(o, M(max(box(p - float3(-1.0, .60, .92), float3(.34, .60, .05), .01), -9.0), METAL));
      o = U(o, M(box(p - float3(-.55, .75, .93), float3(.05, .08, .02)), LIT));
      o = U(o, M(box(p - float3(.9, 1.75, .91), float3(.75, .22, .03)) + .010 * sin(p.y * 90), DARK));
      o = U(o, M(box(p - float3(-1.0, 1.36, .96), float3(.18, .03, .08)), LIT));
      float3 m = p - float3(1.2, 2.7, -.9);
      float sz = .28 * (1 - m.y / 5.5);
      float2 a = abs(m.xz) - sz;
      o = U(o, M(max(length(a) - .025, abs(m.y - 1.8) - 1.8), METAL));
      float yy = rep(m.y, .45);
      o = U(o, M(max(min(abs(max(abs(m.x), abs(m.z)) - sz) , 9.0) + abs(abs(yy) - abs(m.x) * .8) - .02, abs(m.y - 1.8) - 1.8) * .5, METAL));
      for (int i = 0; i < 3; i++) {
        float3 d = m - float3(i == 1 ? -.35 : .32, 1.5 + .7 * i, .30);
        o = U(o, M(max(abs(length(d - float3(0, 0, .42)) - .48) - .015, d.z - .10), WHITE));
        o = U(o, M(capsule(d, float3(0, 0, -.05), float3(0, 0, .22), .014), METAL));
      }
      o = U(o, M(length(m - float3(0, 3.7, 0)) - .075, LIT));
      // Fence.
      float f = max(abs(p.z - 2.3) - .012, p.y - 1.0);
      float2 w = float2(p.x + p.y, p.x - p.y);
      float me = max(min(abs(rep(w.x, .16)), abs(rep(w.y, .16))) * .7 - .007, abs(p.z - 2.3) - .008);
      o = U(o, M(max(me, abs(p.y - .52) - .48), METAL));
      o = U(o, M(max(length(float2(rep(p.x, 1.5), p.z - 2.3)) - .035, p.y - 1.12), METAL));
      o = U(o, M(length(float2(p.y - 1.0, p.z - 2.3)) - .022, METAL));
      break;
    }
    case GARAGE: {
      o = M(p.y, PAVE);
      float b = box(p - float3(0, 1.05, -1.8), float3(3.0, 1.05, 1.9));
      b = max(b, -box(p - float3(-.75, .70, -.6), float3(1.15, .70, 1.4)));
      o = U(o, M(b, BRICK));
      o = U(o, M(box(p - float3(-.75, 1.30, .06), float3(1.12, .12, .05)) + .010 * sin(p.y * 60), METAL));
      o = U(o, M(box(p - float3(0, 2.14, -1.8), float3(3.1, .06, 2.0)), DARK));
      o = U(o, M(box(p - float3(-.75, 1.74, .16), float3(1.0, .20, .05), .02), GOLD));
      o = U(o, M(max(length(float2(repN(p.x + .75, .22, 3), p.y - 1.74)) - .07, abs(p.z - .22) - .02), DARK));
      o = U(o, M(box(p - float3(1.55, .55, .10), float3(.30, .55, .04), .01), GREENROOF));
      o = U(o, M(box(p - float3(2.35, 1.2, .10), float3(.32, .26, .03)), LIT));
      for (int i = 0; i < 2; i++) o = U(o, M(box(p - float3(-1.3 + 1.1 * i, 1.33, -.9), float3(.36, .02, .03)), LIT));
      // Lift, tools, tyres.
      o = U(o, M(box(p - float3(-.75, .50, -1.0), float3(.75, .035, .36), .01), METAL));
      o = U(o, M(cylY(p - float3(-.75, .25, -1.0), .07, .25), METAL));
      o = U(o, M(box(p - float3(-1.65, .35, -1.4), float3(.18, .35, .22), .02), RED));
      for (int i = 0; i < 6; i++) o = U(o, M(torusY(p - float3(.78 + .02 * (i % 2) , .09 + .17 * (i % 4), .52 + (i > 3 ? .52 : 0)), .17, .085), DARK));
      o = U(o, M(capsule(p, float3(3.6, 0, 1.2), float3(3.6, 3.0, 1.2), .045), DARK));
      o = U(o, M(capsule(p, float3(3.6, 3.0, 1.2), float3(2.9, 3.05, 1.2), .03), DARK));
      o = U(o, M(box(p - float3(2.75, 3.0, 1.2), float3(.18, .035, .08), .02), LIT));
      break;
    }
    case TOWER: {
      o = M(p.y, PAVE);
      float tw = p.y * .045;
      float3 q = float3(rot(p.xz, tw), p.y).xzy;
      float w = .95 - .035 * p.y;
      float b = max(box2(q.xz, float2(w), .25), p.y - 9.0);
      o = U(o, M(b * .85, GLASS));
      float3 r = p - float3(0, 9.6, 0);
      r.yz = rot(r.yz, .26);
      o = U(o, M(torusY(r, 1.25, .085), LIT));
      o = U(o, M(capsule(p, float3(0, 9, 0), float3(0, 11.3, 0), .03), METAL));
      float3 c = p; c.x = abs(c.x) - .55; c.z = abs(c.z) - .55;
      o = U(o, M(capsule(c, float3(0, 8.9, 0), float3(.35, 9.6, .35), .025), METAL));
      float2 g = round(p.xz / 2.6);
      if (any(g != 0)) {
        float2 l = p.xz - g * 2.6;
        float H = .9 + 2.3 * hash21(g + 4);
        if (g.y < 1) o = U(o, M(box(float3(l.x, p.y - H, l.y), float3(.92, H, .92)), CITY));
      }
      o.x = min(o.x, max(abs(p.x), abs(p.z)) < 1.3 && p.y < 9 ? 9.0 : (p.y > 7 ? 9.0 : .32));
      break;
    }
    case DOCK: {
      o = M(p.y - .015 * sin(p.x * 3 + p.z * 5), WATER);
      o = U(o, M(box(p - float3(0, .42, -1.5), float3(1.35, .06, 5.5)) + .008 * step(.42, abs(fract(p.z * 5) - .5)), WOOD));
      o = U(o, M(max(length(float2(abs(p.x) - 1.25, repN(p.z + 1.5, 1.3, 4))) - .10, p.y - .75), WOOD));
      for (int i = 0; i < 4; i++) {
        float3 q = p - float3(i % 2 ? .62 : -.70, .48 + .36 + (i > 2 ? .72 : 0), -2.2 - 1.4 * (i == 3 ? 0 : i));
        o = U(o, M(box(q, float3(.52, .35, 1.0)) + .014 * sin(q.z * 40) * step(.3, abs(q.x) + .0), i % 3 == 0 ? RED : (i == 1 ? GREENROOF : MURAL)));
      }
      float3 c = p - float3(3.0, 0, -5.0);
      for (int i = 0; i < 2; i++) o = U(o, M(box(float3(abs(c.x) - .7, c.y - 1.9, c.z - (i ? .9 : -.9)), float3(.09, 1.9, .09)), RED));
      o = U(o, M(box(c - float3(-1.0, 3.9, 0), float3(3.3, .14, .22)), RED));
      o = U(o, M(box(c - float3(.2, 4.4, 0), float3(.6, .4, .5)), WHITE));
      o = U(o, M(capsule(c, float3(-3.0, 3.8, 0), float3(-3.0, 1.9, 0), .02), DARK));
      o = U(o, M(capsule(p, float3(-1.05, .4, 1.8), float3(-1.05, 1.9, 1.8), .035), DARK));
      o = U(o, M(length(p - float3(-1.05, 1.98, 1.8)) - .11, LIT));
      break;
    }
  }
  return o;
}
static float map(float3 p) { return scene(p).x; }

static float3 mural(float3 p) {
  // Overlapping flat shapes in poster colours.
  const float3 C[7] = {float3(.75, .05, .20), float3(.02, .42, .42), float3(.85, .48, .02), float3(.04, .14, .50), float3(.80, .75, .62), float3(.45, .06, .42), float3(.03, .32, .14)};
  float2 u = float2(p.x + p.z, p.y) * 1.25;
  if (SCENE == CONSERVATORY || SCENE == LOMBARD) return C[int(hash21(floor(p.xz * 9)) * 6.99) % 6];
  if (SCENE == GRACE) return C[int(hash21(floor(u * 7)) * 6.99)] * 1.3;
  float a = sin(u.x * 2.1 + 1.3 * sin(u.y * 1.7)) + cos(u.y * 2.6 + 1.1 * sin(u.x * 1.3));
  float b = length(fract(u * .55 + .2) - .5);
  int i = int(floor((a + 2) * 2.2));
  float3 c = C[(i % 7 + 7) % 7];
  if (b < .24) c = C[(i + 3) % 7];
  if (b < .14) c = C[4];
  if (abs(fract((a + 2) * 2.2) - .5) > .46 || abs(b - .24) < .012) c = float3(.02);
  return c;
}
static float3 paintOf(float k) {
  const float3 C[8] = {float3(.72, .58, .38), float3(.22, .42, .50), float3(.68, .30, .26), float3(.55, .60, .42), float3(.66, .62, .56), float3(.30, .28, .46), float3(.74, .46, .16), float3(.28, .50, .40)};
  return C[int(k * 7.99) & 7];
}
/// Windows on a wall. Returns 1 inside a pane.
static float pane(float2 u, float2 cell, float2 half_) {
  float2 f = abs(fract(u / cell) - .5) * cell;
  return step(max(f.x - half_.x, f.y - half_.y), 0.0);
}

static Mat look(float3 p, float3 n, constant Params &P) {
  int id = int(scene(p).y + .5);
  float side = abs(n.x) > abs(n.z) ? p.z : p.x;
  bool night = T_ == 2, dusk = T_ == 1;
  Mat m = mat(float3(.5), .5, 0, .1);
  switch (id) {
    case GRASS: {
      float g = noise3(p * 6) * .5 + noise3(p * 23) * .5;
      float3 c = mix(float3(.10, .22, .045), float3(.26, .34, .08), g);
      if (SCENE == TWINPEAKS || SCENE == BERNAL || SCENE == LANDSEND) c = mix(float3(.30, .25, .10), float3(.18, .24, .07), g);
      if (SCENE == BALLPARK) c *= fract(atan2(p.x, p.z) * 5) < .5 ? .8 : 1.15;
      return mat(c, .8, 0, .02);
    }
    case PAVE: {
      float3 c = float3(.26, .255, .25) * (.85 + .25 * noise3(p * 9));
      if (SCENE == BALLPARK) c *= .8;
      if (T_ == 2) return mat(c * .35, .25, .25, .8);
      return mat(c, .6, 0, .12);
    }
    case WATER: {
      Mat w = mat(T_ == 3 ? float3(.10, .13, .14) : float3(.015, .10, .13), .1, 0, 1);
      if (SCENE == OCEANBEACH && noise3(float3(p.x * 6, 0, p.z * 9)) > .42 && (p.y > .13 || abs(p.z + 1.25 - .35 * sin(p.x * .5)) < .16)) return mat(float3(.85), .8, 0, .1);
      return w;
    }
    case STONE: return mat(float3(.46, .44, .40) * (.82 + .3 * noise3(p * 5)) * (SCENE == PAGODA ? 1.15 : 1), .6, 0, .08);
    case BRICK: {
      float2 u = float2(side, abs(n.y) > .6 ? p.z : p.y) * float2(4.2, 12);
      u.x += .5 * fmod(floor(u.y), 2.0);
      float2 f = abs(fract(u) - .5);
      float3 c = mix(float3(.36, .10, .055), float3(.50, .18, .09), hash21(floor(u)));
      return mat(f.x > .47 || f.y > .43 ? float3(.34, .30, .26) : c, .7, 0, .05);
    }
    case WALL: {
      float3 c = float3(.62, .57, .48);
      if (SCENE == PYRAMID) {
        c = float3(.72, .70, .66);
        if (fract(p.y * 5.2) < .45 && fract(side * 7.0) < .80) return mat(float3(.05, .07, .09), .05, 0, 1);
        return mat(c, .5, 0, .1);
      }
      float2 u = float2(side, p.y);
      if (SCENE == FERRY && abs(p.x) < .6 && p.y > 1.8 && p.y < 3.0 && pane(u, float2(.36, .5), float2(.07, .16)) > 0) return mat(float3(.04), .1, 0, 1);
      if (SCENE == CITYHALL && abs(n.y) < .3 && pane(u + float2(0, .10), float2(.42, .62), float2(.095, .20)) > 0) return mat(float3(.05, .06, .08), .06, 0, 1);
      return mat(c * (.9 + .15 * noise3(p * 6)), .6, 0, .08);
    }
    case HOUSE: {
      float k;
      if (SCENE == ALAMO) k = fract(clamp(round(p.x / 1.36), -3.0, 3.0) * .379 + .5);
      else k = fract(sin(round(p.z / (SCENE == LOMBARD ? 1.5 : (SCENE == TILES ? 2.0 : (SCENE == CABLECAR ? 1.7 : 3.0))) - (SCENE == CABLECAR ? -.59 : 0)) * 7.1 + (p.x > 0 ? 2.0 : 0.0)) * 43.7);
      if (SCENE == DOLORES) k = .4;
      float3 c = paintOf(k);
      bool front = SCENE == ALAMO ? n.z > .3 : abs(n.x) > .3;
      float y = p.y, s = SCENE == ALAMO ? p.x - round(p.x / 1.36) * 1.36 : p.z;
      if (SCENE != ALAMO && SCENE != DOLORES) { y += SCENE == LOMBARD ? round(p.z / 1.5) * 1.5 * .40 - 1.1 : (SCENE == TILES ? round(p.z / 2.0) * 2.0 * .55 - .95 : (SCENE == CABLECAR ? (round((p.z + 1) / 1.7) * 1.7 - 1) * .16 + .12 : 0)); }
      if (front) {
        float w = pane(float2(s + .20, y - .10), float2(.40, .82), float2(.115, .235));
        float fr = pane(float2(s + .20, y - .10), float2(.40, .82), float2(.145, .270));
        if (w > 0 && y > .25) {
          Mat g = mat(float3(.05, .06, .07), .04, 0, 1);
          if (dusk && hash21(floor(float2(s + .20, y - .1) / float2(.40, .82)) + round(p.x)) > .45) g.glow = float3(2.4, 1.35, .45);
          return g;
        }
        if (fr > 0 && y > .25) return mat(float3(.80, .78, .72), .5, 0, .2);
        if (fract(y * 14) < .12) c *= .75;
      }
      return mat(c, .55, 0, .12);
    }
    case GLASS: {
      if (SCENE == TOWER) {
        float2 u = float2(atan2(p.x, p.z) * 7.0, p.y * 4.5);
        Mat g = mat(float3(.03, .05, .07), .05, .35, 1);
        if (fract(u.y) > .20 && hash21(floor(u * float2(1.6, 1))) > .60) g.glow = mix(float3(.9, 1.4, 1.5), float3(1.8, 1.2, .55), step(.86, hash21(floor(u * float2(1.6, 1)) + 5))) * .8;
        return g;
      }
      if (SCENE == EXPLORE) return mat(fract(p.z * 1.4) < .06 || fract(p.x * 1.4) < .06 ? float3(.5) : float3(.02, .05, .12), .08, .2, 1);
      return mat(float3(.50, .62, .60), .12, .25, 1);
    }
    case ROOF: return mat(SCENE == MISSION || SCENE == FERRY ? float3(.46, .16, .08) * (fract(side * 9) < .2 ? .7 : 1.0) : float3(.13, .13, .14), .7, 0, .1);
    case RED: return mat(SCENE == PALACE ? float3(.60, .24, .10) : (SCENE == CABLECAR ? float3(.42, .02, .03) : (SCENE == FORTPOINT || SCENE == DOCK ? float3(.62, .09, .03) : float3(.60, .04, .04))), .4, 0, .5);
    case WOOD: return mat(mix(float3(.22, .12, .06), float3(.36, .21, .11), noise3(p * float3(3, 18, 3) + (SCENE == PRESS ? p.zxx * 4 : p.xxx))) * (SCENE == PRESS && fract(p.x * 1.6) < .02 ? .3 : 1), .6, 0, .12);
    case LEAF: return mat(mix(float3(.025, .09, .02), float3(.13, .26, .05), noise3(p * 9)) * (SCENE == LANDSEND ? .7 : 1), .8, 0, .06);
    case TRUNK: return mat(float3(.20, .14, .09), .8, 0, .02);
    case METAL: return mat(float3(.55, .56, .58), .3, .8, .2);
    case COPPER: {
      if (SCENE == PALACE) return mat(float3(.62, .30, .16), .6, 0, .1);
      float dots = length(fract(float2(side, p.y) * 9) - .5) < .18 ? .75 : 1;
      return mat(mix(float3(.38, .16, .07), float3(.14, .26, .20), smoothstep(.35, .7, noise3(p * 1.3))) * dots, .35, .45, .2);
    }
    case SAND: {
      if (SCENE == OCEANBEACH) { float w = smoothstep(.9, .0, p.z + 1.2 - .35 * sin(p.x * .5)); return mat(mix(float3(.52, .42, .28), float3(.20, .16, .12), w) * (.9 + .2 * noise3(p * 40)), .3, 0, w * .9); }
      return mat((SCENE == BALLPARK ? float3(.42, .22, .11) : (SCENE == BERNAL ? float3(.42, .33, .20) : float3(.66, .47, .30))) * (.88 + .2 * noise3(p * 6)), .7, 0, .05);
    }
    case MURAL: return mat(mural(p), .5, 0, .2);
    case WHITE: return mat(float3(.76, .74, .69) * (.93 + .1 * noise3(p * 5)), .5, 0, .15);
    case DARK: return mat(float3(.03, .032, .036), .4, .2, .5);
    case LIT: {
      Mat g = mat(float3(.6, .5, .35), .5, 0, .1);
      if (SCENE == TWINPEAKS) { g.base = float3(.7); return g; }
      if (SCENE == DRAGONGATE) g.glow = abs(p.x) > 2.7 ? (hash31(floor(float3(p.x, p.y * 1.25, p.z * .5))) > .5 ? float3(.15, 1.6, 1.3) : float3(2.2, .25, .85)) : float3(3.6, .55, .12);
      else if (SCENE == TOWER) g.glow = float3(1.2, 4.6, 4.8);
      else if (SCENE == BALLPARK) g.glow = p.z > 4 ? mural(p * 1.7) * 2.6 : (length(fract(float2(p.x + p.z, p.y) * 5) - .5) < .38 ? float3(5, 4.8, 4.2) : float3(.05));
      else if (SCENE == RELAY) g.glow = p.y > 5 ? float3(7, .3, .2) : float3(3.4, 2.4, 1.0);
      else if (SCENE == GARAGE) g.glow = p.y > 2.5 ? float3(9, 6, 2.4) : (p.x > 1.9 ? float3(2.6, .18, .7) : float3(16, 15.5, 14));
      else if (SCENE == PRESS) g.glow = float3(20, 12.5, 5.5);
      else if (SCENE == DOCK) g.glow = float3(6, 4.2, 1.6);
      else g.glow = float3(1.5, .95, .42) * (dusk ? 1.0 : .15);
      return g;
    }
    case TILE: {
      // Mosaic: a river of colour running down the stairs.
      float s = p.x * 2.6 + 1.4 * sin(p.z * .8) + .4 * sin(p.z * 3.1);
      float3 c = mix(float3(.02, .20, .50), float3(.05, .50, .55), noise3(float3(p.x * 4, 0, p.z * 1.4)));
      if (abs(s) < .55) c = mix(float3(.90, .55, .05), float3(.80, .18, .05), noise3(p * 5));
      float f = length(fract(p.xz * float2(1.1, .55)) - .5);
      if (f < .20) c = float3(.85, .80, .65);
      if (f < .09) c = float3(.75, .05, .18);
      float2 g = abs(fract(float2(p.x, p.y + p.z * .4) * 13) - .5);
      if (max(g.x, g.y) > .46) c = float3(.30);
      if (SCENE != TILES) c = float3(.03, .3, .3);
      return mat(c * (n.y > .6 ? .5 : 1), .15, 0, .9);
    }
    case GOLD: return mat(float3(.80, .52, .14), .22, .85, .4);
    case GREENROOF: return mat(SCENE == CITYHALL ? float3(.12, .20, .19) : (SCENE == BALLPARK ? float3(.03, .18, .11) : float3(.02, .25, .15)), .35, .1, .6);
    case ROCK: return mat(mix(float3(.16, .12, .085), float3(.36, .28, .20), noise3(p * float3(3, 9, 3))), .8, 0, .05);
    case CITY: {
      float h = hash21(round(p.xz / 1.1));
      float3 c = mix(float3(.40, .42, .46), float3(.62, .58, .52), h);
      Mat g = mat(c, .5, 0, .1);
      if (abs(n.y) < .5) {
        float2 cell = float2(.17, .20) * (SCENE == PYRAMID || SCENE == TOWER || SCENE == DRAGONGATE ? 1.9 : 1);
        float2 u = float2(side, p.y);
        if (pane(u, cell, cell * float2(.32, .30)) > 0) {
          g = mat(float3(.05, .07, .09), .05, 0, 1);
          float k = hash21(floor(u / cell) + round(p.xz * 1.3).x);
          if (night && k > .52) g.glow = mix(float3(2.4, 1.5, .6), float3(1.2, 1.6, 2.0), step(.88, k)) * (SCENE == TWINPEAKS ? 1.6 : .9);
          if (dusk && k > .80) g.glow = float3(1.8, 1.1, .45);
        } else if (night) g.base *= .5;
      }
      return g;
    }
  }
  return m;
}

static float3 sky(float3 d, constant Params &P) {
  float y = max(d.y, 0.0);
  float3 c;
  float3 sun = normalize(float3(-.55, .62, .56));
  if (T_ == 0) {
    c = mix(float3(.62, .74, .86), float3(.10, .29, .62), pow(y, .55));
    c += float3(9.5, 8.6, 7.2) * smoothstep(.965, .990, dot(d, sun));
    // Wind-drawn clouds.
    float2 u = d.xz / (y + .18);
    float k = noise3(float3(u * float2(1.1, 2.6), 3)) * .6 + noise3(float3(u * float2(3, 7), 5)) * .4;
    c = mix(c, float3(1.05, 1.03, 1.0), smoothstep(.50, .85, k) * smoothstep(.02, .20, d.y) * .75);
  } else if (T_ == 1) {
    sun = normalize(float3(SCENE == OCEANBEACH ? .10 : -.78, SCENE == OCEANBEACH ? .13 : .30, SCENE == OCEANBEACH || SCENE == LANDSEND ? -.95 : .52));
    c = mix(float3(1.25, .52, .22), float3(.62, .38, .46), smoothstep(.0, .22, d.y));
    c = mix(c, float3(.10, .15, .34), smoothstep(.12, .75, d.y));
    c += (SCENE == OCEANBEACH ? float3(30, 16, 6) * smoothstep(.9955, .9965, dot(d, sun)) : float3(12, 6.6, 2.9) * smoothstep(.970, .992, dot(d, sun))) + float3(1.2, .55, .2) * pow(max(dot(d, sun), 0.0), 9.0);
    float2 u = d.xz / (y + .12);
    float k = noise3(float3(u * float2(.8, 2.4), 9)) * .65 + noise3(float3(u * float2(2.4, 7), 1)) * .35;
    c = mix(c, float3(1.35, .55, .34), smoothstep(.50, .80, k) * smoothstep(.03, .18, d.y) * .65);
  } else if (T_ == 2) {
    c = mix(float3(.16, .10, .22), float3(.012, .022, .065), pow(y, .45));
    c += float3(.55, .65, 1.1) * smoothstep(.80, .95, dot(d, normalize(float3(-.5, .7, .4)))) * (SCENE == PRESS ? 0 : 2.2);
    if (SCENE == PRESS) c = c * .5 + float3(6.5, 4.1, 2.0) * smoothstep(.72, .90, dot(d, normalize(float3(-.45, .62, .64)))) + float3(.6, .8, 1.5) * smoothstep(.8, .95, dot(d, normalize(float3(.8, .25, .55))));
  } else {
    c = mix(float3(.62, .67, .70), float3(.80, .84, .86), smoothstep(-.1, .7, d.y));
    c += float3(1.5, 1.4, 1.25) * pow(max(dot(d, sun), 0.0), 5.0);
  }
  if (d.y < .015 && T_ != 2) {
    float3 h = T_ == 3 ? float3(.66, .71, .74) : (T_ == 1 ? float3(.95, .50, .32) : float3(.62, .74, .86));
    c = mix(h, c, smoothstep(-.002, .015, d.y));
  }
  return d.y < 0 && T_ == 2 ? c * .6 : c;
}
static float4 haze(constant Params &P) {
  if (T_ == 3) return float4(.66, .71, .74, .030);
  if (T_ == 1) return float4(.95, .50, .32, .009);
  if (T_ == 0) return float4(.62, .74, .86, .007);
  return float4(.12, .09, .18, SCENE == PRESS ? 0 : .012);
}
