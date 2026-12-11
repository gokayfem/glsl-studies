#version 300 es
// Hash adapted from David Hoskins, Hash without Sine. See THIRD_PARTY_NOTICES.md.
// Credits: https://github.com/gokayfem/glsl-studies/blob/main/credit.md#shader-plants-lib-15-strawberry
// Ripe strawberry. Receptacle and individual achene sockets have separate normals. uResolution only.
precision highp float;
precision highp int;
uniform vec2 uResolution;
out vec4 fragColor;

float pixel(){ return 2.0 / min(uResolution.x, uResolution.y); }
vec2 screen(){ return (gl_FragCoord.xy - 0.5*uResolution)*pixel(); }
float sat(float x){ return clamp(x,0.0,1.0); }
float hash(vec2 p){
    vec3 q=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
    q+=dot(q,q.yzx+33.33);
    return fract((q.x+q.y)*q.z);
}
float noise2(vec2 p){
    vec2 i=floor(p), f=fract(p); f=f*f*(3.-2.*f);
    return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
               mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}
float fbm(vec2 p){
    return .56*noise2(p)+.28*noise2(p*2.07+11.)+.16*noise2(p*4.13-5.);
}
float cover(float d){
    float aa=max(.00001,min(fwidth(d),.2))*.65;
    return 1.-smoothstep(-aa,aa,d);
}
mat2 turn(float a){ float c=cos(a),s=sin(a); return mat2(c,s,-s,c); }

