// 轻伴 上线片 · 第一幕「最后一口」。画面只由帧号决定：draw(f)，30 帧/秒。
const W=1080,H=1440,c=document.getElementById('c'),g=c.getContext('2d',{alpha:false,willReadFrequently:false});
const cl=(x,a=0,b=1)=>Math.max(a,Math.min(b,x)),lin=(f,a,b)=>cl((f-a)/(b-a)),mix=(a,b,t)=>a+(b-a)*t;
const io=t=>t*t*(3-2*t),io5=t=>t*t*t*(t*(t*6-15)+10),out=t=>1-(1-t)**3,out5=t=>1-(1-t)**5,inn=t=>t*t*t;
// ---- 时间线（帧）
const T={A:0,B:58,C:92,D:124,wall:146,black:208,line2:228,lay:268};
T.cam=T.lay+58;            // 镜头开始放低
T.sky=T.cam+34;            // 三维镜头结束，天空接手
T.moon=T.sky+30; T.fill=T.moon+24; T.full=T.fill+66; T.dawn=T.full+12; T.logo=T.dawn+14; T.name=T.logo+26; T.end=T.name+66;
window.T=T;
const FOODS=['strawberry','donut','tart','sesame','melon','bao','tanghulu','egg','orange','nigiri','sausage','cookie'];
const img={},need=[];const L=(k,u)=>need.push(new Promise(r=>{const i=new Image;i.onload=()=>{img[k]=i;r()};i.onerror=()=>{r()};i.src=u}));
const p3=n=>String(n).padStart(3,'0');
for(const s of ['bao','tart','orange','strawberry']){L(s+0,`render/${s}_000.png`)}
for(const s of ['sesame','tanghulu','melon','nigiri','donut','cookie','egg','sausage'])L(s+'t',`render/tiles/${s}.png`);
for(let n=20;n<=57;n++)L('bao'+n,n==36?'render/bao_036.png':`render/m/bao_${p3(n)}.png`);
for(const s of ['tart','orange'])for(let n=1;n<=12;n++)L(s+n,`render/m/${s}_${p3(n)}.png`);
for(let n=0;n<=68;n++){if(n>25&&n<34)continue;L('lay'+n,n<25?`render/m/lay_${p3(n)}.png`:`render/lay_${p3(n)}.png`)}
L('moon','assets/moon.png');let LOGO;need.push(fetch('assets/logo.json').then(r=>r.json()).then(j=>LOGO=j));
need.push(document.fonts.load('900 40px Sans','最后一口'),document.fonts.load('500 40px Sans','最后一口'),document.fonts.load('600 40px Num','0123'));
// ---- 字：一个字一个字到，带真实的运动模糊
function layout(line,size,ls){let x=0;const o=[];for(const [s,w] of line)for(const ch of s){g.font=`${w} ${size}px Sans`;const a=g.measureText(ch).width;o.push([ch,w,x,a]);x+=a+ls}
  const last=o[o.length-1][0];const hang='。，'.includes(last)?size*.32:0;return[o,x-ls-hang]}
function text(f,lines,{y,size=150,lh=1.22,col='#F4F1EA',at,gone=1e9,st=2.2,ls=0,dim}){
  let k=0;g.textBaseline='alphabetic';g.textAlign='left';
  const goneT=lin(f,gone,gone+7);if(goneT>=1)return;
  lines.forEach((line,li)=>{const[o,w]=layout(line,size,ls);const x0=(W-w)/2,y0=y+li*size*lh;const t0=line.t0??at+k*st;let kk=0;
    for(const[ch,wt,x]of o){const a=t0+kk*st;kk++;k++;if(f<a)continue;
      const pos=q=>(1-out5(lin(q,a,a+13)))*size*.62-inn(lin(q,gone,gone+7))*size*.5;
      const al=lin(f,a,a+5)*(1-goneT)*(line.dim??1);const v=Math.abs(pos(f)-pos(f-.6));const n=Math.max(1,Math.min(26,Math.ceil(v/1.5)));
      g.font=`${wt} ${size}px Sans`;g.fillStyle=col;
      for(let i=0;i<n;i++){g.globalAlpha=al*(n>1?1.5/n:1);g.fillText(ch,x0+x,y0+pos(f-.6*i/n))}}});g.globalAlpha=1}
