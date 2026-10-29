"""Exportiert ausgewaehlte Objekte aus einer Roblox-Binaerdatei (.rbxl/.rbxm)
als Roblox-XML (<Item>-Elemente, wie in .rbxmx/.rbxlx).
Fuehrt nichts aus der Datei aus und laesst ALLE Scripts weg.

Aufruf:
  python3 -I export_xml.py <datei> <auswahl.json> <ausgabe.xml>
auswahl.json: Liste von { "path": "A/B/C", "index": 0, "name": "NeuerName", "folder": "Ziel/Ordner" }
  path  = Pfad wie in paths.txt (Namen mit '/' im Namen werden ueber Kandidaten aufgeloest)
  index = welches Objekt, falls mehrere denselben Pfad haben (Standard 0)
  name  = neuer Name des exportierten Wurzelobjekts (optional)
  folder= Ordnerpfad in der Ausgabe (wird als Folder-Items angelegt)
Ausgabe: XML-Fragment mit Folder-Items, dazu <SharedStrings>.
"""
import sys, os, struct, json, base64, collections, hashlib
from xml.sax.saxutils import escape

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

def lz4_block(src):
    dst = bytearray()
    i, n = 0, len(src)
    while i < n:
        token = src[i]; i += 1
        lit = token >> 4
        if lit == 15:
            while True:
                b = src[i]; i += 1
                lit += b
                if b != 255:
                    break
        dst += src[i:i + lit]; i += lit
        if i >= n:
            break
        off = src[i] | (src[i + 1] << 8); i += 2
        ml = token & 15
        if ml == 15:
            while True:
                b = src[i]; i += 1
                ml += b
                if b != 255:
                    break
        ml += 4
        start = len(dst) - off
        if off >= ml:
            dst += dst[start:start + ml]
        else:
            for k in range(ml):
                dst.append(dst[start + k])
    return bytes(dst)

def chunks(data):
    pos = 32
    while pos < len(data):
        name = data[pos:pos + 4].rstrip(b'\x00').decode()
        clen, ulen, _ = struct.unpack_from('<III', data, pos + 4)
        pos += 16
        if clen:
            payload = lz4_block(data[pos:pos + clen])
            pos += clen
        else:
            payload = data[pos:pos + ulen]
            pos += ulen
        yield name, payload
        if name == 'END':
            break

class R:
    def __init__(self, b):
        self.b, self.p = b, 0
    def u8(self):
        v = self.b[self.p]; self.p += 1; return v
    def u16(self):
        v = struct.unpack_from('<H', self.b, self.p)[0]; self.p += 2; return v
    def u32(self):
        v = struct.unpack_from('<I', self.b, self.p)[0]; self.p += 4; return v
    def f32(self):
        v = struct.unpack_from('<f', self.b, self.p)[0]; self.p += 4; return v
    def string(self):
        n = self.u32(); v = self.b[self.p:self.p + n]; self.p += n; return v
    def raw(self, n):
        v = self.b[self.p:self.p + n]; self.p += n; return v
    def interleaved(self, count, width):
        blob = self.raw(count * width)
        out = []
        for i in range(count):
            v = 0
            for j in range(width):
                v = (v << 8) | blob[j * count + i]
            out.append(v)
        return out

def zig(v):
    return (v >> 1) ^ -(v & 1)

def rbxfloat(v):
    bits = (v >> 1) | ((v & 1) << 31)
    return struct.unpack('>f', bits.to_bytes(4, 'big'))[0]

def ints(r, n):
    return [zig(v) for v in r.interleaved(n, 4)]

def floats(r, n):
    return [rbxfloat(v) for v in r.interleaved(n, 4)]

def refs(r, n):
    out, acc = [], 0
    for v in ints(r, n):
        acc += v
        out.append(acc)
    return out

NORMALS = [(1, 0, 0), (0, 1, 0), (0, 0, 1), (-1, 0, 0), (0, -1, 0), (0, 0, -1)]

