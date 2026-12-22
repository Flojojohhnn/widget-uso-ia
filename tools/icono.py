"""Dibuja el ícono propio del widget (dos barras de uso). Uso: python tools/icono.py src/UsoIA/UsoIA.ico"""
import sys
from PIL import Image, ImageDraw
S = 1024
im = Image.new("RGBA", (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
d.rounded_rectangle((32, 32, S-32, S-32), 220, fill=(0x1A, 0x1C, 0x20, 255), outline=(0x4A, 0x4F, 0x59, 255), width=20)
for y, w, c in ((300, .68, (0x4C, 0xC3, 0x8A)), (570, .36, (0xF0, 0x8A, 0x4B))):
    d.rounded_rectangle((180, y, S-180, y+160), 80, fill=(0x3A, 0x3F, 0x48))
    d.rounded_rectangle((180, y, 180+(S-360)*w, y+160), 80, fill=c)
im.save(sys.argv[1], sizes=[(n, n) for n in (16, 20, 24, 32, 40, 48, 64, 128, 256)])
