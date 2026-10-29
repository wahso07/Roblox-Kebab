# 🥙 Build a Kebab Empire – Roblox-Tycoon

Vom leeren Grundstück zum Dönerimperium: ein vollständiges Roblox-Tycoon-Spiel in Luau.
Die ganze Welt (Straßen, Kreisverkehr, Brunnen, vier Grundstücke, Berge, Bäume …) wird **per Script erzeugt** –
du musst in Studio nichts von Hand bauen, sondern nur die Scripts an die richtige Stelle legen.

![Übersicht](docs/bilder/01_uebersicht.png)

> **Hinweis zu den Bildern:** Sie stammen aus der Test-Simulation (three.js), nicht aus Roblox.
> Schriften auf Schildern fehlen dort und die Berge sind dort einfache Kugeln. In Roblox ist das
> Terrain weich geformt und alle Schilder sind beschriftet.

| Kreisverkehr & Kaufzentrum | Grundstückstor | Erster Dönerstand |
|---|---|---|
| ![](docs/bilder/02_kreisverkehr.png) | ![](docs/bilder/03_tor.png) | ![](docs/bilder/04_doenerstand.png) |
| **Dönerladen (Stufe 2)** | **Voll ausgebautes Imperium** | **Hauptstraße** |
| ![](docs/bilder/04b_doenerladen.png) | ![](docs/bilder/05_imperium.png) | ![](docs/bilder/06_strasse.png) |

---

