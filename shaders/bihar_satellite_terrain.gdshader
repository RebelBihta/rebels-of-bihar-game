shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D satellite_albedo : source_color, filter_linear_mipmap;
uniform float detail_strength : hint_range(0.0, 0.15) = 0.055;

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

void fragment() {
    vec3 satellite = texture(satellite_albedo, UV).rgb;
    float broad_detail = value_noise(UV * 180.0);
    float fine_detail = value_noise(UV * 920.0);
    float variation = (broad_detail - 0.5) * 0.075 + (fine_detail - 0.5) * 0.035;
    vec3 natural_tone = satellite * (1.0 + variation * (detail_strength / 0.055));
    ALBEDO = clamp(natural_tone, vec3(0.0), vec3(1.0));
    ROUGHNESS = 0.96;
    SPECULAR = 0.08;
}
