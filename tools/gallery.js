"use strict";
const byId = id => document.getElementById(id);
const studies = JSON.parse(byId("data").textContent);
const keys = Object.keys(studies);
// Start with runnable examples across the collection. Filtered results
// keep their original library order and IDs.
const picks = ["mechanical/02", "plants/15", "leaves/01", "materials/06", "animal/04",
               "minerals/13", "animal/06", "fibres/11",
               "terrain/32", "vfx_realistic/01", "interfaces/01"];
const featured = [...new Set([...picks.filter(key => studies[key]), ...keys])];
const collection = byId("collection"), query = byId("query"), kind = byId("kind");
const grid = byId("grid"), dialog = document.querySelector("dialog");
const canvas = dialog.querySelector("canvas"), still = byId("still");
const statusLine = byId("status"), run = byId("run"), play = byId("play");
const groups = [...new Set(keys.map(key => key.split("/")[0]))].sort();
for (const group of groups) collection.add(new Option(group.replaceAll("_", " "), group));

function filter() {
  const words = query.value.toLowerCase().trim().split(/\s+/);
  const order = collection.value || query.value || kind.value ? keys : featured;
  const matches = order.filter(key => {
    const item = studies[key];
    return (!collection.value || key.startsWith(collection.value + "/")) &&
      (!kind.value || (item.kind === "Module") === (kind.value === "module")) &&
      words.every(word => (key + " " + item.title + " " + item.path).toLowerCase().includes(word));
  });
  grid.replaceChildren();
  byId("count").textContent = matches.length + " / " + keys.length + " studies";
  byId("empty").hidden = matches.length > 0;
  for (const key of matches) {
    const item = studies[key];
    const card = document.createElement("button");
    card.className = "card";
    const img = new Image();
    img.loading = "lazy";
    img.decoding = "async";
    img.alt = "";
    img.src = item.hero || item.preview;
    const label = document.createElement("small");
    label.textContent = key + " · " + item.kind;
    card.append(img, label, item.title);
    card.onclick = () => openStudy(key);
    grid.append(card);
  }
}
for (const el of [query, kind, collection]) el.oninput = filter;
byId("reset").onclick = () => {
  query.value = collection.value = kind.value = "";
  filter();
  query.focus();
};
filter();

const version = byId("version");
let renderer, item, values, request, previous, sourceURL, fence;
const compare = byId("compare"), comparison = byId("comparison"), wipe = byId("wipe");
let reference, referenceItem;

wipe.oninput = () => {
  const percent = Number(wipe.value);
  comparison.style.setProperty("--split", percent + "%");
  byId("leftName").hidden = percent < (item.kind === "Module" ? 40 : 24);
  byId("rightName").hidden = percent > 76;
  byId("divider").hidden = percent === 0 || percent === 100;
};

function stopComparing() {
  comparison.hidden = true;
  compare.setAttribute("aria-pressed", "false");
  byId("reference").replaceChildren();
}

function drawOriginal(width) {
  if (item.kind === "Module") return;
  reference.draw(width, width * .75, values);
  // Align a generated macro crop with the same region of the original.
  const crop = values.uCamMode === 1 && !reference.uniforms.has("uCamMode");
  reference.gl.canvas.style.transform = crop ? "scale(2.5)" : "";
}

compare.onclick = () => {
  if (!comparison.hidden) return stopComparing();
  try {
    if (request != null) {
      pause();
      draw();
    }
    const illustration = item.kind === "Module";
    let original;
    if (illustration) {
      original = new Image();
      original.alt = item.title + " · saved illustration";
      original.src = item.preview;
    } else {
      if (!reference || reference.gl.isContextLost()) {
        original = document.createElement("canvas");
        reference = new StudyRenderer(original);
        referenceItem = null;
        original.onwebglcontextlost = () => {
          stopComparing();
          reference = null;
          statusLine.textContent = "Comparison interrupted. Retry at a smaller resolution.";
        };
      }
      if (item !== referenceItem) {
        reference.load(item.source);
        referenceItem = item;
      }
      drawOriginal(canvas.width);
      original = reference.gl.canvas;
    }
    byId("reference").replaceChildren(original);
    byId("leftName").textContent = illustration ? "Saved illustration" : "Original";
    wipe.value = 50;
    wipe.oninput();
    comparison.hidden = false;
    compare.setAttribute("aria-pressed", "true");
    wipe.focus({preventScroll:true});
  } catch (error) {
    stopComparing();
    statusLine.textContent = "Comparison unavailable. " + error.message;
  }
};