## Inhalt
1. [Was ist fertig?](#1-was-ist-fertig)
2. [Architektur](#2-architektur)
3. [Dateien – Name, Ort, Typ](#3-dateien--name-ort-typ)
4. [Einrichtung auf dem iPad (Roblox Studio Lite)](#4-einrichtung-auf-dem-ipad-roblox-studio-lite)
5. [Einrichtung am PC/Mac (schneller)](#5-einrichtung-am-pcmac-schneller)
6. [Einstellungen im Creator Dashboard](#6-einstellungen-im-creator-dashboard)
7. [Robux-Produkte einrichten](#7-robux-produkte-einrichten)
8. [Spielablauf, Stufen und Preise](#8-spielablauf-stufen-und-preise)
9. [Wie wurde getestet? (ehrlich)](#9-wie-wurde-getestet-ehrlich)
10. [Anpassen & erweitern](#10-anpassen--erweitern)
11. [Fehlersuche](#11-fehlersuche)

---

## 1. Was ist fertig?

| Bereich | Umsetzung |
|---|---|
| **Map** | Hauptstraße (Ost–West) mit doppelter gelber Mittellinie, gestrichelten Spurlinien, Randlinien, Zebrastreifen und breiten Gehwegen; Nord-/Süd-Straße; **echter ringförmiger Kreisverkehr** (befahrbarer Ring, erhöhte Mittelinsel mit Bordstein); **mehrstöckiger Brunnen** mit Wasser, Wasservorhängen, Fontäne (Partikel) und Licht; 4 Grundstücke à **600 × 500 Studs**; Zäune, große **Tore mit „KEBAB EMPIRE“-Schild zur Straße**; asphaltierte Einfahrten von der Straße bis tief ins Grundstück; geschlossener **Bergring aus Terrain** (grüne Vorberge, Felsberge, Schneekuppen) mit vier Tunnelportalen; ~200 Bäume mit sichtbaren Stämmen (Laub- und Nadelbäume); Parkbänke (echte Sitze, **zur Fahrbahn gedreht**), Laternen (nachts an), Mülleimer, Blumenbeete; Kaufzentrum mit 4 Pavillons. |
| **Grundstücke** | Max. 4 Spieler, jeder genau ein Grundstück (serverseitig, nie doppelt); 5. Spieler wird höflich abgewiesen; Grundstück wird beim Verlassen freigegeben und aufgeräumt; Besitzerschild am Tor. |
| **Tutorial** | Begrüßungsfenster („Los geht's“ / „Überspringen“), dynamischer **3D-Pfeil** + Zielmarkierung zum eigenen Grundstück, Bau des ersten Stands, erster Verkauf, erstes Upgrade, Abschlussfenster. Fortschritt wird gespeichert – erscheint **nur einmal**. |
| **Kunden & Verkauf** | NPC-Kunden kommen über den Gehweg, durch das Tor, stellen sich an, bestellen am Schalter, bezahlen und gehen wieder. Spawn-Cooldown, Obergrenzen pro Grundstück und Server, Geduld, Aufräumen. Verkauf per gedrückt gehaltenem Knopf **„Döner verkaufen“** (Dauer = Zubereitungszeit) mit **Server-Cooldown, Entfernungsprüfung** und nur bei wartendem Kunden. Mitarbeiter bedienen automatisch. |
| **Wirtschaft** | Geld nur serverseitig; Preise, Voraussetzungen und Wirkung nur aus der Server-Konfiguration; keine negativen Beträge, keine Doppelkäufe, Rate-Limit für Anfragen. 40 Kaufobjekte in 9 Stufen + 6 Upgrade-Linien (insgesamt 95 Upgrade-Stufen) für langfristige Ziele. Passives Einkommen aus Produktion, Fabrik, Filialen; Lieferwagen fahren echte Touren durch den Tunnel und bringen Lieferbonus. |
| **Gebäude** | Dönerstand (Spieß mit Heizwand, Theke, Markise, Menü) → Dönerladen (2 Schalter, Kühlschrank, Glasfront) → Restaurant (3 Schalter, Gastraum), Profiküche mit Fritteuse/Salatbar, Terrasse, Parkplatz mit Autos, Drive-In, Kühlhaus, Fleisch- und Brotproduktion mit Förderbändern, Fabrik mit Schornsteinen, Verpackung, Hochregallager, Laderampe mit Lieferwagen, Roller-Lieferzentrale, Bürohochhaus (HQ), Hubschrauberlandeplatz mit Hubschrauber, zwei Filialen, Großfabrik, goldenes Döner-Monument. Mitarbeiter stehen sichtbar an ihren Arbeitsplätzen. |
| **UI** | HUD (Geld mit Animation, Einnahmen/s, Stufe, Mitarbeiter, nächstes Ziel mit Fortschrittsbalken), Shop mit 6 Kategorien (Gebäude, Maschinen, Mitarbeiter, Fahrzeuge, Dekoration, Premium), Upgrade-Menü mit Vorher→Nachher-Werten, Übersicht mit Kennzahlen und allen 9 Entwicklungsstufen, Optionen (Geld-Popups, Pfeil, Tag/Nacht, UI-Größe, Heim-Teleport, Speicherstatus), Meldungen. Automatische Skalierung für iPad, Handy und PC, große Touch-Knöpfe, Roblox-Sicherheitsbereiche werden respektiert. |
| **Speichern** | DataStore mit Wiederholungen, Sitzungssperre (kein gleichzeitiges Schreiben zweier Server), Autosave (2 min), Speichern beim Verlassen und beim Herunterfahren. **Ein fehlgeschlagener Ladevorgang führt nie zum Überschreiben** – das Spiel sagt dem Spieler ehrlich, dass in dieser Sitzung nicht gespeichert wird. |
| **Robux** | Game Passes und Developer Products über die offiziellen APIs (`UserOwnsGamePassAsync`, `PromptGamePassPurchaseFinished`, `ProcessReceipt` mit Duplikatschutz und Bestätigung erst nach erfolgreichem Speichern). **Es sind keine IDs erfunden** – solange die IDs `0` sind, ist nichts kaufbar und der Premium-Tab zeigt „Noch nicht eingerichtet“. |

---

## 2. Architektur

```
ReplicatedStorage
└── KebabConfig            (ModuleScript)  Daten + Formeln, für Server UND Client
ServerScriptService
├── KebabMain              (Script)        Startpunkt, RemoteEvents, Spieler, Anfragen
├── KebabLayout            (ModuleScript)  zentrales Koordinatensystem
├── KebabParts             (ModuleScript)  Bau-Hilfsfunktionen (Parts, Schilder, Bäume, Bänke …)
├── KebabWorld             (ModuleScript)  erzeugt die gesamte Map
├── KebabStructures        (ModuleScript)  alle Gebäude, Maschinen, Fahrzeuge, Mitarbeiter
├── KebabPlots             (ModuleScript)  Grundstücksvergabe, Kauf-Pads, Wiederherstellung
├── KebabEconomy           (ModuleScript)  Geld, Käufe, Upgrades, passives Einkommen
├── KebabCustomers         (ModuleScript)  Kunden-NPCs, Schalter, Verkauf, Lieferwagen
├── KebabTutorial          (ModuleScript)  Tutorial-Schritte (serverseitig, gespeichert)
├── KebabShop              (ModuleScript)  Kauf-Pads im Kaufzentrum
├── KebabMonetization      (ModuleScript)  Game Passes, Developer Products
└── KebabData              (ModuleScript)  DataStore: Laden, Speichern, Sperre
StarterPlayer
└── StarterPlayerScripts
    ├── KebabClient        (LocalScript)   gesamte Benutzeroberfläche
    └── KebabWorldFX       (LocalScript)   rein optische Effekte (Spieße drehen, Verkehr, Tag/Nacht …)
```

* **Server entscheidet alles.** Der Client schickt höchstens eine Item-ID („kaufe `fryer`“). Ob das geht und was es kostet, prüft der Server.
* Die **RemoteEvents legt `KebabMain` selbst an** (`ReplicatedStorage > KebabRemotes`). Du musst keine Remotes von Hand erstellen.
* Gebäude werden aus dem Spielstand **aufgebaut**, nicht dupliziert: Jede Gebäudegruppe ist ein eigenes Model, das bei Änderungen ersetzt wird.
* Alle Positionen kommen aus `KebabLayout`. Die südlichen Grundstücke sind um 180° gedreht – dadurch zeigen **alle Tore automatisch zur Hauptstraße**.

---

## 3. Dateien – Name, Ort, Typ

Der Name in Studio muss **genau** so heißen wie in der Spalte „Name in Studio“ (ohne `.luau`). Groß-/Kleinschreibung beachten!

| Name in Studio | Typ | Ort (Dienst) | Datei im Repository | Zeilen |
|---|---|---|---|---|
| `KebabConfig` | ModuleScript | ReplicatedStorage | [`src/ReplicatedStorage/KebabConfig.luau`](src/ReplicatedStorage/KebabConfig.luau) | 620 |
| `KebabMain` | **Script** | ServerScriptService | [`src/ServerScriptService/KebabMain.server.luau`](src/ServerScriptService/KebabMain.server.luau) | 263 |
| `KebabLayout` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabLayout.luau`](src/ServerScriptService/KebabLayout.luau) | 223 |
| `KebabParts` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabParts.luau`](src/ServerScriptService/KebabParts.luau) | 352 |
| `KebabWorld` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabWorld.luau`](src/ServerScriptService/KebabWorld.luau) | 873 |
| `KebabStructures` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabStructures.luau`](src/ServerScriptService/KebabStructures.luau) | 1197 |
| `KebabPlots` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabPlots.luau`](src/ServerScriptService/KebabPlots.luau) | 365 |
| `KebabEconomy` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabEconomy.luau`](src/ServerScriptService/KebabEconomy.luau) | 377 |
| `KebabCustomers` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabCustomers.luau`](src/ServerScriptService/KebabCustomers.luau) | 806 |
| `KebabTutorial` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabTutorial.luau`](src/ServerScriptService/KebabTutorial.luau) | 159 |
| `KebabShop` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabShop.luau`](src/ServerScriptService/KebabShop.luau) | 77 |
| `KebabMonetization` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabMonetization.luau`](src/ServerScriptService/KebabMonetization.luau) | 156 |
| `KebabData` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabData.luau`](src/ServerScriptService/KebabData.luau) | 402 |
| `KebabClient` | **LocalScript** | StarterPlayer › StarterPlayerScripts | [`src/StarterPlayerScripts/KebabClient.client.luau`](src/StarterPlayerScripts/KebabClient.client.luau) | 1271 |
| `KebabWorldFX` | **LocalScript** | StarterPlayer › StarterPlayerScripts | [`src/StarterPlayerScripts/KebabWorldFX.client.luau`](src/StarterPlayerScripts/KebabWorldFX.client.luau) | 503 |

**Abhängigkeiten:** Alle Server-Module erwarten sich gegenseitig in `ServerScriptService` und `KebabConfig` in `ReplicatedStorage`. Fehlt eine Datei oder ist sie falsch benannt, steht in der Ausgabe *„Infinite yield possible on …WaitForChild("…")“* – dann den Namen prüfen.
Sonst brauchst du **keine** Objekte von Hand anzulegen: Welt, Remotes, NPC-Vorlagen und Kollisionsgruppen erzeugt das Spiel selbst.

---

## 4. Einrichtung auf dem iPad (Roblox Studio Lite)

Ich kenne die Oberfläche von Studio Lite nicht in jedem Detail und behaupte hier nichts, was ich nicht prüfen konnte. Die Schritte nutzen nur, was jedes Roblox Studio hat: den **Explorer**, das **Einfügen von Objekten** in einen Dienst und den **Script-Editor**.

1. **Neue, leere Experience** öffnen (Vorlage „Baseplate“ oder leer). Eine vorhandene `Baseplate` darfst du löschen – das Spiel baut seinen eigenen Boden. Die Standard-`SpawnLocation` ebenfalls löschen (das Spiel erzeugt einen Spawn am Brunnen).
2. Für **jede Zeile der Tabelle oben**:
   1. Im Explorer den Dienst auswählen (z. B. `ServerScriptService`).
   2. Objekt einfügen: den richtigen Typ wählen (**Script**, **LocalScript** oder **ModuleScript**).
   3. Umbenennen auf den exakten Namen (z. B. `KebabWorld`).
   4. Script öffnen, den vorhandenen Beispieltext (`print("Hello world!")`) **komplett löschen** und den Inhalt der Datei einfügen.
   - Tipp zum Kopieren auf dem iPad: Öffne die Datei hier auf GitHub, tippe auf **„Raw“**, dann *Alles auswählen → Kopieren*. Prüfe nach dem Einfügen, dass die **letzte Zeile** stimmt (bei Modulen immer `return …`) – lange Texte werden beim Kopieren sonst leicht abgeschnitten.
   - Reihenfolge ist egal, aber am einfachsten: zuerst `KebabConfig`, dann alle Module, zuletzt `KebabMain` und die beiden LocalScripts.
3. **Falls es `StarterPlayerScripts` in Studio Lite nicht gibt:** Lege `KebabClient` und `KebabWorldFX` als LocalScripts in **`StarterGui`** – dort laufen LocalScripts ebenfalls. (Die UI setzt `ResetOnSpawn = false`, das ist dafür vorbereitet.)
4. **Testen:** Spielen/Play drücken. Beim ersten Start werden die Berge einige Sekunden lang aufgebaut. In der Ausgabe dürfen Warnungen zum Speichern stehen (siehe Abschnitt 6) – das ist im Test normal.
5. **Veröffentlichen** (Publish) – erst dann funktionieren DataStores (Speichern) und Robux-Produkte.

**Was in Studio Lite evtl. nicht geht und die Alternative:**

| Aufgabe | Alternative |
|---|---|
| Game Settings (API-Zugriff, max. Spieler) nicht erreichbar | Im **Creator Dashboard** im Browser einstellen (Abschnitt 6) – funktioniert auch auf dem iPad. |
| Lange Scripts lassen sich schlecht einfügen | Jede Datei ist eigenständig; zur Not Datei in zwei Hälften kopieren und im Editor direkt hintereinander einfügen. Alternativ einmalig am PC die fertige Place-Datei öffnen (Abschnitt 5). |
| `StreamingEnabled` (Leistung auf schwachen Geräten) | Optional. Am PC unter Workspace-Eigenschaften einschaltbar. Das Spiel funktioniert mit und ohne. |

---

## 5. Einrichtung am PC/Mac (schneller)

**Variante A – fertige Place-Datei:** [`build/KebabEmpire.rbxlx`](build/KebabEmpire.rbxlx) herunterladen
(nach Änderungen am Code neu erzeugen mit `python3 tools/build_place.py`).
In Roblox Studio *Datei → Öffnen* → `build/KebabEmpire.rbxlx` → veröffentlichen. Alle 15 Scripts liegen dann schon am richtigen Ort.

**Variante B – Rojo:** `rojo serve` im Repository-Ordner (Projektdatei `default.project.json`) und im Studio-Plugin verbinden.

---

## 6. Einstellungen im Creator Dashboard

Unter **create.roblox.com → Creations → deine Experience**:

1. **Maximale Spielerzahl = 4:** *Places → (dein Place) → Configure/Settings → Server Size / Maximum players* auf **4** setzen. Das Spiel schützt sich zusätzlich selbst: ein 5. Spieler bekommt kein Grundstück und wird mit einer freundlichen Meldung abgewiesen.
2. **DataStores:** Funktionieren in veröffentlichten Spielen automatisch. Zum Testen in Studio unter *Game Settings → Security → „Enable Studio Access to API Services“* einschalten.
   - Ist das aus, meldet das Spiel ehrlich: *„Speichern ist in dieser Umgebung nicht erlaubt …“* – du kannst trotzdem spielen, es wird nur nichts gespeichert.
3. Optional: *Communication/Chat* nach Wunsch; *Avatar* beliebig (das Spiel nutzt eigene NPCs).

---

## 7. Robux-Produkte einrichten

Alles ist **optional** – das Spiel ist ohne Robux vollständig schaffbar.

1. Experience veröffentlichen.
2. Im Creator Dashboard unter **Monetization → Passes** drei Game Passes anlegen:
   *Goldener Dönerstand* (optisch), *Premium-Fuhrpark* (optisch), *Turbo-Grill* (15 % schnellere Zubereitung).
3. Unter **Monetization → Developer Products** drei Produkte anlegen:
   *Kleines Geldpaket*, *Großes Geldpaket*, *Feuerwerk*.
4. Die **echten Zahlen-IDs** in `KebabConfig` eintragen (`Config.GamePasses` bzw. `Config.DevProducts`, jeweils `id = 0` ersetzen).

So arbeitet das Spiel dabei:
* Game Passes werden beim Beitritt mit `UserOwnsGamePassAsync` geprüft und nach einem Kauf über `PromptGamePassPurchaseFinished` sofort freigeschaltet.
* Developer Products laufen **nur** über `MarketplaceService.ProcessReceipt`. Jede `PurchaseId` wird im Spielstand gemerkt (keine doppelte Gutschrift). `PurchaseGranted` wird erst nach erfolgreichem Speichern zurückgegeben – fällt das Speichern aus, versucht Roblox es später erneut.
* Ein Client kann keinen Kauf per RemoteEvent auslösen; er kann nur das offizielle Roblox-Kauffenster öffnen.

---

## 8. Spielablauf, Stufen und Preise

**Ablauf:** Spawn am Brunnen → Begrüßung → Pfeil zum eigenen Grundstück → auf den grünen Baupunkt treten (oder „Bauen“ halten) → erster Kunde kommt → „Döner verkaufen“ an der Theke halten → erstes Upgrade kaufen → weiter ausbauen.
Wer das Tutorial kennt, startet beim nächsten Mal direkt auf dem eigenen Grundstück.

**Kaufen:** Gebäude über Pads auf dem eigenen Grundstück (draufstellen oder Knopf halten), Maschinen/Mitarbeiter/Fahrzeuge/Deko über Pads im **Kaufzentrum** am Kreisverkehr (nur Knopf halten, damit niemand versehentlich kauft). Alles ist zusätzlich im 🛒 **Shop-Menü** kaufbar. Wer im Kaufzentrum kauft, kauft immer **für sich selbst**.

**Simulierter Fortschritt** (Spieler bedient aktiv, kauft sinnvoll; Werte aus `tests/simulation/balance.luau`):

| Stufe | erreicht nach ca. |
|---|---|
| 2 Dönerladen | 11 min |
| 3 Profiküche | 33 min |
| 4 Restaurant | 1 h |
| 5 Produktion | 1,5 h |
| 6 Dönerfabrik | 3 h |
| 7 Lieferunternehmen | 4,2 h |
| 8 Unternehmenszentrale | 6,2 h |
| 9 Dönerimperium | 9,4 h |

Danach bleiben die Upgrade-Linien (Geheimrezept, Zubereitung, Werbung, Wartebereich, Schulung, Produktion) als Langzeitziele.

| Stufe | Objekt | Kategorie | Preis | Kauf-Pad |
|---|---|---|---|---|
| 1 | Erster Dönerstand | Gebäude | $100 | Grundstück |
| 1 | Leuchtreklame | Dekoration | $120 | Kaufzentrum |
| 1 | Zweiter Dönerspieß | Maschinen | $250 | Kaufzentrum |
| 1 | Soßen-Bar | Maschinen | $350 | Kaufzentrum |
| 1 | Erster Mitarbeiter | Mitarbeiter | $400 | Kaufzentrum |
| 2 | Dönerladen | Gebäude | $900 | Grundstück |
| 2 | Getränkekühlschrank | Maschinen | $1.200 | Kaufzentrum |
| 2 | Sitzterrasse | Gebäude | $1.800 | Grundstück |
| 2 | Zweiter Mitarbeiter | Mitarbeiter | $1.800 | Kaufzentrum |
| 2 | Blumenbeete | Dekoration | $900 | Kaufzentrum |
| 2 | Firmenflaggen | Dekoration | $3.000 | Kaufzentrum |
| 3 | Profiküche | Gebäude | $5.000 | Grundstück |
| 3 | Pommes-Fritteuse | Maschinen | $3.000 | Kaufzentrum |
| 3 | Salat- & Soßenstation | Maschinen | $4.000 | Kaufzentrum |
| 3 | Dritter Mitarbeiter | Mitarbeiter | $4.500 | Kaufzentrum |
| 3 | Lichterketten | Dekoration | $8.000 | Kaufzentrum |
| 4 | Großes Restaurant | Gebäude | $18.000 | Grundstück |
| 4 | Kundenparkplatz | Gebäude | $12.000 | Grundstück |
| 4 | Drive-In-Schalter | Gebäude | $18.000 | Grundstück |
| 4 | Vierter Mitarbeiter | Mitarbeiter | $15.000 | Kaufzentrum |
| 5 | Kühlhaus & Zutatenlager | Gebäude | $90.000 | Grundstück |
| 5 | Fleisch-Produktionslinie | Maschinen | $100.000 | Grundstück |
| 5 | Fladenbrot-Bäckerei | Maschinen | $90.000 | Grundstück |
| 5 | Produktionsleiter | Mitarbeiter | $75.000 | Kaufzentrum |
| 6 | Dönerfabrik | Gebäude | $600.000 | Grundstück |
| 6 | Förderbänder | Maschinen | $540.000 | Kaufzentrum |
| 6 | Verpackungsstation | Gebäude | $660.000 | Grundstück |
| 6 | Lagerhalle | Gebäude | $780.000 | Grundstück |
| 6 | Fabrikarbeiter | Mitarbeiter | $450.000 | Kaufzentrum |
| 7 | Laderampe | Gebäude | $2.000.000 | Grundstück |
| 7 | Lieferwagen | Fahrzeuge | $1.600.000 | Kaufzentrum |
| 7 | Zweiter Lieferwagen | Fahrzeuge | $2.600.000 | Kaufzentrum |
| 7 | Roller-Lieferzentrale | Gebäude | $3.000.000 | Grundstück |
| 8 | Unternehmenszentrale | Gebäude | $12.000.000 | Grundstück |
| 8 | Hubschrauberlandeplatz | Gebäude | $7.200.000 | Grundstück |
| 8 | Filiale Nord | Gebäude | $9.000.000 | Grundstück |
| 8 | Geschäftsführer | Mitarbeiter | $4.800.000 | Kaufzentrum |
| 9 | Filiale Süd | Gebäude | $31.500.000 | Grundstück |
| 9 | Großfabrik | Gebäude | $54.000.000 | Grundstück |
| 9 | Goldenes Döner-Monument | Dekoration | $108.000.000 | Grundstück |

Alle Werte stehen in `src/ReplicatedStorage/KebabConfig.luau` und können dort angepasst werden (**Item-IDs nie umbenennen** – sie werden gespeichert).

---

## 9. Wie wurde getestet? (ehrlich)

Ich konnte **nicht in echtem Roblox** spielen. Stattdessen:

1. **Typprüfung** aller Dateien mit dem offiziellen Luau-Analyzer gegen die echten Roblox-API-Definitionen (luau-lsp `globalTypes.d.luau`).
2. **Laufzeit-Simulation** (`tests/simulation`): eine nachgebaute Roblox-Umgebung in Luau mit virtueller Zeit. Sie führt die **echten** Spieldateien aus (Server und beide Client-Scripts) und prüft **jede gesetzte Eigenschaft, jede Klasse und jeden Enum-Wert gegen die Roblox-API**. Getestet wurden u. a.:
   - Weltaufbau ohne Fehler; Tore/Schilder zeigen zur Straße, Schilder nicht im Zaun, Einfahrten frei und mit der Straße verbunden; alle Bänke schauen zur Fahrbahn; alle Baumstämme stehen auf dem Boden; keine flimmernden (gleich hohen, überlappenden) Flächen; Bergring ohne Lücken; keine Berge/Hügel auf Grundstücken.
   - Tutorial komplett (Pfeil zeigt auf das richtige Pad, Stand erst nach Interaktion, Schritte gespeichert).
   - Kunden laufen bis zum Schalter, Verkauf nur nah genug, kein Doppelverkauf, Cooldown, Rate-Limit.
   - 13 Minuten Spiel mit einem Bot; danach **alle 40 Objekte und alle Upgrades gekauft** – jedes Gebäude wird gebaut, Mitarbeiterzahl = sichtbare Figuren, Lieferwagen fahren eine Tour und kehren zurück, Mitarbeiter verkaufen automatisch.
   - Verlassen/Wiederkommen (alles wiederhergestellt, Tutorial nicht erneut), 4-Spieler-Limit, fremde Pads wirkungslos, kein doppeltes Abbuchen, DataStore-Ausfall (es wird nichts überschrieben), Studio ohne API-Zugriff, Sitzungssperre eines anderen Servers, Speichern beim Herunterfahren, Developer-Product-Quittung (keine doppelte Gutschrift).
   - Alle Menü-Knöpfe und Shop-Tabs der UI durchgeklickt.
3. **Bilder** oben: aus der Simulation exportiert und mit three.js gerendert.

Die Simulation hat echte Fehler gefunden, die behoben sind (u. a. zu langsamer Spielstart, ein vorübergehender DataStore-Fehler wurde fälschlich als „Studio ohne API“ gewertet, Verkehrsanimation).

**Was nur in echtem Roblox geprüft werden kann:** Physik-Details der NPC-Bewegung (Treppenstufen, Kollisionen), das genaue Aussehen von Terrain/Schriften/Licht, die Leistung auf deinem iPad, das Laden der Roblox-Standard-Laufanimation (`rbxassetid://507777826`) für die Kunden. Falls Kunden irgendwo hängen bleiben, werden sie nach kurzer Zeit automatisch zum nächsten Wegpunkt versetzt – niemand bleibt dauerhaft stecken.

Selbst ausführen (PC mit Node.js):
```bash
cd tests/simulation
npm install
npm run api       # lädt die Roblox-API-Definitionen und erzeugt api.luau
npm test          # komplette Simulation
npm run balance   # Wirtschafts-Simulation (Zeit bis zu jeder Stufe)
```

---

## 10. Anpassen & erweitern

* **Preise/Wirkungen/neue Items:** `KebabConfig` → `Config.Items`. Ein neues Item braucht eine `group`; für eine neue Gruppe in `KebabStructures` eine Bau-Funktion in `Structures.Builders` und in `KebabLayout` eine Zone (`Layout.Zones`, `Layout.GroupZones`) plus Pad-Position (`Layout.PadPositions`).
* **Map-Maße:** alles in `KebabLayout` (Grundstücksgröße, Straßenbreite, Kreisverkehr, Kartengrenze).
* **Kundenandrang/NPC-Grenzen:** `Config.BaseSpawnInterval`, `Config.MinSpawnInterval`, `Config.MaxCustomersGlobal`.
* **Spielstand zurücksetzen (Test):** in `KebabData` den `STORE_NAME` ändern (z. B. `_v2`).

---

## 11. Fehlersuche

| Meldung / Problem | Lösung |
|---|---|
| `Infinite yield possible on ... WaitForChild("KebabXYZ")` | Datei fehlt oder ist falsch benannt/am falschen Ort (Tabelle in Abschnitt 3). |
| „Speichern ist in dieser Umgebung nicht erlaubt“ | Studio-API-Zugriff einschalten oder veröffentlicht testen (Abschnitt 6). |
| „Dein Spielstand konnte nicht geladen werden …“ | Roblox-DataStores gerade gestört. Später neu beitreten – dein alter Spielstand bleibt unangetastet. |
| Keine UI sichtbar | `KebabClient` muss ein **LocalScript** sein (nicht Script) in `StarterPlayerScripts` oder `StarterGui`. |
| Premium-Käufe „nicht verfügbar“ | IDs in `KebabConfig` sind noch `0` (Abschnitt 7). |
| Berge erscheinen erst nach ein paar Sekunden | Normal: das Terrain wird beim Serverstart im Hintergrund erzeugt. |

---

## 12. Eier und Haustiere (3D-Modelle)

| Eier | Tiere aus dem Goldenen Döner-Ei |
|---|---|
| ![](build/eier/vorschau/alle.png) | ![](build/tiere/vorschau/Ei5_Tiere.png) |

Fünf Eier mit je fünf Tieren – je höher das Ei, desto größer und krasser (Neon, Feuer, Partikel, Licht).
Die Eier **drehen sich im Spiel von selbst** (HingeConstraint-Motor am Sockel, kein Script) – in Studio
erst nach **Play** sichtbar.

| Ei | Tiere (Seltenheit) |
|---|---|
| Fladenbrot-Ei | Küken (G), Hase (G), Katze (U), Hund (U), Schaf (S) |
| Gewürz-Ei | Fuchs (G), Waschbär (G), Pinguin (U), Eule (S), Panda (E) |
| Grill-Ei | Wolf (G), Krokodil (U), Gorilla (S), Tiger (E), Feuer-Fuchs (L) |
| Lava-Ei | Lava-Echse (S), Eis-Wolf (S), Schatten-Panther (E), Kristall-Hirsch (L), Phönix (L) |
| Goldenes Döner-Ei | Goldener Löwe (E), Einhorn (L), Kraken (L), Drache (M), Döner-Drache (Geheim) |

**Einfügen in Studio:** `build/eier/KebabEier.rbxmx` bzw. `build/tiere/KebabTiere.rbxmx` herunterladen →
Rechtsklick auf *Workspace* → *Aus Datei einfügen…* (oder Datei ins Studio-Fenster ziehen).
Einzelne Modelle liegen daneben (z. B. `build/tiere/Drache.rbxmx`). Alternativ den Code aus
`build/eier/KebabEier.luau` / `build/tiere/KebabTiere.luau` in die **Befehlsleiste** einfügen.

Jedes Tier hat eine unsichtbare, verankerte **Wurzel** (PrimaryPart); alle Teile sind daran festgeschweißt –
ein Haustier-Script muss später nur die Wurzel bewegen. Die Namensschilder über den Tieren sind nur zur Ansicht.

**Ändern:** Quelltext in `modelle/` (`Bau.luau` Baukasten, `Eier.luau`, `Tiere.luau`), danach
`python3 tools/build_modelle.py` – baut die Modelle in der Simulation, prüft sie (Welds, Drehachse, NaN)
und schreibt `.rbxmx`, Befehlsleisten-Code und Vorschaubilder neu.
