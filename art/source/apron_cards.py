"""Prints the two apron instruction cards.

python3 art/source/apron_cards.py

Writes art/apron_card_left.webp and art/apron_card_right.webp. The cards use
the project's own OFL fonts and the table's ink colors, at 8 px per table unit
(116 x 24 units).
"""

import os
import random

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SCALE = 8
SIZE = (116 * SCALE, 24 * SCALE)
PAPER = (236, 222, 190)
INK = (18, 52, 58)
RED = (176, 54, 40)
GOLD = (190, 142, 70)

CARDS = {
    "left": ("MIDNIGHT DISPATCH", ["CLEAR 3 SIGNALS TO LIGHT THE EXPRESS", "SHOOT THE LIT RAMP FOR MULTIBALL"]),
    "right": ("3 BALLS PER GAME", ["SWITCHYARD SETS RAISE BONUS TO 5X", "MATCH LAST 2 DIGITS FOR A REPLAY"]),
}


def font(name, size):
    return ImageFont.truetype(os.path.join(ROOT, "fonts", name), size)


def paper(seed):
    rng = random.Random(seed)
    image = Image.new("RGB", SIZE, PAPER)
    grain = Image.new("L", SIZE)
    grain.putdata([rng.randint(118, 138) for _ in range(SIZE[0] * SIZE[1])])
    grain = grain.filter(ImageFilter.GaussianBlur(0.8))
    tone = Image.new("RGB", SIZE, (196, 178, 140))
    # Paper fibre and a faint warm edge, as if the card has sat under a GI bulb.
    image = Image.composite(image, tone, grain.point(lambda v: 255 - abs(v - 128) * 6))
    edge = Image.new("L", SIZE, 0)
    ImageDraw.Draw(edge).rounded_rectangle((0, 0, SIZE[0] - 1, SIZE[1] - 1), 30, outline=255, width=26)
    edge = edge.filter(ImageFilter.GaussianBlur(14))
    return Image.composite(Image.new("RGB", SIZE, (205, 182, 138)), image, edge.point(lambda v: v // 3))


def centered(draw, y, text, face, fill, spacing=0):
    width = draw.textlength(text, font=face) + spacing * (len(text) - 1)
    x = (SIZE[0] - width) / 2
    for letter in text:
        draw.text((x, y), letter, font=face, fill=fill)
        x += draw.textlength(letter, font=face) + spacing


def card(side):
    title, lines = CARDS[side]
    image = paper(side)
    draw = ImageDraw.Draw(image)
    w, h = SIZE
    draw.rounded_rectangle((10, 10, w - 11, h - 11), 22, outline=INK, width=5)
    draw.rounded_rectangle((22, 22, w - 23, h - 23), 14, outline=GOLD, width=2)
    centered(draw, 28, title, font("YoungSerif-Regular.ttf", 44), INK, 5)
    # A red rule with chevrons either side, after the playfield's railway marks.
    y = 88
    draw.line((150, y, w - 150, y), fill=RED, width=4)
    for x, d in ((150, -1), (w - 150, 1)):
        for k in range(3):
            tip = x + d * (14 + k * 14)
            draw.line((tip - d * 10, y - 9, tip, y, tip - d * 10, y + 9), fill=RED, width=4)
    body = font("plex_mono.ttf", 23)
    for row, line in enumerate(lines):
        centered(draw, 101 + row * 31, line, body, INK, 2)
    return image


for side in CARDS:
    path = os.path.join(ROOT, "art", "apron_card_%s.webp" % side)
    card(side).save(path, quality=90, method=6)
    print("wrote", path)
