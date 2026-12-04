#!/usr/bin/env python3
"""Erzeugt LaufTracker/SketchCatalog.swift aus poses.py.

Ablauf für neue oder geänderte Skizzen:
  1. Pose in poses.py anlegen/ändern (Koordinaten: x 0–100 nach rechts, y 0–70 nach unten, Boden y = 64).
  2. python3 tools/sketches/render.py <key> …   → tools/sketches/preview.png ansehen und nachjustieren.
  3. python3 tools/sketches/generate_swift.py   → schreibt LaufTracker/SketchCatalog.swift neu.
  4. Neue Fälle ggf. in SketchKind.suggest(for:) (Sketches.swift) und als Übung in ExerciseLibrary.swift ergänzen.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
from poses import POSES  # noqa: E402


def spec(pose):
    return "; ".join(f"{k} {v[0]:g} {v[1]:g}" for k, v in pose.items())


def main():
    cases = []
    for key, data in POSES.items():
        end = f'"{spec(data["end"])}"' if "end" in data else "nil"
        props = ",".join(data.get("props", []))
        cases.append(
            f'        case .{key}:\n'
            f'            return ("{data["title"]}",\n'
            f'                    "{spec(data["start"])}",\n'
            f'                    {end}, "{props}")')

    swift = f'''// ⚠️ GENERIERT von tools/sketches/generate_swift.py aus tools/sketches/poses.py – nicht von Hand ändern.
import Foundation

enum SketchKind: String, CaseIterable, Identifiable, Codable {{
    case {", ".join(POSES.keys())}

    var id: String {{ rawValue }}
    var title: String {{ spec.title }}
    var startPose: Pose {{ Pose(spec.start) }}
    var endPose: Pose? {{ spec.end.map {{ Pose($0) }} }}
    /// Requisiten: wall (Wand vorn), wallBack (Wand hinten), bench (Sofa/Bank hinten), step (Stufe vorn)
    var props: Set<String> {{ Set(spec.props.split(separator: ",").map(String.init)) }}

    private var spec: (title: String, start: String, end: String?, props: String) {{
        switch self {{
{chr(10).join(cases)}
        }}
    }}
}}
'''
    target = os.path.join(REPO, "LaufTracker", "SketchCatalog.swift")
    with open(target, "w") as f:
        f.write(swift)
    print(f"{len(POSES)} Skizzen → {os.path.relpath(target, REPO)}")


if __name__ == "__main__":
    main()
