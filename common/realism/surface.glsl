// All fields are functions of object or world coordinates. Value and analytic
// slope use the same lattice so ridges do not slide relative to the pigment.
float rlHash(vec2 p) {
    vec3 h=fract(p.xyx*vec3(.1361,.1823,.1217));
    h+=dot(h,h.yzx+17.63);
    return fract(h.x*h.y+h.z);
}
vec3 rlGrain(vec2 p) {
    vec2 i=floor(p), f=fract(p), b=f*f*(3.-2.*f);
    float a=rlHash(i), x=rlHash(i+vec2(1,0)), y=rlHash(i+vec2(0,1));
    float xy=rlHash(i+1.)-x-y+a;
    return vec3(a+(x-a)*b.x+(y-a)*b.y+xy*b.x*b.y,
                (vec2(x,y)-a+xy*b.yx)*6.*f*(1.-f));
}

vec3 rlNormalDetail(vec3 p, vec3 n, float frequency, float amount, float lay) {
    // Two projections avoid stretching a single plane over a curved specimen.
    vec3 q=p*frequency;
    vec3 a=rlGrain(vec2(q.x*lay,q.y+.43*q.z));
    vec3 b=rlGrain(vec2(q.z-.24*q.x,q.x+.31*q.y)*.59);
    vec3 slope=vec3(a.y*lay,a.z,.43*a.z)+.62*vec3(b.z-.24*b.y,.31*b.z,b.y);
    vec3 tangent=slope-n*dot(n,slope);
    vec3 perturbed=n-amount*(.34+.66*rlDetail)*tangent;
    return perturbed*inversesqrt(max(dot(perturbed,perturbed),1.e-12));
}

// A mullioned softbox, a warmer strip and a black flag in reflection space.
// Approximate the convolution with the specular lobe by broadening the edges.
vec3 rlStudio(vec3 radiance, vec3 r, float rough, float amount) {
    float blur=.018+.73*rough*rough;
    vec2 pane=vec2(r.z+.22*r.x,r.y+.55*r.x)/max(.06,-r.x);
    vec2 edges=abs(pane)-vec2(.69,.41);
    float window=(1.-smoothstep(-blur,blur,max(edges.x,edges.y)))*smoothstep(.08,.62,-r.x);
    window*=.26+.74*smoothstep(.012,.022+blur,abs(pane.x-.16));
    float strip=(1.-smoothstep(.026,.04+blur,abs(r.y-.29)))*smoothstep(.14,.72,r.x);
    float flag=(1.-smoothstep(.095,.15+blur,abs(r.z+.25*r.x)))*smoothstep(-.43,.18,r.y);
    vec3 cards=vec3(2.3,2.65,3.1)*window+vec3(2.85,2.34,1.85)*strip;
    return radiance*(1.-amount*(.28+.52*flag))+cards*amount*(1.-.68*rough);
}

vec3 rlLeaf(vec3 base, vec3 p, float vein, float scale) {
    vec2 q=vec2(p.x-.47*p.y,p.z+.69*p.y)*scale;
    float pigment=.49*rlGrain(q*6.).x+.29*rlGrain(q*22.).x+.22*rlGrain(q*71.).x;
    float cells=rlGrain(q*167.).x;
    float fleck=smoothstep(.67,.92,pigment+.18*(cells-.5));
    vec3 sunny=vec3(.36,.266,.038)*min(1.,2.8*length(base));
    vec3 albedo=base*vec3(.66,.79,.56)*(.65+.65*pigment+.25*(cells-.5));
    albedo=mix(albedo,sunny,.22*smoothstep(.48,.68,pigment)+.56*fleck);
    return mix(albedo,base*vec3(1.13,1.04,.85),clamp(.59*vein,0.,1.));
}

