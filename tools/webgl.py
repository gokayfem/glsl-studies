"""Run diagnostic shaders on Chromium. The fast static checker needs no browser."""
import os
from pathlib import Path


def validate(checks, bundles, defaults, render_all, realism=False, receivers=None):
    receivers = receivers or {}
    from playwright.sync_api import sync_playwright

    with sync_playwright() as pw:
        # SwiftShader misses the geometry fixture's 2e-6 tolerance.
        # Use native Chrome locally and ANGLE over Mesa under Xvfb in CI.
        options = dict(channel="chrome")
        if os.getenv("STUDIES_MESA"):
            options = dict(headless=False, args=["--use-gl=angle", "--use-angle=gl",
                                                 "--ignore-gpu-blocklist", "--disable-features=Vulkan"])
        browser = pw.chromium.launch(**options)
        page = browser.new_page()
        page.add_script_tag(path=str(Path(__file__).with_name("renderer.js")))
        page.evaluate("""() => {
            window.diagnostic = new StudyRenderer(document.createElement('canvas'));
            window.scene = new StudyRenderer(document.createElement('canvas'), true);
        }""")
        print(page.evaluate("""() => {
            const gl = scene.gl;
            const ext = gl.getExtension('WEBGL_debug_renderer_info');
            return gl.getParameter(ext ? ext.UNMASKED_RENDERER_WEBGL : gl.RENDERER);
        }"""))
        for name, source, time in checks:
            width = 128 if name == "geometry" else 64
            bad = page.evaluate("""([source, width, time]) => {
                diagnostic.load(source);
                const pixels = diagnostic.draw(width, 32, {uTime:time}, true);
                return ['R','G','B','A'].map((_,c) =>
                    pixels.filter((v,i) => i%4 === c && v !== 255).length);
            }""", [source, width, time])
            if any(bad):
                raise SystemExit(f"{name}: failing pixels per RGBA channel {bad}")
            print(f"{name}: {width * 32} pixels passed")

        count = 0
        for key, (source, kind) in bundles.items():
            strict = key in ("animal/04", "animal/06", "animal/07", "animal/10",
                             "ice/07", "ice/08", "ice/10", "liquids/12", "liquids/15", "optics/04")
            pilot = realism and key in ("mechanical/02", "leaves/01", "plants/15",
                                        "sculpt/04", "sculpt/05", "materials/06", "materials/20",
                                        "terrain/01", "terrain/18", "volumes/23", "volumes/29",
                                        "volumes/30", "fur/05", "fibres/01", "print/03")
            if kind == "Module" or not (render_all or strict or pilot or key in receivers):
                continue
            try:
                page.evaluate("""([key, source, strict, defaults, realism, receiver]) => {
                    scene.load(source, receiver);
                    if (receiver && !scene.receiver) throw Error("Receiver unavailable");
                    const modes = strict || realism ? [{}, {uCamMode:1}, {uLightMode:2}, {uLightMode:3},
                                            {uLightMode:1}, {uTime:2.2}, {uTime:0}, {uOpen:1}] : [{}];
                    if (realism && key === "leaves/01") {
                        modes.push({uLightPreset:1}, {uWindStrength:.7}, {uDew:1});
                    }
                    if (receiver) modes.push({uLightAzimuth:1.7});
                    if (strict && scene.uniforms.has("uPressure")) modes.push({uPressure:-1},{uPressure:1});
                    if ((strict || realism) && (!scene.uniforms.has("uLightMode") || !scene.uniforms.has("uCamMode")))
                        throw Error("Missing light or camera control");
                    if (realism && !scene.uniforms.has("uPixelSamples"))
                        throw Error("Missing sampling control");
                    if (realism && defaults.uCamPos) {
                        // Newly linked programs start with all uniforms at zero.
                        const initial = scene.draw(128, 96, {uTime:defaults.uTime}, true);
                        const preset = scene.draw(128, 96, defaults, true);
                        if (initial.some((v,i) => !Number.isFinite(v) || Math.abs(v-preset[i]) > 1/255))
                            throw Error("Unconfigured camera differs from fibre preset");
                    }
                    for (const mode of modes) {
                        const controls = {...defaults, uCamMode:0, uLightMode:0, uOpen:0, ...mode};
                        const pixels = scene.draw(128, 96, controls, true);
                        const fail = (reason, i) => {
                            throw Error(reason + ' at pixel ' + i/4 + ' ' + JSON.stringify(mode));
                        };
                        if (realism && mode === modes[0] &&
                            !pixels.some((v,i) => i%4 < 3 && Math.abs(v-pixels[i%4]) > .001))
                            throw Error("Uniform colour in the default frame");
                        let dark = 0, clipped = 0;
                        for (let i = 0; i < pixels.length; i += 4) {
                            const r = pixels[i], g = pixels[i+1], b = pixels[i+2];
                            if (!Number.isFinite(r+g+b+pixels[i+3])) fail("Non-finite output", i);
                            if (mode.uLightMode === 1 && (r !== g || g !== b)) fail("Colour in neutral mode", i);
                            if ((.2126*r + .7152*g + .0722*b)*255 < 4) dark++;
                            if (Math.max(r,g,b) >= .999) clipped++;
                        }
                        if ((strict || realism) && (dark >= .02*128*96 || clipped >= .01*128*96))
                            throw Error(JSON.stringify({mode, dark, clipped}));
                    }
                    if (realism && (key === "volumes/29" || key === "volumes/30")) {
                        const table = scene.draw(192, 144, {...defaults, uReference:0}, true);
                        const direct = scene.draw(192, 144, {...defaults, uReference:1}, true);
                        const error = table.reduce((max,v,i) => Math.max(max,Math.abs(v-direct[i])), 0);
                        if (!Number.isFinite(error) || error > 1/255)
                            throw Error("Ice profile reference error (in 8-bit levels): " + 255*error);
                    }
                    if (receiver) {
                        const gl = scene.gl, r = scene.receiver;
                        gl.bindFramebuffer(gl.FRAMEBUFFER, r.target);
                        const flux = new Float32Array(4*r.size*r.size);
                        gl.readPixels(0, 0, r.size, r.size, gl.RGBA, gl.FLOAT, flux);
                        gl.bindFramebuffer(gl.FRAMEBUFFER, scene.target);
                        if (gl.getError() || !flux.every(x => x >= 0 && Number.isFinite(x)) ||
                            !flux.some(x => x > 1)) throw Error("Invalid receiver flux");
                    }
                    if (strict && scene.uniforms.has("uTime")) {
                        const frame = t => scene.draw(128, 96, {uTime:t, uLoop:1, uOpen:0}, true);
                        const start = frame(0), mid = frame(1.5), end = frame(3);
                        if (!start.some((v,i) => Math.abs(v-mid[i]) > .01))
                            throw Error("No motion");
                        if (start.some((v,i) => !Number.isFinite(v+mid[i]+end[i]) || Math.abs(v-end[i]) > 1/255))
                            throw Error("Non-finite or discontinuous loop");
                    }
                }""", [key, source, strict, defaults(key), realism, receivers.get(key)])
            except Exception as error:
                raise SystemExit(f"{key}: {error}") from error
            count += 1
            if count % 25 == 0:
                print(f"Rendered {count} studies", flush=True)
        print(f"WebGL2 float checks passed for {count} studies.")
        browser.close()