// ---- 时钟：里程表式翻动
const M=h=>{const[a,b]=h.split(':');return a*60+ +b};
function mins(f){const s=(a,b,m0,m1)=>mix(m0,m1,out(lin(f,a,b)));
  if(f<T.B)return M('21:40');if(f<T.C)return s(T.B,T.B+9,M('21:40'),M('21:52'));if(f<T.D)return s(T.C,T.C+9,M('21:52'),M('22:08'));
  if(f<T.wall)return s(T.D,T.D+9,M('22:08'),M('22:19'));return mix(M('22:19'),M('23:41'),io(lin(f,T.wall+4,T.black-4)))}
function clock(f,al=1,pill=1){const m=mins(f),m1=mins(f-1),v=Math.abs(m-m1);const S=46,cy=128,w=196,h=78;
  if(pill){g.globalAlpha=al*pill;g.fillStyle='#0B0A09';g.beginPath();g.roundRect(W/2-w/2,cy-h/2,w,h,h/2);g.fill()}
  g.save();g.beginPath();g.rect(W/2-w/2,cy-h/2+8,w,h-16);g.clip();g.font=`600 ${S}px Num`;g.textAlign='center';g.textBaseline='alphabetic';g.fillStyle='#FBF8F1';
  const dw=27.5,xs=[-2.02,-1.02,1.02,2.02].map(q=>W/2+q*dw);const roll=x=>{const i=Math.floor(x+1e-6),fr=x-i;return i+io(lin(fr,.55,1))};
  const D=[(m/600),(m/60)%10,(m%60)/10,m%10];const hh=Math.floor(m/60);
  const pos=[Math.floor(hh/10),0,0,0];pos[3]=roll(m);pos[2]=Math.floor((m%60)/10)+(m%10>9?io(m%10-9):0);pos[1]=(hh%10)+(m%60>59?io(m%60-59):0);
  const per=[10,10,6,10];
  xs.forEach((x,i)=>{const p=pos[i],b=Math.floor(p),fr=p-b;const sm=i==3?cl(Math.ceil(v*2),1,5):1;
    for(let s=0;s<sm;s++){const off=(s/sm-.5)*Math.min(1.4,v)*S*(sm>1);for(const d of[0,1]){if(d&&fr<.001)continue;g.globalAlpha=al/sm*(sm>1?1.3:1);
      g.fillText((b+d)%per[i],x,cy+16+(d-fr)*S*1.15+off)}}});
  g.globalAlpha=al;g.fillText(':',W/2,cy+13);g.restore();g.globalAlpha=1}
const full=(im,s=1,cx=.5,cy=.56)=>{if(!im)return;const w=W*s,h=H*s;g.drawImage(im,(W-w)*cx,(H-h)*cy,w,h)};
g.imageSmoothingQuality='high';
// ---- 四口
const LN={
 A:[[['最后一口。',900]]],
 B:[[['这个真是',500]],[['最后一口。',900]]],
 C:[[['吃完这个',500]],[['就不吃了。',900]]],
 D:[[['……',500],['就一颗。',900]]]};
function beat(k,food,f,len,size,y,col,grab){const t=f-T[k];const s=1+.05*(t/len);let n=0;
  if(k=='A'){n=Math.round(t);n=n<20?0:Math.min(57,n)}else if(grab!=null)n=cl(Math.round(t-grab),0,12);
  full(img[food+n]||img[food+0],s);text(f,LN[k],{at:T[k]+(k=='A'?5:1),st:k=='A'?3:1.5,y,size,col})}
