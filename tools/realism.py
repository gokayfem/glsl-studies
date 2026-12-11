"""Generate opt-in production fragments while keeping raw studies reusable."""
from functools import lru_cache
import math
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1] / "common" / "realism"
FORMS = {2, 5, 6, 7, 8, 9, 11, 12, 16, 18, 105, 107, 115, 119}
SOLIDS = {13, 14, 15, 17, 19, 101, 104, 106, 108, 110, 111, 112, 113, 114, 116, 117, 118, 120}


@lru_cache(None)
def shader(name):
    return (ROOT / (name + ".glsl")).read_text(encoding="utf8")


def specimen(key, module):
    group, number = key.split("/")
    index = int(number) + (100 if group == "materials" else 0)
    layers = [module, f"#define RL_ID {index}", shader("lighting")]
    if index in FORMS:
        layers.extend(("#define RL_MOUNTED", shader("relief"), shader("forms"), shader("solid")))
    elif index in SOLIDS:
        layers.append(shader("solid"))
    else:
        layers.extend((shader("relief"), shader("plane")))
    return "\n".join(layers)


# Dedicated shaders for the three reference renders. Both variants
# and the original fragments are independently usable, with no runtime includes.
VARIANTS = {"mechanical/02": "gear", "leaves/01": "leaf", "plants/15": "berry"}

# Frequency in scene units, relief slope, ratio of lengthwise to crosswise
# frequency, and strength of the studio cards in reflected radiance.
FINISH = {
    "animal": (138, .054, .49, .23),
    "ceramics": (104, .031, .91, .35),
    "construction": (83, .077, .17, .39),
    "deformation": (103, .027, .52, .25),
    "electronics": (162, .019, .35, .37),
    "fibres": (146, .038, .17, .20),
    "foams": (101, .034, .93, .26),
    "food": (96, .080, .84, .27),
    "fungi_marine": (111, .064, .61, .24),
    "granular": (155, .115, .93, .27),
    "ice": (118, .032, .43, .27),
    "interfaces": (106, .0, .48, .38),
    "liquids": (63, .012, .55, .30),
    "mechanical": (145, .046, .085, .51),
    "metals": (184, .043, .095, .53),
    "minerals": (119, .036, .83, .30),
    "optics": (160, .004, .84, .16),
    "plants": (128, .065, .55, .26),
    "sculpt": (148, .063, .77, .28),
    "skin": (130, .051, .94, .22),
    "textiles": (191, .079, .19, .18),
    "thermal": (124, .044, .54, .24),
    "urban": (68, .086, .38, .23),
    "wear": (118, .091, .29, .37),
}
# Drawings and planar reconstructions. Fibre relief, specular gain, grain, lay.
SUPPORT = {
    "print": (1., .012, .21, .28),
    "textiles": (1., .025, .25, .13),
    "construction": (1., .026, .19, .19),
    "wear": (1., .056, .22, .44),
    "liquids": (.63, .068, .046, .91),
    "ice": (.87, .071, .071, .33),
    "minerals": (.95, .081, .126, .69),
    "plants": (1., .039, .143, .63),
    "animal": (.78, .036, .12, .81),
}


def glsl_numbers(values):
    return ", ".join(str(float(x)) for x in values)


