"""Fuegt mehrere glTF-Binaerdateien (.glb) zu EINER Datei zusammen, damit man in
Roblox Studio nur einmal importieren muss. Jedes Modell wird ein eigener
Wurzelknoten mit neuem Namen; externe Texturen werden eingebettet.

  python3 -I tools/glb_merge.py <ausgabe.glb> <texturordner> name=datei.glb [name=datei.glb ...]
Optionen: --turn  dreht jedes Modell um 180 Grad (vorne +Z -> vorne -Z wie in Roblox)
          --gap N Abstand der Modelle nebeneinander (Standard 6)
"""
import json
import os
import struct
import sys


def read_glb(path):
    data = open(path, "rb").read()
    magic, version, _ = struct.unpack_from("<III", data, 0)
    assert magic == 0x46546C67 and version == 2, path
    pos, js, binary = 12, None, b""
    while pos < len(data):
        length, kind = struct.unpack_from("<II", data, pos)
        chunk = data[pos + 8:pos + 8 + length]
        if kind == 0x4E4F534A:
            js = json.loads(chunk)
        elif kind == 0x004E4942:
            binary = chunk
        pos += 8 + length
    return js, bytearray(binary)


def main():
    args = sys.argv[1:]
    turn = "--turn" in args
    gap = 6.0
    if "--gap" in args:
        gap = float(args[args.index("--gap") + 1])
    args = [a for i, a in enumerate(args) if not a.startswith("--") and not (i > 0 and args[i - 1] == "--gap")]
    out, texture_dir, entries = args[0], args[1], args[2:]
    merged = {"asset": {"version": "2.0", "generator": "Kebab Empire glb_merge"}, "scene": 0, "scenes": [{"nodes": []}],
              "nodes": [], "meshes": [], "materials": [], "textures": [], "images": [], "samplers": [],
              "accessors": [], "bufferViews": [], "buffers": [{"byteLength": 0}]}
    used_ext = set()
    blob = bytearray()
    image_cache = {}

    def add_view(data, extra=None):
        while len(blob) % 4:
            blob.append(0)
        view = {"buffer": 0, "byteOffset": len(blob), "byteLength": len(data)}
        if extra:
            view.update(extra)
        blob.extend(data)
        merged["bufferViews"].append(view)
        return len(merged["bufferViews"]) - 1

    for index, entry in enumerate(entries):
        name, path = entry.split("=", 1)
        js, binary = read_glb(path)
        used_ext.update(js.get("extensionsUsed", []))
        off = {k: len(merged[k]) for k in ("nodes", "meshes", "materials", "textures", "images", "samplers", "accessors", "bufferViews")}
        for view in js.get("bufferViews", []):
            data = binary[view.get("byteOffset", 0):view.get("byteOffset", 0) + view["byteLength"]]
            extra = {k: view[k] for k in ("byteStride", "target") if k in view}
            add_view(bytes(data), extra)
        for acc in js.get("accessors", []):
            acc = dict(acc)
            if "bufferView" in acc:
                acc["bufferView"] += off["bufferViews"]
            merged["accessors"].append(acc)
        for img in js.get("images", []):
            img = dict(img)
            if "uri" in img:  # externe Textur einbetten (gleiche Datei nur einmal)
                file = os.path.join(texture_dir, os.path.basename(img.pop("uri")))
                if file not in image_cache:
                    image_cache[file] = add_view(open(file, "rb").read())
                img["bufferView"] = image_cache[file]
                img["mimeType"] = "image/png"
            else:
                img["bufferView"] += off["bufferViews"]
            merged["images"].append(img)
        merged["samplers"].extend(js.get("samplers", []))
        for tex in js.get("textures", []):
            tex = dict(tex)
            if "source" in tex:
                tex["source"] += off["images"]
            if "sampler" in tex:
                tex["sampler"] += off["samplers"]
            merged["textures"].append(tex)
        for mat in js.get("materials", []):
            mat = json.loads(json.dumps(mat))
            pbr = mat.get("pbrMetallicRoughness", {})
            for key in ("baseColorTexture", "metallicRoughnessTexture"):
                if key in pbr:
                    pbr[key]["index"] += off["textures"]
            for key in ("normalTexture", "occlusionTexture", "emissiveTexture"):
                if key in mat:
                    mat[key]["index"] += off["textures"]
            merged["materials"].append(mat)
        for mesh in js.get("meshes", []):
            mesh = json.loads(json.dumps(mesh))
            for prim in mesh["primitives"]:
                prim["attributes"] = {k: v + off["accessors"] for k, v in prim["attributes"].items()}
                if "indices" in prim:
                    prim["indices"] += off["accessors"]
                if "material" in prim:
                    prim["material"] += off["materials"]
            merged["meshes"].append(mesh)
        for node in js.get("nodes", []):
            node = dict(node)
            if "mesh" in node:
                node["mesh"] += off["meshes"]
            if "children" in node:
                node["children"] = [c + off["nodes"] for c in node["children"]]
            merged["nodes"].append(node)
        roots = [r + off["nodes"] for r in js["scenes"][js.get("scene", 0)]["nodes"]]
        root = {"name": name, "children": roots, "translation": [index * gap, 0, 0]}
        if turn:
            root["rotation"] = [0, 1, 0, 0]  # 180 Grad um Y
        merged["nodes"].append(root)
        merged["scenes"][0]["nodes"].append(len(merged["nodes"]) - 1)
    if used_ext:
        merged["extensionsUsed"] = sorted(used_ext)
    for key in ("textures", "images", "samplers"):
        if not merged[key]:
            del merged[key]
    merged["buffers"][0]["byteLength"] = len(blob)
    js = json.dumps(merged, separators=(",", ":")).encode()
    js += b" " * ((4 - len(js) % 4) % 4)
    while len(blob) % 4:
        blob.append(0)
    with open(out, "wb") as fh:
        fh.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(blob)))
        fh.write(struct.pack("<II", len(js), 0x4E4F534A) + js)
        fh.write(struct.pack("<II", len(blob), 0x004E4942) + bytes(blob))
    print("geschrieben:", out, os.path.getsize(out) // 1024, "KB,", len(entries), "Modelle")


if __name__ == "__main__":
    main()