// ---- 一墙的「最后一口」
const TX=[['最后一口。'],['再来一口。'],['就一口。'],['真的最后一口。'],['尝一下。'],['最后一口。'],['不能浪费。'],['最后，最后一口。']];
const INK={strawberry:'#1D2A1A',nigiri:'#2A2520',sausage:'#4A2A16',tanghulu:'#5A1E1A',donut:'#4A1C1A',sesame:'#4A2B08'};
let tiles={};function tile(i,j){const n=(((i*5+j*3)%12)+12)%12,fd=FOODS[n],tx=(i==0&&j==0)?null:TX[(((i*3+j*5)%8)+8)%8][0];const key=n+'|'+tx;
  if(tiles[key])return tiles[key];const z=(i==0&&j==0)?1:.5;const o=document.createElement('canvas');o.width=W*z;o.height=H*z;const q=o.getContext('2d');q.imageSmoothingQuality='high';
  const im=img[fd+0]||img[fd+'t'];if(im)q.drawImage(im,0,0,o.width,o.height);
  if(tx){const s=(tx.length>6?112:150)*z;q.font=`900 ${s}px Sans`;q.textAlign='center';q.fillStyle=INK[fd]||'#FFF6E8';q.fillText(tx,W*z/2+s*.16,372*z)}
  return tiles[key]=o}
const rnd=(i,j)=>{const s=Math.sin(i*127.1+j*311.7+3)*43758.5453;return s-Math.floor(s)};
function wall(f){const t=lin(f,T.wall,T.black-9),z=Math.exp(-Math.log(6.4)*io5(t)*.93-Math.log(6.4)*.07*t),cx=.0+.55*io(t),cy=-.25*io(t);
  g.fillStyle='#0B0A09';g.fillRect(0,0,W,H);const R=Math.ceil(.5/z+1.6);
  for(let j=-R;j<=R;j++)for(let i=-R;i<=R;i++){const w=W*z,h=H*z,x=W/2+(i-.5-cx)*w,y=H/2+(j-.5-cy)*h;if(x>W||y>H||x+w<0||y+h<0)continue;
    const off=lin(f,T.black-11+rnd(i,j)*8,T.black-9+rnd(i,j)*8);if(off>=1)continue;g.globalAlpha=wallA*(1-off);
    if(i==0&&j==0){g.drawImage(tile(0,0),x,y,w+.6,h+.6)}else g.drawImage(tile(i,j),x,y,w+.6,h+.6)}g.globalAlpha=1}
let wallA=1;const acc=document.createElement('canvas');acc.width=W;acc.height=H;const ag=acc.getContext('2d',{alpha:false});
function blurred(fn,f,n,sh=.6){if(n<2){fn(f);return}for(let i=0;i<n;i++){fn(f-sh*(i/n));ag.globalAlpha=1/(i+1);ag.drawImage(c,0,0)}g.globalAlpha=1;g.drawImage(acc,0,0)}
// ---- 天
const hex=h=>[1,3,5].map(i=>parseInt(h.slice(i,i+2),16)/255),tl=x=>x<=.04045?x/12.92:((x+.055)/1.055)**2.4,fl=x=>x<=.0031308?12.92*x:1.055*x**(1/2.4)-.055;
const lab=h=>{const[r,G,b]=hex(h).map(tl);const l=Math.cbrt(.4122214708*r+.5363325363*G+.0514459929*b),m=Math.cbrt(.2119034982*r+.6806995451*G+.1073969566*b),s=Math.cbrt(.0883024619*r+.2817188376*G+.6299787005*b);
  return[.2104542553*l+.793617785*m-.0040720468*s,1.9779984951*l-2.428592205*m+.4505937099*s,.0259040371*l+.7827717662*m-.808675766*s]};
