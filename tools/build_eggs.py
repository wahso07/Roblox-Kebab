#!/usr/bin/env python3
"""Erzeugt die 3D-Modelle der fuenf Eier als Roblox-Modelldateien (.rbxmx) – ohne Scripts.
Aufruf (im Repository-Ordner):  python3 tools/build_eggs.py
Ergebnis in build/eier/: eine Datei pro Ei und KebabEier.rbxmx mit allen fuenf nebeneinander.
In Studio: Rechtsklick auf Workspace > "Aus Datei einfuegen..." (oder Datei ins Fenster ziehen).

Die Eiform besteht aus zwei Ellipsoiden (Part + SpecialMesh "Sphere"): unten eine Kugel,
oben ein hoeheres, schmaleres Ellipsoid. Die Naht verdeckt bei jedem Ei ein Zierband."""
import json, math, os, random, sys
from xml.sax.saxutils import escape

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "build", "eier")

# Roblox-Enum-Werte
MATERIAL = {"Plastic": 256, "SmoothPlastic": 272, "Neon": 288, "Wood": 512, "Marble": 784,
            "Slate": 800, "Concrete": 816, "Granite": 832, "Foil": 1072, "Metal": 1088,
            "Fabric": 1312, "Glass": 1568}
SHAPE = {"Ball": 0, "Block": 1, "Cylinder": 2}

# Eiform: Kugel A (unten) und Ellipsoid B (oben), Ei steht auf einem Sockel der Hoehe 1
SOCKEL_H = 1.0
A_R = 2.5
A_C = SOCKEL_H - 0.05 + A_R          # Mitte Kugel A
B_RX, B_RY = 2.2, 3.2
B_C = A_C + 0.7                      # Mitte Ellipsoid B
EI_UNTEN, EI_OBEN = A_C - A_R, B_C + B_RY
NAHT_Y = A_C + 1.25                  # dort schneiden sich A und B

IDENT = (1, 0, 0, 0, 1, 0, 0, 0, 1)
SENKRECHT = (0, -1, 0, 1, 0, 0, 0, 0, 1)   # Zylinderachse (X) zeigt nach oben

# ---------------------------------------------------------------- Vektoren

def add(a, b): return (a[0] + b[0], a[1] + b[1], a[2] + b[2])
def sub(a, b): return (a[0] - b[0], a[1] - b[1], a[2] - b[2])
def mul(a, s): return (a[0] * s, a[1] * s, a[2] * s)
def dot(a, b): return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
def cross(a, b): return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])
def norm(a):
    l = math.sqrt(dot(a, a))
    return mul(a, 1 / l)

def rot_from(up, forward=None):
    """Rotation (Zeilen R00..R22) mit lokaler Y-Achse = up; lokale Z-Achse moeglichst = forward."""
    up = norm(up)
    if forward is None:
        forward = (0, 1, 0) if abs(up[1]) < 0.95 else (1, 0, 0)
    fwd = norm(sub(forward, mul(up, dot(forward, up))))
    right = norm(cross(up, fwd))
    back = cross(right, up)
    return (right[0], up[0], back[0], right[1], up[1], back[1], right[2], up[2], back[2])

# ---------------------------------------------------------------- Eioberflaeche

def radius(y):
    ra = A_R * math.sqrt(max(0, 1 - ((y - A_C) / A_R) ** 2))
    rb = B_RX * math.sqrt(max(0, 1 - ((y - B_C) / B_RY) ** 2))
    return max(ra, rb)

def surface(y, theta):
    """Punkt und Normale auf der Eioberflaeche bei Hoehe y und Winkel theta."""
    ra = A_R * math.sqrt(max(0, 1 - ((y - A_C) / A_R) ** 2))
    rb = B_RX * math.sqrt(max(0, 1 - ((y - B_C) / B_RY) ** 2))
    c, s = math.cos(theta), math.sin(theta)
    if ra >= rb:
        p = (ra * c, y, ra * s)
        n = norm((p[0], y - A_C, p[2]))
    else:
        p = (rb * c, y, rb * s)
        n = norm((p[0] / B_RX ** 2, (y - B_C) / B_RY ** 2, p[2] / B_RX ** 2))
    return p, n

# ---------------------------------------------------------------- Bausteine

