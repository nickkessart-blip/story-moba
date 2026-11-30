"""Compose Kenta CC0 screenshots for docs."""
from PIL import Image, ImageDraw
import os

src = r'C:\Users\user\AppData\Local\Temp\kenta_cc0_final'
out = r'docs/models'
os.makedirs(out, exist_ok=True)
os.makedirs(os.path.join(out, 'compare'), exist_ok=True)

Image.open(os.path.join(src, 'avatar_hero.png')).save(os.path.join(out, 'kenta_cc0_hero.png'))
Image.open(r'C:\Users\user\AppData\Local\Temp\kenta_cc0_game_final.png').save(os.path.join(out, 'kenta_cc0_game.png'))

names = [('avatar_hero.png', 'hero'), ('avatar_3q.png', '3/4'), ('avatar_back.png', 'back'),
         ('avatar_top.png', 'top'), ('avatar_face.png', 'face'), ('avatar_swing.png', 'swing')]
cell = (430, 520)
sheet = Image.new('RGB', (cell[0] * 3, cell[1] * 2), (20, 22, 26))
d = ImageDraw.Draw(sheet)
for i, (f, label) in enumerate(names):
    im = Image.open(os.path.join(src, f)).convert('RGB')
    im.thumbnail((cell[0] - 10, cell[1] - 30))
    x = (i % 3) * cell[0] + (cell[0] - im.width) // 2
    y = (i // 3) * cell[1] + 24
    sheet.paste(im, (x, y))
    d.text(((i % 3) * cell[0] + 8, (i // 3) * cell[1] + 6), label, fill=(210, 215, 225))
sheet.save(os.path.join(out, 'kenta_cc0_sheet.png'))

p = Image.open(r'docs/models/kenta_parts_hero.png').convert('RGB')
n = Image.open(os.path.join(out, 'kenta_cc0_hero.png')).convert('RGB')
h = 900
p = p.resize((int(p.width * h / p.height), h))
n = n.resize((int(n.width * h / n.height), h))
cmp = Image.new('RGB', (p.width + n.width + 30, h + 36), (20, 22, 26))
cmp.paste(p, (0, 36))
cmp.paste(n, (p.width + 30, 36))
d = ImageDraw.Draw(cmp)
d.text((8, 10), 'pilot: parts + Node3D rig', fill=(220, 180, 150))
d.text((p.width + 38, 10), 'CC0: Quaternius skinned + UAL1', fill=(160, 220, 180))
cmp.save(os.path.join(out, 'compare', 'kenta_cc0_vs_pilot.png'))
print('images ok')
