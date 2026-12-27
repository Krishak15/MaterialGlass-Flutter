#!/usr/bin/env python3
"""Checks that the Flutter shader still draws what the original draws.

Runs the original AGSL in Skia (CanvasKit, in Node) and shaders/glass.frag in
OpenGL ES 3.0 on the same picture and the same shapes, then compares pixels.

Needs: pip install numpy moderngl     and     npm install canvaskit-wasm
  python3 tool/upstream/compare_shader.py --node-modules <dir>/node_modules
"""
import argparse
import json
import math
import pathlib
import re
import subprocess
import sys
import tempfile

import moderngl
import numpy as np

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import port_shader  # noqa: E402

W, H = 480, 320
NODE = r"""
const fs = require('fs'), path = require('path');
const [dir, modules] = process.argv.slice(2);
const bin = path.join(modules, 'canvaskit-wasm/bin/');
require(bin + 'canvaskit.js')({locateFile: f => bin + f}).then(CK => {
  const W = 480, H = 320, read = f => fs.readFileSync(path.join(dir, f));
  const fx = CK.RuntimeEffect.Make(read('orig.agsl').toString(), e => { console.error(e); process.exit(1); });
  const info = {width: W, height: H, colorType: CK.ColorType.RGBA_8888, colorSpace: CK.ColorSpace.SRGB};
  const img = CK.MakeImage({...info, alphaType: CK.AlphaType.Unpremul}, read('in.rgba'), W * 4);
  const names = [...Array(fx.getUniformCount()).keys()].map(i => fx.getUniformName(i));
  Object.values(JSON.parse(read('cases.json'))).forEach((c, k) => {
    const s = CK.MakeSurface(W, H), p = new CK.Paint();
    s.getCanvas().clear(CK.TRANSPARENT);
    p.setShader(fx.makeShaderWithChildren(names.flatMap(n => c[n]), [img.makeShaderOptions(
      CK.TileMode.Clamp, CK.TileMode.Clamp, CK.FilterMode.Linear, CK.MipmapMode.None)]));
    s.getCanvas().drawPaint(p); s.flush();
    const out = s.makeImageSnapshot().readPixels(0, 0, {...info, alphaType: CK.AlphaType.Premul});
    fs.writeFileSync(path.join(dir, `sk${k}.rgba`), Buffer.from(out));
  });
});
"""


