#!/usr/bin/env python3
"""Turns the original AGSL shader into Flutter GLSL.

  python3 tool/upstream/port_shader.py            write shaders/glass.frag
  python3 tool/upstream/port_shader.py --check    fail if it is out of date

Reads tool/upstream/snapshot/GlassShader.kt. Each rule below is mechanical,
so a changed shader upstream ports the same way. Anything a rule doesn't
know stops the script, and that is the part to port by hand.
"""
import argparse
import json
import pathlib
import re
import sys

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent.parent
OUT = ROOT / "packages/material_liquid_glass/shaders/glass.frag"


def read_agsl(kotlin: str) -> str:
    match = re.search(r'GlassShaderSource\s*=\s*"""(.*?)"""', kotlin, re.S)
    if not match:
        sys.exit("GlassShaderSource not found. Did upstream rename it?")
    size = re.search(r"const val MAX_GLASS_SHAPES\s*=\s*(\d+)", kotlin)
    if not size:
        sys.exit("MAX_GLASS_SHAPES not found.")
    source = match[1].replace("$MAX_GLASS_SHAPES", size[1])
    if "$" in source:
        sys.exit("Unknown Kotlin template in the shader.")
    lines = source.strip("\n").split("\n")
    pad = min(len(l) - len(l.lstrip()) for l in lines if l.strip())
    return "\n".join(l[pad:].rstrip() for l in lines).strip()


def port(agsl: str) -> str:
    out = agsl

    def once(old, new):
        nonlocal out
        if out.count(old) != 1:
            sys.exit(f"Expected exactly one {old!r}, found {out.count(old)}.")
        out = out.replace(old, new)

    # The backdrop is a texture that the host declares.
    once("uniform shader background;\n", "")
    out = out.replace("background.eval(", "hostBackground(")
    # Flutter has no integer uniforms to rely on.
    once("uniform int count;", "uniform float count;")
    out = out.replace("if (i >= count) break;", "if (float(i) >= count) break;")
    # The host calls this from its own main.
    once("half4 main(float2 point)", "vec4 glassMain(vec2 point)")
    # AGSL type names, and scalars that GLSL won't widen by itself.
    out = re.sub(r"\b(?:half|float)([234])\b", r"vec\1", out)
    out = re.sub(r"\bhalf\b", "float", out)
    out = out.replace("max(q, 0.0)", "max(q, vec2(0.0))")
    out = out.replace("vec3(rim), 0.0, 1.0)", "vec3(rim), vec3(0.0), vec3(1.0))")

    code = re.sub(r"//[^\n]*", "", out)
    unknown = re.search(
        r"\bshader\b|\.eval\(|\b(?:half|float)\d?x?\d\b|\bhalf\b|\bshort\d?\b|"
        r"\blayout\s*\(|\b(?:to|from)LinearSrgb\b|\buniform\s+(?:int|bool)", code)
    if unknown:
        sys.exit(f"No rule for {unknown[0]!r}. Port that part by hand.")
    return out


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--print-agsl", action="store_true",
                        help="print the original shader and stop")
    args = parser.parse_args()
    kotlin = (HERE / "snapshot/GlassShader.kt").read_text()
    agsl = read_agsl(kotlin)
    if args.print_agsl:
        print(agsl)
        return
    commit = json.loads((HERE / "upstream.json").read_text())["commit"][:7]
    text = (HERE / "glass_host.glsl").read_text()
    text = text.replace("@COMMIT@", commit).replace("@BODY@", port(agsl))
    if args.check:
        if not OUT.exists() or OUT.read_text() != text:
            sys.exit("shaders/glass.frag is out of date. Run port_shader.py.")
        print("shaders/glass.frag matches the snapshot.")
        return
    OUT.write_text(text)
    print(f"Wrote {OUT.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
