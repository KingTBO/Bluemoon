// The app's own orb shader (mobile/shaders/orb.frag) in WebGL 2, for the widgets' disc pictures (render.mjs). The body is
// read from the shader itself; only Flutter's fragment position becomes the web's (which counts from the bottom).
const HEAD = `#version 300 es
precision highp float;
uniform vec2 uRes;uniform vec2 uOrg;uniform vec2 uTilt;uniform vec2 uLib;uniform float uP;uniform float uW;uniform float uMoon;
uniform float uTime;uniform float uNight;uniform float uAlpha;uniform float uGlow;uniform float uHalo;uniform float uSw;uniform float uK;
uniform vec3 uL;uniform float uSk;uniform float uInk;uniform sampler2D uAlb;uniform sampler2D uRel;uniform sampler2D uSun;
out vec4 fragColor;
float h(vec3 p){p=fract(p*.3183099+.1);p*=17.;return fract(p.x*p.y*p.z*(p.x+p.y+p.z));}
float n3(vec3 x){vec3 i=floor(x),f=fract(x);f=f*f*(3.-2.*f);
 return mix(mix(mix(h(i),h(i+vec3(1,0,0)),f.x),mix(h(i+vec3(0,1,0)),h(i+vec3(1,1,0)),f.x),f.y),
  mix(mix(h(i+vec3(0,0,1)),h(i+vec3(1,0,1)),f.x),mix(h(i+vec3(0,1,1)),h(i+vec3(1,1,1)),f.x),f.y),f.z);}
float fbm(vec3 p){float a=.5,s=0.;for(int i=0;i<4;i++){s+=a*n3(p);p=p*2.03+vec3(1.7,9.2,3.1);a*=.5;}return s;}
mat3 rY(float a){float c=cos(a),s=sin(a);return mat3(c,0.,-s,0.,1.,0.,s,0.,c);}
mat3 rX(float a){float c=cos(a),s=sin(a);return mat3(1.,0.,0.,0.,c,s,0.,-s,c);}
`;
class Orb {
  async init() {
    const c = (this.c = document.createElement('canvas'));
    const gl = (this.gl = c.getContext('webgl2', { premultipliedAlpha: true, preserveDrawingBuffer: true, alpha: true }));
    const src = await (await fetch('/shaders/orb.frag')).text();
    const body = src.slice(src.indexOf('void main(){')).replace('FlutterFragCoord().xy-uOrg', 'vec2(gl_FragCoord.x,uRes.y-gl_FragCoord.y)');
    const sh = (t, s) => { const o = gl.createShader(t); gl.shaderSource(o, s); gl.compileShader(o); if (!gl.getShaderParameter(o, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(o)); return o; };
    const p = (this.p = gl.createProgram());
    gl.attachShader(p, sh(gl.VERTEX_SHADER, '#version 300 es\nin vec2 a;void main(){gl_Position=vec4(a,0.,1.);}'));
    gl.attachShader(p, sh(gl.FRAGMENT_SHADER, HEAD + body));
    gl.linkProgram(p); if (!gl.getProgramParameter(p, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(p));
    gl.useProgram(p);
    const b = gl.createBuffer(); gl.bindBuffer(gl.ARRAY_BUFFER, b);
    gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 1, -1, -1, 1, 1, 1]), gl.STATIC_DRAW);
    const a = gl.getAttribLocation(p, 'a'); gl.enableVertexAttribArray(a); gl.vertexAttribPointer(a, 2, gl.FLOAT, false, 0, 0);
    const load = (src, unit) => new Promise((ok) => { const i = new Image(); i.onload = () => {
      gl.activeTexture(gl.TEXTURE0 + unit); const t = gl.createTexture(); gl.bindTexture(gl.TEXTURE_2D, t);
      gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, i); gl.generateMipmap(gl.TEXTURE_2D);
      gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
      gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.REPEAT); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE); ok(); }; i.src = src; });
    await Promise.all([load('/assets/moon_albedo.jpg', 0), load('/assets/moon_relief.jpg', 1), load('/assets/sun.jpg', 2)]);
    this.u = n => gl.getUniformLocation(p, n);
    gl.uniform1i(this.u('uAlb'), 0); gl.uniform1i(this.u('uRel'), 1); gl.uniform1i(this.u('uSun'), 2);
  }
  // d = ball diameter in pt, K = pixels per pt. Returns a canvas whose middle is the ball's middle.
  draw(d, o, K = 3) {
    const gl = this.gl, side = Math.round((d * 118) / 84 * K);
    this.c.width = this.c.height = side; gl.viewport(0, 0, side, side);
    gl.clearColor(0, 0, 0, 0); gl.clear(gl.COLOR_BUFFER_BIT);
    const f = (n, ...v) => gl['uniform' + v.length + 'f'](this.u(n), ...v);
    const p = o.p ?? 0, moon = o.moon ?? 1;
    f('uRes', side, side); f('uOrg', 0, 0); f('uTilt', o.tx ?? 0, o.ty ?? 0); f('uLib', .02, -.015);
    f('uP', p); f('uW', 1); f('uMoon', moon); f('uTime', 3); f('uNight', o.night ?? 1); f('uAlpha', 1);
    f('uGlow', o.glow ?? (1 - moon) * p * .6); f('uHalo', o.halo ?? 0); f('uSw', 0); f('uK', 0);
    f('uL', 0, 0, 1); f('uSk', 1); f('uInk', o.ink ?? 0);
    gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
    const out = document.createElement('canvas'); out.width = out.height = side;
    out.getContext('2d').drawImage(this.c, 0, 0);
    out.style.width = out.style.height = side / K + 'px';
    return out;
  }
}
