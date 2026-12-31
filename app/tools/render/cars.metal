// The nine vehicles of Car Delivery. Metres, x forward, y up, z sideways.
// All shapes, names and proportions are made up for this app.
constant bool CATCH = true;
constant bool BACKDROP = false;
constant float FAR = 24;
constant float STRIDE = .82;
constant int STEPS = 220;
constant float3 FLOOR = float3(.035, .04, .05);

// Order: gnat courier margin serif bleed ream platen dune kerning
enum { GNAT, COURIER, MARGIN, SERIF, BLEED, REAM, PLATEN, DUNE, KERNING };
enum { PAINT, GLASS, TYRE, RIM, DARK, LAMP, TAIL, CHROME, SEAT, SECOND, HUB };

struct Spec {
  float wf, wr, R, tw;   // wheels: front x, rear x, radius, half width of the tyre
  float bot, x0, x1;     // body: bottom, rear end, front end
  float belt, lean, nose; // cabin starts, leans in, how round the front is
};
static constexpr constant Spec SPEC[9] = {
  {0, 0, 0, 0, 0, 0, 0, 0, 0, 0},
  {0, 0, 0, 0, 0, 0, 0, 0, 0, 0},
  {1.13, -1.13, .315, .095, .23, -1.74, 1.76, .94, .30, .16},
  {1.40, -1.36, .335, .105, .21, -2.30, 2.28, .96, .40, .20},
  {1.38, -1.34, .345, .125, .15, -2.18, 2.28, .84, .46, .24},
  {1.62, -1.55, .345, .110, .27, -2.52, 2.44, 1.18, .10, .16},
  {1.75, -1.62, .420, .140, .42, -2.75, 2.62, 1.22, .20, .14},
  {0, 0, 0, 0, 0, 0, 0, 0, 0, 0},
  {1.36, -1.30, .335, .140, .12, -2.16, 2.30, .72, .52, .30},
};
#define SP SPEC[SCENE]

constant float2 margin_top[] = {{-1.76, .93}, {-1.5, .98}, {0, .95}, {.85, .93}, {1.35, .84}, {1.62, .72}, {1.76, .64}};
constant float2 margin_roof[] = {{-1.76, 1.06}, {-1.62, 1.20}, {-1.40, 1.38}, {-.8, 1.50}, {-.1, 1.50}, {.35, 1.40}, {.75, 1.18}, {1.12, .90}};
constant float2 margin_plan[] = {{-1.76, .66}, {-1.5, .78}, {-.9, .82}, {.6, .82}, {1.3, .78}, {1.76, .62}};
constant float2 serif_top[] = {{-2.3, .95}, {-2.0, 1.0}, {-1.4, .99}, {0, .95}, {.95, .93}, {1.6, .85}, {2.05, .73}, {2.28, .62}};
constant float2 serif_roof[] = {{-1.95, .96}, {-1.6, 1.10}, {-1.05, 1.34}, {-.45, 1.43}, {.05, 1.41}, {.55, 1.26}, {1.12, .90}};
constant float2 serif_plan[] = {{-2.3, .70}, {-2.0, .84}, {-1.2, .90}, {0, .905}, {1.3, .895}, {1.95, .82}, {2.28, .66}};
constant float2 bleed_top[] = {{-2.18, .90}, {-1.8, .93}, {-1.2, .92}, {-.4, .84}, {.5, .84}, {1.2, .82}, {1.8, .70}, {2.1, .60}, {2.28, .50}};
constant float2 bleed_roof[] = {{-2.05, .88}, {-1.6, 1.0}, {-1.0, 1.18}, {-.45, 1.255}, {0, 1.22}, {.4, 1.07}, {.86, .80}};
constant float2 bleed_plan[] = {{-2.18, .76}, {-1.9, .88}, {-1.3, .95}, {-.3, .885}, {.4, .89}, {1.35, .945}, {1.95, .85}, {2.28, .66}};
constant float2 kern_top[] = {{-2.16, .91}, {-1.7, .93}, {-1.1, .92}, {-.3, .74}, {.5, .73}, {1.0, .80}, {1.36, .835}, {1.75, .70}, {2.1, .50}, {2.3, .38}};
constant float2 kern_roof[] = {{-1.95, .90}, {-1.4, .985}, {-.8, 1.09}, {-.3, 1.13}, {.15, 1.08}, {.6, .92}, {1.12, .66}};
constant float2 kern_plan[] = {{-2.16, .80}, {-1.8, .93}, {-1.2, .985}, {-.3, .875}, {.4, .885}, {1.3, .97}, {1.9, .87}, {2.3, .62}};
constant float2 ream_top[] = {{-2.52, 2.10}, {-2.4, 2.16}, {-1.2, 2.20}, {.5, 2.19}, {.95, 2.12}, {1.25, 1.92}, {1.72, 1.30}, {1.9, 1.19}, {2.2, 1.13}, {2.36, 1.05}, {2.46, .98}};
constant float2 ream_plan[] = {{-2.52, .92}, {-2.3, .965}, {0, .975}, {1.4, .955}, {2.1, .88}, {2.44, .72}};
constant float2 platen_top[] = {{-2.75, 1.19}, {-.9, 1.20}, {.8, 1.20}, {1.0, 1.23}, {2.1, 1.19}, {2.45, 1.14}, {2.62, 1.09}};
constant float2 platen_roof[] = {{-1.02, 1.80}, {-.92, 1.87}, {-.5, 1.93}, {.1, 1.92}, {.42, 1.80}, {.88, 1.18}};
constant float2 platen_plan[] = {{-2.75, .95}, {-2.6, .98}, {0, .985}, {1.0, .985}, {2.2, .96}, {2.62, .88}};

static float top_(float x) {
  switch (SCENE) {
    case MARGIN: return curve(x, margin_top);
    case SERIF: return curve(x, serif_top);
    case BLEED: return curve(x, bleed_top);
    case KERNING: return curve(x, kern_top);
    case REAM: return curve(x, ream_top);
    default: return curve(x, platen_top);
  }
}
static float roof_(float x) {
  switch (SCENE) {
    case MARGIN: return curve(x, margin_roof);
    case SERIF: return curve(x, serif_roof);
    case BLEED: return curve(x, bleed_roof);
    case KERNING: return curve(x, kern_roof);
    case PLATEN: return curve(x, platen_roof);
    default: return 0;
  }
}
static float plan_(float x) {
  switch (SCENE) {
    case MARGIN: return curve(x, margin_plan);
    case SERIF: return curve(x, serif_plan);
    case BLEED: return curve(x, bleed_plan);
    case KERNING: return curve(x, kern_plan);
    case REAM: return curve(x, ream_plan);
    default: return curve(x, platen_plan);
  }
}

