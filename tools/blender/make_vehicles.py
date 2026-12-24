"""Bake the street fleet as single-surface GLBs in metres.

blender --background --python tools/blender/make_vehicles.py
"""

import math
from pathlib import Path

import bpy
from mathutils import Vector


OUT = Path(__file__).resolve().parents[2] / "assets/models/blender/vehicles"
PAINT, GLASS, DARK, HEAD, TAIL, TRIM, SIGN = range(7)
RIM, BAND = 9, 10
# Length, width, beltline, roof, windshield foot, rear window foot.
CARS = {
    "hatchback": (3.7, 1.66, 0.83, 1.43, 0.28, 0.97),
    "sedan": (4.5, 1.74, 0.83, 1.39, 0.28, 0.77),
    "suv": (4.6, 1.86, 1.02, 1.69, 0.25, 0.97),
    "estate": (4.7, 1.76, 0.86, 1.46, 0.28, 0.95),
    "pickup": (5.1, 1.88, 1.01, 1.67, 0.24, 0.59),
    "taxi": (4.5, 1.74, 0.83, 1.41, 0.28, 0.79),
    "van": (5.2, 1.96, 1.12, 2.25, 0.18, 0.97),
}


class Shell:
    def __init__(self, length):
        self.length = length
        self.vertices = []
        self.faces = []
        self.appearance = []

    def y(self, station):
        return self.length * (0.5 - station)

    def polygon(self, points, part, hint):
        offset = len(self.vertices)
        self.vertices.extend(points)
        self.face(tuple(range(offset, offset + len(points))), part, hint)

    def face(self, indices, part, hint):
        a, b, c = (Vector(self.vertices[i]) for i in indices[:3])
        if (b - a).cross(c - a).dot(Vector(hint)) < 0:
            indices = indices[::-1]
        self.faces.append(indices)
        self.appearance.append(part)

    def loft(self, sections, material):
        """Sections run from bumper to bumper, each with the same ordered perimeter."""
        offset = len(self.vertices)
        count = len(sections[0])
        for section in sections:
            self.vertices.extend(section)
        self.face(tuple(range(offset, offset + count)), material(-1), (0, 1, 0))
        for row in range(len(sections) - 1):
            for j in range(count):
                a = offset + row * count + j
                b = offset + row * count + (j + 1) % count
                p, q = Vector(self.vertices[a]), Vector(self.vertices[b])
                edge = q - p
                normal = Vector((-edge.z, 0, edge.x))
                self.face((a, b, b + count, a + count), material(j), normal)
        rear = offset + (len(sections) - 1) * count
        self.face(tuple(range(rear, rear + count)), material(-1), (0, -1, 0))

    def face_at(self, y, x0, x1, z0, z1, part, end):
        self.polygon([(x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)], part, (0, end, 0))

    def wheel(self, side, station, width, radius, sides=10):
        offset = len(self.vertices)
        for x, rim in ((width - 0.21, radius * 0.91), (width, radius), (width + 0.024, radius * 0.72)):
            for i in range(sides):
                angle = math.tau * i / sides
                self.vertices.append((side * x, self.y(station) + rim * math.cos(angle),
                                      radius + rim * math.sin(angle)))
        for row in range(2):
            for i in range(sides):
                a = offset + row * sides + i
                b = offset + row * sides + (i + 1) % sides
                _, y, z = self.vertices[a]
                self.face((a, b, b + sides, a + sides), DARK, (side * row, y - self.y(station), z - radius))
        self.face(tuple(range(offset + sides * 2, offset + sides * 3)), DARK, (side, 0, 0))
        for i in range(5 if sides == 10 else 3):
            angle = math.tau * i / (5 if sides == 10 else 3)
            spokes = [(0.14, angle - 0.37), (0.67, angle - 0.12), (0.67, angle + 0.13)]
            x = side * (width + 0.026)
            self.polygon([(x, self.y(station) + radius * r * math.cos(a), radius + radius * r * math.sin(a))
                          for r, a in spokes], RIM, (side, 0, 0))

    def export(self, name):
        bpy.ops.object.select_all(action="SELECT")
        bpy.ops.object.delete(use_global=False)
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.vertices, [], self.faces)
        mesh.update()
        mesh.uv_layers.new(name="UVMap")
        parts = mesh.uv_layers.new(name="Vehicle part")
        for polygon, part in zip(mesh.polygons, self.appearance):
            # Only the continuous paint panels are smooth. Glass and detail retain their distinct normals.
            polygon.use_smooth = part == PAINT or part == DARK
            for index in polygon.loop_indices:
                parts.data[index].uv = (part, 0)
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(obj)
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        bpy.ops.export_scene.gltf(filepath=str(OUT / f"{name}.glb"), use_selection=True,
                                  export_materials="NONE")


