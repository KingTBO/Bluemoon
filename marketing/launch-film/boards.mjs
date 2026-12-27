import {launch,page,close} from './shot.mjs';import fs from 'fs';
const b=await launch();const[p,n]=await page(b,'boards.html');fs.mkdirSync('out/board',{recursive:true});const ks=process.argv.slice(2);const all=await p.evaluate(()=>Object.keys(B));
for(const k of ks.length?ks:all){const d=await p.evaluate(k=>{B[k]();const o=document.createElement('canvas');o.width=600;o.height=800;const q=o.getContext('2d');q.imageSmoothingQuality='high';q.drawImage(c,0,0,600,800);return o.toDataURL('image/jpeg',.86)},k);fs.writeFileSync(`out/board/${k}.jpg`,Buffer.from(d.split(',')[1],'base64'))}
await b.close();close();