// Side windows, one or two panes.
constant float2 margin_w1[] = {{-.22, .99}, {-.20, 1.40}, {.26, 1.355}, {.80, 1.0}};
constant float2 margin_w2[] = {{-1.36, 1.02}, {-1.24, 1.30}, {-.32, 1.405}, {-.34, .99}};
constant float2 serif_w1[] = {{-.16, 1.0}, {-.14, 1.345}, {.12, 1.335}, {.52, 1.17}, {.80, .985}};
constant float2 serif_w2[] = {{-1.42, 1.05}, {-1.0, 1.26}, {-.58, 1.345}, {-.26, 1.35}, {-.28, 1.0}};
constant float2 bleed_w1[] = {{-1.28, .985}, {-.92, 1.10}, {-.45, 1.17}, {-.02, 1.13}, {.32, 1.02}, {.58, .885}, {-.3, .89}};
constant float2 kern_w1[] = {{-.98, .92}, {-.62, 1.03}, {-.25, 1.06}, {.14, 1.0}, {.50, .88}, {.74, .765}, {-.25, .80}};
constant float2 ream_w1[] = {{.42, 1.34}, {.42, 1.90}, {1.0, 1.90}, {1.44, 1.34}};
constant float2 platen_w1[] = {{-.70, 1.28}, {-.68, 1.80}, {.10, 1.80}, {.34, 1.70}, {.62, 1.28}};

static float panes(float2 p) {
  switch (SCENE) {
    case MARGIN: return min(poly(p, margin_w1), poly(p, margin_w2)) - .015;
    case SERIF: return min(poly(p, serif_w1), poly(p, serif_w2)) - .015;
    case BLEED: return poly(p, bleed_w1) - .02;
    case KERNING: return poly(p, kern_w1) - .02;
    case REAM: return poly(p, ream_w1) - .03;
    default: return poly(p, platen_w1) - .03;
  }
}
/// Door lines and other gaps, seen from the side.
static float gaps(float2 p) {
  float d = 9;
  switch (SCENE) {
    case MARGIN:
      d = min(d, seg(p, float2(-.27, .32), float2(-.27, .98)));
      d = min(d, seg(p, float2(-.27, .32), float2(.72, .32)));
      d = min(d, seg(p, float2(.72, .32), float2(.84, .98)));
      break;
    case SERIF:
      d = min(d, seg(p, float2(-.21, .30), float2(-.21, 1.0)));
      d = min(d, seg(p, float2(-.90, .30), float2(.82, .30)));
      d = min(d, seg(p, float2(.82, .30), float2(.88, .97)));
      d = min(d, seg(p, float2(-1.22, .72), float2(-.90, .30)));
      d = min(d, seg(p, float2(-1.22, .72), float2(-1.24, 1.02)));
      break;
    case BLEED:
      d = min(d, seg(p, float2(-.72, .26), float2(-.62, .88)));
      d = min(d, seg(p, float2(-.72, .26), float2(.58, .24)));
      d = min(d, seg(p, float2(.58, .24), float2(.66, .86)));
      break;
    case KERNING:
      d = min(d, seg(p, float2(-.62, .24), float2(-.50, .78)));
      d = min(d, seg(p, float2(-.62, .24), float2(.66, .22)));
      d = min(d, seg(p, float2(.66, .22), float2(.78, .74)));
      break;
    case REAM:
      d = min(d, seg(p, float2(.34, .36), float2(.34, 2.02)));
      d = min(d, seg(p, float2(.34, .36), float2(1.20, .36)));
      d = min(d, seg(p, float2(1.20, .9), float2(1.20, .36)));
      d = min(d, seg(p, float2(1.20, .9), float2(1.50, 1.28)));
      d = min(d, seg(p, float2(-1.0, .36), float2(-1.0, 2.02)));
      d = min(d, seg(p, float2(-1.0, .36), float2(.34, .36)));
      d = min(d, seg(p, float2(-2.3, 1.22), float2(-1.0, 1.22)));
      break;
    default:
      d = min(d, seg(p, float2(-.80, .56), float2(-.80, 1.22)));
      d = min(d, seg(p, float2(-.80, .56), float2(.72, .56)));
      d = min(d, seg(p, float2(.72, .56), float2(.76, 1.20)));
      d = min(d, seg(p, float2(-1.02, .5), float2(-1.02, 1.2)));
  }
  return d;
}
/// Shut lines on the bonnet, seen from above. q = (x, |z|).
static float bonnet(float2 q) {
  switch (SCENE) {
    case MARGIN: return min(seg(q, float2(1.0, 0), float2(.96, .60)), seg(q, float2(.96, .60), float2(1.62, .50)));
    case SERIF: return min(seg(q, float2(1.1, 0), float2(1.0, .70)), seg(q, float2(1.0, .70), float2(2.08, .56)));
    case BLEED: return min(seg(q, float2(.92, 0), float2(.80, .62)), seg(q, float2(.80, .62), float2(2.05, .46)));
    case KERNING: return min(seg(q, float2(1.24, 0), float2(1.16, .48)), seg(q, float2(1.16, .48), float2(2.02, .34)));
    case PLATEN: return min(seg(q, float2(1.05, 0), float2(1.0, .74)), seg(q, float2(1.0, .74), float2(2.5, .70)));
    default: return 9;
  }
}
/// Headlamps, tail lamps and the dark mouth, seen from the front. q = (|z|, y).
static float lamps(float2 q) {
  switch (SCENE) {
    case MARGIN: return length(q - float2(.55, .66)) - .105;
    case SERIF: return box2(rot(q - float2(.60, .665), .10), float2(.175, .050), .02);
    case BLEED: return box2(rot(q - float2(.62, .60), .22), float2(.18, .024), .02);
    case KERNING: return min(box2(rot(q - float2(.66, .55), .5), float2(.13, .016), .012), box2(rot(q - float2(.60, .475), .5), float2(.11, .014), .012));
    case REAM: return box2(q - float2(.70, .78), float2(.11, .115), .04);
    default: return length(q - float2(.70, .90)) - .115;
  }
}
static float tails(float2 q) {
  switch (SCENE) {
    case MARGIN: return box2(q - float2(.60, .80), float2(.055, .12), .03);
    case SERIF: return box2(q - float2(.55, .83), float2(.24, .045), .03);
    case BLEED: return box2(q - float2(0, .77), float2(.74, .018), .015);
    case KERNING: return min(box2(q - float2(.52, .74), float2(.26, .014), .01), box2(q - float2(.52, .68), float2(.26, .014), .01));
    case REAM: return box2(q - float2(.87, 1.15), float2(.045, .24), .03);
    default: return box2(q - float2(.90, .95), float2(.045, .13), .02);
  }
}
static float mouth(float2 q) {
  switch (SCENE) {
    case MARGIN: return min(box2(q - float2(0, .42), float2(.44, .065), .05), box2(q - float2(0, .66), float2(.34, .028), .02));
    case SERIF: return min(box2(q - float2(0, .40), float2(.56, .08), .05), box2(q - float2(0, .63), float2(.36, .050), .03));
    case BLEED: return box2(q - float2(0, .37), float2(.56 - .4 * max(0.0, q.y - .37), .115), .05);
    case KERNING: return min(box2(q - float2(.46, .28), float2(.20, .07), .03), box2(q - float2(0, .26), float2(.22, .035), .02));
    case REAM: return min(box2(q - float2(0, .54), float2(.62, .085), .03), box2(q - float2(0, .755), float2(.50, .055), .03));
    default: return box2(q - float2(0, .90), float2(.50, .135), .03);
  }
}

