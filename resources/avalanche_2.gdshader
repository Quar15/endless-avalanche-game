shader_type canvas_item;
render_mode unshaded;

uniform float front : hint_range(-0.25, 1.25, 0.005) = 0.32;
uniform float bow : hint_range(0.0, 0.5, 0.005) = 0.14;
uniform float pixel_size : hint_range(1.0, 8.0, 1.0) = 2.0;
uniform float flow_speed : hint_range(0.0, 4.0, 0.05) = 1.0;
uniform bool show_specks = true;

uniform float fracture : hint_range(0.0, 16.0, 0.5) = 8.0;
uniform float surge : hint_range(0.0, 12.0, 0.5) = 5.0;
uniform float layer_seed : hint_range(0.0, 100.0, 1.0) = 0.0;

uniform vec4 snow : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 ice : source_color = vec4(0.72, 0.86, 0.96, 1.0);
uniform vec4 shadow : source_color = vec4(0.36, 0.56, 0.75, 1.0);
uniform vec4 deep_edge : source_color = vec4(0.20, 0.33, 0.48, 1.0);

varying vec2 local_pos;

void vertex() {
    local_pos = VERTEX;
}

float hash(float n) {
    return fract(sin(n * 127.1 + 311.7) * 4375.5453);
}

// Straight segments between uneven peaks give the lip its broken shape.
float ridge(float x) {
    float i = floor(x);
    return mix(hash(i), hash(i + 1.0), fract(x));
}

// A slab pushes forward quickly, then settles back into the bank.
float shove(float t) {
    float phase = fract(t);
    return smoothstep(0.0, 0.16, phase)
         * (1.0 - smoothstep(0.16, 1.0, phase));
}

void fragment() {
    vec2 p = floor(local_pos / pixel_size);
    float h = fwidth(local_pos.y) / max(fwidth(UV.y), 0.000001) / pixel_size;
    float t = floor(TIME * flow_speed * 12.0) / 12.0;
    float x = p.x + layer_seed * 53.0;

    // Broad downhill wedge with a few large fractures and smaller chips.
    float side = abs(UV.x * 2.0 - 1.0);
    float edge = (front - bow * side) * h;
    float slab = x / 27.0;
    float id = floor(slab);
    float push = mix(
        shove(t * 0.8 + hash(id)),
        shove(t * 0.8 + hash(id + 1.0)),
        fract(slab)
    );
    edge += fracture * (ridge(slab) - 0.5);
    edge += fracture * 0.35 * (ridge(x / 6.0) - 0.5);
    edge += surge * push;

    float depth = floor(edge) - p.y;
    float face = 2.0 + floor(4.0 * ridge(slab + 9.0) + 2.0 * push);
    vec4 col = vec4(0.0);

    if (depth >= 0.0) {
        col = snow;
        if (depth < face) { col = ice; }
        if (depth < face * 0.5) { col = shadow; }
        if (depth < 1.0) { col = deep_edge; }
    } else if (show_specks) {
        float lane = floor(x / 18.0);
        float seed = hash(lane + 41.0);
        float age = fract(t * (0.75 + 0.4 * seed) + seed);
        float chip_x = 9.0 + (seed - 0.5) * 8.0 * age;
        float chip_y = 2.0 + age * (8.0 + 10.0 * seed);
        vec2 d = vec2(mod(x, 18.0) - chip_x, -depth - chip_y);
        if (abs(d.x) + abs(d.y) < 2.6 * (1.0 - age)) {
            col = d.y > 0.5 ? shadow : snow;
        }
    }

    COLOR = col;
}