#!/usr/bin/env python3
"""Erzeugt build/KebabEmpire.rbxlx – eine Roblox-Place-Datei mit allen Scripts
an der richtigen Stelle. Aufruf (im Repository-Ordner):  python3 tools/build_place.py
Die Datei kann in Roblox Studio (PC/Mac) mit Datei > Oeffnen geladen werden."""
import os
import xml.etree.ElementTree as ET
from xml.sax.saxutils import escape

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "src")
ref = 0

def next_ref():
    global ref
    ref += 1
    return "RBX%d" % ref

def script_item(cls, name, path):
    source = open(path, encoding="utf-8").read()
    if "]]>" in source:
        raise SystemExit("']]>' in " + path + " – kann nicht als CDATA gespeichert werden")
    return ('<Item class="%s" referent="%s"><Properties><string name="Name">%s</string>'
            '<ProtectedString name="Source"><![CDATA[%s]]></ProtectedString></Properties></Item>'
            % (cls, next_ref(), escape(name), source))

def container(cls, name, children):
    return ('<Item class="%s" referent="%s"><Properties><string name="Name">%s</string></Properties>%s</Item>'
            % (cls, next_ref(), escape(name), "".join(children)))

def module_name(filename):
    return filename.split(".")[0]

server = []
for f in sorted(os.listdir(os.path.join(SRC, "ServerScriptService"))):
    path = os.path.join(SRC, "ServerScriptService", f)
    cls = "Script" if f.endswith(".server.luau") else "ModuleScript"
    server.append(script_item(cls, module_name(f), path))
client = []
for f in sorted(os.listdir(os.path.join(SRC, "StarterPlayerScripts"))):
    path = os.path.join(SRC, "StarterPlayerScripts", f)
    cls = "LocalScript" if f.endswith(".client.luau") else "ModuleScript"
    client.append(script_item(cls, module_name(f), path))

shared = []
for f in sorted(os.listdir(os.path.join(SRC, "ReplicatedStorage"))):
    shared.append(script_item("ModuleScript", module_name(f), os.path.join(SRC, "ReplicatedStorage", f)))

# Asset-Bibliothek (3D-Modelle aus den angehaengten Dateien, ohne Scripts):
# assets/library/*.xml -> ReplicatedStorage > KebabAssetOverrides
LIB = os.path.join(ROOT, "assets", "library")
library_items, shared_strings = [], {}
if os.path.isdir(LIB):
    for f in sorted(os.listdir(LIB)):
        if f.endswith(".xml"):
            text = open(os.path.join(LIB, f), encoding="utf-8").read()
            body, _, shared_part = text.partition("<!-- SHARED -->")
            library_items.append(body.replace("<!-- ITEMS -->", "").strip())
            for chunk in shared_part.split("<SharedString md5=\"")[1:]:
                key, _, rest = chunk.partition("\">")
                shared_strings[key] = rest.split("</SharedString>")[0]
library = []
if library_items:
    library = [container("Folder", "KebabAssetOverrides", library_items)]

items = [
    container("ReplicatedStorage", "ReplicatedStorage", shared + library),
    container("ServerScriptService", "ServerScriptService", server),
    container("StarterPlayer", "StarterPlayer", [container("StarterPlayerScripts", "StarterPlayerScripts", client)]),
]
HEAD = ('<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
        'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
        'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">')
shared_xml = ""
if shared_strings:
    shared_xml = "<SharedStrings>" + "".join('<SharedString md5="%s">%s</SharedString>' % (k, v) for k, v in shared_strings.items()) + "</SharedStrings>"
xml = HEAD + "".join(items) + shared_xml + "</roblox>"
# Selbstpruefung: gueltiges XML, eindeutige Referenzen, alle Mesh-Daten aufloesbar
check = ET.fromstring(xml)
referents = [i.get("referent") for i in check.iter("Item")]
assert len(referents) == len(set(referents)), "doppelte referent-IDs"
defined = {e.get("md5") for e in check.findall("SharedStrings/SharedString")}
used = {e.text for e in check.iter("SharedString") if e.get("name")}
assert used <= defined, "SharedString ohne Daten: %s" % (used - defined)
os.makedirs(os.path.join(ROOT, "build"), exist_ok=True)
out = os.path.join(ROOT, "build", "KebabEmpire.rbxlx")
open(out, "w", encoding="utf-8").write(xml)
print("geschrieben:", out, "(%d Scripts)" % (len(server) + len(client) + len(shared)))
if library:
    # einzeln einfuegbar: Datei in Studio nach ReplicatedStorage ziehen
    lib_out = os.path.join(ROOT, "build", "KebabAssetLibrary.rbxmx")
    open(lib_out, "w", encoding="utf-8").write(HEAD + library[0] + shared_xml + "</roblox>")
    print("geschrieben:", lib_out, "(%d gemeinsame Mesh-Daten)" % len(shared_strings))
