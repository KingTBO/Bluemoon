/* Ramadan mode in Me (Tengbo 2026-11-23): people who didn't pick Ramadan in setup don't see the switch, until a week before the first day and through the season.
   usage: NODE_PATH=$(npm root -g) node tests/ramadan-me-row.test.js */
const {chromium}=require('playwright'),fs=require('fs'),path=require('path'),http=require('http'),assert=require('assert');
const root=path.join(__dirname,'..');
const srv=http.createServer((q,r)=>{let f=path.join(root,decodeURIComponent(q.url.split('?')[0]));if(f.endsWith('/'))f+='index.html';fs.readFile(f,(e,d)=>{if(e){r.writeHead(404);r.end();}else{r.writeHead(200,{'Content-Type':f.endsWith('.js')?'text/javascript':f.endsWith('.css')?'text/css':'text/html'});r.end(d);}});});
(async()=>{await new Promise(r=>srv.listen(0,r));const url='http://localhost:'+srv.address().port+'/';const b=await chromium.launch();const errs=[];const ok=n=>console.log('ok -',n);
 async function row(at,ramOn){const c=await b.newContext({viewport:{width:390,height:844},timezoneId:'Asia/Shanghai'});const q=await c.newPage();q.on('pageerror',e=>errs.push(e.message));
  await q.clock.install({time:new Date(at)});
  await q.addInitScript(o=>{if(!sessionStorage.s){localStorage.setItem('lightly:v1',JSON.stringify(Object.assign({v:1,lang:'en',theme:'light',onboarded:true,profile:{fastedBefore:true,safety:false,care:[],careOff:null},planId:'16',place:{key:'zone'},fasts:[],prefs:{sound:false,haptics:false,d3:false}},o)));sessionStorage.s=1}},ramOn===undefined?{}:{ramOn});
  await q.goto(url);await q.clock.runFor(1500);await q.click('#tabs [data-tab=me]');await q.clock.runFor(800);const has=!!(await q.$('#me [data-act=sw][data-k=ramon], #me [data-k=ramon]'));await c.close();return has;}
 assert.strictEqual(await row('2026-11-23T10:00:00+08:00',false),false,'not chosen, November: no switch');ok('not chosen: hidden outside the season');
 assert.strictEqual(await row('2027-02-03T10:00:00+08:00',false),true,'a few days before the first day: the switch shows');ok('shows a week before Ramadan');
 assert.strictEqual(await row('2027-02-20T10:00:00+08:00',false),true,'during Ramadan');ok('shows during Ramadan');
 assert.strictEqual(await row('2026-11-23T10:00:00+08:00',true),true,'chosen: always there');
 assert.strictEqual(await row('2026-11-23T10:00:00+08:00',undefined),true,'set up before v0.124.0: always there');ok('chosen, or set up before the question: always there');
 assert.deepStrictEqual(errs,[],'no page errors');await b.close();srv.close();console.log('ramadan-me-row: all passed');})().catch(e=>{console.error(e);process.exit(1);});