class Egg:
    def __init__(self, name, title, seed):
        self.name, self.title = name, title
        self.parts = []
        self.rng = random.Random(seed)

    def part(self, name, size, pos, color, material="SmoothPlastic", rot=IDENT, shape="Block",
             ellipsoid=False, transparency=0.0, reflectance=0.0, collide=False, extras=None):
        p = dict(name=name, size=size, pos=pos, rot=rot, color=color, material=material, shape=shape,
                 ellipsoid=ellipsoid, transparency=transparency, reflectance=reflectance,
                 collide=collide, extras=extras or [])
        self.parts.append(p)
        return p

    def shell(self, color, material="SmoothPlastic", reflectance=0.0):
        self.part("Ei", (2 * A_R, 2 * A_R, 2 * A_R), (0, A_C, 0), color, material,
                  ellipsoid=True, reflectance=reflectance, collide=True)
        self.part("EiOben", (2 * B_RX, 2 * B_RY, 2 * B_RX), (0, B_C, 0), color, material,
                  ellipsoid=True, reflectance=reflectance, collide=True)

    def band(self, name, y, height, color, material="SmoothPlastic", over=0.08, reflectance=0.0):
        d = 2 * (max(radius(y - height / 2), radius(y + height / 2)) + over)
        return self.part(name, (height, d, d), (0, y, 0), color, material, SENKRECHT, "Cylinder",
                         reflectance=reflectance)

    def patch(self, name, y, theta, w, l, thick, color, material="SmoothPlastic", forward=None,
              lift=0.0, ellipsoid=True):
        p, n = surface(y, theta)
        return self.part(name, (w, thick, l), add(p, mul(n, lift)), color, material,
                         rot_from(n, forward), ellipsoid=ellipsoid)

    def sockel(self, color, material, rand=None, rand_material=None):
        self.part("Sockel", (SOCKEL_H, 7, 7), (0, SOCKEL_H / 2, 0), color, material, SENKRECHT,
                  "Cylinder", collide=True)
        if rand:
            self.part("SockelRand", (0.3, 7.4, 7.4), (0, SOCKEL_H - 0.12, 0), rand,
                      rand_material or material, SENKRECHT, "Cylinder")

    def get(self, name):
        return next(p for p in self.parts if p["name"] == name)

    def label(self, color):
        """Namensschild ueber dem Ei (BillboardGui am oberen Ellipsoid)."""
        top = self.get("EiOben")
        top["extras"].append(("label", self.title, color))

# ---------------------------------------------------------------- Die fuenf Eier

def ei_fladenbrot():
    e = Egg("Ei1_Fladenbrot", "Fladenbrot-Ei", 1)
    e.sockel((150, 100, 60), "Wood", (120, 78, 45), "Wood")
    e.shell((226, 186, 122))
    e.band("Band", NAHT_Y, 0.35, (160, 104, 52))
    # geroestete Stellen
    for i in range(16):
        y = e.rng.uniform(EI_UNTEN + 0.8, EI_OBEN - 0.9)
        th = e.rng.uniform(0, 2 * math.pi)
        s = e.rng.uniform(0.6, 1.2)
        e.patch("Roestfleck", y, th, s, s * e.rng.uniform(0.7, 1.3), 0.12, (176, 116, 60))
    # Sesam
    for i in range(36):
        y = e.rng.uniform(NAHT_Y + 0.3, EI_OBEN - 0.35)
        th = e.rng.uniform(0, 2 * math.pi)
        e.patch("Sesam", y, th, 0.17, 0.3, 0.14, (246, 236, 206), forward=(math.cos(th * 3), 1, 0))
    e.label((255, 240, 210))
    return e

