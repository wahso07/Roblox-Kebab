# Analyse der angehängten Dateien (Master-Runde)

Alle Dateien wurden mit einem **eigenen Parser** gelesen (`tools/rbx_export_xml.py` bzw. das Analyse-Skript). Dabei wird **nichts aus den Dateien ausgeführt**. Gelesen wurden die Objekt-Hierarchie, alle Eigenschaften und alle Skripte als Text. Was hier steht, wurde tatsächlich ausgelesen.

**Was ich nicht konnte:**
- **3D-Meshes, Texturen und Animationen ansehen.** Sie liegen nicht in den Dateien, sondern auf den Roblox-Servern. Gespeichert ist dort nur ein Verweis wie `rbxassetid://…`, und der Download verlangt eine Anmeldung (Test: HTTP 401). Größen, Farben und IDs sind bekannt, das **Aussehen nicht**. Deshalb gibt es von den neuen Modellen **keine Bilder**.
- **Animationen fremder Konten abspielen.** Roblox spielt nur Animationen ab, die dem Besitzer des Spiels (oder seiner Gruppe) gehören. Animations-IDs aus fremden Dateien funktionieren im eigenen Spiel in der Regel nicht.

## Übersicht

| Datei | Inhalt (gezählt) | Entscheidung |
|---|---|---|
| **Dino_Tycoon.rbxl** | 443.754 Objekte, 212 Skripte; Tycoon mit Dino-Gehegen, große Karte; Low-Poly-Natur-Meshes (`Tree_01…07`, Pflanzen, Blumen, Steine, Gras), Laternen, ein 4×4-Auto (`SM_Veh_4x4_Car_01`), Jeep mit A-Chassis, NPC-Typen (Guest, Janitor …) | **Übernommen:** 5 Laubbäume, Hecke, 5 Pflanzen, 6 Blumen, 6 Steine/Stumpf, 2 Gras, Laterne. Ohne Skripte, als Asset-Bibliothek. **Nicht übernommen:** Dinos (passen nicht zum Thema), Jeep/A-Chassis (fahrbares Auto mit vielen Skripten; der Verkehr im Spiel fährt ohne Physik), NPC-Modelle (brauchen eigene Animationen, siehe oben). |
| **$40 Pet System.rbxl** (schon in der letzten Runde analysiert) | Pet-Paket mit vielen Pet-Modellen (je 1 MeshPart mit Textur) | **Übernommen:** die 11 passenden Pets (Dog, Cat, Fox, Penguin, Unicorn, Whale, Turtle, Phoenix, Dragon, Lion, Squid → Krake) sind jetzt **direkt in der Place-Datei**. Man muss nichts mehr hineinziehen. |
| **PetSystemWithEggHatching.rbxl** | 932 Objekte, 62 Skripte: Ei-Ausbrüten, Inventar, **Craft Pets**, Handel, Codes, Glücks-Boost | **Idee übernommen, Code nicht:** „Craft“ (mehrere Pets → besseres Pet) ist die Grundlage der neuen **Pet-Schmiede**. Der Original-Code ist unsicher: Der Client schickt den Pet-Namen, der Server prüft weder Anzahl noch Besitz (`craftPet`), und `removeCraftPet` löscht jedes Pet, das der Client nennt. Neu und sicher umgesetzt in `KebabPets.fuse`. Die Pet-Modelle (Cat/Dog/„Huge“) sind dasselbe Mesh in anderer Farbe, deshalb nicht übernommen. |
| **Full_Pet_System.rbxm** | 540 Objekte, 22 Skripte: Ei-System, Handel, 8 animierte Pets (Bones + Animationen) | **Nicht übernommen:** Die Pets sind Meme-Figuren („Chimpanzini Bananini“ …) und passen nicht zu einem Döner-Spiel. Die Idle-Animationen gehören einem fremden Konto. 1-/3-Ei und Auto gibt es im Spiel schon. |
| **Wheel_Spin_System.rbxl** | 208 Objekte, 7 Skripte: Glücksrad | **Nicht übernommen:** Der Client bestimmt den Gewinn (`SpinEvent` mit Index), jeder könnte sich den besten Preis auszahlen. Ein Glücksrad kann später sicher nachgebaut werden. |
| **UPD-Bee-Masters-Simulator.rbxl** | 40.385 Objekte, 1.225 Skripte; verschleierte Ordnernamen, Knit-Framework, Admin-System „exe“ mit 575 Werkzeugen, HTTP-Anbindung an eine externe Datenbank (`RobaseService`) | **Nicht übernommen:** Das Projekt ist sehr eng mit seinem eigenen Framework verknüpft. Es enthält ein Admin-System und Code, der Daten an einen externen Server schickt. Beides gehört nicht ungeprüft in dein Spiel. Die Modelle sind auf Bienen und Welten zugeschnitten. |
| **Sell_Lemons_Decompile_2.rbxl** | dekompiliertes Spiel (siehe frühere Runde) | Weiterhin **nur als Referenz für Spielmechaniken**, kein Code und keine Assets übernommen. |

## Was jetzt im Spiel steckt

- **Asset-Bibliothek** (`build/KebabEmpire.rbxlx` → `ReplicatedStorage > KebabAssetOverrides`, zusätzlich einzeln als `build/KebabAssetLibrary.rbxmx`):
  - `Nature/Trees`: Tree_01, Tree_02, Tree_04, Tree_05, Tree_07. **Alle Bäume** der Welt werden daraus gebaut, mit zufälliger Größe und Drehung, manchmal mit einer Pflanze am Fuß.
  - `Nature/Flowers`: 6 Blumen. Die **Blumenbeete** verwenden sie statt der Kugel-Blüten.
  - `Nature/Plants`, `Rocks`, `Grass`, `Hedges`: liegen bereit; Pflanzen werden schon unter Bäume gesetzt.
  - `Props/LampPost`: **alle Straßenlaternen**. Das Licht schaltet sich nachts wie bisher ein.
  - `Pets`: 11 Pet-Modelle, die für die passenden Pets automatisch verwendet werden (Inventar, Folgen, Ei-Stand, Schlüpf-Animation).
- Ohne die Bibliothek, etwa wenn du nur die Skripte kopierst, sieht alles aus wie vorher. Der Code fällt dann auf die eingebauten Part-Modelle zurück.
- **Sicherheit:** Der Konverter lässt jedes Skript weg, und `KebabAssets` entfernt beim Einsetzen zusätzlich alle Skripte. Alle Teile sind verankert.

## Rechte

Du hast geschrieben, dass alle Dateien dir gehören. Zwei Punkte solltest du trotzdem selbst prüfen:
- Die Meshes mit dem Präfix `SM_…` (Hecke) stammen nach ihrem Namen aus einem kommerziellen Asset-Paket. Für die Nutzung braucht man eine gültige Lizenz.
- Die Mesh-IDs zeigen auf Assets im Roblox-Konto der Original-Ersteller. Wenn ein Asset dort gelöscht oder privat gestellt wird, verschwindet es auch in deinem Spiel.

## Wie man weitere Modelle hinzufügt

```
python3 -I tools/rbx_export_xml.py <datei.rbxl> <auswahl.json> assets/library/<name>.xml
python3 tools/build_place.py
```

`auswahl.json` ist eine Liste mit `path` (Pfad in der Datei), `name` (neuer Name) und `folder` (z. B. `Nature/Trees`). Beispiele liegen in `assets/library/*.selection.json`.