const rgb=([L,a,b],al=1)=>{const l=(L+.3963377774*a+.2158037573*b)**3,m=(L-.1055613458*a-.0638541728*b)**3,s=(L-.0894841775*a-1.291485548*b)**3;
  const v=[4.0767416621*l-3.3077115913*m+.2309699292*s,-1.2684380046*l+2.6097574011*m-.3413193965*s,-.0041960863*l-.7034186147*m+1.707614701*s].map(x=>Math.round(255*cl(fl(cl(x)))));return`rgba(${v},${al})`};
const SK=[ // 时刻, 天顶, 中段, 地平线, 水近, 水远
 [()=>T.cam,'#0B0F24','#3A2A45','#F08A3C','#2A170E','#7A4524'],
 [()=>T.sky+14,'#0B112B','#33305A','#E77B48','#1A1420','#6A3B34'],
 [()=>T.sky+40,'#080D24','#1B2450','#7C5470','#0B1024','#2B2C52'],
 [()=>T.moon+30,'#060A1D','#0E1740','#26376F','#070C20','#16234E'],
 [()=>T.full,'#0A1433','#16285A','#2F4F8C','#0B1736','#1F3A70'],
 [()=>T.logo,'#366d9c','#366d9c','#366d9c','#366d9c','#366d9c']];
const SKL=SK.map(r=>[r[0],...r.slice(1).map(lab)]);
function pal(f){let i=0;while(i<SKL.length-2&&f>SKL[i+1][0]())i++;const a=SKL[i],b=SKL[i+1],t=io(lin(f,a[0](),b[0]()));return[1,2,3,4,5].map(k=>a[k].map((v,q)=>mix(v,b[k][q],t)))}
const hz=f=>mix(684,1130,io5(lin(f,T.sky+22,T.fill+22)));             // 地平线：镜头慢慢抬头
function skyOnly(f,h){const p=pal(f);const q=g.createLinearGradient(0,h-1000,0,h);for(let i=0;i<=12;i++){const t=i/12;const col=t<.55?p[0].map((v,k)=>mix(v,p[1][k],io(t/.55))):p[1].map((v,k)=>mix(v,p[2][k],((t-.55)/.45)**1.5));q.addColorStop(t,rgb(col))}
  g.fillStyle=q;g.fillRect(0,0,W,h+1);return p}
const ST=[];{let s=7;const r=()=>(s=(s*16807)%2147483647)/2147483647;for(let i=0;i<330;i++)ST.push([r()*W,r()*1500,.5+r()**5*1.9,.25+r()*.75,r()*6.28,.05+r()*.12,r()])}
function stars(f,h){const a=lin(f,T.sky+16,T.moon+26)*(1-io(lin(f,T.full-6,T.logo-4)));if(a<=0)return;for(const[x,y0,r,b,ph,sp,k]of ST){const y=y0-420+(h-684)*.92;if(y<-5||y>h-14)continue;
  const tw=.72+.28*Math.sin(ph+f*sp);g.globalAlpha=a*Math.min(1,b*1.35)*tw*lin(h-y,10,240);g.fillStyle=k>.85?'#FFD9B0':k<.2?'#BFD2FF':'#FFFFFF';g.beginPath();g.arc(x,y,r,0,7);g.fill()}g.globalAlpha=1}
const glow=(x,y,r,stops,al=1)=>{g.globalAlpha=al;const q=g.createRadialGradient(x,y,0,x,y,r);for(const[s,k]of stops)q.addColorStop(s,k);g.fillStyle=q;g.fillRect(x-r,y-r,2*r,2*r);g.globalAlpha=1};
function sun(f,h){const y=h-66+io(lin(f,T.cam+16,T.moon-2))*250,R=150;const a=1-lin(f,T.sky+24,T.moon+14);
  g.save();g.beginPath();g.rect(0,0,W,h);g.clip();g.globalCompositeOperation='screen';glow(540,Math.min(y,h+40),900,[[0,'rgba(255,150,70,.75)'],[.25,'rgba(240,110,60,.36)'],[1,'rgba(200,70,60,0)']],a);
  g.globalCompositeOperation='source-over';const q=g.createLinearGradient(0,y-R,0,y+R);q.addColorStop(0,'#FFE7B0');q.addColorStop(.5,'#FFB85C');q.addColorStop(1,'#F4743A');g.fillStyle=q;g.beginPath();g.arc(540,y,R,0,7);g.fill();g.restore();return y}
