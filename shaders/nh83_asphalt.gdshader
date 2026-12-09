shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

varying vec3 world_position;

float hash21(vec2 p) {
    p = fract(p * vec2(127.1, 311.7));
    p += dot(p, p + 19.19);
    return fract(p.x * p.y);
}

void vertex() {
    world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
    vec2 p = world_position.xz;
    float grain = hash21(floor(p * 18.0));
    float wear = sin(p.x * 0.035 + sin(p.y * 0.11) * 0.7) * 0.5 + 0.5;
    float value = 0.88 + grain * 0.10 + wear * 0.05;
    ALBEDO = vec3(0.105, 0.112, 0.12) * value;
    ROUGHNESS = 0.94;
}
