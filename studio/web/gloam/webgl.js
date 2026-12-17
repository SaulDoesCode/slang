// Same indexed room, camera and baked fire field on browsers without WebGPU.
const vertex = `#version 300 es
layout(location=0) in vec3 p;
layout(location=1) in vec2 uv;
layout(location=2) in vec3 n;
layout(location=3) in float glow;
uniform vec4 eye, aim;
out vec3 world, normal;
out vec2 tex;
out float emission;
void main() {
  vec3 v = p - eye.xyz;
  float f = dot(v.xy, aim.xy);
  float z = f * aim.z + v.z * aim.w;
  gl_Position = vec4(dot(v.xy, vec2(-aim.y, aim.x)) * 1.025,
    (v.z * aim.z - f * aim.w) * 1.82222, z - .07, z);
  world = p; normal = n; tex = uv; emission = glow;
}`
const fragment = `#version 300 es
precision highp float;
in vec3 world, normal;
in vec2 tex;
in float emission;
uniform vec4 eye;
uniform float flicker;
uniform sampler2D atlas, field;
out vec4 color;
void main() {
  vec4 c = texture(atlas, tex / vec2(512.,768.));
  if (c.a < .45) discard;
  vec3 ray = eye.xyz - world;
  float d = length(ray);
  float fire = texture(field, ((world.xy+normal.xy*.14)*8.+.5)/vec2(152.,120.)).r*2.*flicker;
  float lamp = eye.w*(.3+.7*max(dot(normal, normalize(ray)),0.))/(1.+d*d);
  float heat = lamp + fire * max(0.,1.-abs(world.z-.85)*.48);
  vec3 sky = vec3(.20,.32,.49)*(.82+.16*normal.z+.15*abs(normal.x));
  sky += vec3(.15,.24,.34)*smoothstep(1.9,4.7,world.z);
  vec3 light = (sky+vec3(1.34,.65,.19)*heat)/(1.+.042*d*d);
  vec3 fog = vec3(.012,.014,.029) + vec3(.04,.085,.14)*min(1.,d*.09);
  color = vec4(c.rgb*(light+emission)+fog,1.);
}`
export const glRenderer = (canvas, pixels, indices, size, lost) => {
  const gl = canvas.getContext('webgl2', { alpha: false, antialias: true })
  if (!gl) return null
  canvas.addEventListener('webglcontextlost', lost)
  const program = gl.createProgram()
  for (const [type, source] of [[gl.VERTEX_SHADER, vertex], [gl.FRAGMENT_SHADER, fragment]]) {
    const shader = gl.createShader(type)
    gl.shaderSource(shader, source)
    gl.compileShader(shader)
    if (!gl.getShaderParameter(shader, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(shader))
    gl.attachShader(program, shader)
  }
  gl.linkProgram(program)
  if (!gl.getProgramParameter(program, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(program))
  gl.useProgram(program)
  gl.enable(gl.DEPTH_TEST)
  const uniform = name => gl.getUniformLocation(program, name)
  const eye = uniform('eye')
  const aim = uniform('aim')
  const flicker = uniform('flicker')
  for (const [i, name] of ['atlas', 'field'].entries()) {
    gl.activeTexture(gl.TEXTURE0 + i)
    gl.bindTexture(gl.TEXTURE_2D, gl.createTexture())
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR)
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR)
    gl.uniform1i(uniform(name), i)
    if (!i) gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, 512, 768, 0, gl.RGBA, gl.UNSIGNED_BYTE, pixels)
  }
  const field = new Uint8Array(152 * 120)
  gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, gl.createBuffer())
  gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, indices, gl.STATIC_DRAW)
  gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer())
  gl.bufferData(gl.ARRAY_BUFFER, size, gl.DYNAMIC_DRAW)
  for (const [i, stride] of [3, 2, 3, 1].entries()) {
    gl.enableVertexAttribArray(i)
    gl.vertexAttribPointer(i, stride, gl.FLOAT, false, 36, [0, 12, 20, 32][i])
  }
  return (data, start, end, params, lights, repaint) => {
    if (repaint) {
      gl.activeTexture(gl.TEXTURE0)
      gl.texSubImage2D(gl.TEXTURE_2D, 0, 0, 0, 512, 768, gl.RGBA, gl.UNSIGNED_BYTE, pixels)
      gl.activeTexture(gl.TEXTURE1)
    }
    if (lights) {
      for (let i = 0; i < field.length; i++) field[i] = Math.round(lights[i] * 127.5)
      gl.texImage2D(gl.TEXTURE_2D, 0, gl.R8, 152, 120, 0, gl.RED, gl.UNSIGNED_BYTE, field)
    }
    gl.uniform4fv(eye, params, 0, 4)
    gl.uniform4fv(aim, params, 4, 4)
    gl.uniform1f(flicker, params[8])
    gl.bufferSubData(gl.ARRAY_BUFFER, start * 4, data, start, end - start)
    gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT)
    gl.drawElements(gl.TRIANGLES, end / 6, gl.UNSIGNED_INT, 0)
  }
}
