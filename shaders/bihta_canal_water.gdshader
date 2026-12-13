shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;

uniform vec4 water_tint : source_color = vec4(0.08, 0.29, 0.43, 1.0);
uniform float wave_height = 0.018;
uniform float wave_frequency = 0.34;
uniform float wave_speed = 0.85;

varying vec3 world_position;

void vertex() {
    world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    float broad_wave = sin(world_position.x * wave_frequency + TIME * wave_speed);
    float cross_wave = cos(world_position.z * wave_frequency * 0.72 - TIME * wave_speed * 0.63);
    VERTEX.y += (broad_wave + cross_wave) * wave_height * 0.5;
}

void fragment() {
    float ripple_a = sin(world_position.x * 1.7 + world_position.z * 0.8 + TIME * 1.1);
    float ripple_b = cos(world_position.z * 2.1 - world_position.x * 0.45 - TIME * 0.72);
    float ripple = (ripple_a * 0.5 + ripple_b * 0.5) * 0.035;
    ALBEDO = water_tint.rgb * (1.0 + ripple);
    METALLIC = 0.12;
    ROUGHNESS = 0.24;
    SPECULAR = 0.62;
    CLEARCOAT = 0.18;
    CLEARCOAT_ROUGHNESS = 0.28;
}
