"use strict";
const byId = id => document.getElementById(id);
const studies = JSON.parse(byId("data").textContent);
const keys = Object.keys(studies);
// Start with runnable examples across the collection. Filtered results
// keep their original library order and IDs.
const picks = ["animal/04", "minerals/13", "animal/06", "fibres/11",
               "terrain/32", "vfx_realistic/01", "plants/15", "interfaces/01"];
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
    img.src = item.preview;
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

let renderer, item, values, request, previous, sourceURL, fence;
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
  still.src = item.preview;
  still.alt = item.title;
  still.hidden = false;
  canvas.hidden = true;
  byId("controls").hidden = true;
  byId("original").href = item.path;
  const download = byId("download");
  sourceURL = URL.createObjectURL(new Blob([item.source], {type:"text/plain"}));
  download.href = sourceURL;
  download.download = key.replace("/", "-") + ".glsl";
  download.textContent = item.kind === "Standalone" ? "Download GLSL ↓" : "Download assembled GLSL ↓";
  run.hidden = item.kind === "Module";
  run.textContent = "Render live";
  statusLine.textContent = run.hidden
    ? "Function module with dependencies. Supply your own fragment output and main()."
    : item.kind === "Camera" ? "Preview includes caustics. Live rendering uses the camera pass alone."
    : "Saved preview. Render locally with WebGL2 to explore the study.";
  dialog.showModal();
  dialog.scrollTop = 0;
}
byId("close").onclick = () => dialog.close();
dialog.onclose = () => {
  pause();
  URL.revokeObjectURL(sourceURL);
};
document.addEventListener("visibilitychange", () => { if (document.hidden) pause(); });

function controls() {
  const fields = byId("parameters");
  fields.replaceChildren();
  const has = name => renderer.uniforms.has(name);
  function add(name, title, options) {
    if (!has(name)) return;
    const label = document.createElement("label");
    const input = document.createElement(options ? "select" : "input");
    if (options) options.forEach((text, i) => input.add(new Option(text, i)));
    else {
      input.type = "range";
      input.min = name === "uPressure" ? -1 : 0;
      input.max = name === "uTime" ? 3 : 1;
      input.step = .01;
    }
    values[name] ??= 0;
    input.value = values[name];
    input.id = name;
    input.oninput = () => { pause(); values[name] = Number(input.value); draw(); };
    label.append(title, input);
    fields.append(label);
  }
  add("uLightMode", "Light", ["Studio", "Neutral", "Grazing", "Backlit"]);
  add("uCamMode", "Camera", ["Hero", "Macro"]);
  if (!has("uCamMode") && item.path.startsWith("terrain/"))
    add("uView", "Camera", ["Hero", "Close", "Reverse"]);
  if (!has("uLightMode") && item.path.startsWith("terrain/"))
    add("uLight", "Sun", ["Default", "Sun 1", "Sun 2"]);
  if (item.path.startsWith("sculpt/"))
    add("uView", "Camera", ["Hero", "Grazing", "Cutaway", "Close"]);
  if (has("uLightMask")) add("uLightPreset", "Light", ["Hero", "Front", "Grazing", "Backlit"]);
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
  renderer.draw(w, w * .75, values);
  statusLine.textContent = "WebGL2 · " + w + " × " + w * .75 +
    (play.hidden ? "" : " · " + values.uTime.toFixed(2) + " s");
}

run.onclick = () => {
  pause();
  if (!canvas.hidden) {
    canvas.hidden = true;
    still.hidden = false;
    byId("controls").hidden = true;
    statusLine.textContent = "Saved preview";
    run.textContent = "Render live";
    return;
  }
  try {
    renderer ??= new StudyRenderer(canvas);
    renderer.load(item.source);
    values = {...item.defaults};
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
  if (request != null) return pause();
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
      values.uTime = (values.uTime + (time - previous) / 1000) % 3;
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
  link.download = item.path.split("/").pop().replace(".glsl", ".png");
  link.href = canvas.toDataURL();
  link.click();
};
canvas.onwebglcontextlost = event => {
  event.preventDefault();
  pause();
  renderer = undefined;
  still.hidden = false;
  byId("controls").hidden = canvas.hidden = true;
  run.textContent = "Render live";
  statusLine.textContent = "WebGL context lost. Retry at a smaller resolution.";
  byId("width").value = "320";
};