def surface_functions(key, source):
    """Decorate the library's known lighting entry points, leaving callers intact.

    Match definitions only. Keep qualifiers such as out on the forwarding
    declaration. Compiling both paths in CI catches signature changes.
    """
    group = key.split("/")[0]
    finish = FINISH.get(group, (89, .038, .85, .21))
    # Polished or coated faces need much smaller normal excursions than
    # machined metal, porcelain or shell. Keep the flake and enamel layers.
    finish = {
        "metals/01": (144, .009, .12, .30),
        "metals/03": (180, .004, .87, .19),
        "animal/05": (126, .028, .71, .19),
        "animal/07": (129, .013, .83, .18),
        "thermal/09": (115, .021, .31, .19),
        "electronics/05": (121, .006, .60, .10),
    }.get(key, finish)
    normals = {"calcNormal", "calcNormalHero", "calcHeroNormal", "normalAt",
               "surfaceNormal", "toolNormal", "calcBellNormal", "calcFloorNormal",
               "calcClayNormal", "calcColumnNormal", "calcGrayNormal", "calcArmNormal",
               "calcSmokeNormal"}
    rooms = {"studio", "studioSky", "studioEnv", "sampleStudioEnv", "evalStudioEnv",
             "sampleStudioSky", "evalEnv", "sampleEnv", "getStudioEnv", "evalArenaEnv"}
    if group in {"liquids", "optics", "deformation"}:
        rooms.add("sky")
    hooks = set()
    normals_in = {"n", "N", "N_geom", "nGeom", "Ngeom", "nBase", "normal"}
    eyes = {"rd", "V", "v", "view", "viewDir", "eyeDir"}

    def decorate(match):
        name, args = match.groups()
        params = [s.split() for s in args.split(",")]
        if not params[0] or len(params[0]) < 2 or params[0][-2] != "vec3":
            return match[0]
        names = [p[-1] for p in params]
        point = names[0]
        if key == "terrain/18" and name == "sky":
            # The vent scene is lit by an underwater lamp. No daylight sky.
            return match[0]
        if group.startswith("vfx") and name in {"acesFilmic", "acesFilm", "acesToneMap",
                                                "acesFilmicSoft", "acesTonemap"}:
            # A hot core loses saturation as all three channels approach white.
            power = ".34" if group == "vfx_realistic" else ".14"
            call = (f"mix(rlBase, vec3(max(rlBase.r, max(rlBase.g, rlBase.b))), {power} * "
                    f"smoothstep(1.7, 11., dot({point}, vec3(.2126,.7152,.0722))))")
        elif group == "terrain" and name in {"sky", "skyColor", "skyEnv"}:
            call = f"rlSky(rlBase, {point}, {names[1]})"
        elif group == "terrain" and (name == "material" or name.endswith("Material")):
            px = next((x for x in names if x in ("px", "footprint")), "0.")
            if key == "terrain/18":
                call = f"rlBase * (.8 + .45*rlGrain({point}.xz*24.).x)"
            else:
                call = f"rlOutcrop(rlBase, {point}, {names[1]}, {px})"
        elif name in {"shadeBench", "floorColor", "shadeFloor", "shadeArenaFloor",
                      "shadeGround", "benchColor", "shadeSandBed", "shadeSlateBench"} and point in {"p", "fp", "pos", "P", "world"}:
            call = f"rlBench(rlBase, {point})"
        elif ((name.startswith("shade") or name in {"colorHit", "opaque"})
              and point in {"p", "pWorld", "P", "pos", "world"}
              and normals_in.intersection(names[1:3]) and eyes.intersection(names[1:3])
              and all(param[-2] == "vec3" for param in params[1:3])):
            normal = next(n for n in names[1:3] if n in normals_in)
            eye = next(n for n in names[1:3] if n in eyes)
            view = "-rd" if eye == "rd" else eye
            pigment = "rlBase"
            if group == "skin" and name not in {"shadeBone", "shadeDroplet"}:
                pigment = f"rlTissue(rlBase, {point}, {normal}, {eye})"
            strength, power = {
                "metals": (.39, 34.), "animal": (.14, 24.), "ceramics": (.23, 42.),
                "food": (.14, 17.), "skin": (.093, 14.), "plants": (.096, 24.),
                "urban": (.083, 29.), "textiles": (.067, 12.), "optics": (.075, 46.),
                "minerals": (.22, 32.), "foams": (.11, 27.),
            }.get(group, (.115, 21.))
            if key in ("animal/05", "animal/07", "metals/03"):
                strength *= .36
            call = f"rlFinish({pigment}, {point}, {normal}, {view}, {strength}, {power})"
        elif name == "evalDirectLight" and {"N", "V", "metallic"} <= set(names) and (
                "rough" in names or "roughness" in names):
            rough = "rough" if "rough" in names else "roughness"
            call = f"rlMetalBounce(rlBase, metallic, {rough}, N, V)"
        elif (name in normals or (group == "fibres" and name.endswith("Normal"))):
            call = f"rlNormalDetail({point}, rlBase, {glsl_numbers(finish[:3])})"
        elif name in rooms:
            rough = next((n for n in names if n in ("rough", "roughness")), ".23")
            direction = names[1] if group == "interfaces" else point
            if group in {"mechanical", "construction"}:
                direction += ".xzy"
            call = f"rlStudio(rlBase, {direction}, clamp({rough}, .0, 1.), {finish[3]})"
        elif group == "fibres" and name in {"shadeFilamentLight", "shadeSilkLight",
                                             "shadeMembraneLight"} and "lCol" in names:
            call = ("rlBase + .064*lCol*exp(-26.*abs(dot(T,L+V))) * "
                    "pow(max(0.,1.-abs(dot(T,V))),2.)")
        elif group == "fur" and name == "studioBackdrop":
            call = "rlBase * (.72 + .24*clamp(rd.y+.38,0.,1.))"
        elif group == "fur" and name == "furShadeFibre":
            # A broad forward lobe for fibre bundles lit from behind.
            call = ("rlBase + .16 * sqrt(max(albedo, vec3(0.))) * "
                    "pow(max(0., -dot(V,L)), 4.) * (1. - abs(dot(T,L)))")
        else:
            return match[0]
        hooks.add(name)
        original = "rlBase_" + name
        return (f"vec3 {original}({args});\nvec3 {name}({args}) {{\n"
                f"    vec3 rlBase = {original}({', '.join(names)});\n"
                f"    return {call};\n}}\nvec3 {original}({args}) {{")

    source = re.sub(r"^vec3\s+(\w+)\s*\(([^(){};]*)\)\s*\{", decorate, source, flags=re.M)
    return source, hooks


