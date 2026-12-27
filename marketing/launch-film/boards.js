// 分镜静帧。用同一套素材和画法，另加几张只在分镜里出现的画面。
L('sun','assets/sun.png');L('scrN','assets/scr-night.jpg');L('scrD','assets/scr-day.jpg');
const ALL=1e6,Tx=(lines,o)=>{lines.forEach(l=>l.t0=0);text(ALL,lines,{at:0,gone:1e9,...o})};
const N5=s=>[[s,500]],B9=s=>[[s,900]];
const base=c0=>{g.globalAlpha=1;g.globalCompositeOperation='source-over';g.fillStyle=c0;g.fillRect(0,0,W,H)};
function num(s,x,y,size,col,al=1){g.globalAlpha=al;g.font=`600 ${size}px Num`;g.textAlign='center';g.textBaseline='alphabetic';g.fillStyle=col;g.fillText(s,x,y);g.globalAlpha=1}
function phone(im,y=560,w=560){const h=w*852/393,x=(W-w)/2,r=74;g.save();g.shadowColor='rgba(0,0,0,.45)';g.shadowBlur=70;g.shadowOffsetY=30;g.fillStyle='#0A0A0C';g.beginPath();g.roundRect(x-14,y-14,w+28,h+28,r+14);g.fill();g.restore();
  g.save();g.beginPath();g.roundRect(x,y,w,h,r);g.clip();g.drawImage(im,x,y,w,h);g.restore();g.fillStyle='#000';g.beginPath();g.roundRect(W/2-w*.16,y+w*.028,w*.32,w*.094,60);g.fill()}
function disc(im,x,y,r,k=1){if(k<1){g.fillStyle='#0D1634';g.beginPath();g.arc(x,y,r-1,0,7);g.fill();g.globalAlpha=.13;g.drawImage(im,x-r,y-r,2*r,2*r);g.globalAlpha=1}
  mg.globalCompositeOperation='source-over';mg.clearRect(0,0,920,920);mg.drawImage(im,0,0);if(k<1){mg.globalCompositeOperation='destination-in';const s0=1-k,q=mg.createConicGradient(-Math.PI/2,460,460);q.addColorStop(0,'rgba(0,0,0,0)');q.addColorStop(cl(s0-.03),'rgba(0,0,0,0)');q.addColorStop(cl(s0+.03),'#000');q.addColorStop(.98,'#000');q.addColorStop(1,'rgba(0,0,0,.2)');mg.fillStyle=q;mg.fillRect(0,0,920,920)}g.drawImage(mo,x-r,y-r,2*r,2*r)}
