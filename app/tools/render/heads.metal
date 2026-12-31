// Portraits of the fictional people. Every face comes from the numbers in WHO.
// Units: one head is about 1 high, centre at the origin, face towards +z.
constant bool CATCH = false;
constant bool BACKDROP = false;
constant float FAR = 12;
constant float STRIDE = .82;
constant int STEPS = 220;
constant float3 FLOOR = float3(.05);

enum { SKIN, HAIR, SHIRT, EYE, BROW, LIP, GLASS, FRAME, HAT, METAL, SHIRT2, BEARD, SIGN };
/// Hair: 0 bald, 1 short, 2 bob, 3 long, 4 bun, 5 curls, 6 mohawk, 7 swept, 8 braids.
/// Beard: 0 none, 1 stubble, 2 full, 3 moustache.
/// Extra (bits): 1 round glasses, 2 square glasses, 4 beanie, 8 cap, 16 hood, 32 headphones, 64 earrings, 128 scarf, 256 goggles, 512 bandana over the mouth.
struct Who {
  float jaw, cheek, nose, brow, eye;  // widths and sizes, about 1
  float old;                          // 0 to 1
  int hair, beard, extra;
  float smile;                        // -1 to 1
  float3 skin, hairc, shirt, second;
};
#define SK1 float3(.66, .385, .265)
#define SK2 float3(.56, .30, .18)
#define SK3 float3(.42, .21, .115)
#define SK4 float3(.20, .095, .052)
#define SK5 float3(.73, .47, .345)
#define BLACKH float3(.018, .015, .016)
#define BROWNH float3(.085, .038, .018)
#define GINGER float3(.42, .13, .03)
#define GREYH float3(.42, .42, .43)
#define BLONDE float3(.60, .38, .13)
#define PINKH float3(.80, .05, .22)
#define TEALH float3(.02, .36, .36)
#define PAPER float3(.80, .78, .72)
#define INK float3(.03, .032, .04)
#define NAVY float3(.03, .055, .14)
#define ORANGE float3(.80, .24, .015)
#define YELLOW float3(.82, .52, .02)
#define TEAL float3(.03, .36, .34)
#define GREEN float3(.03, .28, .12)
#define RED float3(.60, .03, .04)
#define BLUE float3(.05, .20, .60)
#define PINK float3(.78, .04, .22)

static constexpr constant Who WHO[24] = {
  // The crew: pica, kern, moth, gutter
  {.92, 1.0, .92, 1.0, 1.05, .1, 2, 0, 64, .4, SK2, PINKH, INK, PINK},
  {1.10, 1.02, 1.12, 1.15, .95, .45, 1, 2, 8 + 256, .5, SK1, GINGER, YELLOW, INK},
  {.90, .96, .95, .85, 1.12, 0, 7, 0, 16 + 32, -.1, SK5, BLACKH, INK, BLUE},
  {1.02, .98, 1.08, 1.1, .95, .6, 1, 1, 2 + 4, -.2, SK3, GREYH, TEAL, INK},
  // Voices without a face: meridian, baytide, overcast
  {1, 1, 1, 1, 1, 0, 0, 0, 0, 0, PAPER, PAPER, PAPER, PAPER},
  {1.06, 1.0, 1.1, 1.0, .95, .8, 1, 2, 4, .3, SK1, GREYH, YELLOW, NAVY},
  {1.0, 1.02, 1.0, 1.0, 1.0, .2, 5, 0, 1 + 32, .7, SK3, BLACKH, ORANGE, INK},
  // Passengers: odile benno suri halvard nettie corvin imke tobiah pilar jasper wilhelmina ravi
  {.90, 1.0, .95, .95, 1.1, 0, 6, 0, 64, .5, SK4, PINKH, INK, PINK},
  {1.12, 1.1, 1.1, 1.05, .92, .5, 0, 3, 1, .5, SK5, GREYH, PAPER, YELLOW},
  {.92, 1.02, .92, .9, 1.08, .1, 3, 0, 0, .6, SK2, BLACKH, TEAL, PAPER},
  {1.06, .95, 1.15, 1.1, .92, .7, 1, 3, 8, .1, SK1, GREYH, NAVY, BLUE},
  {.94, 1.05, .9, .9, 1.15, .1, 4, 0, 1, .3, SK5, BLACKH, GREEN, PAPER},
  {1.04, 1.0, 1.05, 1.05, .9, .4, 7, 1, 0, -.1, SK2, BROWNH, ORANGE, PAPER},
  {.90, .98, .95, .95, 1.05, .1, 2, 0, 64 + 2, .2, SK4, BLACKH, TEAL, YELLOW},
  {.98, .96, 1.1, 1.0, 1.0, .3, 7, 3, 128, .3, SK1, BROWNH, BLUE, RED},
  {.94, 1.04, .95, .95, 1.1, 0, 8, 0, 64, .8, SK4, BLACKH, YELLOW, GREEN},
  {1.08, 1.08, 1.0, 1.0, .95, .1, 1, 1, 8, .8, SK3, BLACKH, PAPER, GREEN},
  {.95, 1.02, 1.05, .9, .95, .95, 4, 0, 1 + 128, .5, SK5, GREYH, PINK, TEAL},
  {1.0, .98, 1.08, 1.1, 1.0, .1, 5, 2, 2, .4, SK3, BLACKH, ORANGE, NAVY},
  // The player, and three for lessons and posters
  {.96, 1.0, 1.0, 1.0, 1.0, 0, 1, 0, 8 + 512, 0, SK3, BLACKH, INK, PINK},
  {1.0, 1.0, 1.0, 1.0, 1.0, .3, 3, 0, 2, -.2, SK1, GREYH, PAPER, INK},
  {1.0, 1.0, 1.0, 1.0, 1.0, .5, 1, 0, 8, -.3, SK2, GREYH, NAVY, YELLOW},
  {.95, 1.0, 1.0, 1.0, 1.0, .1, 5, 0, 0, .4, SK4, BLACKH, RED, PAPER},
  // Mira, the bike messenger
  {.92, 1.0, .95, .95, 1.08, .05, 8, 0, 8 + 64, .3, SK3, BROWNH, GREEN, YELLOW},
};
#define W_ WHO[SCENE]
static constexpr constant int EX = 0;
static inline bool has(int b) { return (W_.extra & b) != 0; }

