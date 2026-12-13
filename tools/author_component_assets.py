#!/usr/bin/env python3
"""Offline authoring tool: bake one static OBJ and albedo texture per component."""

from __future__ import annotations

import hashlib
import math
import re
import struct
import zlib
from pathlib import Path

PROJECT = Path(__file__).resolve().parents[1]
RESOURCE_ROOT = PROJECT / "resources" / "components"
ASSET_ROOT = PROJECT / "assets" / "components"
SHARED_ASSET_ROOT = PROJECT / "assets" / "shared"
TEXTURE_SIZE = 128
INDIVIDUALLY_AUTHORED_IDS = {"accelerator_atlas96"}

PALETTES = {
    0: ((52, 94, 122), (180, 193, 184)),
    1: ((27, 86, 75), (181, 145, 70)),
    2: ((73, 72, 131), (191, 170, 94)),
    3: ((39, 93, 112), (161, 197, 194)),
    4: ((88, 55, 121), (131, 98, 182)),
    5: ((34, 100, 105), (94, 213, 187)),
    6: ((69, 76, 89), (197, 123, 59)),
    7: ((48, 65, 81), (79, 181, 203)),
    8: ((41, 98, 109), (100, 211, 199)),
    9: ((44, 104, 85), (90, 210, 156)),
    10: ((44, 66, 82), (196, 128, 62)),
    11: ((29, 82, 102), (81, 185, 218)),
    12: ((61, 82, 104), (167, 193, 218)),
    13: ((69, 75, 90), (204, 157, 69)),
    14: ((47, 70, 95), (76, 164, 213)),
}


def parse_resources() -> list[tuple[str, str, int]]:
    entries: list[tuple[str, str, int]] = []
    for path in sorted(RESOURCE_ROOT.rglob("*.tres")):
        text = path.read_text(encoding="utf-8")
        component_id = re.search(r'^id\s*=\s*"([^"]+)"', text, re.MULTILINE)
        component_type = re.search(r"^component_type\s*=\s*(\d+)", text, re.MULTILINE)
        if component_id and component_type:
            entries.append((component_id.group(1), path.stem, int(component_type.group(1))))
    return entries


def png_chunk(kind: bytes, data: bytes) -> bytes:
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)


def write_texture(path: Path, component_id: str, kind: int, map_kind: str = "albedo") -> None:
    base, accent = PALETTES.get(kind, PALETTES[14])
    seed = int(hashlib.sha256(component_id.encode()).hexdigest()[:8], 16)
    pixels = bytearray()
    for y in range(TEXTURE_SIZE):
        for x in range(TEXTURE_SIZE):
            grain = ((x * 17 + y * 31 + seed) % 13) - 6
            panel_edge = x % 32 in (0, 1) or y % 32 in (0, 1)
            trace = (x + (seed >> 4) % 17) % 29 in (0, 1) and y % 4 == 0
            serial_band = 114 <= y <= 119
            if map_kind == "normal":
                color = (100, 100, 244) if panel_edge else ((156, 110, 239) if trace else (128 + grain * 2, 128 - grain, 250))
            elif map_kind == "roughness":
                shade = 72 if panel_edge else (115 if trace else 178 + grain * 3)
                color = (shade, shade, shade)
            elif panel_edge:
                color = (9, 15, 23)
            elif trace or serial_band:
                color = accent
            else:
                color = tuple(max(0, min(255, channel + grain)) for channel in base)
            pixels.extend((*color, 255))
    stride = TEXTURE_SIZE * 4
    raw = b"".join(b"\x00" + bytes(pixels[y * stride:(y + 1) * stride]) for y in range(TEXTURE_SIZE))
    ihdr = struct.pack(">2I5B", TEXTURE_SIZE, TEXTURE_SIZE, 8, 6, 0, 0, 0)
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + png_chunk(b"IHDR", ihdr) + png_chunk(b"IDAT", zlib.compress(raw, 8)) + png_chunk(b"IEND", b""))


