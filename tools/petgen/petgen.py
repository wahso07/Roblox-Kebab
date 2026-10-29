"""Erzeugt die eigenen Pets von Build a Kebab Empire als 3D-Modelle.

Jedes Pet ist aus weichen Grundformen (SDF) modelliert und besteht aus
mehreren farbigen Teilen. Benannte Teile werden im Spiel animiert:
  EarL / EarR   Ohren (wackeln)        Tail       Schwanz (wedelt)
  WingL / WingR Fluegel/Flossen (schlagen)   Eyes  Augen (blinzeln)
  Shine         Glanzpunkte der Augen (blinzeln mit)
Ausgabe:
  assets/pets/KebabPets.glb       alle 20 Pets (je ein Knoten mit Teilen)
  assets/pets/pets.json           Farben/Material je Teil (fuer das Spiel)
  src/ReplicatedStorage/KebabPetPalette.luau  dieselben Farben als Luau-Modul
Aufruf:  python3 tools/petgen/petgen.py [pet ...]
"""
import json
import os
import sys
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sdf import sphere, ellipsoid, capsule, cone, rbox, cylinder, torus, union, subtract  # noqa: E402
from meshing import mesh_from_shape, GLB  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

BLACK = (28, 24, 30)
WHITE = (255, 255, 255)
BLUSH = (255, 150, 170)
GOLD = (255, 196, 46)


class Pet:
    def __init__(self, pet_id):
        self.id = pet_id
        self.parts = []  # (name, shape, color, rough, metal, emissive)

    def add(self, name, shape, color, rough=0.55, metal=0.0, emissive=None):
        self.parts.append((name, shape, color, rough, metal, emissive))


# ---------------------------------------------------------------------------
# Bausteine fuer den "Chibi"-Stil: grosser Kopf, kleiner Koerper, grosse Augen
# ---------------------------------------------------------------------------
class Head:
    def __init__(self, c, rx, ry, rz):
        self.c = np.array(c, float)
        self.r = np.array([rx, ry, rz], float)

    def shape(self, **kw):
        return ellipsoid(self.c, *self.r, **kw)

    def surface(self, x, y, out=0.0):
        """Punkt auf der Vorderseite des Kopfes bei (x, y), etwas nach aussen versetzt."""
        u = (x - self.c[0]) / self.r[0]
        v = (y - self.c[1]) / self.r[1]
        w = np.sqrt(max(1e-4, 1 - u * u - v * v))
        z = self.c[2] - self.r[2] * w
        # Normale der Ellipse fuer die Ausrichtung
        n = np.array([u / self.r[0], v / self.r[1], -w / self.r[2]])
        n /= np.linalg.norm(n)
        p = np.array([x, y, z]) + n * out
        return p, n


def yaw_pitch(n):
    """Euler-Winkel (Grad), die die lokale -Z-Achse auf die Normale n drehen."""
    yaw = np.degrees(np.arctan2(-n[0], -n[2]))
    pitch = np.degrees(np.arcsin(np.clip(n[1], -1, 1)))
    return [pitch, yaw, 0]


def face(pet, head, eye_y, spread, eye_size=(0.15, 0.2), color=BLACK, cheeks=BLUSH, mouth=True, shine=True):
    """Grosse glaenzende Augen, Wangen, kleiner Mund auf der Kopf-Vorderseite."""
    eyes, shines, blush = [], [], []
    for side in (-1, 1):
        p, n = head.surface(side * spread, eye_y, out=-0.02)
        rot = yaw_pitch(n)
        eyes.append(ellipsoid(p, eye_size[0], eye_size[1], 0.09, rot=rot))
        if shine:
            sp, _ = head.surface(side * spread + 0.05, eye_y + eye_size[1] * 0.42, out=0.06)
            shines.append(sphere(sp, eye_size[0] * 0.38))
            sp2, _ = head.surface(side * spread - 0.045, eye_y - eye_size[1] * 0.35, out=0.05)
            shines.append(sphere(sp2, eye_size[0] * 0.17))
        if cheeks:
            cp, cn = head.surface(side * (spread + eye_size[0] + 0.12), eye_y - eye_size[1] - 0.1, out=-0.03)
            blush.append(ellipsoid(cp, 0.13, 0.075, 0.05, rot=yaw_pitch(cn)))
    pet.add("Eyes", union(*eyes), color, rough=0.2)
    if shine:
        pet.add("Shine", union(*shines), WHITE, rough=0.1, emissive=(70, 70, 70))
    if cheeks:
        pet.add("Cheeks", union(*blush), cheeks, rough=0.7)
    if mouth:
        mp, mn = head.surface(0, eye_y - eye_size[1] - 0.2, out=-0.01)
        pet.add("Mouth", ellipsoid(mp, 0.09, 0.05, 0.04, rot=yaw_pitch(mn)), (120, 40, 50), rough=0.6)


def quadruped(head_c=(0, 1.95, -0.35), head_r=(0.88, 0.8, 0.78), body_c=(0, 0.95, 0.3), body_r=(0.58, 0.55, 0.68),
              leg_r=0.19, leg_x=0.32, front_z=-0.05, back_z=0.68, k=0.18, extra=()):
    head = Head(head_c, *head_r)
    legs = []
    for side in (-1, 1):
        for z in (front_z, back_z):
            legs.append(capsule((side * leg_x, 0.2, z), (side * leg_x, 0.75, z), leg_r))
    body = union(head.shape(), ellipsoid(body_c, *body_r), *legs, *extra, k=k)
    return head, body


def floppy_ears(pet, head, color, length=0.5):
    for side, name in ((-1, "EarL"), (1, "EarR")):
        c = head.c + np.array([side * head.r[0] * 0.92, head.r[1] * 0.05, head.r[2] * 0.15])
        pet.add(name, ellipsoid(c, 0.17, length, 0.3, rot=[0, 0, side * 18]), color)


def pointy_ears(pet, head, color, inner, size=0.42, spread=0.55, tilt=14):
    for side, name in ((-1, "EarL"), (1, "EarR")):
        base = head.c + np.array([side * spread, head.r[1] * 0.72, 0.05])
        tip = base + np.array([side * size * 0.35, size, 0.02])
        outer = cone(base, tip, size * 0.5, 0.04)
        ear_inner = cone(base + np.array([0, 0.04, -0.12]), tip + np.array([-side * 0.03, -0.08, -0.1]), size * 0.3, 0.02)
        pet.add(name, union(outer), color)
        pet.add(name + "Inner", ear_inner, inner, rough=0.7)


