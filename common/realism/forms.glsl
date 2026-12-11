float rlBox(vec3 p, vec3 b);
// Carrier geometry for 2D modules. Keep texture evaluation out of the march.
// Cylinders use the y axis, box dimensions are half lengths.
float rlCylinder(vec3 p,float radius,float halfHeight,float bevel) {
    vec2 d=vec2(length(p.xz)-radius,abs(p.y)-halfHeight)+bevel;
    return min(max(d.x,d.y),0.)+length(max(d,0.))-bevel;
}
float rlRing(vec3 p,float r,float y,float w) {
    return length(vec2(length(p.xz)-r,p.y-y))-w;
}

float rlForm(vec3 p) {
#if RL_ID == 5 || RL_ID == 11
    // Throw a hollow profile, keeping a rolled lip and a flat foot.
    float r=length(p.xz);
    float belly=length(vec2(r,p.y+.25))-.69;
    float neck=r-.233-.048*smoothstep(.54,.78,p.y);
    float k=.27, h=clamp(.5+.5*(neck-belly)/k,0.,1.);
    float outer=mix(neck,belly,h)-k*h*(1.-h);
    float wall=max(abs(outer+.028)-.028,max(p.y-.78,-.802-p.y));
    float lip=rlRing(p,.257,.783,.043);
    float foot=rlCylinder(p+vec3(0,.80,0),.423,.048,.017);
    return min(min(lip,foot),wall)*.87;
#elif RL_ID == 6
    float radius=length(p.xz);
    float az=atan(p.z,p.x);
    return length(vec2(radius-.64-.059*sin(az*3.),p.y-.055*cos(2.*az)))-.235;
#elif RL_ID == 7
    float cap=rlCylinder(p,.65,.70,.032);
    float belt=rlCylinder(p,.692,.49,.018);
    float shoulders=min(rlRing(p,.651,.55,.022),rlRing(p,.651,-.55,.022));
    return min(belt,min(cap,shoulders));
#elif RL_ID == 9
    vec3 q=p*vec3(1.,1.,1.28);
    float r=length(q.xz);
    float erode=.24+.27*exp(-3.3*(p.y+.95)*(p.y+.95))+.087*sin(p.y*5.4);
    erode+=.02*sin(q.y*36.)+.07*(vnoise(q*9.)-.5);
    float cap=length(vec2(max(.0,r-.451),p.y-.56))-.198;
    return .38*max(min(cap,r-erode),abs(q.y)-.82);
#elif RL_ID == 16
    return min(rlCylinder(p,.867,.071,.02),rlRing(p,.804,.071,.016));
#elif RL_ID == 18
    float body=rlCylinder(p,.593,.725,.016);
    float rim=rlRing(p,.60,sign(p.y)*.716,.031);
    float seams=rlRing(p,.592,sign(p.y)*.24,.025);
    return min(body,min(min(rim,seams),rlRing(p,.59,sign(p.y)*.712,.034)));
#elif RL_ID == 105
    return rlCylinder(p,.925,.098,.044);
#elif RL_ID == 107
    return rlBox(p,vec3(.71,.486,.61))-.014;
#elif RL_ID == 115
    vec3 q=vec3(p.x,p.z,p.y);
    vec2 cut=abs(q.xy)-vec2(.884,.54);
    float edge=min(max(cut.x,cut.y),0.)+length(max(cut,0.))-.125;
    return max(edge,abs(p.y)-.056)-.028;
#elif RL_ID == 119
    return rlBox(p,vec3(.978,.17,.475))-.035;
#elif RL_ID == 12
    return rlBox(p-vec3(0,.045*sin(6.*p.z+p.x)+.016*sin(9.*p.x),0),vec3(.88,.043,.65))-.009;
#else
    return rlBox(p,vec3(.98,.148,.654))-.016;
#endif
}

RlSurface rlCoating(vec3 p, inout vec3 n, float px) {
    vec2 uv=p.xz*vec2(1,-1);
    vec3 tx=vec3(1,0,0),ty=vec3(0,0,-1);
#if RL_ID == 5 || RL_ID == 7 || RL_ID == 11 || RL_ID == 18
    uv=vec2(.71*atan(p.x,p.z),p.y);
    tx=vec3(p.z,0.,-p.x)/max(length(p.xz),.0001);
    ty=vec3(0,1,0);
#elif RL_ID == 6
    vec2 axis=p.xz/max(.001,length(p.xz));
    float az=atan(p.z,p.x);
    uv=vec2(.61*az,.24*atan(p.y-.055*cos(2.*az),length(p.xz)-.64-.059*sin(az*3.)));
    tx=vec3(-axis.y,0,axis.x);
    ty=cross(tx,n);
#elif RL_ID == 9
    uv=vec2(.61*atan(p.x,p.z),p.y);
    tx=vec3(p.z,0.,-p.x)/max(length(p.xz),.0001);
    ty=vec3(0,1,0);
#elif RL_ID == 107
    if(n.y<.71){
        float grain=.46*vnoise(vec3(48.*p.x,2.*p.y,39.*p.z))+.54*vnoise(7.*p);
        return RlSurface(0.,mix(vec3(.21,.098,.035),vec3(.72,.44,.17),grain),.52,0.,.0,1.);
    }
#elif RL_ID == 119
    uv=p.xz+vec2(.0,.75*p.y);
#endif
    // Return walls sample through the thickness instead of stretching the
    // final texel of the top face down a full edge.
#if RL_ID == 2 || RL_ID == 8 || RL_ID == 12 || RL_ID == 115 || RL_ID == 119
    if(abs(n.y)<.66) {
        uv=vec2(abs(n.z)>.6?p.x:p.z,p.y);
        tx=abs(n.z)>.6?vec3(1,0,0):vec3(0,0,1);
        ty=vec3(0,1,0);
    }
#endif
    RlSurface a=rlRelief(uv,px);
    vec2 e=vec2(max(.00046,.59*px),0.);
    vec2 slope=vec2(rlRelief(uv+e.xy,px).d-rlRelief(uv-e.xy,px).d,
                    rlRelief(uv+e.yx,px).d-rlRelief(uv-e.yx,px).d)/(2.*e.x);
    vec3 g=tx*slope.x+ty*slope.y;
    g-=dot(n,g)*n;
    float amount=1.;
#if RL_ID == 7
    if(abs(p.y)>.481) {
        a.pigment=vec3(.48,.52,.54);
        a.roughness=.19+.032*sin(215.*length(p.xz));
        a.cavity=1.;
        amount=.0;
    }
#elif RL_ID == 5 || RL_ID == 11
    if(p.y>.716 || p.y<-.73)amount=.08;
    if(length(p.xz)<.235) a.cavity*=.22;
#elif RL_ID == 6
    a.pigment*=mix(vec3(.29,.21,.13),vec3(1.33,1.21,1.12),
                   smoothstep(.36,.55,fbm(uv*vec2(3.,5.))));
#elif RL_ID == 105
    if(n.y<.82){
        a.pigment=mix(vec3(.59,.125,.009),vec3(.97,.52,.026),vnoise(129.*p));
        amount=.0;
    }
#elif RL_ID == 119
    a.pigment*=.63+.42*rlFifth(.5+.5*sin(34.*uv.y+2.*fbm(uv*11.)));
    a.roughness=clamp(a.roughness,.12,.4);
#endif
    n=normalize(n-amount*g*min(1.,1.21/max(length(g),.01)));
    return a;
}