def change(source, old, new):
    if old not in source:
        raise ValueError(f"Realism integration point disappeared: {old!r}")
    return source.replace(old, new, 1)


@lru_cache(None)
def prism_profile(blur):
    """Integrate the fixed ice prism distribution once during assembly.

    Same 256 midpoint rays, wavelength indices, exit condition and Fresnel
    power as volumes/examples/experiment_common.glsl. Only angle varies.
    """
    def transmit(ci, ct, eta):
        rs = (ci - eta * ct) / (ci + eta * ct)
        rp = (eta * ci - ct) / (eta * ci + ct)
        return 1 - .5 * (rs * rs + rp * rp)

    count, low, spacing = 321, .28, .002
    table = [[0., 0., 0.] for _ in range(count)]
    for band, eta in enumerate((1.307, 1.311, 1.317)):
        for j in range(256):
            sine = (j + .5) / 256
            incidence = math.asin(sine)
            entry = math.asin(sine / eta)
            exit_angle = math.pi / 3 - entry
            out = eta * math.sin(exit_angle)
            if out >= 1:
                continue
            deviation = incidence + math.asin(out) - math.pi / 3
            power = transmit(math.cos(incidence), math.cos(entry), eta)
            power *= transmit(math.cos(exit_angle), math.sqrt(1 - out * out), 1 / eta)
            # Skip the tails below exp(-64) when constructing the table.
            center = (deviation - low) / spacing
            reach = 8 * blur / spacing
            for k in range(max(0, math.floor(center - reach)),
                           min(count, math.ceil(center + reach) + 1)):
                table[k][band] += power * math.exp(-((k - center) * spacing / blur)**2) / (256 * blur)
    rows = ",\n".join("    vec3(" + ", ".join(f"{v:.8e}" for v in row) + ")" for row in table)
    return f"""// Ice profile for a {blur} radian spread. Use uReference for direct quadrature.
const vec3 rlIce[{count}]=vec3[{count}](
{rows});
vec3 rlPrism(float angle, float width) {{
    if (uReference!=0) return iceRefraction(angle,width);
    float f=clamp((angle-{low})/{spacing},0.,{count-1}.);
    int i=clamp(int(f),1,{count-3});
    float u=f-float(i);
    vec3 a=rlIce[i-1], b=rlIce[i], c=rlIce[i+1], d=rlIce[i+2];
    vec3 value=b+.5*u*((c-a)+u*((2.*a-5.*b+4.*c-d)+u*(3.*(b-c)+d-a)));
    return max(value,vec3(0.));
}}
"""


