// The moon and the sun on Today: the web app's draw shader (js/sphere.js, FS), with the real Moon for its surface and,
// for the close-up, real moonlight. The surface comes from NASA's map (tool/bake_moon.py) as two pictures:
// uAlb (colour) and uRel (slopes: red toward east, green toward north, .5 is flat). Row 0 of both is the south pole.
// uK goes from 0 (Today's look: the light fills as a wedge from 12 o'clock) to 1 (the close-up: the light is a real phase,
// coming from uL, and every slope near its edge is lit or in shade).
// uSk is 1 when the sun's surface is the real Sun, from NASA's whole-Sun map (tool/bake_sun.py) in uSun, and 0 when that
// picture could not be read: the sun is then drawn here, from nothing. uSun is grey, the Sun's brightness; its gold is
// given here.
// uInk is 1 for 轻伴's 节后轻断季 on Today (Tengbo picked "甲 水墨宣纸", 2026-12-11): the same real surfaces, but the sun
// is a 金乌 disc in gold and ochre (藤黄 and 赭石; 0.232.0, it was 朱砂 red until testers read it as a 血月) and the moon an
// ink wash, pale with grey seas, on paper. The ink goes out with uK, so in the
// close-up the painting turns into the real Moon or Sun as it grows, and back on the way down (0.214.0).
#version 460 core
#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 uRes;
uniform vec2 uOrg;
uniform vec2 uTilt;
uniform vec2 uLib;
uniform float uP;
uniform float uW;
uniform float uMoon;
uniform float uTime;
uniform float uNight;
uniform float uAlpha;
uniform float uGlow;
uniform float uHalo;
uniform float uSw;
uniform float uK;
uniform vec3 uL;
uniform float uSk;
uniform float uInk;
uniform float uSoft;
uniform sampler2D uAlb;
uniform sampler2D uRel;
uniform sampler2D uSun;

out vec4 fragColor;

float h(vec3 p){p=fract(p*.3183099+.1);p*=17.;return fract(p.x*p.y*p.z*(p.x+p.y+p.z));}
float n3(vec3 x){vec3 i=floor(x),f=fract(x);f=f*f*(3.-2.*f);
 return mix(mix(mix(h(i),h(i+vec3(1,0,0)),f.x),mix(h(i+vec3(0,1,0)),h(i+vec3(1,1,0)),f.x),f.y),
  mix(mix(h(i+vec3(0,0,1)),h(i+vec3(1,0,1)),f.x),mix(h(i+vec3(0,1,1)),h(i+vec3(1,1,1)),f.x),f.y),f.z);}
float fbm(vec3 p){float a=.5,s=0.;for(int i=0;i<4;i++){s+=a*n3(p);p=p*2.03+vec3(1.7,9.2,3.1);a*=.5;}return s;}
mat3 rY(float a){float c=cos(a),s=sin(a);return mat3(c,0.,-s,0.,1.,0.,s,0.,c);}
mat3 rX(float a){float c=cos(a),s=sin(a);return mat3(1.,0.,0.,0.,c,s,0.,-s,c);}

