// Signed-distance adapters. Units and coordinate frames follow each module.
// The distance-only path avoids invoking the pigment and diffraction models
// in secondary rays. Do not change public module defaults to fit the camera.
float rlBox(vec3 p, vec3 b) {
    vec3 q=abs(p)-b;
    return length(max(q,0.))+min(max(q.x,max(q.y,q.z)),0.);
}

RlSurface rlModel(vec3 p, vec3 v, bool look) {
    RlSurface m=RlSurface(0.,vec3(.21),.52,0.,0.,1.);
#ifdef RL_MOUNTED
    m.d=rlForm(p);
#elif RL_ID == 13
    Chisel a=chiselBox(p,vec3(.94,.53,.65),chiselEdgeSpec(),chiselFaceSpec());
    m.d=a.d;
    m.pigment=mix(vec3(.32,.248,.163),vec3(.74,.62,.43),.48*a.fresh+.52*a.tool);
    m.cavity=1.-.73*a.cavity;
#elif RL_ID == 14
    TrimFacet a=trimFacet(length(p)-.91,p,p/max(length(p),.0001),trimFacetSpec());
    m.d=a.d;
    m.pigment=mix(vec3(.29,.116,.068),vec3(.67,.32,.16),a.id);
    m.roughness=.46+.21*a.rasp;
    m.cavity=1.-.47*a.crease;
#elif RL_ID == 15
    FractureSpec sp=fractureSpec();
    sp.explode=.036; sp.spin=.09;
    FractureShard sh=fractureShard(p,sp);
    vec3 q=fractureLocal(p,sh);
    Fracture a=fractureCut(length(q)-.86,length(sh.next)-.86,q,sh,sp);
    m.d=a.d;
    m.pigment=mix(vec3(.09,.124,.15),vec3(.53,.43,.29),.69*a.interior+.28*a.id);
    m.roughness=.39+.35*a.wall;
    if(a.d>length(p)-.819){
        m.d=length(p)-.819;
        m.pigment=vec3(.95,.39,.036);
        m.roughness=.16;
        m.metal=.74;
    }
#elif RL_ID == 17
    float x=rlBox(p-vec3(0,-.074,0),vec3(1.12,.074,.44));
    float y=rlBox(p-vec3(0,.225,-.063),vec3(1.12,.225,.063));
    WeldBead a=weldBead(x,y,p.x,weldBeadSpec());
    m.d=a.d;
    m.pigment=mix(vec3(.47,.51,.53),mix(vec3(.27,.14,.085),vec3(.135,.112,.26),a.haz),a.haz);
    m.pigment=mix(m.pigment,vec3(.76,.68,.58),a.bead);
    m.metal=.91;
    m.roughness=.33-.13*a.bead;
#elif RL_ID == 19
    float shell=length(p)-.88;
    GyroidInfill a=gyroidInfill(shell,p+vec3(0,.89,0),p/max(.00001,length(p)),gyroidInfillSpec());
    m.d=max(a.d,p.y+.33*p.z-.11);
    m.pigment=mix(vec3(.32,.051,.009),vec3(.99,.36,.027),.57+.32*a.layer);
    m.roughness=.41;
    m.translucency=.054;
#elif RL_ID == 101
    FeatherVane a=featherVane(p,vec2(.34,1.02),.011,.39);
    m.d=a.d;
    float bar=.5+.5*cos(21.*a.along-3.*abs(a.across)+.63*sin(37.*a.along));
    m.pigment=mix(vec3(.018,.067,.069),vec3(.107,.38,.41),bar);
    m.pigment=mix(m.pigment,vec3(.65,.44,.21),max(a.rachis,a.calamus));
    float stripe=.5+.5*sin(54.*a.along+2.2*abs(a.across));
    m.pigment*=mix(.14,1.15,smoothstep(.34,.6,stripe));
    m.roughness=.36;
    m.cavity=1.-.64*a.gap-.32*a.valley;
#elif RL_ID == 104
    Gelatin a=gelatinMould(p,vec3(.84,1.13,.09),13.,.22);
    m.d=a.d;
    m.pigment=mix(vec3(.34,.013,.009),vec3(.89,.108,.021),.46*a.flute+.43*a.height);
    m.translucency=.61;
    m.roughness=.113;
#elif RL_ID == 106
    m.d=length(p)-.85;
    if(look){
        SoapFilm a=soapFilm(p,.85,475.);
        m.pigment=.009+4.*soapFilmReflectance(a.nm,abs(dot(v,a.normal)),1.333);
        m.roughness=.075;
        m.metal=.71;
    }
#elif RL_ID == 108
    FerrofluidSpec sp=ferrofluidSpec();
    sp.field=1.35;
    FerroPeaks a;
    float d=ferrofluidDist(p,sp,a);
    float rim=length(vec2(length(p.xz)-.795,p.y-.106))-.027;
    float bowl=max(length(p.xz)-.808,abs(p.y-.043)-.058);
    bowl=max(bowl,min(.776-length(p.xz),p.y-.014));
    m.d=min(max(d,length(p.xz)-.78),min(rim,bowl));
    m.pigment=vec3(.076,.067,.052);
    m.roughness=.117;
    m.metal=.62;
    if(m.d<d){
        m.pigment=vec3(.51,.54,.56);
        m.roughness=.26;
        m.metal=.93;
    }
#elif RL_ID == 110
    vec3 axes=vec3(.98,.54,.72);
    m.d=(length(p/axes)-1.)*.54;
    if(look){
        vec3 n=normalize(p/(axes*axes));
        OpalDomain a=opalDomains(p,n,v,.088,rlKey(),opalSpec());
        m.pigment=a.color;
        m.roughness=a.rough;
        m.translucency=.19;
    }
#elif RL_ID == 111
    PaperCell a=paperCell(p,.215,.008,.92);
    m.d=max(a.d,rlBox(p-vec3(0,.12,0),vec3(1.,.12,.67)));
    m.pigment=mix(vec3(.38,.193,.064),vec3(.92,.70,.35),.36*a.fibre+.55*a.edge);
    m.roughness=.74-.33*a.glue;
    m.translucency=.09;
#elif RL_ID == 112
    KelpRibbon a=kelpRibbon(p,vec2(.19,.92),.53,.21);
    m.d=a.d;
    m.pigment=pow(kelpTissueAlbedo(a,kelpSpec()),vec3(2.2));
    m.translucency=.24;
    m.roughness=.25;
#elif RL_ID == 113
    CoralFork a=coralFork(p,.92,.9);
    m.d=a.d;
    if(look){
        CoralForkLook c=coralForkLook(a,coralForkSpec(),p/.92);
        m.pigment=c.albedo;
        m.roughness=c.rough;
        m.cavity=1.-.61*a.pit;
    }
#elif RL_ID == 114
    WaxRunoff a=waxRunoff(p,.48,1.44,.76);
    m.d=min(a.d,a.wickD);
    m.pigment=mix(vec3(.81,.57,.32),vec3(.023,.012,.005),a.wick);
    m.roughness=.42-.22*a.pool;
    m.translucency=.31;
#elif RL_ID == 116
    SucculentRosetteSpec sp=succulentRosetteSpec();
    if(look) {
        Rosette a=succulentRosette(p,1.08,.69,19,sp);
        SucculentRosetteLook c=succulentRosetteLook(a,p,sp);
        m.pigment=c.albedo;
        m.roughness=c.rough;
        m.translucency=.16;
        m.d=a.d;
    } else m.d=succulentRosetteDist(p,1.08,.69,19,sp);
#elif RL_ID == 117
    RopeCoil a=ropeCoil(p,.73,.132,.079);
    m.d=a.d;
    m.pigment=mix(vec3(.28,.08,.025),vec3(.69,.34,.104),a.stripe);
    m.cavity=1.-.62*a.contact;
    m.roughness=.105;
    m.translucency=.24;
#elif RL_ID == 118
    DewCap a=dewCap(p*.08,.044,1.98);
    m.d=a.d/.08;
    m.pigment=vec3(.014,.077,.029);
    m.roughness=.074;
    m.translucency=.29;
#elif RL_ID == 120
    MushroomGills a=mushroomGills(p,vec2(.97,.41),94.,.89);
    m.d=a.d;
    m.pigment=mix(vec3(.31,.12,.043),vec3(.88,.72,.52),max(a.gill,a.stem));
    m.roughness=.62;
    m.pigment+=vec3(.19,.09,.048)*a.rib;
    m.cavity=1.-.32*a.gill*(1.-a.id);
    m.translucency=.17;
#else
#error No solid adapter for this study
#endif
    return m;
}

