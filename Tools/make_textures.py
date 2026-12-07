"""Generates Pinne's button style textures (run from the addon folder).

Media/shadow.png  soft black ring, half inside and half outside the icon edge.
                  Drawn at 4/3 of the icon size; the icon spans the middle 96px.
Media/mask.png    icon mask with slightly rounded corners.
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