static float arch(float3 p, float x, float R) { return length(float2(p.x - x, p.y - R)) - (R + .055); }

static float shell(float3 p) {
  float3 q = float3(p.xy, abs(p.z));
  Spec s = SP;
  float bend = s.nose * q.z * q.z;
  float W = plan_(q.x);
  float low = max(0.0, .46 - q.y);
  float side = q.z - W + low * low * .55;
  if (SCENE == REAM) side += max(0.0, q.y - 1.2) * s.lean;
  if (SCENE == BLEED) side += .018 * smoothstep(.10, .0, abs(q.y - .56)) * smoothstep(1.3, .8, abs(q.x + .05));
  if (SCENE == KERNING) {
    // Air intake behind the door.
    float in = seg(q.xy, float2(-1.0, .62), float2(-.60, .40)) - .11;
    side += .10 * smoothstep(.05, -.05, in);
  }
  if (SCENE == SERIF || SCENE == MARGIN) side += .008 * smoothstep(.03, .0, abs(q.y - .74));
  float topY = top_(q.x + bend * .35);
  float d = smax((q.y - topY) * .84, side * .96, SCENE == REAM ? .16 : (SCENE == PLATEN ? .09 : .13));
  d = smax(d, s.bot - q.y, .05);
  d = smax(d, q.x + bend - s.x1, .10);
  d = smax(d, s.x0 + bend * .45 - q.x, SCENE == REAM ? .10 : .10);
  if (SCENE != REAM) {
    float in = W - (SCENE == PLATEN ? .06 : .075) - max(0.0, q.y - s.belt) * s.lean;
    float c = smax((q.y - roof_(q.x + bend * .55 * sign(q.x + .3))) * .80, (q.z - in) * .94, .11);
    c = max(c, s.belt - .25 - q.y);
    // The cabin ends inside the body.
    c = max(c, max(q.x - (SCENE == PLATEN ? .90 : (SCENE == BLEED ? .88 : 1.14)), (SCENE == PLATEN ? -.98 : s.x0 + .16) - q.x));
    d = smin(d, c, SCENE == PLATEN ? .05 : .045);
  }
  if (SCENE == PLATEN) d = smax(d, -box(q - float3(-1.86, 1.12, 0), float3(.80, .42, .86), .03), .02);
  // Swell over the wheels.
  float af = arch(q, s.wf, s.R), ar = arch(q, s.wr, s.R);
  float a = min(af, ar);
  float swell = SCENE == PLATEN ? .05 : (SCENE == KERNING || SCENE == BLEED ? .012 : .014);
  if (q.y < s.R * 2 + .3) d -= swell * smoothstep(.13, .02, abs(a - .01));
  d = smax(d, -max(a, W - .36 - q.z), .018);
  // Gaps between panels.
  bool beside = q.z > W - .24 && q.y < s.belt + .10;
  if (beside) d += .010 * smoothstep(.0085, .003, gaps(q.xy));
  if (SCENE == REAM && q.z > .8) d += .010 * smoothstep(.0085, .003, gaps(q.xy));
  if (q.y > .45 && q.x > 0) d += .009 * smoothstep(.008, .003, bonnet(q.xz));
  // Lamps, mouth and windows sit a little deeper.
  if (q.x > s.x1 - .60) {
    d += .020 * smoothstep(.006, -.012, mouth(q.zy)) + .007 * smoothstep(.004, -.004, lamps(q.zy));
  }
  if (q.x < s.x0 + .30) d += .006 * smoothstep(.004, -.004, tails(q.zy));
  if (q.y > s.belt - .06 && q.z > .35) d += .010 * smoothstep(.004, -.004, panes(q.xy));
  return d;
}

static float2 wheel(float3 p, float R, float tw) {
  // p in wheel space, z outwards. Returns distance and part.
  float r = length(p.xy);
  float tyre = cylZ(p, R, tw, .035);
  tyre = max(tyre, -(cylZ(p - float3(0, 0, tw), R * .74, .055, .01)));
  float tread = .004 * smoothstep(.25, .45, abs(fract(atan2(p.y, p.x) * 14 / 6.2831853 * 3) - .5)) * step(R - .02, r);
  tyre += tread;
  float a = atan2(p.y, p.x);
  int n = SCENE == KERNING ? 10 : (SCENE == BLEED ? 5 : (SCENE == SERIF ? 7 : (SCENE == PLATEN ? 6 : 8)));
  float w = 6.2831853 / n;
  float k = (fract(a / w + .5) - .5) * w;
  float2 s = float2(cos(k), sin(k)) * r;
  float zc = tw - .030 - .035 * (1 - r / R);
  float half_ = (SCENE == BLEED ? .040 : (SCENE == KERNING ? .015 : .024)) * (1.35 - r / R * .5);
  float rim = box(float3(s.x - R * .38, s.y, p.z - zc), float3(R * .36, half_, .016), .006);
  if (SCENE == REAM || SCENE == PLATEN || SCENE == MARGIN) {
    // Pressed steel with round holes.
    float2 h = float2(cos(k), sin(k)) * r - float2(R * .50, 0);
    rim = max(cylZ(p - float3(0, 0, zc - .012), R * .72, .014, .006), -(length(h) - R * (SCENE == MARGIN ? .075 : .10)));
    rim = min(rim, torusZ(p - float3(0, 0, zc), R * .30, .012));
  }
  rim = min(rim, torusZ(p - float3(0, 0, tw - .012), R * .735, .014));
  float hub = cylZ(p - float3(0, 0, zc + .004), R * .15, .020, .008);
  rim = min(rim, hub);
  float disc = cylZ(p - float3(0, 0, -.01), R * .56, .010, .004);
  float back = cylZ(p - float3(0, 0, -tw * .3), R * .72, .03, 0);
  float2 o = float2(tyre, TYRE);
  if (rim < o.x) o = float2(rim, RIM);
  if (disc < o.x) o = float2(disc, HUB);
  if (back < o.x) o = float2(back, DARK);
  return o;
}
static float2 best(float2 a, float2 b) { return a.x < b.x ? a : b; }