float rlMap(vec3 p) { return rlModel(p,vec3(0,1,0),false).d; }
vec3 rlNormal(vec3 p, float eps) {
    vec2 h=vec2(1.,-1.)*.57735;
    vec3 grad=vec3(0);
    for(int i=0;i<4;i++){
        vec3 k=i==0?h.xyy:i==1?h.yyx:i==2?h.yxy:h.xxx;
        grad+=k*rlMap(p+eps*k);
    }
    return grad/max(length(grad),1.e-7);
}

void main(){
    vec3 view=vec3(.47,.61,1.);
    float y=0., span=1.1, floorY=-1.02;
#if RL_ID == 5 || RL_ID == 11
    view=vec3(.17,.36,1.); span=1.06; floorY=-.85;
#elif RL_ID == 6
    view=vec3(.49,1.9,1.); span=.89; floorY=-.285;
#elif RL_ID == 7 || RL_ID == 18
    view=vec3(.48,.49,1.); span=1.068; floorY=-.749;
#elif RL_ID == 9
    view=vec3(.27,.33,1.); span=1.; floorY=-.83;
#elif RL_ID == 16 || RL_ID == 105
    view=vec3(.46,1.67,1.); span=.92; floorY=-.106;
#elif RL_ID == 107
    view=vec3(.72,1.06,1.); floorY=-.51;
#elif defined(RL_MOUNTED)
    view=vec3(.48,1.21,1.); span=1.01; floorY=-.18;
#if RL_ID == 12
    floorY=-.118;
#elif RL_ID == 115
    floorY=-.092;
#elif RL_ID == 119
    floorY=-.21;
#endif
#elif RL_ID == 108
    view=vec3(.19,.54,1.); span=.74; floorY=-.02; y=.12;
#elif RL_ID == 114
    view=vec3(.35,.34,1.); span=1.19; floorY=-.01; y=.82;
#elif RL_ID == 101 || RL_ID == 112
    view=vec3(1.,2.65,.49);
    span=1.02; floorY=-.39;
#elif RL_ID == 17
    view=vec3(.23,1.,1.);
    span=.91; floorY=-.16; y=.10;
#elif RL_ID == 104 || RL_ID == 113 || RL_ID == 114 || RL_ID == 117
    y=.58; floorY=-.018; view.y=.48;
#elif RL_ID == 111
    view=vec3(.44,1.45,1.); y=.12; span=.94; floorY=-.01;
#elif RL_ID == 116
    view=vec3(.58,2.,1.);
    floorY=-.03; y=.24; span=.72;
#elif RL_ID == 118
    floorY=-.004; y=.32; span=.77;
#elif RL_ID == 120
    view.y=-.64; y=-.15; floorY=-2.;
#elif RL_ID == 13 || RL_ID == 110
    floorY=-.55;
#endif
    vec3 v=normalize(view);
    vec3 right=normalize(cross(vec3(0,1,0),v)), up=cross(v,right);
    float pixel=2.*span*(uCamMode==1?.39:1.)/uResolution.y;
    vec2 uv=(gl_FragCoord.xy-.5*uResolution)*pixel;
    vec3 origin=vec3(0,y,0)+v*1.85+right*uv.x+up*uv.y;
    float limit=v.y>0.?min(3.85,(origin.y-floorY)/v.y):3.85;
    float eps=clamp(.12*pixel,.00019,.00086);
    float t=.0;
    bool hit=false;
    for(int i=0;i<110;i++){
        vec3 q=origin-t*v;
        float d=max(rlMap(q),length(q-vec3(0,y,0))-1.54);
        if(d<eps){hit=true;break;}
        t+=max(.77*d,.35*eps);
        if(t>limit)break;
    }
    vec3 p=origin-(hit?t:(v.y>0.?(origin.y-floorY)/v.y:3.85))*v;
    vec3 n=hit?rlNormal(p,max(.001,.47*pixel)):vec3(0,1,0);
    RlSurface a=RlSurface(0.,vec3(.018,.023,.028),.75,0.,0.,1.);
    if(hit) {
#ifdef RL_MOUNTED
        a=rlCoating(p,n,pixel);
#else
        a=rlModel(p,v,true);
#endif
        float occlusion=0.;
        for(int i=1;i<=3;i++){
            float r=.016*float(i*i);
            occlusion+=sat(1.-rlMap(p+r*n)/r);
        }
        a.cavity*=max(.24,1.-.26*occlusion);
        a.pigment*=.91+.18*fbm(107.*p);
    }
    vec3 l=rlKey();
    float visibility=1., s=.006;
    if(dot(l,n)>.0 && (hit || v.y>.0)){
        for(int i=0;i<24;i++){
            float d=rlMap(p+n*.003+s*l);
            visibility=min(visibility,4.*d/s);
            if(d<.0003 || s>2.7)break;
            s+=clamp(.87*d,.005,.38);
        }
    }
    // Fade distant blockers continuously into the diffuse sweep.
    if(!hit){
        float bed=1.-smoothstep(.4,2.35,length(p.xz));
        visibility=mix(1.,sat(visibility),bed);
        a.pigment*=.83+.23*fbm(p*5.)+.12*vnoise(p*137.);
        a.cavity*=1.-.53*bed;
    }
    vec3 c=rlShade(a,n,v,sat(visibility));
#if RL_ID == 106
    if(hit) {
        SoapFilm film=soapFilm(p,.85,475.);
        vec3 f=soapFilmReflectance(film.nm,abs(dot(v,n)),1.333);
        c=vec3(.012,.018,.023)*(1.-f)+f*rlRoom(reflect(-v,n),.10)*1.55+.27*c;
    }
#elif RL_ID == 118
    vec3 ray=hit?refract(-v,n,1./1.333):-v;
    vec2 q=p.xz-ray.xz*(p.y/min(-.02,ray.y));
    float vein=pow(.5+.5*sin(75.*q.x+7.*sin(q.y)+2.*vnoise(q*16.)),6.);
    vec3 leaf=mix(vec3(.013,.058,.006),vec3(.17,.29,.037),.54*vein+.38*fbm(32.*q));
    c=hit?mix(leaf,rlRoom(reflect(-v,n),.07),dewFresnel(dot(n,v),1.333))+.32*c
         :leaf*(.41+.59*visibility);
#elif RL_ID == 104
    if(hit)c+=vec3(.48,.035,.007)*pow(1.-sat(dot(n,v)),2.)*(.31+.67*sat(p.y));
#elif RL_ID == 114
    WaxRunoffFlame f=waxRunoffFlameOf(.48,1.44,.76,waxRunoffSpec());
    c*=.53;
    float wick=length(p-f.light);
    if(hit)c+=vec3(1.,.35,.037)*.22/(.056+wick*wick);
    c+=waxRunoffFlameGlow(origin,-v,hit?t:limit,f);
#elif RL_ID == 117
    if(hit)c+=vec3(.36,.095,.001)*pow(1.-sat(dot(n,v)),2.);
#endif
#if RL_ID == 113
    vec2 sea=p.xz+.61*p.y;
    float caustic=pow(max(0.,1.-3.4*abs(vnoise(7.*sea+fbm(sea*4.))-.5)),4.);
    if(!hit)c=vec3(.033,.096,.115)*(.38+.62*sat(visibility))*(.55+.78*fbm(13.*sea)+.32*caustic);
    else c=c*vec3(1.15,.75,.57)+vec3(.21,.11,.068)*caustic;
#elif RL_ID == 116
    if(!hit)c=vec3(.083,.05,.033)*(.26+.74*sat(visibility))*(.24+1.42*vnoise(71.*p));
    else c*=vec3(.74,1.32,1.21);
#elif RL_ID == 120
    if(hit)c+=a.pigment*vec3(.31,.21,.15)*(.29+.71*sat(-n.y))*a.cavity;
#elif RL_ID == 104 || RL_ID == 117
    if(!hit) {
        float rad=length(p.xz);
        float plate=1.-smoothstep(1.08,1.1,rad);
        vec3 china=mix(vec3(.49,.46,.4),vec3(.77,.48,.11),exp(-4800.*(rad-1.)*(rad-1.)));
        c=mix(c,china*(.28+.65*sat(visibility)),plate);
    }
#endif
    if(!hit)c*=.63+.37*exp(-dot(uv,uv)*.71);
    fragColor=rlDisplay(c);
}