class Flat:
    """Flache Vorderseite (z. B. Pommes-Tuete, Flasche) fuer face()."""

    def __init__(self, z, c=(0, 0, 0), r=(1, 1, 1)):
        self.z = z
        self.c = np.array(c, float)
        self.r = np.array(r, float)

    def surface(self, x, y, out=0.0):
        return np.array([x, y, self.z - out]), np.array([0.0, 0.0, -1.0])


class Cyl:
    """Zylinder-Vorderseite (Flasche, Spiess) fuer face()."""

    def __init__(self, cx, cz, radius):
        self.cx, self.cz, self.R = cx, cz, radius
        self.c = np.array([cx, 0, cz], float)
        self.r = np.array([radius, 1, radius], float)

    def surface(self, x, y, out=0.0):
        dx = np.clip((x - self.cx) / self.R, -0.95, 0.95)
        w = np.sqrt(1 - dx * dx)
        n = np.array([dx, 0.0, -w])
        p = np.array([self.cx + dx * self.R, y, self.cz - w * self.R]) + n * out
        return p, n


def muzzle(pet, head, y, color, w=0.36, h=0.26, d=0.24, nose_color=BLACK, nose=(0.13, 0.09, 0.08)):
    c, n = head.surface(0, y, out=-0.17)
    pet.add("Muzzle", ellipsoid(c, w, h, d, rot=yaw_pitch(n)), color)
    tip = c + n * (d * 0.95) + np.array([0, h * 0.45, 0])
    pet.add("Nose", ellipsoid(tip, *nose), nose_color, rough=0.25)


def chef_hat(pet, c, scale=1.0):
    c = np.array(c, float)
    s = scale
    pet.add("Hat", union(cylinder(c, 0.4 * s, 0.2 * s, r=0.07), sphere(c + [0, 0.3 * s, 0], 0.36 * s),
                         sphere(c + [0.24 * s, 0.24 * s, 0], 0.25 * s), sphere(c + [-0.24 * s, 0.24 * s, 0], 0.25 * s),
                         sphere(c + [0, 0.24 * s, 0.22 * s], 0.25 * s), k=0.1), WHITE, rough=0.8)


def crown(pet, c, radius=0.32, color=GOLD, gem=(230, 40, 70)):
    c = np.array(c, float)
    band = cylinder(c, radius, 0.1, r=0.03)
    spikes = [cone(c + [np.cos(a) * radius * 0.9, 0.05, np.sin(a) * radius * 0.9],
                   c + [np.cos(a) * radius * 0.95, 0.38, np.sin(a) * radius * 0.95], 0.1, 0.02)
              for a in np.linspace(0, 2 * np.pi, 5, endpoint=False) + np.pi / 2]
    balls = [sphere(c + [np.cos(a) * radius * 0.95, 0.4, np.sin(a) * radius * 0.95], 0.05)
             for a in np.linspace(0, 2 * np.pi, 5, endpoint=False) + np.pi / 2]
    pet.add("Crown", union(band, *spikes, *balls, k=0.03), color, rough=0.25, metal=0.9)
    pet.add("Gem", ellipsoid(c + [0, 0.02, -radius - 0.02], 0.08, 0.1, 0.05), gem, rough=0.1, emissive=(60, 10, 20))


def wings(pet, root, span, color, tilt=25, thick=0.07, feather=True, inner=None):
    """Fluegel links/rechts. root = Ansatz rechts (x>0), wird gespiegelt."""
    root = np.array(root, float)
    for side, name in ((-1, "WingL"), (1, "WingR")):
        r = root * [side, 1, 1]
        parts = []
        if feather:
            for i, (dx, dy, ln) in enumerate(((0.0, 0.0, 1.0), (0.05, -0.18, 0.82), (0.1, -0.34, 0.62))):
                c = r + [side * (span * 0.5 * ln + dx), dy + 0.08, 0.05 * i]
                parts.append(ellipsoid(c, span * 0.5 * ln, 0.17, thick, rot=[0, 0, side * tilt]))
        else:  # Fledermaus-/Drachenfluegel
            tip = r + [side * span, span * 0.45, 0.1]
            parts.append(capsule(r, tip, 0.06))
            for k in (0.35, 0.65, 1.0):
                parts.append(ellipsoid(r + (tip - r) * 0.5 + [0, -span * 0.12 * k, 0.05], span * 0.5, span * 0.28 * k, thick,
                                       rot=[0, 0, side * (tilt - 10 * k)]))
        pet.add(name, union(*parts, k=0.06), color)
        if inner is not None:
            pet.add(name + "Inner", ellipsoid(r + [side * span * 0.35, -0.05, -0.04], span * 0.28, 0.12, thick * 0.6, rot=[0, 0, side * tilt]), inner)


# ---------------------------------------------------------------------------
# Die Pets
# ---------------------------------------------------------------------------
def dog():
    p = Pet("dog")
    fur, dark, light = (214, 156, 96), (140, 92, 52), (250, 228, 190)
    head, body = quadruped()
    p.add("Body", body, fur)
    muzzle_c, mn = head.surface(0, 1.68, out=-0.2)
    p.add("Muzzle", union(ellipsoid(muzzle_c, 0.42, 0.3, 0.28, rot=yaw_pitch(mn)), ellipsoid((0, 0.85, -0.12), 0.38, 0.32, 0.3), k=0.0), light)
    p.add("Nose", ellipsoid(muzzle_c + np.array([0, 0.12, -0.26]), 0.15, 0.1, 0.09), BLACK, rough=0.25)
    face(p, head, 2.05, 0.36, mouth=False)
    floppy_ears(p, head, dark)
    p.add("Tail", capsule((0, 1.05, 0.95), (0, 1.55, 1.3), 0.11), dark)
    p.add("Collar", torus((0, 1.3, -0.22), 0.5, 0.075, rot=[-12, 0, 0]), (220, 50, 55), rough=0.4)
    p.add("Tag", cylinder((0, 1.12, -0.73), 0.11, 0.025, r=0.02, rot=[90, 0, 0]), GOLD, rough=0.25, metal=0.8)
    return p


