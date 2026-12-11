# Study tools

Use Python 3.9+ from the checkout. The offline viewer and source assembly need only the standard library.

| Command | Result |
| --- | --- |
| `python3 tools/studies.py gallery` | Write an ignored `gallery.html` at the repository root. Open it directly in a browser. |
| `python3 tools/studies.py source sculpt/13` | Print a function module with its common layer and facet noise. Supply a fragment output and `main()`. |
| `python3 tools/studies.py source volumes/23 > fog.frag` | Export a complete shader, including the experiment helpers and renderer. |
| `python3 tools/studies.py check` | Check the index and compile all studies, examples and diagnostic stages with `glslangValidator`. |
| `python3 tools/studies.py check --webgl` | Also run the numerical fixtures and check the ten studies below under multiple lighting, time and camera settings. |
| `python3 tools/studies.py check --render-all` | Extend the WebGL2 check to one 128 × 96 frame of every other runnable study. |
| `python3 tools/studies.py source sculpt/13 --realism > clay.frag` | Include a complete live host for a function module. |
| `python3 tools/studies.py check --realism` | Assemble and compile all 547 Realism fragments. |
| `python3 tools/studies.py check --realism --webgl` | Add geometry, volume and interface diagnostics and 35 multi-mode studies including all ten caustic receivers. |
| `python3 tools/studies.py check --realism --render-all` | Run multi-mode WebGL2 checks on all 547 Realism fragments. |

## Viewer

Search for a title, folder, filename or ID. The saved image remains available even on a device without WebGL2. **Render live** compiles only the selected study. At the default width of 640 pixels, a 4:3 frame uses about 28% of the pixels of a 1200 × 900 frame. Use 320 for expensive terrain, or 1200 and 1600 for exports. Playback pauses when the tab is hidden, and a sync fence limits outstanding animation draws. The ginkgo plays its five-second wind loop. Play starts a gentle breeze if the wind is zero. Other studies use a three-second interval. Older continuous animations can jump at the boundary.

**Rendering** starts in [Realism](../common/realism/README.md). Switch to **Original** to rerender with the same controls where supported. Original function modules have a saved illustration and a download. The gear, ginkgo and strawberry have separate Realism previews. Other thumbnails show the original image.

**Compare** overlays the Original on the left of the live Realism frame. Drag across the image or focus the slider and use the arrow keys. The two live programs share the time, size and compatible controls. The 39 original function modules use their labeled saved illustrations, so their cameras and lighting may differ. Moving the divider only changes the visible region. Changing a control or playing an animation draws both active shaders. **Save PNG** exports the selected render without the divider.

**Samples** controls how many times the fragment evaluates the scene per pixel. Auto uses two for relief sheets, fibres, VFX and volume experiments 21–40, and one for other studies. Auto drops to one during playback. Choose 1, 2 or 4 to lock the count. This is in addition to the original shader's internal sampling. For slow scenes, reduce resolution first. **Macro** uses the native camera when available and otherwise crops the center at 2.5×. The viewer offers grazing and backlight where the lighting rig supports them. **Neutral** outputs exact grayscale in the beauty view.

The GLSL download follows **Rendering**. For interface studies the download contains the camera fragment. The gallery also builds a receiver map in Realism when a half-float render target is available. The status line indicates whether caustics are active. Follow the [interface guide](../interfaces/README.md#camera-pass) to reproduce that second pass in another renderer. The [fibre guide](../fibres/README.md#using-the-shaders) supplies the first ten fibre camera presets, also built into Realism exports as fallbacks. The [license](../LICENSE) and [third-party notices](../THIRD_PARTY_NOTICES.md) apply to exported code.

## What the checks cover

Install `glslang` on macOS or `glslang-tools` on Ubuntu. For browser checks, install Google Chrome and run `python3 -m pip install playwright` in a virtual environment. Playwright launches installed Chrome locally. The [Linux workflow](../.github/workflows/studies.yml) uses Chromium with ANGLE and Mesa under Xvfb. SwiftShader has failed the existing 2 × 10⁻⁶ geometry tolerance on inverse deformation and cylindrical cuts. Keep the original tolerances when comparing backends.

The static check compares numbered files with the README titles, preview destinations, collection totals and credits. It assembles modules with their dependencies and appends a minimal entry point only for compilation. This tests syntax and type compatibility. A host still needs to call the module.

The browser reads every channel of the [geometry](../common/checks/README.md), [volume](../volumes/README.md#numerical-checks) and [interface](../interfaces/README.md) fixtures. White RGBA means success. For scene checks it uses an RGBA32F framebuffer with `EXT_color_buffer_float` so non-finite values remain detectable before display conversion. A full sweep tests finite output, compilation and linking. The ten studies below also require exact grayscale, fewer than 2% of pixels below 4/255 luminance and fewer than 1% with any channel at or above 0.999. Animated cases compare the start, midpoint and loop endpoint. These small renders complement [full-resolution visual review](../AGENTS.md).

In Realism every tested study also needs a non-uniform default frame, active sample and camera controls, finite color, exact neutral gray and the same dark and clipped pixel limits. The checks exercise alternate views, light modes, times and the open state where available. They compare unconfigured fibre cameras with the published presets, bound the two ice profiles against direct quadrature to 1/255 per channel and read back receiver flux. A valid numerical result alone cannot establish visual quality.

## Measurements

Baseline [1191447](https://github.com/gokayfem/glsl-studies/commit/119144724910b6c8f0f565609c05d7647d769a4a) and the revised fragment ran in the same Chrome WebGL2 context on an Apple M4 with ANGLE Metal. Each draw used the full-screen triangle, a 1200 × 900 drawing buffer, the shader's own sampling pattern, hero camera and lighting, time 1.2 seconds and automatic motion looping disabled where optional. After warming both programs, alternate the order each pair. Time the draw through a synchronous one-pixel RGBA8 readback. Values are median wall milliseconds per frame, including synchronization. Short draws are especially sensitive to driver overhead.

| Study | Before | After | Pairs | Work avoided |
| --- | ---: | ---: | ---: | --- |
| animal/04 | 222.35 | 185.70 | 12 | Reject blades outside the scallop and width bounds. |
| animal/06 | 23.05 | 20.75 | 12 | Skip whorl calculations above the shell and septa inside its open chamber. |
| animal/07 | 46.85 | 34.75 | 12 | Test thickness, rim and hinge bounds before evaluating growth rings. |
| animal/10 | 329.10 | 123.50 | 12 | Expose constant cup transforms to the compiler. |
| ice/07 | 14.75 | 8.20 | 12 | Reuse nine basin centres and curvatures while the cell stays fixed. |
| ice/08 | 26.80 | 16.85 | 12 | Reject empty ray intervals and stop shadow tests at the first blocker. |
| ice/10 | 70.55 | 46.75 | 12 | Skip tread or bank calculations where their weights vanish. |
| liquids/12 | 3.30 | 2.90 | 60 | Skip upward water searches and masked cloud samples. |
| liquids/15 | 3.65 | 3.40 | 60 | Cull gravel layers hidden below the closest hit. |
| optics/04 | 1.60 | 1.40 | 80 | Shade only the visible worktop, mirror or shell. |

These numbers include the revised shading and framing. The changes preserve the sample budgets but intentionally change the images, including the highlight response. Recheck on the target GPU before choosing an interactive resolution.