static float2 car(float3 p) {
  Spec s = SP;
  float3 q = float3(p.xy, abs(p.z));
  float2 o = float2(shell(p), PAINT);
  float W = SCENE == REAM ? .965 : (SCENE == PLATEN ? 1.0 : (SCENE == MARGIN ? .80 : .90));
  if (SCENE == BLEED || SCENE == KERNING) W = .955;
  float zc = W - s.tw + .005;
  for (int i = 0; i < 2; i++) {
    float x = i == 0 ? s.wf : s.wr;
    float3 w = q - float3(x, s.R, zc);
    if (length(w) - s.R - .1 < o.x) o = best(o, wheel(w, s.R, s.tw));
  }
  // Underneath, so light does not shine through.
  o = best(o, float2(box(p - float3(0, s.bot + .06, 0), float3(s.x1 - .35, .05, .62), .02), DARK));
  // Mirrors.
  float mx = SCENE == MARGIN ? .74 : (SCENE == SERIF ? .74 : (SCENE == BLEED ? .52 : (SCENE == KERNING ? .72 : (SCENE == REAM ? 1.30 : .66))));
  float my = SCENE == REAM ? 1.45 : (SCENE == PLATEN ? 1.40 : s.belt + .10);
  float3 mp = q - float3(mx, my, W + .04);
  if (SCENE == REAM || SCENE == PLATEN) {
    o = best(o, float2(box(mp - float3(0, .04, .03), float3(.035, .15, .09), .03), DARK));
    o = best(o, float2(capsule(mp, float3(0, -.08, -.14), float3(0, -.02, 0), .016), DARK));
  } else {
    o = best(o, float2(ell(mp, float3(.065, .055, .095)), PAINT));
    o = best(o, float2(capsule(mp, float3(.0, -.09, -.14), float3(0, -.02, -.04), .016), DARK));
  }
  // Handles.
  float hx = SCENE == MARGIN ? -.12 : (SCENE == SERIF ? -.05 : (SCENE == REAM ? .52 : (SCENE == PLATEN ? -.62 : -.50)));
  float hy = SCENE == REAM ? 1.16 : (SCENE == PLATEN ? 1.08 : (SCENE == KERNING ? .62 : (SCENE == BLEED ? .74 : .83)));
  float hw = plan_(hx);
  o = best(o, float2(box(q - float3(hx, hy, hw + .006), float3(.085, .013, .016), .012), SCENE == PLATEN || SCENE == REAM ? DARK : PAINT));
  if (SCENE == SERIF) o = best(o, float2(box(q - float3(-.78, .85, plan_(-.78) + .006), float3(.085, .013, .016), .012), PAINT));
  if (SCENE == BLEED) {
    // Splitter, tail lip and two pipes.
    o = best(o, float2(box(q - float3(2.02, .155, 0), float3(.22, .012, .74), .01), DARK));
    float3 l = q - float3(-2.03, .955, 0);
    o = best(o, float2(box(float3(rot(l.xy, .22), l.z), float3(.13, .012, .70), .01), PAINT));
    o = best(o, float2(max(cylX(q - float3(-2.14, .30, .48), .055, .09, .01), -cylX(q - float3(-2.2, .30, .48), .042, .1)), CHROME));
  }
  if (SCENE == KERNING) {
    o = best(o, float2(box(q - float3(2.05, .125, 0), float3(.24, .010, .78), .008), DARK));
    float3 l = q - float3(-1.98, 1.13, 0);
    o = best(o, float2(box(float3(rot(l.xy, .16), l.z), float3(.15, .014, .84), .012), DARK));
    o = best(o, float2(box(q - float3(-1.92, 1.0, .50), float3(.06, .13, .012), .008), DARK));
    for (int i = 0; i < 3; i++) {
      o = best(o, float2(box(q - float3(-2.08, .24, .12 + .16 * i), float3(.12, .07, .008), .004), DARK));
    }
    o = best(o, float2(max(cylX(q - float3(-2.12, .50, .10), .055, .08, .01), -cylX(q - float3(-2.2, .50, .10), .042, .1)), CHROME));
  }
  if (SCENE == PLATEN) {
    // Bumpers, roll bar with lamps, running boards.
    o = best(o, float2(box(q - float3(2.66, .60, 0), float3(.07, .10, .92), .03), CHROME));
    o = best(o, float2(box(q - float3(-2.78, .62, 0), float3(.06, .08, .88), .03), CHROME));
    o = best(o, float2(capsule(q, float3(-1.12, 1.15, .82), float3(-1.18, 1.98, .72), .035), DARK));
    o = best(o, float2(capsule(q, float3(-1.18, 1.98, .72), float3(-1.18, 2.0, 0), .035), DARK));
    o = best(o, float2(cylX(q - float3(-1.12, 2.10, .26), .085, .05, .015), DARK));
    o = best(o, float2(cylX(q - float3(-1.12, 2.10, .64), .085, .05, .015), DARK));
    o = best(o, float2(box(q - float3(-.05, .43, .95), float3(1.0, .03, .10), .02), DARK));
  }
  if (SCENE == REAM) {
    o = best(o, float2(box(q - float3(-.1, .36, .975), float3(1.0, .045, .018), .012), DARK));
    // Roof rack.
    for (int i = 0; i < 4; i++) o = best(o, float2(capsule(q, float3(-2.0 + i * .75, 2.235, .70), float3(-2.0 + i * .75, 2.235, 0), .018), DARK));
    o = best(o, float2(capsule(q, float3(-2.1, 2.235, .70), float3(.35, 2.235, .70), .022), DARK));
  }
  if (SCENE == MARGIN) {
    o = best(o, float2(box(q - float3(1.72, .40, 0), float3(.05, .03, .50), .02), CHROME));
  }
  return o;
}

