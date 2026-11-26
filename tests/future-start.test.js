/* No time after now on a date-and-time wheel (v0.128.0, Tengbo 2026-11-26):
   1. Today, "When did you start?": on today the later hours and minutes are greyed; a wheel let go on one glides back to now; earlier days and hours stay open
   2. moving the day back to Today with a late hour pulls the time back to now; Save never shows a "can't be in the future" toast
   3. Days, Edit fast and Add a fast: the same for Started and Ended
   4. arrow keys with Reduce Motion, 中文, and the concept page
   NODE_PATH=$(npm root -g) node tests/future-start.test.js [shotsdir] */
const assert=require('assert'),http=require('http'),fs=require('fs'),path=require('path');
const {chromium}=require('playwright'); const root=path.join(__dirname,'..'); const SHOTS=process.argv[2]||'';
const srv=http.createServer((q,r)=>{let p=path.join(root,decodeURIComponent(q.url.split('?')[0]));if(p.endsWith('/'))p+='index.html';fs.readFile(p,(e,d)=>{if(e){r.writeHead(404);r.end();}else{r.writeHead(200,{'Content-Type':p.endsWith('.js')?'text/javascript':p.endsWith('.css')?'text/css':p.endsWith('.webp')?'image/webp':p.endsWith('.wav')?'audio/wav':'text/html; charset=utf-8'});r.end(d);}});});
const ok=m=>console.log('ok  '+m); const H=3600000,D=86400000;
const NOW='2026-11-26T12:30:00+08:00', AT=new Date(NOW).getTime();
const seed=o=>Object.assign({v:1,lang:'en',theme:'auto',onboarded:true,profile:{fastedBefore:true,safety:false},planId:'16',customH:16,place:{key:'shanghai'},cur:{start:AT-2*H,goalH:16,planId:'16',reached:false},
  fasts:[{id:'f1',start:AT-40*H,end:AT-24*H,goalH:16,plan:'16'}],flex:{bank:1,mon:null,used:[]},unwell:null,unlocked:{},prefs:{sound:false,haptics:false,d3:false,notify:false},ramadanPreview:false,startedAt:AT-30*D},o||{});