def experiment(number, source):
    """Improve quadrature without changing physical dimensions or lookup data."""
    source = re.sub(r"int steps = uReference != 0 \? (\d+) : (\d+);",
                    lambda m: f"int steps = uReference != 0 ? {m[1]} : {int(m[2])*3//2};",
                    source)
    if number in (32, 33, 34):
        # Twelve equal-area samples, in opposite pairs. Each annulus has
        # four samples and a center at its mean squared radius.
        i = source.index("vec2 diskOffset(")
        j = source.index("float diskSampleAngle(", i)
        source = source[:i] + """vec2 diskOffset(int index, float radius) {
    float ring = float(index/4);
    float angle = .5*pi*float(index%4) + .47*ring;
    return radius*sqrt((ring+.5)/3.)*vec2(cos(angle),sin(angle));
}
""" + source[j:]
        if number == 32:
            source = change(source, "k < 5; k++", "k < 12; k++")
            return change(source, "airy(x.b)) / 25.", "airy(x.b)) / 60.")
        source = change(source, "j < 5; j++", "j < 12; j++")
        return change(source, "dropletPhase(sampleAngle) * .2", "dropletPhase(sampleAngle) / 12.")
    if number in (22, 26, 36, 37):
        old, new = {22: (32, 64), 26: (96, 144), 36: (12, 24), 37: (64, 96)}[number]
        source = change(source, f"j < {old}; j++", f"j < {new}; j++")
        source = source.replace(f"/ {old}.", f"/ {new}.")
        if number == 26:
            # Preserve the integrated energy of the original wake.
            source = change(source, "L += plume *", "L += (96./144.) * plume *")
    if number in (29, 30):
        blur = .012 if number == 29 else .008
        # Some GLSL backends approximate asin too coarsely near the critical
        # angle. Evaluate the same Snell paths directly from their direction
        # cosines so the reference stays comparable across drivers.
        i = source.index("        float incidence = asin(")
        j = source.index("        sum += weight * transmission", i)
        source = source[:i] + """        float s = (float(j) + .5) / 256.;
        float c = sqrt(1. - s*s);
        vec3 entrySin = s / index;
        vec3 entryCos = sqrt(1. - entrySin*entrySin);
        const float sin60 = .8660254037844386;
        vec3 exitSine = index * (sin60 * entryCos - .5 * entrySin);
        vec3 exitCos = .5 * entryCos + sin60 * entrySin;
        vec3 cosOut = sqrt(max(vec3(0.), 1. - exitSine * exitSine));
        vec3 deviation = atan(s,c) + atan(exitSine, max(cosOut,vec3(1.e-8))) - pi / 3.;
        vec3 z = (angle - deviation) / blur;
        vec3 weight = exp(-z*z);
        vec3 transmission = interfaceTransmission(vec3(c), entryCos, index) *
                            interfaceTransmission(exitCos, cosOut, 1. / index);
""" + source[j:]
        source = change(source, " * iceRefraction(", " * rlPrism(")
        source = change(source, "vec3 experiment(", prism_profile(blur) + "vec3 experiment(")
        source = change(source, "(.82 + .32 * mist)",
                        "(.59 + .63 * mist + .14 * grain(vec3(uv*13.,.07*uTime)))")
    return source


