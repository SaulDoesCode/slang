struct Camera {
  eye: vec4f, // xyz, lamp
  aim: vec4f, // yaw and pitch cosine/sine pairs
  light: vec4f,
}
@group(0) @binding(0) var<uniform> cam: Camera;
@group(0) @binding(1) var atlas: texture_2d<f32>;
@group(0) @binding(2) var<storage, read> fire: array<f32>;

struct Vertex {
  @builtin(position) clip: vec4f,
  @location(0) world: vec3f,
  @location(1) uv: vec2f,
  @location(2) normal: vec3f,
  @location(3) glow: f32,
}
@vertex fn project(@location(0) p: vec3f, @location(1) uv: vec2f,
                   @location(2) n: vec3f, @location(3) glow: f32) -> Vertex {
  let v = p - cam.eye.xyz;
  let forward = dot(v.xy, cam.aim.xy);
  let lateral = dot(v.xy, vec2f(-cam.aim.y, cam.aim.x));
  let z = forward * cam.aim.z + v.z * cam.aim.w;
  let up = v.z * cam.aim.z - forward * cam.aim.w;
  let clip = vec4f(lateral * 1.025, up * 1.82222, z - 0.035, z);
  return Vertex(clip, p, uv, n, glow);
}
@fragment fn illuminate(v: Vertex) -> @location(0) vec4f {
  let c = textureLoad(atlas, vec2i(v.uv), 0);
  if (c.a < 0.5) { discard; }
  let ray = cam.eye.xyz - v.world;
  let d = length(ray);
  let cell = vec2u(clamp((v.world.xy + v.normal.xy * 0.14) * 8.0,
                          vec2f(0.0), vec2f(151.0,119.0)));
  let flame = fire[cell.y * 152u + cell.x] * cam.light.x;
  let surface = max(dot(v.normal, normalize(ray)), 0.0);
  let lamp = cam.eye.w * (0.3 + 0.7 * surface) / (1.0 + d*d);
  let warmth = lamp + flame * max(0.2, 1.0 - abs(v.world.z - 0.85) * 0.39);
  let sky = vec3f(0.28,0.40,0.59) * (0.87 + 0.16*v.normal.z + 0.14*abs(v.normal.x));
  let light = (sky + vec3f(1.2,0.62,0.22)*warmth) / (1.0 + 0.032*d*d);
  let fog = vec3f(0.018,0.025,0.05) + vec3f(0.04,0.09,0.14)*min(1.0,d*0.1);
  return vec4f(c.rgb * (light + v.glow) + fog, 1.0);
}
