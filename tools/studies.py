"""Assemble, validate and browse GLSL Studies. Run with Python 3.9+."""
import argparse
from collections import Counter
from functools import lru_cache
import json
import math
from pathlib import Path
import re
import subprocess
import tempfile

TOOLS = Path(__file__).resolve().parent
ROOT = TOOLS.parent
HEADER = "#version 300 es\nprecision highp float;\nprecision highp int;\n"
STUB = "\nout vec4 result; void main(){result=vec4(1.);}\n"


@lru_cache(None)
def read(path):
    return (ROOT / path).read_text(encoding="utf-8")


def defaults(key):
    values = {"uTime": 1.2}
    if key.startswith("fur/"):
        values["uBgColor"] = [-1, -1, -1]
    if key.startswith("fibres/") and int(key[-2:]) <= 10:
        # Use the published camera and light presets as the single source of truth.
        row = next(line for line in read("fibres/README.md").splitlines()
                   if line.startswith("| " + key[-2:] + " ") and "(" in line)
        _, _, eye, target, fov, light, _ = row.replace("−", "-").split("|")
        values.update(uCamPos=[float(v) for v in eye.strip(" ()").split(",")],
                      uCamTarget=[float(v) for v in target.strip(" ()").split(",")],
                      uCamFov=float(fov), uLightMask=7, uInternalLight=float(light.split("/")[0]))
    return values


def catalog():
    """Cross-check the three published indexes against the numbered sources."""
    readme, credits = read("README.md"), read("credit.md")
    files = {p.relative_to(ROOT).as_posix() for p in ROOT.glob("*/lib/*.glsl")
             if not p.name.startswith("00_")}
    titles = {path: title for title, path in
              re.findall(r"\[([^\[\]\n]+)\]\((\w+/lib/[^()]+\.glsl)\)", readme)}
    pairs = re.findall(r"\[!\[[^\]]*\]\(([^)]+)\)\]\(([^)]+\.glsl)\)", readme)
    errors = []
    for label, paths in (("gallery", [src for _, src in pairs]), ("titles", titles)):
        for path in sorted(files.symmetric_difference(paths)):
            errors.append(f"{label} disagrees with library: {path}")
    if len(dict(pairs)) != len(pairs) or len(pairs) != len(files):
        errors.append("Expected exactly one linked preview per study")
    counts = Counter()
    studies = {}
    for preview, path in pairs:
        if path not in files:
            continue
        group, _, filename = path.split("/")
        stem = Path(filename).stem
        if not re.fullmatch(r"\d{2}_[a-z0-9_]+", stem):
            errors.append(f"Invalid study filename: {path}")
            continue
        key = f"{group}/{stem[:2]}"
        if key in studies:
            errors.append(f"Duplicate study ID: {key}")
        counts[group] += 1
        if preview != f"previews/{group}/{stem}.jpg" or not (ROOT / preview).is_file():
            errors.append(f"Wrong or missing preview for {path}: {preview}")
        if path not in credits:
            errors.append(f"Missing credit: {path}")
        studies[key] = dict(path=path, preview=preview, title=titles.get(path))
    # The summary table and the first occurrence of each collection share order.
    rows = re.findall(r"^\| \[([^]]+)\]\(#[^)]+\) \| (\d+) \|", readme, re.M)
    if len(rows) != len(counts) or f"\n{len(files)} procedural graphics studies " not in readme:
        errors.append(f"Expected {len(files)} studies across {len(counts)} collections")
    for (label, total), (group, count) in zip(rows, counts.items()):
        if int(total) != count:
            errors.append(f"{label} lists {total}, found {count} in {group}")
    if errors:
        raise SystemExit("\n".join(errors))
    return studies


def join(*paths):
    return "\n".join(read(path) for path in paths) + "\n"


def assemble(studies, key):
    """Return the complete fragment, or the public module with dependencies."""
    group, number = key.split("/")
    n = int(number)
    path = studies[key]["path"]
    if read(path).startswith("#version"):
        return read(path), "Standalone"
    common = HEADER + join(f"{group}/lib/00_common.glsl")
    if group == "volumes":
        if n >= 21:
            common += join("volumes/examples/experiment_common.glsl")
        renderer = "render" if n <= 10 else "components" if n <= 20 else "experiment_render"
        return common + join(path, f"volumes/examples/{renderer}.glsl"), "Scene"
    if group == "interfaces":
        return common + join(path, "interfaces/examples/transport.glsl",
                             "interfaces/examples/render.glsl"), "Camera"
    if group == "sculpt" and 21 <= n <= 28:
        tools = [studies[f"sculpt/{i}"]["path"] for i in range(21, 29)]
        return (common + f"#define TOOL_STUDY {n}\n" +
                join(studies["sculpt/16"]["path"], *tools, "sculpt/examples/tool_studies.glsl")), "Scene"
    if group == "sculpt" and n == 11:
        common += "#define CLAY_STRIPS_LENGTH_FIELD stripLength\n"
    if group == "sculpt" and n in (13, 18):
        common += join(studies["sculpt/12"]["path"])
    if (group, n) in (("materials", 1), ("materials", 2), ("sculpt", 10), ("sculpt", 20)):
        common += join(f"{group}/lib/00_fibre.glsl")
    if group not in ("sculpt", "materials"):
        raise SystemExit(f"Missing standalone header or unknown module: {path}")
    return common + join(path), "Module"


