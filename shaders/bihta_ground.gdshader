shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

varying vec3 world_position;

float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

float value_noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash21(i);
    float b = hash21(i + vec2(1.0, 0.0));
    float c = hash21(i + vec2(0.0, 1.0));
    float d = hash21(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
    world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
    vec2 p = world_position.xz;
    float broad = value_noise(p * 0.075);
    float medium = value_noise(p * 0.34);
    float fine = value_noise(p * 1.8);
    float dry_patch = smoothstep(0.53, 0.78, broad * 0.72 + medium * 0.28);
    vec3 grass = vec3(0.19, 0.27, 0.12);
    vec3 lush = vec3(0.28, 0.36, 0.16);
    vec3 dry_soil = vec3(0.34, 0.29, 0.18);
    vec3 base = mix(grass, lush, medium);
    base = mix(base, dry_soil, dry_patch * 0.34);
    base *= 0.88 + fine * 0.22;
    ALBEDO = base;
    ROUGHNESS = 0.98;
}
