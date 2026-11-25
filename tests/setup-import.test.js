/* Setup: bring your past fasts (design B, Tengbo 2026-11-23). Only after "I've fasted before", right after the plan step.
   Before a file: 0 hours and empty bars, Choose a file, Not now. A file comes straight in (no preview sheet): the number shows the hours, the bars rise, the button is Continue.
   usage: NODE_PATH=$(npm root -g) node tests/setup-import.test.js */
const {chromium}=require('playwright'),fs=require('fs'),path=require('path'),http=require('http'),assert=require('assert');
const walk=require('./setup-walk.js');
const root=path.join(__dirname,'..');
const srv=http.createServer((q,r)=>{let f=path.join(root,decodeURIComponent(q.url.split('?')[0]));if(f.endsWith('/'))f+='index.html';fs.readFile(f,(e,d)=>{if(e){r.writeHead(404);r.end();}else{r.writeHead(200,{'Content-Type':f.endsWith('.js')?'text/javascript':f.endsWith('.css')?'text/css':'text/html'});r.end(d);}});});
(async()=>{await new Promise(r=>srv.listen(0,r));const url='http://localhost:'+srv.address().port+'/';const b=await chromium.launch();const errs=[];const ok=n=>console.log('ok -',n);
 const key=q=>q.evaluate(()=>window.__lightly.setup.key);
 /* since v0.127.0 the import is the last question: plan, health, then Used another fasting app? */
 const toImp=async q=>{await walk.toPlan(q,{fasted:'before'});await walk.nx(q);await q.click('#ob .ob-step.on [data-act=obsafe][data-v=none]');await walk.nx(q);};
 async function open(lang){const c=await b.newContext({viewport:{width:390,height:844},timezoneId:'Asia/Shanghai'});const q=await c.newPage();q.on('pageerror',e=>errs.push(e.message));
  await q.addInitScript(l=>{if(!sessionStorage.s){localStorage.setItem('lightly:v1',JSON.stringify({v:1,lang:l,theme:'light'}));sessionStorage.s=1}},lang||'en');await q.goto(url);await q.waitForTimeout(800);return q;}
 // a CSV like other apps give: 30 fasts of 16 h, ending at 08:00 on each of the last 30 days
 const H=3600000,D=24*H,day0=new Date();day0.setHours(8,0,0,0);let csv='start,end\n';for(let i=1;i<=30;i++){const e=day0.getTime()-i*D;csv+=new Date(e-16*H).toISOString()+','+new Date(e).toISOString()+'\n';}
 const file={name:'fasts.csv',mimeType:'text/csv',buffer:Buffer.from(csv)};
 // 1. new to fasting: no import step
 {const q=await open();await walk.toPlan(q,{fasted:'first'});await walk.nx(q);assert.strictEqual(await key(q),'safety','new to fasting goes straight to the health step');ok('new to fasting: no import step');await q.context().close();}
 // 2. fasted before: the step, Not now moves on and adds nothing
 {const q=await open();await toImp(q);assert.strictEqual(await key(q),'import','the last question, after the plan and the health check');
  const st='#ob .ob-step.on ';assert.match(await q.textContent(st+'h1'),/Used another fasting app\?/);assert.strictEqual(await q.textContent(st+'#oiN'),'0');
  assert.strictEqual(await q.$$eval(st+'.oi-bars i',l=>l.length),12,'twelve empty months');assert(await q.$(st+'label[for=obImpFile]'),'Choose a file');
  await q.click(st+'.oi-how');await q.waitForTimeout(600);assert.match(await q.textContent('#sheet h3'),/Where to find your file/);assert.match(await q.textContent('#sheet'),/48 hours/);await q.click('#sheet [data-act=close]');await q.waitForTimeout(500);
  await walk.nx(q);assert.strictEqual(await key(q),'summary','Not now moves on to the last screen');ok('fasted before: the step, the help sheet, Not now');await q.context().close();}
 // 3. a file comes straight in: no preview sheet, the number and bars fill, Continue moves on, the fasts are in
 {const q=await open();await toImp(q);const st='#ob .ob-step.on ';
  await q.setInputFiles('#obImpFile',file);await q.waitForTimeout(2200);
  assert(!(await q.$('#sheet.open')),'no preview or result sheet in setup');
  assert.match(await q.textContent(st+'h1'),/Your fasts came with you/);assert.match(await q.textContent(st+'.lede'),/^30 fasts, back to /);
  assert.strictEqual((await q.textContent(st+'#oiN')).trim(),'480','16 h x 30');
  const hs=await q.$$eval(st+'.oi-bars i',l=>l.map(i=>+getComputedStyle(i).getPropertyValue('--h')));assert.strictEqual(hs.length,12);assert(hs.every(h=>h>0),'every bar has fasts: the row runs from the first fast to the last');
  const lb=await q.$$eval(st+'.oi-ends span',l=>l.map(e=>e.textContent));assert.strictEqual(lb.length,2);assert.match(lb[0],/^[A-Z][a-z]{2} ’\d\d$/,'the start month: '+lb);assert.match(lb[1],/^[A-Z][a-z]{2} ’\d\d$/);
  assert(!(await q.$(st+'label[for=obImpFile]')),'Choose a file is gone');await walk.nx(q);assert.strictEqual(await key(q),'summary','Continue moves on to the last screen');
  const S=await q.evaluate(()=>window.__lightly.state);assert.strictEqual(S.fasts.length,30);assert.strictEqual(S.impTip,'off','the Days line never shows after an import');
  ok('a file comes straight in and fills the step');await q.context().close();}
 // 3b. a long history that started 16 months ago still fills the row; a short one shows one bar per fast
 for(const [n,gap,bars] of [[60,8,12],[4,1,4]]){const q=await open();await toImp(q);let c='start,end\n';for(let i=1;i<=n;i++){const e=day0.getTime()-i*gap*D;c+=new Date(e-16*H).toISOString()+','+new Date(e).toISOString()+'\n';}
  await q.setInputFiles('#obImpFile',{name:'f.csv',mimeType:'text/csv',buffer:Buffer.from(c)});await q.waitForTimeout(2000);
  const hs=await q.$$eval('#ob .ob-step.on .oi-bars i',l=>l.map(i=>+getComputedStyle(i).getPropertyValue('--h')));assert.strictEqual(hs.length,bars);assert(hs.every(h=>h>0),n+' fasts: every bar filled '+hs);await q.context().close();}
 ok('a long history fills all 12 bars; 4 fasts show 4 bars');
 // 4. a Zero zip with a password: the password sheet, then the fasts come straight in
 {const q=await open();await toImp(q);await q.setInputFiles('#obImpFile',{name:'zero.zip',mimeType:'application/zip',buffer:fs.readFileSync(path.join(__dirname,'fixtures','zero-zipcrypto.zip'))});await q.waitForSelector('#zipPw');
  await q.fill('#zipPw','lightly-test');await q.press('#zipPw','Enter');await q.waitForTimeout(2200);assert(!(await q.$('#sheet.open')),'the sheet goes');assert.match(await q.textContent('#ob .ob-step.on h1'),/Your fasts came with you/);assert((await q.evaluate(()=>window.__lightly.state.fasts.length))>0);ok('a Zero zip with a password comes straight in');await q.context().close();}
 // 4b. 中文
 {const q=await open('zh');await toImp(q);assert.match(await q.textContent('#ob .ob-step.on h1'),/用过别的断食应用？/);ok('中文');await q.context().close();}
 assert.deepStrictEqual(errs,[],'no page errors');await b.close();srv.close();console.log('setup-import: all passed');})().catch(e=>{console.error(e);process.exit(1);});