void main(){
 vec2 fc=FlutterFragCoord().xy-uOrg;
 // the web's gl_FragCoord counts up from the bottom; Flutter's from the top
 vec2 uv=vec2(fc.x/uRes.x*2.-1.,1.-fc.y/uRes.y*2.);
 float R=84./118.;vec2 q=uv/R;float r=length(q);float px=2./(uRes.x*R);
 float edge=1.-smoothstep(1.-px*1.5,1.,r);
 float fall=exp(-max(r-1.,0.)*mix(5.2,3.4,uSoft*(1.-uK)))*smoothstep(1.43,1.02,r);
 // the wedge of light, from 12 o'clock to where the fast has come
 float ca=fract(1.-atan(uv.x,uv.y)/6.2831853);float ax=uW>0.?ca:1.-ca;float lit=clamp((uP*1.07-ax)/.07,0.,1.);lit=lit*lit*(3.-2.*lit);
 // With uSoft (轻伴's Today, 0.287.0: "这个月亮上有个fades 很漂亮的fades") the light falls off over a wide stretch where the
 // fast is now, wider toward the rim. Its start at 12 o'clock stays a line (Tengbo saw it faded: "还是把12点那条直线加上去吧
 // 不然看着太奇怪了"), but a line with a body: a fine soft edge, the lit side a little brighter along it and the dark side in
 // its shadow ("最好也能带一些影子和光影 现在的一条直线还是太奇怪了"). Outside the ball a halo stands all round, as in the
 // draft, stronger on the lit side (gl).
 float sf=uSoft*(1.-uK),gl=lit,sh0=0.,hl0=0.;
 if(sf>0.){
  float full=smoothstep(.93,1.,uP),born=smoothstep(0.,.05,uP);
  // d1: the distance to the light's edge; d0: to the line at 12 o'clock, positive on the lit side
  float w1=.02+.43*r,d1=r*sin(clamp((uP-ax)*6.2831853,-1.5708,1.5708));
  // (the line's own fade is on its lit side; clockwise of 12 the light's edge has already left the ball dark)
  float a12=(ax<.5?ax:ax-1.)*6.2831853,d0=r*sin(clamp(a12,-1.5708,1.5708)),w0=.004+.02*r;
  lit=mix(lit,mix(smoothstep(-w1,w1,d1)*(ax<.5?smoothstep(-w0,w0,d0):1.)*born,1.,full),sf);
  float on=sf*born*(1.-full)*smoothstep(.0,.08,uP);
  sh0=ax<.5?0.:on*exp(d0/.06);
  hl0=ax<.5?on*exp(-d0/.03):0.;
  // outside it: the distance to the lit sector's nearer edge (its middle line lies at half the fast)
  float ph=(fract(ax-uP*.5+.5)-.5)*6.2831853,dl=uP*3.14159265-abs(ph);
  float w=mix(.05+.22*r,.06+.40*r,.5+.5*sin(ph));
  gl=mix(gl,mix(smoothstep(-w,w,sign(dl)*r*sin(min(abs(dl),1.5708)))*born,1.,full),sf);
 }
 // against the close-up's dark the sun's glow is a deeper orange: Today's pale gold would turn to khaki over night blue
 vec3 gc=mix(mix(vec3(1.,.74,.30),vec3(1.,.55,.13),uK),vec3(.86,.90,1.),uMoon);float ga=mix(mix(uGlow,max(uGlow,.5),sf)*.5,mix(uHalo,max(uHalo,.8),sf)*.42,uMoon)*fall*(1.-edge)*mix(1.,(.5+.7*gl)*mix(1.4,1.,smoothstep(.9,1.,uP)),sf);
 float ink=uInk*(1.-uK);
 // on paper the glow is faint: a warm gold breath round the sun, a soft cream halo round the moon
 gc=mix(gc,mix(vec3(.96,.74,.30),vec3(.96,.92,.86),uMoon),ink);ga*=1.-.45*ink;
 if(edge<=0.){fragColor=vec4(gc*ga,ga);return;}
 float z=sqrt(max(1.-r*r,0.));vec3 n=vec3(q,z);
 float aa=fract(atan(q.x,q.y)/6.2831853+1.);if(uSw<0.)aa=1.-aa;float ws=clamp(((1.-uMoon)*1.22-aa)/.22,0.,1.);ws=ws*ws*(3.-2.*ws);float mm=uSw==0.?uMoon:1.-ws;
 vec3 L=normalize(vec3(.3,.25,.9));
 mat3 M=rX(uTilt.y)*rY(uTilt.x);vec3 o=M*n,Lo=M*L;
 float lon=atan(o.x,o.z)+uLib.x,lat=asin(clamp(o.y,-1.,1.))+uLib.y;vec2 tc=vec2(lon/6.2831853+.5,lat/3.14159265+.5);
 vec2 st=vec2(fract(tc.x),clamp(tc.y,0.,1.));
 vec3 c=texture(uAlb,st).rgb;vec2 g=texture(uRel,st).rg-.5;float sb=texture(uSun,st).r;
 vec3 E=normalize(vec3(o.z,0.,-o.x)+vec3(0.,0.,.0001));vec3 N=cross(o,E);
 vec3 np=normalize(o-1.6*(g.x*E+g.y*N));
 float l0=dot(o,Lo),lp=dot(np,Lo);
 float base=mix(.42,1.,smoothstep(0.,.6,l0));
 float shade=clamp(base+(lp-l0)*1.2,0.,1.15);
 // the small moon is lifted a little toward white, so its seas don't read as unlit when the wedge of light lies on them
 vec3 moon=mix(c,vec3(1.),.22)*1.08*shade*1.12*vec3(1.,.985,.955);
 moon*=1.-.18*pow(1.-z,2.5);
 if(ink>0.){
  // the ink moon: the map's brightness becomes a wash from grey seas to pale paper, with little of the ball's shading
  float lum=clamp((dot(c,vec3(.3333))-.06)/.5,0.,1.);lum=pow(lum,.8);
  vec3 wash=mix(vec3(.56,.54,.51),vec3(.98,.95,.89),lum)*(.86+.14*clamp(shade,0.,1.));
  moon=mix(moon,wash,ink);
 }
 if(uK>0.){
  // real moonlight. The Moon's dust sends light back the way it came, so a full moon is evenly bright to its rim, not
  // shaded like a ball; toward the edge of the light each slope counts for more
  vec3 Lq=M*uL,V=M*vec3(0.,0.,1.);
  float m0=dot(n,uL),mu=clamp(dot(np,Lq),0.,1.),v1=clamp(dot(np,V),0.,1.);
  float day=.25*mu+.75*min(2.*mu/(mu+v1+.0001),1.6);
  // lifted a little toward the edge of the light, where the close-up looks: true moonlight is dimmest just there, and
  // the screen read as faded
  vec3 real=c*pow(day,.72)*smoothstep(-.02,.07,m0)*1.1*vec3(1.,.985,.955)*(1.-.1*pow(1.-z,2.5));
  // the Sun has no phase: as much of the ball as is sun is lit all over
  moon=mix(moon,real,uK);lit=mix(lit,mix(1.,smoothstep(-.02,.12,m0),mm),uK);
 }
 vec3 sun=vec3(0.);
 if(mm<.999){
  // the sun drawn from nothing flickers a little; the real Sun covers it whole, so the flicker is not worked out under it
  float gr=uSk<1.?fbm(o*4.+vec3(0.,0.,uTime*.04)):.5;
  sun=mix(vec3(1.,.46,.05),vec3(1.,.95,.76),pow(z,.5));sun*=.975+.05*gr;sun=mix(sun,vec3(1.,.99,.9),.16*smoothstep(.55,1.,z));
  // the real Sun: dimmer and redder toward its rim, as the Sun is
  if(uSk>0.){
   // NASA's map has 4096 points round the whole Sun, and the close-up shows it at more than twice that. A fine grain,
   // fixed to the surface, stands in for what the map cannot hold, so the large Sun is not soft. It is too fine for the
   // small sun and is left out there
   float fine=uK*smoothstep(.004,.0014,px);
   if(fine>0.)sb=clamp(sb+fine*.16*(fbm(o*64.)-.47),0.,1.);
   vec3 sn=sb<.5?mix(vec3(.93,.40,.04),vec3(1.,.74,.28),sb*2.):mix(vec3(1.,.74,.28),vec3(1.,.97,.84),sb*2.-1.);
   float lb=pow(z,.45);sun=mix(sun,sn*(.64+.36*lb)+vec3(.10,.02,0.)*(1.-lb),uSk);
  }
  if(ink>0.){
   // the 金乌 sun: the Sun's own grain, from deep ochre to a bright gold. Never a red disc again: with a part of it
   // in shadow it read as a 血月, "不合理还有不吉利" (Tengbo's testers, 2026-12-12; he picked "甲 金乌")
   float sbb=mix(.5+.1*gr,sb,uSk);
   vec3 zs=mix(vec3(.78,.50,.12),vec3(.99,.82,.40),sbb)*(.88+.12*pow(z,.45));
   sun=mix(sun,zs,ink);
  }
 }
 vec3 ball=mix(sun,moon,mm);
 vec3 un=mix(mix(vec3(.30,.31,.33),c*vec3(.42,.5,.7),mm),mix(vec3(.9),c*vec3(.62,.72,1.),mm),uNight);
 float ua=mix(.07,.11,uNight)*(.6+.4*mm)+pow(1.-z,3.)*mix(.2,.3,uNight);
 // on paper the unlit part is a thin wash of the ink (cream ink at night), as a brush would leave it
 un=mix(un,mix(vec3(.165,.133,.11),vec3(.95,.92,.86),uNight),ink);ua=mix(ua,mix(.09,.12,uNight)+pow(1.-z,3.)*.12,ink);
 ball*=1.+.1*hl0;
 vec3 col=mix(un,ball,lit);float a=mix(ua,1.,lit)*edge*uAlpha;
 // the line's shadow on the dark side: a little ink over whatever is there
 float ks=.5*sh0*edge*uAlpha;col=mix(col,vec3(0.),ks/max(a+ks*(1.-a),.001)*ks);a=a+ks*(1.-a);
 fragColor=vec4(clamp(col,0.,1.)*a+gc*ga*(1.-a),a+ga*(1.-a));
}