def ei_gewuerz():
    e = Egg("Ei2_Gewuerz", "Gewürz-Ei", 2)
    e.sockel((178, 92, 52), "Concrete", (120, 50, 30), "Concrete")
    e.shell((205, 48, 32))
    e.band("BandCurry", NAHT_Y, 0.45, (150, 30, 22))
    e.band("BandKraeuter", A_C - 0.9, 0.3, (84, 150, 52))
    # Zickzack aus Curry-Rauten unter dem Band
    for i in range(12):
        th = i / 12 * 2 * math.pi
        e.patch("Raute", NAHT_Y - 0.75, th, 0.5, 0.5, 0.1, (240, 180, 50), ellipsoid=False,
                forward=(math.cos(th + math.pi / 4), 0.0, math.sin(th + math.pi / 4)))
    # Chiliflocken und Pfeffer
    for i in range(46):
        y = e.rng.uniform(EI_UNTEN + 0.6, EI_OBEN - 0.6)
        if abs(y - NAHT_Y) < 0.5 or abs(y - (A_C - 0.9)) < 0.35:
            continue
        th = e.rng.uniform(0, 2 * math.pi)
        col = e.rng.choice([(120, 18, 14), (40, 30, 28), (250, 120, 40)])
        s = e.rng.uniform(0.18, 0.34)
        e.patch("Flocke", y, th, s, s * 1.4, 0.1, col, ellipsoid=False,
                forward=(e.rng.uniform(-1, 1), 1, e.rng.uniform(-1, 1)))
    # Oberteil in Curry-Gelb, oben ein Haeufchen Pfefferkoerner
    e.get("EiOben")["color"] = (236, 150, 36)
    for i in range(9):
        th = e.rng.uniform(0, 2 * math.pi)
        y = EI_OBEN - e.rng.uniform(0.05, 0.4)
        e.patch("Pfefferkorn", y, th, 0.34, 0.34, 0.34, (52, 36, 30), lift=0.08)
    em = ("particles", dict(colors=[(255, 120, 40), (200, 40, 20)], size=0.18, rate=6,
                            lifetime=(1.5, 2.5), speed=(1, 2), light=0.3))
    e.get("Ei")["extras"].append(em)
    e.label((255, 220, 120))
    return e

def ei_grill():
    e = Egg("Ei3_Grill", "Grill-Ei", 3)
    e.sockel((46, 46, 50), "Metal", (90, 90, 96), "Metal")
    e.shell((48, 44, 42), "Slate")
    e.band("Grillrost", NAHT_Y, 0.4, (95, 95, 100), "Metal", reflectance=0.15)
    for k, y in enumerate([A_C - 1.3, A_C - 0.2, NAHT_Y + 1.0, NAHT_Y + 2.0]):
        e.band("Glutstreifen", y, 0.16, (255, 120, 30), "Neon", over=0.03)
    # Grillstaebe senkrecht ueber das Ei
    for i in range(8):
        th = i / 8 * 2 * math.pi
        for y in [A_C - 0.75, NAHT_Y + 0.5, NAHT_Y + 1.5]:
            e.patch("Rostbalken", y, th, 0.22, 0.75, 0.16, (70, 70, 74), "Metal", ellipsoid=False,
                    forward=(0, 1, 0))
    # gluehende Kohlen auf dem Sockel
    for i in range(18):
        th = i / 18 * 2 * math.pi + e.rng.uniform(-0.1, 0.1)
        r = e.rng.uniform(2.6, 3.2)
        s = e.rng.uniform(0.5, 0.8)
        col = e.rng.choice([(255, 90, 20), (230, 50, 15), (60, 40, 35)])
        e.part("Kohle", (s, s * 0.7, s), (r * math.cos(th), SOCKEL_H + 0.2, r * math.sin(th)), col,
               "Neon" if col[2] < 30 else "Slate", ellipsoid=True)
    shell = e.get("Ei")
    shell["extras"] += [("light", (255, 140, 60), 2, 14),
                        ("particles", dict(colors=[(90, 90, 90), (40, 40, 40)], size=0.9, rate=5,
                                           lifetime=(2, 3), speed=(1.5, 2.5), light=0, fade=True))]
    e.get("Sockel")["extras"].append(("fire", (255, 130, 40), (255, 60, 10), 3, 5))
    e.label((255, 170, 90))
    return e

