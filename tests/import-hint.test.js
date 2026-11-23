/* The import hint on Days (v0.126.0): the empty Days card offers import to everyone, and after the first fasts one quiet line at the bottom says "Used another app? Bring your past fasts."
   It goes for good after a close, an import, 14 days, or more than 5 finished fasts. usage: NODE_PATH=$(npm root -g) node tests/import-hint.test.js */
const {chromium}=require('playwright'),fs=require('fs'),path=require('path'),http=require('http'),assert=require('assert');
const root=path.join(__dirname,'..');
const srv=http.createServer((q,r)=>{let f=path.join(root,decodeURIComponent(q.url.split('?')[0]));if(f.endsWith('/'))f+='index.html';fs.readFile(f,(e,d)=>{if(e){r.writeHead(404);r.end();}else{r.writeHead(200,{'Content-Type':f.endsWith('.js')?'text/javascript':f.endsWith('.css')?'text/css':'text/html'});r.end(d);}});});
(async()=>{await new Promise(r=>srv.listen(0,r));const url='http://localhost:'+srv.address().port+'/';const b=await chromium.launch();const errs=[];const ok=n=>console.log('ok -',n);
 const H=3600000,D=24*H,now=Date.now(),fast=(i)=>({id:'f'+i,start:now-i*D-17*H,end:now-i*D,goalH:16,plan:'16'});
 async function open(state){const c=await b.newContext({viewport:{width:390,height:844},timezoneId:'Asia/Shanghai'});const q=await c.newPage();q.on('pageerror',e=>errs.push(e.message));
  await q.addInitScript(st=>{if(!sessionStorage.s){localStorage.setItem('lightly:v1',JSON.stringify(Object.assign({v:1,lang:'en',theme:'light',onboarded:true,profile:{fastedBefore:false,safety:false,care:[],careOff:null},planId:'16',place:{key:'zone'},fasts:[],prefs:{sound:false,haptics:false,d3:false}},st)));sessionStorage.s=1}},state);
  await q.goto(url);await q.waitForTimeout(800);await q.click('#tabs [data-tab=days]');await q.waitForTimeout(700);return q;}
 const S=q=>q.evaluate(()=>JSON.parse(localStorage.getItem('lightly:v1')));
 // 1. empty Days: the import button is there for someone who picked New to fasting too
 {const q=await open({});assert(await q.$('#days .firstuse [data-act=import]'),'empty Days offers import to everyone');assert(!(await q.$('#days .imph')),'no bottom line yet');ok('empty Days offers import to everyone');await q.context().close();}
 // 2. two fasts: one quiet line; close puts it away for good
 {const q=await open({fasts:[fast(1),fast(2)]});assert.match(await q.textContent('#days .imph'),/Used another app\? Bring your past fasts\./);assert(typeof (await S(q)).impTip==='number','the first showing is remembered');
  await q.click('#days .imph-x');await q.waitForTimeout(500);assert(!(await q.$('#days .imph')),'closed');assert.strictEqual((await S(q)).impTip,'off');
  await q.reload();await q.waitForTimeout(800);await q.click('#tabs [data-tab=days]');await q.waitForTimeout(600);assert(!(await q.$('#days .imph')),'stays closed after a reload');ok('after the first fasts: one line, close is for good');await q.context().close();}
 // 3. tapping it opens the import sheet
 {const q=await open({fasts:[fast(1)]});await q.click('#days .imph-go');await q.waitForTimeout(600);assert.match(await q.textContent('#sheet h3'),/Import from another app/);ok('the line opens the import sheet');await q.context().close();}
 // 4. older than 14 days, or more than 5 fasts: not shown
 {const q=await open({fasts:[fast(1)],impTip:now-15*D});assert(!(await q.$('#days .imph')),'14 days later it is gone');assert.strictEqual((await S(q)).impTip,'off');await q.context().close();}
 {const q=await open({fasts:[1,2,3,4,5,6].map(fast)});assert(!(await q.$('#days .imph')),'not once Days has more than 5 fasts');ok('gone after 14 days, never past 5 fasts');await q.context().close();}
 assert.deepStrictEqual(errs,[],'no page errors');await b.close();srv.close();console.log('import-hint: all passed');})().catch(e=>{console.error(e);process.exit(1);});