function grad(st){const q=g.createLinearGradient(0,0,0,H);st.forEach(([a,c])=>q.addColorStop(a,c));g.fillStyle=q;g.fillRect(0,0,W,H)}
const DAY=[[0,'#5AA2E2'],[.55,'#A6D2F2'],[1,'#DCE8EF']],DAWN=[[0,'#3B5C93'],[.4,'#B98FA0'],[.62,'#F7B27A'],[1,'#F9D9B0']];
const halo=(x,y,r,c)=>glow(x,y,r*2.4,[[0,c+'1)'],[.4,c+'.8)'],[.5,c+'.35)'],[1,c+'0)']],.9);
const stamp=(s,col='#F4F1EA')=>num(s,W/2,142,54,col);
const B={
 a1:()=>draw(35),a2:()=>draw(T.B+24),a3:()=>draw(T.wall+46),a4:()=>draw(T.line2+32),a5:()=>draw(T.lay+50),a6:()=>draw(T.sky+4),a7:()=>draw(T.fill+34),a8:()=>draw(T.end-2),
 a9:()=>{base('#0E1740');grad([[0,'#0A1030'],[1,'#22346C']]);Tx([N5('月亮，'),B9('陪你走一夜。')],{y:250,size:120});phone(img.scrN)},
 a10:()=>{base('#C6402C');grad([[0,'#D2492F'],[1,'#B53623']]);Tx([N5('外卖，'),B9('先歇一歇。')],{y:300,size:140,col:'#FFF0DC'});
   g.save();g.shadowColor='rgba(60,10,0,.35)';g.shadowBlur=60;g.shadowOffsetY=24;g.fillStyle='#FFFaf0';g.beginPath();g.roundRect(150,720,780,470,60);g.fill();g.restore();disc(img.moon,540,850,72,.55);g.fillStyle='#231C17';g.textAlign='center';g.font='800 62px Sans';g.fillText('正在断食',540,1010);g.font='500 38px Sans';g.fillStyle='#7A6A5C';g.fillText('想打开，先在轻伴里结束这次断食',540,1084)},
 a11:()=>{base('#10204A');grad([[0,'#0B1436'],[1,'#29407C']]);const P=[[540,760,130,.8],[270,900,92,.6],[812,930,92,.45],[390,1140,80,.3],[700,1160,80,.68]];g.strokeStyle='rgba(200,215,255,.35)';g.lineWidth=3;g.beginPath();[[1,0],[0,2],[1,3],[3,4],[4,2]].forEach(([a,b])=>{g.moveTo(P[a][0],P[a][1]);g.lineTo(P[b][0],P[b][1])});g.stroke();P.forEach(p=>{halo(p[0],p[1],p[2],'rgba(150,175,245,');disc(img.moon,...p)});Tx([N5('一起放下，'),B9('就有了搭子。')],{y:270,size:126})},
 a12:()=>{base('#15130F');full(img.bao0);const im=img.lay25;Tx([N5('最后一口。'),B9('这次是真的。')],{y:318,size:132});clockAt('21:40')},
 b1:()=>{base('#0B0A09');Tx([N5('看一眼。')],{y:420,size:110});num('15:59',540,850,360,'#F4F1EA')},
 b2:()=>{base('#0B0A09');Tx([N5('再看一眼。')],{y:420,size:110});num('15:58',540,850,360,'#F4F1EA')},
 b3:()=>{base('#0B0A09');let m=957;for(let j=0;j<11;j++)for(let i=0;i<4;i++){const v=m--;num(`${Math.floor(v/60)}:${String(v%60).padStart(2,'0')}`,150+i*260,140+j*130,92,j%3==1&&i==2?'#E8553A':'#F4F1EA',.25+.6*rnd(i,j))}},
 b4:()=>{base('#0B0A09');const a=[['看了',500],['二十次。',900]],b=[['过了',500],['二十分钟。',900]];Tx([a,b],{y:680,size:138,lh:1.36})},
 b5:()=>{base('#C6402C');Tx([N5('盯着看的时间，'),B9('走得最慢。')],{y:680,size:132,col:'#FFF0DC'})},
 b6:()=>{base('#0B0F24');grad([[0,'#070B1E'],[1,'#1B2A5C']]);[['1',150],[':',545],['0',695],['0',925]].forEach(([s,x])=>num(s,x,900,380,'#F4F1EA',.26));halo(350,766,138,'rgba(150,175,245,');disc(img.moon,350,766,138,.55);Tx([N5('所以，把数字'),B9('换成天空。')],{y:280,size:124})},
 b7:()=>{draw(T.fill+34);const p=0;base('#0B1436');grad([[0,'#060A1D'],[1,'#2A447F']]);halo(540,800,270,'rgba(150,175,245,');disc(img.moon,540,800,270,.62);Tx([N5('抬头看看，'),B9('就好。')],{y:260,size:132})},
 b8:()=>{base('#5AA2E2');grad(DAY);halo(540,830,250,'rgba(255,205,110,');disc(img.sun,540,830,250);Tx([N5('再看一眼，'),B9('天亮了。')],{y:270,size:140,col:'#14253A'})},
 c1:()=>{draw(T.sky+2);const o=0;stamp('17:24');Tx([B9('日落，放下筷子。')],{y:300,size:108})},
 c2:()=>{draw(T.moon+22);cover();stamp('19:10');Tx([B9('月亮上班了。')],{y:300,size:118})},
 c3:()=>{base('#0A1030');grad([[0,'#070B1E'],[1,'#1C2B60']]);halo(540,760,250,'rgba(150,175,245,');disc(img.moon,540,760,250,.3);g.fillStyle='#FFFAF0';g.beginPath();g.roundRect(150,1090,780,210,56);g.fill();g.textAlign='center';g.fillStyle='#231C17';g.font='800 54px Sans';g.fillText('正在断食',540,1182);g.font='500 36px Sans';g.fillStyle='#7A6A5C';g.fillText('想打开，先在轻伴里结束这次断食',540,1248);stamp('22:10');Tx([B9('夜宵，先不点。')],{y:300,size:118})},
 c4:()=>{base('#050817');grad([[0,'#04060F'],[1,'#0E1738']]);halo(540,840,250,'rgba(110,135,215,');disc(img.moon,540,840,250,.55);g.fillStyle='rgba(4,6,15,.35)';g.fillRect(0,0,W,H);stamp('02:00','rgba(244,241,234,.7)');Tx([N5('睡着的时候，'),B9('也算数。')],{y:300,size:118,col:'#C9CEDE'})},
 c5:()=>{base('#3B5C93');grad(DAWN);halo(540,1010,230,'rgba(255,190,110,');disc(img.sun,540,1010,230);g.fillStyle='#5B4A5E';const q=g.createLinearGradient(0,1040,0,H);q.addColorStop(0,'#C98A6B');q.addColorStop(1,'#5B4A66');g.fillStyle=q;g.fillRect(0,1040,W,400);shimmer(40,1040,'#FFD9A0',.6,190);stamp('06:52');Tx([B9('太阳来接班。')],{y:300,size:118})},
 c5b:()=>{base('#5AA2E2');grad(DAY);stamp('08:40','#14253A');Tx([B9('还差一点点。')],{y:300,size:124,col:'#14253A'});phone(img.scrD,420)},
 c6:()=>{full(img.sesamet);stamp('09:24','#4A2B08');Tx([B9('圆满。开饭。')],{y:330,size:130,col:'#4A2B08'})},
 c7:()=>draw(T.end-2)};
function cover(){const p=pal(T.moon+22);const h=hz(T.moon+22);g.save();g.beginPath();g.rect(0,0,W,470);g.clip();skyOnly(T.moon+22,h);stars(T.moon+22,h);g.restore()}
function clockAt(s){g.fillStyle='#0B0A09';g.beginPath();g.roundRect(W/2-98,89,196,78,39);g.fill();num(s,W/2,144,46,'#FBF8F1')}
window.B=B;