// Individual sepals share a center and curl away from the crown.
void sepal(vec2 p, float i, out vec3 profile, out float t, out float a) {
    a=i*2.39996+.24*sin(i);
    if(i==8.)a=3.32;
    vec2 ray=vec2((.38+.08*cos(i*3.3))*cos(a),(.274+.063*cos(i))*sin(a)-.073);
    vec2 q=p-vec2(-.008,.596);
    float u=dot(q,ray)/dot(ray,ray);
    t=sat(u);
    float s=(q.x*ray.y-q.y*ray.x)/length(ray)
           +(.047+.024*sin(i))*sin(3.14*t)+.017*cos(i*1.85)*sin(6.28*t);
    float w=(.063+.018*cos(i))*pow(max(.0,sin(3.14159*t)),.89)*(.87+.19*cos(3.*t-.8))
           +.018*(1.-t);
    w*=1.+.04*cos(48.*t)*sin(17.*t);
    profile=vec3(max(abs(s)-w,max(-u,u-1.)*length(ray)),s,s/max(w,.001));
}
float crownShadow(vec2 p){
    float sh=1.;
    for(int j=0;j<9;j++){
        vec3 blade;float t,a;
        sepal(p-vec2(.032,-.036),float(j),blade,t,a);
        sh=min(sh,smoothstep(-.038,.055,blade.x));
    }
    return (.26+.74*sh)*(1.-.80*exp(-23.*dot(p-vec2(0,.54),p-vec2(0,.54))));
}
vec3 calyx(vec3 col,vec2 p,float front){
    float dots=fbm(p*83.);
    float coarse=fbm(p*25.);
    for(int j=0;j<9;j++){
        vec3 blade;
        float t,a;
        sepal(p,float(j),blade,t,a);
        if((sin(a)<.10)!=(front>.5))continue;
        float d=blade.x,s=blade.y,fold=blade.z;
        float ridge=exp(-240.*abs(s));
        float ribs=pow(.5+.5*cos(61.*t-10.*abs(fold)+dots*1.8),9.);
        float lit=sat(.71+.16*sin(a-.43)+.25*fold*cos(a)+.19*sin(5.*t+a)-.19*abs(fold));
        lit*=.63+.37*smoothstep(.01,.42,t);
        vec3 leaf=mix(vec3(.069,.083,.008),vec3(.347,.445,.106),lit);
        leaf=mix(leaf,vec3(.29,.246,.062),smoothstep(.77,1.,t)*.67);
        leaf+=vec3(.16,.16,.039)*(.78*ridge+.29*ribs+.26*exp(-290.*abs(d)));
        leaf+=vec3(.096,.105,.051)*(dots-.5)+vec3(.07,.087,.030)*(coarse-.5);
        leaf+=vec3(.063,.084,.041)*smoothstep(.12,.6,fold)*lit;
        col*=.84+.16*smoothstep(.0,.021,d);
        float aa=1.-smoothstep(-pixel()*.7,pixel()*.7,d);
        col=mix(col,max(leaf,vec3(.012)),aa);
    }
    return col;
}
// Place irregular, elongated depressions on the curved receptacle.
vec4 socket(vec2 e,float z) {
    float lat=asin(clamp(e.y,-1.,1.)),lon=atan(e.x,z);
    float u=5.04*lat+.19*sin(3.3*lon+1.66*lat)+.096*sin(8.1*lon-2.5*lat+.8);
    float row=round(u),best=99.,chosen=0.;vec2 cell=vec2(0);
    for(int j=-1;j<=1;j++){
        float band=row+float(j);
        float count=max(5.,round(24.*cos(band/5.04)*(.95+.11*sin(band/5.04))));
        float phase=lon*count/6.2831853+.5*mod(band,2.)+.22*sin(1.8*band);
        float id=round(phase);
        for(int k=0;k<2;k++){
            float ix=id+(k==0?0.:sign(phase-id));
            float seed=hash(vec2(ix+18.,band));
            vec2 v=vec2(phase-ix+.34*(seed-.5),u-band+.37*(hash(vec2(ix,band+20.))-.5));
            v=turn(.71*(seed-.5)+.14*sin(lon*6.+lat*5.))*v;
            v/=vec2(.334,.369)*(.85+.31*hash(vec2(band+38.,ix)));
            float d=dot(v,v);
            if(d<best){best=d;cell=v;chosen=seed;}
        }
    }
    return vec4(cell,chosen,best);
}
vec3 fruit(vec2 q){
    float y=(q.y+.045)/.75,t=sat(.5+.5*y);
    float width=.414+.26*t+.089*sin(3.14159*t)+.031*y;
    float x=(q.x-.06*(1.-t)*(1.-t)+.012*sin(y*6.+.43))/width;
    float topIndent=.074*exp(-11.*x*x)*smoothstep(.58,.96,y);
    vec2 e=vec2(x,y+topIndent);
    e*=1.+.018*(noise2(q*7.)-.5)+.012*(noise2(q*15.)-.5)+.006*(noise2(q*24.)-.5);
    return vec3(e,sqrt(max(.000001,1.-dot(e,e))));
}
float heightAt(vec2 q){
    vec3 f=fruit(q);
    vec4 socketData=socket(f.xy,f.z);
    float r2=socketData.w;
    float pocket=-(.022+.011*socketData.z)*exp(-1.35*r2);
    return .544*f.z+pocket+.00115*noise2(q*141.)+.00155*noise2(q*51.)+.00034*noise2(q*327.);
}
// A broad window and two narrow reflected slivers in the cuticle.
float windowLight(vec3 r){
    vec3 w=normalize(vec3(-.54,.62,.58));
    vec3 x=normalize(cross(w,vec3(0,1,0))),y=cross(x,w);
    vec2 d=vec2(dot(r,x),dot(r,y))/max(.04,dot(w,r));
    vec2 b=abs(d)-vec2(.23,.43);
    return (1.-smoothstep(-.085,.10,max(b.x,b.y)))*smoothstep(-.016,.057,abs(d.x+.045));
}
void main(){
    vec2 p=screen(),q=turn(-.24)*(p-vec2(.00,-.025));
    vec3 f=fruit(q);
    float r2=dot(f.xy,f.xy),z=f.z;
    float mask=cover(r2-1.);
    float cloud=.59+.12*fbm(p*3.)-.125*dot(p,p)-.11*p.x+.095*p.y;
    vec3 col=mix(vec3(.089,.063,.054),vec3(.354,.297,.274),sat(cloud));
    vec2 shade=(q-vec2(.19,-.27))*vec2(1.55,1.3);
    col*=1.-.68*exp(-2.2*dot(shade,shade));
    vec2 ground=(q-vec2(.056,-.18))*vec2(1.63,1.26);
    float contact=dot(ground,ground);
    col*=.48+.52*smoothstep(.50,1.61,contact);
    col*=.94+.053*noise2(p*183.)+.073*fbm(p*54.);
    col=calyx(col,q,0.);
    if(mask>.0){
        vec4 data=socket(f.xy,z);
        vec2 cell=data.xy;
        float chosen=data.z,best=data.w;
        vec2 h=vec2(max(.00155,.62*pixel()),0.);
        vec2 slope=vec2(heightAt(q+h.xy)-heightAt(q-h.xy),
                        heightAt(q+h.yx)-heightAt(q-h.yx))/(2.*h.x);
        vec3 n=normalize(vec3(-turn(.24)*slope,1.));
        vec3 L=normalize(vec3(-.52,.61,.60)),H=normalize(L+vec3(0,0,1));
        vec3 R=reflect(vec3(0,0,-1),n);
        float lit=max(dot(n,L),0.);
        float highlight=max(dot(n,H),.0);
        float depth=exp(-.96*best);
        float pitAO=1.-.46*depth;
        float t=sat(.5+.5*f.y);
        float imprint=(noise2(q*135.)-.5)*.63+(noise2(q*282.)-.5)*.37;
        float hue=fbm(q*9.)+.35*(fbm(q*32.)-.5)+.31*imprint;
        float shoulder=smoothstep(.70,1.,t)*(.4+.6*hue);
        float silhouette=pow(1.-n.z,3.);
        float occlusion=crownShadow(q);
        vec3 skin=mix(vec3(.59,.019,.034),vec3(.999,.157,.076),sat(.11+.67*hue+.19*t+.38*depth));
        skin=mix(skin,vec3(.94,.54,.17),shoulder*.53);
        float wrap=sat((dot(n,L)+.51)/1.51);
        float scatter=sat(dot(vec3(turn(.24)*f.xy,z),L)*.51+.49);
        skin*=vec3(.302,.207,.173)+.44*wrap+.15*lit+vec3(.31,.24,.21)*scatter;
        skin*=pitAO*(.94+.18*hue)*(.48+.52*occlusion);
        skin+=vec3(.115,.012,.006)*silhouette*(.38+.62*scatter);
        float window=windowLight(R);
        float sheen=.18*pow(highlight,14.)+.24*pow(highlight,69.)+.73*window;
        sheen+=.42*pow(max(.0,dot(R,normalize(vec3(.83,.39,-.28)))),22.);
        skin+=vec3(.99,.95,.92)*sheen*(.85+.23*imprint)*occlusion*pitAO;
        skin+=vec3(.087,.099,.132)*silhouette*sat(.67+n.y);
        // Tear-shaped achenes with a recessed base and a fine center crease.
        vec2 pit=(cell-vec2(.018,-.047))/vec2(.231,.402);
        pit*=1.18-.35*chosen;
        pit.x*=1.-.21*pit.y;
        float rr=dot(pit,pit);
        float dome=sqrt(max(.00001,1.-rr));
        float kernelMask=1.-smoothstep(1.-pixel()*81.,1.+pixel()*81.,rr);
        float crease=exp(-66.*pow(abs(pit.x+.21+.06*sin(pit.y*2.)),2.));
        vec3 sn=normalize(.52*n+vec3(.91*turn(.24)*pit,.61*dome));
        float seedLight=.34+.62*max(0.,dot(sn,L));
        vec3 kernel=mix(vec3(.63,.24,.043),vec3(.98,.78,.34),smoothstep(.08,.92,chosen));
        kernel*=seedLight*(.65+.41*dome-.32*crease+.20*imprint);
        kernel+=vec3(.56,.41,.26)*pow(max(dot(sn,H),0.),23.);
        kernel*=.38+.62*occlusion;
        skin*=1.-.36*exp(-.76*rr);
        skin=mix(skin,kernel,kernelMask);
        // Smooth shoulder preserves highlight chroma without saturating the red channel.
        vec3 roll=max(skin-.81,vec3(0.));
        skin=min(skin,vec3(.81))+.188*roll/(roll+.188);
        col=mix(col,skin,mask);
    }
    col=calyx(col,q,1.);
    vec2 stalk=q-vec2(-.008,.596);
    float u=sat(stalk.y/.235);
    stalk.x-=.115*u+.018*sin(3.14159*u);
    float stem=max(abs(stalk.x)-.026+.011*u,max(-stalk.y,stalk.y-.235));
    vec3 green=mix(vec3(.071,.084,.018),vec3(.367,.416,.116),sat(.61-30.*stalk.x));
    green*=(.79+.33*u)*(.84+.32*noise2(stalk*vec2(250.,32.)));
    col=mix(col,green,cover(stem));
    fragColor=vec4(col,1.);
}
