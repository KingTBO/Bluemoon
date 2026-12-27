import {createRequire} from 'module';import http from 'http';import fs from 'fs';import path from 'path';
const require=createRequire('/opt/node22/lib/node_modules/');const {chromium}=require('playwright');
const root=process.cwd();const srv=http.createServer((q,r)=>{const p=path.join(root,decodeURIComponent(q.url.split('?')[0]));fs.readFile(p,(e,d)=>{if(e){r.writeHead(404);r.end();return}r.writeHead(200,{'content-type':p.endsWith('.html')?'text/html':p.endsWith('.png')?'image/png':'application/octet-stream'});r.end(d)})}).listen(0);
await new Promise(r=>srv.once('listening',r));const url=`http://127.0.0.1:${srv.address().port}/film.html`;
export async function page(b,html='film.html'){const p=await b.newPage({viewport:{width:1080,height:1440}});p.on('pageerror',e=>console.log('ERR',e.message));await p.goto(url.replace('film.html',html));const n=await p.evaluate(()=>window.ready);return[p,n]}
export const launch=()=>chromium.launch();export const close=()=>srv.close();
if(process.argv[1].endsWith('shot.mjs')){const[,,out,...fr]=process.argv;const b=await launch();const[p,n]=await page(b);console.log('images',n,await p.evaluate(()=>JSON.stringify(T)));fs.mkdirSync(out,{recursive:true});
 const T=await p.evaluate(()=>T);
 for(const a of fr){const m=a.match(/^([A-Za-z]\w*)?([+-]?\d+)?$/);const f=(m[1]?T[m[1]]:0)+ +(m[2]||0);const d=await p.evaluate(f=>{draw(f);return document.getElementById('c').toDataURL('image/jpeg',.92)},f);fs.writeFileSync(`${out}/${String(f).padStart(4,'0')}.jpg`,Buffer.from(d.split(',')[1],'base64'))}
 await b.close();srv.close()}
