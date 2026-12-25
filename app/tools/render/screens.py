# Cuts the app pictures for App Shop out of screenshots (402 x 874 points, 3x):
#   screens.py <folder with atlas_1.png, atlas_2.png, ...> app/assets/art/screens
# Take the screenshots with tool/stage.dart, "size 402 874 62 34" and "shot".
import sys
from PIL import Image
src,out=sys.argv[1:3]
names=[f'{a}_{n}' for a in 'atlas ops research wheels driver depot deck scout cam roll crew guide settings film rivals tasks clock ghosts dash'.split() for n in (1,2)]+['ops_3','settings_3']
for n in names:
    im=Image.open(f"{src}/{'driver_a' if n=='driver_2' else n}.png").convert('RGB')
    k=im.width/402
    im.crop((0,round(118*k),im.width,round(815*k))).resize((480,832),Image.LANCZOS).save(f'{out}/{n}.webp',quality=82,method=6)
print(len(names))
