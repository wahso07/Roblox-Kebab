# 🥙 Build a Kebab Empire – Roblox-Tycoon

Vom leeren Grundstück zum Dönerimperium: ein vollständiges Roblox-Tycoon-Spiel in Luau.
Die ganze Welt (Straßen, Kreisverkehr, Brunnen, Pet-Stände, vier Grundstücke, Berge, Bäume …) wird **per Script erzeugt** –
du musst in Studio nichts von Hand bauen, sondern nur die Scripts an die richtige Stelle legen
(am PC am einfachsten mit der fertigen Place-Datei, siehe Abschnitt 4).

![Übersicht](docs/bilder/01_uebersicht.png)

> **Hinweis zu den Bildern:** Sie stammen aus der Test-Simulation (three.js), nicht aus Roblox.
> Schriften auf Schildern, Licht und Partikel fehlen dort, die Berge sind einfache Kugeln. In Roblox ist das
> Terrain weich geformt und alle Schilder sind beschriftet.

| Brunnenplatz mit Pet-Ständen | Pet-Stand „Tierfreunde“ | Quiz-Stand |
|---|---|---|
| ![](docs/bilder/07_brunnenplatz.png) | ![](docs/bilder/08_petstand.png) | ![](docs/bilder/09_quizstand.png) |
| **Kreisverkehr & Kaufzentrum** | **Grundstückstor** | **Erster Dönerstand** |
| ![](docs/bilder/02_kreisverkehr.png) | ![](docs/bilder/03_tor.png) | ![](docs/bilder/04_doenerstand.png) |
| **Dönerladen (Stufe 2)** | **Voll ausgebautes Imperium** | **Hauptstraße** |
| ![](docs/bilder/04b_doenerladen.png) | ![](docs/bilder/05_imperium.png) | ![](docs/bilder/06_strasse.png) |

---