class Obj:
    def __init__(self) -> None:
        self.vertices: list[tuple[float, float, float]] = []
        self.uvs: list[tuple[float, float]] = []
        self.faces: list[tuple[str, tuple[int, ...], tuple[int, ...]]] = []

    def box(self, center: tuple[float, float, float], size: tuple[float, float, float], material: str = "ComponentSurface") -> None:
        cx, cy, cz = center
        sx, sy, sz = (v / 2.0 for v in size)
        points = [
            (cx - sx, cy - sy, cz - sz), (cx + sx, cy - sy, cz - sz),
            (cx + sx, cy + sy, cz - sz), (cx - sx, cy + sy, cz - sz),
            (cx - sx, cy - sy, cz + sz), (cx + sx, cy - sy, cz + sz),
            (cx + sx, cy + sy, cz + sz), (cx - sx, cy + sy, cz + sz),
        ]
        start = len(self.vertices) + 1
        self.vertices.extend(points)
        uv_start = len(self.uvs) + 1
        self.uvs.extend(((0, 0), (1, 0), (1, 1), (0, 1)) * 6)
        sides = ((0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (3, 7, 6, 2), (0, 4, 7, 3), (1, 2, 6, 5))
        for face_idx, side in enumerate(sides):
            vi = tuple(start + i for i in side)
            ti = tuple(uv_start + face_idx * 4 + i for i in range(4))
            self.faces.append((material, vi, ti))

    def cylinder(self, center: tuple[float, float, float], radius: float, depth: float, axis: str = "y", sides: int = 16, material: str = "ComponentSurface") -> None:
        cx, cy, cz = center
        start = len(self.vertices) + 1
        for ring in (-0.5, 0.5):
            for idx in range(sides):
                angle = math.tau * idx / sides
                a, b = math.cos(angle) * radius, math.sin(angle) * radius
                if axis == "z":
                    point = (cx + a, cy + b, cz + ring * depth)
                elif axis == "x":
                    point = (cx + ring * depth, cy + a, cz + b)
                else:
                    point = (cx + a, cy + ring * depth, cz + b)
                self.vertices.append(point)
        uv_start = len(self.uvs) + 1
        for ring in range(2):
            for idx in range(sides):
                self.uvs.append((idx / sides, float(ring)))
        for idx in range(sides):
            a = start + idx
            b = start + (idx + 1) % sides
            c = start + sides + (idx + 1) % sides
            d = start + sides + idx
            t = uv_start + idx
            t2 = uv_start + (idx + 1) % sides
            self.faces.append((material, (a, b, c, d), (t, t2, uv_start + sides + (idx + 1) % sides, uv_start + sides + idx)))
        for ring, reverse in ((0, True), (1, False)):
            center_index = len(self.vertices) + 1
            self.vertices.append((cx, cy, cz))
            center_uv = len(self.uvs) + 1
            self.uvs.append((0.5, 0.5))
            base = start + ring * sides
            for idx in range(sides):
                first, second = base + idx, base + (idx + 1) % sides
                face = (center_index, second, first) if reverse else (center_index, first, second)
                self.faces.append((material, face, (center_uv, uv_start + ring * sides + (idx + 1) % sides, uv_start + ring * sides + idx)))

    def write(self, path: Path, object_name: str) -> None:
        with path.open("w", encoding="ascii") as output:
            output.write("# Static mesh using shared component-type PBR material atlases.\n")
            output.write("mtllib material.mtl\no " + object_name + "\n")
            for v in self.vertices:
                output.write("v %.5f %.5f %.5f\n" % v)
            for uv in self.uvs:
                output.write("vt %.5f %.5f\n" % uv)
            output.write("usemtl ComponentSurface\ns 1\n")
            for _mat, vertices, uvs in self.faces:
                output.write("f " + " ".join(f"{v}/{t}" for v, t in zip(vertices, uvs)) + "\n")


def build_mesh(kind: int, seed: int) -> Obj:
    model = Obj()
    variation = 0.92 + (seed % 17) * 0.01
    dark = "ComponentSurface"
    metal = "ComponentSurface"
    match kind:
        case 0:  # CPU package, heat spreader, contact pads and radial cooling stack.
            model.box((0, 0, 0), (0.38 * variation, 0.055, 0.38 * variation), dark)
            model.box((0, 0.037, 0), (0.31, 0.025, 0.31), metal)
            model.box((0, 0.054, 0), (0.22, 0.010, 0.22), dark)
            for fin in range(7):
                model.box((0, 0.075, -0.14 + fin * 0.047), (0.33, 0.018, 0.018), metal)
            for x in range(5):
                for z in range(5):
                    model.box((-0.15 + x * 0.075, -0.032, -0.15 + z * 0.075), (0.024, 0.008, 0.024), metal)
        case 1:  # Motherboard with socket, DIMM banks, PCIe slots, VRM blocks and ports.
            model.box((0, 0, 0), (0.58 * variation, 0.035, 0.48 * variation), dark)
            model.box((0, 0.026, 0.015), (0.16, 0.026, 0.16), metal)
            model.box((0, 0.043, 0.015), (0.11, 0.012, 0.11), dark)
            for slot in range(8):
                model.box((0.19, 0.038, -0.18 + slot * 0.048), (0.025, 0.018, 0.034), metal)
            for slot in range(4):
                model.box((-0.08 + slot * 0.09, 0.035, 0.18), (0.070, 0.014, 0.018), metal)
            for x in (-0.24, 0.24):
                for z in (-0.18, 0.18):
                    model.cylinder((x, 0.026, z), 0.018, 0.012, sides=8)
            for chip in range(6):
                model.box((-0.22 + (chip % 3) * 0.09, 0.03, -0.12 + (chip // 3) * 0.09), (0.055, 0.018, 0.05), dark)
            model.box((0.29, 0, 0), (0.04, 0.05, 0.34), metal)
        case 2:  # Memory DIMM board with IC packages and gold-contact edge.
            model.box((0, 0, 0), (0.49 * variation, 0.045, 0.105), dark)
            for chip in range(10):
                model.box((-0.21 + chip * 0.046, 0.027, 0), (0.032, 0.012, 0.074), metal)
            for contact in range(20):
                model.box((-0.225 + contact * 0.023, -0.025, 0), (0.010, 0.008, 0.082), metal)
            model.box((0, 0.035, 0), (0.28, 0.008, 0.088), dark)
        case 3:  # NVMe carrier, controller, NAND blocks and connector key.
            model.box((0, 0, 0), (0.48 * variation, 0.025, 0.105), dark)
            model.box((-0.12, 0.019, 0), (0.075, 0.014, 0.070), metal)
            for chip in range(4):
                model.box((0.01 + chip * 0.075, 0.018, 0), (0.055, 0.012, 0.065), dark)
            model.box((-0.24, 0, 0), (0.025, 0.025, 0.070), metal)
            model.cylinder((0.22, 0.018, 0), 0.009, 0.009, sides=8)
        case 4:  # Triple-fan accelerator, shroud, backplate, heatsink and edge connector.
            model.box((0, 0, 0), (0.68 * variation, 0.14, 0.22), dark)
            model.box((0, 0.078, 0), (0.62, 0.020, 0.20), metal)
            model.box((0, -0.08, -0.03), (0.60, 0.018, 0.16), dark)
            for fan in range(3):
                x = -0.22 + fan * 0.22
                model.cylinder((x, 0, 0.116), 0.078, 0.018, axis="z", sides=24)
                model.cylinder((x, 0, 0.128), 0.024, 0.008, axis="z", sides=16, material=metal)
                for blade in range(7):
                    angle = math.tau * blade / 7
                    model.box((x + math.cos(angle) * 0.044, math.sin(angle) * 0.044, 0.132), (0.038, 0.012, 0.008), metal)
            for fin in range(18):
                model.box((-0.29 + fin * 0.034, -0.085, -0.04), (0.012, 0.035, 0.14), metal)
            model.box((0.34, 0, 0), (0.018, 0.16, 0.22), metal)
            model.box((0, -0.09, 0.06), (0.46, 0.018, 0.025), metal)
        case 5:  # Network adapter with dual cages, heatsink, bracket and edge fingers.
            model.box((0, 0, 0), (0.42, 0.045, 0.18), dark)
            for port in range(2):
                model.box((-0.12 + port * 0.24, 0.015, 0.105), (0.12, 0.052, 0.035), metal)
                model.box((-0.12 + port * 0.24, 0.018, 0.124), (0.065, 0.014, 0.008), dark)
            model.box((0.20, 0, -0.02), (0.045, 0.11, 0.22), metal)
            for fin in range(8):
                model.box((-0.06 + fin * 0.025, 0.04, -0.03), (0.012, 0.025, 0.09), metal)
        case 6:  # PSU casing with exhaust fan, grille, modular sockets and vent slots.
            model.box((0, 0, 0), (0.34 * variation, 0.23, 0.30), dark)
            model.box((0, 0.12, 0), (0.31, 0.012, 0.27), metal)
            model.cylinder((0, 0, 0.156), 0.098, 0.012, axis="z", sides=24)
            model.cylinder((0, 0, 0.166), 0.018, 0.012, axis="z", sides=12, material=metal)
            for spoke in range(8):
                angle = math.tau * spoke / 8
                model.box((math.cos(angle) * 0.048, math.sin(angle) * 0.048, 0.176), (0.070, 0.008, 0.006), metal)
            for socket in range(6):
                model.box((-0.12 + socket * 0.047, -0.07, 0.156), (0.032, 0.034, 0.012), metal)
            for vent in range(7):
                model.box((-0.13 + vent * 0.043, 0.10, -0.03), (0.012, 0.012, 0.18), dark)
        case 7:  # Rack/server enclosure with perforated fascia, handles and feet.
            model.box((0, 0, 0), (0.82 * variation, 0.28, 0.62), dark)
            model.box((0, 0, 0.315), (0.76, 0.24, 0.02), metal)
            for vent in range(12):
                model.box((-0.30 + vent * 0.055, 0.02, 0.33), (0.018, 0.16, 0.008), dark)
            for led in range(4):
                model.cylinder((-0.29 + led * 0.07, -0.085, 0.33), 0.012, 0.012, axis="z", sides=10, material=metal)
            for side in (-1, 1):
                model.box((side * 0.39, 0, 0), (0.025, 0.25, 0.60), metal)
                model.box((side * 0.34, -0.17, -0.22), (0.08, 0.05, 0.08), dark)
        case 8:  # Dual fan cooler with copper coldplate and fin stack.
            model.box((0, 0, 0), (0.30 * variation, 0.12, 0.30), dark)
            for fan in range(2):
                x = -0.14 + fan * 0.28
                model.cylinder((x, 0.09, 0), 0.105, 0.028, sides=24)
                model.cylinder((x, 0.108, 0), 0.024, 0.012, sides=12, material=metal)
                for blade in range(7):
                    angle = math.tau * blade / 7
                    model.box((x + math.cos(angle) * 0.062, 0.11, math.sin(angle) * 0.062), (0.045, 0.008, 0.012), metal)
            model.box((0, -0.08, 0), (0.18, 0.035, 0.18), metal)
            for fin in range(9):
                model.box((-0.12 + fin * 0.03, 0.015, 0), (0.009, 0.07, 0.22), metal)
        case 10:  # Power/network cable body with molded strain reliefs and plugs.
            length = min(1.25, max(0.35, 0.35 + variation * 0.6))
            model.cylinder((0, 0.045, 0), 0.025, length, axis="x", sides=12)
            for end in (-1, 1):
                model.box((end * length * 0.48, 0.045, 0), (0.10, 0.065, 0.075), metal)
                for contact in range(3):
                    model.cylinder((end * length * 0.53, 0.025 + contact * 0.02, -0.018), 0.007, 0.012, axis="x", sides=8, material=dark)
            for rib in range(4):
                model.cylinder((-0.11 + rib * 0.07, 0.045, 0), 0.031, 0.012, axis="x", sides=12, material=metal)
        case 9 | 11 | 12 | 13 | 14:
            model.box((0, 0, 0), (0.52, 0.16, 0.42), dark)
            model.box((0, 0.09, 0), (0.48, 0.018, 0.38), metal)
            for detail in range(8):
                model.box((-0.19 + detail * 0.055, 0.105, 0), (0.018, 0.012, 0.25), dark)
        case _:
            model.box((0, 0, 0), (0.30, 0.14, 0.30), dark)
    return model


def write_mtl(path: Path, component_id: str, kind: int) -> None:
    base, accent = PALETTES.get(kind, PALETTES[14])
    kd = tuple(round(channel / 255.0, 4) for channel in accent)
    text = (
        "newmtl ComponentSurface\n"
        + f"# Material authored for {component_id}; palette base {base}\n"
        + ("Kd %.4f %.4f %.4f\n" % kd)
        + "Ks 0.42 0.46 0.50\n"
        + "Ns 90.0\n"
        + "illum 2\n"
        + f"map_Kd ../../shared/component_type_{kind}.png\n"
        + f"map_Bump -bm 0.28 ../../shared/component_type_{kind}_normal.png\n"
        + f"map_Ns ../../shared/component_type_{kind}_roughness.png\n"
    )
    path.write_text(text, encoding="ascii")


def main() -> None:
    components = parse_resources()
    if not components:
        raise SystemExit("No ComponentData resources found.")
    SHARED_ASSET_ROOT.mkdir(parents=True, exist_ok=True)
    component_types = sorted({kind for _, _, kind in components})
    for kind in component_types:
        for map_kind, suffix in (("albedo", ""), ("normal", "_normal"), ("roughness", "_roughness")):
            write_texture(
                SHARED_ASSET_ROOT / f"component_type_{kind}{suffix}.png",
                f"shared-component-type-{kind}-{map_kind}",
                kind,
                map_kind,
            )
    generated_count = 0
    for component_id, display_name, kind in components:
        if component_id in INDIVIDUALLY_AUTHORED_IDS:
            continue
        folder = ASSET_ROOT / component_id
        folder.mkdir(parents=True, exist_ok=True)
        mesh = build_mesh(kind, int(hashlib.sha256(component_id.encode()).hexdigest()[:8], 16))
        mesh.write(folder / "model.obj", component_id)
        write_mtl(folder / "material.mtl", component_id, kind)
        for obsolete_name in ("texture.png", "normal.png", "roughness.png"):
            obsolete_path = folder / obsolete_name
            obsolete_path.unlink(missing_ok=True)
            Path(str(obsolete_path) + ".import").unlink(missing_ok=True)
        (folder / "asset.txt").write_text(
            f"Component ID: {component_id}\n"
            f"Source resource: {display_name}.tres\n"
            f"Mesh format: static OBJ\n"
            f"Textures: shared baked albedo, normal and roughness atlases for component type {kind}\n",
            encoding="utf-8",
        )
        generated_count += 1
    print(
        f"Authored {generated_count} procedural component assets and shared type textures at {ASSET_ROOT}"
    )


if __name__ == "__main__":
    main()
