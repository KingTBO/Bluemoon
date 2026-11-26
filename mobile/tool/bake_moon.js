// Bakes the moon's surface once, with the web app's own bake shader (js/sphere.js), into two pictures the app's
// moon shader (shaders/orb.frag) reads: assets/moon_albedo.png (colour) and assets/moon_height.png (relief, grey).
// Row 0 of each picture is the south pole (the web texture's v = 0), so the shader samples them with the same coordinates.
// Run from mobile/ (needs Playwright's Chromium):  node tool/bake_moon.js
'use strict';
const path = require('path'), fs = require('fs');
const { chromium } = require('playwright');
const src = fs.readFileSync(path.join(__dirname, '..', '..', 'js', 'sphere.js'), 'utf8');
const cut = src.indexOf('var reduce=');
if (cut < 0) throw new Error('js/sphere.js changed: no "var reduce=" line');
const shaders = src.slice(0, cut).replace('window.LightlySphere=(function(){', 'window.SH=(function(){') + 'return {BAKE:BAKE,VS:VS};})();';
const W = 1024, Hh = 512;
(async () => {
  const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const p = await b.newPage();
  await p.setContent('<canvas id=c width=' + W + ' height=' + Hh + '></canvas>');
  await p.addScriptTag({ content: shaders });
  const out = await p.evaluate(([W, H]) => {
    const cv = document.getElementById('c'), gl = cv.getContext('webgl', { preserveDrawingBuffer: true, premultipliedAlpha: false, alpha: true });
    const sh = (t, s) => { const o = gl.createShader(t); gl.shaderSource(o, s); gl.compileShader(o); if (!gl.getShaderParameter(o, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(o)); return o; };
    const pr = gl.createProgram(); gl.attachShader(pr, sh(gl.VERTEX_SHADER, SH.VS)); gl.attachShader(pr, sh(gl.FRAGMENT_SHADER, SH.BAKE)); gl.linkProgram(pr); gl.useProgram(pr);
    const buf = gl.createBuffer(); gl.bindBuffer(gl.ARRAY_BUFFER, buf); gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), gl.STATIC_DRAW);
    const a = gl.getAttribLocation(pr, 'a'); gl.enableVertexAttribArray(a); gl.vertexAttribPointer(a, 2, gl.FLOAT, false, 0, 0);
    // into a texture-backed framebuffer like the web app, so alpha (the height) is kept exactly
    const tex = gl.createTexture(), fb = gl.createFramebuffer(); gl.bindTexture(gl.TEXTURE_2D, tex); gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, W, H, 0, gl.RGBA, gl.UNSIGNED_BYTE, null);
    gl.bindFramebuffer(gl.FRAMEBUFFER, fb); gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, tex, 0);
    gl.viewport(0, 0, W, H); gl.uniform2f(gl.getUniformLocation(pr, 'uSize'), W, H); gl.drawArrays(gl.TRIANGLES, 0, 3);
    const px = new Uint8Array(W * H * 4); gl.readPixels(0, 0, W, H, gl.RGBA, gl.UNSIGNED_BYTE, px);
    const mk = f => { const c = document.createElement('canvas'); c.width = W; c.height = H; const x = c.getContext('2d'), im = x.createImageData(W, H);
      for (let i = 0; i < W * H; i++) { const o = f(i); im.data[i * 4] = o[0]; im.data[i * 4 + 1] = o[1]; im.data[i * 4 + 2] = o[2]; im.data[i * 4 + 3] = 255; }
      x.putImageData(im, 0, 0); return c.toDataURL('image/png'); };
    return { alb: mk(i => [px[i * 4], px[i * 4 + 1], px[i * 4 + 2]]), ht: mk(i => [px[i * 4 + 3], px[i * 4 + 3], px[i * 4 + 3]]) };
  }, [W, Hh]);
  for (const [k, f] of [['alb', 'moon_albedo.png'], ['ht', 'moon_height.png']]) fs.writeFileSync(path.join(__dirname, '..', 'assets', f), Buffer.from(out[k].split(',')[1], 'base64'));
  await b.close();
  console.log('wrote assets/moon_albedo.png and assets/moon_height.png');
})();
