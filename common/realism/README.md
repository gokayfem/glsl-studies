# Realism rendering

Build the [offline gallery](../../README.md#offline-gallery), open a study and choose **Render live**. Switch **Rendering** between Original and Realism to check the effect of the lighting, geometry and sampling. For a direct link, append an ID to the file name, as in `gallery.html#sculpt/05`. Start at 320 pixels on a slow device.

```sh
python3 tools/studies.py gallery
python3 tools/studies.py source leaves/01 --realism > ginkgo.frag
python3 tools/studies.py check --realism --webgl
```

The [assembler](../../tools/realism.py) emits GLSL ES 3.00. Draw a full-screen triangle and supply the framebuffer size in pixels as `uResolution`. For animated scenes set `uTime` in seconds. The gallery starts at 1.2 seconds. See the [viewer controls and validation](../../tools/README.md) and [credits](../../credit.md#realism-rendering).

## Three reference studies

| Study | Inspect in the live render |
| --- | --- |
| [Involute gears](variants/gear.glsl) | Trace the highlights from a tooth root onto its bevel. Tool marks change direction between the face and shaft. Steel and brass pick up different reflected light from the same studio. |
| [Ginkgo](variants/leaf.glsl) | Try Backlit and Macro. Pigment and veins vary across the blade. Watch the vein forks and curled rim as the five-second gust passes. |
| [Strawberry](variants/berry.glsl) | Compare the slant of the achenes near the tip and shoulder, the shadows beneath the calyx and the broken reflection across the skin. |

The variants are independent fragments. All other studies use either a host around an existing function or adjustments to the original camera shader during assembly. Their visible differences vary. A smoother integral may change only a narrow band of pixels in a calibrated optical study. The raw source and Original option remain available for reproducing the underlying experiments.

## How assembly works

- **Function modules.** The hosts evaluate 18 solid specimens, 14 reliefs wrapped around geometry and seven planar surfaces. [Forms](forms.glsl) keeps texture evaluation out of the distance march. [Solid](solid.glsl) handles the hit, normal, visibility and material, while [relief](relief.glsl) maps the varying function outputs into common surface parameters. The original illustrations can have different subjects, cameras or lighting. They are visual references for these 39 modules.
- **Materials.** [Lighting](lighting.glsl) uses a GGX distribution, correlated Smith masking, Schlick Fresnel and a procedural studio. [Surface](surface.glsl) adds object-space variation to selected normals and pigments, reflected light sources and an approximate energy correction on rough metals. Fur pigment follows the roots. [Planar relief](paper.glsl) attenuates local slope cues at sharp silhouettes. These are inexpensive approximations to scattering and environment lighting.
- **Terrain.** [Atmosphere](atmosphere.glsl) uses view elevation, sun direction and wavelength-dependent attenuation. Stone detail fades with the pixel footprint where available. The deep-sea vents in `terrain/18` retain their underwater lamp and integrate the plume in 48 steps.
- **Glass.** For each of the ten [interface scenes](../../interfaces/README.md), the gallery can splat 384 × 384 light packets into a 256 × 256 RGBA16F map. A change to the light or active scene time invalidates the cache. The camera still works without this target. Exported camera fragments need the receiver pass and its uniforms for projected caustics.
- **Volumes.** Denser optical-depth sampling preserves path lengths. The ice halo and sundogs reuse the fixed 256-ray prism calculation across pixels. The assembler tabulates 321 RGB values spaced 0.002 radians apart. Cubic interpolation reconstructs the distribution. Set `uReference = 1` for direct quadrature. The finite light disk in studies 32–34 uses twelve points in three equal-area annuli.
- **Sampling.** `uPixelSamples` accepts 0 (Auto), 1, 2 or 4. Rotated subpixel offsets leave the resolution uniform fixed. Experiments 21–40 average radiance before display mapping. Other fragments already return display color, so the resolve uses a 2.2-power approximation for linear averaging. A soft toe and shoulder protect shadows and highlights. Active debug modes bypass the resolve.

The assembler matches known function definitions and explicit expressions in the numbered files. When changing a function signature, check the assembled output and the live result. Compilation catches invalid GLSL, but a renamed optional lighting hook can also silently remove a contribution. The automated browser checks cover finite output, exposure bounds and selected physical invariants. Compare both views under motion and at export resolution before shipping a visual change.

## Research behind the choices

The roughness and masking model follows [PBRT's microfacet treatment](https://www.pbr-book.org/4ed/Reflection_Models/Roughness_Using_Microfacet_Theory). [Turquin's multiple-scattering approximation](https://blog.selfshadow.com/publications/turquin/ms_comp_final.pdf) informed the direction of the empirical metal correction. The coefficients here are tuned for the existing shaders. The sampling scheme draws on [image reconstruction](https://www.pbr-book.org/4ed/Sampling_and_Reconstruction/Image_Reconstruction).

[Habel, Kusternig and Wimmer](https://diglib.eg.org/items/e7e2b825-64f0-4059-adf9-1ad4a2f089aa) informed the separation of front reflection and transmitted leaf light. The ginkgo uses [dichotomous venation](https://woodyplantstutorial.nres.illinois.edu/venation/ven-dichotomous.html). [Hurtado and Knoche's strawberry cuticle study](https://pubmed.ncbi.nlm.nih.gov/37938590/) provided a reference for small-scale surface variation. The geometry and optical constants are artistic approximations.

The daylight model draws on [atmospheric transmittance and scattering](https://ebruneton.github.io/precomputed_atmospheric_scattering/atmosphere/functions.glsl) and [phase functions](https://www.pbr-book.org/4ed/Volume_Scattering/Phase_Functions). It uses analytic functions without external texture tables. For the original experiment definitions and units, see the [volume guide](../../volumes/README.md).

## Measured cost

These are median wall milliseconds per 1200 × 900 frame on an Apple M4 using Chrome WebGL2 with ANGLE Metal. Both programs ran in one context, using the gallery presets, time 1.2 and Auto sampling for Realism. After two warm-up pairs, alternate which program draws first and time each draw through a synchronous one-pixel RGBA8 readback. These measurements include synchronization and exclude shader assembly, compilation and loading.

| ID | Original (ms) | Realism (ms) | Pairs |
| --- | ---: | ---: | ---: |
| mechanical/02 | 26.45 | 33.50 | 8 |
| leaves/01 | 3.25 | 4.25 | 8 |
| plants/15 | 2.45 | 4.80 | 8 |
| volumes/29 | 53.70 | 1.90 | 8 |
| volumes/30 | 54.80 | 2.25 | 8 |
| print/03 | 3.15 | 6.30 | 8 |
| terrain/18 | 163.65 | 176.25 | 4 |

The two ice studies benefit from moving fixed work to assembly. For those studies the largest absolute channel differences against direct quadrature were 0.068/255 and 0.179/255 or less at 416 × 312 across times 0, 1.2 and 2.2 seconds. Other studies spend more time on material evaluation or extra samples. These seven measurements do not predict performance on another device or across the whole library.