def cat():
    p = Pet("cat")
    fur, stripe, light = (246, 160, 70), (214, 112, 40), (255, 240, 220)
    head, body = quadruped(head_r=(0.9, 0.8, 0.76), body_r=(0.52, 0.52, 0.66), leg_r=0.17)
    p.add("Body", body, fur)
    stripes = [ellipsoid((0, 2.55 - i * 0.02, -0.25 + i * 0.22), 0.12, 0.1, 0.07) for i in range(3)]
    stripes += [torus((0, 0.98, 0.15 + i * 0.28), 0.5, 0.05, rot=[90, 0, 0]) for i in range(3)]
    p.add("Stripes", union(*stripes), stripe)
    mc, mn = head.surface(0, 1.72, out=-0.15)
    p.add("Muzzle", union(ellipsoid(mc + np.array([-0.13, 0, 0]), 0.2, 0.15, 0.15, rot=yaw_pitch(mn)),
                          ellipsoid(mc + np.array([0.13, 0, 0]), 0.2, 0.15, 0.15, rot=yaw_pitch(mn)), k=0.05), light)
    p.add("Nose", ellipsoid(mc + np.array([0, 0.12, -0.13]), 0.09, 0.06, 0.06), BLUSH, rough=0.3)
    face(p, head, 2.02, 0.38, eye_size=(0.15, 0.21), mouth=False)
    pointy_ears(p, head, fur, BLUSH)
    p.add("Tail", union(capsule((0, 1.0, 0.9), (0, 1.5, 1.25), 0.1), capsule((0, 1.5, 1.25), (0, 1.95, 1.05), 0.1), k=0.08), fur)
    p.add("Scarf", union(torus((0, 1.3, -0.22), 0.5, 0.09, rot=[-12, 0, 0]),
                         rbox((0.28, 1.05, -0.62), 0.11, 0.24, 0.05, r=0.04, rot=[10, 0, -12]), k=0.04), (70, 160, 230), rough=0.7)
    return p


def bunny():
    p = Pet("bunny")
    fur, light = (250, 250, 250), (255, 225, 230)
    head, body = quadruped(head_r=(0.86, 0.8, 0.76), body_c=(0, 0.92, 0.3), body_r=(0.6, 0.58, 0.62), leg_r=0.2, back_z=0.6)
    p.add("Body", body, fur, rough=0.75)
    face(p, head, 2.0, 0.36, mouth=False)
    mc, mn = head.surface(0, 1.72, out=-0.16)
    p.add("Muzzle", ellipsoid(mc, 0.3, 0.2, 0.18, rot=yaw_pitch(mn)), light, rough=0.75)
    p.add("Nose", ellipsoid(mc + np.array([0, 0.1, -0.15]), 0.08, 0.06, 0.05), BLUSH, rough=0.3)
    for side, name in ((-1, "EarL"), (1, "EarR")):
        base = head.c + np.array([side * 0.32, head.r[1] * 0.8, 0.1])
        p.add(name, ellipsoid(base + np.array([side * 0.08, 0.55, 0]), 0.17, 0.6, 0.12, rot=[0, 0, -side * 10]), fur, rough=0.75)
        p.add(name + "Inner", ellipsoid(base + np.array([side * 0.08, 0.55, -0.07]), 0.09, 0.45, 0.06, rot=[0, 0, -side * 10]), BLUSH, rough=0.7)
    p.add("Tail", sphere((0, 1.0, 0.98), 0.22), fur, rough=0.9)
    # Kochmuetze und Holzloeffel
    p.add("Hat", union(cylinder((0, 2.78, -0.28), 0.42, 0.22, r=0.08), sphere((0, 3.08, -0.28), 0.38),
                       sphere((0.24, 3.0, -0.28), 0.26), sphere((-0.24, 3.0, -0.28), 0.26), k=0.1), WHITE, rough=0.8)
    p.add("Spoon", union(capsule((0.7, 0.9, -0.6), (0.95, 1.7, -0.55), 0.05), ellipsoid((0.98, 1.82, -0.55), 0.12, 0.18, 0.06, rot=[0, 0, -18])), (196, 140, 80), rough=0.7)
    return p



def fox():
    p = Pet("fox")
    fur, white, dark = (245, 120, 40), (255, 245, 232), (90, 50, 40)
    head, body = quadruped(head_r=(0.86, 0.78, 0.76), body_r=(0.52, 0.5, 0.66), leg_r=0.16)
    p.add("Body", body, fur)
    mc, mn = head.surface(0, 1.7, out=-0.12)
    p.add("Muzzle", union(ellipsoid(mc, 0.36, 0.24, 0.3, rot=yaw_pitch(mn)), ellipsoid((0, 1.0, -0.15), 0.34, 0.3, 0.28)), white)
    p.add("Nose", ellipsoid(mc + np.array([0, 0.08, -0.32]), 0.1, 0.07, 0.07), BLACK, rough=0.25)
    face(p, head, 2.03, 0.37, eye_size=(0.14, 0.19), mouth=False)
    pointy_ears(p, head, fur, dark, size=0.5, spread=0.5)
    socks = [sphere((sx * 0.32, 0.2, z), 0.2) for sx in (-1, 1) for z in (-0.05, 0.68)]
    p.add("Socks", union(*socks), dark)
    tail = union(ellipsoid((0, 1.25, 1.15), 0.3, 0.32, 0.5, rot=[-35, 0, 0]), ellipsoid((0, 1.65, 1.42), 0.26, 0.3, 0.32, rot=[-50, 0, 0]), k=0.1)
    p.add("Tail", tail, fur)
    flame = union(cone((0, 1.8, 1.5), (0, 2.45, 1.55), 0.24, 0.02), cone((0.12, 1.75, 1.45), (0.25, 2.2, 1.5), 0.14, 0.02),
                  cone((-0.12, 1.75, 1.45), (-0.25, 2.2, 1.5), 0.14, 0.02), k=0.06)
    p.add("TailFlame", flame, (255, 200, 60), rough=0.4, emissive=(255, 120, 20))
    return p


def luckycat():
    p = Pet("luckycat")
    gold, white, red = (255, 200, 60), (255, 250, 240), (220, 40, 50)
    head = Head((0, 2.0, -0.15), 0.9, 0.8, 0.78)
    body = union(head.shape(), ellipsoid((0, 0.85, 0.05), 0.72, 0.8, 0.62), sphere((-0.35, 0.18, -0.35), 0.22), sphere((0.35, 0.18, -0.35), 0.22), k=0.15)
    p.add("Body", body, gold, rough=0.25, metal=0.85)
    p.add("Belly", ellipsoid((0, 0.85, -0.45), 0.48, 0.55, 0.22), white, rough=0.5)
    face(p, head, 2.03, 0.36, eye_size=(0.15, 0.08), mouth=True)
    muzzle(p, head, 1.75, white, w=0.3, h=0.18, d=0.16, nose_color=BLUSH, nose=(0.07, 0.05, 0.05))
    pointy_ears(p, head, gold, red, size=0.42, spread=0.52)
    p.add("ArmR", union(capsule((0.62, 1.25, -0.2), (0.78, 2.1, -0.35), 0.18), sphere((0.8, 2.2, -0.38), 0.22), k=0.08), gold, rough=0.25, metal=0.85)
    p.add("ArmL", capsule((-0.55, 1.2, -0.25), (-0.4, 0.95, -0.62), 0.17), gold, rough=0.25, metal=0.85)
    p.add("Coin", cylinder((-0.3, 1.0, -0.78), 0.34, 0.05, r=0.03, rot=[80, 0, 10]), (255, 220, 90), rough=0.2, metal=1.0)
    p.add("Collar", torus((0, 1.42, -0.12), 0.56, 0.08, rot=[-10, 0, 0]), red, rough=0.4)
    p.add("Bell", sphere((0, 1.25, -0.72), 0.14), (255, 220, 90), rough=0.2, metal=1.0)
    p.add("Tail", capsule((0, 0.6, 0.62), (0, 1.25, 0.9), 0.12), gold, rough=0.25, metal=0.85)
    return p