// Dogear: open frame, big wheels.
static float2 buggy(float3 p) {
  float3 q = float3(p.xy, abs(p.z));
  float2 o = float2(9, PAINT);
  const float R = .44;
  for (int i = 0; i < 2; i++) {
    float x = i == 0 ? 1.18 : -1.05, tw = i == 0 ? .13 : .17, z = i == 0 ? .76 : .74, r = i == 0 ? R : R + .02;
    float3 w = q - float3(x, r, z);
    float a = atan2(w.y, w.x), l = length(w.xy);
    float tyre = length(float2(l - (r - .13), w.z * .85)) - .13;
    tyre = smax(tyre, abs(w.z) - tw, .03);
    // Blocks of the tread.
    float2 u = float2(fract(a * 11 / 6.2831853 * 2 + (w.z > 0 ? .5 : 0)) - .5, abs(w.z) - .06);
    tyre -= .020 * smoothstep(.30, .22, abs(u.x)) * smoothstep(.06, .045, abs(u.y)) * smoothstep(r - .08, r - .03, l);
    o = best(o, float2(tyre, TYRE));
    float rim = max(cylZ(w - float3(0, 0, .05), r * .56, .03, .01), -(length(float2(abs(fract(a * 6 / 6.2831853) - .5) * .36, l - r * .36)) - .052));
    o = best(o, float2(rim, SECOND));
    o = best(o, float2(cylZ(w - float3(0, 0, .07), .07, .05, .01), CHROME));
    o = best(o, float2(cylZ(w, r * .56, .02), DARK));
    // Arms and spring.
    o = best(o, float2(capsule(q, float3(x * .72, .48, .28), float3(x, .42, z - .12), .026), DARK));
    o = best(o, float2(capsule(q, float3(x * .95, .46, .28), float3(x, .42, z - .12), .026), DARK));
    float3 sa = float3(x * .86, .92, .34), sb = float3(x, .46, z - .16);
    o = best(o, float2(capsule(q, sa, sb, .022), CHROME));
    float h = clamp(dot(q - sa, sb - sa) / dot(sb - sa, sb - sa), .12, .72);
    o = best(o, float2(length(q - mix(sa, sb, h)) - .040 - .010 * sin(h * 70), SECOND));
  }
  // Tub and nose.
  float tub = smax(box(p - float3(.05, .50, 0), float3(1.10, .16, .38), .06), dot(p.xy - float2(1.0, .62), normalize(float2(.5, .86))), .06);
  o = best(o, float2(tub, PAINT));
  float3 no = q - float3(1.10, .64, 0);
  o = best(o, float2(smax(ell(no, float3(.62, .22, .36)), -no.y - .10, .04), PAINT));
  float3 fe = q - float3(1.12, .92, .74);
  float fend = max(abs(length(fe.xy + float2(.0, .48)) - .56) - .012, abs(fe.z) - .15) ;
  fend = max(fend, .18 - fe.y - .20);
  o = best(o, float2(max(fend - .006, -(fe.y + .12)), PAINT));
  // Frame.
  float t = 9;
  t = min(t, capsule(q, float3(.62, .74, .44), float3(.16, 1.50, .40), .030));
  t = min(t, capsule(q, float3(.16, 1.50, .40), float3(-.62, 1.52, .38), .030));
  t = min(t, capsule(q, float3(-.62, 1.52, .38), float3(-1.30, .84, .32), .030));
  t = min(t, capsule(q, float3(-.62, 1.52, .38), float3(-.62, .62, .46), .030));
  t = min(t, capsule(q, float3(.62, .74, .44), float3(-.62, .70, .48), .030));
  t = min(t, capsule(q, float3(-.62, .70, .48), float3(-1.30, .84, .32), .026));
  t = min(t, capsule(q, float3(.16, 1.50, .40), float3(.16, 1.50, 0), .028));
  t = min(t, capsule(q, float3(-.62, 1.52, .38), float3(-.62, 1.52, 0), .028));
  t = min(t, capsule(q, float3(-1.30, .84, .32), float3(-1.30, .84, 0), .026));
  t = min(t, capsule(q, float3(1.62, .50, .26), float3(1.62, .50, 0), .030));
  t = min(t, capsule(q, float3(1.62, .50, .26), float3(1.30, .66, .30), .026));
  o = best(o, float2(t, DARK));
  // Seats.
  float3 s = q - float3(-.30, .74, .20);
  o = best(o, float2(smin(box(s, float3(.24, .06, .16), .05), box(float3(rot(s.xy - float2(-.26, .26), -.22), s.z), float3(.06, .30, .16), .05), .06), SEAT));
  // Wheel, lamps, engine, exhaust, spare fuel.
  float3 st = float3(rot(p.xy - float2(.28, .98), .9), p.z + .20);
  o = best(o, float2(torusY(st.xyz, .14, .014), DARK));
  o = best(o, float2(cylX(q - float3(1.56, .80, .20), .10, .05, .02), LAMP));
  o = best(o, float2(cylX(q - float3(1.52, .80, .20), .112, .05, .02), DARK));
  for (int i = 0; i < 2; i++) {
    o = best(o, float2(cylX(q - float3(.24, 1.62, .11 + i * .22), .075, .035, .015), LAMP));
    o = best(o, float2(cylX(q - float3(.21, 1.62, .11 + i * .22), .085, .04, .015), DARK));
  }
  o = best(o, float2(box(p - float3(-1.0, .74, 0), float3(.24, .18, .22), .04), DARK));
  o = best(o, float2(box(q - float3(-1.0, .92, .10), float3(.18, .06, .05), .02), CHROME));
  o = best(o, float2(capsule(q, float3(-1.10, .70, .24), float3(-1.52, .98, .20), .045), CHROME));
  o = best(o, float2(box(q - float3(-1.36, .80, 0), float3(.02, .02, .22), .01), TAIL));
  return o;
}