static float skull(float3 p, float grow) {
  float3 q = float3(abs(p.x), p.yz);
  float d = ell(p - float3(0, .14, -.06), float3(.375, .40, .43) + grow);
  // Jaw and chin.
  float j = ell(p - float3(0, -.16, .07), float3(.285 * W_.jaw, .315, .30) + grow);
  d = smin(d, j, .16);
  d = smin(d, ell(p - float3(0, -.385, .235), float3(.105 * W_.jaw, .075, .085) + grow), .14);
  // Flat cheeks.
  d = smin(d, ell(q - float3(.175 * W_.cheek, -.045, .245), float3(.105, .085, .080) + grow), .10);
  return d;
}

static float2 best(float2 a, float2 b) { return a.x < b.x ? a : b; }

static float face(float3 p) {
  float3 q = float3(abs(p.x), p.yz);
  float d = skull(p, 0);
  // Eye sockets.
  d = smax(d, -ell(q - float3(.150, .045, .405), float3(.105, .070, .075)), .09);
  // Brow ridge.
  d = smin(d, capsule(q, float3(.06, .115, .345), float3(.225, .115, .285), .030 * W_.brow), .06);
  // Nose.
  float n = limb(p, float3(0, .07, .355), float3(0, -.095, .445), .026, .046 * W_.nose);
  n = smin(n, ell(q - float3(.045 * W_.nose, -.112, .395), float3(.034, .030, .042)), .03);
  d = smin(d, n, .045);
  d = smax(d, -ell(q - float3(.030 * W_.nose, -.142, .425), float3(.013, .010, .018)), .012);
  // Mouth: lips around a line that bends with the smile.
  float bend = W_.smile * .32;
  float3 m = p - float3(0, -.235 + bend * p.x * p.x * 3, .365 - p.x * p.x * 1.15);
  float open = max(0.0, W_.smile - .55);
  d = smin(d, ell(m - float3(0, .020 + open * .02, .004), float3(.092, .020, .034)), .022);
  d = smin(d, ell(m - float3(0, -.024 - open * .03, .002), float3(.080, .025, .036)), .022);
  d = smax(d, -ell(m, float3(.098, .0055 + open * .05, .06)), .010);
  // Age: folds beside the nose and mouth.
  float f = capsule(q, float3(.082, -.10, .385), float3(.130, -.235, .315), .004);
  d += .012 * W_.old * smoothstep(.022, .0, f);
  d += .007 * W_.old * smoothstep(.010, .0, abs(fract(p.y * 17) - .5) * .06) * smoothstep(.20, .26, p.y) * step(.2, p.z) * smoothstep(.36, .30, p.y);
  // Ears.
  float3 e = q - float3(.375, .015, -.045);
  e.xz = rot(e.xz, .35);
  float ear = max(ell(e, float3(.035, .100, .070)), -ell(e - float3(.03, .01, .012), float3(.024, .066, .042)));
  d = smin(d, ear, .02);
  // Neck.
  d = smin(d, capsule(p, float3(0, -.30, -.07), float3(0, -.75, -.12), .165 * (W_.jaw * .5 + .5)), .08);
  return d;
}