def fries():
    p = Pet("fries")
    red, yellow, white = (225, 45, 45), (255, 205, 70), (255, 255, 255)
    box = subtract(rbox((0, 1.05, 0), 0.72, 0.85, 0.55, r=0.14), rbox((0, 1.95, 0), 0.6, 0.3, 0.43, r=0.08))
    p.add("Body", box, red, rough=0.5)
    p.add("Label", rbox((0, 1.55, 0), 0.735, 0.12, 0.565, r=0.06), (255, 210, 60), rough=0.5)
    sticks = []
    rng = np.random.default_rng(3)
    for i in range(16):
        a = i / 16 * 2 * np.pi
        r = 0.18 + 0.38 * rng.random()
        x, z = np.cos(a) * r, np.sin(a) * r
        h = 2.5 + 0.4 * rng.random()
        sticks.append(rbox((x, h - 0.4, z), 0.085, 0.55, 0.085, r=0.03, rot=[rng.normal(0, 8), rng.normal(0, 30), rng.normal(0, 8)]))
    p.add("Fries", union(*sticks), yellow, rough=0.6)
    front = Flat(-0.55)
    face(p, front, 1.05, 0.27, eye_size=(0.14, 0.18), mouth=True)
    for side, name in ((-1, "ArmL"), (1, "ArmR")):
        p.add(name, capsule((side * 0.72, 1.1, 0), (side * 0.95, 0.75, -0.1), 0.08), red)
    p.add("Feet", union(capsule((-0.25, 0.1, 0), (-0.25, 0.32, 0), 0.12), capsule((0.25, 0.1, 0), (0.25, 0.32, 0), 0.12)), (60, 40, 40))
    return p


def ayran():
    p = Pet("ayran")
    white, blue, cap = (250, 252, 255), (40, 140, 230), (30, 90, 200)
    bottle = union(cylinder((0, 1.15, 0), 0.62, 0.9, r=0.25), cone((0, 1.9, 0), (0, 2.55, 0), 0.55, 0.26), k=0.15)
    p.add("Body", bottle, white, rough=0.3)
    p.add("Label", cylinder((0, 1.05, 0), 0.64, 0.38, r=0.02), blue, rough=0.5)
    p.add("Cap", cylinder((0, 2.68, 0), 0.3, 0.14, r=0.05), cap, rough=0.4)
    front = Cyl(0, 0, 0.64)
    face(p, front, 1.6, 0.24, eye_size=(0.13, 0.17), mouth=True)
    p.add("Drop", ellipsoid((0.48, 2.25, -0.25), 0.09, 0.13, 0.09), (200, 235, 255), rough=0.05)
    for side, name in ((-1, "ArmL"), (1, "ArmR")):
        p.add(name, capsule((side * 0.6, 1.2, 0), (side * 0.85, 0.85, -0.1), 0.08), white)
    return p


def kebab():
    p = Pet("kebab")
    meat, dark, metal = (176, 96, 50), (126, 62, 30), (200, 205, 215)
    meat_cone = union(cone((0, 0.42, 0), (0, 2.3, 0), 0.4, 0.64), sphere((0, 2.25, 0), 0.6), k=0.2)
    p.add("Body", meat_cone, meat, rough=0.7)
    marks = []
    for i in range(7):
        y = 0.62 + i * 0.25
        rad = 0.4 + (y - 0.42) / 1.88 * 0.24 + 0.03
        for a in np.linspace(0, 2 * np.pi, 9, endpoint=False) + i * 0.35:
            p0 = np.array([np.cos(a) * rad, y, np.sin(a) * rad])
            p1 = np.array([np.cos(a + 0.35) * rad, y - 0.08, np.sin(a + 0.35) * rad])
            marks.append(capsule(p0, p1, 0.04))
    p.add("Grill", union(*marks), dark, rough=0.8)
    p.add("Skewer", union(cylinder((0, 1.4, 0), 0.06, 1.5, r=0.02), sphere((0, 2.95, 0), 0.1), cylinder((0, 0.18, 0), 0.38, 0.06, r=0.03)), metal, rough=0.25, metal=0.9)
    front = Cyl(0, 0, 0.6)
    face(p, front, 1.55, 0.23, eye_size=(0.14, 0.18), mouth=True)
    p.add("Lettuce", union(*[ellipsoid((np.cos(a) * 0.36, 2.78, np.sin(a) * 0.36), 0.2, 0.06, 0.13, rot=[0, -np.degrees(a), 20]) for a in np.linspace(0, 2 * np.pi, 7)]), (110, 200, 70), rough=0.6)
    p.add("Tomato", union(*[cylinder((np.cos(a) * 0.2, 2.86, np.sin(a) * 0.2), 0.12, 0.03, r=0.015) for a in np.linspace(0.4, 2 * np.pi + 0.4, 3, endpoint=False)]), (230, 50, 50), rough=0.4)
    return p


