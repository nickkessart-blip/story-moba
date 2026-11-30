"""Compose CC0 hero screenshots for docs (final)."""
from PIL import Image, ImageDraw
import os

T = r'C:\Users\user\AppData\Local\Temp'
out = r'docs/models'
os.makedirs(os.path.join(out, 'compare'), exist_ok=True)

kenta = os.path.join(T, 'finali_kenta')
Image.open(os.path.join(kenta, 'kenta_hero.png')).save(os.path.join(out, 'kenta_cc0_hero.png'))
Image.open(os.path.join(T, 'final_kenta.png')).save(os.path.join(out, 'kenta_cc0_game.png'))

names = [('kenta_hero.png', 'hero'), ('kenta_3q.png', '3/4'), ('kenta_back.png', 'back'),
         ('kenta_top.png', 'top'), ('kenta_face.png', 'face'), ('kenta_swing.png', 'swing')]
cell = (430, 520)
sheet = Image.new('RGB', (cell[0] * 3, cell[1] * 2), (20, 22, 26))
d = ImageDraw.Draw(sheet)
for i, (f, label) in enumerate(names):
    im = Image.open(os.path.join(kenta, f)).convert('RGB')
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
d.text((8, 10), 'before: parts + Node3D rig', fill=(220, 180, 150))
d.text((p.width + 38, 10), 'after: CC0 skinned, 19k tri / 3 draws', fill=(160, 220, 180))
cmp.save(os.path.join(out, 'compare', 'kenta_cc0_vs_pilot.png'))

roster = [('kenta', 'KENTA', 'finali_kenta'), ('rin', 'RIN', 'finali_rin'), ('mira', 'MIRA', 'finali_mira'),
          ('grom', 'GROM', 'finali_grom'), ('ten', 'TEN', 'finali_ten')]
cw, chh = 300, 520
img = Image.new('RGB', (cw * 5, chh + 34), (20, 22, 26))
d = ImageDraw.Draw(img)
for i, (hid, label, folder) in enumerate(roster):
    im = Image.open(os.path.join(T, folder, hid + '_hero.png')).convert('RGB')
    im = im.resize((cw, chh))
    img.paste(im, (i * cw, 34))
    d.text((i * cw + 10, 12), label, fill=(210, 215, 225))
img.save(os.path.join(out, 'cc0_roster.png'))
print('images ok')
