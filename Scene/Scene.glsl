// Vice Beach Animated Wallpaper: starts as a copy of the template scene.
//
// The whole animation is one pure function: colour = render(pixel, resolution, time, samples).
// This file is compiled twice, unchanged: as Metal on the Mac and as WebGL in the preview.
// README.md > "Writing a scene" lists what both languages accept.
//
// LOOP_SECONDS comes from scene.conf. Time runs from 0 to LOOP_SECONDS and must join up at
// the wrap, so everything that repeats must repeat a whole number of times per loop: use
// cycle() and wave() below, and scroll noise by whole periods (see the clouds).

#define TAU 6.2831853
#define HZ (-0.12)                  // height of the horizon; the screen runs from -0.5 to 0.5

// ---------- helpers: known to work in both languages ----------

float h1(float p) { p = fract(p * 0.1031); p *= p + 33.33; p *= p + p; return fract(p); }
float h2(vec2 p) {
  vec3 q = fract(vec3(p.x, p.y, p.x) * 0.1031);
  q += dot(q, q.yzx + 33.33);
  return fract((q.x + q.y) * q.z);
}
float wrapf(float x, float m) { return x - m * floor(x / m); }
float ss(float a, float b, float x) { return smoothstep(a, b, x); }
// How much of a pixel a shape covers, from its signed distance d. px is one pixel.
float fill(float d, float px) { return clamp(0.5 - d / px, 0.0, 1.0); }
// Where something that happens n times per loop is in its cycle, 0..1. Keep n a whole number.
float cycle(float t, float n) { return fract(t * n / LOOP_SECONDS); }
// A sine wave with n whole periods per loop.
float wave(float t, float n) { return sin(TAU * cycle(t, n)); }
float sdBox(vec2 p, vec2 b) { vec2 d = abs(p) - b; return length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0); }
float sdSeg(vec2 p, vec2 a, vec2 b) {
  vec2 pa = p - a; vec2 ba = b - a;
  return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}
// Value noise that repeats every `period` cells along x, so it can scroll forever.
float vnoise(vec2 p, float period) {
  vec2 i = floor(p); vec2 f = p - i; f = f * f * (3.0 - 2.0 * f);
  float x0 = wrapf(i.x, period); float x1 = wrapf(i.x + 1.0, period);
  return mix(mix(h2(vec2(x0, i.y)), h2(vec2(x1, i.y)), f.x),
             mix(h2(vec2(x0, i.y + 1.0)), h2(vec2(x1, i.y + 1.0)), f.x), f.y);
}
// Five octaves; repeats every 64 units along x.
float fbm(vec2 p) {
  float a = 0.5; float s = 0.0; float per = 64.0;
  for (int i = 0; i < 5; i++) { s += a * vnoise(p, per); p *= 2.0; per *= 2.0; a *= 0.5; }
  return s;
}

// ---------- time of day (d runs 0..1 over one day) ----------

float sunHeight(float d) { return 0.55 * sin(TAU * (d + 0.02)); }      // above the horizon
vec2 sunPos(float d, float asp) { return vec2(-0.40 * asp * cos(TAU * (d + 0.02)), HZ + sunHeight(d)); }
float dayAmt(float d) { return ss(-0.10, 0.15, sunHeight(d)); }
float glowAmt(float d) { return exp(-abs(sunHeight(d)) * 9.0); }    // sunrise and sunset

vec3 horizonCol(float d) {
  vec3 c = mix(vec3(0.07, 0.08, 0.18), vec3(0.62, 0.78, 0.95), dayAmt(d));
  return mix(c, vec3(1.0, 0.48, 0.22), glowAmt(d) * 0.85);
}

// ---------- layers ----------

