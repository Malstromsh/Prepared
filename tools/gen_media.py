#!/usr/bin/env python3
"""Draws Media/*.tga (32x32, transparent): the official logos in tools/logos/, and
the padlocks of the menus (drawn here: lock.tga, unlock.tga).

Usage: python tools/gen_media.py      (needs Pillow)

discord.svg: the Symbol in its own blurple, from https://discord.com/branding
github.svg: the Invertocat in white, from https://brand.github.com (GitHub_Logos.zip)
The logos belong to Discord and GitHub: never recolored or stretched here.
Reads what these files use: absolute M, C, L, H, V, Z paths of one color, the
holes as subpaths.
"""
import pathlib, re
from PIL import Image, ImageChops, ImageColor, ImageDraw

ROOT = pathlib.Path(__file__).resolve().parent.parent
SIZE, MARGIN, OVER, STEPS = 32, 1, 16, 24


def subpaths(d):
    """The path's outlines as lists of points, its curves cut in segments."""
    tokens = re.findall(r"[A-Za-z]|[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?", d)
    out, i, cmd, x, y = [], 0, None, 0.0, 0.0
    while i < len(tokens):
        if tokens[i].isalpha():
            cmd, i = tokens[i], i + 1
            if cmd == "Z":
                x, y = out[-1][0]
                continue
        n = {"M": 2, "L": 2, "H": 1, "V": 1, "C": 6}[cmd]  # another command: an error
        v, i = [float(t) for t in tokens[i:i + n]], i + n
        if cmd == "M":
            out.append([])
            x, y = v
            cmd = "L"  # the pairs after the first are lines
        elif cmd == "L":
            x, y = v
        elif cmd == "H":
            x = v[0]
        elif cmd == "V":
            y = v[0]
        else:
            x1, y1, x2, y2, x3, y3 = v
            for s in range(1, STEPS):
                t, u = s / STEPS, 1 - s / STEPS
                out[-1].append((u**3 * x + 3 * u * u * t * x1 + 3 * u * t * t * x2 + t**3 * x3,
                                u**3 * y + 3 * u * u * t * y1 + 3 * u * t * t * y2 + t**3 * y3))
            x, y = x3, y3
        out[-1].append((x, y))
    return out


def draw(name):
    svg = (ROOT / "tools" / "logos" / (name + ".svg")).read_text(encoding="utf-8")
    w, h = map(float, re.search(r'viewBox="0 0 ([\d.]+) ([\d.]+)"', svg).groups())
    (d, fill), = re.findall(r'<path d="([^"]+)" fill="([^"]+)"', svg)
    side = SIZE * OVER
    scale = (SIZE - 2 * MARGIN) * OVER / max(w, h)  # the same both ways
    dx, dy = (side - w * scale) / 2, (side - h * scale) / 2
    mask = Image.new("1", (side, side))
    for points in subpaths(d):
        part = Image.new("1", (side, side))
        ImageDraw.Draw(part).polygon([(x * scale + dx, y * scale + dy) for x, y in points], fill=1)
        mask = ImageChops.logical_xor(mask, part)
    # the color under the transparent pixels too: no dark fringe in game
    icon = Image.new("RGBA", (SIZE, SIZE), ImageColor.getrgb(fill) + (0,))
    icon.putalpha(mask.convert("L").resize((SIZE, SIZE), Image.Resampling.BOX))
    (ROOT / "Media").mkdir(exist_ok=True)
    icon.save(ROOT / "Media" / (name + ".tga"))


GOLD, GOLD_DARK, EDGE = (255, 209, 48), (222, 150, 10), (46, 30, 4)


def padlock(name, closed):
    """A yellow padlock with a dark edge, its shackle closed or swung open."""
    side = SIZE * OVER
    def box(*v):
        return [c * OVER for c in v]

    def shape(grow):
        mask = Image.new("L", (side, side))
        pen = ImageDraw.Draw(mask)
        # the shackle: an arch and its legs, one of them in the air when open
        x, top, width = (9, 2, 14) if closed else (1, 2, 14)
        thick = 4
        pen.rounded_rectangle(box(x - grow, top - grow, x + width + grow, 24), radius=(width / 2 + grow) * OVER, fill=255)
        pen.rounded_rectangle(box(x + thick + grow, top + thick + grow, x + width - thick - grow, 30),
                              radius=(width / 2 - thick - grow) * OVER, fill=0)
        pen.rectangle(box(0, 17, 32, 32), fill=0)
        if not closed:
            pen.rectangle(box(0, 12 + grow, x + thick + grow + 1, 32), fill=0)
        pen.rounded_rectangle(box(6 - grow, 14 - grow, 26 + grow, 29 + grow), radius=(2.5 + grow) * OVER, fill=255)
        return mask

    shade = Image.new("RGB", (side, side))
    pen = ImageDraw.Draw(shade)
    for y in range(side):
        t = y / side
        pen.line([(0, y), (side, y)], fill=tuple(round(a + (b - a) * t) for a, b in zip(GOLD, GOLD_DARK)))
    icon = Image.new("RGB", (side, side), EDGE)
    icon.paste(shade, mask=shape(0))
    pen = ImageDraw.Draw(icon)
    pen.ellipse(box(13.5, 17.5, 18.5, 22.5), fill=EDGE)
    pen.rectangle(box(14.9, 21, 17.1, 26), fill=EDGE)
    alpha = shape(1.4).resize((SIZE, SIZE), Image.Resampling.BOX)
    icon = icon.resize((SIZE, SIZE), Image.Resampling.BOX).convert("RGBA")
    icon.putalpha(alpha)
    icon.save(ROOT / "Media" / (name + ".tga"))


for logo in ("discord", "github"):
    draw(logo)
padlock("lock", True)
padlock("unlock", False)
