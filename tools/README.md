# Study tools

Use Python 3.9+ from the checkout. The offline viewer and source assembly need only the standard library.

| Command | Result |
| --- | --- |
| `python3 tools/studies.py gallery` | Write an ignored `gallery.html` at the repository root. Open it directly in a browser. |
| `python3 tools/studies.py source sculpt/13` | Print the complete, playable Chiseled Edges shader. |
| `python3 tools/studies.py source sculpt/13 --library` | Print the module with its common layer and facet noise for use in a custom host. |
| `python3 tools/studies.py source volumes/23 > fog.frag` | Export a complete animated fragment shader. |
| `python3 tools/studies.py check` | Check the index and compile all studies, examples and diagnostic stages with `glslangValidator`. |
| `python3 tools/studies.py check --webgl` | Also run the numerical fixtures and check the ten studies below under multiple lighting, time and camera settings. |
| `python3 tools/studies.py check --render-all` | Extend the WebGL2 check to one 128 × 96 frame of every other runnable study. |

## Viewer

Search for a title, folder, filename or ID. The saved image remains available even on a device without WebGL2. **Render live** compiles only the selected study. At the default width of 640 pixels, a 4:3 frame uses about 28% of the pixels of a 1200 × 900 frame. Use 320 for expensive terrain or 1200 for export. Playback pauses when the tab is hidden, and a sync fence limits outstanding animation draws. The player repeats every three seconds and enables `uLoop` where supported.

**Download GLSL** includes the complete shader. **Library source** links to the reusable module for the 97 hosted studies. **Animated WebP** opens the online release asset. The [interface guide](../interfaces/README.md#camera-pass) also describes the separate receiver pass for custom hosts. The [fibre guide](../fibres/README.md#using-the-shaders) supplies the first ten fibre camera presets. The [license](../LICENSE) and [third-party notices](../THIRD_PARTY_NOTICES.md) apply to exported code.

## What the checks cover

Install `glslang` on macOS or `glslang-tools` on Ubuntu. For browser checks, install Google Chrome and run `python3 -m pip install playwright` in a virtual environment. Playwright launches installed Chrome locally. The [Linux workflow](../.github/workflows/studies.yml) uses Chromium with ANGLE and Mesa under Xvfb. SwiftShader has failed the existing 2 × 10⁻⁶ geometry tolerance on inverse deformation and cylindrical cuts. Keep the original tolerances when comparing backends.

The static check compares numbered files with the collection galleries, source links, release URLs, offline posters, totals and credits. It compiles each animated shader and the reusable library assemblies. Network access is only needed to view the hosted loops. It assembles modules with their dependencies and appends a minimal entry point only for compilation. This tests syntax and type compatibility. A host still needs to call the module.

The browser reads every channel of the [geometry](../common/checks/README.md), [volume](../volumes/README.md#numerical-checks) and [interface](../interfaces/README.md) fixtures. White RGBA means success. For scene checks it uses an RGBA32F framebuffer with `EXT_color_buffer_float` so non-finite values remain detectable before display conversion. A full sweep tests finite output, compilation and linking. The ten studies below also require exact grayscale, fewer than 2% of pixels below 4/255 luminance and fewer than 1% with any channel at or above 0.999. Animated cases compare the start, midpoint and loop endpoint. These small renders complement [full-resolution visual review](../AGENTS.md).

## Measurements

These timings describe the historical optimization revisions below. They predate the animated collection.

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

## Render a study without a browser

[desktop.py](desktop.py) draws a standalone numbered study with ModernGL and writes a stream of RGB PPM images. It reports the OpenGL renderer on stderr. Install ModernGL in a virtual environment and run these commands from the repository root.

```sh
python -m pip install 'moderngl>=5.10,<6'
python tools/desktop.py electronics/lib/01_rgb_oled_pentile_subpixel_matrix.glsl --time 1.2 > oled.ppm
python tools/desktop.py astronomy/lib/10_two_galaxies_passing.glsl --size 1200 900 --fps 24 --frames 72 | \
  ffmpeg -f image2pipe -framerate 24 -vcodec ppm -i - -c:v libx264 -pix_fmt yuv420p galaxies.mp4
```

Match the input frame rate in FFmpeg to `--fps`. Use `--camera 1` for a close-up and `--light 1`, `2` or `3` for neutral, grazing or backlit illumination. Use `--open 1` where the study supports it. For a study with shared dependencies, export a complete fragment with `tools/studies.py source` first.

On headless Linux, install Mesa with EGL and set `GL_BACKEND=egl LIBGL_ALWAYS_SOFTWARE=1` before the Python command. This host changes the version and precision declarations in memory for desktop GLSL 330. It requires a compatible single-pass fragment and supplies only the standard study controls. Other uniforms default to zero. External channels, multipass showcases and ES-only syntax can require a different host. WebGL2 remains the reference for the catalog checks.

Suggested by [Bkitay while rendering a camera display](https://github.com/gokayfem/imprint-panels/issues/1).