static float lids(float3 q) {
  float3 e = q - float3(.150, .040, .300);
  float d = length(e) - .079;
  float o = .024 * W_.eye;
  // Opening between the lids, almond shaped.
  float up = e.y - (o - e.x * e.x * 3.2 - .004), lo = -(e.y + o * .72 - e.x * e.x * 2.2);
  return max(d, -max(up, max(lo, -(e.z - .02))));
}

static float hair(float3 p) {
  float3 q = float3(abs(p.x), p.yz);
  int h = W_.hair;
  if (h == 0) return 9;
  float strands = sin(atan2(p.x, p.z + .1) * 60 + noise3(p * 7) * 5) * .004;
  float wave = noise3(p * 9) * .020 + strands;
  // Hair line: in front only above the forehead.
  float line = .235 + .10 * smoothstep(.10, .33, q.x) * -1 + .02 * noise3(p * 14);
  float front = max(p.z - .10, line - p.y);
  float cap = skull(p - float3(0, .015, -.012), .048) - wave;
  float cut = min(max(p.z - (.13 - .06 * smoothstep(.1, -.2, p.y)), -.9 - p.y), 9.0);
  float base = max(cap, max(min(cut, line - p.y), -.9 - p.y));
  if (h == 1) return max(base, max(-.16 - p.y + .25 * smoothstep(-.1, .1, p.z), -.2 - p.y));
  if (h == 2) {
    // Straight bob with a fringe.
    float s = ell(p - float3(0, .06, -.07), float3(.48, .52, .52)) - wave;
    s = max(s, -.30 - p.y - .10 * smoothstep(.0, .4, p.z));
    float open_ = max(max(q.x - .255 - .02 * p.y, p.z * -1 + .05), p.y - .215 - .03 * noise3(float3(p.x * 30, 0, 0)));
    return max(max(s, -smax(open_, -9.0, .02)), -skull(p, .0));
  }
  if (h == 3) {
    float s = ell(p - float3(0, .09, -.09), float3(.47, .47, .50)) - wave;
    float fall = box(p - float3(0, -.42, -.16), float3(.43 + .04 * sin(p.y * 9), .52, .27), .20) - wave * 1.6;
    s = smin(s, fall, .10);
    float open_ = max(max(q.x - (.285 + .05 * smoothstep(.2, -.5, p.y)), .03 - p.z), p.y - (.30 - 1.1 * abs(p.x + .06) * .6));
    return max(s, -open_);
  }
  if (h == 4) {
    float s = max(base, -.12 - p.y);
    return min(s, ell(p - float3(0, .60, -.18), float3(.17, .145, .17)) - wave * 1.5);
  }
  if (h == 5) {
    float s = skull(p - float3(0, .06, -.05), .13);
    float3 c = p * 9.5;
    float curl = length(fract(c + .35 * sin(c.yzx * 1.7)) - .5) - .52;
    s = s - .045 + .10 * clamp(curl + .25, 0.0, .5);
    return max(s, min(max(p.z - .16, -.22 - p.y), .255 - p.y - .05 * sin(q.x * 9)));
  }
  if (h == 6) {
    float s = max(skull(p - float3(0, .012, -.01), .022) - strands * .5, max(min(p.z - .06, .30 - p.y), -.02 - p.y));
    float a = atan2(p.y - .1, p.z + .06);
    float crest = max(skull(p, .22 + .05 * sin(a * 22)), abs(p.x + .01 * sin(a * 30)) - .062 + .10 * max(0.0, length(p.yz) - .48));
    crest = max(crest, .20 - p.y + min(0.0, p.z + .2) * .9);
    crest = max(crest, (p.z - .02) * .9 + .22 - p.y);
    return min(s, crest - strands);
  }
  if (h == 7) {
    // Short sides, long top swept to one side.
    float s = max(base, -.06 - p.y);
    float3 t = p - float3(-.03, .40, .10);
    t.xy = rot(t.xy, -.22);
    float top = ell(t, float3(.36, .155, .37)) - wave * 1.3 - .012 * sin(p.z * 34 + p.x * 12);
    return smin(s, max(top, .20 - p.y), .04);
  }
  // Braids, pulled back and falling on the shoulders.
  float s = max(skull(p - float3(0, .01, -.012), .038) + .014 * abs(sin(p.x * 40)), max(min(p.z - .12, line + .01 - p.y), -.10 - p.y));
  float b = 9;
  for (int i = 0; i < 3; i++) {
    float x = .30 + .085 * i;
    float3 a = float3(x + .04, -.02, -.20 + .02 * i), c = float3(x + .07, -.78, -.02 + .05 * i);
    float t = clamp((a.y - q.y) / (a.y - c.y), 0.0, 1.0);
    b = min(b, length(q - mix(a, c, t)) - .042 - .010 * abs(sin(q.y * 48 + i)));
  }
  return min(s, b * .8);
}

