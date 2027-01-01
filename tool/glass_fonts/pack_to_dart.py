#!/usr/bin/env python3
"""Writes the packed fonts of GlassText as Dart.

    python3 tool/glass_fonts/pack_to_dart.py <folder with the *.pack.json>

A pack holds the strokes down the middle of a font's letters, in steps of a
fifth of a unit, where the capital H is 100 units high. It is put into one file
of strings a font, so that an app only carries the fonts it names.
"""

import json
import pathlib
import sys

OUT = (
    pathlib.Path(__file__).resolve().parents[2]
    / "packages/material_liquid_glass/lib/src/text/fonts"
)

# File, pack, the font's name and its copyright line, as in the font itself.
FONTS = [
    (
        "script",
        "Borel",
        "Borel",
        "Copyright 2023 The Borel Project Authors (https://github.com/RosaWagner/Borel)",
    ),
    (
        "cursive",
        "Playwrite_IN",
        "Playwrite IN",
        "Copyright 2023 The Playwrite Project Authors (https://github.com/TypeTogether/Playwrite)",
    ),
    (
        "neon",
        "Tilt_Neon",
        "Tilt Neon",
        "Copyright 2019 The Tilt Project Authors (https://github.com/googlefonts/Tilt-Fonts)",
    ),
    (
        "deco",
        "Poiret_One",
        "Poiret One",
        "Copyright (c) 2011, Denis Masharov (denis.masharov@gmail.com)",
    ),
]

HEADER = """\
// Made by tool/glass_fonts/pack_to_dart.py. Don't edit by hand.
//
// The strokes of {name}, made into tubes.
// {copyright}
// Licensed under the SIL Open Font License 1.1; see LICENSE.
//
// Not part of the public API.
// ignore_for_file: public_member_api_docs
"""


def literal(text, width=74):
    """Adjacent literals that fit the line, never cut inside an escape."""
    lines, line = [], ""
    for char in text:
        char = "\\" + char if char in "\\'$" else char
        if len(line) + len(char) > width:
            lines.append(line)
            line = ""
        line += char
    lines.append(line)
    return "\n".join("    '%s'" % line for line in lines)


def write(folder, file, pack, name, copyright):
    font = json.loads((folder / (pack + ".pack.json")).read_text("utf-8"))
    for text in font["glyphs"]:
        assert "/" not in text, "a glyph holds the separator"
    for text in font["forms"]:
        assert ";" not in text, "a form holds the separator"
    strings = {
        "chars": font["chars"],
        "metrics": " ".join(
            str(font[key])
            for key in ("em", "space", "radius", "top", "bottom", "rights")
        ),
        "left": font["left"],
        "right": font["right"],
        "kernLeft": font["kernLeft"],
        "kernRight": font["kernRight"],
        "kern": font["kern"],
        "forms": ";".join(font["forms"]),
        "glyphs": "/".join(font["glyphs"]),
    }
    out = HEADER.format(name=name, copyright=copyright)
    for key, text in strings.items():
        text = literal(text)
        line = "const String %s = %s;" % (key, text.strip())
        if "\n" in text or len(line) > 80:
            line = "const String %s =\n%s;" % (key, text)
        out += "\n" + line + "\n"
    (OUT / (file + ".dart")).write_text(out, "utf-8")
    print(file, sum(map(len, strings.values())), "characters")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    OUT.mkdir(parents=True, exist_ok=True)
    for entry in FONTS:
        write(pathlib.Path(sys.argv[1]), *entry)