def enhance(key, source):
    group, number = key.split("/")
    if key in VARIANTS:
        return shader("variants/" + VARIANTS[key]), "", None
    source, hooks = surface_functions(key, source)
    library = shader("surface") if hooks else ""
    sheet = None
    if group == "terrain":
        if key == "terrain/18":
            source = change(source, "float dt = stop / 28.;", "float dt = stop / 48.;")
            source = change(source, "k < 28; k++", "k < 48; k++")
            source = change(source, "1.2 * cone", "1.54 * cone")
        else:
            library += shader("atmosphere")
    elif group == "fur":
        # All ten species expose the same public sample signature.
        source = change(source, "\nvec4 furSample(", "\nvec4 rlSampleLock(")
        call = "vec3 furRender(vec3 ro, vec3 rd, FurSpec s) {"
        source = change(source, "\n" + call, """
vec4 furSample(vec3 p, vec3 n, float h, float hNorm, FurSpec s,
               out vec3 tangent, out vec3 albedo, out float rough, out int compId) {
    vec4 field=rlSampleLock(p,n,h,hNorm,s,tangent,albedo,rough,compId);
    if(field.a>.005) rlLock(p-h*n,hNorm,tangent,albedo,rough);
    return field;
}
""" + call)
    elif group == "leaves":
        library = shader("surface")
        p = "P" if number == "11" else "p"
        vein = "0." if number == "09" else "veinMask"
        anchor = "float NoL = max(dot(Nf, keyDir), 0.0);"
        source = change(source, anchor,
                        f"albedo = rlLeaf(albedo, {p}, {vein}, 1.);\n"
                        f"    Nf = rlNormalDetail({p}, Nf, 123., .087, .48);\n    " + anchor)
    elif group == "mechanical" and "float lay=toolPhase(p,hit.y);" in source:
        source = change(source, "rough+=.014*grain;",
                        """float tool = rlGrain(vec2(lay*.59,p.z*2.3)).x - .5;
    float patina = rlGrain(p.xy*8. + p.z).x;
    grain += 2.*tool*filtering;
    rough=clamp(rough+.046*grain+.092*smoothstep(.58,.94,patina),.052,.86);
    tint*=.86+.19*patina+.108*grain;""")
        source = change(source, "dot(tangent,halfVector)/.23", "dot(tangent,halfVector)/.122")
        source = change(source, "vec3(.42,.37,.30)", "vec3(1.36,1.21,1.04)")
    elif group == "interfaces":
        source = change(source, "stone += vec3(.15, .14, .105)",
                        "stone = rlBench(stone, p);\n    stone += vec3(.15, .14, .105)")
    elif group == "volumes" and int(number) <= 20:
        # More optical-depth samples on the eye and lamp paths. Retain the
        # higher reference settings and the same physical integration length.
        source = change(source, "144 : 64", "144 : 96")
        source = source.replace("32 : 12", "32 : 20")
        if int(number) <= 10:
            source = change(source, "16 : 6", "16 : 10")
            source = change(source, "scatter += T * (1. - stepT) * albedo * source;",
                            """// Broad diffuse fill from light scattered in optically thick regions.
            vec3 bounce = .18 * (1. - skyT) * albedo * (ambient + .08 * lamp.irradiance);
            scatter += T * (1. - stepT) * albedo * (source + bounce);""")
    elif group == "volumes" and 21 <= int(number) <= 40:
        source = experiment(int(number), source)
    elif group == "volumes" and number == "41":
        source = change(source, "vec3 col = sceneCol * fogTrans + fogLight;",
                        "vec3 col = sceneCol * fogTrans + fogLight * (1. + .24*(1.-fogTrans));")
    elif group in SUPPORT and (not hooks or group == "liquids"):
        library = shader("surface") + shader("paper")
        sheet = SUPPORT[group]
        if key in ("plants/07", "plants/08", "print/01", "print/03", "wear/10",
                   "wear/16", "minerals/11", "textiles/03"):
            sheet = (.64*sheet[0], .55*sheet[1], .56*sheet[2], sheet[3])
    return source, library, sheet


def fibre_camera(source, preset):
    """Match the gallery when the host leaves the eye and target coincident."""
    marker = "uniform int   uDebugMode;"
    header, body = source.split(marker, 1)
    helpers = f"""
// A zero light mask with a valid, explicit camera still means lights off.
bool rlUsePreset() {{ return distance(uCamPos, uCamTarget) < 1.e-5; }}
int rlLightMask() {{ return rlUsePreset() && uLightMask==0 ? 7 : uLightMask; }}
float rlAccent() {{
    return rlUsePreset() && uInternalLight==0. ? {preset["uInternalLight"]} : uInternalLight;
}}
"""
    body = change(body, "vec3 ro = uCamPos;",
                  f"vec3 ro = rlUsePreset() ? vec3({glsl_numbers(preset['uCamPos'])}) : uCamPos;")
    body = change(body, "normalize(uCamTarget - ro)",
                  f"normalize((rlUsePreset() ? vec3({glsl_numbers(preset['uCamTarget'])}) : uCamTarget) - ro)")
    body = body.replace("uLightMask", "rlLightMask()").replace("uInternalLight", "rlAccent()")
    return header + marker + helpers + body


