#version 300 es
// The Moon wallpaper's picture (MoonWallpaper.kt, MoonRenderer.kt): the close-up's "real moonlight" from
// shaders/orb.frag, the same maps and the same light, with the close-up's night sky drawn behind it, a few stars that
// breathe and, now and then, a falling one. One full-screen pass. Change the light here and in orb.frag together.
// uC and uR place the ball in pixels (y down); uL is the light (orb.dart, paintOrb); uMoon goes from 1 (the Moon) to 0
// (the Sun). Only the near side of the maps is loaded: uCrop is where that slice starts and how many times it fits
// round the ball.
precision highp float;
uniform vec2 uSize;
uniform vec2 uC;
uniform float uR;
uniform vec2 uLib;
uniform float uMoon;
uniform float uTime;
uniform float uGlow;
uniform float uHalo;
uniform vec3 uL;
uniform vec3 uSky0;
uniform vec3 uSky1;
uniform float uStars;
uniform float uDp;
uniform float uDim;
uniform vec4 uShoot;
uniform float uEarth;
uniform vec2 uCrop;
uniform sampler2D uAlb;
uniform sampler2D uRel;
uniform sampler2D uSun;
out vec4 fragColor;

float h(vec3 p){p=fract(p*.3183099+.1);p*=17.;return fract(p.x*p.y*p.z*(p.x+p.y+p.z));}
float n3(vec3 x){vec3 i=floor(x),f=fract(x);f=f*f*(3.-2.*f);
 return mix(mix(mix(h(i),h(i+vec3(1,0,0)),f.x),mix(h(i+vec3(0,1,0)),h(i+vec3(1,1,0)),f.x),f.y),
  mix(mix(h(i+vec3(0,0,1)),h(i+vec3(1,0,1)),f.x),mix(h(i+vec3(0,1,1)),h(i+vec3(1,1,1)),f.x),f.y),f.z);}
float fbm(vec3 p){float a=.5,s=0.;for(int i=0;i<4;i++){s+=a*n3(p);p=p*2.03+vec3(1.7,9.2,3.1);a*=.5;}return s;}
float h2(vec2 p){p=fract(p*vec2(123.34,456.21));p+=dot(p,p+45.32);return fract(p.x*p.y);}

void main(){
 // y counts down from the top, as everywhere else in the app
 vec2 fc=vec2(gl_FragCoord.x,uSize.y-gl_FragCoord.y);
 vec2 q=vec2(fc.x-uC.x,uC.y-fc.y)/uR;float r=length(q);float px=1./uR;
 float edge=1.-smoothstep(1.-px*1.5,1.,r);
 float fall=exp(-max(r-1.,0.)*5.2)*smoothstep(1.43,1.02,r);
 vec3 gc=mix(vec3(1.,.55,.13),vec3(.86,.90,1.),uMoon);float ga=mix(uGlow*.5,uHalo*.42,uMoon)*fall*(1.-edge);
 vec3 orb=gc*ga;float oa=ga;
 if(edge>0.){
  float z=sqrt(max(1.-r*r,0.));vec3 o=vec3(q,z);float mm=uMoon;
  float lon=atan(o.x,o.z)+uLib.x,lat=asin(clamp(o.y,-1.,1.))+uLib.y;
  vec2 st=vec2((lon/6.2831853+.5-uCrop.x)*uCrop.y,clamp(lat/3.14159265+.5,0.,1.));
  vec3 c=texture(uAlb,st).rgb;vec2 g=texture(uRel,st).rg-.5;float sb=texture(uSun,st).r;
  vec3 E=normalize(vec3(o.z,0.,-o.x)+vec3(0.,0.,.0001));vec3 N=cross(o,E);
  vec3 np=normalize(o-1.6*(g.x*E+g.y*N));
  // one thing more than orb.frag: a slope never tips past the horizon. The lock screen shows the rim this large, and a
  // full Moon had black specks along it, where a crater wall near the pole faced away
  if(np.z<.06)np=normalize(np+vec3(0.,0.,.06-np.z));
  // real moonlight: the Moon's dust sends light back the way it came, so a full moon is evenly bright to its rim
  float m0=dot(o,uL),mu=clamp(dot(np,uL),0.,1.),v1=clamp(np.z,0.,1.);
  float day=.25*mu+.75*min(2.*mu/(mu+v1+.0001),1.6);
  vec3 moon=c*pow(day,.72)*smoothstep(-.02,.07,m0)*1.1*vec3(1.,.985,.955)*(1.-.1*pow(1.-z,2.5));
  // the Sun has no phase: as much of the ball as is sun is lit all over
  float lit=mix(1.,smoothstep(-.02,.12,m0),mm);
  vec3 sun=vec3(0.);
  if(mm<.999){
   // a fine grain, fixed to the surface, stands in for what the map cannot hold at this size
   float fine=smoothstep(.004,.0014,px);
   if(fine>0.)sb=clamp(sb+fine*.16*(fbm(o*64.)-.47),0.,1.);
   vec3 sn=sb<.5?mix(vec3(.93,.40,.04),vec3(1.,.74,.28),sb*2.):mix(vec3(1.,.74,.28),vec3(1.,.97,.84),sb*2.-1.);
   float lb=pow(z,.45);sun=sn*(.64+.36*lb)+vec3(.10,.02,0.)*(1.-lb);
  }
  vec3 ball=mix(sun,moon,mm);
  // the part the light has not reached: the map in faint night blue, a little more toward the rim
  vec3 un=mix(vec3(.9),c*vec3(.62,.72,1.),mm);
  float ua=(.11*(.6+.4*mm)+pow(1.-z,3.)*.3)*uEarth;
  vec3 col=mix(un,ball,lit);float a=mix(ua,1.,lit)*edge;
  orb=clamp(col,0.,1.)*a+gc*ga*(1.-a);oa=a+ga*(1.-a);
 }
 vec3 sky=mix(uSky0,uSky1,fc.y/uSize.y);
 float sl=0.;
 if(uStars>0.){
  // one star at most in each 46 dp square, most squares empty
  vec2 p=fc/uDp/46.;vec2 id=floor(p),f=fract(p);
  float a1=h2(id),a2=h2(id+17.3),a3=h2(id+41.7),a4=h2(id+73.1);
  if(a1<.40){
   vec2 sp=vec2(.16+.68*a2,.16+.68*a3);float rad=(.50+1.05*a4*a4)/46.;
   float d=length(f-sp);
   float tw=.74+.26*sin(uTime*(.5+1.6*a2)+a3*6.2831853);
   sl=(.26+.62*a4)*smoothstep(rad,rad*.3,d)*tw;
  }
  // a falling star: a short line that fades behind its head (uShoot: the head, its direction, how far through)
  if(uShoot.w>0.){
   vec2 dir=vec2(cos(uShoot.z),sin(uShoot.z));vec2 rel=(fc-uShoot.xy)/uDp;
   float along=-dot(rel,dir),perp=abs(dot(rel,vec2(-dir.y,dir.x)));
   if(along>0.&&along<96.)sl+=(1.-along/96.)*exp(-perp*perp/1.1)*sin(3.14159265*uShoot.w)*.9;
  }
  sl*=uStars*smoothstep(1.,1.03,r);
 }
 vec3 col=((sky+vec3(sl))*(1.-oa)+orb)*uDim;
 // the dark sky has few steps of blue to go through: a grain of half a step keeps it from showing as bands
 col+=(h2(fc+.37)-.5)/255.;
 fragColor=vec4(col,1.);
}
