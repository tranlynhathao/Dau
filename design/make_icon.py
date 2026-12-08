#!/usr/bin/env python3
"""Dấu icon: the letter "ấ" built from geometry (no font), on the macOS icon grid.

Grid (1024 canvas, Apple's macOS 11+ template): body 824 x 824 at (100, 100), continuous
corner (superellipse, n = 5). Glyph area: a 520-wide field centred on the body.
The base letter is white; the two marks, which are what Dấu adds, carry the accent colour.
"""
import math, sys

S = 1024
BODY = (100, 100, 824)          # x, y, size

def squircle(x, y, size, n=5.0, steps=256):
    cx, cy, r = x + size / 2, y + size / 2, size / 2
    pts = []
    for i in range(steps):
        t = 2 * math.pi * i / steps
        c, s = math.cos(t), math.sin(t)
        px = cx + r * math.copysign(abs(c) ** (2 / n), c)
        py = cy + r * math.copysign(abs(s) ** (2 / n), s)
        pts.append(f"{px:.2f},{py:.2f}")
    return "M" + " L".join(pts) + " Z"

# Glyph grid on the 1024 canvas (all values in px).
W = 76                 # stroke width of the letter
MARK_W = 62            # stroke width of the marks
R = 150                # bowl radius, to the stroke centre
HAT_HALF, HAT_H = 118, 82    # circumflex half-width and height (centre-line)
GAP_HAT = 54           # clear space between circumflex and letter
GAP_ACUTE = 26         # clear space between the circumflex's end and the acute
ACUTE_DX, ACUTE_DY = 40, 104 # acute run and rise (about 70 degrees)

def glyph(bx, by, base, accent, k=1.0, marks=1.0):
    """'ấ': single-storey a (bowl + stem); circumflex centred on the bowl; acute to its right,
    clear of the circumflex, as Vietnamese type sets the pair."""
    w, mw, r = W * k, MARK_W * k * marks, R * k
    hh, hw = HAT_H * k, HAT_HALF * k
    stem_x = bx + r
    hat_base = by - r - w / 2 - GAP_HAT * k - mw / 2
    hat_top = hat_base - hh
    # The acute starts beside the circumflex's upper half, clear of its round end.
    ax0 = bx + hw + mw + GAP_ACUTE * k
    ay0 = hat_base - hh * 0.35
    parts = [
        f'<circle cx="{bx:.1f}" cy="{by:.1f}" r="{r:.1f}" fill="none" stroke="{base}" stroke-width="{w:.1f}"/>',
        f'<rect x="{stem_x - w/2:.1f}" y="{by - r - w/2:.1f}" width="{w:.1f}" height="{2*r + w:.1f}" fill="{base}"/>',
        f'<polyline points="{bx - hw:.1f},{hat_base:.1f} {bx:.1f},{hat_top:.1f} {bx + hw:.1f},{hat_base:.1f}" fill="none" stroke="{accent}" stroke-width="{mw:.1f}" stroke-linecap="round" stroke-linejoin="round"/>',
        f'<line x1="{ax0:.1f}" y1="{ay0:.1f}" x2="{ax0 + ACUTE_DX*k:.1f}" y2="{ay0 - ACUTE_DY*k:.1f}" stroke="{accent}" stroke-width="{mw:.1f}" stroke-linecap="round"/>',
    ]
    box = (bx - r - w/2, ay0 - ACUTE_DY*k - mw/2, ax0 + ACUTE_DX*k + mw/2, by + r + w/2)
    return "\n  ".join(parts), box

def placed(base, accent, k=1.0, cx=512, cy=512, marks=1.0):
    """Centre the glyph's box on (cx, cy), nudged down 2% for optical balance."""
    _, (x0, y0, x1, y1) = glyph(0, 0, base, accent, k, marks)
    bx = cx - (x0 + x1) / 2
    by = cy - (y0 + y1) / 2 + 0.01 * S
    return glyph(bx, by, base, accent, k, marks)[0]

def concept_a(small=False):
    # Ink-blue body, white letter, warm marks.
    x, y, s = BODY
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {S} {S}" width="{S}" height="{S}">
  <defs>
    <linearGradient id="body" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#2B3F8C"/><stop offset="1" stop-color="#16214F"/>
    </linearGradient>
    <filter id="shadow" x="-10%" y="-10%" width="120%" height="130%">
      <feDropShadow dx="0" dy="12" stdDeviation="14" flood-color="#000" flood-opacity="0.28"/>
    </filter>
  </defs>
  <path id="body-shape" d="{squircle(x, y, s)}" fill="url(#body)" filter="url(#shadow)"/>
  <g id="glyph">
  {placed("#FFFFFF", "#FFB547", 0.95 if small else 0.86, marks=1.45 if small else 1.0)}
  </g>
</svg>'''

def concept_b():
    # A keycap: the letter engraved on a light key, on a dark body.
    x, y, s = BODY
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {S} {S}" width="{S}" height="{S}">
  <defs>
    <linearGradient id="body" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#3A3D45"/><stop offset="1" stop-color="#1C1E23"/></linearGradient>
    <linearGradient id="cap" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FAFAF7"/><stop offset="1" stop-color="#DCDCD6"/></linearGradient>
  </defs>
  <path d="{squircle(x, y, s)}" fill="url(#body)"/>
  <rect x="232" y="218" width="560" height="588" rx="96" fill="#9A9A94"/>
  <rect x="232" y="196" width="560" height="560" rx="96" fill="url(#cap)"/>
  <g>{placed("#1C1E23", "#D6452F", 0.8, 512, 480)}</g>
</svg>'''

def concept_c():
    # The marks alone, as a monogram: what Dấu adds, nothing else.
    x, y, s = BODY
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {S} {S}" width="{S}" height="{S}">
  <path d="{squircle(x, y, s)}" fill="#F4EFE6"/>
  <polyline points="262,640 470,400 678,640" fill="none" stroke="#B3261E" stroke-width="96" stroke-linecap="round" stroke-linejoin="round"/>
  <line x1="702" y1="470" x2="790" y2="276" stroke="#B3261E" stroke-width="96" stroke-linecap="round"/>
</svg>'''

def mark():
    """The glyph alone on a transparent canvas, for README and social images."""
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {S} {S}" width="{S}" height="{S}">
  <g id="glyph">
  {placed("#16214F", "#E8961E", 1.4)}
  </g>
</svg>'''

if __name__ == "__main__":
    which = sys.argv[1]
    print({"a": concept_a, "small": lambda: concept_a(True), "b": concept_b, "c": concept_c, "mark": mark}[which]())