def ei_lava():
    e = Egg("Ei4_Lava", "Lava-Ei", 4)
    e.sockel((40, 34, 34), "Slate", (255, 80, 10), "Neon")
    e.shell((32, 26, 30), "Slate")
    e.band("Glutband", NAHT_Y, 0.28, (255, 90, 20), "Neon", over=0.04)
    # verzweigte Lava-Risse als Wege ueber die Oberflaeche
    def riss(y, th, schritte, breite):
        dy, dth = e.rng.uniform(0.25, 0.45), e.rng.uniform(-0.25, 0.25)
        for i in range(schritte):
            y2 = y + dy
            th2 = th + dth / max(radius(y), 0.6) * 1.6
            if not (EI_UNTEN + 0.4 < y2 < EI_OBEN - 0.3):
                break
            p1, _ = surface(y, th)
            p2, n = surface(y2, th2)
            mid = mul(add(p1, p2), 0.5)
            length = math.sqrt(dot(sub(p2, p1), sub(p2, p1))) + 0.08
            col = (255, 110, 20) if e.rng.random() < 0.7 else (255, 200, 60)
            e.part("Riss", (breite, 0.16, length), mid, col, "Neon", rot_from(n, sub(p2, p1)))
            if breite > 0.12 and e.rng.random() < 0.3:
                riss(y2, th2, schritte - i - 1, breite * 0.7)
            y, th = y2, th2
            dy += e.rng.uniform(-0.15, 0.15)
            dy = max(-0.45, min(0.5, dy))
            dth += e.rng.uniform(-0.35, 0.35)
    for i in range(7):
        riss(e.rng.uniform(EI_UNTEN + 0.6, A_C), i / 7 * 2 * math.pi, 12, 0.22)
    # Lavapfuetze auf dem Sockel
    e.part("Lavasee", (0.12, 6.0, 6.0), (0, SOCKEL_H + 0.02, 0), (255, 70, 10), "Neon", SENKRECHT,
           "Cylinder")
    shell = e.get("Ei")
    shell["extras"] += [("light", (255, 90, 30), 3, 18),
                        ("particles", dict(colors=[(255, 200, 60), (255, 60, 10)], size=0.22, rate=18,
                                           lifetime=(1, 2), speed=(2, 4), light=1))]
    e.get("Sockel")["extras"].append(("fire", (255, 90, 20), (180, 20, 0), 6, 8))
    e.label((255, 120, 50))
    return e

def ei_gold():
    e = Egg("Ei5_GoldenesDoener", "Goldenes Döner-Ei", 5)
    gold = (255, 196, 52)
    e.sockel((236, 232, 224), "Marble", gold, "Foil")
    e.part("Goldring", (0.18, 7.8, 7.8), (0, 0.5, 0), (255, 210, 80), "Neon", SENKRECHT, "Cylinder")
    e.shell(gold, "Foil", reflectance=0.25)
    e.band("Samtband", NAHT_Y, 0.55, (165, 18, 32), "Fabric", over=0.1)
    e.band("Goldkante", NAHT_Y + 0.33, 0.1, gold, "Foil", over=0.13, reflectance=0.3)
    e.band("Goldkante", NAHT_Y - 0.33, 0.1, gold, "Foil", over=0.13, reflectance=0.3)
    e.band("Zierband", A_C - 1.1, 0.18, (255, 230, 140), "Foil", over=0.06, reflectance=0.3)
    # Edelsteine im Samtband
    farben = [(40, 210, 255), (180, 60, 255), (60, 230, 110), (255, 60, 90)]
    for i in range(8):
        th = i / 8 * 2 * math.pi
        e.patch("Edelstein", NAHT_Y, th, 0.42, 0.42, 0.42, farben[i % 4], "Glass", lift=0.18,
                ellipsoid=False, forward=(0, 1, 0))["rot"] = rot_from(surface(NAHT_Y, th)[1],
                                                                    (math.cos(th + 1), 1, 0))
    # Rautenmuster aus kleinen Goldnieten
    for ring, y in enumerate([A_C - 0.4, NAHT_Y + 1.1, NAHT_Y + 2.0]):
        n = 14 if ring < 2 else 10
        for i in range(n):
            th = (i + 0.5 * ring) / n * 2 * math.pi
            e.patch("Niete", y, th, 0.24, 0.24, 0.2, (255, 236, 160), "Foil")
    # Krone
    ky = EI_OBEN - 0.45
    kr = radius(ky) + 0.12
    e.part("Kronenreif", (0.5, 2 * kr, 2 * kr), (0, ky, 0), gold, "Foil", SENKRECHT, "Cylinder",
           reflectance=0.3)
    for i in range(6):
        th = i / 6 * 2 * math.pi
        x, z = kr * math.cos(th), kr * math.sin(th)
        e.part("Zacke", (0.3, 0.75, 0.3), (x * 0.92, ky + 0.55, z * 0.92), gold, "Foil",
               rot_from((-x * 0.25, 1, -z * 0.25)), reflectance=0.3)
        e.part("Perle", (0.3, 0.3, 0.3), (x * 0.86, ky + 0.98, z * 0.86), (250, 250, 255),
               "SmoothPlastic", shape="Ball")
    e.part("Kronjuwel", (0.7, 0.7, 0.7), (0, EI_OBEN + 0.22, 0), (220, 20, 40), "Glass",
           shape="Ball", reflectance=0.2)
    shell = e.get("Ei")
    shell["extras"] += [("light", (255, 210, 110), 3, 20), ("sparkles", (255, 230, 120)),
                        ("particles", dict(colors=[(255, 240, 160), (255, 190, 40)], size=0.3,
                                           rate=10, lifetime=(1.5, 2.5), speed=(0.5, 1.2),
                                           light=1, star=True))]
    e.label((255, 215, 80))
    return e

