"""Compose skin-1 Blender accessory sheet."""
from PIL import Image, ImageDraw
import os

T = r'C:\Users\user\AppData\Local\Temp'
items = [('kenta', 'KENTA / mempo', 'acc2_kenta'), ('rin', 'RIN / goggles', 'acc2_rin'),
         ('mira', 'MIRA / circlet', 'acc2_mira'), ('grom', 'GROM / horned helm', 'acc2_grom'),
         ('ten', 'TEN / collar', 'acc_ten')]
cw, ch = 300, 460
img = Image.new('RGB', (cw * 5, ch + 32), (20, 22, 26))
d = ImageDraw.Draw(img)
for i, (hid, label, folder) in enumerate(items):
    path = os.path.join(T, folder, hid + '_skin1.png')
    if not os.path.exists(path):
        continue
    im = Image.open(path).convert('RGB').resize((cw, ch))
    img.paste(im, (i * cw, 32))
    d.text((i * cw + 8, 10), label, fill=(215, 220, 230))
img.save(r'docs/models/skins_blender.png')
print('saved docs/models/skins_blender.png')
