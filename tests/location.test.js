/* Sunrise and sunset (v0.114.0): setup starts on the phone's time zone with precise location optional (it shows it is working, never asks twice, gives up politely after 8 s and still uses a late fix), and Me finds any city by search. usage: NODE_PATH=$(npm root -g) node tests/location.test.js */
const {chromium}=require('playwright'),fs=require('fs'),path=require('path'),http=require('http'),assert=require('assert');
const root=path.join(__dirname,'..');
const mime={'.html':'text/html','.js':'text/javascript','.css':'text/css','.png':'image/png','.webmanifest':'application/manifest+json'};
const srv=http.createServer((q,r)=>{let f=path.join(root,decodeURIComponent(q.url.split('?')[0]));if(f.endsWith('/'))f+='index.html';fs.readFile(f,(e,d)=>{if(e){r.writeHead(404);r.end();}else{r.writeHead(200,{'Content-Type':mime[path.extname(f)]||'application/octet-stream'});r.end(d);}});});
(async()=>{await new Promise(r=>srv.listen(0,r));const url='http://localhost:'+srv.address().port+'/';
 const b=await chromium.launch();const errs=[];const ok=n=>console.log('ok -',n);
 /* delay: ms before the phone answers; fail: the person says no */
 async function atLocation(delay,fail,tz){const c=await b.newContext({viewport:{width:390,height:844},hasTouch:true,isMobile:true,timezoneId:tz||'Asia/Shanghai',geolocation:{latitude:51.5,longitude:-0.12},permissions:['geolocation']});const q=await c.newPage();q.on('pageerror',e=>errs.push(e.message));
  await q.addInitScript(([delay,fail])=>{window.__geoCalls=0;navigator.geolocation.getCurrentPosition=(good,bad,o)=>{const n=++window.__geoCalls;window.__geoOpts=(window.__geoOpts||[]).concat([o&&!!o.enableHighAccuracy]);setTimeout(()=>fail===true?bad({code:1}):fail==='nofix'||(fail==='gps'&&n===1)?bad({code:2}):good({coords:{latitude:51.5074,longitude:-0.1278}}),delay);};
   if(!sessionStorage.s){localStorage.setItem('lightly:v1',JSON.stringify({v:1,lang:'en',theme:'auto',onboarded:false,prefs:{sound:false,haptics:false,d3:false}}));sessionStorage.s=1}},[delay,fail]);
  await q.goto(url);await q.waitForTimeout(700);
  const nx=async()=>{await q.click('.ob-step.on [data-act=obnext]');await q.waitForTimeout(900);};
  await nx();await q.click('.ob-step.on [data-act=obwhy][data-v=balance]');await nx();assert.strictEqual(await q.evaluate(()=>__lightly.setup.key),'sky','the location has its own step, right after Why you fast');q.btns=()=>q.evaluate(()=>[].map.call(document.querySelectorAll('.ob-step.on .ob-cta .btn'),b=>b.textContent.trim()+(b.disabled?' (off)':'')));return q;}
 const place=q=>q.evaluate(()=>__lightly.state.place);

 // 1. before you share a location, no city is named (the time zone's main city may be far away); the reason is on the screen before anyone is asked
 {const q=await atLocation(1500,false,'Europe/Oslo');const t=await q.textContent('.ob-step.on');assert.match(t,/Bluemoon moves with your real sky/);assert.doesNotMatch(t,/Oslo/,'no city named before a location or a pick');assert.match(await q.textContent('.ob-step.on .sb-ends'),/Sunrise.*Sunset/);assert.match(t,/a sun by day and a moon after dark.*For that, we need your location/);assert.match(await q.textContent('.ob-step.on .sk-p'),/Only your city is used, and it stays on this phone/);
  assert.deepStrictEqual(await q.btns(),['Use my location','Not now'],'the ask, and a way on without naming a city');assert(!(await q.$('#obCity')),'no city wheel');assert.strictEqual((await place(q)).key,'zone');
  // 2. it shows it is working at once, a second tap does nothing, and the answer lands
  await q.click('.ob-step.on [data-act=obgeo]');await q.waitForTimeout(250);assert.match(await q.textContent('.ob-step.on .ob-say'),/Finding your location/,'busy at once');assert.deepStrictEqual(await q.btns(),['Continue'],'Continue is never missing while waiting');
  await q.waitForTimeout(1800);assert.deepStrictEqual(await q.btns(),['Continue'],'done: Continue');const pl=await place(q);assert.strictEqual(pl.key,'here');assert.strictEqual(pl.zone,'Europe/Oslo','the zone it was taken in is kept');assert.strictEqual(await q.evaluate(()=>__geoCalls),1,'asked once');assert.match(await q.textContent('.ob-step.on .sb-ends'),/Your sunset/);assert.match(await q.textContent('.ob-step.on .ob-say'),/Matched to where you are/);assert(await q.$('.ob-step.on.skyst.ok'),'the arc rests at sunset');
  ok('setup: no city named first, precise location optional, one request');await q.context().close();}

 // 3. Continue while the fix is coming keeps the time zone; the late fix does not change it
 {const q=await atLocation(3000,false,'Europe/Oslo');await q.click('.ob-step.on [data-act=obgeo]');await q.waitForTimeout(300);await q.click('.ob-step.on [data-act=obnext]');await q.waitForTimeout(3600);assert.strictEqual((await place(q)).key,'zone','moving on cancels the wait');
  ok('moving on while waiting keeps the time zone');await q.context().close();}

 // 4. no answer after 12 s: the screen says so (no toast in setup), offers a city, and uses the fix when it does arrive
 {const q=await atLocation(14000,false,'Europe/Oslo');await q.click('.ob-step.on [data-act=obgeo]');await q.waitForTimeout(12600);assert.match(await q.textContent('.ob-step.on .ob-say'),/Couldn.t find you\. Pick your city instead\./);assert.deepStrictEqual(await q.btns(),['Pick your city','Not now']);
  await q.waitForTimeout(2000);assert.strictEqual((await place(q)).key,'here','a late fix is still used');assert.deepStrictEqual(await q.btns(),['Continue']);
  ok('after 12 s it says so and offers a city; a late fix is still used');await q.context().close();}

 // 5. refused: it says location is off, never names London, and Try again works
 {const q=await atLocation(600,true,'Europe/Oslo');await q.click('.ob-step.on [data-act=obgeo]');await q.waitForTimeout(1200);assert.match(await q.textContent('.ob-step.on .ob-say'),/Location is off for Bluemoon\. Pick your city instead\./);assert.strictEqual((await place(q)).key,'zone');assert.deepStrictEqual(await q.btns(),['Pick your city','Not now']);assert.doesNotMatch(await q.textContent('.ob-step.on'),/London/);
  await q.click('.ob-step.on [data-act=obnext]');await q.waitForTimeout(900);assert.strictEqual(await q.evaluate(()=>__lightly.setup.key),'plan','Not now moves on');assert.strictEqual((await place(q)).key,'zone');
  ok('refused: says so, no London; Not now keeps the time zone');await q.context().close();}

 // 5b. no quick network fix (phones without Google's location service): it asks again with GPS, and that fix is used
 {const q=await atLocation(300,'gps','Asia/Shanghai');await q.click('.ob-step.on [data-act=obgeo]');await q.waitForTimeout(1500);assert.strictEqual((await place(q)).key,'here','the GPS fix is used');assert.deepStrictEqual(await q.evaluate(()=>__geoOpts),[false,true],'network first, then GPS');
  ok('no network fix: GPS is tried next');await q.context().close();}
 {const q=await atLocation(300,'nofix','Asia/Shanghai');await q.click('.ob-step.on [data-act=obgeo]');await q.waitForTimeout(1500);assert.match(await q.textContent('.ob-step.on .ob-say'),/Couldn.t find you/);
  // 5c. Pick your city in setup: search, pick, and the step says where it matched; the sheet closes
  await q.click('.ob-step.on [data-act=placefind]');await q.waitForTimeout(500);assert.match(await q.textContent('#sheet h3'),/Pick your city/);{const r=await q.evaluate(async()=>{document.getElementById('ph').style.setProperty('--kb','336px');await new Promise(r=>setTimeout(r,700));const f=document.getElementById('plQ').getBoundingClientRect(),sh=document.getElementById('sheet').getBoundingClientRect();document.getElementById('ph').style.removeProperty('--kb');return {field:f.bottom,sheet:sh.bottom,kbTop:innerHeight-336};});assert(r.field<r.kbTop&&Math.abs(r.sheet-r.kbTop)<2,'with the keyboard up, the sheet sits just above it and the field shows: '+JSON.stringify(r));}await q.fill('#plQ','chengdu');await q.waitForTimeout(200);await q.click('[data-act=placepick][data-i="0"]');await q.waitForTimeout(700);
  const pl=await place(q);assert.strictEqual(pl.key,'chengdu','a listed city');assert.match(await q.textContent('.ob-step.on .ob-say'),/Matched to Chengdu\./);assert.match(await q.textContent('.ob-step.on .sb-ends'),/Sunset in Chengdu/);assert.deepStrictEqual(await q.btns(),['Continue']);assert(await q.$('.ob-step.on.skyst.ok'));
  assert(!(await q.$('#sheet.open')),'the sheet closed');await q.click('.ob-step.on [data-act=obnext]');await q.waitForTimeout(900);assert.strictEqual(await q.evaluate(()=>__lightly.setup.key),'plan');
  ok('no fix at all: says so; Pick your city finds Chengdu and matches the step to it');await q.context().close();}

 // 6. Me: today's times, the time zone, precise location and Another city; search finds Oslo by city or country, in English or Chinese, and picks it
 {const c=await b.newContext({viewport:{width:390,height:844},timezoneId:'Asia/Shanghai'});const q=await c.newPage();q.on('pageerror',e=>errs.push(e.message));
  await q.addInitScript(()=>{if(!sessionStorage.s){localStorage.setItem('lightly:v1',JSON.stringify({v:1,lang:'en',theme:'auto',onboarded:true,profile:{fastedBefore:true,safety:false},prefs:{sound:false,haptics:false,d3:false}}));sessionStorage.s=1}});
  await q.goto(url);await q.waitForTimeout(700);await q.click('[data-tab=me]');await q.waitForTimeout(300);assert.match(await q.textContent('[data-act=place]'),/Shanghai/);
  await q.click('[data-act=place]');await q.waitForTimeout(500);const sh=await q.textContent('#sheet');assert.match(sh,/Sunrise\s*\d\d:\d\d/);assert.match(sh,/Sunset\s*\d\d:\d\d/);assert.match(sh,/Shanghai\s*Your phone.s time zone/);assert.match(sh,/Precise location/);assert.match(sh,/Another city/);
  assert.strictEqual(await q.$$eval('#sheet .plan',x=>x.length),3,'three rows, no list');
  await q.click('[data-act=placefind]');await q.waitForTimeout(400);await q.fill('#plQ','norw');await q.waitForTimeout(200);let names=await q.$$eval('#plR b',x=>x.map(e=>e.textContent));assert(names.includes('Oslo')&&names.includes('Bergen'),'a country finds its cities: '+names);
  await q.fill('#plQ','oslo');await q.waitForTimeout(200);await q.press('#plQ','Enter');await q.waitForTimeout(500);let pl=await q.evaluate(()=>__lightly.state.place);assert.strictEqual(pl.key,'pick');assert.strictEqual(pl.zone,'Europe/Oslo');
  assert.match(await q.textContent('#sheet'),/Oslo\s*Chosen by you/,'the chosen city shows, checked');
  await q.click('[data-act=placefind]');await q.waitForTimeout(300);await q.fill('#plQ','麦加');await q.waitForTimeout(200);await q.click('[data-act=placepick][data-i="0"]');await q.waitForTimeout(400);assert.strictEqual((await q.evaluate(()=>__lightly.state.place)).key,'mecca','a listed city keeps its key');
  await q.click('[data-act=placefind]');await q.waitForTimeout(300);await q.fill('#plQ','zzzz');await q.waitForTimeout(200);assert.match(await q.textContent('#plR'),/No city by that name/);
  await q.click('#sheet [data-act=place]');await q.waitForTimeout(300);await q.click('[data-act=placeauto]');await q.waitForTimeout(300);assert.strictEqual((await q.evaluate(()=>__lightly.state.place)).key,'zone','back to automatic');
  ok('Me: times, time zone, precise, search by city, country and Chinese, back to automatic');await c.close();}

 // 7. a shared location from before a trip: the phone's new time zone is used until it is shared again
 {const c=await b.newContext({viewport:{width:390,height:844},timezoneId:'Asia/Tokyo'});const q=await c.newPage();q.on('pageerror',e=>errs.push(e.message));
  await q.addInitScript(()=>{if(!sessionStorage.s){localStorage.setItem('lightly:v1',JSON.stringify({v:1,lang:'en',theme:'auto',onboarded:true,placeV:1,place:{key:'here',lat:59.91,lon:10.75,zone:'Europe/Oslo'},profile:{fastedBefore:true,safety:false},prefs:{sound:false,haptics:false,d3:false}}));sessionStorage.s=1}});
  await q.goto(url);await q.waitForTimeout(700);await q.click('[data-tab=me]');await q.waitForTimeout(300);assert.match(await q.textContent('[data-act=place]'),/Tokyo/);await q.click('[data-act=place]');await q.waitForTimeout(400);assert.match(await q.textContent('#sheet'),/Saved before your trip/);
  ok('a location from before a trip gives way to the new time zone');await c.close();}

 // 8. someone set up before 0.113.2 in Oslo, still on the old London guess: it becomes Oslo once, and a city picked later stays
 {const c=await b.newContext({viewport:{width:390,height:844},timezoneId:'Europe/Oslo'});const q=await c.newPage();q.on('pageerror',e=>errs.push(e.message));
  await q.addInitScript(()=>{if(!sessionStorage.s){localStorage.setItem('lightly:v1',JSON.stringify({v:1,lang:'en',theme:'auto',onboarded:true,profile:{fastedBefore:true,safety:false},place:{key:'london'},prefs:{sound:false,haptics:false,d3:false}}));sessionStorage.s=1}});
  await q.goto(url);await q.waitForTimeout(700);assert.strictEqual((await place(q)).key,'zone','the old guess is put right');
  await q.evaluate(()=>__lightly.state.place={key:'london'});await q.evaluate(()=>localStorage.setItem('lightly:v1',JSON.stringify(__lightly.state)));await q.reload();await q.waitForTimeout(600);assert.strictEqual((await place(q)).key,'london','a city picked after the fix is kept');
  ok('the old London guess in Oslo becomes Oslo once');await c.close();}

 await b.close();srv.close();assert.deepStrictEqual(errs,[],'no page errors');console.log('done');
})().catch(e=>{console.error(e);process.exit(1)});
