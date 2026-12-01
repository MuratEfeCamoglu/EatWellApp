#include <flutter/runtime_effect.glsl>

uniform vec2 u_size;
uniform float u_strength;
uniform vec4 u_bounds;
uniform float u_corner_radius;
uniform sampler2D u_background;

out vec4 frag_color;

void main() {
  vec2 uv = FlutterFragCoord().xy / u_size;
  // The input texture covers the screen; bounds locate this glass surface.
  vec2 shapeSize = u_bounds.zw * u_size;
  vec2 point = (uv - u_bounds.xy - u_bounds.zw * 0.5) * u_size;
  float radius = max(0.001, min(shapeSize.x, shapeSize.y) * u_corner_radius);
  vec2 corner = abs(point) - (shapeSize * 0.5 - vec2(radius));
  vec2 outerCorner = max(corner, vec2(0.0));
  float distanceToEdge = radius - length(outerCorner) - min(max(corner.x, corner.y), 0.0);
  vec2 normal = outerCorner / max(length(outerCorner), 0.001) * sign(point);
  float bevel = 1.0 - smoothstep(0.0, radius * 0.55, distanceToEdge);
  vec2 refracted = uv - normal * bevel * bevel * radius * u_strength / u_size;
  vec2 samplePoint = clamp(refracted, vec2(0.001), vec2(0.999));

  // A small diffusion keeps content legible while retaining edge refraction.
  vec2 diffusion = vec2(1.25) / u_size;
  frag_color = texture(u_background, samplePoint) * 0.4;
  frag_color += texture(u_background, clamp(samplePoint + vec2(diffusion.x, 0.0), 0.001, 0.999)) * 0.15;
  frag_color += texture(u_background, clamp(samplePoint - vec2(diffusion.x, 0.0), 0.001, 0.999)) * 0.15;
  frag_color += texture(u_background, clamp(samplePoint + vec2(0.0, diffusion.y), 0.001, 0.999)) * 0.15;
  frag_color += texture(u_background, clamp(samplePoint - vec2(0.0, diffusion.y), 0.001, 0.999)) * 0.15;
}