function water(f,h,p){const q=g.createLinearGradient(0,h,0,h+760);q.addColorStop(0,rgb(p[4]));q.addColorStop(.35,rgb(p[4].map((v,k)=>mix(v,p[3][k],.65))));q.addColorStop(1,rgb(p[3]));g.fillStyle=q;g.fillRect(0,h,W,H-h+2)}
const WV=[];{let s=99;const r=()=>(s=(s*16807)%2147483647)/2147483647;for(let i=0;i<150;i++)WV.push([r(),r(),r(),r(),r()])}
function shimmer(f,h,col,al,spread){if(al<=0)return;g.save();g.beginPath();g.rect(0,h+1,W,H-h);g.clip();g.globalCompositeOperation='screen';g.fillStyle=col;
  for(const[u,v,w,ph,s]of WV){const d=u**1.7,y=h+3+d*(H-h);const wd=(18+w*90)*(.35+d*1.5)*(1+.25*Math.sin(f*.07+ph*9)),x=540+(v-.5)*2*spread*(.45+d*1.1)+Math.sin(f*.05*(1+s)+ph*7)*10*(1+d*2);
    g.globalAlpha=al*(.25+.75*Math.max(0,Math.sin(f*.11*(1+s*.6)+ph*20)))*(1-d*.9)*(1-Math.abs(v-.5)*1.2);g.beginPath();g.ellipse(x,y,wd,1.2+d*5,0,0,7);g.fill()}g.restore();g.globalAlpha=1}
const mo=document.createElement('canvas');mo.width=mo.height=920;const mg=mo.getContext('2d');
const MY=f=>mix(1130+330,800,out(lin(f,T.moon-6,T.fill+22))),MR=250;
function moon(f,h){const y=MY(f);if(f<T.moon-6)return;const k=mix(.10,1,io(lin(f,T.fill,T.full))),fl=lin(f,T.dawn-2,T.logo);
  g.save();g.beginPath();g.rect(0,0,W,h);g.clip();
  g.globalCompositeOperation='screen';glow(540,y,MR*2.7,[[0,'rgba(150,175,240,.0)'],[.33,'rgba(150,175,240,.0)'],[.365,'rgba(170,192,250,.55)'],[.5,'rgba(110,140,225,.20)'],[1,'rgba(70,100,200,0)']],(.25+.75*k)*(1-fl));g.globalCompositeOperation='source-over';
  g.globalAlpha=1;g.fillStyle='#0D1634';g.beginPath();g.arc(540,y,MR-1,0,7);g.fill();g.globalAlpha=.13;g.drawImage(img.moon,540-MR,y-MR,2*MR,2*MR);g.globalAlpha=1;
  mg.globalCompositeOperation='source-over';mg.clearRect(0,0,920,920);mg.drawImage(img.moon,0,0);
  if(k<.9995){mg.globalCompositeOperation='destination-in';const cg=mg.createConicGradient(-Math.PI/2,460,460),e=.035,s0=1-k;  // 和 App 里一样：从正上方开始，逆时针亮起来
    cg.addColorStop(0,'rgba(0,0,0,'+cl(1-s0/e)+')');cg.addColorStop(cl(s0-e),'rgba(0,0,0,0)');cg.addColorStop(cl(s0+e),'rgba(0,0,0,1)');cg.addColorStop(cl(1-e*.6),'rgba(0,0,0,1)');cg.addColorStop(1,'rgba(0,0,0,'+cl(1-s0/e)+')');mg.fillStyle=cg;mg.fillRect(0,0,920,920)}
  g.drawImage(mo,540-MR,y-MR,2*MR,2*MR);if(fl>0){g.globalAlpha=io(fl);g.fillStyle=LOGO.paper;g.beginPath();g.arc(540,y,MR,0,7);g.fill();g.globalAlpha=1}g.restore();return k}
