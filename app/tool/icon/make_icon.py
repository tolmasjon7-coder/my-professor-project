from PIL import Image, ImageDraw, ImageFont, ImageFilter
S = 1024
FONT = '/home/user/my-professor-project/app/assets/fonts/Inter-ExtraBold.ttf'

def gradient(size, c1, c2):
    g = Image.new('RGB', (size, size))
    px = g.load()
    for y in range(size):
        for x in range(size):
            t = (x + y) / (2 * size - 2)
            px[x, y] = tuple(int(c1[i] + (c2[i] - c1[i]) * t) for i in range(3))
    return g

def icon(full_bleed=False):
    bg = gradient(S, (255, 176, 120), (226, 84, 14))
    mask = Image.new('L', (S, S), 0)
    if full_bleed:
        mask.paste(255, (0, 0, S, S))
    else:
        ImageDraw.Draw(mask).rounded_rectangle((40, 40, S - 40, S - 40), radius=230, fill=255)
    out = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    out.paste(bg, (0, 0), mask)
    d = ImageDraw.Draw(out)
    # speech bubble
    bx0, by0, bx1, by1 = 250, 230, 774, 700
    d.rounded_rectangle((bx0, by0, bx1, by1), radius=120, fill=(255, 255, 255, 255))
    d.polygon([(360, 680), (330, 820), (480, 690)], fill=(255, 255, 255, 255))
    f = ImageFont.truetype(FONT, 400)
    text = 'E'
    w = d.textlength(text, font=f)
    d.text(((bx0 + bx1 - w) / 2, by0 + 15), text, font=f, fill=(242, 107, 29, 255))
    # small lilac dot
    d.ellipse((690, 180, 830, 320), fill=(123, 97, 201, 255), outline=(255, 255, 255, 255), width=18)
    return out

big = icon()
big.save('icon_1024.png')
big.save('app_icon.ico', sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
for name, px in [('mdpi', 48), ('hdpi', 72), ('xhdpi', 96), ('xxhdpi', 144), ('xxxhdpi', 192)]:
    big.resize((px, px), Image.LANCZOS).save(f'ic_launcher_{name}.png')
big.resize((256, 256), Image.LANCZOS).save('preview_256.png')
big.resize((32, 32), Image.LANCZOS).resize((128, 128), Image.NEAREST).save('preview_32.png')
print('ok')
