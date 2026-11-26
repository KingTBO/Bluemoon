// The moon and the sun on Today: a port of the web app's draw shader (js/sphere.js, FS), line for line.
// The moon's surface is baked once by the web app's own bake shader (tool/bake_moon.js) into two pictures:
// uAlb (colour) and uHt (relief). Row 0 of both is the south pole, like the web texture.
#version 460 core
#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 uRes;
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
uniform float uPh;
uniform sampler2D uAlb;
uniform sampler2D uHt;

out vec4 fragColor;

float h(vec3 p){p=fract(p*.3183099+.1);p*=17.;return fract(p.x*p.y*p.z*(p.x+p.y+p.z));}
float n3(vec3 x){vec3 i=floor(x),f=fract(x);f=f*f*(3.-2.*f);
 return mix(mix(mix(h(i),h(i+vec3(1,0,0)),f.x),mix(h(i+vec3(0,1,0)),h(i+vec3(1,1,0)),f.x),f.y),
  mix(mix(h(i+vec3(0,0,1)),h(i+vec3(1,0,1)),f.x),mix(h(i+vec3(0,1,1)),h(i+vec3(1,1,1)),f.x),f.y),f.z);}
float fbm(vec3 p){float a=.5,s=0.;for(int i=0;i<4;i++){s+=a*n3(p);p=p*2.03+vec3(1.7,9.2,3.1);a*=.5;}return s;}
mat3 rY(float a){float c=cos(a),s=sin(a);return mat3(c,0.,-s,0.,1.,0.,s,0.,c);}
mat3 rX(float a){float c=cos(a),s=sin(a);return mat3(1.,0.,0.,0.,c,s,0.,-s,c);}
float ht(vec2 tc){return texture(uHt,vec2(fract(tc.x),clamp(tc.y,0.,1.))).r;}

void main(){
 vec2 fc=FlutterFragCoord().xy;
 // the web's gl_FragCoord counts up from the bottom; Flutter's from the top
 vec2 uv=vec2(fc.x/uRes.x*2.-1.,1.-fc.y/uRes.y*2.);
 float R=84./118.;vec2 q=uv/R;float r=length(q);float px=2./(uRes.x*R);
 float edge=1.-smoothstep(1.-px*1.5,1.,r);
 float fall=exp(-max(r-1.,0.)*5.2)*smoothstep(1.43,1.02,r);
 vec3 gc=mix(vec3(1.,.74,.30),vec3(.86,.90,1.),uMoon);float ga=mix(uGlow*.5,uHalo*.42,uMoon)*fall*(1.-edge);
 if(edge<=0.){fragColor=vec4(gc*ga,ga);return;}
 float z=sqrt(max(1.-r*r,0.));vec3 n=vec3(q,z);
 float aa=fract(atan(q.x,q.y)/6.2831853+1.);if(uSw<0.)aa=1.-aa;float ws=clamp(((1.-uMoon)*1.22-aa)/.22,0.,1.);ws=ws*ws*(3.-2.*ws);float mm=uSw==0.?uMoon:1.-ws;
 vec3 L=normalize(vec3(.3,.25,.9));
 float ca=fract(1.-atan(q.x,q.y)/6.2831853);float ax=uW>0.?ca:1.-ca;float lit=clamp((uP*1.07-ax)/.07,0.,1.);lit=lit*lit*(3.-2.*lit);
 if(uPh>=0.){vec3 Lp=vec3(sin(uPh),0.,-cos(uPh));lit=smoothstep(-.12,.03,dot(n,Lp));}
 mat3 M=rX(uTilt.y)*rY(uTilt.x);vec3 o=M*n,Lo=M*L;
 float lon=atan(o.x,o.z)+uLib.x,lat=asin(clamp(o.y,-1.,1.))+uLib.y;vec2 tc=vec2(lon/6.2831853+.5,lat/3.14159265+.5);
 vec3 c=texture(uAlb,vec2(fract(tc.x),clamp(tc.y,0.,1.))).rgb;float du=1./1024.,dv=1./512.;
 float hE=ht(tc+vec2(du,0.)),hW=ht(tc-vec2(du,0.)),hN=ht(tc+vec2(0.,dv)),hS=ht(tc-vec2(0.,dv));
 float cl=max(cos(lat),.3);vec3 E=normalize(vec3(o.z,0.,-o.x)+vec3(0.,0.,.0001));vec3 N=cross(o,E);
 vec2 g=vec2((hE-hW)/(2.*du*6.2831853*cl),(hN-hS)/(2.*dv*3.14159265));
 vec3 np=normalize(o-.014*(g.x*E+g.y*N));
 float l0=dot(o,Lo),lp=dot(np,Lo);
 float base=mix(.42,1.,smoothstep(0.,.6,l0));
 float shade=clamp(base+(lp-l0)*1.2,0.,1.15);
 vec3 moon=c*shade*1.12*vec3(1.,.985,.955);
 moon*=1.-.18*pow(1.-z,2.5);
 float gr=fbm(o*4.+vec3(0.,0.,uTime*.04));
 vec3 sun=mix(vec3(1.,.46,.05),vec3(1.,.95,.76),pow(z,.5));sun*=.975+.05*gr;sun=mix(sun,vec3(1.,.99,.9),.16*smoothstep(.55,1.,z));
 vec3 ball=mix(sun,moon,mm);
 vec3 un=mix(mix(vec3(.30,.31,.33),c*vec3(.42,.5,.7),mm),mix(vec3(.9),c*vec3(.62,.72,1.),mm),uNight);
 float ua=mix(.07,.11,uNight)*(.6+.4*mm)+pow(1.-z,3.)*mix(.2,.3,uNight);
 vec3 col=mix(un,ball,lit);float a=mix(ua,1.,lit)*edge*uAlpha;
 fragColor=vec4(clamp(col,0.,1.)*a+gc*ga*(1.-a),a+ga*(1.-a));
}