def basic_rotation(orient_id):
    i = orient_id - 1
    x, y = NORMALS[i // 6], NORMALS[i % 6]
    z = (x[1] * y[2] - x[2] * y[1], x[2] * y[0] - x[0] * y[2], x[0] * y[1] - x[1] * y[0])
    return (x[0], x[1], x[2], y[0], y[1], y[2], z[0], z[1], z[2])

def read_cframes(r, n):
    rots = []
    for _ in range(n):
        rid = r.u8()
        if rid == 0:
            rots.append(struct.unpack('<9f', r.raw(36)))
        else:
            rots.append(basic_rotation(rid))
    xs, ys, zs = floats(r, n), floats(r, n), floats(r, n)
    return [(xs[i], ys[i], zs[i]) + tuple(rots[i]) for i in range(n)]

def decode(r, t, n, sstr):
    """Liefert eine Liste (typname, wert) oder None fuer unbekannte Typen."""
    if t == 0x01:
        return [('string', r.string()) for _ in range(n)]
    if t == 0x02:
        return [('bool', bool(r.u8())) for _ in range(n)]
    if t == 0x03:
        return [('int', v) for v in ints(r, n)]
    if t == 0x04:
        return [('float', v) for v in floats(r, n)]
    if t == 0x05:
        return [('double', struct.unpack('<d', r.raw(8))[0]) for _ in range(n)]
    if t == 0x06:
        s, o = floats(r, n), ints(r, n)
        return [('UDim', (s[i], o[i])) for i in range(n)]
    if t == 0x07:
        sx, sy, ox, oy = floats(r, n), floats(r, n), ints(r, n), ints(r, n)
        return [('UDim2', (sx[i], ox[i], sy[i], oy[i])) for i in range(n)]
    if t == 0x08:
        return [('Ray', struct.unpack('<6f', r.raw(24))) for _ in range(n)]
    if t == 0x09:
        return [('Faces', r.u8()) for _ in range(n)]
    if t == 0x0A:
        return [('Axes', r.u8()) for _ in range(n)]
    if t == 0x0B:
        return [('BrickColor', v) for v in r.interleaved(n, 4)]
    if t == 0x0C:
        a, b, c = floats(r, n), floats(r, n), floats(r, n)
        return [('Color3', (a[i], b[i], c[i])) for i in range(n)]
    if t == 0x0D:
        a, b = floats(r, n), floats(r, n)
        return [('Vector2', (a[i], b[i])) for i in range(n)]
    if t == 0x0E:
        a, b, c = floats(r, n), floats(r, n), floats(r, n)
        return [('Vector3', (a[i], b[i], c[i])) for i in range(n)]
    if t == 0x10:
        return [('CFrame', v) for v in read_cframes(r, n)]
    if t == 0x12:
        return [('token', v) for v in r.interleaved(n, 4)]
    if t == 0x13:
        return [('Ref', v) for v in refs(r, n)]
    if t == 0x14:
        vals = [struct.unpack('<3h', r.raw(6)) for _ in range(n)]
        return [('Vector3int16', v) for v in vals]
    if t == 0x15:
        out = []
        for _ in range(n):
            k = r.u32()
            out.append(('NumberSequence', [struct.unpack('<3f', r.raw(12)) for _ in range(k)]))
        return out
    if t == 0x16:
        out = []
        for _ in range(n):
            k = r.u32()
            out.append(('ColorSequence', [struct.unpack('<5f', r.raw(20)) for _ in range(k)]))
        return out
    if t == 0x17:
        return [('NumberRange', struct.unpack('<2f', r.raw(8))) for _ in range(n)]
    if t == 0x18:
        a, b, c, d = floats(r, n), floats(r, n), floats(r, n), floats(r, n)
        return [('Rect2D', (a[i], b[i], c[i], d[i])) for i in range(n)]
    if t == 0x19:
        out = []
        for _ in range(n):
            flag = r.u8()
            if flag:
                vals = struct.unpack('<5f', r.raw(20))
                if flag & 2:
                    r.raw(4)  # AcousticAbsorption (neuere Dateien)
                out.append(('PhysicalProperties', vals))
            else:
                out.append(('PhysicalProperties', None))
        return out
    if t == 0x1A:
        a, b, c = list(r.raw(n)), list(r.raw(n)), list(r.raw(n))
        return [('Color3uint8', (a[i], b[i], c[i])) for i in range(n)]
    if t == 0x1B:
        return [('int64', zig(v)) for v in r.interleaved(n, 8)]
    if t == 0x1C:
        idx = r.interleaved(n, 4)
        return [('SharedString', sstr[i] if i < len(sstr) else None) for i in idx]
    if t == 0x1E:
        # OptionalCFrame: CFrame-Block (mit eigenem Typbyte) + Bool-Block
        r.u8()
        cfs = read_cframes(r, n)
        r.u8()
        present = [bool(r.u8()) for _ in range(n)]
        return [('OptionalCoordinateFrame', cfs[i] if present[i] else None) for i in range(n)]
    if t == 0x20:
        out = []
        for _ in range(n):
            family = r.string()
            weight = r.u16()
            style = r.u8()
            r.string()  # CachedFaceId
            out.append(('Font', (family, weight, style)))
        return out
    return None

CONTENT = {'MeshId', 'MeshID', 'TextureID', 'TextureId', 'Texture', 'Image', 'SoundId', 'AnimationId', 'ColorMap',
           'MetalnessMap', 'NormalMap', 'RoughnessMap', 'ShirtTemplate', 'PantsTemplate', 'Graphic', 'HoverImage',
           'PressedImage', 'CageMeshId', 'ReferenceMeshId', 'LinkedSource', 'SkyboxBk', 'SkyboxDn', 'SkyboxFt',
           'SkyboxLf', 'SkyboxRt', 'SkyboxUp', 'SunTextureId', 'MoonTextureId', 'OverlayTextureId'}
BINARY = {'AttributesSerialize', 'Tags', 'PhysicsData', 'MeshData', 'ChildData', 'ModelMeshData', 'LODData',
          'MaterialVariantSerialized'}
SKIP = {'Source', 'UniqueId', 'HistoryId', 'Capabilities', 'ScriptGuid', 'LinkedSource'}
SCRIPT_CLASSES = {'Script', 'LocalScript', 'ModuleScript', 'CoreScript'}

def load(path):
    data = open(path, 'rb').read()
    classes = {}
    cls_of = {}
    props = collections.defaultdict(dict)
    parent = {}
    sstr = []
    for name, payload in chunks(data):
        r = R(payload)
        if name == 'SSTR':
            r.u32(); count = r.u32()
            for _ in range(count):
                r.raw(16)  # gespeicherter Hash (in neueren Dateien oft nur Nullen)
                value = r.string()
                # Schluessel selbst aus dem Inhalt bilden (eindeutig je Inhalt)
                sstr.append((base64.b64encode(hashlib.md5(value).digest()).decode(), value))
        elif name == 'INST':
            cid = r.u32(); cname = r.string().decode(); r.u8(); n = r.u32()
            rs = refs(r, n)
            classes[cid] = (cname, rs)
            for x in rs:
                cls_of[x] = cname
        elif name == 'PROP':
            cid = r.u32(); pname = r.string().decode(); t = r.u8()
            cname, rs = classes[cid]
            try:
                vals = decode(r, t, len(rs), sstr)
            except Exception:
                vals = None
            if vals is not None:
                for x, v in zip(rs, vals):
                    props[x][pname] = v
        elif name == 'PRNT':
            r.u8(); n = r.u32()
            ch, pa = refs(r, n), refs(r, n)
            for c, p in zip(ch, pa):
                parent[c] = p
    children = collections.defaultdict(list)
    for c, p in parent.items():
        children[p].append(c)
    return cls_of, props, parent, children

def name_of(props, x, cls_of):
    v = props[x].get('Name')
    if v and isinstance(v[1], bytes):
        return v[1].decode('utf-8', 'replace')
    return cls_of.get(x, '?')

def find_paths(cls_of, props, parent, children, path):
    """Pfad wie in paths.txt aufloesen. Namen duerfen selbst '/' enthalten."""
    roots = [x for x in cls_of if parent.get(x, -1) == -1]
    results = []
    def walk(node, rest):
        if rest == '':
            results.append(node)
            return
        for c in children.get(node, []):
            n = name_of(props, c, cls_of)
            if rest == n:
                results.append(c)
            elif rest.startswith(n + '/'):
                walk(c, rest[len(n) + 1:])
    for root in roots:
        n = name_of(props, root, cls_of)
        if path == n:
            results.append(root)
        elif path.startswith(n + '/'):
            walk(root, path[len(n) + 1:])
    return results

def f(v):
    if v != v or v in (float('inf'), float('-inf')):
        return '0'
    s = repr(float(v))
    return s[:-2] if s.endswith('.0') else s

def xml_prop(pname, typ, val, refmap, shared_used):
    nm = escape(pname, {'"': '&quot;'})
    if typ == 'string':
        if pname in CONTENT:
            text = val.decode('utf-8', 'replace')
            return f'<Content name="{nm}">' + (f'<url>{escape(text)}</url>' if text else '<null></null>') + '</Content>'
        if pname in BINARY:
            return f'<BinaryString name="{nm}">{base64.b64encode(val).decode()}</BinaryString>'
        try:
            text = val.decode('utf-8')
        except UnicodeDecodeError:
            return f'<BinaryString name="{nm}">{base64.b64encode(val).decode()}</BinaryString>'
        return f'<string name="{nm}">{escape(text)}</string>'
    if typ == 'bool':
        return f'<bool name="{nm}">{"true" if val else "false"}</bool>'
    if typ == 'int':
        return f'<int name="{nm}">{val}</int>'
    if typ == 'int64':
        return f'<int64 name="{nm}">{val}</int64>'
    if typ == 'float':
        return f'<float name="{nm}">{f(val)}</float>'
    if typ == 'double':
        return f'<double name="{nm}">{f(val)}</double>'
    if typ == 'token':
        return f'<token name="{nm}">{val}</token>'
    if typ == 'UDim':
        return f'<UDim name="{nm}"><S>{f(val[0])}</S><O>{val[1]}</O></UDim>'
    if typ == 'UDim2':
        return f'<UDim2 name="{nm}"><XS>{f(val[0])}</XS><XO>{val[1]}</XO><YS>{f(val[2])}</YS><YO>{val[3]}</YO></UDim2>'
    if typ == 'Ray':
        o, d = val[:3], val[3:]
        return (f'<Ray name="{nm}"><origin><X>{f(o[0])}</X><Y>{f(o[1])}</Y><Z>{f(o[2])}</Z></origin>'
                f'<direction><X>{f(d[0])}</X><Y>{f(d[1])}</Y><Z>{f(d[2])}</Z></direction></Ray>')
    if typ == 'Faces':
        return f'<Faces name="{nm}"><faces>{val}</faces></Faces>'
    if typ == 'Axes':
        return f'<Axes name="{nm}"><axes>{val}</axes></Axes>'
    if typ == 'Color3':
        return f'<Color3 name="{nm}"><R>{f(val[0])}</R><G>{f(val[1])}</G><B>{f(val[2])}</B></Color3>'
    if typ == 'Color3uint8':
        packed = 0xFF000000 | (val[0] << 16) | (val[1] << 8) | val[2]
        return f'<Color3uint8 name="{nm}">{packed}</Color3uint8>'
    if typ == 'Vector2':
        return f'<Vector2 name="{nm}"><X>{f(val[0])}</X><Y>{f(val[1])}</Y></Vector2>'
    if typ == 'Vector3':
        return f'<Vector3 name="{nm}"><X>{f(val[0])}</X><Y>{f(val[1])}</Y><Z>{f(val[2])}</Z></Vector3>'
    if typ == 'Vector3int16':
        return f'<Vector3int16 name="{nm}"><X>{val[0]}</X><Y>{val[1]}</Y><Z>{val[2]}</Z></Vector3int16>'
    if typ in ('CFrame', 'OptionalCoordinateFrame'):
        if val is None:
            return f'<OptionalCoordinateFrame name="{nm}"></OptionalCoordinateFrame>'
        keys = ['X', 'Y', 'Z', 'R00', 'R01', 'R02', 'R10', 'R11', 'R12', 'R20', 'R21', 'R22']
        body = ''.join(f'<{k}>{f(v)}</{k}>' for k, v in zip(keys, val))
        if typ == 'CFrame':
            return f'<CoordinateFrame name="{nm}">{body}</CoordinateFrame>'
        return f'<OptionalCoordinateFrame name="{nm}"><CFrame>{body}</CFrame></OptionalCoordinateFrame>'
    if typ == 'Ref':
        target = refmap.get(val)
        return f'<Ref name="{nm}">{target if target else "null"}</Ref>'
    if typ == 'NumberSequence':
        return f'<NumberSequence name="{nm}">' + ' '.join(f'{f(a)} {f(b)} {f(c)}' for a, b, c in val) + ' </NumberSequence>'
    if typ == 'ColorSequence':
        return f'<ColorSequence name="{nm}">' + ' '.join(f'{f(t)} {f(r_)} {f(g)} {f(b)} {f(e)}' for t, r_, g, b, e in val) + ' </ColorSequence>'
    if typ == 'NumberRange':
        return f'<NumberRange name="{nm}">{f(val[0])} {f(val[1])} </NumberRange>'
    if typ == 'Rect2D':
        return f'<Rect2D name="{nm}"><min><X>{f(val[0])}</X><Y>{f(val[1])}</Y></min><max><X>{f(val[2])}</X><Y>{f(val[3])}</Y></max></Rect2D>'
    if typ == 'PhysicalProperties':
        if val is None:
            return f'<PhysicalProperties name="{nm}"><CustomPhysics>false</CustomPhysics></PhysicalProperties>'
        d, fr, el, fw, ew = val
        return (f'<PhysicalProperties name="{nm}"><CustomPhysics>true</CustomPhysics><Density>{f(d)}</Density>'
                f'<Friction>{f(fr)}</Friction><Elasticity>{f(el)}</Elasticity><FrictionWeight>{f(fw)}</FrictionWeight>'
                f'<ElasticityWeight>{f(ew)}</ElasticityWeight></PhysicalProperties>')
    if typ == 'SharedString':
        if val is None:
            return None
        key, data = val
        shared_used[key] = data
        return f'<SharedString name="{nm}">{key}</SharedString>'
    if typ == 'Font':
        family, weight, style = val
        styles = {0: 'Normal', 1: 'Italic'}
        return (f'<Font name="{nm}"><Family><url>{escape(family.decode("utf-8", "replace"))}</url></Family>'
                f'<Weight>{weight}</Weight><Style>{styles.get(style, "Normal")}</Style></Font>')
    return None

def export(cls_of, props, children, root, new_name, refmap, counter, shared_used, stats, out):
    cname = cls_of[root]
    if cname in SCRIPT_CLASSES:
        stats['scripts_removed'] += 1
        return
    ref = refmap[root]
    out.append(f'<Item class="{cname}" referent="{ref}"><Properties>')
    for pname, (typ, val) in sorted(props[root].items()):
        if pname in SKIP:
            continue
        if pname == 'Name' and new_name is not None:
            out.append(f'<string name="Name">{escape(new_name)}</string>')
            continue
        x = xml_prop(pname, typ, val, refmap, shared_used)
        if x:
            out.append(x)
    out.append('</Properties>')
    stats['instances'] += 1
    stats['classes'][cname] += 1
    for c in children.get(root, []):
        export(cls_of, props, children, c, None, refmap, counter, shared_used, stats, out)
    out.append('</Item>')

def main():
    path, selection_path, out_path = sys.argv[1], sys.argv[2], sys.argv[3]
    prefix = sys.argv[4] if len(sys.argv) > 4 else 'RBXA'
    cls_of, props, parent, children = load(path)
    selection = json.load(open(selection_path))
    # Ordnerbaum der Ausgabe
    tree = {}
    picks = []
    for entry in selection:
        found = find_paths(cls_of, props, parent, children, entry['path'])
        idx = entry.get('index', 0)
        if idx >= len(found):
            print('NICHT GEFUNDEN:', entry['path'], 'Treffer', len(found))
            continue
        picks.append((entry.get('folder', ''), found[idx], entry.get('name')))
    # Referenten fuer alle exportierten Objekte vorab vergeben (Ref-Eigenschaften)
    refmap = {}
    counter = [0]
    def assign(x):
        if cls_of[x] in SCRIPT_CLASSES:
            return
        counter[0] += 1
        refmap[x] = f'{prefix}{counter[0]:06d}'
        for c in children.get(x, []):
            assign(c)
    for _, x, _ in picks:
        assign(x)
    stats = {'instances': 0, 'scripts_removed': 0, 'classes': collections.Counter()}
    shared_used = {}
    # Ordnerbaum: gleiche Ordner werden zusammengefasst
    tree = collections.OrderedDict()
    for folder, x, name in picks:
        node = tree
        for part in [p for p in folder.split('/') if p]:
            node = node.setdefault(('dir', part), collections.OrderedDict())
        node.setdefault(('items', None), []).append((x, name))
    out = []
    fid = [0]
    def emit(node):
        for key, value in node.items():
            kind, label = key
            if kind == 'items':
                for x, name in value:
                    export(cls_of, props, children, x, name, refmap, counter, shared_used, stats, out)
            else:
                fid[0] += 1
                out.append(f'<Item class="Folder" referent="{prefix}F{fid[0]:04d}"><Properties><string name="Name">{escape(label)}</string></Properties>')
                emit(value)
                out.append('</Item>')
    emit(tree)
    shared = ''.join(f'<SharedString md5="{k}">{base64.b64encode(v).decode()}</SharedString>' for k, v in shared_used.items())
    with open(out_path, 'w', encoding='utf-8') as fh:
        fh.write('<!-- ITEMS -->\n' + ''.join(out) + '\n<!-- SHARED -->\n' + shared + '\n')
    print('exportiert:', stats['instances'], 'Objekte, Scripts entfernt:', stats['scripts_removed'], 'SharedStrings:', len(shared_used))
    print('Klassen:', dict(stats['classes'].most_common()))

if __name__ == '__main__':
    main()