static float beard(float3 p) {
  int b = W_.beard;
  if (b == 0 || b == 1) return 9;
  float3 q = float3(abs(p.x), p.yz);
  float n = noise3(p * float3(40, 16, 40)) * .016 + noise3(p * float3(90, 34, 90)) * .010;
  float mo = capsule(q, float3(.012, -.178, .418), float3(.115, -.215, .352), .030) - n * .8;
  if (b == 3) return min(mo, length(q - float3(.150, -.205, .325)) - .022);
  float full = skull(p - float3(0, -.040, .012), .046) - n;
  full = max(full, max(p.y + .150 - .22 * smoothstep(.23, .35, q.x), -.05 - p.z));
  full = max(full, -ell(p - float3(0, -.228, .40), float3(.098, .034, .10)));
  return min(full, mo);
}

static float2 all_(float3 p) {
  float3 q = float3(abs(p.x), p.yz);
  if (SCENE == 4) {
    // Meridian Civic is a company, so it is a ring and a needle, not a face.
    float2 o = float2(max(torusZ(p, .36, .075), -box(p - float3(0, -.42, 0), float3(.16, .16, .2))), METAL);
    float2 u = rot(p.xy, .72);
    o = best(o, float2(max(box(float3(u.x, u.y - .10, p.z - .02), float3(.030 - .05 * max(0.0, u.y - .0), .22, .02), .01), -.2 - p.z), SIGN));
    o = best(o, float2(ell(p - float3(0, 0, .02), float3(.07, .07, .05)), METAL));
    return o;
  }
  float2 o = float2(face(p), SKIN);
  o = best(o, float2(lids(q), SKIN));
  o = best(o, float2(length(q - float3(.150, .040, .300)) - .072, EYE));
  // Eyebrows.
  float ay = .012 * W_.smile;
  float eb = capsule(q, float3(.075, .128 - ay, .378), float3(.150, .152, .372), .014 * W_.brow);
  eb = min(eb, capsule(q, float3(.150, .152, .372), float3(.232, .124, .312), .010 * W_.brow));
  o = best(o, float2(eb + noise3(p * 70) * .006, BROW));
  float hr = hair(p);
  if (has(4)) hr = max(hr, p.y - .20);
  if (has(8)) hr = max(hr, p.y - .24);
  if (has(16)) hr = max(hr, .10 - p.z - .3 * p.y);
  o = best(o, float2(hr * .72, HAIR));
  o = best(o, float2(beard(p) * .8, BEARD));
  // Shoulders and collar.
  float3 s = p - float3(0, -.98, -.10);
  float body = ell(s, float3(.80, .36, .36));
  body = smin(body, ell(q - float3(.42, -.92, -.10), float3(.30, .24, .27)), .15);
  body -= .010 * sin(p.x * 9 + p.y * 14) * smoothstep(.0, .5, q.x);
  o = best(o, float2(body, SHIRT));
  if (!has(16) && !has(128)) {
    float3 c = p - float3(0, -.655, -.085);
    c.yz = rot(c.yz, .28);
    o = best(o, float2(max(abs(length(c.xz * float2(1, .95)) - .215) - .020, abs(c.y) - .058) - .008, SHIRT2));
  }
  if (has(128)) {
    float3 c = p - float3(0, -.60, -.06);
    c.yz = rot(c.yz, .22);
    float k = length(float2(length(c.xz) - .215, c.y * .80)) - .092 - .012 * sin(atan2(c.x, c.z) * 9 + c.y * 26);
    k = smin(k, box(p - float3(.13, -.86, .235), float3(.085, .22, .035), .03), .06);
    o = best(o, float2(k * .85, SHIRT2));
  }
  if (has(16)) {
    // Hood.
    float sh = skull(p - float3(0, .015, -.05), .135) - .012 * noise3(p * 6);
    float in = skull(p - float3(0, .015, -.03), .105);
    float hd = max(max(sh, -in), p.z - .20 + .12 * smoothstep(-.1, -.5, p.y));
    hd = smin(hd, max(torusY(p - float3(0, -.60, -.06), .27, .10), p.z - .22), .12);
    o = best(o, float2(hd * .8, SHIRT));
  }
  if (has(1) || has(2)) {
    float3 g = q - float3(.158, .030, .432 - q.x * q.x * .55);
    float r = has(1) ? length(g.xy) - .108 : box2(g.xy - float2(.005, -.004), float2(.118, .080), .03);
    o = best(o, float2(max(abs(r) - .011, abs(g.z) - .011) - .003, FRAME));
    o = best(o, float2(capsule(q, float3(0, .052, .446), float3(.055, .046, .440), .010), FRAME));
    o = best(o, float2(capsule(q, float3(.268, .055, .385), float3(.392, .062, -.02), .010), FRAME));
  }
  if (has(4)) {
    float b = skull(p - float3(0, .045, -.02), .072);
    b = max(b, .185 - p.y - .12 * p.z * -1 - .06);
    b -= .007 * sin(atan2(p.x, p.z + .06) * 44);
    float cuff = max(skull(p - float3(0, .02, -.012), .100), abs(p.y - .205 + .10 * -p.z * -.6) - .062);
    o = best(o, float2(min(b, cuff - .006 * sin(atan2(p.x, p.z + .06) * 44)) * .8, HAT));
  }
  if (has(8)) {
    float b = max(skull(p - float3(0, .035, -.02), .064), .225 - p.y);
    o = best(o, float2(b, HAT));
    float3 v = p - float3(0, .245, .47);
    v.yz = rot(v.yz, .20);
    float brim = max(ell(float3(v.x, v.y + v.x * v.x * .42, v.z), float3(.32, .30, .29)), abs(v.y + v.x * v.x * .42) - .010);
    o = best(o, float2(max(brim, -.12 - v.z) - .004, SHIRT2));
    o = best(o, float2(length(p - float3(0, .60, -.05)) - .022, SHIRT2));
  }
  if (has(32)) {
    float up = has(16) ? .10 : .03;
    float a = max(torusZ(float3(p.x, (p.y - .02) * .93, p.z + .03), .47 + up, .024), -.02 - p.y);
    o = best(o, float2(a, FRAME));
    float3 c = q - float3(.44 + up, .0, -.03);
    o = best(o, float2(cylX(c, .125, .050, .03), FRAME));
    o = best(o, float2(cylX(c - float3(.050, 0, 0), .080, .008, .004), SIGN));
  }
  if (has(64)) {
    o = best(o, float2(torusZ((q - float3(.395, -.150, -.03)).zyx, .046, .009), METAL));
  }
  if (has(256)) {
    float3 g = q - float3(.125, .345, .385 - q.x * q.x * .8);
    g.yz = rot(g.yz, -.55);
    o = best(o, float2(cylZ(g, .098, .040, .015), FRAME));
    o = best(o, float2(cylZ(g - float3(0, 0, .034), .078, .010, .004), SIGN));
    o = best(o, float2(max(abs(skull(p - float3(0, .03, -.02), .072)) - .012, abs(p.y - .285 - p.z * .10) - .026), FRAME));
  }
  if (has(512)) {
    // A printed scarf over nose and mouth.
    float m = max(abs(skull(p - float3(0, -.01, .02), .055)) - .012, max(p.y + .055 - .25 * max(0.0, p.z - .3) + .10 * q.x, -.60 - p.y));
    m = smin(m, max(limb(p, float3(0, -.03, .42), float3(0, -.12, .475), .035, .060), p.y + .03), .05);
    o = best(o, float2(max(m, -.10 - p.z), SHIRT2));
  }
  return o;
}
static float map(float3 p) { return all_(p).x; }