def picture():
    y, x = np.mgrid[0:H, 0:W]
    im = np.full((H, W, 4), 255, np.uint8)
    im[..., 0] = x * 255 // W
    im[..., 1] = y * 255 // H
    im[..., 2] = np.where(((x // 20) + (y // 20)) % 2 == 0, 230, 60)
    im[40:60, :, :3] = [255, 40, 40]
    return im


A, B = (.72, .94, .70, .75), (.24, .42, .22, .75)


def scene(shapes, **over):
    look = dict(extrusion=16., bevelWidth=34., strength=100., aberration=32.,
                lightAngle=math.radians(45), fresnelPower=1., rimSharpness=4.,
                rimStrength=1., rimFloor=.15)
    look.update(over)

    def pad(k, width):
        flat = [float(v) for s in shapes for v in s[k]]
        return flat + [0.] * (width * (8 - len(shapes)))
    return dict(count=len(shapes), centers=pad(0, 2), halfSizes=pad(1, 2),
                cornerRadii=pad(2, 4), tints=pad(3, 4), mergeRadii=pad(4, 1), **look)


def fan(i, deg):
    a = math.radians(deg)
    return ((240 + 120 * math.cos(a), 250 + 120 * math.sin(a)), (36, 36), (36,) * 4,
            B if i == 2 else A, (20 * i,))


CASES = {
    "one button": scene([((240, 160), (150, 70), (48,) * 4, A, (0,))]),
    "uneven corners": scene([((130, 160), (90, 40), (40, 8, 8, 40), A, (0,)),
                             ((300, 160), (70, 40), (8, 40, 40, 8), B, (0,))],
                            bevelWidth=20., extrusion=7., strength=80., aberration=16.),
    "media controls, mid merge": scene([((120, 160), (45, 60), (45,) * 4, A, (110,)),
                                        ((240, 160), (80, 60), (60,) * 4, B, (110,)),
                                        ((360, 160), (45, 60), (45,) * 4, A, (110,))]),
    "radial menu": scene([((240, 250), (30, 30), (30,) * 4, (.7, .9, .7, .3), (0,))]
                         + [fan(i, d) for i, d in enumerate((-153, -111, -69, -27))], bevelWidth=16.),
    "eight shapes": scene([((60 + i % 4 * 120, 100 + i // 4 * 120), (50, 48), (24,) * 4, A, (30,))
                           for i in range(8)], bevelWidth=20.),
    "zero size, zero bevel, negative corner": scene([((240, 160), (0, 0), (9,) * 4, A, (0,)),
                                                     ((100, 100), (40, 40), (-5,) * 4, A, (0,))], bevelWidth=0.),
    "shrunk to nothing, still merging": scene([((150, 160), (60, 60), (30,) * 4, A, (110,)),
                                               ((260, 160), (0, 0), (0,) * 4, B, (110,))]),
}
WIDTH = dict(centers=2, halfSizes=2, cornerRadii=4, tints=4, forms=4)


class Port:
    def __init__(self):
        text = port_shader.OUT.read_text()
        text = text.replace("#version 460 core", "#version 300 es\nprecision highp float;")
        text = text.replace("#include <flutter/runtime_effect.glsl>",
                            "in vec2 v_point;\nvec2 FlutterFragCoord() { return v_point; }")
        self.gl = moderngl.create_context(standalone=True, backend="egl", require=300)
        self.program = self.gl.program(
            vertex_shader="#version 300 es\nin vec2 p; out highp vec2 v_point; uniform highp vec2 out_size;"
                          "void main() { v_point = (p * .5 + .5) * out_size; gl_Position = vec4(p, 0., 1.); }",
            fragment_shader=text)
        quad = self.gl.buffer(np.array([-1, -1, 1, -1, -1, 1, 1, 1], "f4").tobytes())
        self.quad = self.gl.vertex_array(self.program, quad, "p")

    def draw(self, image, values, mode=3., clip=(0., 0., 0., 0.), sigma=0.):
        h, w = image.shape[:2]
        values = dict(values, u_size=(w, h), out_size=(w, h), u_origin_mode=mode,
                      u_view=(W, H), u_clip=clip, u_blur_sigma=sigma,
                      # What the port adds, set to change nothing.
                      u_to_shape=(1., 0., 0., 1.), u_from_shape=(1., 0., 0., 1.),
                      u_pixel=1., u_ior=1.5, u_grade=(1., 1., 0.), forms=[0., 0., 1., 0.] * 8)
        for name, value in values.items():
            if name not in self.program:
                continue
            n = WIDTH.get(name)
            if n:
                value = [tuple(value[i:i + n]) for i in range(0, len(value), n)]
            self.program[name].value = value
        texture = self.gl.texture((w, h), 4, image.tobytes())
        texture.filter = (moderngl.LINEAR,) * 2
        texture.repeat_x = texture.repeat_y = False
        texture.use(0)
        target = self.gl.framebuffer([self.gl.texture((w, h), 4)])
        target.use()
        target.clear()
        self.quad.render(moderngl.TRIANGLE_STRIP)
        return np.frombuffer(target.read(components=4), np.uint8).reshape(h, w, 4).astype(int)


def main():
    parser = argparse.ArgumentParser(description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--node-modules", required=True)
    parser.add_argument("--limit", type=int, default=2, help="largest allowed step out of 255")
    args = parser.parse_args()
    image = picture()
    bad = False
    with tempfile.TemporaryDirectory() as tmp:
        tmp = pathlib.Path(tmp)
        kotlin = (port_shader.HERE / "snapshot/GlassShader.kt").read_text()
        (tmp / "orig.agsl").write_text(port_shader.read_agsl(kotlin))
        (tmp / "in.rgba").write_bytes(image.tobytes())
        (tmp / "cases.json").write_text(json.dumps(CASES))
        (tmp / "run.cjs").write_text(NODE)
        subprocess.run(["node", str(tmp / "run.cjs"), str(tmp),
                        str(pathlib.Path(args.node_modules).resolve())], check=True, timeout=60)
        port = Port()
        for k, (name, values) in enumerate(CASES.items()):
            want = np.frombuffer((tmp / f"sk{k}.rgba").read_bytes(), np.uint8).reshape(H, W, 4).astype(int)
            results = {
                "shared origin": np.abs(port.draw(image, values) - want).max(),
                "whole view": np.abs(port.draw(image, values, mode=1.) - want).max(),
                "found by itself": np.abs(port.draw(image, values, mode=0.) - want).max(),
            }
            # A texture holding only part of the view, as if the engine cropped it.
            x, y, w, h = 20, 10, 440, 300
            got = port.draw(image[y:y + h, x:x + w].copy(), values, mode=0., clip=(x, y, w, h))
            inner = slice(140, h - 140), slice(140, w - 140)  # far from the crop's own edge
            results["cropped"] = np.abs(got - want[y:y + h, x:x + w])[inner].max()
            worst = max(results.values())
            bad |= worst > args.limit
            print(f"{'ok ' if worst <= args.limit else 'BAD'} {name:42s} "
                  + "  ".join(f"{k} {v}" for k, v in results.items()))
    sys.exit("The shader no longer matches the original." if bad else 0)


if __name__ == "__main__":
    main()
