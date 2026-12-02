/* The plan step of setup: the pre-selected plan follows the answer, custom hours, the New to fasting switch and the start time live on this step, and first-timers get a warning on 18:6 and 20:4. usage: NODE_PATH=$(npm root -g) node tests/setup-plan.test.js */
const {chromium}=require('playwright'),fs=require('fs'),path=require('path'),http=require('http'),assert=require('assert');
const root=path.join(__dirname,'..');
const mime={'.html':'text/html','.js':'text/javascript','.css':'text/css','.png':'image/png','.webmanifest':'application/manifest+json'};
const srv=http.createServer((q,r)=>{let f=path.join(root,decodeURIComponent(q.url.split('?')[0]));if(f.endsWith('/'))f+='index.html';fs.readFile(f,(e,d)=>{if(e){r.writeHead(404);r.end();}else{r.writeHead(200,{'Content-Type':mime[path.extname(f)]||'application/octet-stream'});r.end(d);}});});
(async()=>{await new Promise(r=>srv.listen(0,r));const url='http://localhost:'+srv.address().port+'/';
 const b=await chromium.launch();const errs=[];const ok=n=>console.log('ok -',n);
 async function fresh(reduced,at){const c=await b.newContext({viewport:{width:390,height:844},reducedMotion:reduced?'reduce':'no-preference',timezoneId:'Asia/Shanghai'});if(at)await c.clock.install({time:new Date(at)});const q=await c.newPage();q.on('pageerror',e=>errs.push(e.message));
  await q.addInitScript(()=>{if(!sessionStorage.s){localStorage.setItem('lightly:v1',JSON.stringify({v:1,lang:'en',theme:'auto',onboarded:false,prefs:{sound:false,haptics:false,d3:false}}));sessionStorage.s=1}});await q.goto(url);await q.waitForTimeout(700);return q;}
 const next=async q=>{await q.click('.ob-step.on [data-act=obnext]');await q.waitForTimeout(900);};
 const sel=q=>q.$eval('.ob-step.on .plan.sel',e=>e.dataset.id);
 const pick=async(q,id,v)=>{if(!(await q.$('#'+id+'.open'))){await q.click('#'+id+' .pk-row');await q.waitForTimeout(500);}await q.evaluate(([id,v])=>{const pk=document.getElementById(id),c=pk.querySelector('[data-c=s]'),i=JSON.parse(pk.dataset.opts).indexOf(v);c.scrollTo({top:i*36});},[id,v]);await q.waitForTimeout(500);};
 const big=async q=>{await q.waitForSelector('#obBigN:not([data-rolling])',{timeout:5000});return (await q.textContent('#obBigN')).trim();};
 const S=q=>q.evaluate(()=>JSON.parse(localStorage.getItem('lightly:v1')));

 const walk=require('./setup-walk.js'), toPlan=(q,fasted,o)=>walk.toPlan(q,Object.assign({fasted,wait:900},o||{})), finish=async q=>{await next(q);await q.click('[data-act=obsafe][data-v=none]');await next(q);await walk.pastImport(q,900);};   /* the import is the last question since v0.127.0 */
 // 1. the pre-selected plan follows the New to fasting / I've fasted before switch until a plan is picked
 {const q=await fresh();await toPlan(q,'first');assert.strictEqual(await sel(q),'13','first-timer: 13:11');assert.strictEqual(await q.getAttribute('.ob-step.on .obfseg [data-v=first]','aria-pressed'),'true');
  await q.click('.ob-step.on [data-act=obopt][data-v=before]');await q.waitForTimeout(400);assert.strictEqual(await sel(q),'16','switched to "fasted before": 16:8 is pre-selected');assert.match(await q.textContent('.ob-step.on'),/Usual start time/);
  await q.click('.ob-step.on .plan[data-id="13"]');await q.waitForTimeout(300);await q.click('.ob-step.on [data-act=obopt][data-v=first]');await q.waitForTimeout(300);await q.click('.ob-step.on [data-act=obopt][data-v=before]');await q.waitForTimeout(300);assert.strictEqual(await sel(q),'13','a plan the person picked is kept');
  ok('the pre-selected plan follows the switch, a picked plan is kept');await q.context().close();}

 // 2. fasted before: custom hours and start time on one screen, saved at the end; no import step and no reminder switch in setup any more
 {const q=await fresh();await toPlan(q,'before');assert(!(await q.$('.ob-step.on [data-k=notify]')),'no reminder switch in setup');
  await q.click('.ob-step.on .plan[data-id=custom]');await q.waitForTimeout(900);assert(await q.$('#obCustom'),'the hours wheel appears');await pick(q,'obCustom',19);
  assert.strictEqual(await big(q),'19','the big number follows the wheel');assert.match(await q.textContent('.ob-step.on .ob-win'),/Your own rhythm\. Eat 15:00 to 20:00\./);
  await pick(q,'obCustom',21);assert.strictEqual(await big(q),'21');
  await q.click('.ob-step.on .plan[data-id="18"]');await q.waitForTimeout(500);assert(!(await q.$('#obCustom')),'the wheel goes when another plan is picked');assert.strictEqual(await big(q),'18');
  await q.click('.ob-step.on .plan[data-id=custom]');await q.waitForTimeout(900);assert.strictEqual(await big(q),'21','the custom hours are remembered');
  await finish(q);assert(!(await q.$('#obImpFile')),'no import step');
  assert.match(await q.textContent('.ob-step.on .ob-firsts'),/^21:3 · /,'the last screen names the custom plan');await q.click('[data-act=obdone]');await q.waitForTimeout(800);
  const s=await S(q);assert.strictEqual(s.planId,'custom');assert.strictEqual(s.customH,21,'the custom hours are saved');assert.strictEqual(s.profile.fastedBefore,true);
  await q.click('#tabs [data-tab=days]');await q.waitForTimeout(600);assert(await q.$('#days .firstuse [data-act=import]'),'Days offers to bring past fasts instead');
  ok('fasted before: custom hours and start time saved; import waits on Days');await q.context().close();}

 // 3. first-timer: start time on the plan step, shown in "You're set"; reminders are asked at the first Start
 {const q=await fresh();await toPlan(q,'first');
  {const gaps=await q.evaluate(()=>{const k=[...document.querySelectorAll('.ob-step.on > .group')].map(e=>e.getBoundingClientRect());return k.slice(1).map((r,i)=>Math.round(r.top-k[i].bottom));});assert(gaps.length>=1&&gaps.every(g=>g>=12),'cards on the plan step keep a gap between them: '+gaps);}
  await q.click('#obStart .pk-row');await q.waitForTimeout(500);
  await q.evaluate(()=>{const pk=document.getElementById('obStart'),h=pk.querySelector('[data-c=h]');h.scrollTo({top:(7+ +h.dataset.loop*3)*36});});await q.waitForTimeout(700);
  assert.match(await q.textContent('.ob-step.on .ob-win'),/Eat 20:00 to 07:00/,'the line follows the start time');
  await finish(q);
  assert.match(await q.textContent('.ob-step.on'),/07:00/,'the last screen names the chosen start time');await q.click('[data-act=obdone]');await q.waitForTimeout(800);
  assert.strictEqual((await S(q)).prefs.usualStart,'07:00','a first-timer’s start time is saved too');await q.click('#tabs [data-tab=days]');await q.waitForTimeout(600);assert(await q.$('#days .firstuse [data-act=import]'),'first-timers are offered import too (v0.126.0)');await q.click('#tabs [data-tab=today]');await q.waitForTimeout(600);
  await q.evaluate(()=>{window.__asked=0;Object.defineProperty(Notification,'permission',{get:()=>'default',configurable:true});Notification.requestPermission=()=>{window.__asked++;return Promise.resolve('denied');};});
  await q.click('#act');await q.waitForTimeout(600);assert.strictEqual(await q.evaluate(()=>window.__asked),1,'the first Start asks about reminders');assert.strictEqual((await S(q)).prefs.notifyAsked,true);
  ok('first-timer: start time on the plan step; reminders asked at the first Start');await q.context().close();}

 // 3b. Stop eating late at night: the start time is "Stop eating at" (plain words that translate directly), in setup, on the last screen, in Me and on Today
 {const q=await fresh(false,'2026-11-23T11:00:00+08:00');await toPlan(q,'first',{why:['snack']});assert.match(await q.textContent('.ob-step.on #obStart'),/Stop eating at/);
  await finish(q);assert.match(await q.textContent('.ob-step.on .ob-first'),/you stop eating and your first (moon|sun) starts to fill/);await q.click('[data-act=obdone]');await q.waitForTimeout(800);
  assert(!/kitchen/i.test(await q.textContent('#today')),'no kitchen on Today');
  await q.click('#tabs [data-tab=me]');await q.waitForTimeout(500);assert.match(await q.textContent('#me'),/Stop eating at/);
  ok('Stop eating late at night: Stop eating at');await q.context().close();}

 // 3c. four reasons, and no "Fast with friends": an invite link greets the person by name on the welcome, and Friends opens after setup
 {const c=await b.newContext({viewport:{width:390,height:844},timezoneId:'Asia/Shanghai'});const q=await c.newPage();q.on('pageerror',e=>errs.push(e.message));
  await c.route('**/js/config.js',rt=>rt.fulfill({contentType:'text/javascript',body:"window.LIGHTLY_CLOUD={url:'https://mock.test',key:'anon'};"}));
  await c.route('https://mock.test/**',rt=>{const u=rt.request().url();if(/invite_preview/.test(u))return rt.fulfill({status:200,contentType:'application/json',headers:{'Access-Control-Allow-Origin':'*','Access-Control-Allow-Headers':'*'},body:JSON.stringify([{group_name:'Night owls',inviter_name:'Mia',member_count:3,avatars:[]}])});
   if(rt.request().method()==='OPTIONS')return rt.fulfill({status:204,headers:{'Access-Control-Allow-Origin':'*','Access-Control-Allow-Headers':'*','Access-Control-Allow-Methods':'*'}});return rt.fulfill({status:404,headers:{'Access-Control-Allow-Origin':'*'},body:'{}'});});
  await q.addInitScript(()=>{if(!sessionStorage.s){localStorage.setItem('lightly:v1',JSON.stringify({v:1,lang:'en',theme:'auto',onboarded:false,prefs:{sound:false,haptics:false,d3:false}}));sessionStorage.s=1}});
  await q.goto(url+'?join=K7QM4XD9');await q.waitForTimeout(1200);
  assert.strictEqual(await q.textContent('#ob .ob-step.on .ob-inv.on .t'),'Mia invited you to “Night owls”.','the welcome says who invited you');
  if(process.env.SHOTS) await q.screenshot({path:process.env.SHOTS+'/invite-welcome.png'});
  await next(q);assert.deepStrictEqual(await q.$$eval('.ob-step.on [data-act=obwhy]',x=>x.map(e=>e.dataset.v)),['ramadan','lose','snack','balance'],'four reasons, no friends or curious');
  assert.match(await q.textContent('.ob-step.on .group.why'),/Stop eating late at night[\s\S]*Feel better day to day/);
  await q.click('.ob-step.on [data-act=obwhy][data-v=balance]');await q.waitForTimeout(200);await next(q);await next(q);await finish(q);await q.click('[data-act=obdone]');await q.waitForTimeout(3600);
  if(await q.$eval('#tabs [data-tab=friends]',e=>!e.hidden)){assert(await q.$eval('#tabs [data-tab=friends]',e=>e.classList.contains('sel')),'Friends opens after setup');ok('invite link: welcome names the friend and group, Friends opens after setup');}
  else ok('invite link: welcome names the friend and group (Friends hidden here)');
  {const st=await S(q);assert(!('frTip' in st)&&!('frTipSeen' in st),'no friends tip state');}
  await c.close();}

 // 4. Reduce Motion: picking 20:4 as a first-timer still shows the note (no bounce)
 {const q=await fresh(true);await toPlan(q,'first');await q.click('.ob-step.on .plan[data-id="20"]');await q.waitForTimeout(400);assert.match(await q.textContent('.ob-step.on .obnote'),/New to fasting/);assert.strictEqual(await q.$$eval('.ob-step.on .plan.bump',e=>e.length),0,'no bounce under Reduce Motion');
  ok('Reduce Motion: the note shows, nothing bounces');await q.context().close();}

 // 5. the bounce itself
 {const q=await fresh();await toPlan(q,'first');await q.click('.ob-step.on .plan[data-id="18"]');await q.waitForTimeout(150);assert(await q.$('.ob-step.on .plan.bump'),'the tile bounces when a first-timer picks 18:6');await q.waitForTimeout(900);assert(!(await q.$('.ob-step.on .plan.bump')),'and stops');
  ok('18:6 bounces once for a first-timer');await q.context().close();}

 // 6. the concept page's phone does the same
 {const c=await b.newContext({viewport:{width:430,height:1000},timezoneId:'Asia/Shanghai'});const q=await c.newPage();q.on('pageerror',e=>errs.push(e.message));await q.goto(url+'concept/');await q.waitForTimeout(800);
  await q.evaluate(()=>document.getElementById('obph').scrollIntoView({block:'center'}));await q.waitForTimeout(400);
  const cn=async()=>{await q.click('#obStage [data-next]');await q.waitForTimeout(900);};
  await walk.conceptToPlan(q,{exp:'first'});
  assert.match(await q.textContent('#obStage'),/Pick your plan/);assert(await q.$('#obStage .ob-opt[data-v="16"]:not([disabled])'),'16:8 open for a first-timer');assert(await q.$('#obStage .ob-opt[data-v="18"]:not([disabled])'),'18:6 can be picked');assert.match(await q.textContent('#obStage .ob-opt[data-v="18"]'),/Advanced/);assert(await q.$('#obStage .ob-opt[data-v=custom]'),'custom for a first-timer too');assert.match(await q.textContent('#obStage'),/When will you start\?/);assert.doesNotMatch(await q.textContent('#obStage'),/Remind me when I reach my goal/,'reminders are asked at the first Start');
  await q.click('#obStage .ob-opt[data-v="20"]');await q.waitForTimeout(500);assert.match(await q.textContent('#obStage .ob-note'),/New to fasting/);
  await q.click('#obStage .ob-opt[data-v="13"]');await q.waitForTimeout(400);assert(!(await q.$('#obStage .ob-note')),'no note on 13:11');
  await q.goto(url+'concept/');await q.waitForTimeout(800);await q.evaluate(()=>document.getElementById('obph').scrollIntoView({block:'center'}));await q.waitForTimeout(400);await walk.conceptToPlan(q,{exp:'some'});
  assert(await q.$('#obStage .ob-opt[data-v=custom]'),'custom for people who fasted before');assert.strictEqual(await q.$eval('#obStage .ob-opt.on,#obStage .ob-opt[aria-checked=true]',e=>e.dataset.v),'16','16:8 pre-selected');assert.match(await q.textContent('#obStage'),/Usual start time/);
  await cn();assert.match(await q.textContent('#obStage'),/Does any of this apply to you/,'then the health check');
  await q.click('#obStage .ob-step:last-child .ob-opt[data-v=none]');await q.waitForTimeout(300);await cn();assert.match(await q.textContent('#obStage'),/Used another fasting app\?/,'people who fasted before get the import step last (v0.127.0)');assert.match(await q.textContent('#obStage .ci-big'),/^0/);
  await q.click('#obStage .ob-step:last-child [data-impd]');await q.waitForTimeout(700);assert.match(await q.textContent('#obStage'),/Your fasts came with you/);assert.match(await q.textContent('#obStage .ci-big'),/1,468/);
  await cn();assert.match(await q.textContent('#obStage'),/Open Bluemoon/,'then the last screen');
  ok('concept page: same plan step (the New to fasting switch, 16:8 open, 18:6 and 20:4 with a note, custom, start time)');await c.close();}

 // 7. during setup the strips behind the status bar and home indicator match the setup screen (they showed the Today sky around it), in light and dark
 for(const scheme of ['light','dark']){const c=await b.newContext({viewport:{width:390,height:844},colorScheme:scheme,timezoneId:'Asia/Shanghai'});const q=await c.newPage();q.on('pageerror',e=>errs.push(e.message));
  await q.addInitScript(()=>{if(!sessionStorage.s){localStorage.setItem('lightly:v1',JSON.stringify({v:1,lang:'en',theme:'auto',onboarded:false,prefs:{sound:false,haptics:false,d3:false}}));sessionStorage.s=1}});await q.goto(url);await q.waitForTimeout(900);
  for(let i=0;i<2;i++){const r=await q.evaluate(()=>({page:document.body.style.backgroundColor,root:document.documentElement.style.backgroundColor,step:getComputedStyle(document.querySelector('.ob-step.on')).backgroundColor,bar:document.querySelector('meta[name=theme-color]').content,bg:getComputedStyle(document.documentElement).getPropertyValue('--bg').trim()}));
   assert.strictEqual(r.page,r.step,scheme+': page colour matches the setup screen '+JSON.stringify(r));assert.strictEqual(r.root,r.step);assert(r.bar.toLowerCase()===r.bg.toLowerCase()||r.bar===r.step,scheme+': the status bar colour is the setup screen colour '+JSON.stringify(r));
   if(i===0){await next(q);}}
  ok('setup: the bars around the screen match it ('+scheme+')');await c.close();}

 await b.close();srv.close();assert.deepStrictEqual(errs,[],'no page errors');console.log('done');
})().catch(e=>{console.error(e);process.exit(1)});