// Pigment follows the lock root, rather than forming bands through the fur.
void rlLock(vec3 root, float height, inout vec3 tangent, inout vec3 albedo,
            inout float roughness) {
    vec2 q=root.xy+root.z*vec2(.37,.76);
    vec3 bundle=rlGrain(q*41.);
    float strand=rlGrain(q*267.).x-.5;
    float dye=.73+.39*bundle.x+.33*strand;
    float bleaching=smoothstep(.31,1.,height);
    albedo*=max(.23,dye)*mix(vec3(.72,.69,.66),vec3(1.20,1.15,1.08),bleaching);
    roughness=clamp(roughness+.074*strand,.075,.96);
    vec3 flyaway=vec3(bundle.yz,strand)*(.024+.092*bleaching);
    vec3 t=tangent+flyaway;
    tangent=t*inversesqrt(max(dot(t,t),1.e-8));
}

vec3 rlBench(vec3 c, vec3 p) {
    vec2 q=p.xz+vec2(.13,.61)*p.y;
    float finish=.13*rlGrain(q*5.).x+.085*rlGrain(q*46.).x+.093*rlGrain(q*163.).x;
    float hairline=smoothstep(.79,1.,rlGrain(vec2(q.x-.36*q.y,q.y)*vec2(5.,285.)).x);
    float pool=exp(-.16*dot(q-vec2(-1.3,-.8),q-vec2(-1.3,-.8)));
    float detail=.155+(.38+.62*rlDetail)*(finish-.155+.13*hairline);
    return c*(.44+.42*pool+detail);
}

vec3 rlTissue(vec3 c, vec3 p, vec3 n, vec3 rd) {
    vec2 q=p.xz+vec2(.26,.77)*p.y;
    float lobes=.64*rlGrain(q*11.).x+.36*rlGrain(q*38.).x;
    vec3 cells=rlGrain(q*135.);
    float pore=smoothstep(.68,.96,cells.x)*(.28+.72*rlDetail);
    float speck=smoothstep(.56,.86,lobes+.23*(cells.x-.5));
    vec3 blood=mix(vec3(.89,.94,.95),vec3(1.08,.83,.75),lobes);
    float rim=pow(1.-clamp(abs(dot(n,rd)),0.,1.),3.);
    return c*blood*(1.-.24*speck-.17*pore)+vec3(.092,.026,.013)*rim;
}

// A broad lobe accounts for extra interreflection in rough conductors.
// Empirical compensation, not a directional-albedo lookup.
vec3 rlMetalBounce(vec3 c, float metal, float roughness, vec3 n, vec3 v) {
    float loss=.43*roughness*roughness*(1.-.35*clamp(dot(n,v),0.,1.));
    return c/(1.-clamp(metal,0.,1.)*min(.38,loss));
}

// A grazing edge and a broad key reflected in a second, finer layer. Keep
// existing cast shadows by weighting the layer with incident scene brightness.
vec3 rlFinish(vec3 c, vec3 p, vec3 n, vec3 v, float amount, float spread) {
    vec2 q=p.xy+vec2(.21,.79)*p.z;
    float mottling=.66*rlGrain(9.*q).x+.34*rlGrain(44.*q).x;
    float tooth=rlGrain(q*168.).x;
    vec3 w=normalize(vec3(-.63,.79,.48));
    float nl=max(0.,dot(w,n));
    float rim=1.-clamp(abs(dot(n,v)),0.,1.);
    float strength=smoothstep(.006,.28,dot(c,vec3(.21,.72,.07)));
    vec3 reflected=reflect(-v,n);
    float band=pow(clamp(dot(reflected,w),0.,1.),spread*(.74+.57*tooth));
    float fill=pow(clamp(dot(reflected,normalize(vec3(.65,.4,-.74))),0.,1.),.74*spread);
    vec3 coat=vec3(.97,.93,.85)*band+vec3(.63,.78,1.)*fill;
    float occlusion=.69+.41*nl+.26*mottling+.076*(tooth-.5)*rlDetail;
    return c*occlusion+strength*amount*(coat+.36*rim*rim*vec3(.64,.81,1.));
}