vec3 sky(vec2 p, float t, float d, float asp, float px) {
  float day = dayAmt(d); float night = 1.0 - day;
  float h = max(p.y - HZ, 0.0);
  vec3 zenith = mix(vec3(0.02, 0.03, 0.09), vec3(0.18, 0.42, 0.85), day);
  vec3 c = mix(horizonCol(d), zenith, ss(0.0, 0.45, h));

  // stars, each twinkling at its own whole number of times per loop
  vec2 g = p * 90.0; vec2 cell = floor(g);
  float pick = h2(cell);
  if (pick > 0.985) {
    vec2 at = (cell + 0.25 + 0.5 * vec2(h2(cell + 3.1), h2(cell + 7.7))) / 90.0;
    float twinkle = 0.65 + 0.35 * wave(t + pick * 40.0, 40.0 + floor(h2(cell + 1.3) * 30.0));
    c += vec3(0.9, 0.92, 1.0) * fill(length(p - at) - 0.6 * px, px) * twinkle * night * ss(0.02, 0.12, h);
  }

  // sun by day, moon by night
  vec2 s = sunPos(d, asp);
  float r = length(p - s);
  vec3 sunCol = mix(vec3(1.0, 0.55, 0.25), vec3(1.0, 0.95, 0.85), day * (1.0 - glowAmt(d)));
  c += sunCol * (0.30 * exp(-r * 6.0) + fill(r - 0.035, px));
  vec2 m = sunPos(fract(d + 0.5), asp);
  c += vec3(0.80, 0.84, 0.95) * (0.10 * exp(-length(p - m) * 9.0) + 0.85 * fill(length(p - m) - 0.022, px)) * night;

  // clouds drift 64 noise units per loop, which fbm repeats after: seamless
  vec2 q = vec2(p.x * 4.0 + t * 64.0 / LOOP_SECONDS, p.y * 9.0);
  float cloud = ss(0.50, 0.78, fbm(q)) * ss(0.06, 0.16, h) * (1.0 - ss(0.32, 0.45, h));
  vec3 cloudCol = mix(vec3(0.10, 0.11, 0.18), vec3(0.97, 0.96, 0.95), day);
  cloudCol = mix(cloudCol, vec3(1.0, 0.62, 0.45), glowAmt(d) * 0.7);
  return mix(c, cloudCol, cloud * 0.85);
}

// Height of the land at x: low hills everywhere, a headland on the right.
float farHills(float x) { return HZ + 0.010 + 0.05 * fbm(vec2(x * 1.6 + 11.0, 3.0)); }
float headland(float x, float asp) {
  float u = x / asp;
  return HZ + 0.008 + 0.11 * ss(0.12, 0.36, u) + 0.02 * fbm(vec2(x * 6.0, 1.0)) * ss(0.10, 0.30, u);
}