// ---- 标志：夜空收成一圈蓝，满月就是里面那片白
function blob(cx,cy,rs){g.beginPath();const n=rs.length;for(let i=0;i<=n;i++){const t=2*Math.PI*i/n,r=rs[i%n];g[i?'lineTo':'moveTo'](cx+r*Math.cos(t),cy+r*Math.sin(t))}g.closePath()}
const LG={x:540,y:600,s:.80};
function logo(f){const a=lin(f,T.logo,T.logo+34);g.fillStyle=LOGO.paper;g.fillRect(0,0,W,H);
  const e=io5(a),ei=io5(lin(f,T.logo+2,T.logo+38)),s=LG.s,dx=LG.x-LOGO.oc[0]*s,dy=LG.y-LOGO.oc[1]*s;const ox=LG.x,oy=mix(800,LG.y,e);
  const sh=Math.exp(mix(Math.log(1250),0,1)*0+Math.log(1250/ (300*s))*(1-e));
  g.fillStyle=LOGO.blue;blob(ox,oy,LOGO.outer.map(r=>r*s*sh));g.fill();
  g.fillStyle=LOGO.paper;blob(mix(540,LOGO.ic[0]*s+dx,ei),mix(MY(f),LOGO.ic[1]*s+dy,ei),LOGO.inner.map(r=>mix(MR,r*s,ei)));g.fill()}
const gn=document.createElement('canvas');gn.width=gn.height=512;{const q=gn.getContext('2d'),d=q.createImageData(512,512);let s=5;for(let i=0;i<d.data.length;i+=4){s=(s*48271)%2147483647;const v=s%256;d.data[i]=d.data[i+1]=d.data[i+2]=v;d.data[i+3]=255}q.putImageData(d,0,0)}
function grain(f,a){if(a<=0)return;g.save();g.globalCompositeOperation='overlay';g.globalAlpha=a;const x=-((f*137)%512),y=-((f*211)%512);for(let j=y;j<H;j+=512)for(let i=x;i<W;i+=512)g.drawImage(gn,i,j);g.restore()}
function sky(f,al=1){const h=hz(f);const p=skyOnly(f,h);stars(f,h);if(f<T.moon+14)sun(f,h);const k=moon(f,h);water(f,h,p);
  shimmer(f,h,'#FF9A50',.55*(1-lin(f,T.sky+14,T.moon+10)),190);if(k)shimmer(f,h,'#B9CCFF',.42*k*lin(f,T.moon+6,T.fill+10)*(1-lin(f,T.full,T.logo-6)),210);
  const e=(1-lin(f,T.sky+20,T.moon))*lin(f,T.cam+20,T.sky);if(e>0){const q=g.createLinearGradient(0,0,W,0);q.addColorStop(0,'rgba(255,200,130,.25)');q.addColorStop(.5,'rgba(255,232,190,1)');q.addColorStop(1,'rgba(255,200,130,.25)');g.globalAlpha=e;g.fillStyle=q;g.fillRect(0,h-1.5,W,3);g.globalAlpha=1}}
