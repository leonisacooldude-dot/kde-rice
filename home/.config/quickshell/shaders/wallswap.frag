// Wallpaper transition: reveals the new wallpaper's still frame over the old (live) one.
// Compile after editing:  /usr/lib/qt6/bin/qsb --qt6 -o wallswap.frag.qsb wallswap.frag
#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float progress;    // 0 = all old, 1 = all new
    float mode;        // 0 grow, 1 outer, 2 wipe, 3 wave, 4 dots, 5 pixels, 6 slide
    float aspect;      // screen width / height
    float imgAspect;   // picture width / height (it's cropped to fill, like the wallpaper)
    float angle;       // direction of wipe / wave / dots / slide (radians)
    float cells;       // dots or pixel blocks from top to bottom
    float pxH;         // screen height in pixels (for smooth edges)
    float originX;     // grow / outer centre, 0..1
    float originY;
};
layout(binding = 1) uniform sampler2D source;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

// Where p sits along the direction `angle`, 0 at the first corner it reaches, 1 at the last.
float sweep(vec2 p) {
    vec2 d = vec2(cos(angle), sin(angle));
    float a = 0.0, b = d.x * aspect, c = d.y, e = d.x * aspect + d.y;
    float lo = min(min(a, b), min(c, e));
    float hi = max(max(a, b), max(c, e));
    return clamp((dot(p, d) - lo) / (hi - lo), 0.0, 1.0);
}

// Distance from the origin, 1 at the farthest corner.
float radial(vec2 p) {
    vec2 o = vec2(originX * aspect, originY);
    float far = max(max(length(o), length(o - vec2(aspect, 0.0))),
                    max(length(o - vec2(0.0, 1.0)), length(o - vec2(aspect, 1.0))));
    return length(p - o) / far;
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 p = uv * vec2(aspect, 1.0);          // screen space, height 1
    float soft = 0.03;
    float a = 1.0;
    int m = int(mode + 0.5);

    if (m == 0 || m == 1) {                    // grow: a circle opens / outer: closes in from the edges
        float r = radial(p);
        if (m == 1) r = 1.0 - r;
        float e = progress * (1.0 + soft);
        a = 1.0 - smoothstep(e - soft, e, r);
    } else if (m == 2 || m == 3) {             // wipe: a straight soft edge / wave: a wobbly one
        float amp = m == 3 ? 0.03 : 0.0;
        float t = sweep(p);
        if (m == 3) {
            vec2 n = vec2(-sin(angle), cos(angle));
            t += amp * sin(dot(p, n) * 13.0 + progress * 10.0);
        }
        float e = mix(-amp, 1.0 + amp + soft, progress);
        a = 1.0 - smoothstep(e - soft, e, t);
    } else if (m == 4) {                       // dots: a grid of dots grows, sweeping across
        float c = 1.0 / cells;
        vec2 ctr = (floor(p / c) + 0.5) * c;
        float k = 0.6;                         // how spread out the dots' start times are
        float lp = clamp((progress - sweep(ctr) * k) / (1.0 - k), 0.0, 1.0);
        float r = smoothstep(0.0, 1.0, lp) * 0.75 * c;   // 0.71 covers the whole cell
        float aa = 1.5 / pxH;
        a = 1.0 - smoothstep(r - aa, r, length(p - ctr));
        if (lp >= 1.0) a = 1.0;
    } else if (m == 5) {                       // pixels: blocks flip at random, roughly in a sweep
        vec2 id = floor(p * cells);
        float t = hash(id) * 0.75 + sweep((id + 0.5) / cells) * 0.25;
        a = step(t, progress * 1.001);
    } else if (m == 6) {                       // slide: the new one slides in over the old
        vec2 d = vec2(cos(angle), sin(angle));
        uv -= d * (1.0 - progress);
        if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) a = 0.0;
    }

    // Crop the picture to fill the screen, centred (waywallen's preserve_aspect_crop).
    vec2 tc = uv;
    float s = aspect / imgAspect;
    if (s > 1.0) tc.y = (tc.y - 0.5) / s + 0.5;
    else         tc.x = (tc.x - 0.5) * s + 0.5;
    fragColor = texture(source, tc) * a * qt_Opacity;
}