def ring(y, half_width, floor, shoulder, top, taper=0.88):
    """A curved shoulder between the body side and the gently cambered hood."""
    w = half_width
    return [(-w * 0.91, y, floor), (-w, y, shoulder), (-w * taper, y, top),
            (w * taper, y, top), (w, y, shoulder), (w * 0.91, y, floor)]


def passenger_car(name, spec):
    length, width, belt, roof, front, rear = spec
    shell = Shell(length)
    half = width * 0.5
    tyre = 0.35 if name in ("suv", "pickup", "van") else 0.30
    axle = (0.20, 0.81)
    margin = (tyre + 0.033) / length
    rows = [(0.0, 0.79, 0.24, belt - 0.21), (0.047, 0.96, 0.20, belt - 0.12)]
    for center in axle:
        rows.extend([(center - margin, 1.0, 0.18, belt), (center - margin * 0.60, 1.0, tyre * 1.78, belt),
                     (center + margin * 0.60, 1.0, tyre * 1.78, belt), (center + margin, 1.0, 0.18, belt)])
    rows.extend([(0.951, 0.96, 0.21, belt - 0.06), (1.0, 0.83, 0.26, belt - 0.16)])
    shell.loft([ring(shell.y(t), half * w, floor, max(floor + 0.06, top - 0.12), top)
                for t, w, floor, top in rows], lambda edge: PAINT)

    ramp = 0.18 if name != "van" else 0.11
    back_rake = 0.13 if name in ("sedan", "taxi") else 0.055
    roof_start, roof_end = front + ramp, rear - back_rake
    for y0, y1, lower, upper, w0, w1, windshield in (
        (front, roof_start, belt - 0.018, roof, 0.87, 0.69, True),
        (roof_start, roof_end, roof, roof, 0.69, 0.69, False),
        (roof_end, rear, roof, belt - 0.016, 0.69, 0.86, True),
    ):
        low = belt - 0.02
        top0, top1 = lower, upper
        # The windshield follows the slope across the car, painted roof panels span the middle.
        shell.polygon([(-half * w0, shell.y(y0), top0), (half * w0, shell.y(y0), top0),
                       (half * w1, shell.y(y1), top1), (-half * w1, shell.y(y1), top1)],
                      GLASS if windshield else PAINT, (0, 0, 1))
        for sign in (-1, 1):
            points = [(sign * half * 0.87, shell.y(y0), low),
                      (sign * half * 0.87, shell.y(y1), low),
                      (sign * half * w1, shell.y(y1), top1),
                      (sign * half * w0, shell.y(y0), top0)]
            if windshield:
                points = (points[0], points[1], points[2]) if lower < upper else (points[0], points[1], points[3])
            shell.polygon(points, GLASS, (sign, 0, 0))
    pillar = (roof_start + roof_end) / 2
    for side in (-1, 1):
        x = side * half
        shell.polygon([(x * 0.88, shell.y(pillar - 0.012), belt),
                       (x * 0.88, shell.y(pillar + 0.014), belt),
                       (x * 0.70, shell.y(pillar + 0.014), roof - 0.006),
                       (x * 0.70, shell.y(pillar - 0.012), roof - 0.006)], DARK, (side, 0, 0))
        mirror = shell.y(roof_start - 0.05)
        shell.polygon([(x * 0.84, mirror + 0.08, belt + 0.16),
                       (x * 1.075, mirror + 0.025, belt + 0.15),
                       (x * 1.075, mirror - 0.12, belt + 0.14),
                       (x * 0.84, mirror - 0.075, belt + 0.10)], PAINT, (side, 0, 1))
        for center in axle:
            shell.wheel(side, center, half * 0.972, tyre)
    if name == "pickup":
        shell.polygon([(-half * 0.76, shell.y(0.62), belt + 0.012),
                       (half * 0.76, shell.y(0.62), belt + 0.012),
                       (half * 0.76, shell.y(0.96), belt - 0.03),
                       (-half * 0.76, shell.y(0.96), belt - 0.03)], DARK, (0, 0, 1))
    if name == "taxi":
        y = shell.y(pillar)
        shell.polygon([(-0.25, y + 0.10, roof), (0.25, y + 0.10, roof),
                       (0.20, y + 0.03, roof + 0.15), (-0.20, y + 0.03, roof + 0.15)], SIGN, (0, 1, 0))
        shell.polygon([(-0.25, y - 0.10, roof), (0.25, y - 0.10, roof),
                       (0.20, y + 0.03, roof + 0.15), (-0.20, y + 0.03, roof + 0.15)], SIGN, (0, -1, 0))
    lights(shell, half, belt - 0.27, belt - 0.25)
    shell.export(name)


