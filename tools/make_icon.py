from PIL import Image, ImageDraw, ImageFilter
import math

S = 4096          # supersampled working size
OUT = 1024
img = Image.new("RGB", (S, S), (7, 10, 15))

# --- diagonal background gradient -------------------------------------------
top = (22, 38, 60)
bottom = (5, 8, 13)
grad = Image.new("RGB", (S, S))
gd = ImageDraw.Draw(grad)
for i in range(S * 2):
    t = i / (S * 2 - 1)
    col = tuple(int(top[c] + (bottom[c] - top[c]) * t) for c in range(3))
    gd.line([(0, i), (i, 0)], fill=col, width=2)
img = grad

d = ImageDraw.Draw(img, "RGBA")

# --- faint grid --------------------------------------------------------------
step = S // 10
for i in range(1, 10):
    d.line([(i * step, 0), (i * step, S)], fill=(255, 255, 255, 9), width=3)
    d.line([(0, i * step), (S, i * step)], fill=(255, 255, 255, 9), width=3)

# --- chart geometry ----------------------------------------------------------
pts = [
    (0.16, 0.74),
    (0.32, 0.62),
    (0.44, 0.68),
    (0.58, 0.50),
    (0.70, 0.56),
    (0.85, 0.30),
]
pix = [(x * S, y * S) for x, y in pts]

green_bright = (62, 226, 141)
green_deep = (18, 163, 91)

# --- area fill under the line ------------------------------------------------
area = Image.new("L", (S, S), 0)
ad = ImageDraw.Draw(area)
poly = pix + [(pix[-1][0], S), (pix[0][0], S)]
ad.polygon(poly, fill=255)
ramp = Image.new("L", (1, S))
for y in range(S):
    t = y / (S - 1)
    ramp.putpixel((0, y), max(0, int(150 * (1 - t) ** 1.7)))
ramp = ramp.resize((S, S))
hramp = Image.new("L", (S, 1))
for x in range(S):
    t = x / (S - 1)
    a = 255 if t < 0.80 else max(0, int(255 * (1 - (t - 0.80) / 0.20)))
    hramp.putpixel((x, 0), a)
hramp = hramp.resize((S, S))
area = Image.composite(area, Image.new("L", (S, S), 0), ramp)
area = Image.composite(area, Image.new("L", (S, S), 0), hramp)
fill_layer = Image.new("RGBA", (S, S), green_deep + (0,))
fill_layer.putalpha(area)
img = Image.alpha_composite(img.convert("RGBA"), fill_layer).convert("RGB")

# --- glow behind the line ----------------------------------------------------
glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
gl = ImageDraw.Draw(glow)
gl.line(pix, fill=green_bright + (150,), width=70, joint="curve")
glow = glow.filter(ImageFilter.GaussianBlur(60))
img = Image.alpha_composite(img.convert("RGBA"), glow).convert("RGB")

# --- main line ---------------------------------------------------------------
line = Image.new("RGBA", (S, S), (0, 0, 0, 0))
ld = ImageDraw.Draw(line)
ld.line(pix, fill=green_bright + (255,), width=62, joint="curve")
for p in pix:
    ld.ellipse([p[0] - 31, p[1] - 31, p[0] + 31, p[1] + 31], fill=green_bright + (255,))
img = Image.alpha_composite(img.convert("RGBA"), line).convert("RGB")

# --- arrowhead ---------------------------------------------------------------
ax, ay = pix[-1]
prev = pix[-2]
ang = math.atan2(ay - prev[1], ax - prev[0])
head_len, head_w = 300, 210
tip = (ax + head_len * math.cos(ang), ay + head_len * math.sin(ang))
left = (ax + head_w * math.cos(ang + math.pi / 2), ay + head_w * math.sin(ang + math.pi / 2))
right = (ax + head_w * math.cos(ang - math.pi / 2), ay + head_w * math.sin(ang - math.pi / 2))
d = ImageDraw.Draw(img, "RGBA")
d.polygon([tip, left, right], fill=green_bright + (255,))

# --- vignette ---------------------------------------------------------------
vig = Image.new("L", (S, S), 0)
vd = ImageDraw.Draw(vig)
vd.ellipse([-S * 0.35, -S * 0.35, S * 1.35, S * 1.35], fill=255)
vig = vig.filter(ImageFilter.GaussianBlur(S // 12))
dark = Image.new("RGB", (S, S), (2, 4, 8))
img = Image.composite(img, dark, vig)

# --- finish ------------------------------------------------------------------
img = img.resize((OUT, OUT), Image.LANCZOS)
img.save("/home/ubuntu/day-trader/DayTrader/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png", optimize=True)
print("wrote icon", img.size)
