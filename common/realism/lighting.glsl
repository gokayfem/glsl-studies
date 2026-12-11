// Lighting for module specimens. All inputs are linear reflectances or radiances.
// GGX with correlated masking, Schlick Fresnel and finite source broadening.
// References and limitations: common/realism/README.md
uniform vec2 uResolution;
uniform int uLightMode;
uniform int uCamMode;
uniform float uLightAzimuth;
out vec4 fragColor;

struct RlSurface {
    float d;       // Height on a relief, signed distance on a solid.
    vec3 pigment;
    float roughness;
    float metal;
    float translucency;
    float cavity;
};

vec3 rlKey() {
    vec3 k = uLightMode == 2 ? vec3(-.95,.24,.12) :
             uLightMode == 3 ? vec3(.36,.48,-.92) : vec3(-.62,.82,.55);
    float c = cos(uLightAzimuth), s = sin(uLightAzimuth);
    k.xz = mat2(c,s,-s,c)*k.xz;
    return normalize(k);
}

vec3 rlRoom(vec3 r, float rough) {
    // Window, black flag and edge strip, all fixed in the world.
    float b = .012 + .62*rough*rough;
    vec3 room = mix(vec3(.038,.025,.019),vec3(.26,.33,.40),smoothstep(-.4,.7,r.y));
    vec2 q = vec2(r.z+.08,r.y-.51)/max(.12,-r.x);
    vec2 d = abs(q)-vec2(.78,.46);
    float pane = (1.-smoothstep(-b,b,max(d.x,d.y)))*smoothstep(.15,.65,-r.x);
    pane *= .35+.65*smoothstep(.012,.022+b,abs(q.x-.22));
    room += vec3(3.9,3.65,3.25)*pane;
    room += vec3(1.9,2.4,3.)*(1.-smoothstep(.045,.055+b,abs(r.y-.26)))*smoothstep(.37,.8,r.x);
    room *= .35+.65*smoothstep(.04,.16+b,abs(r.x+.26*r.z));
    return room;
}

float rlFifth(float x) { float x2=x*x; return x2*x2*x; }

vec3 rlShade(RlSurface mat, vec3 n, vec3 v, float visibility) {
    vec3 l=rlKey(), h=normalize(l+v);
    float nl=sat(dot(n,l)), nv=clamp(dot(n,v),.001,1.);
    float nh=sat(dot(n,h)), vh=sat(dot(v,h));
    float rough=clamp(mat.roughness,.055,1.);
    float a2=max(.004,pow(rough,4.));
    float m=nh*nh*(a2-1.)+1.;
    float distribution=a2/(PI*m*m);
    float gV=nl*sqrt(a2+(1.-a2)*nv*nv);
    float gL=nv*sqrt(a2+(1.-a2)*nl*nl);
    float geometry=.5/max(gV+gL,.0001);
    vec3 base=clamp(mat.pigment,vec3(.001),vec3(.985));
    vec3 f0=mix(vec3(.037),base,mat.metal);
    vec3 fresnel=mix(f0,vec3(1),rlFifth(1.-vh));
    vec3 diffuse=base*(1.-mat.metal)*(1.-fresnel)/PI;
    vec3 direct=vec3(3.8,3.48,3.12)*nl*visibility*(diffuse+fresnel*distribution*geometry);
    vec3 sky=mix(vec3(.21,.14,.105),vec3(.43,.52,.64),n.y*.5+.5);
    vec3 envF=mix(f0,max(vec3(1.-rough),f0),rlFifth(1.-nv));
    vec3 indirect=sky*base*(1.-mat.metal)*(1.-envF);
    indirect+=rlRoom(reflect(-v,n),rough)*envF*(1.-.43*rough);
    float wrap=sat((.42-dot(n,l))/1.42);
    vec3 through=mat.translucency*wrap*sqrt(base)*vec3(.88,.68,.42);
    return (direct+indirect+through)*clamp(mat.cavity,.12,1.);
}

vec4 rlDisplay(vec3 linear) {
    vec3 c=max(linear,vec3(0));
    c=c/(.72+c);
    c=pow(c,vec3(1./2.2));
    if(uLightMode==1)c=vec3(dot(c,vec3(.2126,.7152,.0722)));
    return vec4(clamp(c,.019,.992),1.);
}
