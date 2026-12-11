// Relief for studies built directly on a 2D support. Only add texture to
// the support where there is coverage. Preserve silhouettes and lettering.
vec3 rlSheet(vec3 c, vec2 p, float detail, float gloss, float grain, float lay) {
    grain*=.47+.53*rlDetail;
    vec3 wide=rlGrain(p*7.);
    vec3 fibre=rlGrain(vec2(p.x*lay,p.y+.21*p.x)*148.+.36*wide.x);
    vec3 tooth=rlGrain(p*295.);
    vec2 slope=fibre.yz*vec2(lay,1.)+.48*tooth.yz;
    float lum=dot(c,vec3(.2126,.7152,.0722));
    vec2 bump=vec2(dFdx(lum),dFdy(lum));
    // Large discontinuities belong to silhouettes.
    bump*=1.-smoothstep(.054,.23,length(bump));
    vec3 n=normalize(vec3(slope*grain-bump*5.,1.));
    vec3 v=normalize(vec3(-.36*p,1.)), l=normalize(vec3(-.42,.56,.86));
    float lambert=dot(l,n)-l.z;
    float specular=pow(max(dot(n,normalize(l+v)),0.),58.);
    float fleck=(tooth.x-.5)*.31+(wide.x-.5)*.39+(fibre.x-.5)*.47;
    float weight=smoothstep(.03,.30,lum);
    return c*(1.+detail*(.46*lambert+grain*fleck)*weight)+gloss*specular*weight;
}
