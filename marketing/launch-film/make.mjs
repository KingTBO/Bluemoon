// node make.mjs <成片.mp4>：逐帧画，三页并行，再配音、编码
import {launch,page,close} from './shot.mjs';import fs from 'fs';import {spawnSync} from 'child_process';
const out=process.argv[2]||'out/film.mp4',dir='/tmp/frames';fs.rmSync(dir,{recursive:true,force:true});fs.mkdirSync(dir,{recursive:true});
const b=await launch();const ps=await Promise.all([0,1,2,3].map(()=>page(b)));const T=await ps[0][0].evaluate(()=>T);let next=0;console.log('images',ps[0][1],'frames',T.end);
await Promise.all(ps.map(async([p])=>{for(let f;(f=next++)<T.end;){const d=await p.evaluate(f=>{draw(f);return c.toDataURL('image/jpeg',.97)},f);fs.writeFileSync(`${dir}/${String(f).padStart(5,'0')}.jpg`,Buffer.from(d.split(',')[1],'base64'))}}));
await b.close();close();
const run=(c,a)=>{const r=spawnSync(c,a,{encoding:'utf8'});if(r.status)throw Error(r.stderr);return r.stdout};
console.log(run('python3',['sound.py',JSON.stringify(T),'/tmp/s.wav']));
run('ffmpeg',['-y','-v','error','-framerate','30','-i',dir+'/%05d.jpg','-i','/tmp/s.wav','-c:v','libx264','-preset','slow','-crf','14','-pix_fmt','yuv420p','-vf','scale=out_color_matrix=bt709:out_range=tv','-colorspace','bt709','-color_primaries','bt709','-color_trc','bt709','-c:a','aac','-b:a','256k','-shortest','-movflags','+faststart',out]);