static Mat look(float3 p, float3 n, constant Params &P) {
  int id = int(all_(p).y + .5);
  float3 q = float3(abs(p.x), p.yz);
  switch (id) {
    case SKIN: {
      float3 c = W_.skin;
      // Warmer cheeks, nose and ears, lips, shaved shadow.
      float warm = smoothstep(.13, .02, length(q - float3(.205, -.075, .30))) * .5 + smoothstep(.09, .03, length(p - float3(0, -.09, .44))) * .5;
      c = mix(c, c * float3(1.15, .72, .66), warm);
      float bend = W_.smile * .32;
      float3 m = p - float3(0, -.237 + bend * p.x * p.x * 3, .37);
      float lip = length(float2(m.x / .100, m.y / .040));
      if (p.z > .28 && lip < 1) c = mix(c, c * float3(1.0, .50, .50), smoothstep(1.0, .8, lip) * (W_.hair == 2 || W_.hair == 3 || W_.hair == 4 || W_.hair == 6 || W_.hair == 8 ? 1.0 : .55));
      if (W_.beard == 1 && p.y < -.12 && p.z > -.02) c = mix(c, W_.hairc * .7 + c * .3, .32 * smoothstep(-.10, -.19, p.y + .06 * smoothstep(.2, .05, q.x)) * (lip > 1 ? 1 : 0));
      return mat(c, .5, 0, .32);
    }
    case HAIR: return mat(W_.hairc * (.8 + .4 * noise3(p * float3(40, 6, 40))), .32, .22, .35);
    case BEARD: return mat(W_.hairc * (.8 + .4 * noise3(p * 50)), .5, .1, .15);
    case BROW: return mat(W_.hairc.x > .6 || W_.hairc.y > .3 ? float3(.08, .05, .04) : W_.hairc * .9, .6, 0, .1);
    case EYE: {
      float3 e = q - float3(.150, .040, .300);
      float r = length(e.xy + float2(.004, .0));
      float3 c = float3(.78, .76, .73);
      if (r < .038) c = mix(SCENE % 3 == 1 ? float3(.06, .16, .20) : float3(.12, .06, .025), float3(.015), smoothstep(.022, .018, r));
      return mat(c, .1, 0, 1);
    }
    case SHIRT: return mat(W_.shirt, .7, 0, .12);
    case SHIRT2: {
      float3 c = W_.second;
      if (has(512) && p.y > -.62) c = fract(p.x * 9 + floor(p.y * 9) * .5) < .5 ^ fract(p.y * 9) < .5 ? c : PAPER;
      if (has(128)) c = fract(p.y * 7 + p.x * 2) < .5 ? c : PAPER;
      return mat(c, .6, 0, .2);
    }
    case HAT: return mat(has(4) ? W_.second * 1.0 + .01 : W_.shirt, .7, 0, .12);
    case GLASS: return mat(float3(.93), .02, .0, .9);
    case FRAME: return mat(float3(.025), .3, 0, .9);
    case METAL: return mat(SCENE == 4 ? float3(.80, .82, .85) : float3(.83, .62, .24), .16, 1, .2);
    case SIGN: { Mat m = mat(W_.second, .2, 0, 1); m.glow = SCENE == 4 ? float3(.2, 1.4, 1.5) : W_.second * .4 + .02; return m; }
    default: return mat(W_.skin * float3(1, .5, .5), .4, 0, .4);
  }
}
/// Big soft key from the upper left, a cool rim from the right, dark fill.
static float3 sky(float3 d, constant Params &P) {
  float3 c = mix(float3(.10, .11, .13), float3(.20, .21, .24), smoothstep(-.6, .8, d.y));
  float3 k = normalize(float3(-.62, .55, .60));
  c += float3(5.2, 4.9, 4.5) * smoothstep(.80, .90, dot(d, k));
  float3 r = normalize(float3(.90, .22, -.55));
  c += float3(4.6, 5.0, 5.6) * smoothstep(.84, .92, dot(d, r));
  c += float3(.55, .52, .50) * smoothstep(.2, .9, d.z);
  return c;
}

static float4 haze(constant Params &P) { return float4(0); }
