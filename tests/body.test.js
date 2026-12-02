/* The optional weight in setup ("Your starting point", only for Lose weight, kept for the monthly check-in) and its Me switch. usage: NODE_PATH=$(npm root -g) node tests/body.test.js */
const {chromium}=require('playwright'),fs=require('fs'),path=require('path'),http=require('http'),assert=require('assert');
const root=path.join(__dirname,'..');
const mime={'.html':'text/html','.js':'text/javascript','.css':'text/css','.png':'image/png','.webmanifest':'application/manifest+json'};
const srv=http.createServer((q,r)=>{let f=path.join(root,decodeURIComponent(q.url.split('?')[0]));if(f.endsWith('/'))f+='index.html';fs.readFile(f,(e,d)=>{if(e){r.writeHead(404);r.end();}else{r.writeHead(200,{'Content-Type':mime[path.extname(f)]||'application/octet-stream'});r.end(d);}});});
(async()=>{await new Promise(r=>srv.listen(0,r));const url='http://localhost:'+srv.address().port+'/';
 const b=await chromium.launch();const errs=[];const ok=n=>console.log('ok -',n);
 const S=q=>q.evaluate(()=>JSON.parse(localStorage.getItem('lightly:v1')));
 const nx=async q=>{await q.click('.ob-step.on [data-act=obnext]');await q.waitForTimeout(550);};
 const txt=q=>q.textContent('.ob-step.on');const walk=require('./setup-walk.js');
 async function toSafety(lang,scheme,whys){   /* also checks the phone shell never scrolls: a picker overflowing it once shifted every later step up */const c=await b.newContext({viewport:{width:390,height:844},timezoneId:'Asia/Shanghai',locale:lang==='zh'?'zh-CN':'en-GB',colorScheme:scheme||'light'});const q=await c.newPage();q.on('pageerror',e=>errs.push(e.message));await q.goto(url);await q.waitForTimeout(500);
  if(lang==='zh'&&await q.$('[data-act=lang][data-v=zh]')){await q.click('[data-act=lang][data-v=zh]');await q.waitForTimeout(200);}   /* the welcome shows a link to the other language only */
  await walk.toSafety(q,{why:whys||['lose'],fasted:'first',wait:550});assert.strictEqual(await q.evaluate(()=>document.getElementById('ph').scrollTop),0,'the phone shell has not scrolled');return q;}
 async function pick(q,id,i){await q.click('[data-act=pktog][data-id='+id+']');await q.waitForTimeout(300);await q.click('#'+id+' .pk-i[data-i="'+i+'"]');await q.waitForTimeout(500);}

 // Lose weight: "Your starting point" asks age and weight only (no height, no gender), then the summary; Me can remove it
 {const q=await toSafety('en');await q.click('[data-act=obsafe][data-v=none]');await nx(q);
  let t=await txt(q);assert.match(t,/Your starting point/);assert.match(t,/Each month we check in and show your trend\. Only you see it\./);assert(!/Height|estimate/i.test(t),'no height, no estimate');assert(!(await q.$('.ob-step.on #obHt')),'no height wheel');
  // optional goal weight: Not set by default, choices from 1 below today's weight down to about a fifth below
  assert.match(await q.textContent('.ob-step.on #obGoal .pk-v'),/Not set/);const gl=JSON.parse(await q.getAttribute('.ob-step.on #obGoal','data-opts'));assert.strictEqual(gl[0],'');assert.strictEqual(gl[1],69);assert.strictEqual(gl[gl.length-1],56,'no lower than about 80% of 70 kg');
  await pick(q,'obGoal',6);assert.match(await q.textContent('.ob-step.on #obGoal .pk-v'),/64 kg/);
  await q.click('.ob-step.on [data-act=obbody]');await q.waitForTimeout(600);t=await txt(q);assert.match(t,/Open Bluemoon/);await q.click('[data-act=obdone]');await q.waitForTimeout(800);
  const s=await S(q);assert.strictEqual(s.body.age,30);assert.strictEqual(s.body.kg,70);assert.strictEqual(s.body.goal,64,'goal saved');assert(!('cm' in s.body),'no height saved');assert(!('sex' in s.body),'no gender saved');assert.deepStrictEqual(s.why,['lose']);
  await q.reload();await q.waitForTimeout(700);assert.strictEqual((await S(q)).body.kg,70,'the weight survives a reload');
  await q.click('#tabs [data-tab=me]');await q.waitForTimeout(400);assert.match(await q.textContent('#me'),/About you/);await q.click('#me [data-act=bodyinfo]');await q.waitForTimeout(500);assert(!/Height|Gender/.test(await q.textContent('#sheet')),'no height or gender rows');assert.match(await q.textContent('#sheet'),/Goal weight64 kg/);await q.click('#sheet [data-act=bodyrm]');await q.waitForTimeout(500);
  assert(!(await S(q)).body,'removed');assert(!/About you/.test(await q.textContent('#me')));
  ok('Lose weight: age and weight only, saved for the check-in, removable from Me');await q.context().close();}

 // the health step has no gender question any more, and Pregnant or breastfeeding is offered to everyone
 {const q=await toSafety('en');
  assert(!(await q.$('.ob-step.on [data-act=obsex]')),'no gender question');assert(await q.$('.ob-step.on [data-act=obsafe][data-v=preg]'),'Pregnant or breastfeeding is offered');assert.match(await txt(q),/Pick all that apply/);
  ok('health step: no gender question');await q.context().close();}

 // without Lose weight there is no weight step at all; Me's "Why you fast" turns the monthly check-in on and asks the same two questions then
 {const q=await toSafety('en',null,['balance']);await q.click('[data-act=obsafe][data-v=none]');await nx(q);assert.match(await txt(q),/Open Bluemoon/,'straight to the last screen');await q.click('[data-act=obdone]');await q.waitForTimeout(800);
  assert(!(await S(q)).body,'no weight');assert.strictEqual((await S(q)).ramOn,false,'Ramadan mode only for people who chose Ramadan');
  await q.click('#tabs [data-tab=me]');await q.waitForTimeout(400);let me=await q.textContent('#me');assert.match(me,/Why you fast/);assert.match(me,/Your weight is only for you/);
  assert(!(await q.$('#me [data-k=ramon]')),'Ramadan mode is not in Me for people who did not choose it (it shows a week before Ramadan)');assert.strictEqual(await q.getAttribute('#me [data-k=wcheck]','aria-checked'),'false');
  await q.click('#me [data-k=wcheck]');await q.waitForTimeout(500);assert.match(await q.textContent('#sheet'),/Your starting point/);
  await q.click('#sheet [data-act=bsunit][data-v=lb]');await q.waitForTimeout(400);assert.match(await q.textContent('#sheet'),/154 lb/,'units switch in the sheet');
  await q.click('#sheet [data-act=bssave]');await q.waitForTimeout(500);let bd=(await S(q)).body;assert(bd&&bd.unit==='lb'&&Math.round(bd.kg)===70,'saved: '+JSON.stringify(bd));
  assert.strictEqual(await q.getAttribute('#me [data-k=wcheck]','aria-checked'),'true');
  await q.click('#me [data-k=wcheck]');await q.waitForTimeout(400);assert.strictEqual((await S(q)).body.checkOff,true,'off again, the weight is kept');
  ok('no Lose weight: no weight step; Me turns the check-in on');await q.context().close();}

 // units
 {const q=await toSafety('en');await q.click('[data-act=obsafe][data-v=none]');await nx(q);
  await q.click('[data-act=obunit][data-v=lb]');await q.waitForTimeout(300);let t=await txt(q);assert.match(t,/154 lb/);
  await q.click('[data-act=obunit][data-v=jin]');await q.waitForTimeout(300);t=await txt(q);assert.match(t,/140 斤/);
  ok('units kg, lb and 斤 convert');await q.context().close();}

 // skip: nothing saved, straight to the summary
 {const q=await toSafety('en');await q.click('[data-act=obsafe][data-v=none]');await nx(q);await q.click('.ob-step.on [data-act=obbodyskip]');await q.waitForTimeout(600);assert.match(await txt(q),/Open Bluemoon/);await q.click('[data-act=obdone]');await q.waitForTimeout(800);
  assert(!(await S(q)).body);ok('skip: no weight saved');await q.context().close();}

 // the weight wheel stays short enough to draw everywhere, and the setup content keeps no lingering animation
 {const q=await toSafety('en');await q.click('[data-act=obsafe][data-v=none]');await nx(q);
  for(const u of ['kg','lb','jin']){await q.click('[data-act=obunit][data-v='+u+']');await q.waitForTimeout(300);const n=await q.evaluate(()=>document.querySelectorAll('#obWt .pk-i').length);assert(n>0&&n<=360,u+' wheel has '+n+' rows');}
  assert.notStrictEqual(await q.evaluate(()=>getComputedStyle(document.querySelector('.ob-step.on .group')).animationFillMode),'both','no fill-forwards animation left on the content');
  ok('weight wheels stay short and the setup content keeps no lingering animation');await q.context().close();}
 // in dark mode the chosen answer must be visible (it was the same colour as its track, so it looked as if nothing could be chosen)
 {const q=await toSafety('en','dark');await q.click('[data-act=obsafe][data-v=none]');await nx(q);
  await q.click('[data-act=obunit][data-v=lb]');await q.waitForTimeout(400);
  const d=await q.evaluate(()=>{const rgba=c=>{const m=c.match(/[\d.]+/g).map(Number);return {r:m[0],g:m[1],b:m[2],a:m.length>3?m[3]:1};};
    const bg=rgba(getComputedStyle(document.querySelector('.ob-step.on')).backgroundColor),tr=rgba(getComputedStyle(document.querySelector('.ob-step.on .seg')).backgroundColor),pill=rgba(getComputedStyle(document.querySelector('[data-act=obunit][data-v=lb]')).backgroundColor);
    const lum=c=>.2126*c.r+.7152*c.g+.0722*c.b, track={r:tr.r*tr.a+bg.r*(1-tr.a),g:tr.g*tr.a+bg.g*(1-tr.a),b:tr.b*tr.a+bg.b*(1-tr.a)};return {track:lum(track),pill:lum(pill)};});
  assert(Math.abs(d.pill-d.track)>20,'the chosen segment is clearly lighter or darker than its track: '+JSON.stringify(d));
  ok('dark mode: the chosen unit is visible');await q.context().close();}
 // a finger whose lift is never seen must not freeze the wheel (a touch that vanished left it dead until the app was restarted)
 {const q=await toSafety('en');await q.click('[data-act=obsafe][data-v=none]');await nx(q);await q.click('[data-act=pktog][data-id=obWt]');await q.waitForTimeout(600);
  await q.evaluate(()=>{const c=document.querySelector('#obWt .pk-c'),r=c.getBoundingClientRect();c.dispatchEvent(new PointerEvent('pointerdown',{pointerId:77,pointerType:'touch',clientX:r.x+50,clientY:r.y+90,bubbles:true}));});
  await q.waitForTimeout(1400);const before=await q.textContent('#obWt .pk-v');const bx=await q.locator('#obWt .pk-c').boundingBox();
  await q.mouse.move(bx.x+bx.width/2,bx.y+90);await q.mouse.down();for(let k=1;k<=10;k++){await q.mouse.move(bx.x+bx.width/2,bx.y+90-k*8);await q.waitForTimeout(15);}await q.mouse.up();await q.waitForTimeout(900);
  assert.notStrictEqual(await q.textContent('#obWt .pk-v'),before,'the wheel still turns after a lost touch');ok('a lost touch does not freeze the wheel');await q.context().close();}

 // adults keep a weight whatever it is (no BMI cut-off: BMI is too biased to decide anything); nothing is saved under 18
 {const q=await toSafety('zh');await q.click('[data-act=obsafe][data-v=none]');await nx(q);assert.match(await txt(q),/你的起点/);assert.match(await txt(q),/每月回顾一次，带你看趋势。只有你能看到。/);
  await pick(q,'obWt',30);   // zh defaults to 斤: 90 斤 is 45 kg, which used to be dropped for its BMI
  await q.click('.ob-step.on [data-act=obbody]');await q.waitForTimeout(600);assert.match(await txt(q),/第一轮月亮|第一个太阳/,'straight to the last screen');await q.click('[data-act=obdone]');await q.waitForTimeout(800);{const bd=(await S(q)).body;assert(bd&&bd.kg<=50,'a low weight is saved like any other: no BMI cut-off, got '+JSON.stringify(bd));}
  ok('no BMI cut-off: a low weight is saved too');await q.context().close();}
 {const q=await toSafety('en');await q.click('[data-act=obsafe][data-v=none]');await nx(q);await pick(q,'obWt',30);   // 60 kg
  await q.click('.ob-step.on [data-act=obbody]');await q.waitForTimeout(600);assert.match(await txt(q),/Open Bluemoon/);await q.click('[data-act=obdone]');await q.waitForTimeout(800);assert.strictEqual((await S(q)).body.kg,60,'saved for the check-in');ok('an adult weight is saved');await q.context().close();}
 {const q=await toSafety('en');await q.click('[data-act=obsafe][data-v=none]');await nx(q);await pick(q,'obAge',4);   // age 17
  await q.click('.ob-step.on [data-act=obbody]');await q.waitForTimeout(600);assert.match(await txt(q),/Open Bluemoon/);await q.click('[data-act=obdone]');await q.waitForTimeout(800);assert(!(await S(q)).body,'under 18: nothing saved');ok('under 18: nothing saved');await q.context().close();}

 // Care mode never sees the weight questions, even with Lose weight picked
 {const q=await toSafety('en');await q.click('[data-act=obsafe][data-v=ed]');await nx(q);assert.match(await txt(q),/Open Bluemoon/);assert.match(await txt(q),/Care mode is on/);await q.click('[data-act=obdone]');await q.waitForTimeout(800);assert(!(await S(q)).body);ok('Care mode: no weight questions');await q.context().close();}

 // the monthly check-in sits in the recap report: optional, one weight, no judgement; never in Care mode, never without a weight from setup
 {const H=3600000,D=24*H,oct=[3,6,9,12].map(d=>{const e=new Date('2026-10-'+String(d).padStart(2,'0')+'T12:00:00+08:00').getTime();return{id:'rc'+d,start:e-17*H,end:e,goalH:16,plan:'16'};});
  const seed=o=>Object.assign({v:1,lang:'en',theme:'auto',onboarded:true,profile:{fastedBefore:false,safety:false,care:[]},planId:'16',customH:16,place:{key:'shanghai'},cur:null,fasts:oct,flex:{bank:1,mon:null,used:[]},unwell:null,unlocked:{},prefs:{sound:false,haptics:false,d3:false,notify:false},ramadanPreview:false,startedAt:Date.now()-30*D,mod:1,del:[]},o);
  async function rep(state){const c=await b.newContext({viewport:{width:390,height:844},timezoneId:'Asia/Shanghai'});await c.clock.install({time:new Date('2026-11-03T09:00:00+08:00')});const q=await c.newPage();q.on('pageerror',e=>errs.push(e.message));
   await q.addInitScript(x=>{if(!sessionStorage.s){localStorage.setItem('lightly:v1',JSON.stringify(Object.assign(JSON.parse(x),{prefs:Object.assign({},JSON.parse(x).prefs,{recapPop:'2026-10'})})));sessionStorage.s=1}},JSON.stringify(state));await q.goto(url);await q.waitForTimeout(600);await q.click('#tabs [data-tab=days]');await q.waitForTimeout(800);await q.click('#days [data-act=recap]');await q.waitForSelector('#report:not([hidden])');await q.waitForTimeout(900);return q;}
  let q=await rep(seed({body:{age:30,kg:82,cm:170,unit:'kg',dinner:0,soda:0,at:1}}));
  await q.locator('#rpW').scrollIntoViewIfNeeded();await q.waitForTimeout(600);assert.match(await q.textContent('#rpW'),/A quick check-in/);assert.match(await q.textContent('#rpW'),/Only you see this/);
  await pick(q,'rpWt',50);await q.click('#rpW [data-act=rpwsave]');await q.waitForTimeout(500);
  assert.match(await q.textContent('#rpW'),/Before 82 kg · now 80 kg/,await q.textContent('#rpW'));let s=await S(q);assert.strictEqual(s.body.checks.length,1);assert.strictEqual(s.body.checks[0].key,'2026-10');assert.strictEqual(s.body.checks[0].kg,80);
  await q.click('#rpW [data-act=rpwedit]');await q.waitForTimeout(400);assert.match(await q.textContent('#rpW'),/A quick check-in/);assert.strictEqual((await S(q)).body.checks.length,0);
  ok('monthly check-in in the recap: one weight, saved, changeable');await q.context().close();
  // with a goal weight from setup: one quiet line under the check-in, nothing without one
  q=await rep(seed({body:{age:30,kg:82,unit:'kg',at:1,goal:76}}));await q.locator('#rpW').scrollIntoViewIfNeeded();await q.waitForTimeout(600);await pick(q,'rpWt',50);await q.click('#rpW [data-act=rpwsave]');await q.waitForTimeout(500);
  assert.match(await q.textContent('#rpW'),/4 kg to your goal\./);await q.context().close();
  q=await rep(seed({body:{age:30,kg:82,unit:'kg',at:1,goal:80}}));await q.locator('#rpW').scrollIntoViewIfNeeded();await q.waitForTimeout(600);await pick(q,'rpWt',50);await q.click('#rpW [data-act=rpwsave]');await q.waitForTimeout(500);
  assert.match(await q.textContent('#rpW'),/At your goal of 80 kg\./);ok('goal weight: one line in the check-in');await q.context().close();
  // "Don't ask me again": the card says so, nothing about weight is in the recap any more, and Me can turn it back on
  q=await rep(seed({body:{age:30,kg:82,cm:170,unit:'kg',at:1}}));await q.locator('#rpW').scrollIntoViewIfNeeded();await q.waitForTimeout(500);
  await q.click('#rpW [data-act=rpwoff]');await q.waitForTimeout(400);assert.match(await q.textContent('#rpW'),/No more check-ins/);assert.match(await q.textContent('#rpW'),/turn it back on in Me, About you/);assert.strictEqual((await S(q)).body.checkOff,true);await q.context().close();
  q=await rep(seed({body:{age:30,kg:82,cm:170,unit:'kg',at:1,checkOff:true}}));assert(!(await q.$('#rpW')),'no weight card in the recap once it is switched off');
  await q.click('#report [data-act=recapx], #report .rp-x, #report [data-rpclose]').catch(()=>{});await q.context().close();
  {const c=await b.newContext({viewport:{width:390,height:844},timezoneId:'Asia/Shanghai'});const p=await c.newPage();p.on('pageerror',e=>errs.push(e.message));await p.addInitScript(x=>{if(!sessionStorage.s){localStorage.setItem('lightly:v1',x);sessionStorage.s=1}},JSON.stringify(seed({body:{age:30,kg:82,cm:170,unit:'kg',at:1,checkOff:true}})));await p.goto(url);await p.waitForTimeout(600);
   await p.click('#tabs [data-tab=me]');await p.waitForTimeout(400);await p.click('#me [data-act=bodyinfo]');await p.waitForTimeout(500);assert.strictEqual(await p.getAttribute('#sheet [data-act=bodycheck]','aria-checked'),'false','the switch shows it is off');
   await p.click('#sheet [data-act=bodycheck]');await p.waitForTimeout(300);assert.strictEqual(await p.getAttribute('#sheet [data-act=bodycheck]','aria-checked'),'true');assert(!('checkOff' in (await S(p)).body),'turned back on');
   await p.click('#sheet [data-act=bodycheck]');await p.waitForTimeout(300);assert.strictEqual((await S(p)).body.checkOff,true,'and off again');await c.close();}
  ok("Don't ask me again: no weight in the recap, and Me can turn it back on");
  q=await rep(seed({body:{age:30,kg:82,cm:170,unit:'kg',at:1},profile:{fastedBefore:true,safety:true,care:['diab']}}));assert(!(await q.$('#rpW')),'no check-in in Care mode');await q.context().close();
  q=await rep(seed({}));assert(!(await q.$('#rpW')),'no check-in without a weight from setup');ok('no check-in in Care mode or without a weight');await q.context().close();}

 // the concept page: no gender question, and "Your starting point" only for Lose weight (age and weight, no height)
 {const c=await b.newContext({viewport:{width:430,height:1000},timezoneId:'Asia/Shanghai'});const q=await c.newPage();q.on('pageerror',e=>errs.push(e.message));await q.goto(url+'concept/');await q.waitForTimeout(800);
  await q.evaluate(()=>document.getElementById('obph').scrollIntoView({block:'center'}));await q.waitForTimeout(500);
  const last='#obStage .ob-step:last-child ',cn=async()=>{await q.click(last+'[data-next]');await q.waitForTimeout(900);};
  await walk.conceptToPlan(q,{why:['lose']});await cn();assert.match(await q.textContent(last),/Does any of this apply to you/);assert(!(await q.$(last+'[data-sex]')),'no gender question');
  await q.click(last+'.ob-opt[data-v=none]');await q.waitForTimeout(300);await cn();assert.match(await q.textContent(last),/Your starting point/);assert(!/Height/.test(await q.textContent(last)),'no height');assert(await q.$(last+'.pk[data-id=wt]'),'weight wheel');
  await q.click('#obReset');await q.waitForTimeout(900);await walk.conceptToPlan(q,{why:['balance']});await cn();await q.click(last+'.ob-opt[data-v=none]');await q.waitForTimeout(300);await cn();assert(await q.$(last+'[data-done]'),'without Lose weight it goes straight to the last screen');
  await q.evaluate(()=>{const t=[...document.querySelectorAll('[role=tab]')].find(b=>/^Days$/.test(b.textContent.trim()));if(t)t.click();});await q.waitForTimeout(800);await q.evaluate(()=>{const e=document.getElementById('dyRcOpen');if(e)e.click();});await q.waitForTimeout(1500);
  const off=await q.evaluate(()=>{const b=document.querySelector('#dyW [data-rpw=off]');if(!b)return 'no button';b.click();return document.getElementById('dyW').textContent;});assert.match(off,/No more check-ins/,'the concept recap card can be switched off');
  ok('concept page: no gender, the starting point only for Lose weight, and "Don\'t ask me again"');await c.close();}

 assert.deepStrictEqual(errs,[],'no page errors: '+errs.join(' | '));
 await b.close();srv.close();console.log('body ok');
})().catch(e=>{console.error(e);process.exit(1);});