def panda():
    p = Pet("panda")
    white, black = (250, 250, 250), (40, 40, 48)
    head, body = quadruped(head_r=(0.9, 0.82, 0.78), body_r=(0.62, 0.6, 0.66), leg_r=0.21)
    p.add("Body", body, white, rough=0.7)
    limbs = [capsule((sx * 0.32, 0.2, z), (sx * 0.32, 0.8, z), 0.215) for sx in (-1, 1) for z in (-0.05, 0.68)]
    p.add("Limbs", union(*limbs, ellipsoid((0, 1.25, 0.25), 0.62, 0.22, 0.62)), black, rough=0.7)
    for side in (-1, 1):
        pc, pn = head.surface(side * 0.36, 2.0, out=-0.04)
        p.add("Patch" + ("L" if side < 0 else "R"), ellipsoid(pc, 0.22, 0.28, 0.08, rot=yaw_pitch(pn) + np.array([0, 0, side * 25])), black, rough=0.7)
    face(p, head, 2.02, 0.37, eye_size=(0.12, 0.15), cheeks=BLUSH, mouth=False)
    muzzle(p, head, 1.7, white, w=0.3, h=0.2, d=0.18, nose=(0.1, 0.07, 0.06))
    for side, name in ((-1, "EarL"), (1, "EarR")):
        p.add(name, sphere(head.c + [side * 0.62, 0.6, 0.05], 0.25), black, rough=0.7)
    chef_hat(p, head.c + [0, 0.85, 0.05], 1.0)
    wok = subtract(sphere((0.85, 1.25, -0.75), 0.42), sphere((0.85, 1.43, -0.75), 0.42))
    p.add("Wok", union(wok, capsule((0.85, 1.2, -0.75), (1.45, 1.1, -0.6), 0.05)), (60, 60, 70), rough=0.35, metal=0.7)
    p.add("WokFlame", union(cone((0.85, 1.18, -0.75), (0.85, 1.7, -0.75), 0.22, 0.02), cone((0.7, 1.15, -0.7), (0.62, 1.55, -0.72), 0.12, 0.02), cone((1.0, 1.15, -0.72), (1.1, 1.5, -0.75), 0.12, 0.02), k=0.04), (255, 150, 40), emissive=(255, 110, 20))
    return p


def octopus():
    p = Pet("octopus")
    purple, light = (175, 90, 220), (225, 180, 250)
    head = Head((0, 2.0, 0), 0.95, 1.0, 0.9)
    tentacles = []
    for i in range(8):
        a = i / 8 * 2 * np.pi
        d = np.array([np.cos(a), 0, np.sin(a)])
        p0 = np.array([0, 1.35, 0]) + d * 0.45
        p1 = np.array([0, 0.85, 0]) + d * 0.85
        p2 = np.array([0, 0.45, 0]) + d * 1.05 + [0, 0.25, 0]
        tentacles += [capsule(p0, p1, 0.17), capsule(p1, p2, 0.12)]
    p.add("Body", union(head.shape(), *tentacles, k=0.18), purple, rough=0.45)
    spots = [sphere(head.c + np.array([np.cos(a) * 0.75, 0.45 + 0.1 * np.sin(3 * a), np.sin(a) * 0.68]), 0.12) for a in np.linspace(0.6, 2.5, 4)]
    p.add("Spots", union(*spots), light, rough=0.45)
    face(p, head, 1.95, 0.36, eye_size=(0.16, 0.21), mouth=True)
    crown(p, head.c + [0, 0.88, 0], radius=0.36)
    return p


def hedgehog():
    p = Pet("hedgehog")
    fur, belly, crystal = (150, 110, 80), (245, 220, 190), (120, 230, 255)
    head = Head((0, 1.35, -0.55), 0.7, 0.62, 0.6)
    body = union(ellipsoid((0, 1.2, 0.15), 0.95, 0.85, 0.95), head.shape(),
                 *[sphere((sx * 0.45, 0.22, z), 0.2) for sx in (-1, 1) for z in (-0.4, 0.55)], k=0.2)
    p.add("Body", body, fur, rough=0.75)
    p.add("Belly", ellipsoid((0, 1.15, -0.65), 0.55, 0.5, 0.35), belly, rough=0.7)
    face(p, head, 1.45, 0.3, eye_size=(0.13, 0.17), mouth=False)
    muzzle(p, head, 1.2, belly, w=0.24, h=0.18, d=0.22, nose=(0.09, 0.07, 0.07))
    spikes = []
    rng = np.random.default_rng(7)
    for i in range(34):
        u = rng.uniform(-0.2, 1.0)
        a = rng.uniform(-1.0, 1.0) * np.pi * 0.62
        d = np.array([np.sin(a), 0.65 + 0.35 * u, 0.25 + 0.8 * np.cos(a) * (0.5 + 0.5 * u)])
        d /= np.linalg.norm(d)
        base = np.array([0, 1.25, 0.2]) + d * 0.78
        spikes.append(cone(base, base + d * 0.55, 0.12, 0.015))
    p.add("Crystals", union(*spikes), crystal, rough=0.1, emissive=(30, 70, 90))
    return p


def penguin():
    p = Pet("penguin")
    black, white, orange = (40, 52, 80), (255, 255, 255), (255, 160, 40)
    head = Head((0, 2.0, -0.05), 0.82, 0.76, 0.75)
    body = union(ellipsoid((0, 1.0, 0.05), 0.82, 0.95, 0.75), head.shape(), k=0.25)
    p.add("Body", body, black, rough=0.45)
    p.add("Belly", union(ellipsoid((0, 0.95, -0.42), 0.62, 0.8, 0.4), ellipsoid((0, 1.9, -0.55), 0.62, 0.55, 0.32), k=0.15), white, rough=0.55)
    face(p, head, 2.05, 0.33, eye_size=(0.13, 0.17), mouth=False)
    bc, bn = head.surface(0, 1.8, out=-0.08)
    p.add("Beak", cone(bc, bc + np.array([0, -0.06, -0.3]), 0.15, 0.03), orange, rough=0.4)
    p.add("Feet", union(ellipsoid((-0.3, 0.08, -0.4), 0.2, 0.08, 0.28), ellipsoid((0.3, 0.08, -0.4), 0.2, 0.08, 0.28)), orange, rough=0.5)
    for side, name in ((-1, "WingL"), (1, "WingR")):
        p.add(name, ellipsoid((side * 0.82, 1.15, 0.05), 0.14, 0.55, 0.3, rot=[0, 0, side * 18]), black, rough=0.45)
    p.add("Scarf", union(torus((0, 1.5, -0.05), 0.68, 0.11), rbox((0.35, 1.2, -0.66), 0.13, 0.3, 0.06, r=0.05, rot=[8, 0, -10]), k=0.05), (230, 50, 60), rough=0.75)
    p.add("Snowflake", union(*[rbox((0, 2.85, -0.05), 0.03, 0.18, 0.03, r=0.015, rot=[0, 0, a]) for a in (0, 60, 120)]), (200, 240, 255), rough=0.1, emissive=(80, 120, 140))
    return p


