#!/usr/bin/env python3
"""Author a one-off, detailed static accelerator model for the catalog."""

from __future__ import annotations

import math
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DEST = ROOT / "assets" / "components" / "accelerator_atlas96"

MATERIALS = {
    "Graphite": ("0.035 0.050 0.066", "0.12 0.16 0.19", "0.74"),
    "Shell": ("0.105 0.145 0.178", "0.52 0.61 0.65", "0.46"),
    "BlackCeramic": ("0.012 0.020 0.028", "0.20 0.24 0.27", "0.34"),
    "BrushedMetal": ("0.34 0.40 0.43", "0.75 0.79 0.80", "0.28"),
    "Rotor": ("0.065 0.088 0.103", "0.30 0.36 0.38", "0.38"),
    "SignalTeal": ("0.04 0.64 0.67", "0.34 0.77 0.76", "0.25"),
    "Copper": ("0.62 0.27 0.095", "0.69 0.39 0.20", "0.30"),
    "ContactGold": ("0.80 0.55 0.15", "0.85 0.72 0.42", "0.24"),
}


class Model:
    def __init__(self) -> None:
        self.vertices: list[tuple[float, float, float]] = []
        self.faces: list[tuple[str, tuple[int, ...]]] = []

    def face(self, material: str, *points: tuple[float, float, float]) -> None:
        first = len(self.vertices) + 1
        self.vertices.extend(points)
        self.faces.append((material, tuple(range(first, first + len(points)))))

    def box(
        self,
        material: str,
        center: tuple[float, float, float],
        size: tuple[float, float, float],
    ) -> None:
        cx, cy, cz = center
        sx, sy, sz = (value / 2.0 for value in size)
        x0, x1, y0, y1, z0, z1 = cx - sx, cx + sx, cy - sy, cy + sy, cz - sz, cz + sz
        a = (x0, y0, z0)
        b = (x1, y0, z0)
        c = (x1, y1, z0)
        d = (x0, y1, z0)
        e = (x0, y0, z1)
        f = (x1, y0, z1)
        g = (x1, y1, z1)
        h = (x0, y1, z1)
        for points in ((a, d, c, b), (e, f, g, h), (a, b, f, e), (d, h, g, c), (a, e, h, d), (b, c, g, f)):
            self.face(material, *points)

    def disk(self, material: str, x: float, y: float, z: float, radius: float, depth: float, sides: int = 32) -> None:
        lower = [(x + radius * math.cos(math.tau * i / sides), y + radius * math.sin(math.tau * i / sides), z) for i in range(sides)]
        upper = [(px, py, z + depth) for px, py, _ in lower]
        for index in range(sides):
            next_index = (index + 1) % sides
            self.face(material, lower[index], lower[next_index], upper[next_index], upper[index])
        self.face(material, *reversed(lower))
        self.face(material, *upper)

    def ring(self, material: str, x: float, y: float, z: float, outer: float, inner: float, depth: float, sides: int = 40) -> None:
        for index in range(sides):
            angle_a = math.tau * index / sides
            angle_b = math.tau * (index + 1) / sides
            a0 = (x + outer * math.cos(angle_a), y + outer * math.sin(angle_a), z)
            a1 = (x + inner * math.cos(angle_a), y + inner * math.sin(angle_a), z)
            b0 = (x + outer * math.cos(angle_b), y + outer * math.sin(angle_b), z)
            b1 = (x + inner * math.cos(angle_b), y + inner * math.sin(angle_b), z)
            self.face(material, a0, b0, (b0[0], b0[1], z + depth), (a0[0], a0[1], z + depth))
            self.face(material, a1, (a1[0], a1[1], z + depth), (b1[0], b1[1], z + depth), b1)
            self.face(material, a0, a1, b1, b0)
            self.face(material, (a0[0], a0[1], z + depth), (b0[0], b0[1], z + depth), (b1[0], b1[1], z + depth), (a1[0], a1[1], z + depth))

    def fan_blade(self, cx: float, cy: float, z: float, angle: float) -> None:
        def point(radius: float, theta: float, height: float) -> tuple[float, float, float]:
            return (cx + radius * math.cos(theta), cy + radius * math.sin(theta), z + height)

        # A swept, tapered vane with a raised outer tip.
        self.face(
            "Rotor",
            point(0.018, angle - 0.08, 0.000),
            point(0.083, angle + 0.08, 0.003),
            point(0.071, angle + 0.32, 0.006),
            point(0.039, angle + 0.24, 0.004),
        )

    def build(self) -> None:
        # Stacked metal core and an angular, beveled outer shroud.
        self.box("Graphite", (0.0, 0.0, 0.0), (0.700, 0.154, 0.255))
        self.box("Shell", (0.0, 0.079, 0.0), (0.666, 0.012, 0.238))
        self.box("BlackCeramic", (0.0, 0.087, 0.0), (0.584, 0.006, 0.190))
        self.box("Shell", (0.0, -0.083, -0.008), (0.652, 0.010, 0.231))

        # Three real fan assemblies on a recessed face, each with a separate ring, hub and blades.
        for fan_x in (-0.213, 0.0, 0.213):
            self.disk("BlackCeramic", fan_x, 0.0, 0.129, 0.096, 0.008)
            self.ring("BrushedMetal", fan_x, 0.0, 0.137, 0.091, 0.080, 0.008)
            self.ring("SignalTeal", fan_x, 0.0, 0.145, 0.080, 0.076, 0.002)
            for blade in range(9):
                self.fan_blade(fan_x, 0.0, 0.140, math.tau * blade / 9.0)
            self.disk("Graphite", fan_x, 0.0, 0.146, 0.033, 0.009, 24)
            self.ring("BrushedMetal", fan_x, 0.0, 0.155, 0.031, 0.027, 0.002, 24)
            self.disk("SignalTeal", fan_x, 0.0, 0.157, 0.012, 0.002, 20)
            for screw in range(4):
                angle = math.tau * (screw + 0.5) / 4.0
                self.disk("BrushedMetal", fan_x + 0.084 * math.cos(angle), 0.084 * math.sin(angle), 0.146, 0.004, 0.002, 8)

        # Segmented backplate with raised ribs, copper heat pipes and HBM package locations.
        self.box("BlackCeramic", (0.0, 0.0, -0.131), (0.674, 0.140, 0.008))
        self.box("Shell", (0.0, 0.0, -0.137), (0.640, 0.112, 0.006))
        for rib_x in (-0.275, -0.235, 0.235, 0.275):
            self.box("BrushedMetal", (rib_x, 0.0, -0.143), (0.008, 0.086, 0.004))
        for lane in (-0.026, 0.0, 0.026):
            self.box("Copper", (0.0, lane, -0.148), (0.340, 0.004, 0.004))
        for chip_x in (-0.155, 0.155):
            self.box("Graphite", (chip_x, 0.0, -0.147), (0.092, 0.076, 0.009))
            self.box("SignalTeal", (chip_x, 0.0, -0.153), (0.054, 0.040, 0.003))
            for pin in range(4):
                self.box("ContactGold", (chip_x - 0.028 + pin * 0.018, 0.024, -0.155), (0.008, 0.004, 0.002))

        # Exposed lower heatsink fins and thermal bridge details.
        for fin in range(25):
            x = -0.294 + fin * 0.0245
            self.box("BrushedMetal", (x, -0.091, -0.012), (0.008, 0.030, 0.208))
        for pipe_x in (-0.19, -0.095, 0.0, 0.095, 0.19):
            self.box("Copper", (pipe_x, -0.108, 0.0), (0.018, 0.008, 0.188))

        # Full-height mounting bracket, ventilation slots and dual retention tabs.
        self.box("BrushedMetal", (0.364, -0.004, 0.0), (0.014, 0.170, 0.250))
        self.box("BlackCeramic", (0.373, 0.019, 0.0), (0.004, 0.025, 0.138))
        for vent in range(6):
            self.box("Graphite", (0.376, -0.045 + vent * 0.015, 0.0), (0.003, 0.006, 0.164))
        for screw_y in (-0.065, 0.061):
            self.disk("ContactGold", 0.374, screw_y, 0.127, 0.006, 0.003, 10)
        for tab_y in (-0.097, 0.097):
            self.box("BrushedMetal", (0.332, tab_y, 0.0), (0.078, 0.012, 0.250))
        self.box("Graphite", (0.0, -0.091, 0.0), (0.380, 0.018, 0.016))
        for contact in range(48):
            x = -0.183 + contact * 0.00775
            self.box("ContactGold", (x, -0.103, 0.0), (0.0048, 0.004, 0.010))

        # Die-cast corner guards and non-branded telemetry strip.
        for x_sign in (-1.0, 1.0):
            for y_sign in (-1.0, 1.0):
                self.box("BrushedMetal", (x_sign * 0.321, y_sign * 0.071, 0.0), (0.026, 0.018, 0.222))
        self.box("SignalTeal", (-0.284, 0.064, 0.0), (0.026, 0.003, 0.104))
        for led in range(5):
            self.box("SignalTeal", (-0.270 + led * 0.010, 0.069, 0.0), (0.004, 0.002, 0.020))

    def write(self, path: Path) -> None:
        self.build()
        with path.open("w", encoding="ascii") as output:
            output.write("# Individually authored, original server accelerator mesh.\n")
            output.write("mtllib material.mtl\no Atlas_Matrix_Accelerator_96\n")
            for x, y, z in self.vertices:
                output.write(f"v {x:.6f} {y:.6f} {z:.6f}\n")
            active_material = ""
            for material, indices in self.faces:
                if material != active_material:
                    output.write(f"usemtl {material}\n")
                    active_material = material
                output.write("f " + " ".join(str(index) for index in indices) + "\n")


def write_materials() -> None:
    blocks = [
        f"newmtl {name}\n"
        f"Kd {diffuse}\n"
        f"Ks {specular}\n"
        f"Ns {shininess}\n"
        "illum 2"
        for name, (diffuse, specular, shininess) in MATERIALS.items()
    ]
    (DEST / "material.mtl").write_text("\n\n".join(blocks) + "\n", encoding="ascii")


def main() -> None:
    DEST.mkdir(parents=True, exist_ok=True)
    model = Model()
    model.write(DEST / "model.obj")
    write_materials()
    (DEST / "asset.txt").write_text(
        "Component ID: accelerator_atlas96\n"
        "Source resource: gpu/atlas_hbm3e.tres\n"
        "Mesh format: individually authored static OBJ\n"
        "Design: triple-fan compute accelerator, exposed fin stack, heat pipes, backplate and PCIe contact fingers\n"
        "Branding: original, non-branded design\n",
        encoding="utf-8",
    )
    print(f"Authored accelerator mesh: {len(model.vertices)} vertices, {len(model.faces)} faces at {DEST}")


if __name__ == "__main__":
    main()
