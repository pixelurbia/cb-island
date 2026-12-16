#!/usr/bin/env python3
"""Write a Plasma frame SVG for a rounded rectangle, so Plasma's own blur can follow the island's shape.

    frame.py RADIUS TOP RIGHT BOTTOM LEFT [square-top]   (insets: empty space between the window edge and the shape;
                                                          square-top: only the bottom corners are round, for the notch)

Prints {"path": ...}. Files go to ~/.cache/cb-island/ and are named by their numbers, so KSvg's cache
never serves a stale shape. Plasma uses the svg's "mask-*" pieces to shape the blur and the click area.
"""
import json, os, sys

def frame(r, t, rt, b, l, square_top=False):
    cw_l, cw_r, ch_t, ch_b = l + r, rt + r, t + r, b + r
    W, H = cw_l + 1 + cw_r, ch_t + 1 + ch_b          # 3x3 grid, 1px stretchable middle
    x2, y2 = cw_l + 1, ch_t + 1                      # where the right column / bottom row start
    clear = 'fill="#000" fill-opacity="0"'
    def piece(name, box, shape):
        bx, by, bw, bh = box
        return f'<g id="{name}"><rect x="{bx}" y="{by}" width="{bw}" height="{bh}" {clear}/>{shape}</g>'
    def arc(cx, cy, sx, sy, ex, ey):
        return f'<path d="M{sx},{sy} A{r},{r} 0 0 1 {ex},{ey} L{cx},{cy} Z" fill="#fff"/>'
    def rect(x, y, w, h):
        return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="#fff"/>' if w > 0 and h > 0 else ''
    pieces = {
        "topleft":     ((0, 0, cw_l, ch_t), rect(l, t, r, r) if square_top else arc(cw_l, ch_t, l, ch_t, cw_l, t)),
        "top":         ((cw_l, 0, 1, ch_t), rect(cw_l, t, 1, r)),
        "topright":    ((x2, 0, cw_r, ch_t), rect(x2, t, r, r) if square_top else arc(x2, ch_t, x2, t, x2 + r, ch_t)),
        "left":        ((0, ch_t, cw_l, 1), rect(l, ch_t, r, 1)),
        "center":      ((cw_l, ch_t, 1, 1), rect(cw_l, ch_t, 1, 1)),
        "right":       ((x2, ch_t, cw_r, 1), rect(x2, ch_t, r, 1)),
        "bottomleft":  ((0, y2, cw_l, ch_b), arc(cw_l, y2, cw_l, y2 + r, l, y2)),
        "bottom":      ((cw_l, y2, 1, ch_b), rect(cw_l, y2, 1, r)),
        "bottomright": ((x2, y2, cw_r, ch_b), arc(x2, y2, x2 + r, y2, x2, y2 + r)),
    }
    body = []
    for prefix in ("", "mask-"):
        for name, (box, shape) in pieces.items():
            body.append(piece(prefix + name, box, shape))
    # Zero margins: the window keeps exactly the size of what it shows (no frame padding added).
    for side in ("top", "bottom", "left", "right"):
        body.append(f'<rect id="hint-{side}-margin" x="0" y="0" width="0" height="0" {clear}/>')
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">{"".join(body)}</svg>\n'

def main():
    try:
        r, t, rt, b, l = (max(0, int(round(float(v)))) for v in sys.argv[1:6])
        sq = len(sys.argv) > 6 and sys.argv[6] == "square-top"
    except Exception:
        print(json.dumps({"error": "usage: frame.py RADIUS TOP RIGHT BOTTOM LEFT"})); return
    d = os.path.join(os.path.expanduser("~"), ".cache", "cb-island")
    os.makedirs(d, exist_ok=True)
    p = os.path.join(d, f"frame2-{r}-{t}-{rt}-{b}-{l}{'-sq' if sq else ''}.svg")
    if not os.path.exists(p):
        tmp = p + ".tmp"
        with open(tmp, "w") as f:
            f.write(frame(r, t, rt, b, l, sq))
        os.replace(tmp, p)
    print(json.dumps({"path": p}))

if __name__ == "__main__":
    main()
