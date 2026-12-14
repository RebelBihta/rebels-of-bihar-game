shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

varying vec3 world_position;

float hash21(vec2 p) {
    p = fract(p * vec2(127.1, 311.7));
    p += dot(p, p + 19.19);
    return fract(p.x * p.y);
}

float noise21(vec2 p) {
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
    float broad = noise21(p * 0.055);
    float aggregate = noise21(p * 1.8);
    float grain = hash21(floor(p * 24.0));
    float worn_edge = smoothstep(0.42, 0.78, noise21(vec2(p.x * 0.012, p.y * 0.16)));
    float tonal = 0.76 + broad * 0.18 + aggregate * 0.07 + grain * 0.035;
    vec3 asphalt = vec3(0.105, 0.112, 0.116) * tonal;
    vec3 dusty_wear = vec3(0.19, 0.18, 0.15);
    ALBEDO = mix(asphalt, dusty_wear, worn_edge * 0.12);
    ROUGHNESS = 0.92 + aggregate * 0.07;
    SPECULAR = 0.18;
}