def owl():
    p = Pet("owl")
    brown, light, purple, star = (150, 105, 70), (240, 215, 175), (110, 70, 200), (255, 220, 80)
    head = Head((0, 1.95, -0.05), 0.85, 0.75, 0.72)
    body = union(ellipsoid((0, 1.05, 0.05), 0.75, 0.85, 0.7), head.shape(), k=0.25)
    p.add("Body", body, brown, rough=0.7)
    p.add("Belly", ellipsoid((0, 1.0, -0.42), 0.5, 0.62, 0.35), light, rough=0.75)
    for side in (-1, 1):
        rc, rn = head.surface(side * 0.36, 2.0, out=-0.06)
        p.add("Ring" + ("L" if side < 0 else "R"), torus(rc, 0.21, 0.05, rot=yaw_pitch(rn) + np.array([90, 0, 0])), (255, 200, 60), rough=0.4)
    face(p, head, 2.0, 0.36, eye_size=(0.15, 0.15), mouth=False, cheeks=None)
    bc, _ = head.surface(0, 1.78, out=-0.05)
    p.add("Beak", cone(bc, bc + np.array([0, -0.18, -0.16]), 0.1, 0.02), (255, 170, 40), rough=0.4)
    wings(p, (0.65, 1.3, 0.1), 0.9, brown, tilt=-35, inner=light)
    hat = union(cone(head.c + [0, 0.55, 0.05], head.c + [0.18, 1.55, 0.25], 0.55, 0.04), torus(head.c + [0, 0.58, 0.05], 0.6, 0.08), k=0.05)
    p.add("Hat", hat, purple, rough=0.6)
    p.add("Stars", union(sphere(head.c + [0.26, 0.95, -0.38], 0.07), sphere(head.c + [-0.2, 0.78, -0.45], 0.06), sphere(head.c + [0.05, 1.22, -0.18], 0.05)), star, emissive=(160, 120, 20))
    p.add("Feet", union(ellipsoid((-0.28, 0.12, -0.35), 0.15, 0.07, 0.2), ellipsoid((0.28, 0.12, -0.35), 0.15, 0.07, 0.2)), (255, 170, 40))
    return p


def unicorn():
    p = Pet("unicorn")
    white, horn, hoof = (255, 255, 255), (255, 215, 90), (200, 170, 230)
    head, body = quadruped(head_c=(0, 2.0, -0.45), head_r=(0.78, 0.74, 0.82), body_r=(0.55, 0.52, 0.75), leg_r=0.17, back_z=0.72)
    p.add("Body", body, white, rough=0.5)
    muzzle(p, head, 1.72, (255, 225, 235), w=0.4, h=0.28, d=0.28, nose_color=(230, 150, 180), nose=(0.08, 0.06, 0.06))
    face(p, head, 2.08, 0.34, eye_size=(0.14, 0.2), mouth=False)
    p.add("Hooves", union(*[cylinder((sx * 0.32, 0.12, z), 0.2, 0.12, r=0.05) for sx in (-1, 1) for z in (-0.05, 0.72)]), hoof, rough=0.3)
    hc = head.c + np.array([0, 0.7, -0.25])
    p.add("Horn", union(cone(hc, hc + [0, 0.75, -0.18], 0.13, 0.02), *[torus(hc + [0, 0.15 + i * 0.17, -0.04 * i], 0.11 - i * 0.025, 0.025, rot=[12, 0, 15]) for i in range(4)]), horn, rough=0.25, metal=0.6)
    colors = [(255, 110, 140), (255, 190, 80), (120, 220, 140), (110, 180, 255), (190, 120, 255)]
    for i, col in enumerate(colors):
        c = head.c + np.array([0.18 * np.sin(i * 1.3), 0.68 - i * 0.2, -0.15 + i * 0.22])
        p.add("Mane%d" % i, ellipsoid(c, 0.27, 0.25, 0.22), col, rough=0.6)
    tail = [ellipsoid((0, 1.15 - i * 0.12, 1.15 + i * 0.1), 0.18, 0.22, 0.16) for i in range(3)]
    p.add("Tail", union(*tail, k=0.08), (190, 120, 255), rough=0.6)
    pointy_ears(p, head, white, (255, 190, 210), size=0.35, spread=0.42)
    return p


def whale():
    p = Pet("whale")
    blue, belly = (70, 130, 230), (225, 240, 255)
    head = Head((0, 1.55, -0.45), 1.0, 0.85, 0.95)
    body = union(head.shape(), ellipsoid((0, 1.45, 0.45), 0.85, 0.72, 0.95), ellipsoid((0, 1.55, 1.25), 0.4, 0.35, 0.55), k=0.3)
    p.add("Body", body, blue, rough=0.4)
    p.add("Belly", ellipsoid((0, 1.0, -0.35), 0.75, 0.42, 0.9), belly, rough=0.5)
    face(p, head, 1.55, 0.45, eye_size=(0.14, 0.18), mouth=True)
    tail = union(capsule((0, 1.6, 1.4), (0, 1.75, 1.75), 0.15), ellipsoid((-0.4, 1.85, 1.9), 0.42, 0.08, 0.22, rot=[0, 25, 10]), ellipsoid((0.4, 1.85, 1.9), 0.42, 0.08, 0.22, rot=[0, -25, -10]), k=0.08)
    p.add("Tail", tail, blue, rough=0.4)
    for side, name in ((-1, "WingL"), (1, "WingR")):
        p.add(name, ellipsoid((side * 0.95, 1.1, -0.1), 0.45, 0.08, 0.25, rot=[0, side * 20, side * -25]), blue, rough=0.4)
    stars = [(0.3, 2.4, 0.1), (-0.35, 2.3, 0.4), (0.0, 2.45, 0.7)]
    p.add("Stars", union(*[sphere(s_, 0.07) for s_ in stars], *[rbox(s_, 0.02, 0.14, 0.02, r=0.01) for s_ in stars], *[rbox(s_, 0.14, 0.02, 0.02, r=0.01) for s_ in stars]), (255, 240, 150), emissive=(200, 180, 60))
    return p


def turtle():
    p = Pet("turtle")
    skin, shell, lava = (120, 200, 90), (70, 50, 50), (255, 110, 30)
    head = Head((0, 1.25, -1.05), 0.6, 0.55, 0.55)
    legs = [capsule((sx * 0.62, 0.25, z), (sx * 0.62, 0.55, z), 0.2) for sx in (-1, 1) for z in (-0.4, 0.5)]
    p.add("Body", union(head.shape(), capsule((0, 0.85, -0.6), (0, 0.95, -0.9), 0.3), *legs, ellipsoid((0, 0.62, 0.05), 0.85, 0.3, 0.95), k=0.15), skin, rough=0.55)
    shell_shape = subtract(ellipsoid((0, 0.85, 0.05), 1.0, 0.85, 1.05), rbox((0, 0.2, 0.05), 1.2, 0.45, 1.2, r=0.0))
    p.add("Shell", shell_shape, shell, rough=0.85)
    cracks = []
    sc, sr = np.array([0, 0.85, 0.05]), np.array([1.0, 0.85, 1.05])
    def on_shell(theta, phi):
        return sc + sr * 1.01 * np.array([np.sin(theta) * np.cos(phi), np.cos(theta), np.sin(theta) * np.sin(phi)])
    for a in np.linspace(0, 2 * np.pi, 6, endpoint=False):
        pts = [on_shell(t, a) for t in np.linspace(0.38, 1.25, 5)]
        cracks += [capsule(pts[i], pts[i + 1], 0.05) for i in range(4)]
    ring = [on_shell(0.38, a) for a in np.linspace(0, 2 * np.pi, 13)]
    cracks += [capsule(ring[i], ring[i + 1], 0.05) for i in range(12)]
    p.add("Lava", union(*cracks), lava, rough=0.3, emissive=(255, 90, 10))
    face(p, head, 1.35, 0.25, eye_size=(0.12, 0.16), mouth=True)
    p.add("Tail", cone((0, 0.55, 0.95), (0, 0.5, 1.35), 0.12, 0.03), skin)
    return p