EIER = [ei_fladenbrot, ei_gewuerz, ei_grill, ei_lava, ei_gold]

# ---------------------------------------------------------------- rbxmx schreiben

ref = 0
def next_ref():
    global ref
    ref += 1
    return "RBX%d" % ref

def f(x): return "%.4f" % x
def c3(c): return "<R>%s</R><G>%s</G><B>%s</B>" % (f(c[0] / 255), f(c[1] / 255), f(c[2] / 255))
def u8(c): return str(0xFF000000 | (c[0] << 16) | (c[1] << 8) | c[2])

def cframe(name, pos, rot):
    keys = ["R00", "R01", "R02", "R10", "R11", "R12", "R20", "R21", "R22"]
    return ('<CoordinateFrame name="%s"><X>%s</X><Y>%s</Y><Z>%s</Z>%s</CoordinateFrame>'
            % (name, f(pos[0]), f(pos[1]), f(pos[2]),
               "".join("<%s>%s</%s>" % (k, f(v), k) for k, v in zip(keys, rot))))

def item(cls, props, children=""):
    return '<Item class="%s" referent="%s"><Properties>%s</Properties>%s</Item>' % (
        cls, next_ref(), props, children)

def extra_xml(x):
    kind = x[0]
    if kind == "light":
        _, col, bright, rng = x
        return item("PointLight", '<string name="Name">Leuchten</string><Color3 name="Color">%s</Color3>'
                    '<float name="Brightness">%s</float><float name="Range">%s</float>'
                    % (c3(col), f(bright), f(rng)))
    if kind == "fire":
        _, col, col2, size, heat = x
        return item("Fire", '<string name="Name">Feuer</string><Color3 name="Color">%s</Color3>'
                    '<Color3 name="SecondaryColor">%s</Color3><float name="size_xml">%s</float>'
                    '<float name="heat_xml">%s</float>' % (c3(col), c3(col2), f(size), f(heat)))
    if kind == "sparkles":
        return item("Sparkles", '<string name="Name">Glitzer</string><Color3 name="SparkleColor">%s</Color3>'
                    % c3(x[1]))
    if kind == "particles":
        d = x[1]
        a, b = d["colors"]
        cs = "0 %s %s %s 0 1 %s %s %s 0 " % (f(a[0] / 255), f(a[1] / 255), f(a[2] / 255),
                                             f(b[0] / 255), f(b[1] / 255), f(b[2] / 255))
        size = d["size"]
        sizes = "0 %s 0 1 %s 0 " % (f(size), f(size * (2.5 if d.get("fade") else 0.3)))
        trans = "0 0.2 0 0.7 0.4 0 1 1 0 "
        tex = ("rbxasset://textures/particles/sparkles_main.dds" if d.get("star")
               else "rbxasset://textures/particles/smoke_main.dds" if d.get("fade")
               else "rbxasset://textures/particles/fire_main.dds")
        props = ('<string name="Name">Partikel</string><ColorSequence name="Color">%s</ColorSequence>'
                 '<NumberSequence name="Size">%s</NumberSequence>'
                 '<NumberSequence name="Transparency">%s</NumberSequence>'
                 '<NumberRange name="Lifetime">%s %s </NumberRange><float name="Rate">%s</float>'
                 '<NumberRange name="Speed">%s %s </NumberRange>'
                 '<Vector2 name="SpreadAngle"><X>35</X><Y>35</Y></Vector2>'
                 '<float name="LightEmission">%s</float><Content name="Texture"><url>%s</url></Content>'
                 % (cs, sizes, trans, f(d["lifetime"][0]), f(d["lifetime"][1]), f(d["rate"]),
                    f(d["speed"][0]), f(d["speed"][1]), f(d["light"]), tex))
        return item("ParticleEmitter", props)
    if kind == "label":
        _, text, col = x
        lbl = item("TextLabel", '<string name="Name">Name</string><string name="Text">%s</string>'
                   '<UDim2 name="Size"><XS>1</XS><XO>0</XO><YS>1</YS><YO>0</YO></UDim2>'
                   '<float name="BackgroundTransparency">1</float><bool name="TextScaled">true</bool>'
                   '<token name="Font">4</token><Color3 name="TextColor3">%s</Color3>'
                   '<Color3 name="TextStrokeColor3"><R>0</R><G>0</G><B>0</B></Color3>'
                   '<float name="TextStrokeTransparency">0.2</float>' % (escape(text), c3(col)))
        return item("BillboardGui", '<string name="Name">Namensschild</string>'
                    '<UDim2 name="Size"><XS>0</XS><XO>220</XO><YS>0</YS><YO>50</YO></UDim2>'
                    '<Vector3 name="StudsOffset"><X>0</X><Y>%s</Y><Z>0</Z></Vector3>'
                    '<float name="MaxDistance">80</float><bool name="LightInfluence">false</bool>'
                    % f(B_RY + 1.6), lbl)
    raise ValueError(kind)

