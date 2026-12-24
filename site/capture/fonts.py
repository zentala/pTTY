#!/usr/bin/env python3
"""Cut the page's fonts down to the characters it uses.

usage: python3 fonts.py <Archivo variable .ttf> <JetBrainsMonoNerdFont-Regular.ttf> <...-Bold.ttf>
needs: pip install fonttools brotli

Run again when a recording brings a character that is missing. Licences are in
site/public/fonts.
"""
import pathlib
import sys

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

OUT = pathlib.Path(__file__).resolve().parents[1] / "src/fonts"
TEXT = "U+20-7E,U+A0,U+B7,U+D7,U+17B,U+142,U+2013,U+2014,U+2018,U+2019,U+201C,U+201D,U+2026,U+2190-2193"
# The marks of the agent's screen (bullet, prompt), box drawing, blocks, marks, the ten
# frames of a braille spinner, and the three pTTY icons from Material Design Icons.
SPINNER = "U+2807,U+280B,U+280F,U+2819,U+2826,U+2827,U+2834,U+2838,U+2839,U+283C"
TERMINAL = f"U+20-7E,U+A0,U+B7,U+2022,U+203A,U+2190-2193,U+2261,U+2500-257F,U+2580-2590,U+25CB,U+25CF,U+2713,{SPINNER},U+F08A9,U+F0C8A,U+F1ACB"


def cut(font, characters, name, features):
    options = subset.Options(flavor="woff2", layout_features=features)
    cutter = subset.Subsetter(options)
    cutter.populate(unicodes=subset.parse_unicodes(characters))
    cutter.subset(font)
    subset.save_font(font, str(OUT / name), options)
    print(name, (OUT / name).stat().st_size)


OUT.mkdir(parents=True, exist_ok=True)
text, regular, bold = (TTFont(path) for path in sys.argv[1:4])
text = instancer.instantiateVariableFont(text, {"wdth": (100, 100, 118), "wght": (400, 400, 750)})
cut(text, TEXT, "archivo.woff2", ["kern", "tnum", "ccmp", "mark"])
cut(regular, TERMINAL, "terminal.woff2", [])
cut(bold, TERMINAL, "terminal-bold.woff2", [])