def render(key, source, kind, preset):
    """Generate one self-contained WebGL2 fragment. No changes to library files."""
    group, number = key.split("/")
    if kind == "Module":
        source = specimen(key, source)
        kind, library, sheet = "Specimen", "", None
    else:
        source, library, sheet = enhance(key, source)
    if group == "fibres" and int(number) <= 10:
        source = fibre_camera(source, preset)
    if group in {"leaves", "fibres"} and "uLightPreset ==" in source:
        # Translate shared host controls to the two older preset conventions.
        back = 1 if group == "leaves" else 3
        light = f"(uLightMode==2 ? 2 : uLightMode==3 ? {back} : uLightPreset)"
        source = source.replace("uLightPreset ==", light + " ==")
    # Only offset raster reads. Pass the same resolution through to derivative,
    # LOD and aspect code, even during a close-up.
    has_camera = bool(re.search(r"uniform\s+int\s+[^;]*\buCamMode\b", source))
    has_light = bool(re.search(r"uniform\s+int\s+[^;]*\buLightMode\b", source))
    common = "\nprecision highp float;\nprecision highp int;\nvec2 rlPixel;\nuniform int uPixelSamples;\n"
    footprint = ""
    if library:
        common += "float rlDetail;\n"
        footprint = "rlDetail = smoothstep(135., 890., uResolution.y);"
    if not has_camera:
        common += "uniform int uCamMode;\n"
    if not has_light:
        common += "uniform int uLightMode;\n"
    source = re.sub(r"\bgl_FragCoord\.(xy|x|y)\b", r"rlPixel.\1", source)
    source, substitutions = re.subn(r"^void\s+main\s*\(\s*(?:void)?\s*\)\s*\{",
                                    "void rlSample() {", source, flags=re.M)
    if substitutions != 1:
        raise ValueError(f"{key}: expected one fragment entry point")
    version, body = source.split("\n", 1)
    if not version.startswith("#version "):
        raise ValueError(f"{key}: missing version")
    # The experiment series exposes spectral radiance, so average it before
    # display mapping. Other studies already return display-referred RGB.
    radiance = group == "volumes" and 21 <= int(number) <= 40
    if radiance:
        body = change(body, "pow(L / (1. + L), vec3(1. / 2.2))", "L")
    center = "rlPixel = (rlPixel - .5*uResolution)*.4 + .5*uResolution;"
    camera = "" if has_camera else f"if(uCamMode==1) {center}"
    relief = "" if not sheet else (
        "c = rlSheet(c, (rlPixel-.5*uResolution)/uResolution.y, " + glsl_numbers(sheet) + ");")
    count = 2 if sheet or radiance or group.startswith("vfx") or group == "fibres" else 1
    # Unlit diagnostic views encode masks, normals or counters. Preserve those
    # values exactly at pixel centers instead of applying a photographic curve.
    debug = re.search(r"uniform\s+int\s+[^;]*?\b(uDebug(?:Mode)?)\b", source)
    bypass = ""
    if debug:
        bypass = f"if({debug[1]}!=0) {{ rlPixel=gl_FragCoord.xy; {camera} rlSample(); return; }}"
    # A modest scene-referred contrast change around an 18% grey card. Keep
    # the approved variants, module materials and calibrated experiments alone.
    exposure = ""
    if key not in VARIANTS and kind != "Specimen" and not radiance:
        gain = ".14" if group.startswith("vfx") else ".29"
        exposure = (f"mean *= 1. + {gain}*(mean-.18)/(mean+.18)"
                    "*(1.-min(mean,vec3(1.)));")
    linearize = "c" if radiance else "pow(max(c,vec3(0.)),vec3(2.2))"
    compression = "mean /= 1.+mean;" if radiance else ""
    if radiance and number not in {"22", "23", "27"}:
        # A shared radiance scale preserves the RGB ratios of a saturated
        # emitter better than applying the whole curve channel by channel.
        compression = ("float peak = max(mean.r, max(mean.g, mean.b));\n"
                       "    mean = mix(mean/(1.+mean), mean/(1.+peak), .37);")
    resolve = f"""
// Rotated grid. Use antipodal pairs for an unbiased two-sample preview.
void main() {{
    {footprint}
    {bypass}
    int count = uPixelSamples<=0 ? {count} : (uPixelSamples>=4 ? 4 : min(uPixelSamples,2));
    vec3 mean=vec3(0.);
    for(int i=0; i<count; ++i) {{
        vec2 offset = i<2 ? vec2(.125,.375) : vec2(.375,-.125);
        rlPixel = gl_FragCoord.xy + (count==1 ? vec2(0.) : (i%2==0 ? offset : -offset));
        {camera}
        rlSample();
        vec3 c = fragColor.rgb;
        {relief}
        mean += {linearize};
    }}
    mean /= float(count);
    {compression}
    {exposure}
    vec3 rgb = pow(max(mean,vec3(0.)),vec3(1./2.2));
    if(uLightMode==1) rgb=vec3(dot(rgb,vec3(.2126,.7152,.0722)));
    // Film toe and shoulder with a unit slope where they meet the midtones.
    vec3 toe=max(.046-rgb,vec3(0.)), over=max(rgb-.91,vec3(0.));
    rgb = min(rgb,vec3(.91)) + toe*toe/(.025+toe) + .087*over/(.087+over);
    fragColor=vec4(rgb,1.);
}}
"""
    return version + common + library + body + resolve, kind
