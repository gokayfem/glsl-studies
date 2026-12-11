// An approximation for each study's own sky, not a spectral atmosphere.
// Air mass increases at low elevation. The aerosol lobe follows the actual sun.
vec3 rlSky(vec3 sky, vec3 direction, vec3 sun) {
    vec3 v=direction*inversesqrt(max(1.e-8,dot(direction,direction)));
    float elevation=clamp(v.y,0.,1.);
    float mu=clamp(dot(v,sun),-1.,1.);
    float path=1./sqrt(.014+elevation*elevation);
    vec3 transmittance=exp(-vec3(.018,.039,.082)*path);
    float phase=(1.-.76*.76)/pow(1.+.76*.76-1.52*mu,1.5);
    vec3 scatter=vec3(.26,.47,.83)*(.65+.33*mu*mu);
    vec3 warm=mix(vec3(1.,.46,.17),vec3(1.,.92,.79),smoothstep(.02,.45,sun.y));
    float daylight=smoothstep(-.13,.07,sun.y);
    vec3 air=sky*transmittance+scatter*(1.-transmittance)
             +warm*(1.-exp(-.042*path))*(.22+.12*phase);
    return mix(sky,air,daylight);
}

// Broken rock and looser material on horizontal surfaces. Both frequencies
// fade to their means before a pixel covers a full feature.
vec3 rlOutcrop(vec3 c, vec3 p, vec3 n, float footprint) {
    vec2 q=p.xz+vec2(.33,.51)*p.y;
    float broad=rlGrain(q*.027).x-.5;
    float cluster=(rlGrain(q*.24).x-.5)*(1.-smoothstep(.85,4.,footprint));
    float stone=(rlGrain(q*1.62).x-.5)*(1.-smoothstep(.18,.63,footprint));
    float steep=1.-smoothstep(.32,.91,n.y);
    float bed=sin(p.y*1.7+11.*broad)*steep*(1.-smoothstep(.58,2.4,footprint));
    // Large-scale variations in skylight across ridges, anchored in the terrain.
    float cover=.67*rlGrain(q*.0017).x+.33*rlGrain(q*.0041).x;
    vec3 incident=mix(vec3(.61,.72,.87),vec3(1.12,1.064,.98),smoothstep(.24,.73,cover));
    return c*incident*max(.43,1.+.42*broad+.59*cluster+.56*stone+.089*bed)
           *mix(vec3(1.),vec3(1.07,1.,.935),steep);
}
