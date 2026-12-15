struct Camera {
  eye: vec4f, // xyz, lamp
  aim: vec4f, // yaw and pitch cosine/sine pairs
  light: vec4f,
}
@group(0) @binding(0) var<uniform> cam: Camera;
@group(0) @binding(1) var atlas: texture_2d<f32>;
@group(0) @binding(2) var<storage, read> fire: array<f32>;

@group(0) @binding(3) var smoothAtlas: sampler;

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
  let c = textureSample(atlas, smoothAtlas, v.uv / vec2f(512.0,640.0));
  if (c.a < 0.5) { discard; }
  let ray = cam.eye.xyz - v.world;
  let d = length(ray);
  let pos = clamp((v.world.xy + v.normal.xy * 0.14) * 8.0, vec2f(0.0), vec2f(150.99,118.99));
  let cell = vec2u(pos);
  let i = cell.y * 152u + cell.x;
  let f = fract(pos);
  let flame = mix(mix(fire[i], fire[i+1u], f.x), mix(fire[i+152u], fire[i+153u], f.x), f.y) * cam.light.x;
  let surface = max(dot(v.normal, normalize(ray)), 0.0);
  let lamp = cam.eye.w * (0.3 + 0.7 * surface) / (1.0 + d*d);
  let warmth = lamp + flame * max(0.0, 1.0 - abs(v.world.z - 0.85) * 0.48);
  let sky = vec3f(0.20,0.32,0.49) * (0.82 + 0.16*v.normal.z + 0.15*abs(v.normal.x))
    + vec3f(0.15,0.24,0.34)*smoothstep(1.9,4.7,v.world.z);
  let light = (sky + vec3f(1.34,0.65,0.19)*warmth) / (1.0 + 0.042*d*d);
  let fog = vec3f(0.012,0.014,0.029) + vec3f(0.04,0.085,0.14)*min(1.0,d*0.09);
  return vec4f(c.rgb * (light + v.glow) + fog, 1.0);
}