vec3 world(vec2 p, float t, float d, float asp, float px) {
  float day = dayAmt(d); float night = 1.0 - day;
  vec3 c = sky(p, t, d, asp, px);
  vec3 haze = horizonCol(d);

  // far hills, softened by haze
  c = mix(c, mix(haze, vec3(0.05, 0.07, 0.12), 0.55) * mix(0.35, 1.0, day), fill(p.y - farHills(p.x), px));

  // sea: the sky's colour at the horizon, darker further down, with a path of glitter under the sun or moon
  if (p.y < HZ + px) {
    float z = max(HZ - p.y, 0.0);                        // 0 at the horizon
    vec3 sea = mix(haze * 0.75, mix(vec3(0.01, 0.03, 0.07), vec3(0.04, 0.22, 0.38), day), ss(0.0, 0.30, z));
    vec2 s = sunPos(d, asp); vec2 m = sunPos(fract(d + 0.5), asp);
    vec2 src = day > 0.5 ? s : m;
    vec3 srcCol = day > 0.5 ? mix(vec3(1.0, 0.60, 0.30), vec3(1.0, 0.95, 0.85), 1.0 - glowAmt(d)) : vec3(0.75, 0.80, 0.95) * 0.6;
    float path = exp(-abs(p.x - src.x) / (0.015 + z * 0.35)) * ss(HZ - 0.05, HZ + 0.05, src.y);
    float glint = ss(0.55, 0.95, vnoise(vec2(p.x * 160.0 / (0.3 + z * 4.0) + t * 512.0 / LOOP_SECONDS, z * 900.0), 64.0));
    sea += srcCol * path * (0.25 + 1.6 * glint);
    c = mix(c, sea, fill(p.y - HZ, px));
  }

  // headland and lighthouse
  vec3 land = mix(vec3(0.02, 0.03, 0.05), vec3(0.16, 0.24, 0.16), day);
  c = mix(c, land, fill(p.y - headland(p.x, asp), px));
  float lx = 0.30 * asp; float base = headland(lx, asp);
  float tower = sdBox(p - vec2(lx, base + 0.06), vec2(0.010 - (p.y - base) * 0.03, 0.06));
  vec3 white = mix(vec3(0.10, 0.10, 0.13), vec3(0.93, 0.92, 0.88), day);
  float stripe = step(0.5, fract((p.y - base) * 30.0));
  c = mix(c, mix(white, vec3(0.75, 0.12, 0.10) * mix(0.3, 1.0, day), stripe), fill(tower, px));
  vec2 lamp = vec2(lx, base + 0.128);
  c = mix(c, vec3(0.08, 0.08, 0.10), fill(sdBox(p - lamp + vec2(0.0, 0.004), vec2(0.012, 0.010)), px));
  c += vec3(1.0, 0.85, 0.55) * night * (fill(length(p - lamp) - 0.006, px) + 0.25 * exp(-length(p - lamp) * 40.0));

  // the beam turns 50 times a loop (every 12 s when the loop is 600 s), brightest facing us
  float a = TAU * cycle(t, 50.0);
  vec2 dir = normalize(vec2(cos(a), 0.12 * sin(a)));
  vec2 v = p - lamp;
  float beam = pow(max(dot(v, dir) / (length(v) + 1e-5), 0.0), 300.0) * exp(-length(v) * 1.2) * (0.6 + 0.4 * sin(a));
  c += vec3(1.0, 0.9, 0.7) * beam * night * step(HZ, p.y) * 0.9;

  // a sailing boat crosses 5 times a loop, bobbing as it goes
  float bx = asp * (-0.62 + 1.24 * cycle(t, 5.0));
  vec2 b = p - vec2(bx, HZ - 0.030 + 0.002 * wave(t, 150.0));
  float hull = max(sdBox(b, vec2(0.032, 0.006)), -b.y - 0.006 + abs(b.x) * 0.2);
  float sail = max(max(-b.x + 0.002, b.y - 0.062), max(0.006 - b.y, b.x - 0.028 * (1.0 - (b.y - 0.006) / 0.056)));
  c = mix(c, vec3(0.25, 0.07, 0.06) * mix(0.25, 1.0, day), fill(hull, px));
  c = mix(c, mix(vec3(0.10, 0.10, 0.14), vec3(0.96, 0.94, 0.88), day), fill(sail, px));
  c = mix(c, vec3(0.05), fill(sdSeg(b, vec2(0.0, 0.004), vec2(0.0, 0.066)) - 0.0012, px));
  c += vec3(1.0, 0.75, 0.40) * night * fill(length(b - vec2(0.0, 0.066)) - 0.003, px);
  return c;
}

// Everything above, then the finishing grade. p is centred, 1.0 is the screen height.
vec3 scene(vec2 frag, vec2 res, float t, float px) {
  float asp = res.x / res.y;
  vec2 p = (frag - 0.5 * res) / res.y;
  float d = t / LOOP_SECONDS;                               // time of day, 0..1
  vec3 c = world(p, t, d, asp, px);
  c = c / (1.0 + max(c - 0.85, vec3(0.0)) * 0.8);          // soft highlight shoulder
  vec2 v = p / vec2(asp, 1.0); c *= 1.0 - 0.35 * dot(v, v);  // vignette
  c += (h2(frag + 0.5) - 0.5) / 255.0;                      // hides gradient banding
  return clamp(c, vec3(0.0), vec3(1.0));
}

// Leave this as it is: n x n samples per pixel. The moving picture uses 1; stills use 3.
vec3 render(vec2 frag, vec2 res, float t, float n) {
  vec3 sum = vec3(0.0); float px = 1.15 / (res.y * n);
  for (int j = 0; j < 4; j++) {
    for (int i = 0; i < 4; i++) {
      if (float(i) < n && float(j) < n)
        sum += scene(frag - 0.5 + (vec2(float(i), float(j)) + 0.5) / n, res, t, px);
    }
  }
  return sum / (n * n);
}