## Inhalt
1. [Was ist fertig?](#1-was-ist-fertig)
2. [Architektur](#2-architektur)
3. [Dateien – Name, Ort, Typ](#3-dateien--name-ort-typ)
4. [Einrichtung in Roblox Studio (PC)](#4-einrichtung-in-roblox-studio-pc)
5. [Einstellungen im Creator Dashboard](#5-einstellungen-im-creator-dashboard)
6. [Robux-Produkte einrichten (echte IDs eintragen)](#6-robux-produkte-einrichten-echte-ids-eintragen)
7. [Spielablauf, Stufen und Preise](#7-spielablauf-stufen-und-preise)
8. [Quests, Quiz, Pets, Level](#8-quests-quiz-pets-level)
9. [Wie wurde getestet? (ehrlich)](#9-wie-wurde-getestet-ehrlich)
10. [Checkliste: Was du in Studio selbst testen musst](#10-checkliste-was-du-in-studio-selbst-testen-musst)
11. [Anpassen & erweitern](#11-anpassen--erweitern)
12. [Fehlersuche](#12-fehlersuche)
13. [Anhang: Einrichtung auf dem iPad (Studio Lite)](#13-anhang-einrichtung-auf-dem-ipad-studio-lite)

---

## 1. Was ist fertig?

**Implementiert und in der Simulation getestet** (Details in Abschnitt 9):

| Bereich | Umsetzung |
|---|---|
| **Map** | Hauptstraße mit Markierungen, Zebrastreifen und Gehwegen; Nord-/Süd-Straße; **echter Kreisverkehr** mit erhöhter Mittelinsel; **mehrstöckiger Brunnen** (Wasser, Wasservorhänge, Fontäne, Licht); 4 Grundstücke à **600 × 500 Studs** mit Zaun und **„KEBAB EMPIRE“-Tor zur Straße**, asphaltierte Einfahrten; geschlossener **Bergring aus Terrain** mit Tunnelportalen; ~200 Bäume mit Stämmen; Bänke, Laternen (nachts an), Mülleimer, Blumenbeete; Kaufzentrum mit 4 Pavillons. |
| **Brunnenplatz (neu)** | Auf der Mittelinsel rund um den Brunnen: **4 Pet-Stände** (Tierfreunde, Wilde Gefährten, Food-Pets, Legenden) mit gestreiftem Vordach, beidseitigem Schild, Lichterkette, Licht, Pflanzen, Sockeln in Seltenheitsfarbe und **sich drehenden Ausstellungs-Pets**; über jedem Pet eine Anzeige *für dich persönlich* (Preis / 🔒 ab Stufe X / ✔ Gekauft / ✅ Ausgerüstet); **Quiz-Stand** mit Tafel und Pult. Alle Stände haben einen ProximityPrompt (Taste **E** bzw. Antippen), der das passende Menü öffnet. Der Spawn, der Ring und die Wege bleiben frei (per Test geprüft). |
| **Grafik (neu)** | Fahrzeuge in 5 Typen (Limousine, Kleinwagen, Transporter, Taxi, Pickup) mit Scheiben, Säulen, Felgen, Scheinwerfern, Rücklichtern, Grill, Spiegeln und Kennzeichen – im Straßenverkehr, auf dem Parkplatz und am Drive-In; Hallen mit Fassadendetails, Fenstern, Eingängen, Vordächern; Lager mit Regalen und Paletten; Lieferwagen mit Details. Kunden-NPCs mit vielen Farbpaletten (Haut, Haare, Kleidung) und **Accessoires** (Mützen, Caps, Brillen, Rucksäcke …) aus Parts – keine externen Assets nötig. |
| **Grundstücke** | Max. 4 Spieler, jeder genau ein Grundstück (serverseitig); 5. Spieler wird höflich abgewiesen; Grundstück wird beim Verlassen freigegeben und aufgeräumt. |
| **Tutorial** | Begrüßung, **3D-Pfeil** + Zielmarkierung zum eigenen Grundstück, erster Stand, erster Verkauf, erstes Upgrade, Abschluss. Wird gespeichert – erscheint **nur einmal**. |
| **Kunden & Verkauf** | NPC-Kunden kommen über den Gehweg, stellen sich an, bestellen, bezahlen, gehen. Verkauf per gehaltenem Knopf mit **Server-Cooldown und Entfernungsprüfung**. Mitarbeiter bedienen automatisch. |
| **Wirtschaft** | Geld nur serverseitig; 40 Kaufobjekte in 9 Stufen + 6 Upgrade-Linien; passives Einkommen; Lieferwagen-Touren. **Neu:** Erfahrungspunkte & Level (+1 % Einnahmen pro Level, max. +20 %), Pet-Boni (max. +25 %), Gesamtbonus gedeckelt auf +45 %. |
| **Mitarbeiter (neu)** | Team-Menü: jede Person mit ihrer **Aufgabe** (Schalter X oder Küche/Produktion/Fabrik …). Du kannst einstellen, wie viele an der **Theke** stehen und wie viele in der **Produktion** helfen (+8 % Produktion je Person) – oder „Automatisch“. Die Figuren auf dem Grundstück werden entsprechend umgestellt. |
| **Quests (neu)** | 20 Meilensteine (langfristig) + 5 wiederholbare Aufgaben, Fortschrittsbalken, „Abholen“-Knopf, Abzeichen am Menüknopf, Meldung bei Erfüllung. Siehe Abschnitt 8. |
| **Quiz (neu)** | 36 Fragen (leicht/mittel/schwer) zu Döner, Kochen, Wirtschaft und Allgemeinwissen, Multiple Choice, sofortige Rückmeldung mit Erklärung, Belohnung Geld + XP, Cooldown. Siehe Abschnitt 8. |
| **Pets (neu)** | 10 Pets in 5 Seltenheiten (Gewöhnlich bis Legendär), Freischaltung über die Unternehmensstufe, Kauf/Ausrüsten/Ablegen/Wechseln, bis zu 3 gleichzeitig, **folgen dir ruckelfrei** (laufen, hüpfen, der Drache fliegt), kleine Boni. Siehe Abschnitt 8. |
| **UI (neu gestaltet)** | Geldanzeige mit Münz-Symbol und Zähl-Animation, Einnahmen/s, Level-Balken, Stufen-Fortschritt; Menüleisten links/rechts mit großen Touch-Knöpfen: **Shop** (Gebäude, Maschinen, Mitarbeiter, Fahrzeuge, Deko, Upgrades mit Vorher→Nachher), **Team**, **Pets** (Meine Pets / Pet-Shop mit Preis, Seltenheit, Freischaltbedingung und 3D-Vorschau), **Aufgaben**, **Quiz**, **Robux**, **Übersicht** (alle 9 Stufen, Kennzahlen, Boni), **Heim**, **Optionen**. Abgerundete Panels mit Schatten und Farbverläufen, 3D-Knöpfe mit Drück-Effekt, Meldungen (Toasts), Tutorial-Hinweise. Automatische Skalierung (iPad ≈ 100 %, Handy quer ≈ 55 %), zusätzlich einstellbar; Roblox-Sicherheitsbereiche werden respektiert. |
| **Optionen** | Geld-Popups, Pfeil, Tag/Nacht, **Pets anderer Spieler anzeigen**, UI-Größe, Heim-Teleport, Tutorial überspringen, Speicherstatus. Werden gespeichert. |
| **Speichern** | DataStore mit Wiederholungen, Sitzungssperre, Autosave (2 min), Speichern beim Verlassen und Herunterfahren. **Ein fehlgeschlagener Ladevorgang führt nie zum Überschreiben.** Gespeichert werden jetzt auch XP, Quests, Quiz-Fortschritt, Pets und die Team-Einteilung. Alte Spielstände werden automatisch ergänzt. |
| **Robux** | Game Passes und Developer Products über die offiziellen APIs. **Es sind keine IDs erfunden** – solange die IDs `0` sind, zeigt der Robux-Shop „Noch nicht eingerichtet“. |

**Noch von dir einzurichten bzw. in echtem Roblox zu prüfen:** echte Robux-IDs (Abschnitt 6), Max. Spieler = 4 und API-Zugriff (Abschnitt 5), und die Punkte der Checkliste in Abschnitt 10 (Aussehen, Leistung, Touch-Bedienung auf deinen Geräten).

---

## 2. Architektur

```
ReplicatedStorage
├── KebabConfig            (ModuleScript)  Items, Upgrades, Stufen, Formeln, XP/Level, Robux-IDs
├── KebabPetConfig         (ModuleScript)  Pets, Seltenheiten, Stände, Bonus-Berechnung
├── KebabQuestConfig       (ModuleScript)  Meilensteine + wiederholbare Aufgaben
├── KebabPetModels         (ModuleScript)  baut die Pet-Modelle aus Parts (Server + Client)
└── KebabVehicleModels     (ModuleScript)  baut die Fahrzeuge aus Parts (Server + Client)
ServerScriptService
├── KebabMain              (Script)        Startpunkt, RemoteEvents, Spieler, Anfragen
├── KebabLayout            (ModuleScript)  zentrales Koordinatensystem
├── KebabParts             (ModuleScript)  Bau-Hilfsfunktionen
├── KebabWorld             (ModuleScript)  gesamte Map inkl. Pet-Ständen und Quiz-Stand
├── KebabStructures        (ModuleScript)  Gebäude, Maschinen, Fahrzeuge, Mitarbeiter
├── KebabPlots             (ModuleScript)  Grundstücke, Kauf-Pads, Wiederherstellung
├── KebabEconomy           (ModuleScript)  Geld, XP, Käufe, Upgrades, Boni, Team-Einteilung
├── KebabCustomers         (ModuleScript)  Kunden-NPCs, Schalter, Verkauf, Lieferwagen
├── KebabTutorial          (ModuleScript)  Tutorial-Schritte
├── KebabShop              (ModuleScript)  Kauf-Pads im Kaufzentrum
├── KebabMonetization      (ModuleScript)  Game Passes, Developer Products
├── KebabQuests            (ModuleScript)  Quest-Fortschritt und Abholen
├── KebabQuiz              (ModuleScript)  Quiz-Ablauf, Prüfung, Cooldown
├── KebabQuizData          (ModuleScript)  Fragen mit Lösungen (nur auf dem Server!)
├── KebabPets              (ModuleScript)  Pet-Kauf, Ausrüsten, Ablegen
└── KebabData              (ModuleScript)  DataStore: Laden, Speichern, Sperre
StarterPlayer
└── StarterPlayerScripts
    ├── KebabUIKit         (ModuleScript)  UI-Bausteine (Panels, Knöpfe, Balken, Skalierung)
    ├── KebabPanels        (ModuleScript)  alle Menüs (Shop, Team, Pets, Aufgaben, Quiz …)
    ├── KebabClient        (LocalScript)   HUD, Menüleisten, Tutorial, Meldungen
    ├── KebabWorldFX       (LocalScript)   Effekte: Spieße, Verkehr, Tag/Nacht, Pet-Ausstellung
    └── KebabPetFollow     (LocalScript)   eigene und fremde Pets folgen ihren Besitzern
```

* **Server entscheidet alles.** Der Client schickt höchstens eine ID („kaufe `fox`“, „hole Quest `m_stand` ab“, „Antwort Nr. 2“). Preise, Voraussetzungen, Belohnungen und richtige Quiz-Antworten kennt nur der Server.
* Alle Anfragen laufen über **eine** RemoteFunction (`KebabRemotes > Request`) mit Rate-Limit (8/s) und Typprüfung. Die **Remotes legt `KebabMain` selbst an** – nichts von Hand erstellen.
* **Pets:** Der Server setzt am Spieler nur das Attribut `EquippedPets` (z. B. `"dog,cat"`). Jeder Client baut die Modelle selbst und lässt sie folgen → kein Netzwerkverkehr pro Frame, kein Ruckeln. Pets sind verankert und ohne Kollision (blockieren niemanden), die Bodenhöhe kommt per Raycast (kein Versinken).
* Gebäude werden aus dem Spielstand **aufgebaut**, nicht dupliziert. Alle Positionen kommen aus `KebabLayout`.

---

## 3. Dateien – Name, Ort, Typ

Der Name in Studio muss **genau** so heißen wie in der Spalte „Name in Studio“ (ohne `.luau`). Groß-/Kleinschreibung beachten!
Mit der fertigen Place-Datei oder Rojo (Abschnitt 4) liegt alles automatisch richtig.

| Name in Studio | Typ | Ort | Datei im Repository | Zeilen |
|---|---|---|---|---|
| `KebabConfig` | ModuleScript | ReplicatedStorage | [`src/ReplicatedStorage/KebabConfig.luau`](src/ReplicatedStorage/KebabConfig.luau) | 664 |
| `KebabPetConfig` 🆕 | ModuleScript | ReplicatedStorage | [`src/ReplicatedStorage/KebabPetConfig.luau`](src/ReplicatedStorage/KebabPetConfig.luau) | 129 |
| `KebabQuestConfig` 🆕 | ModuleScript | ReplicatedStorage | [`src/ReplicatedStorage/KebabQuestConfig.luau`](src/ReplicatedStorage/KebabQuestConfig.luau) | 105 |
| `KebabPetModels` 🆕 | ModuleScript | ReplicatedStorage | [`src/ReplicatedStorage/KebabPetModels.luau`](src/ReplicatedStorage/KebabPetModels.luau) | 286 |
| `KebabVehicleModels` 🆕 | ModuleScript | ReplicatedStorage | [`src/ReplicatedStorage/KebabVehicleModels.luau`](src/ReplicatedStorage/KebabVehicleModels.luau) | 148 |
| `KebabMain` | **Script** | ServerScriptService | [`src/ServerScriptService/KebabMain.server.luau`](src/ServerScriptService/KebabMain.server.luau) | 313 |
| `KebabLayout` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabLayout.luau`](src/ServerScriptService/KebabLayout.luau) | 223 |
| `KebabParts` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabParts.luau`](src/ServerScriptService/KebabParts.luau) | 352 |
| `KebabWorld` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabWorld.luau`](src/ServerScriptService/KebabWorld.luau) | 1038 |
| `KebabStructures` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabStructures.luau`](src/ServerScriptService/KebabStructures.luau) | 1270 |
| `KebabPlots` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabPlots.luau`](src/ServerScriptService/KebabPlots.luau) | 365 |
| `KebabEconomy` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabEconomy.luau`](src/ServerScriptService/KebabEconomy.luau) | 501 |
| `KebabCustomers` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabCustomers.luau`](src/ServerScriptService/KebabCustomers.luau) | 891 |
| `KebabTutorial` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabTutorial.luau`](src/ServerScriptService/KebabTutorial.luau) | 159 |
| `KebabShop` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabShop.luau`](src/ServerScriptService/KebabShop.luau) | 77 |
| `KebabMonetization` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabMonetization.luau`](src/ServerScriptService/KebabMonetization.luau) | 156 |
| `KebabQuests` 🆕 | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabQuests.luau`](src/ServerScriptService/KebabQuests.luau) | 310 |
| `KebabQuiz` 🆕 | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabQuiz.luau`](src/ServerScriptService/KebabQuiz.luau) | 207 |
| `KebabQuizData` 🆕 | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabQuizData.luau`](src/ServerScriptService/KebabQuizData.luau) | 127 |
| `KebabPets` 🆕 | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabPets.luau`](src/ServerScriptService/KebabPets.luau) | 135 |
| `KebabData` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabData.luau`](src/ServerScriptService/KebabData.luau) | 472 |
| `KebabUIKit` 🆕 | ModuleScript | StarterPlayer › StarterPlayerScripts | [`src/StarterPlayerScripts/KebabUIKit.luau`](src/StarterPlayerScripts/KebabUIKit.luau) | 337 |
| `KebabPanels` 🆕 | ModuleScript | StarterPlayer › StarterPlayerScripts | [`src/StarterPlayerScripts/KebabPanels.luau`](src/StarterPlayerScripts/KebabPanels.luau) | 951 |
| `KebabClient` | **LocalScript** | StarterPlayer › StarterPlayerScripts | [`src/StarterPlayerScripts/KebabClient.client.luau`](src/StarterPlayerScripts/KebabClient.client.luau) | 717 |
| `KebabWorldFX` | **LocalScript** | StarterPlayer › StarterPlayerScripts | [`src/StarterPlayerScripts/KebabWorldFX.client.luau`](src/StarterPlayerScripts/KebabWorldFX.client.luau) | 539 |
| `KebabPetFollow` 🆕 | **LocalScript** | StarterPlayer › StarterPlayerScripts | [`src/StarterPlayerScripts/KebabPetFollow.client.luau`](src/StarterPlayerScripts/KebabPetFollow.client.luau) | 246 |

🆕 = neu in dieser Version. **Achtung:** `KebabUIKit` und `KebabPanels` sind **ModuleScripts**, die direkt **neben** `KebabClient` in `StarterPlayerScripts` liegen müssen (der Client lädt sie mit `script.Parent`).

Sonst brauchst du **keine** Objekte von Hand anzulegen: Welt, Remotes, NPC-Vorlagen und Kollisionsgruppen erzeugt das Spiel selbst.

---

## 4. Einrichtung in Roblox Studio (PC)

**Variante A – fertige Place-Datei (empfohlen):**
1. [`build/KebabEmpire.rbxlx`](build/KebabEmpire.rbxlx) herunterladen (auf GitHub: Datei öffnen → „Download raw file“).
2. Roblox Studio → *Datei → Öffnen* (bzw. *Open from File*) → `KebabEmpire.rbxlx`. Alle **26 Scripts** liegen am richtigen Ort.
3. Einmal **Play** (F5) drücken und prüfen, dass im *Output*-Fenster keine roten Fehler stehen (Warnungen zum Speichern sind in Studio normal, siehe Abschnitt 5).
4. *Datei → Publish to Roblox* → neue Experience anlegen. Erst danach funktionieren DataStores und Robux-Produkte.
5. Nach eigenen Code-Änderungen im Repository die Datei neu erzeugen: `python3 tools/build_place.py`.

**Variante B – Rojo (wenn du im Code-Editor weiterentwickeln willst):** Rojo-Plugin in Studio installieren, im Repository-Ordner `rojo serve` starten (Projektdatei `default.project.json`) und im Plugin auf *Connect* klicken. Änderungen an den `.luau`-Dateien landen dann sofort in Studio.

**Variante C – von Hand:** Für jede Zeile der Tabelle in Abschnitt 3 im Explorer beim richtigen Dienst *+ → Script/LocalScript/ModuleScript* einfügen, exakt umbenennen, Inhalt der Datei hineinkopieren.

**Empfohlene Studio-Einstellungen (alles optional):**
* `Workspace › StreamingEnabled` = **an** (bessere Leistung auf Handy/iPad; das Spiel kommt mit Streaming zurecht, Anzeigen werden alle paar Sekunden für nachgeladene Teile aktualisiert).
* `Players › CharacterAutoLoads` bleibt an. Eine vorhandene `Baseplate` und Standard-`SpawnLocation` entfernt/deaktiviert das Spiel automatisch.
* Zum Testen auf verschiedenen Bildschirmen: *Test → Device* (Geräte-Emulator) → z. B. „iPad“, „iPhone“, „Laptop“.
* Mehrspieler-Test: *Test → Clients and Servers → 2–4 Players → Start*.

---

## 5. Einstellungen im Creator Dashboard

Unter **create.roblox.com → Creations → deine Experience**:

1. **Maximale Spielerzahl = 4:** *Places → (dein Place) → Configure/Settings → Server Size / Maximum players* auf **4** setzen. (Zusätzlich schützt sich das Spiel selbst: ein 5. Spieler bekommt kein Grundstück und wird freundlich abgewiesen.)
2. **DataStores:** funktionieren in veröffentlichten Spielen automatisch. Zum Testen in Studio: *Home → Game Settings → Security → „Enable Studio Access to API Services“* einschalten. Ist das aus, meldet das Spiel ehrlich *„Speichern ist in dieser Umgebung nicht erlaubt …“* – spielen geht trotzdem, nur ohne Speichern.
3. **Spielstand-Name:** `KebabEmpire_PlayerData_v1` (in `KebabData` → `STORE_NAME`). Nicht ändern, sonst starten alle Spieler neu.
4. Optional: Genre, Symbolbild, Beschreibung, Altersfreigabe-Fragebogen (*Experience Questionnaire*) ausfüllen – Pflicht vor dem öffentlichen Veröffentlichen.

---

## 6. Robux-Produkte einrichten (echte IDs eintragen)

Alles ist **optional** – das Spiel ist ohne Robux vollständig schaffbar. Pets, Quests und Quiz gibt es **nur** für Spielgeld.

1. Experience veröffentlichen.
2. **Monetization → Passes** – drei Game Passes anlegen (Bild, Name, Preis setzen, „Item for sale“ aktivieren):
   *Goldener Dönerstand* (optisch), *Premium-Fuhrpark* (optisch), *Turbo-Grill* (15 % schnellere Zubereitung).
3. **Monetization → Developer Products** – drei Produkte anlegen: *Kleines Geldpaket*, *Großes Geldpaket*, *Feuerwerk*.
4. Die angezeigten **Zahlen-IDs** kopieren und in **`ReplicatedStorage › KebabConfig`** eintragen:

```lua
Config.GamePasses = {
	{ key = "GoldenStand",  id = 0, ... },   -- 0 durch die Game-Pass-ID ersetzen
	{ key = "PremiumFleet", id = 0, ... },
	{ key = "TurboGrill",   id = 0, ... },
}
Config.DevProducts = {
	{ key = "CashSmall", id = 0, ... },      -- 0 durch die Developer-Product-ID ersetzen
	{ key = "CashLarge", id = 0, ... },
	{ key = "Fireworks", id = 0, ... },
}
```
(Suche in Studio mit *Strg+F* nach `Config.GamePasses`.) Danach erneut veröffentlichen. Der Robux-Shop zeigt dann „Kaufen“ statt „Noch nicht eingerichtet“.

So arbeitet das Spiel dabei:
* Game Passes: `UserOwnsGamePassAsync` beim Beitritt + `PromptGamePassPurchaseFinished` nach dem Kauf.
* Developer Products: **nur** über `MarketplaceService.ProcessReceipt`, jede `PurchaseId` wird gemerkt (keine doppelte Gutschrift), `PurchaseGranted` erst nach erfolgreichem Speichern.
* Ein Client kann keinen Kauf per Remote auslösen; er kann nur das offizielle Roblox-Kauffenster öffnen.
* Käufe in Studio sind Testkäufe (es wird kein echtes Robux abgebucht).

---

## 7. Spielablauf, Stufen und Preise

**Ablauf:** Spawn am Brunnen → Begrüßung → Pfeil zum eigenen Grundstück → auf den grünen Baupunkt treten → erster Kunde → „Döner verkaufen“ halten → erstes Upgrade → weiter ausbauen. Zwischendurch: Quiz am Brunnen, Aufgaben abholen, Pets kaufen.

**Kaufen:** Gebäude über Pads auf dem eigenen Grundstück, Maschinen/Mitarbeiter/Fahrzeuge/Deko über Pads im **Kaufzentrum**; alles zusätzlich im 🛒 **Shop-Menü**.

**Simulierter Fortschritt** ohne Quests/Quiz/Pets (`npm run balance`; mit Boni und Belohnungen geht es etwas schneller):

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

Alle Werte stehen in `src/ReplicatedStorage/KebabConfig.luau` (**Item-IDs nie umbenennen** – sie werden gespeichert).

---

## 8. Quests, Quiz, Pets, Level

### Quests (📜 Aufgaben)
* **Meilensteine** (20, einmalig): z. B. *Der erste Stand*, *Technik-Fan*, *Bester Freund* (erstes Pet), *Döner-Experte* (5 Quizfragen), *Restaurantbesitzer*, *Millionär*, *Pet-Sammler*, *Dönerkaiser* (Stufe 9). Fortschritt kommt aus gespeicherten Statistiken – auch alte Spielstände bekommen sofort ihren Fortschritt.
* **Wiederholbare Aufgaben** (5): *Dönerschicht* (X verkaufen), *Persönlicher Service* (X selbst bedienen), *Umsatzziel*, *Wissensdurst* (Quiz), *Volle Produktion* (ab Stufe 5). Ziel und Belohnung wachsen mit deinem Unternehmen.
* **Regeln (serverseitig):** Fortschritt zählt nur durch echte Server-Ereignisse (Verkauf, Einnahme, richtige Quizantwort). Belohnung gibt es pro Erfüllung **genau einmal** (erst wird „abgeholt“ gespeichert, dann bezahlt). Eine Runde startet neu, **erst nachdem** sie abgeholt wurde **und** 5 Minuten vergangen sind (`QuestConfig.RepeatCooldown`). Der Menüknopf zeigt die Zahl abholbarer Aufgaben.

### Quiz (❓ am Brunnen oder im Menü)
* 36 Fragen in 3 Schwierigkeiten (🟢 leicht, 🟡 mittel, 🔴 schwer, 🎲 Zufall). Antworten werden vom Server gemischt; **der Client erfährt die richtige Antwort erst nach dem Antworten**.
* Sofortige Rückmeldung (grün/rot), Erklärung, Belohnung: Geld (wächst mit deinem Einkommen: 45/90/180 Sekunden Einnahmen, mindestens $100/$250/$600) + XP (15/25/40).
* **Gegen Farming:** 20 s Cooldown nach jeder Antwort (gespeichert, gilt auch nach Rejoin), Antworten unter 1,5 s werden abgelehnt, Zeitlimit 90 s, keine „Neu würfeln“-Möglichkeit, **jede Frage wird nur einmal mit Geld belohnt**. Sind alle beantwortet, gibt es einen Übungsmodus (nur 5 XP).
* Neue Fragen: in `ServerScriptService › KebabQuizData` ergänzen (`id` eindeutig, `correct` = Nummer der richtigen Antwort).

### Pets (🐾)
| Pet | Seltenheit | Preis | ab Stufe | Bonus | Stand |
|---|---|---|---|---|---|
| Bello der Hund | Gewöhnlich | $750 | 1 | +2 % Einnahmen | Tierfreunde |
| Mimi die Katze | Gewöhnlich | $900 | 1 | +2 % Einnahmen, +3 % XP | Tierfreunde |
| Hoppel der Hase | Ungewöhnlich | $3.500 | 2 | +3 % Einnahmen, +5 % XP | Tierfreunde |
| Pommi die Pommes | Ungewöhnlich | $4.500 | 2 | +4 % Einnahmen, +5 % Quests | Food-Pets |
| Fuchsi der Fuchs | Selten | $20.000 | 3 | +5 % Einnahmen, +5 % XP | Wilde Gefährten |
| Döni der Spieß | Selten | $30.000 | 4 | +6 % Einnahmen, +10 % Quests | Food-Pets |
| Bambus der Panda | Episch | $250.000 | 5 | +8 % Einnahmen, +10 % XP | Wilde Gefährten |
| Ayri die Ayran-Flasche | Episch | $600.000 | 6 | +9 % Einnahmen, +15 % Quests | Food-Pets |
| Goldener Döner-Drache | Legendär | $8.000.000 | 8 | +12 % / +15 % XP / +20 % Quests | Legenden |
| Goldene Glückskatze | Legendär | $15.000.000 | 9 | +12 % / +10 % XP / +25 % Quests | Legenden |

* Bis zu **3 Pets gleichzeitig**. Boni sind gedeckelt (Einnahmen +25 %, XP +40 %, Quests +50 %; zusammen mit Level-Bonus max. +45 % Einnahmen).
* Kaufen/Ausrüsten im Menü oder direkt am Stand (Prompt „Ansehen & kaufen“). Gesperrte Pets zeigen „🔒 ab Stufe X“.
* Alle Prüfungen (Stufe, Geld, Besitz, Maximum) auf dem Server; Besitz und Auswahl werden gespeichert.
* Pets anderer Spieler lassen sich in den Optionen ausblenden (eigene bleiben sichtbar).

### Level / XP
XP gibt es für Verkäufe, Quiz und Quests. Jedes Level bringt +1 % Einnahmen (max. +20 %). Level und Balken stehen unter der Geldanzeige.

---

## 9. Wie wurde getestet? (ehrlich)

Ich konnte **nicht in echtem Roblox** spielen. Stattdessen:

1. **Typprüfung** aller Dateien mit dem offiziellen Luau-Analyzer gegen Roblox-API-Definitionen (luau-lsp) – keine echten Typfehler (nur Hinweise wie ungenutzte Variablen).
2. **Laufzeit-Simulation** (`tests/simulation`): eine nachgebaute Roblox-Umgebung mit virtueller Zeit, die die **echten** Spieldateien ausführt (Server, alle drei LocalScripts und die UI-Module) und **jede gesetzte Eigenschaft, Klasse und jeden Enum-Wert gegen die Roblox-API prüft**. Aktueller Stand: **0 Fehler, 0 fehlgeschlagene Prüfungen**. Geprüft u. a.:
   - Weltaufbau; Tore/Schilder zur Straße; Bänke; Bäume; kein Z-Fighting; Bergring; **Pet-Stände und Quiz-Stand liegen auf der Insel, außerhalb des Brunnenbeckens, überschneiden keine Laternen/Bänke/Beete und blockieren den Spawn nicht**.
   - Tutorial, Kunden, Verkauf, Cooldown, Rate-Limit, Bot-Spiel über 40 Minuten, danach alle 40 Objekte und alle Upgrades.
   - **UI:** alle Menüknöpfe links/rechts öffnen genau ein Panel; in jedem Panel werden alle Knöpfe gedrückt (Tabs, Kaufen, Ausrüsten, Quiz-Schwierigkeit, Optionen …) – ohne Fehler; jedes Panel schließt mit ✕; Shop-Terminal, Pet-Stand und Quiz-Stand öffnen das richtige Menü.
   - **Quests:** Meilenstein abholen (Geld gutgeschrieben), kein zweites Abholen, unfertige/unbekannte/ungültige IDs abgelehnt; wiederholbare Runde: Fortschritt nur über Server-Ereignis, Abholen genau einmal, kein Neustart vor Ablauf der Wartezeit, Neustart danach; Stufe-5-Aufgabe gesperrt.
   - **Quiz:** Lösung wird nicht an den Client geschickt; offene Frage kann nicht neu gewürfelt werden; zu schnelle Antwort abgelehnt; ungültige Auswahl abgelehnt; richtige Antwort → Geld + XP + Erklärung; Cooldown greift; falsche Antwort → richtige Lösung angezeigt, keine Belohnung; alle Fragen belohnt → Übungsmodus ohne Geld; Zeitlimit.
   - **Pets:** gesperrtes Pet abgelehnt, unbekanntes abgelehnt, ohne Geld abgelehnt, Kauf zieht genau den Preis ab, Auto-Ausrüsten, kein Doppelkauf, fremdes (nicht gekauftes) Pet nicht ausrüstbar, Ablegen entfernt Bonus, Wechseln, Maximum 3, alle Boni gedeckelt, alle 10 Modelle bauen; **Client:** Pets erscheinen neben dem Spieler, folgen nach einem 30-Studs-Sprung weich nach, liegen nicht unter dem Boden, alle Teile verankert ohne Kollision; „fremde Pets ausblenden“ lässt eigene sichtbar; Stand-Anzeige zeigt „Ausgerüstet“.
   - **Team-Einteilung:** ungültige Werte abgelehnt, alle in die Küche, zurück auf automatisch.
   - **Speichern:** Verlassen/Wiederkommen – Gebäude, **Pets (Besitz + Auswahl), Quest-Abholungen, Quiz-Fortschritt, XP und Einstellungen** wiederhergestellt; 4-Spieler-Limit; fremde Pads wirkungslos; DataStore-Ausfall überschreibt nichts; Studio ohne API; Sitzungssperre; Speichern beim Herunterfahren; Developer-Product-Quittung ohne doppelte Gutschrift.
3. **Bilder** oben: aus der Simulation exportiert und mit three.js gerendert.

Die Tests haben echte Fehler gefunden, die behoben sind – in dieser Version z. B.: UI-Knöpfe hätten in echtem Roblox einen Fehler ausgelöst (eigene Felder an einer Instanz), die Place-Datei/Rojo-Projekt enthielten die neuen ReplicatedStorage-Module nicht, eine Bank stand direkt vor dem Quiz-Pult.

Selbst ausführen (PC mit Node.js):
```bash
cd tests/simulation
npm install
npm run api       # Roblox-API-Definitionen laden (erzeugt api.luau)
npm test          # komplette Simulation (~1,5 min)
npm run balance   # Wirtschafts-Simulation
```

---

## 10. Checkliste: Was du in Studio selbst testen musst

Diese Punkte kann eine Simulation **nicht** beweisen – bitte einmal in Studio durchgehen:

| # | Test | Wie |
|---|---|---|
| 1 | Aussehen von Schriften, Licht, Terrain, Partikeln | Play (F5), über die Map laufen, Tag/Nacht abwarten (12 min pro Tag). |
| 2 | **iPad-/Handy-UI** | *Test → Device* → iPad, iPhone (quer), Laptop. Alle Menüs öffnen, Texte lesbar, nichts abgeschnitten. Notfalls in *Optionen* die UI-Größe anpassen. |
| 3 | Touch-Bedienung | Auf einem echten iPad/Handy über die Roblox-App (nach Veröffentlichen, privat lassen). |
| 4 | Quests | Stand bauen → *Aufgaben* → „Abholen“ → Geld steigt; zweiter Klick geht nicht. |
| 5 | Quiz richtig/falsch + Cooldown | Am Brunnen-Quiz-Stand eine Frage richtig, eine falsch beantworten; 20 s Wartezeit beobachten. |
| 6 | Pets | Bello kaufen → folgt dir; laufen, springen, Treppen, Rampen, Fahrbahn – er darf nicht im Boden stecken oder zittern. Stufe-3-Pet zeigt 🔒. |
| 7 | Speichern | API-Zugriff an (Abschnitt 5), spielen, Stop, wieder Play: Geld, Gebäude, Pets, Quests, Quiz bleiben. |
| 8 | Mehrspieler | *Test → Clients and Servers → 2–4 Players*: jeder eigenes Grundstück, eigene Pets sichtbar bei allen, fremde Pads/Quests unbeeinflusst. |
| 9 | Leistung | *View → Stats / MicroProfiler* (Strg+F6), besonders auf schwächeren Geräten; ggf. `StreamingEnabled` einschalten. |
| 10 | Robux | Nach Eintragen der IDs: Testkauf in Studio für jedes Produkt. |
| 11 | NPC-Laufanimation | Kunden nutzen die Roblox-Standardanimation `rbxassetid://507777826`; prüfen, ob sie lädt. |

---

## 11. Anpassen & erweitern

* **Preise/Wirkungen/neue Items:** `KebabConfig` → `Config.Items` (neue Gruppe: Bau-Funktion in `KebabStructures`, Zone + Pad-Position in `KebabLayout`).
* **Neue Pets:** Eintrag in `KebabPetConfig.Pets` (eindeutige `id`, `stall`) **und** eine Bau-Funktion in `KebabPetModels` (gleiche `id`). Max. 3 Pets pro Stand passen optisch gut.
* **Quests:** `KebabQuestConfig` – Meilensteine (`kind` = owned / stat / stage / staff / pets / category) oder wiederholbare Aufgaben (`event` = sale / serve / earn / quiz / produce).
* **Quizfragen:** `KebabQuizData` (nur Server).
* **Spielstand zurücksetzen (Test):** in `KebabData` den `STORE_NAME` ändern (z. B. `_v2`).

---

## 12. Fehlersuche

| Meldung / Problem | Lösung |
|---|---|
| `Infinite yield possible on ... WaitForChild("KebabXYZ")` | Datei fehlt oder ist falsch benannt/am falschen Ort (Tabelle in Abschnitt 3). Häufig: `KebabUIKit`/`KebabPanels` nicht neben `KebabClient`. |
| „Speichern ist in dieser Umgebung nicht erlaubt“ | Studio-API-Zugriff einschalten oder veröffentlicht testen (Abschnitt 5). |
| „Dein Spielstand konnte nicht geladen werden …“ | Roblox-DataStores gerade gestört. Später neu beitreten – der alte Spielstand bleibt unangetastet. |
| Keine UI sichtbar | `KebabClient` muss ein **LocalScript** in `StarterPlayerScripts` sein. |
| Robux-Shop zeigt „Noch nicht eingerichtet“ | IDs in `KebabConfig` sind noch `0` (Abschnitt 6). |
| Quiz: „Nächste Frage in … Sekunden“ | Gewollter Cooldown (20 s). |
| Pets anderer Spieler fehlen | *Optionen → Pets anderer Spieler anzeigen* einschalten. |
| Berge erscheinen erst nach ein paar Sekunden | Normal: Terrain wird beim Serverstart im Hintergrund erzeugt. |

---

## 13. Anhang: Einrichtung auf dem iPad (Studio Lite)

Wie Variante C in Abschnitt 4: jede Datei als passendes Objekt anlegen, exakt benennen, Inhalt einfügen (auf GitHub „Raw“ → alles kopieren; prüfen, dass die letzte Zeile mitkopiert wurde – bei Modulen `return …`). Falls `StarterPlayerScripts` fehlt, die drei LocalScripts **und** die beiden UI-ModuleScripts gemeinsam in `StarterGui` legen. Game Settings, die in Studio Lite fehlen, lassen sich im Creator Dashboard im Browser einstellen.
