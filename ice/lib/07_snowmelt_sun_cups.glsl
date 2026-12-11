#version 300 es
// Hash adapted from David Hoskins, Hash without Sine. See THIRD_PARTY_NOTICES.md.
// Credits: https://github.com/gokayfem/glsl-studies/blob/main/credit.md#shader-ice-lib-07-snowmelt-sun-cups
// Ablation hollows in granular spring snow on a rolling alpine slope.
// uResolution is the viewport size in pixels.
precision highp float;
precision highp int;
uniform vec2 uResolution;
uniform int uLightMode; // 0 studio, 1 neutral, 2 grazing, 3 backlit
uniform int uCamMode;   // 1 macro
out vec4 fragColor;

// A smooth shoulder preserves separation between the brightest ice facets.
vec4 resolveSnow(vec3 rgb) {
    vec3 high = max(rgb - .82, vec3(0));
    rgb = min(rgb, vec3(.82)) + .17 * (1.0 - exp(-high / .17));
    if (uLightMode == 1) rgb = vec3(dot(rgb, vec3(.2126,.7152,.0722)));
    return vec4(rgb, 1);
}

float hash(vec2 p) {
    vec3 q = fract(p.xyx * vec3(.1031,.11369,.13787));
    q += dot(q,q.yzx+19.19);
    return fract((q.x+q.y)*q.z);
}
float noise2(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f*f*(3.0-2.0*f);
    return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
               mix(hash(i+vec2(0,1)),hash(i+1.0),f.x),f.y);
}
vec2 sceneCoord() {
    return (2.0*gl_FragCoord.xy-uResolution)/max(1.0,min(uResolution.x,uResolution.y));
}

float fbm(vec2 p) {
    mat2 twist = mat2(1.68,1.20,-1.20,1.68);
    float sum = 0.0, amplitude = .53;
    for(int i=0;i<4;i++) {
        sum += amplitude*noise2(p);
        p = twist*p+vec2(3.2,7.1);
        amplitude *= .5;
    }
    return sum;
}

// Normal taps and consecutive march steps often use the same nine
// basins. Cache their centres and curvatures per fragment.
vec2 cachedCell;
bool populated = false;
mat3 centresX, centresY, curvature;
void prepareBasins(vec2 cell) {
    if (populated && all(equal(cachedCell, cell))) return;
    populated = true;
    cachedCell = cell;
    for(int j=0;j<3;j++) for(int i=0;i<3;i++) {
        vec2 id = cell+vec2(i-1,j-1);
        vec2 centre = id+.5+.76*(vec2(hash(id+1.3),hash(id+3.8))-.5);
        centresX[j][i] = centre.x;
        centresY[j][i] = centre.y;
        curvature[j][i] = .83+.35*hash(id+4.6);
    }
}
float terrain(vec2 p) {
    vec2 q = p*2.8;
    q += .46*vec2(noise2(q*.64),noise2(q*.64+5.1));
    float basin = 4.0;
    prepareBasins(floor(q));
    for(int j=0;j<3;j++) {
        vec3 dy = q.y-centresY[j];
        vec3 dx = q.x-centresX[j]+.19*dy;
        vec3 curves = (dx*dx+dy*dy)*curvature[j];
        for (int i=0;i<3;i++) {
            float blend = max(.0,.11-abs(basin-curves[i]))/.11;
            basin = min(basin,curves[i])-.0275*blend*blend;
        }
    }
    float rolling = .126*sin(1.26*p.x+.49*p.y)+.074*sin(2.3*p.y-.67*p.x);
    return rolling+.183*(1.0-exp(-3.6*basin))+.0065*noise2(p*26.0);
}
float traceHeight(vec3 ro,vec3 rd,out float h) {
    float t = (.53-ro.z)/rd.z;
    for(int i=0;i<43;i++) {
        vec3 p = ro+t*rd;
        h = terrain(p.xy);
        float gap = p.z-h;
        if(gap<.0018) return t;
        t += max(.001,gap/(.85-rd.z));
    }
    h = terrain((ro+t*rd).xy);
    return t;
}
float trace(vec3 ro,vec3 rd) {float h; return traceHeight(ro,rd,h);}
void main() {
    vec2 uv = sceneCoord();
    if (uCamMode == 1) uv = .4*uv + vec2(.04,-.31);
    vec3 ro = vec3(.16,-1.8,1.12);
    vec3 rd = normalize(vec3(.60*uv.x,1.1,-.80+.32*uv.y));
    if(rd.z>-.04) {fragColor=resolveSnow(vec3(.76,.84,.88));return;}
    float h;
    float t = traceHeight(ro,rd,h);
    vec3 p = ro+t*rd;
    float e = max(.002,min(.015,.0009*t));
    vec3 n = normalize(vec3(terrain(p.xy-vec2(e,0))-terrain(p.xy+vec2(e,0)),
                            terrain(p.xy-vec2(0,e))-terrain(p.xy+vec2(0,e)),2.0*e));
    vec3 sun = normalize(uLightMode == 2 ? vec3(-.92,.32,.16) :
                         uLightMode == 3 ? vec3(.24,.84,.37) : vec3(-.68,.42,.49));
    float visibility = 1.0;
    for(int i=1;i<=7;i++) {
        float stepLength = .030*float(i)*float(i)*.52;
        float clearance = h+.008+sun.z*stepLength-terrain(p.xy+sun.xy*stepLength);
        visibility = min(visibility,smoothstep(-.018,.023,clearance));
        if (visibility == 0.0) break;
    }
    float localDepth = h-.126*sin(1.26*p.x+.49*p.y)-.074*sin(2.3*p.y-.67*p.x);
    float snowGrain = fbm(p.xy*118.0);
    float light = max(dot(sun,n),0.0)*visibility;
    vec3 shade = mix(vec3(.47,.61,.73),vec3(.61,.72,.79),smoothstep(.0,.14,localDepth));
    vec3 snow = shade+vec3(.39,.30,.19)*light+.048*light;
    float dirt = smoothstep(.64,.83,snowGrain+.13*noise2(p.xy*23.0))*smoothstep(.22,.67,noise2(p.xy*2.2))*(1.0-smoothstep(.022,.082,localDepth));
    snow *= 1.0-.33*dirt;
    snow += .051*(snowGrain-.5)+.075*light*pow(noise2(p.xy*213.0),7.0);
    fragColor = resolveSnow(snow);
}