def robodog():
    p = Pet("robodog")
    chrome, dark, neon = (200, 210, 225), (60, 66, 80), (60, 255, 230)
    head = Head((0, 1.95, -0.35), 0.82, 0.72, 0.76)
    legs = [cylinder((sx * 0.33, 0.45, z), 0.17, 0.32, r=0.06) for sx in (-1, 1) for z in (-0.05, 0.7)]
    body = union(rbox((0, 2.0, -0.38), 0.8, 0.7, 0.72, r=0.3), rbox((0, 1.05, 0.32), 0.55, 0.42, 0.7, r=0.25), *legs, k=0.08)
    p.add("Body", body, chrome, rough=0.2, metal=0.9)
    p.add("Joints", union(*[sphere((sx * 0.33, 0.78, z), 0.17) for sx in (-1, 1) for z in (-0.05, 0.7)], *[sphere((sx * 0.33, 0.12, z), 0.18) for sx in (-1, 1) for z in (-0.05, 0.7)]), dark, rough=0.4, metal=0.5)
    p.add("Visor", rbox((0, 2.05, -1.08), 0.62, 0.17, 0.05, r=0.05), (20, 30, 40), rough=0.1)
    p.add("Eyes", union(ellipsoid((-0.25, 2.05, -1.14), 0.12, 0.07, 0.03), ellipsoid((0.25, 2.05, -1.14), 0.12, 0.07, 0.03)), neon, rough=0.1, emissive=(40, 220, 200))
    p.add("Snout", rbox((0, 1.62, -1.08), 0.3, 0.17, 0.12, r=0.08), dark, rough=0.4, metal=0.5)
    for side, name in ((-1, "EarL"), (1, "EarR")):
        p.add(name, rbox((side * 0.62, 2.68, -0.3), 0.08, 0.3, 0.2, r=0.06, rot=[0, 0, side * -15]), dark, rough=0.4, metal=0.5)
    p.add("Antenna", union(cylinder((0.3, 2.95, -0.2), 0.03, 0.3, r=0.01)), dark, metal=0.7)
    p.add("AntennaTip", sphere((0.3, 3.3, -0.2), 0.09), (255, 60, 60), emissive=(220, 30, 30))
    p.add("Tail", cylinder((0, 1.45, 1.1), 0.06, 0.32, r=0.03, rot=[-40, 0, 0]), chrome, rough=0.2, metal=0.9)
    p.add("Lights", union(rbox((0, 1.15, -0.4), 0.42, 0.04, 0.02, r=0.015), rbox((0.57, 1.05, 0.32), 0.02, 0.04, 0.4, r=0.015), rbox((-0.57, 1.05, 0.32), 0.02, 0.04, 0.4, r=0.015)), neon, emissive=(40, 220, 200))
    return p


def phoenix():
    p = Pet("phoenix")
    red, orange, yellow = (235, 70, 40), (255, 150, 40), (255, 225, 90)
    head = Head((0, 2.05, -0.2), 0.72, 0.68, 0.66)
    body = union(ellipsoid((0, 1.25, 0.15), 0.62, 0.72, 0.7), head.shape(), k=0.25)
    p.add("Body", body, red, rough=0.5)
    p.add("Belly", ellipsoid((0, 1.2, -0.3), 0.42, 0.55, 0.3), orange, rough=0.5)
    face(p, head, 2.08, 0.3, eye_size=(0.12, 0.16), mouth=False, cheeks=(255, 190, 120))
    bc, _ = head.surface(0, 1.88, out=-0.06)
    p.add("Beak", cone(bc, bc + np.array([0, -0.15, -0.25]), 0.12, 0.02), yellow, rough=0.35)
    crest = [cone(head.c + [0, 0.55, 0.0], head.c + [dx, 1.15 + dy, 0.3 + dz], 0.12, 0.02) for dx, dy, dz in ((0, 0.1, 0), (0.2, -0.05, 0.1), (-0.2, -0.05, 0.1))]
    p.add("Crest", union(*crest, k=0.05), yellow, emissive=(255, 160, 40))
    wings(p, (0.5, 1.45, 0.2), 1.1, orange, tilt=-30, inner=yellow)
    feathers = [cone((0, 1.0, 0.7), (dx, 0.55 + dy, 1.55), 0.16, 0.03) for dx, dy in ((0, 0.0), (0.35, 0.15), (-0.35, 0.15))]
    p.add("Tail", union(*feathers, k=0.05), red, rough=0.5)
    p.add("TailFlame", union(*[sphere((dx, 0.55 + dy, 1.6), 0.1) for dx, dy in ((0, 0.0), (0.37, 0.15), (-0.37, 0.15))]), yellow, emissive=(255, 180, 40))
    return p


