"""Rendert Skizzen aus poses.py als Vorschau (tools/sketches/preview.png). Aufruf: render.py [key …] – ohne Argumente alle."""
import sys
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Circle, FancyArrowPatch
from matplotlib.path import Path
from matplotlib.patches import PathPatch
import os
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from poses import POSES

NEAR, FAR = "#E8720C", "#F3B57A"

def draw(ax, p, props, ox=0):
    def P(k): return (p[k][0] + ox, p[k][1])
    def line(a, b, c, w=3.2):
        ax.plot([a[0], b[0]], [a[1], b[1]], color=c, lw=w, solid_capstyle="round")
    for side, col in (("F", FAR), ("N", NEAR)):
        if side == "N":
            # Rumpf
            if "mid" in p:
                path = Path([P("neck"), P("mid"), P("hip")], [Path.MOVETO, Path.CURVE3, Path.CURVE3])
                ax.add_patch(PathPatch(path, fill=False, color=NEAR, lw=3.6, capstyle="round"))
            else:
                line(P("neck"), P("hip"), NEAR, 3.6)
            line(P("neck"), P("head"), NEAR, 2.5)
        line(P("neck"), P("e" + side), col); line(P("e" + side), P("h" + side), col)
        line(P("hip"), P("k" + side), col); line(P("k" + side), P("f" + side), col)
        if "t" + side in p:
            line(P("f" + side), P("t" + side), col, 2.6)
    ax.add_patch(Circle(P("head"), 4.3, color=NEAR))
    if "wall" in props:
        ax.plot([88 + ox, 88 + ox], [8, 64], color="#999", lw=2)
    if "wallBack" in props:
        ax.plot([34 + ox, 34 + ox], [4, 64], color="#999", lw=2)
    from matplotlib.patches import Rectangle
    if "bench" in props:
        ax.add_patch(Rectangle((6 + ox, 50), 22, 14, color="#ccc"))
    if "step" in props:
        ax.add_patch(Rectangle((56 + ox, 57), 26, 7, color="#ccc"))
    if "roll" in p:
        ax.add_patch(Circle(P("roll"), 4.5, color="#7aa", zorder=0))

ONLY = sys.argv[1:] if len(sys.argv) > 1 else list(POSES)
n=len(ONLY); rows=(n+2)//3
fig, axes = plt.subplots(rows, 3, figsize=(15, 2.9*rows))
for ax in axes.flat: ax.axis("off")
for ax, key in zip(axes.flat, ONLY):
    d = POSES[key]
    ax.set_xlim(0, 210 if "end" in d else 100); ax.set_ylim(70, 0); ax.set_aspect("equal"); ax.axis("off")
    ax.plot([0, 210 if "end" in d else 100], [64.5, 64.5], color="#bbb", lw=1)
    draw(ax, d["start"], d.get("props", []))
    if "end" in d:
        ax.add_patch(FancyArrowPatch((96, 35), (112, 35), arrowstyle="-|>", mutation_scale=14, color="#888"))
        draw(ax, d["end"], d.get("props", []), ox=110)
    ax.set_title(f'{key}: {d["title"]}', fontsize=11)
plt.tight_layout()
out = os.path.join(HERE, "preview.png")
plt.savefig(out, dpi=70)
print("Vorschau:", out)