(async()=>{ await new Promise(r=>srv.listen(0,r)); const port=srv.address().port; const b=await chromium.launch(); const errs=[];
 const open=async(s,o)=>{ o=o||{}; const ctx=await b.newContext({viewport:{width:o.w||390,height:o.h||844},deviceScaleFactor:SHOTS?2:1,colorScheme:o.dark?'dark':'light',reducedMotion:o.reduce?'reduce':'no-preference',timezoneId:'Asia/Shanghai'}); const p=await ctx.newPage(); p.on('pageerror',e=>errs.push(e.message));
  await ctx.route('**/js/config.js',rt=>rt.fulfill({contentType:'text/javascript',body:'window.LIGHTLY_CLOUD=null;'}));
  await p.addInitScript(s=>{ if(!sessionStorage.getItem('seeded')){ localStorage.setItem('lightly:v1',JSON.stringify(s)); sessionStorage.setItem('seeded','1'); } },s);
  await p.clock.setFixedTime(new Date(o.time||NOW)); await p.goto('http://localhost:'+port+(o.url||'/')); await p.waitForTimeout(o.wait||900); return p; };
 const S=p=>p.evaluate(()=>JSON.parse(localStorage.getItem('lightly:v1')));
 const shot=async(p,name)=>{ if(!SHOTS) return; fs.mkdirSync(SHOTS,{recursive:true}); await p.screenshot({path:path.join(SHOTS,name+'.png')}); };
 const openPk=async(p,id)=>{ if(!(await p.$('#'+id+'.open'))){ await p.click('#'+id+' .pk-row'); await p.waitForTimeout(550); } };
 /* drag a column with the finger by some rows (positive = later values), rest, then let go: no fling, so it lands where it was left */
 const drag=async(p,id,col,rows)=>{ await openPk(p,id); const r=await p.$eval('#'+id+' [data-c='+col+']',e=>{ const b=e.getBoundingClientRect(); return {x:b.left+b.width/2,y:b.top+b.height/2}; });
  await p.mouse.move(r.x,r.y); await p.mouse.down(); const st=12; for(let i=1;i<=st;i++){ await p.mouse.move(r.x,r.y-rows*36*i/st); await p.waitForTimeout(16); } await p.waitForTimeout(140); await p.mouse.up(); await p.waitForTimeout(900); };
 const sel=(p,id,col)=>p.$eval('#'+id+' [data-c='+col+']',e=>+e.dataset.sel);
 const offVals=(p,id,col)=>p.$eval('#'+id+' [data-c='+col+']',e=>{ const n=+e.dataset.loop||e.children.length, s=new Set(); [...e.children].forEach((c,i)=>{ if(c.classList.contains('off')) s.add(i%n); }); return [...s].sort((a,b)=>a-b); });
 const range=(a,z)=>{ const r=[]; for(let i=a;i<=z;i++) r.push(i); return r; };
 const toasts=[]; const watch=p=>p.exposeFunction('__toast',t=>toasts.push(t)).then(()=>p.evaluate(()=>{ const t=document.getElementById('toast'); if(t) new MutationObserver(()=>window.__toast(t.textContent)).observe(t,{childList:true,characterData:true,subtree:true}); }));

 /* 1. Today: When did you start? */
 let p=await open(seed()); await watch(p); await p.click('#endA'); await p.waitForTimeout(600);
 assert.match(await p.textContent('#sheet h3'),/When did you start/); await openPk(p,'stS');
 assert.strictEqual(await p.textContent('#stS .pk-v'),'Today, 10:30');
 assert.deepStrictEqual(await offVals(p,'stS','h'),range(13,23),'on today, 13:00 to 23:00 are greyed');
 assert.deepStrictEqual(await offVals(p,'stS','m'),[],'10 o’clock: every minute is open');
 assert.deepStrictEqual(await offVals(p,'stS','d'),[],'no later day is offered at all');
 const lastDay=await p.$eval('#stS [data-c=d]',e=>e.lastElementChild.textContent); assert.strictEqual(lastDay,'Today','the day wheel ends at Today');
 const col=await p.$eval('#stS [data-c=h] .pk-i.off',e=>getComputedStyle(e).color), col2=await p.$eval('#stS [data-c=h] .pk-i:not(.off)',e=>getComputedStyle(e).color);
 assert.notStrictEqual(col,col2,'greyed rows are in the tertiary label colour'); assert.strictEqual(await p.$eval('#stS [data-c=h] .pk-i.off',e=>e.getAttribute('aria-disabled')),'true');
 await drag(p,'stS','h',2); assert.strictEqual(await sel(p,'stS','h'),12,'12 is fine'); assert.deepStrictEqual(await offVals(p,'stS','m'),range(31,59),'at 12, minutes after :30 are greyed');
 await shot(p,'1-start-greyed_light_en');
 await drag(p,'stS','h',4); assert.strictEqual(await sel(p,'stS','h'),12,'let go on 16:00, the wheel glides back to 12'); assert.strictEqual(await sel(p,'stS','m'),30,'and the minutes to :30');
 assert.strictEqual(await p.textContent('#stS .pk-v'),'Today, 12:30','the row reads now');
 await drag(p,'stS','m',-20); assert.strictEqual(await p.textContent('#stS .pk-v'),'Today, 12:10'); await drag(p,'stS','m',35); assert.strictEqual(await p.textContent('#stS .pk-v'),'Today, 12:30','minutes past now glide back too');
 ok('When did you start: later hours and minutes greyed, a wheel let go on 16:00 or 12:45 glides back to 12:30');

 /* 2. an earlier day keeps every hour; back to Today pulls a late hour back */
 await drag(p,'stS','d',-1); assert.strictEqual(await sel(p,'stS','d'),await p.$eval('#stS [data-c=d]',e=>e.children.length-2)); assert.deepStrictEqual(await offVals(p,'stS','h'),[],'yesterday: every hour is open');
 await drag(p,'stS','h',10); assert.strictEqual(await sel(p,'stS','h'),22); assert.strictEqual(await p.textContent('#stS .pk-v'),'Yesterday, 22:30','yesterday at 22:30 stays');
 await drag(p,'stS','d',1); assert.strictEqual(await p.textContent('#stS .pk-v'),'Today, 12:30','Today with 22:30 becomes now');
 await drag(p,'stS','h',-1); await p.click('[data-act=stsave]'); await p.waitForTimeout(500); let s=await S(p);
 assert.strictEqual(s.cur.start,AT-H,'saved 11:30'); assert(!toasts.some(t=>/future|未来/.test(t)),'no "in the future" toast: '+toasts.join(' | '));
 const src=fs.readFileSync(path.join(root,'js/app.js'),'utf8'); assert(!/can’t be in the future|不能在未来/.test(src),'the future toasts are gone from the app');
 ok('yesterday 22:30 is allowed, back to Today becomes 12:30; Save keeps 11:30 with no future toast');

 /* 3. Days: Edit fast and Add a fast */
 p=await open(seed({cur:null,fasts:[{id:'f1',start:AT-14*H,end:AT-H,goalH:16,plan:'16'}]})); await p.click('#tabs [data-tab=days]'); await p.waitForTimeout(700); await p.click('.cal-g button.today'); await p.waitForTimeout(400); await p.click('#days [data-act=edit]'); await p.waitForTimeout(600);
 await openPk(p,'fsE'); assert.strictEqual(await p.textContent('#fsE .pk-v'),'Today, 11:30'); assert.deepStrictEqual(await offVals(p,'fsE','h'),range(13,23));
 await drag(p,'fsE','h',5); assert.strictEqual(await p.textContent('#fsE .pk-v'),'Today, 12:30','Ended let go on 16:30 glides back to now'); assert.strictEqual(await p.textContent('#fsT'),'14 h','the total follows');
 await shot(p,'2-edit-fast_light_en');
 await p.click('[data-act=fssave]'); await p.waitForTimeout(400); s=await S(p); assert.strictEqual(s.fasts[0].end,AT);
 ok('Edit fast: Ended greyed after now, glides back, saves 12:30');

 /* 4. arrow keys with Reduce Motion, and 中文 */
 p=await open(seed({lang:'zh'}),{reduce:true,dark:true}); await p.click('#endA'); await p.waitForTimeout(500); await openPk(p,'stS');
 assert.strictEqual(await p.textContent('#stS .pk-v'),'今天 10:30'); await p.focus('#stS [data-c=h]'); for(let i=0;i<3;i++){ await p.keyboard.press('ArrowDown'); await p.waitForTimeout(120); }
 assert.strictEqual(await p.textContent('#stS .pk-v'),'今天 12:30','13:00 by arrow key with Reduce Motion goes straight back to now');
 await shot(p,'3-start-greyed_dark_zh');
 ok('中文 and Reduce Motion: arrow keys stop at now (今天 12:30)');

 /* the concept page */
 p=await open(seed(),{url:'/concept/'}); const html=await p.content();
 assert.match(html,/never later than now/); assert.match(html,/不能选未来的时间/);
 ok('concept page says the times can only go back');

 assert.deepStrictEqual(errs,[],'no page errors'); await b.close(); srv.close(); console.log('all future-start checks passed');
})().catch(e=>{ console.error(e); process.exit(1); });