function pause() {
  cancelAnimationFrame(request);
  if (fence && renderer) renderer.gl.deleteSync(fence);
  fence = null;
  request = null;
  play.textContent = "Play";
}

function openStudy(key) {
  item = studies[key];
  byId("label").textContent = key + " · " + item.kind;
  byId("title").textContent = item.title;
  values = {...item.defaults};
  version.value = "realism";
  byId("original").href = item.path;
  setVersion();
  dialog.showModal();
  dialog.scrollTop = 0;
}

function setVersion() {
  pause();
  stopComparing();
  const detailed = version.value === "realism";
  compare.hidden = !detailed;
  const key = item.path.split("/")[0] + "-" + item.path.split("/").pop().slice(0, 2);
  still.src = detailed && item.hero ? item.hero : item.preview;
  still.alt = item.title;
  still.hidden = false;
  canvas.hidden = true;
  byId("controls").hidden = true;
  const download = byId("download");
  if (sourceURL) URL.revokeObjectURL(sourceURL);
  sourceURL = URL.createObjectURL(new Blob([item[version.value]], {type:"text/plain"}));
  download.href = sourceURL;
  download.download = key + (detailed ? "-realism" : "") + ".glsl";
  download.textContent = detailed ? "Download realism GLSL ↓"
    : item.kind === "Standalone" ? "Download GLSL ↓" : "Download assembled GLSL ↓";
  run.hidden = !detailed && item.kind === "Module";
  run.textContent = "Render live";
  statusLine.textContent = run.hidden
    ? "Original module. Choose Realism for a live specimen."
    : item.kind === "Camera" && !detailed ? "Original camera pass without receiver caustics."
    : detailed && !item.hero ? "Original preview. Render live to see the realism study."
    : "Saved preview. Render live to explore the study.";
}
version.onchange = () => {
  const live = !canvas.hidden;
  setVersion();
  if (live && !run.hidden) run.click();
};
byId("close").onclick = () => dialog.close();
dialog.onclose = () => {
  stopComparing();
  pause();
  URL.revokeObjectURL(sourceURL);
};
document.addEventListener("visibilitychange", () => { if (document.hidden) pause(); });

function duration() {
  return item.path.startsWith("leaves/lib/01_") ? 5 : 3;
}

function controls() {
  const fields = byId("parameters");
  fields.replaceChildren();
  const has = name => renderer.uniforms.has(name);
  function add(name, title, options, optionValues) {
    if (!has(name)) return;
    const label = document.createElement("label");
    const input = document.createElement(options ? "select" : "input");
    if (options) options.forEach((text, i) => input.add(new Option(text, optionValues ? optionValues[i] : i)));
    else {
      input.type = "range";
      input.min = name === "uPressure" ? -1 : 0;
      input.max = name === "uTime" ? duration() : 1;
      input.step = .01;
    }
    values[name] ??= 0;
    input.value = values[name];
    input.id = name;
    input.oninput = () => { pause(); values[name] = Number(input.value); draw(); };
    label.append(title, input);
    fields.append(label);
  }
  add("uLightMode", item.nativeLight ? "Light" : "Output", item.nativeLight
    ? ["Studio", "Neutral", "Grazing", "Backlit"] : ["Color", "Neutral"]);
  add("uPixelSamples", "Samples", ["Auto", "1", "2", "4"], [0, 1, 2, 4]);
  add("uCamMode", "Camera", ["Hero", "Macro"]);
  if (item.path.startsWith("terrain/")) {
    add("uView", "View", ["Hero", "Close", "Reverse"]);
    add("uLight", "Sun", ["Default", "Sun 1", "Sun 2"]);
  }
  if (item.path.startsWith("sculpt/"))
    add("uView", "View", ["Hero", "Grazing", "Cutaway", "Close"]);
  if (has("uLightMask")) add("uLightPreset", "Light", ["Hero", "Front", "Grazing", "Backlit"]);
  if (item.path.startsWith("leaves/")) {
    add("uLightPreset", "Preset", ["Hero", "Backlit", "Grazing", "Underside"]);
    add("uWindStrength", "Wind");
    add("uDew", "Dew");
  }
  if (has("uLightAzimuth")) {
    add("uLightAzimuth", "Light angle");
    byId("uLightAzimuth").max = 6.28;
    byId("uLightAzimuth").value = values.uLightAzimuth;
  }
  add("uOpen", "Open");
  add("uDilation", "Pupil");
  add("uPressure", "Pressure");
  if (has("uLoop")) values.uLoop = 1;
  add("uTime", "Time (s)");
  play.hidden = !has("uTime");
  byId("controls").hidden = false;
}

