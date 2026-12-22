shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Only the opaque uniform-albedo source surfaces are packed. Textured face,
// iris, hair, transparent glasses and all attached wardrobe stay untouched.
uniform vec4 palette[10];
uniform vec4 pbr[10];
uniform sampler2D pores : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D weave : hint_normal, filter_linear_mipmap, repeat_enable;
varying flat int part;
void vertex() {
    part = int(CUSTOM0.x + 0.5);
}
vec3 to_srgb(vec3 linear) {
    vec3 low = linear * 12.92;
    vec3 high = 1.055 * pow(max(linear, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055;
    return mix(low, high, step(vec3(0.0031308), linear));
}
void fragment() {
    vec4 surface = pbr[part];
    // Godot's Compatibility spatial output is sRGB, Mobile is linear.
    ALBEDO = OUTPUT_IS_SRGB ? to_srgb(palette[part].rgb) : palette[part].rgb;
    ROUGHNESS = surface.x;
    METALLIC = surface.y;
    SPECULAR = surface.z;
    NORMAL_MAP = vec3(0.5, 0.5, 1.0);
    NORMAL_MAP_DEPTH = 0.0;
    if (surface.w > 1.0) {
        NORMAL_MAP = texture(weave, UV).rgb;
        NORMAL_MAP_DEPTH = surface.w - 1.0;
    } else if (surface.w > 0.0) {
        NORMAL_MAP = texture(pores, UV).rgb;
        NORMAL_MAP_DEPTH = surface.w;
    }
}