def receiver(studies, key):
    """Packet tracing and deposition stages for an interface camera."""
    return dict(vertex=HEADER + join("interfaces/lib/00_common.glsl", studies[key]["path"],
                                     "interfaces/examples/transport.glsl",
                                     "interfaces/examples/receiver.vert.glsl"),
                fragment=HEADER + read("interfaces/examples/receiver.frag.glsl"))


def checks(studies):
    """The checked-in diagnostic entry points all encode success as white RGBA."""
    yield "geometry", HEADER + join(
        "common/wind.glsl", studies["sculpt/23"]["path"],
        "sculpt/operators/cylinder_coating.glsl", "common/checks/geometry.glsl"), 0
    base = HEADER + join("volumes/lib/00_common.glsl")
    for name in ("slab", "emission"):
        yield name, base + read(f"volumes/checks/{name}.glsl"), 0
    for n in (22, 23, 25, 29, 32, 33, 36):
        source = base + f"#define STUDY {n}\n" + join(
            "volumes/examples/experiment_common.glsl", studies[f"volumes/{n}"]["path"],
            "volumes/checks/experiments.glsl")
        yield f"experiment-{n}", source, {23: 1.4, 25: math.pi / .67}.get(n, 0)
    base = HEADER + join("interfaces/lib/00_common.glsl", studies["interfaces/01"]["path"],
                         "interfaces/examples/transport.glsl")
    yield "tumbler", base + read("interfaces/checks/tumbler.glsl"), 0
    camera = read("interfaces/examples/render.glsl").replace("void main(", "void cameraMain(")
    yield "reflection", base + camera + "\n" + read("interfaces/checks/reflection.glsl"), 0


def compile_all(studies, bundles):
    with tempfile.TemporaryDirectory() as tmp:
        units = {}

        def add(name, source, stage="frag"):
            units[f"{name.replace('/', '-')}.{stage}"] = source

        for key, (source, kind) in bundles.items():
            add(key, source + STUB if kind == "Module" else source)
            if kind == "Camera":
                add(key, receiver(studies, key)["vertex"], "vert")
        add("receiver", HEADER + read("interfaces/examples/receiver.frag.glsl"))
        add("cable", HEADER + join("common/wind.glsl", "common/examples/wind_cable.glsl"))
        add("coating", HEADER + join(studies["sculpt/23"]["path"],
                                     "sculpt/operators/cylinder_coating.glsl",
                                     "sculpt/examples/curved_finish.glsl"))
        for name, source, _ in checks(studies):
            add(name, source)
        for filename, source in units.items():
            (Path(tmp) / filename).write_text(source, encoding="utf-8")
        try:
            run = subprocess.run(["glslangValidator", *units], cwd=tmp, text=True,
                                 stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        except FileNotFoundError:
            raise SystemExit("Install glslangValidator (glslang-tools on Ubuntu).") from None
        if run.returncode:
            raise SystemExit(run.stdout)
        print(f"Compiled {len(units)} shader stages including examples and checks.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=["check", "gallery", "source"])
    parser.add_argument("key", nargs="?", help="study ID, e.g. volumes/23")
    parser.add_argument("--realism", action="store_true",
                        help="export or check the realism path (the gallery always includes both)")
    parser.add_argument("--webgl", action="store_true", help="also run numerical WebGL2 checks")
    parser.add_argument("--render-all", action="store_true", help="also draw every runnable study")
    args = parser.parse_args()
    import realism

    studies = catalog()
    if args.command == "source" and (args.webgl or args.render_all):
        parser.error("WebGL options are only available with check")
    if args.command == "source":
        if args.key not in studies:
            parser.error("Choose a valid ID, e.g. volumes/23")
        source, kind = assemble(studies, args.key)
        if args.realism:
            source, kind = realism.render(args.key, source, kind, defaults(args.key))
        print(source, end="")
        return
    if args.key or (args.command != "check" and (args.webgl or args.render_all)):
        parser.error("Use 'source collection/NN', 'gallery' or 'check [--webgl | --render-all]'")
    bundles = {key: assemble(studies, key) for key in studies}
    print(f"{len(studies)} studies:", dict(Counter(kind for _, kind in bundles.values())))
    if args.command == "gallery":
        for key, (source, kind) in bundles.items():
            detailed, _ = realism.render(key, source, kind, defaults(key))
            studies[key].update(source=source, kind=kind, defaults=defaults(key), realism=detailed,
                                nativeLight=kind == "Module" or bool(re.search(
                                    r"uniform\s+int\s+[^;]*\buLightMode\b", source)))
            if kind == "Camera":
                studies[key]["receiver"] = receiver(studies, key)
            if key in realism.VARIANTS:
                preview = f"common/realism/previews/{realism.VARIANTS[key]}.jpg"
                if not (ROOT / preview).is_file():
                    raise SystemExit(f"Missing realism preview for {key}")
                studies[key]["hero"] = preview
        data = json.dumps(studies, ensure_ascii=False).replace("<", "\\u003c")
        output = ROOT / "gallery.html"
        output.write_text(read("tools/gallery.html").replace("<!-- catalog -->", data), encoding="utf-8")
        print(output.as_uri())
    else:
        if args.realism:
            bundles = {key: realism.render(key, *bundle, defaults(key)) for key, bundle in bundles.items()}
        compile_all(studies, bundles)
        if args.webgl or args.render_all:
            from webgl import validate
            receivers = {k: receiver(studies, k) for k, (_, kind) in bundles.items()
                         if args.realism and kind == "Camera"}
            validate(checks(studies), bundles, defaults, args.render_all, args.realism, receivers)


if __name__ == "__main__":
    main()
