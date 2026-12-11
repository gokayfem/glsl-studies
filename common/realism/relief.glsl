// The module's height, masks, thread or cell IDs drive both material and relief.
// Each view's span is expressed in the module's own coordinate system.
RlSurface rlRelief(vec2 q, float px) {
#if RL_ID == 1
    vec2 p = q*1.35;
    float hill=.43*p.y+.19*sin(3.*p.x+1.4*p.y)+.38*fbm(1.7*p);
    Terrace t=terrace(hill,p,terraceSpec());
    vec3 grass=mix(vec3(.075,.11,.022),vec3(.37,.4,.088),fbm(p*38.));
    vec3 c=mix(grass,vec3(.065,.12,.119),t.water);
    return RlSurface(.36*t.h,c,mix(.71,.16,t.water),.0,0.,1.-.42*t.riser);
#elif RL_ID == 2
    vec3 p=vec3(q.x*1.6,.045+.012*fbm(q*2.),q.y*1.6);
    Polish s=polish(p,polishSpec());
    float fleck=smoothstep(.48,.63,fbm(p*7.));
    vec3 chip=mix(vec3(.077,.12,.108),vec3(.49,.167,.078),smoothstep(.4,.58,fbm(p*3.)));
    vec3 c=mix(vec3(.54,.46,.38),chip,fleck);
    c=mix(c,vec3(.82,.77,.62),smoothstep(.6,.69,fbm(19.*p)));
    c=mix(c,vec3(.78,.66,.53),s.scratch*.6);
    return RlSurface(s.h*.45,c,.55-.37*s.land,0.,.018,1.-.8*s.pore);
#elif RL_ID == 3
    vec2 p=q*1.7;
    Crater a=crater(p,.96,.18,1.,craterSpec());
    Crater b=crater(p-vec2(.84,-.51),.25,.05,4.,craterSpec());
    vec3 c=mix(vec3(.08,.065,.054),vec3(.36,.32,.275),fbm(p*7.)+.25*a.ejecta);
    return RlSurface(.7*(a.h+b.h)+.012*fbm(p*30.),c,.88,.03,0.,1.-.36*a.interior);
#elif RL_ID == 4
    MudCrack s=mudCrack(q*2.45,mudCrackSpec());
    vec3 c=mix(vec3(.215,.122,.072),vec3(.49,.325,.19),.55*s.plate+.45*fbm(q*15.));
    return RlSurface(s.h*.4,c,.74,0.,0.,1.-.84*s.crack-.32*s.pit);
#elif RL_ID == 5
    vec3 dir=normalize(vec3(sin(q.x/.71),1.15*q.y,cos(q.x/.71)));
    Hammered a=hammered(dir,hammeredSpec());
    vec3 copper=mix(vec3(.48,.12,.057),vec3(.92,.39,.139),a.id);
    return RlSurface(.0085*a.h,copper,.26+.12*a.rim,.94,0.,1.);
#elif RL_ID == 6
    Scales s=scales(6.*q,scalesSpec());
    vec3 c=mix(vec3(.051,.079,.047),vec3(.46,.32,.124),s.id*.76+.24*s.ring);
    return RlSurface(s.h*.22,c,.29+.22*s.ring,.06,.055,1.-.61*s.overlap);
#elif RL_ID == 7
    Knurl k=knurl(.53*q+vec2(0,.5),knurlSpec());
    return RlSurface(.86*k.h,vec3(.58,.54,.47),.38-.16*k.crest,.94,0.,1.-.46*k.root);
#elif RL_ID == 8
    Panels a=panels(q*.86,panelsSpec());
    vec3 paint=mix(vec3(.06,.103,.12),vec3(.33,.38,.38),a.id);
    float bare=sat(a.wear+a.rivet);
    return RlSurface(a.h*1.2,mix(paint,vec3(.58),bare),.49-.2*bare,.29+.68*bare,0.,1.-a.cavity*.69);
#elif RL_ID == 9
    Strata s=strata(vec3(q*1.12,.34),strataSpec());
    vec3 c=mix(vec3(.16,.073,.043),vec3(.62,.38,.21),.53*s.bed+.47*s.hard);
    return RlSurface(.064*s.push+.006*fbm(q*30.),c,.77,0.,0.,1.-.53*s.parting-.37*s.joint);
#elif RL_ID == 10
    q.x+=.084*sin(3.1*q.y);
    Weave w=weave(q*13.+vec2(76.),weaveSpec());
    vec3 c=mix(vec3(.34,.31,.24),vec3(.008,.026,.083),smoothstep(.03,.36,w.warp));
    float seam=exp(-.5*pow(abs((q.x+.76)/.031),2.));
    float stitch=exp(-213.*abs(q.x+.69))*smoothstep(.04,.25,abs(fract(q.y*8.)-.5));
    c=mix(c*vec3(.21,.29,.48),vec3(.77,.35,.028),stitch);
    return RlSurface(w.h/13.+.11*sin(4.*q.x)+.047*seam,c*(.83+.24*w.twist),.66,.0,.0,1.-.65*w.gap);
#elif RL_ID == 11
    ClayStrips a=clayStrips(vec3(q*4.,0),normalize(vec3(1.,.32*sin(2.*q.x),0.)),vec3(0,0,1),clayStripsSpec());
    return RlSurface(a.h*.13,vec3(.45,.175,.072)*(.7+.38*a.id),.57,.0,.047,1.-.27*a.edge);
#elif RL_ID == 12
    FacetNoise f=facetNoise(vec3(1.6*q,.16),facetNoiseSpec());
    return RlSurface(.22*f.h,vec3(.94,.58,.19),.18+.16*f.sharp,.96,0.,1.);
#elif RL_ID == 16
    float phase=mod(atan(q.y,q.x)+PI/8.,PI/4.)-PI/8.;
    vec2 z=length(q)*vec2(cos(phase),abs(sin(phase)));
    DamStroke stroke=damSegment(z,vec2(.17,.0),vec2(.49,.142),0.);
    stroke=damJoin(stroke,damSegment(z,vec2(.49,.142),vec2(.702,0.),0.),.008);
    stroke=damJoin(stroke,damArc(q,vec2(.0),.742,0.,TAU),.004);
    stroke=damJoin(stroke,damArc(q,vec2(.0),.119,0.,TAU),.004);
    DamGroove a=damGroove(damSurface(.0),stroke,damGrooveSpec());
    return RlSurface(a.h,vec3(.49,.22,.115)*(.9+.18*fbm(q*27.)),.47,.02,.035,1.-.35*a.groove);
#elif RL_ID == 18
    vec3 p=vec3(q*.62,0.);
    PeelLayer s=peelLayer(.0,p,sat(fbm(q*2.)+.2*q.x),peelLayerSpec());
    vec3 c=mix(vec3(.29,.078,.027),vec3(.043,.29,.27),s.coat);
    return RlSurface(-1.6*s.d,c,.72-.4*s.coat,.08,0.,1.-.67*s.crack-.35*s.pit);
#elif RL_ID == 20
    float r=length(q);
    float turn=1.12*exp(-1.36*r);
    q=mat2(cos(turn),sin(turn),-sin(turn),cos(turn))*q;
    Wrinkle w=wrinkle(1.1*q,wrinkleSpec());
    return RlSurface(w.h+.064*r*sin(16.*atan(q.y,q.x)),vec3(.28,.041,.085)*(.82+.31*w.thread),.38,.07,.07,1.-.38*w.crease);
#elif RL_ID == 102
    SilkBrocadeSpec sp=silkBrocadeSpec();
    sp.footprint=.65*px;
    float fold=cos(4.3*q.x+1.5*q.y);
    q.y+=.057*fold;
    Brocade b=silkBrocade(q*.65,1.,.004,sp);
    vec3 c=mix(vec3(.095,.013,.032),vec3(.91,.5,.15),b.gold);
    return RlSurface(1.6*b.h+.14*fold,c,.46-.2*b.gold,.75*b.gold,.03,1.-.3*b.tie);
#elif RL_ID == 105
    CitrusCut a=citrusCut(q*1.08,1.,11.,3.);
    CitrusLook look=citrusLook(a,vec3(.85,.059,.038),vec3(.84,.27,.014));
    if(length(q)*1.08>1.)return RlSurface(-.032,vec3(.031,.024,.016),.6,0.,0.,1.);
    return RlSurface(a.h*1.68,look.albedo*vec3(.96,.54,.43)+.17*look.glow,.67*look.rough,.0,.12,1.-.4*a.hole);
#elif RL_ID == 107
    Endgrain a=woodEndgrainVolume(vec3(q*.37+vec2(.14,.01),0.),.37*px,woodEndgrainSpec());
    WoodEndgrainLook look=woodEndgrainLook(a,vec3(0,0,1));
    return RlSurface(2.7*a.height,look.albedo*(.40+.57*fbm(q*5.)),look.rough,.0,.025,1.-.49*a.pore);
#elif RL_ID == 109
    FrostDendrite a=frostDendrite(q*1.06,1.,6.);
    float frost=1.-smoothstep(-px,px,a.d);
    float rime=frostDendriteRime(q*1.06,1.,a,.32);
    vec3 crystal=mix(vec3(.052,.22,.32),vec3(.79,.94,.98),
                      sat(.34*a.ridge+.62*a.edge+.56*rime+.36*a.facetId));
    vec3 c=mix(vec3(.004,.011,.024)*(.72+.64*fbm(q*12.)),crystal,frost);
    return RlSurface(a.height*frost,c,.49-.32*frost,.26,.16*frost,.91);
#elif RL_ID == 115
    LeatherGrain a=leatherGrain(q*.16,.009,1.27);
    vec3 c=vec3(.23,.064,.022)*(.77+.38*a.cellId+.17*a.burnish);
    float edge=max(abs(q.x)-.87,abs(q.y)-.53);
    float seam=exp(-225.*abs(edge))*(.57+.43*cos(97.*(q.x+q.y)));
    c=mix(c,vec3(.82,.55,.25),seam);
    return RlSurface(a.h*6.+.004*seam,c,.48-.17*a.burnish,.0,.018,1.-.49*a.valley-.62*a.follicle);
#elif RL_ID == 119
    DamascusEtch a=damascusEtch(vec3(q*.117,.024+.022*q.x),.0027,15.7);
    DamascusEtchFinish look=damascusEtchFinish(a,damascusEtchSpec());
    return RlSurface(3.2*a.h,look.albedo*mix(.38,1.15,a.alloy),look.rough,look.metal,0.,1.-.33*a.seam);
#else
#error No relief adapter for this study
#endif
}
