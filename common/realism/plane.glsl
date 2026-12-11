void main() {
    float span=uCamMode==1?.39:1.;
    vec2 p=(gl_FragCoord.xy-.5*uResolution)*(2.*span/uResolution.y);
    float px=2.*span/uResolution.y;
    RlSurface a=rlRelief(p,px);
    vec2 e=vec2(max(.53*px,.00017),0.);
    vec2 slope=vec2(rlRelief(p+e.xy,px).d-rlRelief(p-e.xy,px).d,
                    rlRelief(p+e.yx,px).d-rlRelief(p-e.yx,px).d)/(2.*e.x);
    vec3 n=normalize(vec3(-slope,1.));
    vec3 l=rlKey();
    vec2 along=normalize(l.xy+vec2(.00001));
    float horizon=0.;
    // Signed height differences along the incident direction retain
    // narrow occluders missing from the footprint-averaged normal.
    for(int i=0;i<4;i++) {
        float run=max(.002,px)*exp2(float(i)*1.45);
        float dh=rlRelief(p+along*run,px).d-a.d;
        horizon=max(horizon,(dh-.00012)/run);
    }
    float visible=1.-.85*smoothstep(.04,.43,horizon*length(l.xy)-abs(l.z));
    vec3 v=normalize(vec3(-.25*p,1.));
    vec3 c=rlShade(a,n,v,visible);
    c*=.95+.10*vnoise(319.*p);
    c*=1.-.31*smoothstep(.11,2.72,dot(p-vec2(-.42,.35),p-vec2(-.42,.35)));
    fragColor=rlDisplay(c);
}
