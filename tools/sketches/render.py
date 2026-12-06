#!/usr/bin/env python3
"""Render exercise sketches from poses.py into a preview image.

Usage:
    python3 tools/sketches/render.py [key ...]

Without arguments every pose is rendered. The result is written to
tools/sketches/preview.png (requires matplotlib).
"""
import os
import sys

import matplotlib

matplotlib.use("Agg")

import matplotlib.pyplot as plt  # noqa: E402
from matplotlib.patches import (  # noqa: E402
    Circle, FancyArrowPatch, PathPatch, Rectangle,
)
from matplotlib.path import Path  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from poses import POSES  # noqa: E402

NEAR, FAR = "#E8720C", "#F3B57A"
PROP_GRAY = "#999"


def draw(ax, pose, props, offset=0):
    """Draw a stick figure pose and its props, shifted by ``offset``."""
    def point(key):
        return (pose[key][0] + offset, pose[key][1])

    def line(a, b, color, width=3.2):
        ax.plot([a[0], b[0]], [a[1], b[1]], color=color, lw=width,
                solid_capstyle="round")

    # Far side first so the near side is drawn on top.
    for side, color in (("F", FAR), ("N", NEAR)):
        if side == "N":
            # Torso, optionally curved through "mid".
            if "mid" in pose:
                path = Path([point("neck"), point("mid"), point("hip")],
                            [Path.MOVETO, Path.CURVE3, Path.CURVE3])
                ax.add_patch(PathPatch(path, fill=False, color=NEAR, lw=3.6,
                                       capstyle="round"))
            else:
                line(point("neck"), point("hip"), NEAR, 3.6)
            line(point("neck"), point("head"), NEAR, 2.5)
        line(point("neck"), point("e" + side), color)
        line(point("e" + side), point("h" + side), color)
        line(point("hip"), point("k" + side), color)
        line(point("k" + side), point("f" + side), color)
        if "t" + side in pose:
            line(point("f" + side), point("t" + side), color, 2.6)
    ax.add_patch(Circle(point("head"), 4.3, color=NEAR))

    if "wall" in props:
        ax.plot([88 + offset, 88 + offset], [8, 64], color=PROP_GRAY, lw=2)
    if "wallBack" in props:
        ax.plot([34 + offset, 34 + offset], [4, 64], color=PROP_GRAY, lw=2)
    if "bench" in props:
        ax.add_patch(Rectangle((6 + offset, 50), 22, 14, color="#ccc"))
    if "step" in props:
        ax.add_patch(Rectangle((56 + offset, 57), 26, 7, color="#ccc"))
    if "roll" in pose:
        ax.add_patch(Circle(point("roll"), 4.5, color="#7aa", zorder=0))


def main():
    """Render the requested poses (or all) into preview.png."""
    keys = sys.argv[1:] or list(POSES)
    rows = (len(keys) + 2) // 3
    fig, axes = plt.subplots(rows, 3, figsize=(15, 2.9 * rows), squeeze=False)
    for ax in axes.flat:
        ax.axis("off")

    for ax, key in zip(axes.flat, keys):
        data = POSES[key]
        width = 210 if "end" in data else 100
        ax.set_xlim(0, width)
        ax.set_ylim(70, 0)
        ax.set_aspect("equal")
        ax.plot([0, width], [64.5, 64.5], color="#bbb", lw=1)
        draw(ax, data["start"], data.get("props", []))
        if "end" in data:
            ax.add_patch(FancyArrowPatch((96, 35), (112, 35), arrowstyle="-|>",
                                         mutation_scale=14, color="#888"))
            draw(ax, data["end"], data.get("props", []), offset=110)
        ax.set_title(f'{key}: {data["title"]}', fontsize=11)

    plt.tight_layout()
    out = os.path.join(HERE, "preview.png")
    plt.savefig(out, dpi=70)
    print("Preview:", out)


if __name__ == "__main__":
    main()
