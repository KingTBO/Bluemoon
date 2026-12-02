/* Walk the setup the way a person does. Order since v0.124.0 (Tengbo 2026-11-22):
   Welcome, What brings you to fasting?, Bluemoon moves with your real sky (location), Pick your plan (with New to fasting / I've fasted before),
   Is any of this true for you? (health), Your starting point (only for Lose weight), Used another fasting app? (only for I've fasted before), You're set.
   usage: const walk=require('./setup-walk.js'); await walk.toPlan(q,{why:['lose'],fasted:'first'}); await walk.toSafety(q,...) */
const nx=async(q,w)=>{await q.click('#ob .ob-step.on [data-act=obnext]');await q.waitForTimeout(w||650);};
async function why(q,list){for(const v of list){await q.click('#ob .ob-step.on [data-act=obwhy][data-v='+v+']');await q.waitForTimeout(120);}}
/* from the welcome to the plan step. o.why: the reasons picked (default Feel better day to day, data-v balance); o.geo: tap Use my location and wait this long; o.fasted: 'first' or 'before' */
async function toPlan(q,o){o=o||{};const w=o.wait||650;
 await nx(q,w);await why(q,o.why||['balance']);await nx(q,w);
 if(o.geo){await q.click('#ob .ob-step.on [data-act=obgeo]');await q.waitForTimeout(o.geo);}
 await nx(q,w);if(o.fasted){await q.click('#ob .ob-step.on [data-act=obopt][data-v='+o.fasted+']');await q.waitForTimeout(300);}}
/* people who fasted before get "Used another fasting app?" as the last question, before You're set (v0.127.0): Not now moves on */
async function pastImport(q,w){if(await q.evaluate(()=>window.__lightly.setup.key)==='import')await nx(q,w||650);}
/* on to the health step */
async function toSafety(q,o){await toPlan(q,o);await nx(q,(o&&o.wait)||650);}
/* the concept page's setup demo has the same order: from its welcome to the plan step. o.exp: 'first' or 'some' */
async function conceptToPlan(q,o){o=o||{};const w=o.wait||900,last='#obStage .ob-step:last-child ',cn=async()=>{await q.click(last+'[data-next]');await q.waitForTimeout(w);};
 await cn();for(const v of (o.why||['balance'])){await q.click(last+'.ob-opt[data-v='+v+']');await q.waitForTimeout(150);}await cn();await cn();
 if(o.exp){await q.click(last+'[data-exp='+o.exp+']');await q.waitForTimeout(400);}}
module.exports={nx,why,toPlan,toSafety,pastImport,conceptToPlan};
