"""Stream one or more PPM frames of a standalone study to standard output."""

import argparse
import math
import os
from pathlib import Path
import re
import sys

import moderngl as gl

VERTEX = """#version 330
void main() {
    vec2 p = vec2((gl_VertexID << 1) & 2, gl_VertexID & 2);
    gl_Position = vec4(p * 2.0 - 1.0, 0.0, 1.0);
}
"""


def draw(args, output):
    source = args.fragment.read_text(encoding="utf-8")
    if not source.startswith("#version 300 es\n"):
        raise ValueError("Supply a complete #version 300 es study")
    source = source.replace("#version 300 es", "#version 330", 1)
    source = re.sub(r"\bprecision\s+(?:highp|mediump|lowp)\s+\w+\s*;", "", source)
    backend = os.getenv("GL_BACKEND")
    ctx = gl.create_standalone_context(require=330, **({"backend": backend} if backend else {}))
    try:
        print(ctx.info["GL_RENDERER"], file=sys.stderr)
        program = ctx.program(vertex_shader=VERTEX, fragment_shader=source)
        vao = ctx.vertex_array(program, [])
        width, height = args.size
        target = ctx.simple_framebuffer((width, height))
        target.use()
        values = dict(uResolution=(width, height), uLightMode=args.light,
                      uCamMode=args.camera, uOpen=args.open)
        for name, value in values.items():
            if name in program:
                program[name].value = value
        header = f"P6\n{width} {height}\n255\n".encode("ascii")
        stride = width * 3
        for index in range(args.frames):
            if "uTime" in program:
                program["uTime"].value = args.time + index / args.fps
            target.clear()
            vao.render(vertices=3)
            pixels = memoryview(target.read(components=3, alignment=1))
            output.write(header)
            for row in reversed(range(height)):
                output.write(pixels[row * stride:(row + 1) * stride])
    finally:
        ctx.release()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("fragment", type=Path)
    parser.add_argument("--size", type=int, nargs=2, metavar=("WIDTH", "HEIGHT"), default=(1200, 900))
    parser.add_argument("--frames", type=int, default=1)
    parser.add_argument("--time", type=float, default=0.0, help="Start in seconds")
    parser.add_argument("--fps", type=float, default=24.0)
    parser.add_argument("--light", type=int, choices=range(4), default=0)
    parser.add_argument("--camera", type=int, choices=range(2), default=0)
    parser.add_argument("--open", type=float, default=0.0)
    args = parser.parse_args()
    if (min(args.size) < 1 or args.frames < 1 or not 0 <= args.open <= 1
            or not math.isfinite(args.time) or not 0 < args.fps < math.inf):
        parser.error("Use positive dimensions, frame count and fps, finite time and open in [0, 1]")
    if sys.stdout.isatty():
        parser.error("Redirect stdout to a PPM file or pipe it to an encoder")
    draw(args, sys.stdout.buffer)


if __name__ == "__main__":
    main()