function lay(f){const n=f-T.lay;let i=Math.round(n);i=i<0?0:i>25&&i<34?25:Math.min(68,i);const held=Math.max(0,f-T.cam);
  const m=n<25?i:f<T.cam?25:Math.min(68,34+Math.ceil(held-1e-6)),mf=Math.min(68,34+held);full(img['lay'+m]||img.lay25);
  if(m>34){const k=io(cl((mf-34)/34)),e=(52+(.6-52)*k)*Math.PI/180,h=H/2-Math.tan(e)*85/36*H;if(h>0){g.save();g.beginPath();g.rect(0,0,W,h);g.clip();skyOnly(f,h);sun(f,h);g.restore();
     const q=g.createLinearGradient(0,h-26,0,h+60);q.addColorStop(0,'rgba(255,170,95,0)');q.addColorStop(.3,'rgba(255,170,95,.55)');q.addColorStop(1,'rgba(255,150,80,0)');g.globalCompositeOperation='screen';g.fillStyle=q;g.fillRect(0,h-26,W,86);g.globalCompositeOperation='source-over'}}}
window.draw=f=>{g.globalAlpha=1;g.globalCompositeOperation='source-over';g.fillStyle='#0B0A09';g.fillRect(0,0,W,H);
  if(f<T.B){beat('A','bao',f,58,168,372,'#F6F1E6');const a=1-lin(f,0,7);if(a>0){g.globalAlpha=a;g.fillStyle='#0B0A09';g.fillRect(0,0,W,H);g.globalAlpha=1}clock(f,lin(f,0,6))}
  else if(f<T.C){beat('B','tart',f,34,138,330,'#FFF0DC',T.C-T.B-12);clock(f)}
  else if(f<T.D){beat('C','orange',f,32,138,330,'#F7F4EC',T.D-T.C-12);clock(f)}
  else if(f<T.wall){beat('D','strawberry',f,22,150,372,'#1D2A1A');clock(f)}
  else if(f<T.black){const sp=lin(f,T.wall,T.black-9);blurred(q=>{wall(Math.max(T.wall,q))},f,sp>.1&&sp<.9?11:3);const a=1-lin(f,T.wall,T.wall+7);if(a>0){g.globalAlpha=a;text(1e6,LN.D,{at:0,y:372-(1-a)*14,size:150,col:`rgba(29,42,26,${a})`,gone:1e9})}clock(f)}
  else if(f<T.lay){clock(f,1-lin(f,T.lay-12,T.lay-4),0);const l1=[['最后一口，',900]],l2=[['吃了',500],['两个小时。',900]];l1.t0=T.black+2;l2.t0=T.line2;l1.dim=mix(1,.55,lin(f,T.line2,T.line2+10));text(f,[l1,l2],{y:690,size:140,lh:1.36,gone:T.lay-9})}
  else if(f<T.sky+10){blurred(lay,f,f>T.cam+20&&f<T.sky-1?7:1);if(f>=T.sky-2){const a=lin(f,T.sky-2,T.sky+10);ag.globalAlpha=1;ag.drawImage(c,0,0);sky(f);g.globalAlpha=1-a;g.drawImage(acc,0,0);g.globalAlpha=1}
    const l1=[['这次，',500]],l2=[['放下筷子。',900]];l1.t0=T.lay+16;l2.t0=T.lay+26;text(f,[l1,l2],{y:318,size:150,gone:T.cam+4})}
  else if(f<T.logo)sky(f);else logo(f);
  if(f>=T.sky-6&&f<T.logo+30){const l1=[['剩下的，',500]],l2=[['交给天空。',900]];l1.t0=T.sky+6;l2.t0=T.sky+18;text(f,[l1,l2],{y:248,size:132,lh:1.26,gone:T.fill+44})}
  if(f>=T.name){text(f,[[['轻伴',900]]],{at:T.name,st:4,y:1056,size:176,ls:14,col:'#15171C'});text(f,[[['跟着天空走的断食',500]]],{at:T.name+14,st:1.1,y:1160,size:50,ls:3,col:'#5B6470'})}
  const gr=f<T.wall?.05:f<T.black?.02:f<T.logo?.055:.055*(1-lin(f,T.logo,T.logo+20));grain(Math.floor(f),gr)};
window.go=()=>window.ready=Promise.all(need).then(()=>{g.imageSmoothingQuality='high';draw(+(location.hash.slice(1)||0));return Object.keys(img).length});
