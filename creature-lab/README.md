# Creature Lab – Evolution Project

Mobile-first Pixel-Kreaturensammler (Top-Down) mit Labor, Genetik, Zucht, Mutationen und Evolution.
TypeScript · Phaser 3 · Vite · LocalStorage. Die Spieloberfläche ist auf **Deutsch**.

## Starten

```bash
npm install
npm run dev          # Entwicklungsserver (http://localhost:5173)
npm test             # Logik-Tests (vitest)
npm run typecheck    # TypeScript strikt
npm run build        # Produktions-Build nach dist/ (statisch hostbar)
npm run build:single # Alles in einer einzigen HTML-Datei: dist-single/index.html
```

Browser-Test (Playwright und Chromium müssen installiert sein, der Dev-Server muss laufen):

```bash
npx vite --port 5199 &
node tests/e2e/smoke.mjs http://localhost:5199/ test-results
```

**Deploy:** Den Ordner `dist/` auf einen beliebigen statischen Host legen (GitHub Pages, Netlify, Vercel, itch.io).
Alternativ `dist-single/index.html` als einzelne Datei hochladen. Einen Server braucht das Spiel nicht.

## Steuerung

| Gerät | Bewegen | Interagieren | Menüs |
|---|---|---|---|
| Handy/Tablet | Joystick (links oder rechts, einstellbar) | Aktionsknopf | Tab-Leiste unten |
| Computer | WASD / Pfeiltasten / Klicken | E / Leertaste | Tasten 1–5, Esc schließt |

## Inhalte

- **5 Biome:** Grünes Tal, Glutberge, Frostgipfel, Kristallhöhlen und Schattenwald.
  - Jedes Biom hat eine eigene, deterministisch erzeugte Karte mit 9 benannten Gebieten.
  - Dazu kommen 3 versteckte Lichtungen mit Truhen, Ressourcenknoten und NPCs (Forscher und Trainer).
  - Ein Tag-Nacht-Zyklus bestimmt, welche Kreaturen erscheinen.
- **50 eigene Arten** in 6 Seltenheitsstufen (Gewöhnlich bis Mythisch), mit Familien von bis zu 3 Stufen.
- **Fangen:** Kämpfen, um zu schwächen, dann eine Kapsel werfen (4 Kapseltypen).
  - Die Fangchance hängt ab von KP, Seltenheit, Stufe, Mutation, Kapsel und Laborstufe.
- **Kämpfe:** rundenbasiert, 8 Elemente mit Typentabelle, 21 Fähigkeiten, Team aus 3 Kreaturen (erweiterbar auf 6), Trainerkämpfe.
- **Evolution:** nur nach ausdrücklicher Bestätigung. Mögliche Bedingungen sind:
  - Stufe und Material
  - Forschung
  - Gene
  - Biom
  - Tageszeit
- **Genetik:** diploide Gene für Kraft, Tempo, Abwehr, Element und Mutation.
  - Die Gene werden mit S–E bewertet.
  - Ein Zweitelement entsteht bei reinerbigen Element-Allelen.
- **Zucht:** Inkubatoren mit Wartezeit. Gene werden vererbt; mit späterer Forschung auch gezielt.
  - Spontane Mutationen sind möglich.
  - Kreaturen bekommen Generationen und einen Stammbaum.
- **5 Mutationen:** Kristall, Schatten, Gold, Uralt und Strahlend.
  - Jede hat eigene Farben, Details, Partikel und Werte-Boni.
  - Mutationen sind rezessiv. Ein Mutagen wirkt auf Träger.
- **Labor:** Forschung (17 Knoten), Zucht, Evolution, Mutation und Ausbau (8 Upgrades).
- **Fortschritt:**
  - 22 Hauptmissionen und tägliche Aufgaben
  - Herausforderungen pro Biom
  - Dex-Meilensteine und 14 Erfolge
  - Forscherstufe
- **Tutorial** mit Professorin Ivy: führt Schritt für Schritt durch die erste Sitzung und gibt danach einmalige Tipps.
- **Speichern:**
  - automatisch alle 15 s und beim Schließen
  - Versionierung, Prüfsumme, Backup-Slot, Validierung und Migration
  - Export und Import als Code (`CL1:…`)
  - Zurücksetzen mit Bestätigung
  - Schutz gegen doppelte Tabs
- **Grafik und Ton:** komplett prozedural erzeugte Pixelgrafik (keine externen Assets), synthetische Soundeffekte und Ambiente.

## Projektstruktur

```
src/
  game/         Spielzustand, Typen, Haupt-Spielobjekt (Uhr, Ticks, Ereignisse)
  config/       Daten: Arten, Biome, Elemente, Fähigkeiten, Mutationen, Forschung, Missionen, Balance
  genetics/     Gene, Vererbung, Bewertung
  creatures/    Werte, Erzeugung, XP – und der Pixel-Renderer (art.ts)
  catching/     Fangformel
  battles/      Kampfsystem
  evolution/    Evolutionsbedingungen
  breeding/     Zucht und Inkubatoren
  mutations/    Mutagen
  encounters/   Auswahl wilder Kreaturen
  research/  laboratory/  inventory/  missions/  collection/
  save/         Speichern, Laden, Migration, Export
  world/        Kartengenerator, Tilesets
  scenes/       Phaser-Weltszene
  ui/           DOM-Oberfläche: HUD, Menüs, Kampf, Tutorial, Titelbildschirm
  audio/        Soundeffekte
tests/          Logik-Tests (vitest) und Browser-Test (Playwright)
gallery.html    Übersicht aller Kreaturen-Sprites (Entwicklungswerkzeug)
```

Die Spiellogik ist von Phaser getrennt und als reine Funktionen getestet. Die Oberfläche läuft als DOM-Overlay über dem Canvas.

## Testbericht

- `npm test`: **22/22 Tests bestanden**. Abgedeckt sind:
  - Fangformel
  - Vererbung und rezessive Mutationen
  - Evolutionsbedingungen
  - Zucht und Inkubator
  - Kampf, Typentabelle und Forschung
  - Missionen
  - Speichern, Laden, Manipulationserkennung, Migration und Export/Import
  - Kartengenerator: Determinismus, Erreichbarkeit aller Gebiete, Tore und NPCs
- `npm run typecheck`: keine Fehler.
- Browser-Test `tests/e2e/smoke.mjs`: **bestanden**. Durchgespielt werden:
  - Titelbildschirm, Starterwahl und das komplette Tutorial
  - Bewegung per Tastatur, Begegnung, Kampf und Fang
  - alle Menüs
  - Zucht über die Oberfläche bis zum Schlüpfen
  - Evolution mit Bestätigung
  - Reisen in alle 5 Biome, Nacht
  - Speichern und Neuladen
  - Layouts auf iPhone, iPad, Desktop und im Querformat

## Bekannte Einschränkungen

- Speicherstände liegen nur im LocalStorage des Browsers. Es gibt keine Cloud-Synchronisation; zum Übertragen dient der Export-Code.
- Keine komponierte Musik: Es gibt synthetische Soundeffekte und ein abschaltbares Hintergrund-Ambiente.
- Die Kämpfe sind bewusst leicht gehalten. Es gibt keine Statuseffekte und keine Items im Kampf.
- Die Balance ist mit automatischen Tests und Durchläufen geprüft, aber nicht mit echten Spielern über lange Spielzeiten.
- In sehr alten Browsern ohne ES2020-Unterstützung läuft das Spiel nicht.
