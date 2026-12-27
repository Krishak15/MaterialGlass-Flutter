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


# Not from upstream. Positive inside, like sdRoundedRect.
SHAPES = """\
// ADDED BY THE PORT: a petal is a triangle with round corners and sides that
// bulge, its tip at the bottom. It is three discs that overlap, grown by the
// corner radius. Left and right are the same, so two discs are enough.
float sdPetal(vec2 p, vec2 halfSize, float cornerRadius, float bulge) {
    float r = min(cornerRadius, 0.55 * min(halfSize.x, halfSize.y));
    p.x = abs(p.x);
    // The bulge of the top side is part of the height.
    // Its disc has to hold the tip, or the shape tears.
    float room = halfSize.y - r;
    float across = halfSize.x - r;
    float most = 0.9 * (room - sqrt(max(0.0, room * room - across * across)));
    float sagTop = min(max(bulge * halfSize.x * 0.5, 0.01 * halfSize.x), most);
    vec2 corner = vec2(halfSize.x - r, sagTop + r - halfSize.y);
    vec2 tip = vec2(0.0, halfSize.y - r);
    // A disc through both ends of each side.
    float reach1 = corner.x;
    float r1 = 0.5 * (reach1 * reach1 / sagTop + sagTop);
    vec2 c1 = vec2(0.0, corner.y - sagTop + r1);
    vec2 side = tip - corner;
    float reach2 = 0.5 * length(side);
    float sagSide = max(bulge * reach2 * 0.35, 0.01 * reach2);
    float r2 = 0.5 * (reach2 * reach2 / sagSide + sagSide);
    vec2 inward = vec2(-side.y, side.x) / (2.0 * reach2);
    vec2 c2 = 0.5 * (tip + corner) + inward * (r2 - sagSide);
    vec2 from1 = p - c1;
    vec2 from2 = p - c2;
    float d1 = length(from1) - r1;
    float d2 = length(from2) - r2;
    float d = max(d1, d2);
    if (d > 0.0) {
        // Outside, the nearest point is on one disc if the other holds it, and
        // else it is a corner.
        float on1 = length(c1 + from1 * (r1 / (d1 + r1)) - c2) - r2;
        vec2 q2 = c2 + from2 * (r2 / (d2 + r2));
        float on2 = max(length(q2 - c1) - r1, -q2.x);
        if (d1 > 0.0 && on1 <= 0.0) {
            d = d1;
        } else if (d2 > 0.0 && on2 <= 0.0) {
            d = d2;
        } else {
            d = min(length(p - corner), length(p - tip));
        }
    }
    return r - d;
}

float shapeSDF(vec2 p, vec2 halfSize, vec4 radii, vec4 form) {
    p = vec2(form.z * p.x + form.w * p.y, form.z * p.y - form.w * p.x);
    if (form.x > 0.5) return sdPetal(p, halfSize, radii.x, form.y);
    return sdRoundedRect(p, halfSize, radii);
}

"""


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

    # Ours: shapes other than rounded boxes, glass that a parent scales or
    # turns, and a refractive index that can be set.
    once("float smoothUnion(", SHAPES + "float smoothUnion(")
    call = "sdRoundedRect(point - centers[i], halfSizes[i], cornerRadii[i])"
    if out.count(call) != 2:
        sys.exit(f"Expected {call!r} twice, found it {out.count(call)} times.")
    out = out.replace(
        call, "shapeSDF(point - centers[i], halfSizes[i], cornerRadii[i], forms[i])")
    once("float aa = 1.0;", "float aa = u_pixel;")
    # Upstream's glass is always 1.5. This leaves that as it is, and scales the
    # bend as a thin lens does: none for air, more for denser glass.
    once("vec3 refracted = refract(viewDir, n, eta);",
         "vec3 refracted = refract(viewDir, n, eta);\n"
         "    refracted.xy *= 3.0 * (1.0 - 1.0 / u_ior);")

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
