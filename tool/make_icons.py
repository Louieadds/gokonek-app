"""Makes the splash pictures from assets/icon.png so the logo shows big on the opening screen.

assets/splash.png    the logo trimmed of empty space, wide (shown on Android 11 and older)
assets/splash12.png  the logo sized to sit inside Android 12+'s round splash frame without being cut
"""
import pathlib
from PIL import Image, ImageChops

a = pathlib.Path(__file__).resolve().parent.parent / 'assets'
im = Image.open(a / 'icon.png').convert('RGBA')
flat = Image.alpha_composite(Image.new('RGBA', im.size, (255, 255, 255, 255)), im).convert('RGB')
diff = ImageChops.difference(flat, Image.new('RGB', im.size, (255, 255, 255))).convert('L').point(lambda v: 255 if v > 24 else 0)
box = diff.getbbox() or (0, 0) + im.size
logo = im.crop(box)
w, h = logo.size

def place(canvas, width_share):
    c = Image.new('RGBA', (canvas, canvas), (255, 255, 255, 0))
    s = min(canvas * width_share / w, canvas * width_share / h)
    l = logo.resize((max(1, int(w * s)), max(1, int(h * s))), Image.LANCZOS)
    c.alpha_composite(l, ((canvas - l.width) // 2, (canvas - l.height) // 2))
    return c

place(1000, .56).save(a / 'splash.png')          # flutter_native_splash treats it as 4x: about 140dp wide, normal app size
# Android 12+: 288dp square, only the middle circle (2/3) shows; keep the logo's corners inside it
diag = (w * w + h * h) ** .5
place(1152, 0.62 * max(w, h) / diag).save(a / 'splash12.png')  # about 145dp wide, inside the round frame
print('logo box', box, 'splash pictures made')