def part_xml(p, offset, refs):
    r = next_ref()
    refs[p["name"]] = refs.get(p["name"], r)
    props = ('<string name="Name">%s</string><bool name="Anchored">true</bool>'
             '<bool name="CanCollide">%s</bool>%s<Color3uint8 name="Color3uint8">%s</Color3uint8>'
             '<token name="Material">%d</token><token name="shape">%d</token>'
             '<Vector3 name="size"><X>%s</X><Y>%s</Y><Z>%s</Z></Vector3>'
             '<float name="Transparency">%s</float><float name="Reflectance">%s</float>'
             '<token name="TopSurface">0</token><token name="BottomSurface">0</token>'
             % (escape(p["name"]), "true" if p["collide"] else "false",
                cframe("CFrame", add(p["pos"], offset), p["rot"]), u8(p["color"]),
                MATERIAL[p["material"]], SHAPE[p["shape"]], f(p["size"][0]), f(p["size"][1]),
                f(p["size"][2]), f(p["transparency"]), f(p["reflectance"])))
    children = ""
    if p["ellipsoid"]:
        children += item("SpecialMesh", '<string name="Name">Form</string><token name="MeshType">3</token>'
                         '<Vector3 name="Scale"><X>1</X><Y>1</Y><Z>1</Z></Vector3>')
    children += "".join(extra_xml(x) for x in p["extras"])
    return '<Item class="Part" referent="%s"><Properties>%s</Properties>%s</Item>' % (r, props, children)

def model_xml(e, offset=(0, 0, 0)):
    refs = {}
    body = "".join(part_xml(p, offset, refs) for p in e.parts)
    return ('<Item class="Model" referent="%s"><Properties><string name="Name">%s</string>'
            '<Ref name="PrimaryPart">%s</Ref></Properties>%s</Item>'
            % (next_ref(), e.name, refs["Sockel"], body))

def doc(inner):
    return ('<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
            'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
            'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">'
            + inner + "</roblox>")

def scene_json(eggs):
    """Teile fuer die Vorschau (three.js), gleiche Daten wie in den .rbxmx-Dateien."""
    out = []
    for e, off in eggs:
        for p in e.parts:
            out.append(dict(shape=p["shape"], ellipsoid=p["ellipsoid"], size=p["size"],
                            pos=add(p["pos"], off), rot=p["rot"], color=p["color"],
                            material=p["material"], transparency=p["transparency"],
                            reflectance=p["reflectance"],
                            glow=[x[1] for x in p["extras"] if x[0] == "light"]))
    return out

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    eggs = [fn() for fn in EIER]
    for e in eggs:
        path = os.path.join(OUT, e.name + ".rbxmx")
        open(path, "w", encoding="utf-8").write(doc(model_xml(e)))
        print("geschrieben:", path, "(%d Teile)" % len(e.parts))
    reihe = [(e, (i * 11 - 22, 0, 0)) for i, e in enumerate(eggs)]
    inner = ('<Item class="Model" referent="%s"><Properties><string name="Name">KebabEier'
                             '</string></Properties>%s</Item>'
            % (next_ref(), "".join(model_xml(e, off) for e, off in reihe)))
    path = os.path.join(OUT, "KebabEier.rbxmx")
    open(path, "w", encoding="utf-8").write(doc(inner))
    print("geschrieben:", path)
    if len(sys.argv) > 1:
        json.dump(scene_json(reihe), open(sys.argv[1], "w"))
