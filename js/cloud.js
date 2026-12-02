/* Bluemoon cloud: email sign-in (one-time code or magic link) and backup, straight against Supabase's REST API. No SDK. */
(function(root){
'use strict';
var AK='lightly:auth';
function cfg(){ return root.LIGHTLY_CLOUD||{}; }
function ready(){ var c=cfg(); return !!(c.url&&c.key); }

/* ---------- merge two copies of the app state (pure, tested in Node) ----------
   Fasts are unioned by id; deleted ids (S.del) win; everything else comes from the copy changed most recently. */
function merge(a,b){
  var newer=(a.mod||0)>=(b.mod||0)?a:b, older=newer===a?b:a, out=JSON.parse(JSON.stringify(older)), k, n=JSON.parse(JSON.stringify(newer));
  for(k in n) out[k]=n[k];
  var del={}; (a.del||[]).concat(b.del||[]).forEach(function(id){del[id]=1;}); out.del=Object.keys(del);
  var byId={}; (older.fasts||[]).concat(newer.fasts||[]).forEach(function(f){ if(!del[f.id]) byId[f.id]=f; });
  out.fasts=Object.keys(byId).map(function(i){return byId[i];}).sort(function(x,y){return x.start-y.start;});
  var used={}; ((a.flex||{}).used||[]).concat((b.flex||{}).used||[]).forEach(function(d){used[d]=1;});
  out.flex=Object.assign({},n.flex||{}); out.flex.used=Object.keys(used).sort();
  var sa=[a.startedAt,b.startedAt].filter(Boolean); out.startedAt=sa.length?Math.min.apply(null,sa):null;
  var lp=[a.place,b.place].filter(function(x){ return x&&x.key==='here'&&x.lat!=null; })[0]; /* keep this device's own coordinates */
  if(out.place&&out.place.key==='here'&&out.place.lat==null) out.place=lp||{key:'zone'};   /* no coordinates here: the phone's own time zone */
  var os={}; (a.off||[]).concat(b.off||[]).forEach(function(o){ var x=os[o.id]; if(!x||(o.endedAt&&!x.endedAt)) os[o.id]=o; }); out.off=Object.keys(os).map(function(i){return os[i];}).sort(function(x,y){return x.start-y.start;});
  out.unwell=Math.max(a.unwell||0,b.unwell||0)||null;
  var un={}; [a.unlocked||{},b.unlocked||{}].forEach(function(u){ for(var x in u) un[x]=un[x]?Math.min(un[x],u[x]):u[x]; }); out.unlocked=un;
  out.mod=Math.max(a.mod||0,b.mod||0);
  return out;
}

/* ---------- session ---------- */
function getAuth(){ try{ return JSON.parse(localStorage.getItem(AK)); }catch(e){ return null; } }
function setAuth(a){ try{ if(a) localStorage.setItem(AK,JSON.stringify(a)); else localStorage.removeItem(AK); }catch(e){} }
/* the Google account's own photo comes with the user record (user_metadata.avatar_url); an email account has none */
function photoOf(u){ var m=(u&&u.user_metadata)||{}; return m.avatar_url||m.picture||''; }
/* a Google account's first name (given_name, or the first word of the full name); an email account has none */
function nameOf(u){ var m=(u&&u.user_metadata)||{}; var n=m.given_name||String(m.full_name||m.name||'').trim().split(/\s+/)[0]; return String(n||'').slice(0,24); }
function toAuth(r){ return {access:r.access_token,refresh:r.refresh_token,exp:Math.floor(Date.now()/1000)+(r.expires_in||3600),email:(r.user&&r.user.email)||'',uid:(r.user&&r.user.id)||'',photo:photoOf(r.user),name:nameOf(r.user)}; }
function call(path,o){ o=o||{}; var c=cfg(), h={apikey:c.key,'Content-Type':'application/json'}; if(o.token) h.Authorization='Bearer '+o.token; else if(/^eyJ/.test(c.key)) h.Authorization='Bearer '+c.key; /* new sb_publishable_ keys are not JWTs: apikey alone */ for(var k in (o.headers||{})) h[k]=o.headers[k];
  return fetch(c.url.replace(/\/$/,'')+path,{method:o.method||'GET',headers:h,body:o.body?JSON.stringify(o.body):undefined}).then(function(r){ return r.text().then(function(t){ var j=null; try{ j=t?JSON.parse(t):null; }catch(e){} if(!r.ok){ var m=(j&&(j.msg||j.error_description||j.message||j.error))||('HTTP '+r.status); var e=new Error(m); e.status=r.status; throw e; } return j; }); }); }
/* The link in the email may open in a different browser than the one that asked for it, with empty storage.
   So the link carries a small copy of the state (settings, current fast, newest fasts) in ?r=, and the app restores it before it decides about onboarding. */
function b64(str){ return btoa(unescape(encodeURIComponent(str))).replace(/\+/g,'-').replace(/\//g,'_').replace(/=+$/,''); }
function unb64(x){ x=x.replace(/-/g,'+').replace(/_/g,'/'); while(x.length%4) x+='='; return decodeURIComponent(escape(atob(x))); }
/* a precise location never leaves the phone: backups and sign-in links carry the place without its coordinates */
function scrub(S){ var c=JSON.parse(JSON.stringify(S)); if(c.place&&c.place.key==='here') c.place={key:'here',lat:null,lon:null}; return c; }
function pack(S){ if(!S||!S.onboarded) return ''; var c=scrub(S); delete c.cloudUid; delete c.del; delete c.avatar; delete c.body; /* weight stays out of the link */ /* a picked photo is far too big for a link */ var f=(c.fasts||[]).slice(); var out='';
  for(;;){ c.fasts=f; out=b64(JSON.stringify(c)); if(out.length<=1800||!f.length) break; f.shift(); } return out.length<=1800?out:''; }
function unpack(x){ try{ var o=JSON.parse(unb64(x)); return o&&o.onboarded?o:null; }catch(e){ return null; } }
function takeCarried(){ var m=/[?&]r=([\w-]+)/.exec(location.search); if(!m) return null; try{ history.replaceState(history.state,'',location.pathname+location.hash); }catch(e){} return unpack(m[1]); }
/* the tab a sign-in started from (?tab=friends): read it once and take only that part off the address, so the rest of the link (r=, join=) is still there for the others */
function takeTab(){ var m=/[?&]tab=(\w+)/.exec(location.search); if(!m) return ''; try{ var q=location.search.replace(/^\?/,'').split('&').filter(function(x){ return x&&!/^tab=/.test(x); }).join('&'); history.replaceState(history.state,'',location.pathname+(q?'?'+q:'')+location.hash); }catch(e){} return m[1]==='friends'?'friends':''; }
function codeOn(){ return !!cfg().code; }
/* where a sign-in comes back to: this page, with the packed state (?r=) and, if the person came from a Friends invite, its code (join=), so neither is lost in another browser; and tab=friends when the sign-in started on the Friends tab (from Me it comes back to Me) */
function landing(state,join,tab){ var r=pack(state), j=/^[2-9A-HJKMNP-Z]{8}$/.test(String(join||'').toUpperCase())?String(join).toUpperCase():'', q=[]; if(r) q.push('r='+r); if(j) q.push('join='+j); if(tab==='friends') q.push('tab=friends'); return location.origin+location.pathname+(q.length?'?'+q.join('&'):''); }
function sendCode(email,state,join,tab){ return call('/auth/v1/otp?redirect_to='+encodeURIComponent(landing(state,join,tab)),{method:'POST',body:{email:email,create_user:true}}); }
function verify(email,code){ return call('/auth/v1/verify',{method:'POST',body:{type:'email',email:email,token:String(code).replace(/\s/g,'')}}).then(function(r){ var a=toAuth(r); setAuth(a); return a; }); }
/* Google (and other providers): Supabase sends the person to the provider, then back here with the tokens in the hash, exactly like the email link */
var provCache=null;
function providerOn(name){ if(!ready()) return Promise.resolve(false); if(!provCache) provCache=call('/auth/v1/settings').catch(function(){ provCache=null; return null; }); return provCache.then(function(st){ return !!(st&&st.external&&st.external[name]); }); }
function oauthUrl(name,state,join,tab){ return cfg().url.replace(/\/$/,'')+'/auth/v1/authorize?provider='+encodeURIComponent(name)+'&redirect_to='+encodeURIComponent(landing(state,join,tab)); }
/* the access token is a JWT whose payload names the person: used only if the network drops right after the redirect, so the tokens in the link are not lost */
function jwtUser(t){ try{ var o=JSON.parse(unb64(String(t).split('.')[1])); return o&&o.sub?{id:o.sub,email:o.email||'',user_metadata:o.user_metadata||{}}:null; }catch(e){ return null; } }
/* returning from a magic link: the tokens arrive in the URL hash */
function fromHash(){
  var h=location.hash.replace(/^#/,''); if(h.indexOf('access_token=')<0&&h.indexOf('error=')<0) return Promise.resolve(null);
  var p={}; h.split('&').forEach(function(x){ var i=x.indexOf('='); if(i>0) p[x.slice(0,i)]=decodeURIComponent(x.slice(i+1).replace(/\+/g,' ')); });
  try{ history.replaceState(history.state,'',location.pathname+location.search); }catch(e){}
  if(p.error||!p.access_token){ var er=new Error(p.error_description||p.error||'link failed'); er.linkError=p.error_code||p.error||'error'; return Promise.reject(er); }
  return call('/auth/v1/user',{token:p.access_token}).catch(function(e){ var u=!e.status&&jwtUser(p.access_token); if(u) return u; throw e; }).then(function(u){ var a=toAuth({access_token:p.access_token,refresh_token:p.refresh_token,expires_in:+p.expires_in||3600,user:u}); setAuth(a); return a; });
}
function token(){
  var a=getAuth(); if(!a) return Promise.reject(new Error('signed out'));
  if(a.exp-60>Date.now()/1000) return Promise.resolve(a.access);
  return call('/auth/v1/token?grant_type=refresh_token',{method:'POST',body:{refresh_token:a.refresh}}).then(function(r){ var n=toAuth(r); n.email=n.email||a.email; n.uid=n.uid||a.uid; if(!r.user){ n.photo=a.photo; n.name=a.name; } setAuth(n); return n.access; }).catch(function(e){ if(e.status===400||e.status===401) setAuth(null); throw e; });
}
/* sessions that started before photos and names were read have none stored yet: ask once */
function profile(){ return token().then(function(t){ return call('/auth/v1/user',{token:t}); }).then(function(u){ var a=getAuth(); if(a){ a.photo=photoOf(u); a.name=nameOf(u); setAuth(a); } return a; }); }
function signOut(){ var a=getAuth(); setAuth(null); if(a&&ready()) call('/auth/v1/logout',{method:'POST',token:a.access}).catch(function(){}); }

/* Is this sign-in still good? A phone that was signed in when the account was deleted somewhere else still holds a token for a person who no longer exists.
   The server says so (401, 403 or 404); then this phone is signed out here. Any other failure (offline, 5xx) says nothing, so it stays signed in. */
function alive(){ var a=getAuth(); if(!a) return Promise.resolve(false);
  return token().then(function(t){ return call('/auth/v1/user',{token:t}); }).then(function(){ return true; }).catch(function(e){ if(e&&(e.status===401||e.status===403||e.status===404)){ setAuth(null); return false; } return getAuth()?true:false; }); }

/* ---------- delete account ----------
   Runs on the server (supabase/functions/delete-account), which checks the person's own token and deletes the account, the backup and the profile picture.
   Only after it says ok is the session dropped here. */
function deleteAccount(){ return token().then(function(t){ return call('/functions/v1/delete-account',{method:'POST',token:t,body:{}}); }).then(function(r){ if(!r||!r.ok) throw new Error('not deleted'); setAuth(null); return true; }); }

/* ---------- backup ---------- */
function pull(){ return token().then(function(t){ return call('/rest/v1/lightly_state?select=data,updated_at',{token:t}); }).then(function(rows){ return rows&&rows[0]||null; }); }
function push(data){ data=scrub(data); var a=getAuth(); return token().then(function(t){ return call('/rest/v1/lightly_state?on_conflict=user_id',{method:'POST',token:t,headers:{Prefer:'resolution=merge-duplicates,return=minimal'},body:{user_id:a.uid,data:data,updated_at:new Date().toISOString()}}); }); }

/* ---------- Friends: calls to the database functions in supabase/friends.sql ----------
   Signed in with the person's own token. The only anonymous call is the invite preview (a friend looking at a link before joining). A failure's message is the
   function's error key ("not_member", "group_cap", ...) and js/friends.js turns it into calm words; no answer at all keeps err.status undefined (offline). */
function rpc(name,args){ return token().then(function(t){ return call('/rest/v1/rpc/'+name,{method:'POST',token:t,body:args||{}}); }); }
/* a read of the person's own rows (Row Level Security shows only theirs), for example 'profiles?select=display_name,avatar' */
function rest(path){ return token().then(function(t){ return call('/rest/v1/'+path,{token:t}); }); }
function rpcAnon(name,args){ return call('/rest/v1/rpc/'+name,{method:'POST',body:args||{}}); }

root.LightlyCloud={landing:landing,rest:rest,rpc:rpc,rpcAnon:rpcAnon,pack:pack,unpack:unpack,takeCarried:takeCarried,takeTab:takeTab,ready:ready,codeOn:codeOn,AK:AK,merge:merge,getAuth:getAuth,sendCode:sendCode,verify:verify,fromHash:fromHash,profile:profile,providerOn:providerOn,oauthUrl:oauthUrl,signOut:signOut,deleteAccount:deleteAccount,alive:alive,pull:pull,push:push};
if(typeof module!=='undefined'&&module.exports) module.exports=root.LightlyCloud;
})(typeof self!=='undefined'?self:this);
