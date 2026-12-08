"""Generates Pinne's button style textures. Run from the addon folder: python3 tools/make_textures.py

Media/shadow.png  soft black ring, half inside and half outside the icon edge.
                  Drawn at 4/3 of the icon size; the icon spans the middle 96px.
Media/mask.png    icon mask with slightly rounded corners.
Media/round_mask.png    circular icon mask (also the cooldown swipe shape).
Media/round_border.png  "Round" style ring: dark gold bevel lit from above, a soft
                  shadow cast inwards onto the icon and a faint one outside.
                  Drawn at 4/3 of the icon size like shadow.png.
Distances are in icon pixels at a 40px icon, so the look scales with the icon.
"""
from PIL import Image

def rounded_dist(px, py, half, radius):
    """Signed distance to a rounded square centred on 0 (positive = inside)."""
    qx, qy = abs(px) - (half - radius), abs(py) - (half - radius)
    outside = (max(qx, 0) ** 2 + max(qy, 0) ** 2) ** 0.5
    inside = min(max(qx, qy), 0)
    return radius - (outside + inside)

def smoothstep(t):
    t = min(max(t, 0.0), 1.0)
    return t * t * (3 - 2 * t)

ICON = 40.0          # reference icon size
RADIUS = 2.0         # corner radius
PEAK_AT, PEAK = 1.45, 0.47
OUTER, INNER = -3.0, 5.3   # where the shadow fades out, outside/inside the edge

def shadow_alpha(s):
    if s <= PEAK_AT:
        t = (s - OUTER) / (PEAK_AT - OUTER)
        return PEAK * max(t, 0) ** 2
    return PEAK * smoothstep((INNER - s) / (INNER - PEAK_AT))

def render(size, icon_px, alpha_of, supersample=4):
    img = Image.new("RGBA", (size, size), (255, 255, 255, 0))
    scale = ICON / icon_px  # texture px -> reference icon px
    for y in range(size):
        for x in range(size):
            acc = 0.0
            for sy in range(supersample):
                for sx in range(supersample):
                    px = (x + (sx + 0.5) / supersample - size / 2) * scale
                    py = (y + (sy + 0.5) / supersample - size / 2) * scale
                    acc += alpha_of(rounded_dist(px, py, ICON / 2, RADIUS))
            img.putpixel((x, y), (255, 255, 255, round(255 * acc / supersample ** 2)))
    return img

render(128, 96, shadow_alpha).save("Media/shadow.png")
render(64, 64, lambda s: 1.0 if s >= 0 else 0.0).save("Media/mask.png")


# ---------------------------------------------------------------------------
# Round style. d: distance from the icon's circular edge (positive = outside),
# in reference icon pixels.
# ---------------------------------------------------------------------------
import math

RING_IN, RING_OUT = -1.6, 2.4      # ring body
GOLD = (0.80, 0.66, 0.40)
DARK = (0.10, 0.08, 0.05)

def over(dst, src):
    """Composites src over dst (straight-alpha RGBA, floats)."""
    sa, da = src[3], dst[3]
    a = sa + da * (1 - sa)
    if a == 0:
        return (0, 0, 0, 0)
    return tuple((src[i] * sa + dst[i] * da * (1 - sa)) / a for i in range(3)) + (a,)

def ring_color(d, ny):
    """Colour at distance d; ny: -1 at the top of the circle, 1 at the bottom."""
    c = (0.0, 0.0, 0.0, 0.0)
    # Faint drop shadow outside the ring.
    if d > RING_OUT - 0.5:
        t = (d - (RING_OUT - 0.5)) / 3.0
        c = over(c, (0, 0, 0, 0.45 * (1 - smoothstep(t))))
    # Inner shadow on the icon.
    if d < RING_IN + 0.5:
        t = ((RING_IN + 0.5) - d) / 4.0
        c = over(c, (0, 0, 0, 0.6 * (1 - smoothstep(t))))
    # Ring body, anti-aliased edges (coverage over half a pixel either side).
    cover = min(smoothstep((d - RING_IN) / 0.6 + 0.5), smoothstep((RING_OUT - d) / 0.6 + 0.5))
    if cover > 0:
        u = (d - RING_IN) / (RING_OUT - RING_IN)            # 0 inner .. 1 outer
        bevel = math.sin(math.pi * min(max(u, 0), 1)) ** 0.7  # bright middle, dark rims
        light = 0.55 + 0.45 * (-ny)                          # lit from above
        k = min(max(0.15 + 0.85 * bevel * (0.55 + 0.6 * light), 0), 1.15)
        rgb = tuple(min(DARK[i] + (GOLD[i] - DARK[i]) * k, 1) for i in range(3))
        c = over(c, rgb + (cover,))
    return c

def render_round(size, icon_px, supersample=4):
    img = Image.new("RGBA", (size, size))
    scale = ICON / icon_px
    for y in range(size):
        for x in range(size):
            acc = [0.0, 0.0, 0.0, 0.0]
            for sy in range(supersample):
                for sx in range(supersample):
                    px = (x + (sx + 0.5) / supersample - size / 2) * scale
                    py = (y + (sy + 0.5) / supersample - size / 2) * scale
                    r = math.hypot(px, py)
                    c = ring_color(r - ICON / 2, py / r if r else 0)
                    for i in range(3):
                        acc[i] += c[i] * c[3]   # premultiplied while averaging
                    acc[3] += c[3]
            n = supersample ** 2
            a = acc[3] / n
            rgb = [round(255 * acc[i] / acc[3]) if acc[3] else 0 for i in range(3)]
            img.putpixel((x, y), tuple(rgb) + (round(255 * a),))
    return img

def circle_alpha(size):
    img = Image.new("RGBA", (size, size), (255, 255, 255, 0))
    ss = 4
    for y in range(size):
        for x in range(size):
            acc = 0
            for sy in range(ss):
                for sx in range(ss):
                    px = x + (sx + 0.5) / ss - size / 2
                    py = y + (sy + 0.5) / ss - size / 2
                    acc += 1 if math.hypot(px, py) <= size / 2 - 0.5 else 0
            img.putpixel((x, y), (255, 255, 255, round(255 * acc / ss ** 2)))
    return img

render_round(128, 96).save("Media/round_border.png")
circle_alpha(64).save("Media/round_mask.png")