// Gnat: a step-through electric scooter.
static float2 scooter(float3 p) {
  float3 q = float3(p.xy, abs(p.z));
  float2 o = float2(9, PAINT);
  const float R = .225;
  for (int i = 0; i < 2; i++) {
    float3 w = p - float3(i == 0 ? .66 : -.60, R, 0);
    o = best(o, float2(torusZ(w, R - .055, .055), TYRE));
    float3 a = float3(w.xy, abs(w.z));
    o = best(o, float2(cylZ(a, R * .62, .032, .02), RIM));
    o = best(o, float2(cylZ(a, R * .26, .046, .015), HUB));
  }
  // Leg shield: a bent plate.
  float3 l = p - float3(.40, .62, 0);
  l.x += .30 * (l.y + .05) * 1 - .9 * l.z * l.z;
  float shield = box(l, float3(.022, .33, .215 - .10 * smoothstep(.05, .34, l.y) - .03 * smoothstep(-.1, -.34, l.y)), .02);
  o = best(o, float2(shield, PAINT));
  // Floor.
  float3 f = p - float3(.06, .285, 0);
  f.y -= .05 * smoothstep(.10, .40, f.x) * 1.5;
  o = best(o, float2(box(f, float3(.40, .030, .155), .028), PAINT));
  o = best(o, float2(box(f - float3(0, .034, 0), float3(.26, .008, .125), .008), DARK));
  // Rear body.
  float3 b = p - float3(-.46, .50, 0);
  float w = .17 - .05 * smoothstep(-.05, -.36, b.x) - .03 * smoothstep(.05, .25, b.x);
  float body = smax(length(float2(b.x * .86, b.y * 1.15)) - .30, abs(b.z) - w, .10);
  body = smax(body, -(length(p.xy - float2(-.60, R)) - .27), .03);
  o = best(o, float2(body, PAINT));
  o = best(o, float2(abs(length(float2(b.x * .86, b.y * 1.15)) - .235) < .006 && abs(b.z) > .08 ? body + .002 : 9.0, DARK));
  // Seat, front guard, steering.
  float3 s = p - float3(-.44, .79, 0);
  s.y += .16 * s.x * s.x - .035 * smoothstep(.0, -.3, s.x);
  o = best(o, float2(box(s, float3(.33, .045, .125 - .035 * smoothstep(.0, .33, s.x)), .042), SEAT));
  float3 g = p - float3(.66, R, 0);
  float guard = max(abs(length(g.xy) - .275) - .014, abs(g.z) - .082);
  guard = max(guard, dot(g.xy, normalize(float2(.35, -.94))) + .06);
  o = best(o, float2(guard - .006, PAINT));
  o = best(o, float2(capsule(q, float3(.66, R, .075), float3(.52, .52, .05), .018), CHROME));
  o = best(o, float2(capsule(p, float3(.36, .80, 0), float3(.29, 1.04, 0), .035), PAINT));
  o = best(o, float2(ell(p - float3(.33, 1.03, 0), float3(.11, .085, .105)), PAINT));
  o = best(o, float2(cylX(p - float3(.425, 1.035, 0), .068, .022, .012), LAMP));
  o = best(o, float2(torusZ((p - float3(.44, 1.035, 0)).zyx, .070, .009), CHROME));
  o = best(o, float2(capsule(q, float3(.27, 1.07, .08), float3(.20, 1.10, .24), .014), CHROME));
  o = best(o, float2(capsule(q, float3(.20, 1.10, .23), float3(.17, 1.105, .335), .021), DARK));
  o = best(o, float2(capsule(q, float3(.24, 1.10, .18), float3(.30, 1.27, .24), .007), CHROME));
  o = best(o, float2(ell(q - float3(.295, 1.30, .25), float3(.018, .048, .062)), CHROME));
  // Tail lamp, rack, stand.
  o = best(o, float2(box(p - float3(-.795, .60, 0), float3(.022, .035, .06), .02), TAIL));
  o = best(o, float2(capsule(q, float3(-.70, .78, .08), float3(-.92, .80, .08), .010), CHROME));
  o = best(o, float2(capsule(q, float3(-.92, .80, .08), float3(-.92, .80, 0), .010), CHROME));
  o = best(o, float2(capsule(p, float3(-.12, .27, -.12), float3(-.20, .015, -.21), .012), DARK));
  return o;
}