def lights(shell, half, head, tail):
    for station, height, part, end in ((0.0, head, HEAD, 1), (1.0, tail, TAIL, -1)):
        y = shell.y(station) + end * 0.006
        for side in (-1, 1):
            inner, outer = side * half * 0.42, side * half * 0.75
            shell.polygon([(inner, y, height - 0.045), (outer, y, height - 0.035),
                           (outer, y, height + 0.055), (inner, y, height + 0.015)],
                          part, (0, end, 0))
        shell.face_at(y + end * 0.001, -half * 0.36, half * 0.36, height - 0.14, height - 0.061, DARK, end)
        shell.face_at(y + end * 0.0018, -half * 0.15, half * 0.15, height - 0.117, height - 0.072, TRIM, end)


def city_bus():
    shell = Shell(9.6)
    half = 1.21
    tyre = 0.46
    axle = (0.21, 0.78)
    margin = (tyre + 0.044) / shell.length
    rows = [(0.0, 0.91, 0.29), (0.033, 1.0, 0.29)]
    for t in axle:
        rows.extend([(t - margin, 1.0, 0.29), (t - margin * 0.59, 1.0, 0.88),
                     (t + margin * 0.59, 1.0, 0.88), (t + margin, 1.0, 0.29)])
    rows.extend([(0.964, 1.0, 0.29), (1.0, 0.91, 0.29)])
    shell.loft([ring(shell.y(t), half * w, floor, 1.11, 1.24, 0.98)
                for t, w, floor in rows], lambda edge: PAINT)
    for side in (-1, 1):
        x = side * (half - 0.041)
        shell.polygon([(x, shell.y(0.012), 1.22), (x, shell.y(0.988), 1.22),
                       (x * 0.98, shell.y(0.976), 2.49), (x * 0.98, shell.y(0.024), 2.49)],
                      DARK, (side, 0, 0))
        trim_x = side * half * 0.995
        shell.polygon([(trim_x, shell.y(0.04), 1.13), (trim_x, shell.y(0.96), 1.13),
                       (trim_x, shell.y(0.96), 1.205), (trim_x, shell.y(0.04), 1.205)],
                      BAND, (side, 0, 0))
        for t in axle:
            shell.wheel(side, t, half * 0.968, tyre, sides=8)
        for i, (a, b) in enumerate(zip((0.035, 0.16, 0.31, 0.47, 0.64, 0.80),
                                       (0.155, 0.305, 0.465, 0.635, 0.795, 0.965))):
            x = side * (half - 0.015)
            bottom = 0.51 if side > 0 and i in (0, 3) else 1.25
            shell.polygon([(x, shell.y(a), bottom), (x, shell.y(b), bottom),
                           (x * 0.975, shell.y(b), 2.47), (x * 0.975, shell.y(a), 2.47)],
                          GLASS, (side, 0, 0))
    for t, end in ((0.0, 1), (1.0, -1)):
        shell.polygon([(-half * 0.90, shell.y(t), 1.25), (half * 0.90, shell.y(t), 1.25),
                       (half * 0.86, shell.y(t + end * 0.019), 2.48),
                       (-half * 0.86, shell.y(t + end * 0.019), 2.48)], GLASS, (0, end, 0))
        for side in (-1, 1):
            shell.polygon([(side * half * 0.90, shell.y(t), 1.25),
                           (side * (half - 0.015), shell.y(t + end * 0.035), 1.25),
                           (side * (half - 0.015) * 0.975, shell.y(t + end * 0.035), 2.47),
                           (side * half * 0.86, shell.y(t + end * 0.019), 2.48)],
                          PAINT, (side, end, 0))
    shell.loft([ring(shell.y(t), half * w, 2.48, 2.74, 2.90, 0.83)
                for t, w in ((0.017, 0.91), (0.15, 1.0), (0.985, 0.91))], lambda edge: PAINT)
    shell.face_at(shell.y(0.017) + 0.003, -0.69, 0.69, 2.55, 2.67, DARK, 1)
    shell.face_at(shell.y(0.017) + 0.005, -0.46, 0.40, 2.59, 2.625, SIGN, 1)
    lights(shell, half, 0.81, 0.79)
    shell.export("bus")


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for name, parameters in CARS.items():
        passenger_car(name, parameters)
    city_bus()
