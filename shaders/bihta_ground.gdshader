shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 fallback_tint : source_color = vec4(0.34, 0.40, 0.25, 1.0);
uniform sampler2D terrain_albedo : source_color, filter_linear_mipmap_anisotropic;
uniform bool use_terrain_albedo = false;

varying vec3 world_position;
varying vec3 world_normal;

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
    world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
    vec2 p = world_position.xz;
    float broad = value_noise(p * 0.00042);
    float medium = value_noise(p * 0.0024);
    float fine = value_noise(p * 0.012);
    float micro = value_noise(p * 0.047);
    float grain = value_noise(p * 0.19);
    float slope = 1.0 - clamp(world_normal.y, 0.0, 1.0);
    float rock_mask = smoothstep(0.20, 0.62, slope);
    float highland_mask = smoothstep(160.0, 520.0, world_position.y);
    float wetland_mask = 1.0 - smoothstep(18.0, 95.0, world_position.y);

    vec3 grass = fallback_tint.rgb * vec3(0.82, 0.94, 0.72);
    vec3 lush = vec3(0.22, 0.34, 0.15);
    vec3 dry_soil = vec3(0.42, 0.34, 0.22);
    vec3 rock = vec3(0.39, 0.38, 0.34);
    vec3 high_rock = vec3(0.48, 0.45, 0.39);
    vec3 wet_soil = vec3(0.16, 0.23, 0.18);
    vec3 dusty_grass = vec3(0.48, 0.43, 0.29);

    vec3 base = mix(grass, lush, medium * 0.82);
    if (use_terrain_albedo) {
        base = texture(terrain_albedo, UV).rgb;
    }
    base = mix(base, dusty_grass, smoothstep(0.48, 0.76, broad) * 0.30);
    base = mix(base, dry_soil, smoothstep(0.60, 0.82, fine) * 0.20);
    base = mix(base, wet_soil, wetland_mask * 0.28);
    base = mix(base, rock, rock_mask);
    base = mix(base, high_rock, highland_mask * 0.52);
    // Small-scale natural breakup prevents the terrain reading as a flat,
    // single-colour game plane, while keeping the mobile shader inexpensive.
    base *= 0.82 + fine * 0.22 + micro * 0.10 + grain * 0.045;
    base = mix(base, rock, rock_mask * 0.32);
    base = mix(base, wet_soil, wetland_mask * 0.12);

    ALBEDO = base;
    ROUGHNESS = clamp(0.88 + micro * 0.11, 0.0, 1.0);
    SPECULAR = 0.16;
}
