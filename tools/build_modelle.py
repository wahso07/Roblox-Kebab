#!/usr/bin/env python3
"""Baut die Ei- und Tiermodelle aus modelle/*.luau:
  build/eier/KebabEier.luau, build/tiere/KebabTiere.luau  – Code für die Befehlsleiste in Studio
  build/eier/*.rbxmx, build/tiere/*.rbxmx                  – Modelldateien zum Einfügen
  build/*/vorschau/*.png                                   – Vorschaubilder (three.js)
Aufruf (im Repository-Ordner, einmalig vorher: cd tests/simulation && npm install && npm run api):
  python3 tools/build_modelle.py           (ohne Bilder: --ohne-bilder)"""
import os, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
M = os.path.join(ROOT, "modelle")
SIM = os.path.join(ROOT, "tests", "simulation")

def lies(name):
    return open(os.path.join(M, name), encoding="utf-8").read()

def modul(var, name):
    return "local %s = (function()\n%s\nend)()\n" % (var, lies(name))

KOPF = """--[[
	%s – baut %s direkt in Roblox Studio (gleiche Modelle wie %s.rbxmx)
	Benutzung: Ansicht > Befehlsleiste öffnen, diesen ganzen Code einfügen, Enter drücken.
	Danach liegt im Workspace das Modell "%s". Es bleibt KEIN Script im Spiel zurück.
	Erzeugt von tools/build_modelle.py aus modelle/*.luau – dort ändern, nicht hier.
]]
"""

AUFSTELLEN = """
local alt = workspace:FindFirstChild("%(name)s")
if alt then
	alt:Destroy()
end
local alle = Instance.new("Model")
alle.Name = "%(name)s"
%(schleife)s
alle.Parent = workspace
print("%(name)s fertig")
"""

EIER = """local x = 0
for i, bau in EIER do
	local b = bau()
	local breite = 12 * b.s
	if i > 1 then
		x += breite / 2
	end
	b.model:PivotTo(b.model:GetPivot() - Vector3.new(x, 0, 0))
	x += breite / 2 + 2
	b.model.Parent = alle
end"""

TIERE = """for ei, reihe in TIERE do
	local x = 0
	for i, bau in reihe do
		local b = bau()
		local breite = 7 * b.s
		if i > 1 then
			x += breite / 2
		end
		b.model:PivotTo(b.model:GetPivot() + Vector3.new(-x, 0, (ei - 1) * 18))
		x += breite / 2 + 1.5
		b.model.Parent = alle
	end
end"""

def bundle(ziel, name, teile, schleife):
    os.makedirs(os.path.dirname(ziel), exist_ok=True)
    src = KOPF % (name, "die Modelle", name, name) + "".join(modul(v, f) for v, f in teile)
    src += AUFSTELLEN % {"name": name, "schleife": schleife}
    open(ziel, "w", encoding="utf-8").write(src)
    print("geschrieben:", os.path.relpath(ziel, ROOT), "(%d Zeilen)" % src.count("\n"))

bundle(os.path.join(ROOT, "build", "eier", "KebabEier.luau"), "KebabEier",
       [("BAU", "Bau.luau"), ("EIER", "Eier.luau")], EIER)
mit_tieren = os.path.exists(os.path.join(M, "Tiere.luau"))
if mit_tieren:
    bundle(os.path.join(ROOT, "build", "tiere", "KebabTiere.luau"), "KebabTiere",
           [("BAU", "Bau.luau"), ("TIERE", "Tiere.luau")], TIERE)

env = dict(os.environ, RUNNER="modelle.luau")
r = subprocess.run(["node", "run.mjs", "alle" if mit_tieren else "eier"], cwd=SIM, env=env)
if r.returncode != 0:
    sys.exit("Simulation fehlgeschlagen")
if "--ohne-bilder" not in sys.argv:
    subprocess.run(["node", os.path.join(ROOT, "tools", "vorschau", "fotos.mjs")], check=True)