function draw() {
  const w = Number(byId("width").value);
  // Auto uses one camera evaluation during playback. An explicit sample
  // count stays locked for inspection and frame capture.
  const interactive = request != null && values.uPixelSamples === 0;
  renderer.draw(w, w * .75, interactive ? {...values, uPixelSamples:1} : values);
  if (!comparison.hidden) drawOriginal(w);
  statusLine.textContent = "WebGL2 · " + w + " × " + w * .75 +
    (play.hidden ? "" : " · " + values.uTime.toFixed(2) + " s") +
    (item.receiver ? (renderer.receiver ? " · Caustics" : " · Camera only") : "");
}

run.onclick = () => {
  pause();
  if (!canvas.hidden) {
    stopComparing();
    canvas.hidden = true;
    still.hidden = false;
    byId("controls").hidden = true;
    statusLine.textContent = "Saved preview";
    run.textContent = "Render live";
    return;
  }
  try {
    renderer ??= new StudyRenderer(canvas);
    renderer.load(item[version.value], version.value === "realism" ? item.receiver : null);
    controls();
    draw();
    still.hidden = true;
    canvas.hidden = false;
    run.textContent = "Show preview";
  } catch (error) {
    byId("controls").hidden = true;
    statusLine.textContent = error.message;
  }
};
byId("width").onchange = draw;
play.onclick = () => {
  if (request != null) {
    pause();
    draw();
    return;
  }
  // The ginkgo has no motion at zero wind. Enable a gentle breeze on Play.
  if (duration() === 5 && values.uWindStrength === 0) {
    values.uWindStrength = .5;
    byId("uWindStrength").value = values.uWindStrength;
  }
  previous = performance.now();
  play.textContent = "Pause";
  function tick(time) {
    // Keep a slow renderer from queuing frames faster than the GPU can finish.
    const gl = renderer.gl;
    if (fence && gl.getSyncParameter(fence, gl.SYNC_STATUS) === gl.SIGNALED) {
      gl.deleteSync(fence);
      fence = null;
    }
    if (!fence && time - previous >= 1000 / 30) {
      values.uTime = (values.uTime + (time - previous) / 1000) % duration();
      previous = time;
      byId("uTime").value = values.uTime;
      draw();
      fence = gl.fenceSync(gl.SYNC_GPU_COMMANDS_COMPLETE, 0);
      gl.flush();
    }
    request = requestAnimationFrame(tick);
  }
  request = requestAnimationFrame(tick);
};
byId("save").onclick = () => {
  const link = document.createElement("a");
  link.download = item.path.split("/").pop().replace(".glsl", version.value === "realism" ? "-realism.png" : ".png");
  link.href = canvas.toDataURL();
  link.click();
};
canvas.onwebglcontextlost = event => {
  event.preventDefault();
  pause();
  stopComparing();
  renderer = undefined;
  still.hidden = false;
  byId("controls").hidden = canvas.hidden = true;
  run.textContent = "Render live";
  statusLine.textContent = "WebGL context lost. Retry at a smaller resolution.";
  byId("width").value = "320";
};

// A direct link such as gallery.html#sculpt/05 opens just that program.
const requested = location.hash.slice(1);
if (keys.includes(requested)) {
  openStudy(requested);
  run.click();
}
