"""SDF -> Dreiecksnetz (Marching Cubes) und Export als glTF-Binaerdatei (.glb)."""
import json
import struct
import numpy as np
from skimage import measure


def mesh_from_shape(shape, voxel, max_tris=9000):
    """Netz einer Form; die Aufloesung wird so gewaehlt, dass max_tris nicht
    ueberschritten wird (Roblox erlaubt hoechstens 20.000 Dreiecke pro Mesh)."""
    lo, hi = shape.bb
    size = hi - lo
    h = voxel
    for _ in range(8):
        pad = 2 * h
        a, b = lo - pad, hi + pad
        n = np.ceil((b - a) / h).astype(int) + 1
        xs = [np.linspace(a[i], a[i] + (n[i] - 1) * h, n[i]) for i in range(3)]
        X, Y, Z = np.meshgrid(*xs, indexing="ij")
        P = np.stack([X.ravel(), Y.ravel(), Z.ravel()], axis=1)
        vol = shape.f(P).reshape(n)
        if vol.min() >= 0:
            return None
        verts, faces, _, _ = measure.marching_cubes(vol, 0.0, spacing=(h, h, h))
        verts += a
        if len(faces) <= max_tris:
            break
        h *= 1.15
    # glatte Normalen aus dem Gradienten des Abstandsfeldes
    e = h * 0.5
    def grad(axis):
        d = np.zeros(3)
        d[axis] = e
        return shape.f(verts + d) - shape.f(verts - d)
    normals = np.stack([grad(0), grad(1), grad(2)], axis=1)
    normals /= np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-9)
    # marching_cubes liefert die Dreiecke je nach Vorzeichen andersherum:
    # Umlaufsinn so drehen, dass die Flaechennormale nach aussen zeigt
    tri = verts[faces]
    fn = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    if (np.einsum("ij,ij->i", fn, normals[faces].mean(axis=1)) < 0).mean() > 0.5:
        faces = faces[:, ::-1]
    return verts.astype(np.float32), normals.astype(np.float32), faces.astype(np.uint32)


class GLB:
    """Minimaler glTF-2.0-Schreiber: Knoten-Baum, Meshes mit Farbe/Rauheit/Metall."""

    def __init__(self):
        self.nodes, self.meshes, self.materials = [], [], []
        self.accessors, self.views = [], []
        self.blob = bytearray()
        self.scene_roots = []
        self._mat_cache = {}

    def _view(self, data, target):
        while len(self.blob) % 4:
            self.blob.append(0)
        off = len(self.blob)
        self.blob += data
        self.views.append({"buffer": 0, "byteOffset": off, "byteLength": len(data), "target": target})
        return len(self.views) - 1

    def material(self, name, rgb, rough=0.55, metal=0.0, emissive=None):
        key = (tuple(rgb), rough, metal, tuple(emissive) if emissive else None)
        if key in self._mat_cache:
            return self._mat_cache[key]
        m = {
            "name": name,
            "pbrMetallicRoughness": {
                # glTF erwartet lineare Farbwerte (sRGB -> linear)
                "baseColorFactor": [(rgb[0] / 255) ** 2.2, (rgb[1] / 255) ** 2.2, (rgb[2] / 255) ** 2.2, 1.0],
                "roughnessFactor": rough,
                "metallicFactor": metal,
            },
        }
        if emissive:
            m["emissiveFactor"] = [(c / 255) ** 2.2 for c in emissive]
        self.materials.append(m)
        self._mat_cache[key] = len(self.materials) - 1
        return self._mat_cache[key]

    def add_mesh(self, name, verts, normals, faces, material):
        pv = self._view(verts.tobytes(), 34962)
        self.accessors.append({"bufferView": pv, "componentType": 5126, "count": len(verts), "type": "VEC3",
                               "min": verts.min(axis=0).tolist(), "max": verts.max(axis=0).tolist()})
        pa = len(self.accessors) - 1
        nv = self._view(normals.tobytes(), 34962)
        self.accessors.append({"bufferView": nv, "componentType": 5126, "count": len(normals), "type": "VEC3"})
        na = len(self.accessors) - 1
        iv = self._view(faces.ravel().tobytes(), 34963)
        self.accessors.append({"bufferView": iv, "componentType": 5125, "count": int(faces.size), "type": "SCALAR"})
        ia = len(self.accessors) - 1
        self.meshes.append({"name": name, "primitives": [{"attributes": {"POSITION": pa, "NORMAL": na}, "indices": ia, "material": material}]})
        return len(self.meshes) - 1

    def node(self, name, mesh=None, children=None, translation=None):
        n = {"name": name}
        if mesh is not None:
            n["mesh"] = mesh
        if children:
            n["children"] = children
        if translation is not None:
            n["translation"] = [float(t) for t in translation]
        self.nodes.append(n)
        return len(self.nodes) - 1

    def write(self, path):
        gltf = {
            "asset": {"version": "2.0", "generator": "Kebab Empire petgen"},
            "scene": 0,
            "scenes": [{"nodes": self.scene_roots}],
            "nodes": self.nodes, "meshes": self.meshes, "materials": self.materials,
            "accessors": self.accessors, "bufferViews": self.views,
            "buffers": [{"byteLength": len(self.blob)}],
        }
        js = json.dumps(gltf, separators=(",", ":")).encode()
        js += b" " * ((4 - len(js) % 4) % 4)
        bin_ = bytes(self.blob) + b"\0" * ((4 - len(self.blob) % 4) % 4)
        total = 12 + 8 + len(js) + 8 + len(bin_)
        with open(path, "wb") as fh:
            fh.write(struct.pack("<III", 0x46546C67, 2, total))
            fh.write(struct.pack("<II", len(js), 0x4E4F534A) + js)
            fh.write(struct.pack("<II", len(bin_), 0x004E4942) + bin_)