// Courier 3: a bare motorcycle with a messenger's box.
static float2 bike(float3 p) {
  float3 q = float3(p.xy, abs(p.z));
  float2 o = float2(9, PAINT);
  const float R = .315;
  for (int i = 0; i < 2; i++) {
    float3 w = p - float3(i == 0 ? .74 : -.70, R, 0);
    float tw = i == 0 ? .060 : .080;
    float l = length(w.xy), a = atan2(w.y, w.x);
    float ty = length(float2(l - (R - tw), w.z)) - tw;
    ty += .0022 * smoothstep(.30, .42, abs(fract(a * 7.003 + abs(w.z) * 9) - .5));
    o = best(o, float2(ty, TYRE));
    o = best(o, float2(max(abs(l - (R - tw * 1.75)) - .014, abs(w.z) - .045) - .004, SECOND));
    float k = (fract(a / 1.2566 + .5) - .5) * 1.2566;
    float2 s = float2(cos(k), sin(k)) * l;
    o = best(o, float2(box(float3(s.x - .12, abs(s.y) - .020 * (1 - s.x), w.z), float3(.11, .008, .018), .006), SECOND));
    o = best(o, float2(cylZ(w, .045, .06, .01), DARK));
    o = best(o, float2(max(cylZ(float3(w.xy, abs(w.z) - .072), .125, .004), .075 - l), CHROME));
  }
  // Fork.
  o = best(o, float2(capsule(q, float3(.74, R, .098), float3(.46, .96, .085), .021), CHROME));
  o = best(o, float2(capsule(q, float3(.74, R, .098), float3(.625, .57, .092), .029), DARK));
  o = best(o, float2(box(p - float3(.475, .90, 0), float3(.035, .02, .11), .012), DARK));
  // Tank, seat, tail.
  float3 t = p - float3(.17, .87, 0);
  t.xy = rot(t.xy, .12);
  float tank = smax(ell(t, float3(.31, .155, .150)), -t.y - .085, .05);
  tank = smax(tank, -(ell(float3(t.x + .16, t.y + .06, abs(t.z) - .185), float3(.15, .11, .075))), .03);
  o = best(o, float2(tank, PAINT));
  o = best(o, float2(cylY(t - float3(.05, .153, 0), .035, .012, .006), CHROME));
  float3 s = p - float3(-.36, .835, 0);
  s.y -= .04 * smoothstep(-.05, -.32, s.x);
  o = best(o, float2(box(s, float3(.27, .036, .105 - .025 * smoothstep(-.05, .27, s.x)), .034), SEAT));
  float3 ta = p - float3(-.66, .86, 0);
  o = best(o, float2(smax(ell(ta, float3(.20, .075, .10)), -ta.y - .02, .03), PAINT));
  o = best(o, float2(box(p - float3(-.845, .855, 0), float3(.012, .018, .05), .01), TAIL));
  // Frame and swing arm.
  o = best(o, float2(capsule(q, float3(.44, .82, .03), float3(-.20, .74, .10), .020), DARK));
  o = best(o, float2(capsule(q, float3(-.20, .74, .10), float3(-.72, .80, .08), .017), DARK));
  o = best(o, float2(capsule(q, float3(-.20, .74, .10), float3(-.22, .36, .10), .022), DARK));
  o = best(o, float2(capsule(q, float3(.42, .78, .03), float3(.30, .32, .09), .020), DARK));
  o = best(o, float2(capsule(q, float3(-.18, .42, .11), float3(-.70, R, .115), .025), SECOND));
  o = best(o, float2(capsule(p, float3(-.44, .44, .0), float3(-.36, .74, .0), .032 + .006 * sin(p.y * 130)), SECOND));
  // Engine: case, cylinder with fins, pipe.
  o = best(o, float2(smin(box(p - float3(.02, .40, 0), float3(.21, .12, .13), .05), cylZ(q - float3(-.08, .40, .13), .095, .03, .02), .02), DARK));
  o = best(o, float2(cylZ(q - float3(-.08, .40, .155), .060, .012, .006), CHROME));
  float3 c = p - float3(.10, .61, 0);
  c.xy = rot(c.xy, .20);
  float fins = box(c, float3(.090, .115, .105), .015) + .010 * smoothstep(.15, .35, abs(fract(c.y * 34) - .5));
  o = best(o, float2(fins, HUB));
  float pipe = capsule(p, float3(.20, .60, .06), float3(.33, .44, .10), .024);
  pipe = smin(pipe, capsule(p, float3(.33, .44, .10), float3(.18, .245, .13), .024), .04);
  pipe = smin(pipe, capsule(p, float3(.18, .245, .13), float3(-.34, .27, .15), .024), .04);
  o = best(o, float2(pipe, CHROME));
  o = best(o, float2(capsule(p, float3(-.34, .27, .15), float3(-.70, .38, .165), .044), DARK));
  // Bars, lamp, mirrors, clock.
  o = best(o, float2(capsule(q, float3(.44, .99, .04), float3(.40, 1.05, .20), .012), DARK));
  o = best(o, float2(capsule(q, float3(.40, 1.05, .19), float3(.31, 1.04, .37), .012), DARK));
  o = best(o, float2(capsule(q, float3(.35, 1.045, .28), float3(.30, 1.04, .385), .019), DARK));
  o = best(o, float2(ell(p - float3(.55, .93, 0), float3(.095, .092, .092)), DARK));
  o = best(o, float2(cylX(p - float3(.625, .93, 0), .080, .016, .010), LAMP));
  o = best(o, float2(torusZ((p - float3(.625, .93, 0)).zyx, .084, .010), CHROME));
  o = best(o, float2(capsule(q, float3(.36, 1.05, .25), float3(.38, 1.19, .30), .006), DARK));
  o = best(o, float2(ell(q - float3(.385, 1.215, .315), float3(.014, .036, .055)), DARK));
  // Guards and the box.
  float3 g = p - float3(.74, R, 0);
  float gu = max(max(abs(length(g.xy) - .355) - .006, abs(g.z) - .062), dot(g.xy, normalize(float2(.45, -.89))) + .10);
  o = best(o, float2(gu - .005, PAINT));
  o = best(o, float2(box(p - float3(-.66, 1.085, 0), float3(.165, .135, .165), .022), SECOND));
  o = best(o, float2(box(p - float3(-.66, 1.15, 0), float3(.170, .006, .170), .004), DARK));
  o = best(o, float2(capsule(q, float3(-.52, .93, .10), float3(-.80, .93, .10), .010), DARK));
  o = best(o, float2(capsule(p, float3(-.10, .30, -.12), float3(-.22, .012, -.24), .012), DARK));
  return o;
}

static float2 all_(float3 p) {
  if (SCENE == GNAT) return scooter(p);
  if (SCENE == COURIER) return bike(p);
  if (SCENE == DUNE) return buggy(p);
  return car(p);
}
static float map(float3 p) { return all_(p).x; }