def dragon():
    p = Pet("dragon")
    gold, belly, horn = (255, 190, 50), (255, 235, 170), (240, 240, 230)
    head = Head((0, 2.05, -0.35), 0.8, 0.72, 0.75)
    body = union(head.shape(), ellipsoid((0, 1.25, 0.35), 0.62, 0.68, 0.75),
                 *[capsule((sx * 0.33, 0.25, z), (sx * 0.33, 0.85, z), 0.17) for sx in (-1, 1) for z in (0.05, 0.75)], k=0.2)
    p.add("Body", body, gold, rough=0.3, metal=0.6)
    p.add("Belly", ellipsoid((0, 1.2, -0.15), 0.45, 0.55, 0.3), belly, rough=0.5)
    muzzle(p, head, 1.75, belly, w=0.38, h=0.24, d=0.3, nose_color=(150, 90, 30), nose=(0.06, 0.04, 0.04))
    face(p, head, 2.12, 0.34, eye_size=(0.14, 0.19), mouth=False, color=(30, 30, 40))
    hc = head.c
    p.add("Horns", union(cone(hc + [0.35, 0.55, 0.15], hc + [0.55, 1.05, 0.45], 0.1, 0.02), cone(hc + [-0.35, 0.55, 0.15], hc + [-0.55, 1.05, 0.45], 0.1, 0.02)), horn, rough=0.4)
    p.add("Spikes", union(*[cone((0, 1.9 - i * 0.28, 0.25 + i * 0.32), (0, 2.2 - i * 0.3, 0.42 + i * 0.32), 0.1, 0.02) for i in range(4)]), (230, 90, 40), rough=0.4)
    wings(p, (0.45, 1.6, 0.4), 1.15, (230, 90, 40), tilt=20, feather=False)
    p.add("Tail", union(capsule((0, 0.85, 1.0), (0, 0.6, 1.5), 0.15), cone((0, 0.6, 1.5), (0, 0.75, 1.95), 0.12, 0.02), k=0.05), gold, rough=0.3, metal=0.6)
    p.add("SpitStick", cylinder((0.62, 1.3, -0.72), 0.03, 0.42, r=0.01), (220, 220, 230), rough=0.2, metal=0.9)
    p.add("Spit", cone((0.62, 1.05, -0.72), (0.62, 1.55, -0.72), 0.1, 0.17), (176, 96, 50), rough=0.7)
    return p


def lion():
    p = Pet("lion")
    fur, mane, light, red = (240, 185, 80), (230, 120, 40), (255, 235, 190), (210, 40, 60)
    head, body = quadruped(head_r=(0.8, 0.74, 0.72), body_r=(0.56, 0.54, 0.7), leg_r=0.19)
    p.add("Body", body, fur, rough=0.6)
    rays = []
    for a in np.linspace(0, 2 * np.pi, 14, endpoint=False):
        d = np.array([np.cos(a), np.sin(a), 0.0])
        base = head.c + np.array([0, 0, 0.15]) + d * 0.65
        rays.append(cone(base, base + d * 0.55 + [0, 0, 0.1], 0.26, 0.05))
    p.add("Mane", union(ellipsoid(head.c + [0, 0, 0.25], 0.95, 0.92, 0.5), *rays, k=0.08), mane, rough=0.7)
    muzzle(p, head, 1.72, light, w=0.36, h=0.25, d=0.24, nose_color=(120, 60, 50))
    face(p, head, 2.05, 0.33, eye_size=(0.14, 0.19), mouth=False)
    crown(p, head.c + [0, 0.75, 0.05], radius=0.3)
    p.add("Cape", subtract(ellipsoid((0, 1.25, 0.55), 0.68, 0.55, 0.62), ellipsoid((0, 1.1, 0.42), 0.6, 0.52, 0.62)), red, rough=0.6)
    p.add("Tail", union(capsule((0, 1.1, 0.95), (0, 1.45, 1.35), 0.09), sphere((0, 1.5, 1.42), 0.17)), fur, rough=0.6)
    p.add("TailTip", sphere((0, 1.55, 1.45), 0.18), mane, rough=0.7)
    return p


PETS = {f.__name__: f for f in (dog, cat, bunny, fox, luckycat, fries, ayran, kebab, panda, octopus,
                                hedgehog, penguin, owl, unicorn, whale, turtle, robodog, phoenix, dragon, lion)}


def build(names=None, out_dir=None, voxel=0.035):
    out_dir = out_dir or os.path.join(ROOT, "assets", "pets")
    os.makedirs(out_dir, exist_ok=True)
    glb = GLB()
    meta = {}
    names = names or list(PETS)
    for index, name in enumerate(names):
        pet = PETS[name]()
        children = []
        meta[name] = {}
        for part_name, shape, color, rough, metal, emissive in pet.parts:
            small = np.max(shape.bb[1] - shape.bb[0]) < 0.6
            mesh = mesh_from_shape(shape, voxel * (0.5 if small else 1.0), max_tris=4500 if not small else 1500)
            if mesh is None:
                print("  leer:", name, part_name)
                continue
            verts, normals, faces = mesh
            mat = glb.material(part_name, color, rough, metal, emissive)
            mi = glb.add_mesh(name + "_" + part_name, verts, normals, faces, mat)
            children.append(glb.node(part_name, mesh=mi))
            meta[name][part_name] = {"color": list(color), "rough": rough, "metal": metal, "neon": emissive is not None, "tris": int(len(faces))}
        # Pets nebeneinander (beim Import in Studio ueberlappen sie nicht)
        glb.scene_roots.append(glb.node(name, children=children, translation=[index * 5.0, 0, 0]))
        print(name, sum(m["tris"] for m in meta[name].values()), "Dreiecke,", len(children), "Teile")
    path = os.path.join(out_dir, "KebabPets.glb")
    glb.write(path)
    with open(os.path.join(out_dir, "pets.json"), "w") as fh:
        json.dump(meta, fh, indent=1)
    print("geschrieben:", path, os.path.getsize(path) // 1024, "KB")
    if set(names) == set(PETS):
        write_palette(meta)
    return meta


def write_palette(meta):
    """Luau-Modul mit Farbe/Material je Teil (die Datei wird erzeugt, nicht von Hand bearbeiten)."""
    lines = [
        "--[[",
        "\tKebabPetPalette  (ModuleScript)",
        "\tOrt: ReplicatedStorage > KebabPetPalette",
        "",
        "\tAUTOMATISCH ERZEUGT von tools/petgen/petgen.py – nicht von Hand aendern.",
        "\tFarben und Materialien der eigenen 3D-Pets (assets/pets/KebabPets.glb).",
        "\tNach dem Import in Studio faerbt KebabPetModels jedes Teil danach ein,",
        "\tunabhaengig davon, wie der Importer die Materialien uebernommen hat.",
        "\tmaterial: \"Smooth\" | \"Metal\" (glaenzend) | \"Neon\" (leuchtend)",
        "]]",
        "",
        "local P = {}",
    ]
    for pet_id, parts in meta.items():
        lines.append("P.%s = {" % pet_id)
        for part, info in parts.items():
            r, g, b = info["color"]
            material = "Neon" if info["neon"] else ("Metal" if info["metal"] >= 0.5 else "Smooth")
            lines.append('\t%s = { color = Color3.fromRGB(%d, %d, %d), material = "%s" },' % (part, r, g, b, material))
        lines.append("}")
    lines.append("return P")
    out = os.path.join(ROOT, "src", "ReplicatedStorage", "KebabPetPalette.luau")
    with open(out, "w") as fh:
        fh.write("\n".join(lines) + "\n")
    print("geschrieben:", out)


if __name__ == "__main__":
    build(sys.argv[1:] or None)
