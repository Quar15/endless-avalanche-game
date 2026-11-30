shader_type canvas_item;
render_mode unshaded;

uniform float front : hint_range(-0.25, 1.25, 0.005) = 0.32;
uniform float bow : hint_range(0.0, 0.5, 0.005) = 0.14;
uniform float pixel_size : hint_range(1.0, 8.0, 1.0) = 2.0;
uniform float flow_speed : hint_range(0.0, 4.0, 0.05) = 1.0;

uniform vec4 snow : source_color = vec4(0.97, 0.99, 1.0, 1.0);
uniform vec4 ice : source_color = vec4(0.76, 0.88, 0.98, 1.0);
uniform vec4 shadow : source_color = vec4(0.46, 0.65, 0.84, 1.0);
uniform bool show_specks = true;

varying vec2 local_pos;

void vertex() {
    local_pos = VERTEX;
}

float hash(float n) {
    return fract(sin(n * 12.9898) * 4375.5453);
}

void fragment() {
    // UV spans the whole rect. Local coordinates keep the details square.
    vec2 p = floor(local_pos / pixel_size);
    float height = 1.0 / max(fwidth(UV.y), 0.00001);
    float art_height = height * fwidth(local_pos.y) / pixel_size;
    float t = floor(TIME * flow_speed * 12.0) / 12.0;

    float side = abs(UV.x * 2.0 - 1.0);
    float edge = (front - bow * pow(side, 1.5)) * art_height;

    // Uneven packed clumps along the leading edge.
    float lip = -1000.0;
    float cell = floor(p.x / 11.0);
    for (int i = -1; i <= 1; i++) {
        float id = cell + float(i);
        float seed = hash(id);
        float x = (id + 0.5) * 11.0 + sin(t * 2.0 + id);
        float radius = 6.0 + seed * 3.0;
        float dx = p.x - x;
        if (abs(dx) < radius) {
            float arc = sqrt(radius * radius - dx * dx);
            lip = max(lip, arc - 6.0 + 2.0 * sin(t * 2.3 + id));
        }
    }

    float depth = edge + lip - p.y; // Positive inside the snow.
    vec4 col = vec4(0.0);
    if (depth >= 0.0) {
        col = snow;
        if (depth < 4.0) { col = ice; }
        if (depth < 1.5) { col = shadow; }
	} else if (show_specks) {
        // Small angular chips break free, travel downhill, then disappear.
        float lane = floor(p.x / 22.0);
        float seed = hash(lane + 17.0);
        float age = fract(t * 0.85 + seed);
        vec2 chip = vec2(
            (lane + 0.5) * 22.0 + (seed - 0.5) * 8.0 * age,
            edge + 5.0 + age * 16.0
        );
        vec2 d = p - chip;
        if (abs(d.x) + abs(d.y) < (1.0 - age) * 2.8) {
            col = d.y > 0.5 ? shadow : snow;
        }
    }
    COLOR = col;
}