static Mat look(float3 p, float3 n, constant Params &P) {
  int id = int(all_(p).y + .5);
  float3 q = float3(p.xy, abs(p.z));
  Mat paint = mat(P.color.rgb, .26, .42, 1);
  if (id == PAINT && SCENE != GNAT && SCENE != COURIER && SCENE != DUNE) {
    Spec s = SP;
    Mat glass = mat(float3(.012, .016, .020), .02, 0, 1), black = mat(float3(.02), .4, 0, .6);
    float W = plan_(q.x);
    if (q.y > s.belt - .05 && abs(n.z) > .45 && panes(q.xy) < 0) return glass;
    if (SCENE == REAM) {
      if (n.x > .30 && q.y > 1.24 && q.y < 1.93 && q.z < .80 - (q.y - 1.2) * .10) return glass;
      if (p.x < s.x0 + .10 && n.x < -.8 && box2(float2(q.z - .44, q.y - 1.62), float2(.34, .26), .05) < 0) return glass;
      if (p.x < s.x0 + .10 && abs(q.z) < .006 && q.y < 2.0) return black;
    } else {
      float in = W - .075 - max(0.0, q.y - s.belt) * s.lean;
      float rf = roof_(q.x);
      float up = SCENE == PLATEN ? 1.80 : (SCENE == MARGIN ? 1.40 : (SCENE == SERIF ? 1.335 : (SCENE == BLEED ? 1.17 : 1.05)));
      float lo = SCENE == PLATEN ? 1.27 : s.belt + (SCENE == KERNING ? .02 : .04);
      bool onTop = q.y > lo && q.y < up && q.z < in - .085;
      if (onTop && n.x > .22 && q.x > 0) return glass;
      if (onTop && n.x < -.12 && q.x < -.4 && SCENE != KERNING && SCENE != PLATEN) return glass;
      if (SCENE == PLATEN && n.x < -.8 && q.x < -.9 && q.x > -1.05 && box2(float2(q.z, q.y - 1.56), float2(.62, .20), .05) < 0) return glass;
      if (SCENE == KERNING && onTop && q.x < -.75 && q.x > -1.75 && q.z < .46) {
        // Louvres over the engine.
        return fract(q.x * 7.5) < .62 ? paint : black;
      }
      if (SCENE == BLEED && q.y > .9 && q.z < .12 && fract(q.z * 0 + .5) > 2) return black;
    }
    if (p.x > s.x1 - (SCENE == BLEED ? .40 : (SCENE == KERNING ? .50 : .55)) && n.x > .02 && n.y < (SCENE == KERNING ? .97 : .86)) {
      if (lamps(q.zy) < 0) {
        Mat m = mat(float3(.85, .90, .95), .1, .2, 1);
        // Two lenses behind the cover.
        float2 u = q.zy;
        float2 c = SCENE == SERIF ? float2(abs(u.x - .60) - .08, u.y - .665) : (SCENE == REAM ? float2(u.x - .70, abs(u.y - .78) - .055) : float2(u.x - (SCENE == MARGIN ? .55 : .70), u.y - (SCENE == MARGIN ? .66 : .90)));
        float r = length(c);
        bool strip = SCENE == BLEED || SCENE == KERNING;
        m.glow = strip ? float3(2.2, 2.3, 2.4) : mix(float3(2.4, 2.4, 2.3), float3(.30, .33, .36), smoothstep(.028, .050, r));
        if (!strip) m.glow += float3(1.2) * smoothstep(.010, .004, abs(r - (SCENE == MARGIN || SCENE == PLATEN ? .088 : .055)));
        return m;
      }
      if (lamps(q.zy) < .016 && SCENE != KERNING && SCENE != BLEED) return SCENE == PLATEN || SCENE == MARGIN ? mat(float3(.8), .12, 1, .5) : black;
      if (mouth(q.zy) < 0) {
        bool bar = SCENE == PLATEN ? fract(q.z * 9) < .35 : fract(q.y * 26) < .35;
        return bar && (SCENE == PLATEN || SCENE == SERIF || SCENE == REAM) ? mat(float3(.55), .2, 1, .3) : black;
      }
      if (SCENE == SERIF && mouth(q.zy) < .010 && q.y > .55) return mat(float3(.8), .12, 1, .5);
    }
    if (p.x < s.x0 + .40 && n.x < -.1) {
      if (tails(q.zy) < 0) {
        Mat m = mat(float3(.5, .01, .01), .1, 0, 1);
        m.glow = float3(2.2, .06, .05) * (SCENE == BLEED || SCENE == KERNING ? 1.6 : .8);
        return m;
      }
      if (box2(q.zy - float2(0, SCENE == REAM ? .80 : (SCENE == PLATEN ? .84 : (SCENE == KERNING ? .60 : .62))), float2(.24, .052), .01) < 0 && SCENE != BLEED) return mat(float3(.75, .74, .68), .5, 0, .3);
    }
    if (q.y < s.bot + (SCENE == PLATEN ? .16 : (SCENE == REAM ? .24 : .075)) && SCENE != SERIF) return mat(float3(.025), .5, 0, .35);
    if (arch(q, s.wf, s.R) < .003 || arch(q, s.wr, s.R) < .003) return black;
    // Two-tone and stripes.
    if (SCENE == MARGIN && q.y > 1.41) return mat(float3(.86, .84, .78), .3, 0, 1);
    if (SCENE == BLEED && q.z > .13 && q.z < .27 && q.y > .5 && n.y > .1) return mat(float3(.87, .86, .82), .3, 0, 1);
    if (SCENE == REAM && q.y > .98 && q.y < 1.06 && q.z > .7) return mat(float3(.85, .05, .16), .3, 0, 1);
    if (SCENE == PLATEN && q.y > 1.0 && q.y < 1.05 && q.z > .7) return mat(float3(.86, .84, .78), .3, 0, 1);
  }
  if (SCENE == GNAT && id == PAINT) {
    if (q.x > .30 && q.x < .56 && q.y > .40 && q.y < .90 && q.z < .022 && n.x > .3) return mat(float3(.86, .85, .80), .3, 0, 1);
    if (q.x < -.2 && abs(q.y - .50) < .012 && q.z > .09) return mat(float3(.86, .85, .80), .3, 0, 1);
  }
  if (SCENE == DUNE && id == PAINT && q.z < .09 && n.y > .2 && q.x > .6) return mat(float3(.03), .4, 0, .8);
  if (SCENE == COURIER && id == PAINT && q.z < .035 && n.y > .0 && q.x < .5) return mat(float3(.03), .4, 0, .9);
  switch (id) {
    case PAINT: return paint;
    case TYRE: return mat(float3(.022, .022, .024), .6, 0, .22);
    case RIM: return SCENE == KERNING || SCENE == SERIF ? mat(float3(.10, .10, .11), .22, 1, .6) : (SCENE == PLATEN || SCENE == MARGIN ? mat(float3(.80, .79, .75), .35, .25, .8) : mat(float3(.68, .69, .71), .22, 1, .4));
    case HUB: return mat(float3(.40, .41, .43), .32, 1, .1);
    case LAMP: { Mat m = mat(float3(.85, .90, .95), .1, .2, 1); m.glow = float3(1.7, 1.8, 1.9); return m; }
    case TAIL: { Mat m = mat(float3(.5, .01, .01), .1, 0, 1); m.glow = float3(2.4, .08, .06); return m; }
    case CHROME: return mat(float3(.80, .81, .82), .12, 1, .2);
    case SEAT: return SCENE == GNAT ? mat(float3(.28, .13, .06), .5, 0, .35) : mat(float3(.035, .032, .032), .5, 0, .3);
    case SECOND: return SCENE == COURIER ? mat(float3(.88, .87, .83), .35, 0, .8) : mat(float3(.05), .35, .3, .6);
    default: return mat(float3(.022, .023, .026), .45, 0, .45);
  }
}

/// A dark studio: a wide lamp overhead and a strip on each side. Symmetric, so
/// a picture from the left is the mirror image of one from the right.
static float3 sky(float3 d, constant Params &P) {
  float3 c = mix(float3(.055, .065, .080), float3(.16, .18, .21), smoothstep(-.1, .9, d.y));
  if (d.y > .05) {
    float2 u = d.xz / d.y;
    float top = smoothstep(1.0, .75, max(abs(u.x) / 1.5, abs(u.y + .10) / .62));
    c += float3(3.6, 3.6, 3.7) * top;
  }
  float az = atan2(abs(d.x), d.z), el = asin(clamp(d.y, -1.0, 1.0));
  c += float3(2.7, 2.8, 3.0) * smoothstep(.17, .11, abs(az - 1.22)) * smoothstep(.34, .26, abs(el - .34));
  // A long low lamp behind the camera draws the shoulder line, a weak one fills the side.
  c += float3(2.6, 2.55, 2.5) * smoothstep(.95, .70, az) * smoothstep(.09, .05, abs(el - .50));
  c += float3(.55, .56, .60) * smoothstep(1.3, .4, az) * smoothstep(.30, .05, abs(el - .12));
  // Rim light from behind.
  c += float3(2.4, 2.5, 2.7) * smoothstep(2.55, 2.7, az) * smoothstep(.12, .08, abs(el - .30));
  return c;
}

static float4 haze(constant Params &P) { return float4(0); }
