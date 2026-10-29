# 🥙 Build a Kebab Empire – Roblox-Tycoon

Vom leeren Grundstück zum Dönerimperium: ein vollständiges Roblox-Tycoon-Spiel in Luau.
Die ganze Welt (Straßen, Kreisverkehr, Brunnen, Ei-Stationen, vier Grundstücke, Berge, Bäume …) wird **per Script erzeugt** –
du musst in Studio nichts von Hand bauen, sondern nur die Scripts an die richtige Stelle legen
(am PC am einfachsten mit der fertigen Place-Datei, siehe Abschnitt 4).

![Übersicht](docs/bilder/01_uebersicht.png)

> **Hinweis zu den Bildern:** Sie stammen aus der Test-Simulation (three.js), nicht aus Roblox.
> Schriften auf Schildern, Licht und Partikel fehlen dort, die Berge sind einfache Kugeln, NPC-Figuren sind grau
> (ohne Avatar-Kleidung). In Roblox ist das Terrain weich geformt und alle Schilder sind beschriftet.

| Brunnenplatz mit 4 Ei-Stationen | Basic-Egg-Station | Legendary-Egg-Station |
|---|---|---|
| ![](docs/bilder/07_brunnenplatz.png) | ![](docs/bilder/08_ei_basic.png) | ![](docs/bilder/08b_ei_legendary.png) |
| **Alle 20 Pets und 4 Eier** | **Elite-Egg-Station** | **Quiz-Stand** |
| ![](docs/bilder/10_pets_und_eier.png) | ![](docs/bilder/08c_ei_elite.png) | ![](docs/bilder/09_quizstand.png) |
| **Kreisverkehr & Kaufzentrum** | **Grundstückstor** | **Erster Dönerstand** |
| ![](docs/bilder/02_kreisverkehr.png) | ![](docs/bilder/03_tor.png) | ![](docs/bilder/04_doenerstand.png) |
| **Dönerladen (Stufe 2)** | **Voll ausgebautes Imperium** | **Hauptstraße** |
| ![](docs/bilder/04b_doenerladen.png) | ![](docs/bilder/05_imperium.png) | ![](docs/bilder/06_strasse.png) |
| **🆕 Bauplan-Hologramm am ersten Baupunkt** | **🆕 Bau-Animation: Teile fliegen heran (0,5 s nach dem Kauf)** | **🆕 Marktbesucher am Brunnen** |
| ![](docs/bilder/11_bauplan.png) | ![](docs/bilder/12_bauanimation.png) | ![](docs/bilder/13_marktbesucher.png) |
| **Stufen-Laternen entlang der Einfahrt** | **🆕 Neue Menüs im Cartoon-Stil (Shop)** | **🆕 Upgrades: „📍 Zum Feld“ statt Kaufknopf** |
| ![](docs/bilder/14_stufenlaternen.png) | ![](docs/bilder/15_ui_shop.png) | ![](docs/bilder/16_ui_upgrades.png) |
| **🆕 Runde Upgrade-Felder neben dem Laden** | **🆕 HUD & Menü-Kacheln** | **🆕 Tagesbonus-Fenster** |
| ![](docs/bilder/18_upgrade_felder.png) | ![](docs/bilder/19_ui_hud.png) | ![](docs/bilder/17_ui_tagesbonus.png) |

> **🆕 Zu den UI-Bildern:** Sie sind **keine Roblox-Screenshots**. Ein eigenes Werkzeug (`tests/simulation/guiexport.luau` + `uirender.html`) liest die **echten** UI-Objekte aus der Simulation aus (Positionen, Größen, Farben, Verläufe, Konturen, Texte) und baut sie im Browser nach – inklusive der Roblox-Regel, dass ein Farbverlauf die Hintergrund- und Textfarbe **multipliziert**. 3D-Vorschauen (ViewportFrames) erscheinen dort nur als „3D“-Platzhalter, Schriften sind Fredoka One/Montserrat statt der Roblox-Originale.

---

## Inhalt
1. [Was ist fertig?](#1-was-ist-fertig)
2. [Architektur](#2-architektur)
3. [Dateien – Name, Ort, Typ](#3-dateien--name-ort-typ)
4. [Einrichtung in Roblox Studio (PC)](#4-einrichtung-in-roblox-studio-pc)
5. [Einstellungen im Creator Dashboard](#5-einstellungen-im-creator-dashboard)
6. [Robux-Produkte einrichten (echte IDs eintragen)](#6-robux-produkte-einrichten-echte-ids-eintragen)
7. [Spielablauf, Stufen und Preise](#7-spielablauf-stufen-und-preise)
8. [Quests, Quiz, Eier & Pets, Level](#8-quests-quiz-eier--pets-level)
9. [🆕 Animationen, Tutorial & Spielgefühl](#9--animationen-tutorial--spielgefühl)
10. [🆕 Sounds & eigene Modelle (Creator Store)](#10--sounds--eigene-modelle-creator-store)
11. [Wie wurde getestet? (ehrlich)](#11-wie-wurde-getestet-ehrlich)
12. [Checkliste: Was du in Studio selbst testen musst](#12-checkliste-was-du-in-studio-selbst-testen-musst)
13. [Anpassen & erweitern](#13-anpassen--erweitern)
14. [Fehlersuche](#14-fehlersuche)
15. [Anhang: Einrichtung auf dem iPad (Studio Lite)](#15-anhang-einrichtung-auf-dem-ipad-studio-lite)
16. [🆕 Angehängte Dateien: geprüft, übernommen, abgelehnt](#16--angehängte-dateien-geprüft-übernommen-abgelehnt)

---

## 1. Was ist fertig?

**Implementiert und in der Simulation getestet** (Details in Abschnitt 11):

| Bereich | Umsetzung |
|---|---|
| **Map** | Hauptstraße mit Markierungen, Zebrastreifen und Gehwegen; Nord-/Süd-Straße; **echter Kreisverkehr** mit erhöhter Mittelinsel; **mehrstöckiger Brunnen** (Wasser, Wasservorhänge, Fontäne, Licht); 4 Grundstücke à **600 × 500 Studs** mit Zaun und **„KEBAB EMPIRE“-Tor zur Straße**, asphaltierte Einfahrten; geschlossener **Bergring aus Terrain** mit Tunnelportalen; ~200 Bäume mit Stämmen; Bänke, Laternen (nachts an), Mülleimer, Blumenbeete; Kaufzentrum mit 4 Pavillons. |
| **Brunnenplatz (neu)** | Auf der Mittelinsel rund um den Brunnen: **4 Ei-Stationen** (Basic, Premium, Elite, Legendary) mit runder Plattform und Leuchtrand, Sockel, **großem, schwebendem und sich drehendem Ei**, Licht und Funken, Infotafel (Preis, Freischaltung, alle 5 Pets mit Chance und Multiplikator, beidseitig lesbar), **5 Vorschau-Pets im Halbkreis** mit Chance darüber und eigener Deko je Preisniveau (Blumen → blaue Säulen → Kristalle → goldene Säulen mit Flammen und Lichtkegel). Über dem Ei steht *für dich persönlich* „🔒 ab Stufe X“ oder der Preis (grün, wenn bezahlbar). Dazu ein **Quiz-Stand**. Interaktion per ProximityPrompt (Taste **E** / Antippen). Spawn, Ring und Wege bleiben frei (per Test geprüft). |
| **Grafik (neu)** | Fahrzeuge in 5 Typen (Limousine, Kleinwagen, Transporter, Taxi, Pickup) mit Scheiben, Säulen, Felgen, Scheinwerfern, Rücklichtern, Grill, Spiegeln und Kennzeichen – im Straßenverkehr, auf dem Parkplatz und am Drive-In; Hallen mit Fassadendetails, Fenstern, Eingängen, Vordächern; Lager mit Regalen und Paletten; Lieferwagen mit Details. Kunden-NPCs mit vielen Farbpaletten (Haut, Haare, Kleidung) und **Accessoires** (Mützen, Caps, Brillen, Rucksäcke …) aus Parts – keine externen Assets nötig. |
| **Grundstücke** | Max. 4 Spieler, jeder genau ein Grundstück (serverseitig); 5. Spieler wird höflich abgewiesen; Grundstück wird beim Verlassen freigegeben und aufgeräumt. |
| **Spielstart & Tutorial (neu)** | Kompakte Begrüßung *„Dein eigenes Dönerimperium beginnt jetzt!“* mit **„Los geht's!“** → Blende → du stehst **direkt vor deinem ersten Baupunkt** (Pfeil, leuchtender Ring, Bauplan-Hologramm). Aktionsbasiert in 3 Schritten (bauen → erster Kunde kommt durchs Tor → verkaufen → verbessern) mit schmalem Hinweis-Banner, Fortschrittspunkten, Entfernung, „📍 Hinbringen“ und Tipps, falls man hängt. Erstes Geld fliegt sichtbar in die Geldanzeige, einmaliger **Startbonus $185** (reicht genau für das erste Upgrade-Feld). Wird gespeichert, erscheint **nur einmal**, jederzeit überspringbar. Details in Abschnitt 9. |
| **Animationen (neu)** | **Bau-Animation** für alle Gebäude, Maschinen, Erweiterungen, Lager, Fabriken und Deko: Die Teile **fliegen von dir aus im Bogen heran**, schweben kurz und **plumpsen gemeinsam an ihren Platz** (Staub, Funken, Lichtring, Banner mit Namen) – **nur nach erfolgreichem Server-Kauf**. Mehrere Käufe hintereinander klingen immer etwas höher. Pads reagieren beim Betreten, wackeln rot bei zu wenig Geld (mit Fehlbetrag), neue Pads steigen aus dem Boden. Mitarbeiter erscheinen mit Funkeln, Upgrades mit Funkenwelle, Stufenaufstieg mit großem Banner + Konfetti, Geld-Meilensteine, Quest-Belohnungen (Münzen fliegen zur Geldanzeige), Schiebetüren, Teleport mit Blende, Pets ploppen beim Ausrüsten auf. Übersicht in Abschnitt 9. |
| **Stand-Anzeige & NEU-Hinweise (neu)** | Über deiner Theke erscheint in der Nähe eine **Anzeige mit Verkaufswert pro Döner** (hüpft bei jedem Verkauf), Zubereitungszeit, Kundenandrang und dem Stand von **„Preis ⬆“ und „Tempo ⬆“** (Preis bzw. Fehlbetrag) – 🆕 gekauft wird auf den Upgrade-Feldern daneben. Wird ein neuer Kauf freigeschaltet, bekommt sein Pad einen **leuchtenden Umriss** und ein **„NEU!“-Zeiger** am Bildschirmrand zeigt die Richtung. Kannst du dir den nächsten Kauf länger als 12 s leisten, kommt ein kurzer Hinweis. |
| **Ziel-Karte (neu)** | Oben im HUD immer sichtbar: **nächster Meilenstein** aus dem bestehenden Quest-System (mit „🎁 Abholen“ direkt dort) und **nächster Kauf** mit Fortschrittsbalken und 📍-Wegweiser zum Pad. Drei neue frühe Meilensteine für schnelle Erfolgserlebnisse. Kein Quiz als Ziel. |
| **Lebendige Welt (neu)** | Mitarbeiter mit erkennbaren Tätigkeiten (bedienen, schneiden, Maschine, packen, tragen, Büro, Pause), Kunden jubeln/winken mit Döner in der Hand und werden sichtbar ungeduldig, **Marktbesucher** schlendern um den Brunnen und schauen sich Ei-Stationen und Quiz an, **Stufen-Laternen** entlang der Einfahrt (jede Stufe verändert sichtbar die Welt), Produktionsanzeige über der Fabrik, Pets springen bei Verkäufen vor Freude und setzen sich hin, wenn du stehst. |
| **Sounds & eigene Modelle (neu)** | Alle Soundeffekte zentral in `KebabSounds` (**leer – keine erfundenen IDs**, einfach eintragen). Pets, Eier und Autos lassen sich **ohne Code-Änderung** durch Modelle aus dem Creator Store ersetzen (`KebabAssetOverrides`, fremde Scripts werden automatisch entfernt). Abschnitt 10. |
| **🆕 Tagesbonus** | Knopf **🎁 Bonus** links (rotes Abzeichen, wenn etwas wartet): **7-Tage-Reihe** mit wachsender Belohnung (Geld nach deinem Einkommen + XP, Tag 7 am größten), Countdown bis zum nächsten Bonus. Einmal pro Kalendertag (UTC), Lücke = zurück auf Tag 1. Idee aus der angehängten Datei *DailyReward1.0*, aber **sicher neu programmiert** (dort war doppeltes Abholen möglich). Abschnitt 8. |
| **🆕 Pet-Paket & PBR-Texturen (optional)** | Die **Pet-Modelle aus dem „$40 Pet System“** lassen sich durch einfaches Hineinziehen des Pets-Ordners verwenden (11 passende Pets, z. B. Dog, Cat, Fox, Dragon, Phoenix; „Squid“ für die Krake). Das **Texturpaket „Stylized PBR Textures“** ersetzt – wenn es in *MaterialService* liegt – Gras, Fels, Erde, Sand, Pflaster und Baumrinde. Beides ist optional, ohne die Dateien sieht alles aus wie bisher. Abschnitt 10 und 16. |
| **🆕 Kaufen nur auf runden Bodenplatten** | Alles wird gekauft, indem du dich auf ein **rundes Feld am Boden** stellst – wie in klassischen Tycoons: Gebäude auf deinem Grundstück, Maschinen/Mitarbeiter/Fahrzeuge/Deko im Kaufzentrum und jetzt auch **alle 6 Upgrades** auf eigenen Feldern direkt neben der Theke (Geheimrezept, Tempo, Werbung, Wartebereich, Schulung, Produktion). Ein Upgrade-Feld kauft pro Betreten **eine Stufe**; für die nächste kurz heruntergehen (kein versehentliches Mehrfachkaufen). Die Felder haben eine dicke Kontur, einen Rand in der Kategoriefarbe, ein großes Symbol und ein Schild mit Name, Preis, Wirkung; der Knopf leuchtet **grün = kaufbar**, **rot = Geld fehlt** (mit Fehlbetrag). Die Menüs zeigen nur noch Infos und einen **„📍 Zum Feld“**-Wegweiser, die Stand-Anzeige über der Theke ebenfalls nur noch Infos. |
| **🆕 Neuer Look (bunter, kräftiger)** | UI im Cartoon-Stil wie in den Beispielbildern: **dicke schwarze Konturen**, kräftige Farbverläufe, runde Schrift (Fredoka One) mit Umriss, **quadratische Menü-Kacheln** mit großem Symbol, Karten in der Farbe ihrer Kategorie, grüne/blaue 3D-Knöpfe mit Glanz, rotes ✕. Welt: kräftigeres Gras und Wasser, **farbige Dächer** (statt grau), Pastell-Fassaden, **bunte Blütenbäume** (rosa, gold, orange), klarere Luft, stärkere Farbsättigung und etwas Bloom. |
| **Kunden & Verkauf** | NPC-Kunden kommen über den Gehweg, stellen sich an, bestellen, bezahlen, gehen. Verkauf per gehaltenem Knopf mit **Server-Cooldown und Entfernungsprüfung**. Mitarbeiter bedienen automatisch. |
| **Wirtschaft** | Geld nur serverseitig; 40 Kaufobjekte in 9 Stufen + 6 Upgrade-Linien; passives Einkommen; Lieferwagen-Touren. **Neu:** Erfahrungspunkte & Level (+1 % Einnahmen pro Level, max. +20 %) und **Pet-Multiplikator** (additiv, max. ×12) – siehe Abschnitt 8. |
| **Mitarbeiter (neu)** | Team-Menü: jede Person mit ihrer **Aufgabe** (Schalter X oder Küche/Produktion/Fabrik …). Du kannst einstellen, wie viele an der **Theke** stehen und wie viele in der **Produktion** helfen (+8 % Produktion je Person) – oder „Automatisch“. Die Figuren auf dem Grundstück werden entsprechend umgestellt. |
| **Quests (neu)** | 23 Meilensteine (langfristig) + 5 wiederholbare Aufgaben, Fortschrittsbalken, „Abholen“-Knopf, Abzeichen am Menüknopf, Meldung bei Erfüllung. Siehe Abschnitt 8. |
| **Quiz (neu)** | 36 Fragen (leicht/mittel/schwer) zu Döner, Kochen, Wirtschaft und Allgemeinwissen, Multiple Choice, sofortige Rückmeldung mit Erklärung, Belohnung Geld + XP, Cooldown. Siehe Abschnitt 8. |
| **Eier & Pets (neu)** | **Egg-Hatching-System:** 4 Eier (Basic, Premium, Elite, Legendary) mit je 5 Pets = **20 Pets**, feste Drop-Chancen 70 / 20 / 7 / 2,9 / **0,1 %**, **gewichtete Ziehung nur auf dem Server**, Einnahmen-Multiplikatoren ×1,05 bis ×5, mehrphasige Öffnungsanimation (Bestätigung → Schweben → Zittern → Öffnen → Ergebnis) mit Sonderphase für Epic/Legendary, Überspringen, Servermeldung bei Legendary, Inventar mit Einzelexemplaren (bis 150), Ausrüsten/Ablegen/Wechseln/Freilassen, „Beste ausrüsten“, 3 → 5 Pet-Plätze, Pets folgen in Formation (laufen, hüpfen, fliegen) mit Aura je Seltenheit. Siehe Abschnitt 8. |
| **UI (neu gestaltet)** | Geldanzeige mit Münz-Symbol und Zähl-Animation, Einnahmen/s, Level-Balken, Stufen-Fortschritt, **Ziel-Karte**; Menüleisten links/rechts mit großen Touch-Knöpfen: **Shop** (Gebäude, Maschinen, Mitarbeiter, Fahrzeuge, Deko, Upgrades mit Vorher→Nachher; empfohlener Kauf oben mit „⭐ Empfohlen“), **Upgrades** (direkt), **Team**, **Pets & Eier** (Eier mit 3D-Vorschau, allen 5 Pets, exakten Chancen und Multiplikatoren; Sammlung mit Mengenanzeige), **Aufgaben**, **Quiz**, **Robux**, **Übersicht** (alle 9 Stufen, Kennzahlen, Boni), **Heim** und **Markt** (Schnell-Teleport mit Blende), **Optionen**. Abgerundete Panels mit Schatten und Farbverläufen, 3D-Knöpfe mit Drück-Effekt, Meldungen (Toasts), Tutorial-Hinweise. Automatische Skalierung (iPad ≈ 100 %, Handy quer ≈ 55 %), zusätzlich einstellbar; Roblox-Sicherheitsbereiche werden respektiert. |
| **Optionen** | Geld-Popups, Pfeil, Tag/Nacht, **Pets anderer Spieler anzeigen**, **Effekte reduzieren**, **Soundeffekte**, **Meldungen über seltene Pets anderer**, UI-Größe, Heim-Teleport, Tutorial überspringen, Speicherstatus. Werden gespeichert. |
| **Speichern** | DataStore mit Wiederholungen, Sitzungssperre, Autosave (2 min), Speichern beim Verlassen und Herunterfahren. **Ein fehlgeschlagener Ladevorgang führt nie zum Überschreiben.** Gespeichert werden jetzt auch XP, Quests, Quiz-Fortschritt, **jedes Pet-Exemplar (ID, Pet, Ei, Seltenheit, Multiplikator)**, ausgerüstete Pets, Pet-Plätze, freigeschaltete Eier, entdeckte Pets, Zahl geöffneter Eier und die Team-Einteilung. Alte Spielstände werden automatisch ergänzt (Pets aus der Vorversion werden zu Exemplaren). |
| **Robux** | Game Passes und Developer Products über die offiziellen APIs. **Es sind keine IDs erfunden** – solange die IDs `0` sind, zeigt der Robux-Shop „Noch nicht eingerichtet“. |

**Noch von dir einzurichten bzw. in echtem Roblox zu prüfen:** echte Robux-IDs (Abschnitt 6), **Sound-IDs** (Abschnitt 10 – bisher ist alles stumm), Max. Spieler = 4 und API-Zugriff (Abschnitt 5), und die Punkte der Checkliste in Abschnitt 12 (Aussehen der Animationen, Leistung, Touch-Bedienung auf deinen Geräten). **Alles wurde nur in einer Simulation getestet, nicht in echtem Roblox Studio** (Abschnitt 11).

---

## 2. Architektur

```
ReplicatedStorage
├── KebabConfig            (ModuleScript)  Items, Upgrades, Stufen, Formeln, XP/Level, Robux-IDs
├── KebabPetConfig         (ModuleScript)  ZENTRALE Ei-/Pet-Konfiguration: Eier, Preise, Drop-Chancen, Multiplikatoren
├── KebabQuestConfig       (ModuleScript)  Meilensteine + wiederholbare Aufgaben
├── KebabPetModels         (ModuleScript)  baut 20 Pet- und 4 Ei-Modelle aus Parts (Server + Client)
├── KebabVehicleModels     (ModuleScript)  baut die Fahrzeuge aus Parts (Server + Client)
├── KebabSounds            (ModuleScript)  alle Sound-IDs an einer Stelle (leer = stumm), Abspielen
└── KebabAssets            (ModuleScript)  eigene Modelle (Creator Store) statt Part-Modellen einsetzen
ServerScriptService
├── KebabMain              (Script)        Startpunkt, RemoteEvents, Spieler, Anfragen
├── KebabLayout            (ModuleScript)  zentrales Koordinatensystem
├── KebabParts             (ModuleScript)  Bau-Hilfsfunktionen
├── KebabWorld             (ModuleScript)  gesamte Map inkl. Ei-Stationen und Quiz-Stand
├── KebabStructures        (ModuleScript)  Gebäude, Maschinen, Fahrzeuge, Mitarbeiter
├── KebabPlots             (ModuleScript)  Grundstücke, Kauf-Pads, Wiederherstellung
├── KebabEconomy           (ModuleScript)  Geld, XP, Käufe, Upgrades, Boni, Team-Einteilung
├── KebabCustomers         (ModuleScript)  Kunden-NPCs, Schalter, Verkauf, Lieferwagen
├── KebabTutorial          (ModuleScript)  Tutorial-Schritte, Start am Baupunkt, Startbonus
├── KebabAmbient           (ModuleScript)  Marktbesucher rund um den Brunnen
├── KebabDaily 🆕          (ModuleScript)  Tagesbonus (7-Tage-Reihe), sicher serverseitig
├── KebabMaterials 🆕      (ModuleScript)  optionale PBR-Texturen aus MaterialService
├── KebabShop              (ModuleScript)  Kauf-Pads im Kaufzentrum
├── KebabMonetization      (ModuleScript)  Game Passes, Developer Products
├── KebabQuests            (ModuleScript)  Quest-Fortschritt und Abholen
├── KebabQuiz              (ModuleScript)  Quiz-Ablauf, Prüfung, Cooldown
├── KebabQuizData          (ModuleScript)  Fragen mit Lösungen (nur auf dem Server!)
├── KebabPets              (ModuleScript)  Ei kaufen + gewichtete Ziehung, Inventar, Ausrüsten, Plätze, Multiplikator
└── KebabData              (ModuleScript)  DataStore: Laden, Speichern, Sperre
StarterPlayer
└── StarterPlayerScripts
    ├── KebabUIKit         (ModuleScript)  UI-Bausteine (Panels, Knöpfe, Balken, Skalierung)
    ├── KebabPanels        (ModuleScript)  alle Menüs (Shop, Team, Pets & Eier, Aufgaben, Quiz …)
    ├── KebabHatch         (ModuleScript)  Ei-Öffnung: Bestätigung, Animation, Ergebnis
    ├── KebabFX            (ModuleScript)  Animations-Baukasten: Bau-Animation, Partikel, Banner, Münzflug, Blende, NEU-Hinweise
    ├── KebabStandBoard    (ModuleScript)  Anzeige über der eigenen Theke: Verkaufswert, Stand der Upgrades
    ├── KebabClient        (LocalScript)   HUD, Ziel-Karte, Menüleisten, Tutorial, Meldungen, Banner
    ├── KebabWorldFX       (LocalScript)   Welt-Effekte: Bau-Animationen, Pads, Mitarbeiter, Türen, Spieße, Verkehr, Tag/Nacht
    └── KebabPetFollow     (LocalScript)   Pets folgen ihren Besitzern, Aus-/Abrüst-Animation, Freudensprung
```

* **Server entscheidet alles.** Der Client schickt höchstens eine ID („kaufe `fox`“, „hole Quest `m_stand` ab“, „Antwort Nr. 2“). Preise, Voraussetzungen, Belohnungen und richtige Quiz-Antworten kennt nur der Server.
* Alle Anfragen laufen über **eine** RemoteFunction (`KebabRemotes > Request`) mit Rate-Limit (8/s) und Typprüfung. Die **Remotes legt `KebabMain` selbst an** – nichts von Hand erstellen.
* **Eier:** Der Client schickt nur „öffne Ei `basic`“ + eine Anfrage-ID. Der Server prüft Ei, Stufe, Inventarplatz und Geld, bucht ab, zieht das Pet gewichtet und speichert es – erst danach zeigt der Client die Animation für genau dieses Ergebnis.
* **Pets:** Der Server setzt am Spieler nur das Attribut `EquippedPets` (z. B. `"dog,cat"`). Jeder Client baut die Modelle selbst und lässt sie folgen → kein Netzwerkverkehr pro Frame, kein Ruckeln. Pets sind verankert und ohne Kollision (blockieren niemanden), die Bodenhöhe kommt per Raycast (kein Versinken).
* Gebäude werden aus dem Spielstand **aufgebaut**, nicht dupliziert. Alle Positionen kommen aus `KebabLayout`.
* **Animationen laufen nur im Client** (kein Netzwerkverkehr pro Bild). Der Server schickt nur Ereignisse („Kauf erfolgreich“, „abgelehnt“, „Stufe erreicht“) und markiert bei einem Kauf die **neuen** Bauteile – was der Server nicht bestätigt, wird nie animiert.

---

## 3. Dateien – Name, Ort, Typ

Der Name in Studio muss **genau** so heißen wie in der Spalte „Name in Studio“ (ohne `.luau`). Groß-/Kleinschreibung beachten!
Mit der fertigen Place-Datei oder Rojo (Abschnitt 4) liegt alles automatisch richtig.

| Name in Studio | Typ | Ort | Datei im Repository | Zeilen |
|---|---|---|---|---|
| `KebabConfig` | ModuleScript | ReplicatedStorage | [`src/ReplicatedStorage/KebabConfig.luau`](src/ReplicatedStorage/KebabConfig.luau) | 713 |
| `KebabPetConfig` | ModuleScript | ReplicatedStorage | [`src/ReplicatedStorage/KebabPetConfig.luau`](src/ReplicatedStorage/KebabPetConfig.luau) | 184 |
| `KebabQuestConfig` | ModuleScript | ReplicatedStorage | [`src/ReplicatedStorage/KebabQuestConfig.luau`](src/ReplicatedStorage/KebabQuestConfig.luau) | 110 |
| `KebabPetModels` | ModuleScript | ReplicatedStorage | [`src/ReplicatedStorage/KebabPetModels.luau`](src/ReplicatedStorage/KebabPetModels.luau) | 778 |
| `KebabVehicleModels` | ModuleScript | ReplicatedStorage | [`src/ReplicatedStorage/KebabVehicleModels.luau`](src/ReplicatedStorage/KebabVehicleModels.luau) | 163 |
| `KebabSounds` | ModuleScript | ReplicatedStorage | [`src/ReplicatedStorage/KebabSounds.luau`](src/ReplicatedStorage/KebabSounds.luau) | 108 |
| `KebabAssets` | ModuleScript | ReplicatedStorage | [`src/ReplicatedStorage/KebabAssets.luau`](src/ReplicatedStorage/KebabAssets.luau) | 163 |
| `KebabMain` | **Script** | ServerScriptService | [`src/ServerScriptService/KebabMain.server.luau`](src/ServerScriptService/KebabMain.server.luau) | 359 |
| `KebabLayout` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabLayout.luau`](src/ServerScriptService/KebabLayout.luau) | 234 |
| `KebabParts` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabParts.luau`](src/ServerScriptService/KebabParts.luau) | 357 |
| `KebabWorld` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabWorld.luau`](src/ServerScriptService/KebabWorld.luau) | 1162 |
| `KebabStructures` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabStructures.luau`](src/ServerScriptService/KebabStructures.luau) | 1343 |
| `KebabPlots` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabPlots.luau`](src/ServerScriptService/KebabPlots.luau) | 688 |
| `KebabEconomy` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabEconomy.luau`](src/ServerScriptService/KebabEconomy.luau) | 539 |
| `KebabCustomers` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabCustomers.luau`](src/ServerScriptService/KebabCustomers.luau) | 1019 |
| `KebabTutorial` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabTutorial.luau`](src/ServerScriptService/KebabTutorial.luau) | 252 |
| `KebabAmbient` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabAmbient.luau`](src/ServerScriptService/KebabAmbient.luau) | 224 |
| `KebabShop` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabShop.luau`](src/ServerScriptService/KebabShop.luau) | 81 |
| `KebabMonetization` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabMonetization.luau`](src/ServerScriptService/KebabMonetization.luau) | 156 |
| `KebabQuests` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabQuests.luau`](src/ServerScriptService/KebabQuests.luau) | 319 |
| `KebabQuiz` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabQuiz.luau`](src/ServerScriptService/KebabQuiz.luau) | 207 |
| `KebabQuizData` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabQuizData.luau`](src/ServerScriptService/KebabQuizData.luau) | 127 |
| `KebabPets` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabPets.luau`](src/ServerScriptService/KebabPets.luau) | 414 |
| `KebabDaily` 🆕 | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabDaily.luau`](src/ServerScriptService/KebabDaily.luau) | 94 |
| `KebabMaterials` 🆕 | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabMaterials.luau`](src/ServerScriptService/KebabMaterials.luau) | 114 |
| `KebabData` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabData.luau`](src/ServerScriptService/KebabData.luau) | 563 |
| `KebabUIKit` | ModuleScript | StarterPlayer › StarterPlayerScripts | [`src/StarterPlayerScripts/KebabUIKit.luau`](src/StarterPlayerScripts/KebabUIKit.luau) | 408 |
| `KebabPanels` | ModuleScript | StarterPlayer › StarterPlayerScripts | [`src/StarterPlayerScripts/KebabPanels.luau`](src/StarterPlayerScripts/KebabPanels.luau) | 1153 |
| `KebabHatch` | ModuleScript | StarterPlayer › StarterPlayerScripts | [`src/StarterPlayerScripts/KebabHatch.luau`](src/StarterPlayerScripts/KebabHatch.luau) | 569 |
| `KebabFX` | ModuleScript | StarterPlayer › StarterPlayerScripts | [`src/StarterPlayerScripts/KebabFX.luau`](src/StarterPlayerScripts/KebabFX.luau) | 1215 |
| `KebabStandBoard` | ModuleScript | StarterPlayer › StarterPlayerScripts | [`src/StarterPlayerScripts/KebabStandBoard.luau`](src/StarterPlayerScripts/KebabStandBoard.luau) | 224 |
| `KebabClient` | **LocalScript** | StarterPlayer › StarterPlayerScripts | [`src/StarterPlayerScripts/KebabClient.client.luau`](src/StarterPlayerScripts/KebabClient.client.luau) | 1374 |
| `KebabWorldFX` | **LocalScript** | StarterPlayer › StarterPlayerScripts | [`src/StarterPlayerScripts/KebabWorldFX.client.luau`](src/StarterPlayerScripts/KebabWorldFX.client.luau) | 1109 |
| `KebabPetFollow` | **LocalScript** | StarterPlayer › StarterPlayerScripts | [`src/StarterPlayerScripts/KebabPetFollow.client.luau`](src/StarterPlayerScripts/KebabPetFollow.client.luau) | 463 |

🆕 = neu in dieser Version. **Achtung:** `KebabUIKit`, `KebabPanels`, `KebabHatch`, `KebabFX` und `KebabStandBoard` sind **ModuleScripts**, die direkt **neben** `KebabClient` in `StarterPlayerScripts` liegen müssen (die Client-Scripts laden sie mit `script.Parent`).

Sonst brauchst du **keine** Objekte von Hand anzulegen: Welt, Remotes, NPC-Vorlagen und Kollisionsgruppen erzeugt das Spiel selbst.

---

## 4. Einrichtung in Roblox Studio (PC)

**Variante A – fertige Place-Datei (empfohlen):**
1. [`build/KebabEmpire.rbxlx`](build/KebabEmpire.rbxlx) herunterladen (auf GitHub: Datei öffnen → „Download raw file“).
2. Roblox Studio → *Datei → Öffnen* (bzw. *Open from File*) → `KebabEmpire.rbxlx`. Alle **34 Scripts** liegen am richtigen Ort.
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

Alles ist **optional** – das Spiel ist ohne Robux vollständig schaffbar. Eier, Pets, Quests und Quiz gibt es **nur** für Spielgeld (keine Robux-Eier, keine gekauften Glücks-Boni).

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

**Ablauf:** Begrüßung → „Los geht's!“ bringt dich direkt vor deinen ersten Baupunkt → draufstellen, der Stand baut sich auf → der erste Kunde kommt durchs Tor → „Döner verkaufen“ halten → erstes Geld + Startbonus ($185) → 🆕 aufs grüne Feld **„💰 Geheimrezept“** neben der Theke treten (erstes Upgrade, Pfeil zeigt hin) → freies Spiel mit der Ziel-Karte. Zwischendurch: Quiz am Brunnen, Aufgaben abholen, ab Stufe 3 Eier öffnen; mit **🎪 Markt** und **🏠 Heim** springst du schnell hin und her.

**Kaufen (🆕 nur noch über Bodenplatten):** Gebäude über runde Felder auf dem eigenen Grundstück, Maschinen/Mitarbeiter/Fahrzeuge/Deko über Felder im **Kaufzentrum**, **Upgrades über 6 Felder auf dem Kundenplatz neben der Theke** (`Layout.UpgradePadPositions`, sichtbar sobald freigeschaltet, verschwinden bei Maximalstufe). Draufstellen kauft (oder Taste **E** / Antippen des Prompts). Das 🛒 **Shop-Menü** zeigt Preise, Wirkung und Fehlbetrag und bringt dich mit **„📍 Zum Feld“** per Pfeil hin – gekauft wird dort nicht mehr. Der Server prüft wie immer Geld, Voraussetzungen und Besitzer (fremde Felder sind wirkungslos).

**Simulierter Fortschritt** ohne Quests/Quiz/Eier (`npm run balance`). Mit Eiern siehe Abschnitt 8 (Balancing):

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

---

## 8. Quests, Quiz, Eier & Pets, Level

### Quests (📜 Aufgaben)
* **Meilensteine** (23, einmalig): z. B. *Der erste Stand*, 🆕 *Die ersten Kunden* (5 Döner verkaufen), 🆕 *Erste Einnahmen* ($500 verdient), 🆕 *Besser als gestern* (erste Verbesserung), *Technik-Fan*, *Bester Freund* (erstes Ei geöffnet), *Döner-Experte* (5 Quizfragen), *Restaurantbesitzer*, *Millionär*, *Pet-Sammler* (5 verschiedene Pets entdeckt), *Dönerkaiser* (Stufe 9). Fortschritt kommt aus gespeicherten Statistiken – auch alte Spielstände bekommen sofort ihren Fortschritt.
* **Wiederholbare Aufgaben** (5): *Dönerschicht* (X verkaufen), *Persönlicher Service* (X selbst bedienen), *Umsatzziel*, *Wissensdurst* (Quiz), *Volle Produktion* (ab Stufe 5). Ziel und Belohnung wachsen mit deinem Unternehmen.
* **Regeln (serverseitig):** Fortschritt zählt nur durch echte Server-Ereignisse (Verkauf, Einnahme, richtige Quizantwort). Belohnung gibt es pro Erfüllung **genau einmal** (erst wird „abgeholt“ gespeichert, dann bezahlt). Eine Runde startet neu, **erst nachdem** sie abgeholt wurde **und** 5 Minuten vergangen sind (`QuestConfig.RepeatCooldown`). Der Menüknopf zeigt die Zahl abholbarer Aufgaben.

### Quiz (❓ am Brunnen oder im Menü)
* 36 Fragen in 3 Schwierigkeiten (🟢 leicht, 🟡 mittel, 🔴 schwer, 🎲 Zufall). Antworten werden vom Server gemischt; **der Client erfährt die richtige Antwort erst nach dem Antworten**.
* Sofortige Rückmeldung (grün/rot), Erklärung, Belohnung: Geld (wächst mit deinem Einkommen: 45/90/180 Sekunden Einnahmen, mindestens $100/$250/$600) + XP (15/25/40).
* **Gegen Farming:** 20 s Cooldown nach jeder Antwort (gespeichert, gilt auch nach Rejoin), Antworten unter 1,5 s werden abgelehnt, Zeitlimit 90 s, keine „Neu würfeln“-Möglichkeit, **jede Frage wird nur einmal mit Geld belohnt**. Sind alle beantwortet, gibt es einen Übungsmodus (nur 5 XP).
* Neue Fragen: in `ServerScriptService › KebabQuizData` ergänzen (`id` eindeutig, `correct` = Nummer der richtigen Antwort).

### Eier & Pets (🥚 / 🐾)

**Ablauf:** Ei-Station am Brunnen antippen (oder Menü *Pets → Eier öffnen*) → Ei wählen → Bestätigungsfenster mit Preis und allen 5 Pets samt exakter Chance → „Kaufen & öffnen“ → **Server prüft und zieht** → Animation → Ergebnis → „Ausrüsten“, „Nochmal“ oder „Schließen“.

| Ei | Preis | Freischaltung | Common 70 % | Uncommon 20 % | Rare 7 % | Epic 2,9 % | Legendary 0,1 % |
|---|---|---|---|---|---|---|---|
| **Basic Egg** (Wiesen-Ei) | $15.000 | Stufe 3 | Bello der Welpe ×1,05 | Mimi die Halstuch-Katze ×1,1 | Koch-Hoppel ×1,2 | Flammenfuchs ×1,35 | Goldene Glückskatze ×1,6 |
| **Premium Egg** (Imbiss-Ei) | $500.000 | Stufe 6 | Pommi die Pommes ×1,15 | Ayri die Ayran-Flasche ×1,25 | Döni der Spieß ×1,4 | Wok-Meister Panda ×1,7 | Soßen-Krake Sultan ×2,2 |
| **Elite Egg** (Kristall-Ei) | $8.000.000 | Stufe 8 | Kristall-Igel ×1,3 | Frost-Pinguin ×1,5 | Eulen-Magier ×1,8 | Kristall-Einhorn ×2,3 | Sternenwal ×3,2 |
| **Legendary Egg** (Kosmos-Ei) | $250.000.000 | Stufe 9 | Lava-Schildkröte ×1,6 | Robo-Wachhund ×2 | Phönix ×2,6 | Goldener Döner-Drache ×3,5 | Sonnenkaiser Leo ×5 |

* **Drop-Chancen** sind als ganzzahlige Gewichte von 10.000 hinterlegt (7000 / 2000 / 700 / 290 / 10) – Summe exakt 100 %, keine Rundungsfehler. Das Modul prüft beim Start, dass jedes Ei genau 5 Pets hat, die Seltenheiten in Reihenfolge sind, die Summe 100 % ergibt und seltenere Pets stärker sind. Die Chancen stehen an der Station, im Menü und im Bestätigungsfenster.
* **Seltenheit ≠ Stärke:** Die Seltenheit bestimmt nur die Chance; der Multiplikator steht separat in der Konfiguration. In jedem Ei ist das seltenste Pet das stärkste, und jedes teurere Ei ist in jeder Seltenheit stärker als das vorherige.
* **Verrechnung mehrerer Pets (additiv, nicht exponentiell):** `Pet-Multiplikator = 1 + Σ (Multiplikator − 1)` über alle ausgerüsteten Pets, **höchstens ×12**. Beispiel: ×1,5 + ×1,2 + ×1,1 → ×1,8 (nicht ×1,98). Er wirkt **einmal** auf alle Geschäftseinnahmen (Verkaufspreis und Produktion): `Einnahmen = Basis × (1 + Level-Bonus) × Pet-Multiplikator`. Quest-, Quiz- und Robux-Belohnungen werden nicht multipliziert.
* **Pet-Plätze:** 3 frei; 4. Platz $1,5 Mio. (ab Stufe 6), 5. Platz $60 Mio. (ab Stufe 8). „⭐ Beste ausrüsten“ wählt automatisch die stärksten.
* **Inventar:** jedes gezogene Pet ist ein eigenes Exemplar mit ID; Duplikate erlaubt und im Menü mit Anzahl zusammengefasst. Maximal 150 Exemplare (DataStore-Größe); „Freilassen“ (mit Bestätigung) schafft Platz. Ein Fusionssystem gibt es **nicht** (bewusst nicht halb eingebaut).
* **Sicherheit:** Ziehung nur auf dem Server (`Random`, Gewichte aus der Server-Kopie der Konfiguration). Der Client schickt nur Ei-ID und Anfrage-ID. Geprüft werden: gültiges Ei, Stufe, Inventarplatz, Geld (Abbuchen + Ziehen ohne Unterbrechung), nur eine Ziehung gleichzeitig pro Spieler, Rate-Limit. Eine **wiederholte Anfrage-ID** liefert das alte Ergebnis ohne neue Abbuchung (keine Doppelzahlung, keine Gratis-Ziehung). Ausrüsten/Ablegen/Freilassen nur für eigene Exemplare.
* **Animation (KebabHatch):** Phase 1 Bestätigung → 2 Ei schwebt in die Mitte, Hintergrund dunkelt ab → 3 Zittern wird stärker, Lichtblitze, Funken (Stärke nach Ei-Stufe, nicht nach Ergebnis) → bei **Epic/Legendary** zusätzliche Phase, in der das Ei in der Seltenheitsfarbe glüht → 4 weißer Blitz, Funkenexplosion, Pet erscheint → 5 Ergebnis mit Name, Seltenheit, Multiplikator, Chance, „NEU!“, Strahlenkranz in Seltenheitsfarbe. **Legendary:** stärkere Explosion, goldener Farbton, Kamera-Zoom, eigener Sound (falls eingetragen), große Meldung „🌟 LEGENDÄR!“ und eine Servermeldung an die anderen Spieler (abschaltbar). Dauer ca. 3–4,5 s; **„Überspringen“** oder Antippen jederzeit. **„Effekte reduzieren“** kürzt die Animation und spart Partikel/Lichter auch bei den folgenden Pets.
* **Sounds:** Es sind **keine Sound-IDs eingetragen** (ich erfinde keine). Eigene IDs jetzt zentral in `ReplicatedStorage › KebabSounds` eintragen (`hatchShake`, `hatchCrack`, `hatchReveal`, `hatchEpic`, `hatchLegendary`), siehe Abschnitt 10. Ohne IDs läuft alles stumm.
* **Pets folgen:** Formation für bis zu 5 Pets hinter dem Spieler, weiches Nachziehen, Laufhüpfer, fliegende Pets (Krake, Eule, Wal, Phönix, Drache) schweben, Bodenhöhe per Raycast, verankert ohne Kollision. Aura-Ringe (Epic/Legendary) pulsieren, Heiligenschein bei Legendary.
* 🆕 **Pet-Animationen:** Beim **Ausrüsten** ploppt das Pet mit Funken in seiner Seltenheitsfarbe auf (wächst von klein auf groß), beim **Ablegen** schrumpft es, dreht sich, steigt auf und verschwindet. Pets, die bleiben, werden dabei nicht neu erzeugt (kein Flackern). Nach einem **eigenen Verkauf** machen deine Pets einen Freudensprung mit Drehung; stehst du still, **setzen sie sich** und schauen sich um.

**Balancing** (`npm run balance-eggs`, Spieler steckt ab Stufe 3 ein Viertel seines Einkommens in Eier):

| Stufe | ohne Eier | mit Eiern | Pet-Multiplikator |
|---|---|---|---|
| 4 Restaurant | 59 min | 68 min | ×1,05 |
| 6 Dönerfabrik | 3 h | 2,9 h | ×1,75 |
| 8 Unternehmenszentrale | 6,2 h | 4,9 h | ×2,25 |
| 9 Dönerimperium | 9,4 h | 6,4 h | ×3,8 (am Ende ×4,2) |

Eier lohnen sich spürbar, machen Käufe und Upgrades aber nicht bedeutungslos. Die Vorlagewerte aus der Aufgabe (bis ×50, Eier bis 1 Mrd.) hätten die Stufen 7–9 übersprungen; deshalb sind Preise und Multiplikatoren an die vorhandene Wirtschaft angepasst – Reihenfolge und Abstufung bleiben wie gewünscht. Alle Werte stehen zentral in `KebabPetConfig`.

### 🎁 Tagesbonus (🆕)
* Knopf **🎁 Bonus** in der linken Menüleiste. Ein rotes Abzeichen zeigt, dass ein Bonus wartet; nach dem Tutorial erscheint einmal pro Sitzung ein kurzer Hinweis.
* **7-Tage-Reihe:** Tag 1 … Tag 7 (👑). Wer an aufeinanderfolgenden Tagen abholt, steigt auf; nach Tag 7 beginnt die Reihe von vorn. Eine **Lücke** (ein Tag ohne Abholen) setzt auf Tag 1 zurück. Ein „Tag“ ist ein Kalendertag in **UTC** (in Deutschland wechselt der Bonus also um 1 bzw. 2 Uhr nachts).
* **Belohnung** = Geld + XP: `max(Mindestbetrag, Einnahmen pro Sekunde × 60 × Minuten)`, gerundet. Minuten/Mindestbeträge/XP: Tag 1 = 2 min/$150/20 XP … Tag 7 = 15 min/$2.500/120 XP (`Config.DailyRewards` in `KebabConfig`). Das Fenster zeigt alle 7 Beträge vorher an.
* **Sicherheit:** Prüfen und Gutschreiben passieren in `KebabDaily` **ohne Unterbrechung** im normalen Spielstand (kein zweiter DataStore) – zwei schnelle Klicks oder Anfragen ergeben genau **eine** Belohnung. Erst wird der Tag als abgeholt markiert, dann bezahlt. Die Uhrzeit kommt nur vom Server (`os.time()`), der Client kann sie nicht verstellen. Läuft die Serveruhr rückwärts, gibt es nichts.

### Level / XP
XP gibt es für Verkäufe, Quiz, Quests und den Tagesbonus. Jedes Level bringt +1 % Einnahmen (max. +20 %). Level und Balken stehen unter der Geldanzeige.

---

## 9. 🆕 Animationen, Tutorial & Spielgefühl

### Die ersten Minuten (neues Tutorial)

| # | Was der Spieler erlebt | Was technisch passiert |
|---|---|---|
| 1 | Kompakte Karte **„Dein eigenes Dönerimperium beginnt jetzt!“** mit großem Knopf **„Los geht's!“** (darunter klein „Tutorial überspringen“). Kein langer Text. | Tutorial-Schritt 0 (im Spielstand). Der Charakter bleibt so lange am Brunnen. |
| 2 | Kurze Blende – du stehst **direkt vor deinem ersten Baupunkt**. Ein goldener 3D-Pfeil und ein drehender Ring zeigen auf das Feld, darüber schwebt ein **Bauplan-Hologramm** des Stands, das Pad zeigt Name, Preis, „was entsteht“ und **„Jetzt bauen!“**. Oben ein schmales Banner: *„Bau deinen ersten Dönerstand: Stell dich auf das leuchtende Feld.“* mit Fortschrittspunkten, Entfernung und „📍 Hinbringen“. | Server teleportiert (Aktion `continue`), Schritt 2. |
| 3 | Draufstellen (oder „Bauen“ halten) → das Pad gibt sofort nach, der Server bucht ab, das Hologramm löst sich auf und der **Stand baut sich von unten nach oben auf** (Staub, Funken, Lichtring, Banner „🥙 Erster Dönerstand gebaut!“). | Siehe „Bau- und Kaufanimationen“. Schritt 3. |
| 4 | Ein Kunde kommt **direkt durch das Tor** (nicht erst über die Straße) und stellt sich an die Theke. Banner: *„Jetzt verkaufen! Halte „Döner verkaufen“ an der Theke gedrückt (Taste F).“* | `Customers.spawnTutorialCustomer`, kurzer Weg vom Tor. |
| 5 | Verkauf → **Münzen fliegen von der Theke in deine Geldanzeige**, Konfetti, Banner **„💰 Dein erstes Geld!“** inkl. einmaligem **Startbonus $185** – damit ist das erste Upgrade-Feld („Geheimrezept“, $250) sofort bezahlbar. | Bonus nur einmal (Flag `Tutorial.Bonus` wird *vor* der Auszahlung gespeichert). Schritt 4. |
| 6 | 🆕 *„Verbessere deinen Stand: Stell dich auf das grüne Feld „💰 Geheimrezept“.“* – der Pfeil zeigt auf das runde Upgrade-Feld neben der Theke; draufsteigen kauft die erste Stufe. | Ziel = `Plots.upgradePadWorldPosition(index, "price")`. Kauf nur auf dem Feld (Server prüft Geld). |
| 7 | Erster Kauf oder erstes Upgrade → **„🎉 Du bist startklar!“** – ab jetzt freies Spiel. Oben zeigt die **Ziel-Karte** immer das nächste Ziel. | Schritt 5 = fertig, wird gespeichert und erscheint nie wieder. |

* **Überspringen** jederzeit (Banner, Begrüßung oder *Optionen*). Wer schon etwas erledigt hat (z. B. alte Spielstände), springt automatisch zum passenden Schritt.
* **Tipps, wenn man hängt** (je Schritt nur einmal, als kleine Meldung): nach 25 s ohne Bauen, wenn ein Kunde 12 s an der Theke wartet, nach 30 s ohne Verbesserung.
* Keine dauerhaften Fenster: nur das schmale Banner oben, alles andere sind kurze Meldungen.

### Bau- und Kaufanimationen – so funktioniert es

1. **Sofortiges Feedback (Client):** Beim Betreten drückt sich das Pad ein, ein grüner Ring erscheint (rein optisch – kauft nichts).
2. **Server prüft:** Besitzer, Geld, Voraussetzungen, Pad-Abklingzeit (1,2 s). Nur bei Erfolg wird abgebucht und die Gebäudegruppe neu aufgebaut. Der Server vergleicht alte und neue Teile und **markiert nur die wirklich neuen** (Attribut `Built`), dazu `BuildSeq` und `BuildTime` am Modell.
3. **Animation (Client):** Nur frische Bauten (jünger als 4 s) werden animiert – wer später beitritt oder respawnt, sieht fertige Gebäude. **Gebäude, Maschinen und Deko:** Die Teile fliegen **von der Position des Besitzers** (ist er weiter als 160 Studs weg: von oben) in einem Bogen und mit Drehung heran – von unten nach oben nacheinander, die größten 140 Teile fliegen, kleine Details blenden am Platz ein. Nach 1,5 s schweben alle 2 Studs über ihrem Platz und **fallen gemeinsam herunter** („Plumps“ mit Staub, Funken und Lichtring). **Mitarbeiter** steigen mit Funkeln aus dem Boden. Dauer ca. 1,9 s (mit „Effekte reduzieren“ 0,45 s ohne Flug). Dazu eine Lichtsäule am Pad und ein Banner mit dem Namen.
4. **Am Ende steht jedes Teil exakt dort, wo der Server es gebaut hat** (per Test geprüft: Vergleich mit einem frischen Server-Neubau). Verändert wird nur der lokale `LocalTransparencyModifier`, nie die echte Transparenz. Solange Teile fliegen, halten **unsichtbare Kollisions-Kopien** am Zielort den Platz frei (niemand läuft durch ein entstehendes Gebäude); sie werden danach entfernt. Teile, die andere Effekte bewegen (Spieße, Rotoren, Förderband-Ware), werden nicht animiert; Schilder, Lichter und Partikel werden während des Aufbaus ausgeblendet und danach wieder eingeschaltet.
5. **Abgelehnter Kauf:** keine Markierung, **keine Bau-Animation**, nichts abgebucht. Das Pad wackelt rot, dazu die Meldung *„Nicht genug Geld: … (dir fehlen $X)“* – beim Draufstehen höchstens alle 3 s.
6. **Keine Doppelzahlung:** Pad-Abklingzeit + Server prüft, ob schon gekauft. Doppeltes Antippen bucht genau einmal ab (getestet).
7. **Viele Klicks / schnelle Käufe:** Ein neuer Aufbau desselben Modells beendet den alten sofort sauber; Animationen blockieren nie Eingaben, Speichern oder die Wirtschaft – bricht eine ab, steht das Gebäude trotzdem fertig da.

### Übersicht: welche Aktion welche Animation hat

| Aktion | Animation / Rückmeldung |
|---|---|
| Kauf-Pad betreten / „Kaufen“ halten | Pad drückt sich ein, Ring, Sound `padStep` |
| Neues Pad erscheint | steigt aus dem Boden, „✨ NEU“ |
| Zu wenig Geld / gesperrt | Pad wackelt und leuchtet rot, Meldung mit Fehlbetrag bzw. Voraussetzung |
| Gebäude, Maschine, Erweiterung, Lager, Fabrik, Deko | Teile fliegen vom Spieler heran und plumpsen an ihren Platz, Staub, Funken, Lichtring, Lichtsäule, Banner mit Namen |
| Mehrere Käufe/Upgrades hintereinander | der Kauf-Ton wird bei jedem weiteren Kauf innerhalb von 2 s etwas höher |
| Neuer Kauf freigeschaltet | leuchtender Umriss am Pad (auch durch Wände sichtbar) + „NEU!“-Zeiger am Bildschirmrand; verschwindet, wenn du da bist oder gekauft hast (max. 3 gleichzeitig, nach 40 s) |
| An der eigenen Theke | Stand-Anzeige: Verkaufswert hüpft bei jedem Verkauf, Münzen steigen auf, Preis/Fehlbetrag der Upgrades (Kauf auf den Feldern daneben) |
| Mitarbeiter einstellen | Figur steigt mit Funkeln aus dem Boden, Banner „… eingestellt!“ |
| Upgrade kaufen | Funken + Ringwelle am Verkaufsgebäude, schwebender Text „⬆ Name · Stufe X“ |
| Geld verdienen | Zähl-Animation der Geldanzeige, „+$“ über dem Kunden; beim eigenen Verkauf fliegen Münzen und deine Pets springen vor Freude |
| Produktion | Balken über dem größten Produktionsgebäude, alle 5 s „+$…“ |
| Neue Unternehmensstufe | großes Banner mit freigeschalteten Objekten, Konfetti, Lichtsäule am Tor, **neue Laternen** entlang der Einfahrt (2 pro Stufe, Fahnen ab Stufe 5, golden auf Stufe 9) |
| Geld-Meilenstein ($1.000, $10.000, …) | Banner + Münzen (je Meilenstein einmal) |
| Quest/Meilenstein erreicht / abgeholt | Meldung, Ton, Ziel-Karte pulsiert / Münzen fliegen zur Geldanzeige, Konfetti |
| Level-Aufstieg | Meldung, Level-Anzeige pulsiert |
| Türen | Schiebetüren an Laden, Hallen und Zentrale öffnen sich, wenn Spieler oder Kunden davorstehen |
| Ei kaufen / öffnen / seltenes Pet | mehrphasige Ei-Animation (Abschnitt 8) |
| Pet ausrüsten / ablegen | Pet ploppt mit Funken auf / schrumpft und verschwindet |
| Teleport Heim ↔ Markt | kurze Blende, Lichtsäule und Ring am Ziel |
| Kunden | laufen mit Roblox-Standardanimation, Ungeduld-Sprechblase, jubeln oder winken mit Döner in der Hand |
| Mitarbeiter | erkennbare Tätigkeiten: bedienen (reicht Döner über die Theke), schneiden, Maschine bedienen, packen, tragen, Büro, Pause (streckt sich) |
| Marktbesucher | schlendern um den Brunnen, schauen Ei-Stationen und Quiz an, zeigen darauf, jubeln, winken, kurze Sprechblasen |

### Ziel-Karte & Wegweiser

* **Zeile 1 – nächster Meilenstein** aus dem bestehenden Quest-System: Beschreibung, Fortschritt, Belohnung; ist er geschafft, steht dort direkt **„🎁 Abholen“**. Quiz-Ziele werden hier bewusst nicht vorgeschlagen, Pet-Ziele erst ab Stufe 3.
* **Zeile 2 – nächster Kauf:** Name, Fortschrittsbalken *Geld / Preis* und **📍** – zeigt Pfeil und Ring zum passenden Pad (Grundstück oder Kaufzentrum). Antippen der Zeile öffnet den Shop direkt beim Objekt.
* Neue frühe Meilensteine sorgen für schnelle Erfolgserlebnisse: *Die ersten Kunden* (5 Verkäufe, $50), *Erste Einnahmen* ($500 verdient, $120), *Besser als gestern* (erste Verbesserung, $100).

### Effekte reduzieren & Leistung

* **Optionen → „✨ Effekte reduzieren“:** Bau-Animation 0,45 s, weniger Partikel, Mitarbeiter-Animation nur jedes 3. Bild, kürzere Ei-Animation, keine Pet-Partikel.
* Effekte nur in Sichtweite (≤ 450 Studs), Mitarbeiter ≤ 130 Studs, Türen ≤ 220 Studs, Pets ≤ 220 Studs. Banner kommen nacheinander (max. 4 in der Warteschlange, gewöhnliche werden verworfen, Stufen-Banner nie) und lassen sich antippen zum Schließen. Derselbe Sound höchstens alle 0,06 s.
* Alle Animationen laufen nur im Client; der Server sendet nur Ereignisse. Marktbesucher: höchstens 5, nur wenn jemand spielt.

---

## 10. 🆕 Sounds & eigene Modelle (Creator Store)

### Sounds eintragen

Alle Soundeffekte stehen in **`ReplicatedStorage › KebabSounds`** (`Sounds.Ids`). Es sind **keine IDs eingetragen** – ich erfinde keine. Ohne ID bleibt der jeweilige Effekt stumm, alles andere funktioniert.

1. Roblox Studio → *Toolbox* → *Creator Store* → Kategorie **Audio**. Laut [Roblox-Dokumentation](https://create.roblox.com/docs/en-us/audio/assets) gibt es dort über 100.000 frei nutzbare Soundeffekte und Musikstücke (viele von Roblox selbst). Verwende nur Audio, das du benutzen darfst.
2. Passendes Geräusch suchen (z. B. „coin“, „pop“, „whoosh“, „fanfare“), Rechtsklick → **Copy Asset ID**.
3. In `KebabSounds` eintragen, z. B. `coin = "rbxassetid://<kopierte Zahl>",` – fertig.

| Schlüssel | Wann | Schlüssel | Wann |
|---|---|---|---|
| `click` | Menü öffnen | `stageUp` | neue Stufe (Fanfare) |
| `padStep` | Pad betreten | `questDone` | Aufgabe erledigt |
| `build` / `buildDone` | Bau beginnt / fertig | `reward` | Belohnung abgeholt |
| `purchase` | Kauf bestätigt | `levelUp` | neues Level |
| `denied` | Kauf abgelehnt | `teleport` | Heim/Markt |
| `coin` | Geld erhalten | `equip` / `unequip` | Pet aus-/abrüsten |
| `hatchShake`, `hatchCrack` | Ei zittert / bricht | `hatchReveal`, `hatchEpic`, `hatchLegendary` | Ergebnis je Seltenheit |

Lautstärken stehen darunter in `Sounds.Volume`. Spieler können Sounds in *Optionen → 🔊 Soundeffekte* abschalten.

### Eigene Modelle statt Part-Modellen (Pets, Eier, Autos)

1. In `ReplicatedStorage` einen Ordner **`KebabAssetOverrides`** anlegen, darin **`Pets`**, **`Eggs`** und/oder **`Vehicles`**.
2. Modell aus der Toolbox einfügen, in den passenden Ordner ziehen und wie der Schlüssel benennen (🆕 Groß-/Kleinschreibung egal, für `octopus` passt auch `Squid`):
   * Pets: `dog, cat, bunny, fox, luckycat, fries, ayran, kebab, panda, octopus, hedgehog, penguin, owl, unicorn, whale, turtle, robodog, phoenix, dragon, lion`
   * Eggs: `basic, premium, elite, legendary` · Vehicles: `sedan, hatchback, van, taxi, pickup`
3. Schaut es in die falsche Richtung: am Modell das Attribut **`YawOffset`** (Zahl, z. B. `90` oder `180`) setzen.
4. Größe, Pivot und Ausrichtung passt das Spiel automatisch an. **Alle Scripts im Modell werden entfernt** (kein fremder Code), alle Teile verankert, Pets/Eier ohne Kollision. Ohne Ordner bleiben die eingebauten Modelle.

### 🆕 Pet-Modelle aus dem „$40 Pet System“ verwenden

Die angehängte Place-Datei enthält 40 Pet-Modelle (je ein MeshPart mit Textur). **Ich habe sie nicht ins Repository kopiert** (kostenpflichtiges Paket, keine Lizenz in der Datei – siehe Abschnitt 16), aber du kannst sie mit deiner eigenen Kopie in 1 Minute einsetzen:

1. In Studio: *Datei → Öffnen* → `$40 Pet System.rbxl`. Im Explorer zu **ServerScriptService › Data › PlayerData › Manager › Pets** gehen, den Ordner **`Pets`** kopieren (Strg+C).
2. Dein Kebab-Spiel öffnen, in **ReplicatedStorage** einen Ordner **`KebabAssetOverrides`** anlegen (falls noch nicht da) und den kopierten `Pets`-Ordner hineinlegen (Strg+V auf den Ordner).
3. Fertig. Automatisch verwendet werden die 11 Modelle mit passendem Namen: **Dog** (Bello), **Cat** (Mimi), **Fox** (Flammenfuchs), **Squid** (Soßen-Krake), **Penguin** (Frost-Pinguin), **Unicorn** (Kristall-Einhorn), **Whale** (Sternenwal), **Turtle** (Lava-Schildkröte), **Phoenix**, **Dragon** (Döner-Drache), **Lion** (Sonnenkaiser Leo). Die anderen 9 unserer Pets (Hoppel, Glückskatze, Pommi, Ayri, Döni, Panda, Igel, Eule, Robo-Hund) gibt es im Paket nicht – sie bleiben eingebaut. Die übrigen 29 Paket-Modelle (Bear, Chicken, Shark …) werden ignoriert; du kannst sie löschen.
4. Prüfen: Schauen die Pets in Laufrichtung? Wenn nicht, am jeweiligen Modell das Attribut `YawOffset` = `180` (oder `90`) setzen. Größe und Bodenhöhe passt das Spiel an.

Seltenheit, Chancen, Multiplikator und Name bleiben unsere – nur das Aussehen kommt aus dem Paket. Glanz-/Void-Varianten, „Huge“-Größen und Crafting des Pakets werden **nicht** übernommen.

### 🆕 PBR-Texturen („Stylized PBR Textures“)

1. In Studio *Datei → Einfügen aus Datei* (bzw. Rechtsklick auf **MaterialService** → *Insert from File…*) → `Stylized_PBR_Textures.rbxm`. Der Ordner **`Textures`** muss in **MaterialService** liegen.
2. Beim nächsten Start (Play) verwendet `KebabMaterials` automatisch: **Gras** (`Grass_`), **Laubgras** (`Grass2`), **Fels** (`Rock`, auch für die Berge), **Erde** (`Ground`), **Sand** (`SandyGround_01`), **Kopfsteinpflaster** (`Cobblestone_01`), **Schlamm** (`GroundMud`) als Ersatz des Standard-Materials (Terrain und Parts) und **Rinde** (`Bark`) für alle Baumstämme. In der Ausgabe steht „[KebabMaterials] N PBR-Texturen aktiv.“
3. Gefällt es dir nicht: an **MaterialService** das Attribut **`KebabPBR`** (Boolean) = `false` setzen, oder den Ordner löschen.

Ehrlich: Wie die Texturen in deinem Spiel aussehen (Kachelgröße, Einfärbung durch unsere Teilfarben), konnte ich **nicht sehen** – die Bilder liegen auf den Roblox-Servern. Deshalb werden nur Natur-Materialien ersetzt; Wände, Dächer und Straßen bleiben bewusst unverändert. Weitere Zuordnungen kannst du in `KebabMaterials.OVERRIDES` eintragen.

### Referenz „Sell Lemons“ (ehrlich)

Als Referenz habe ich eine Place-Datei von **„Sell Lemons“** bekommen. Es ist eine **dekompilierte Kopie des echten Roblox-Spiels** (im Code steht der Hinweis eines Decompilers, die Datei enthält auch Namen echter Mitspieler). Code, Modelle, Bilder und Sounds daraus gehören den Entwicklern von Sell Lemons; eine solche Kopie zu verwenden verstößt gegen die Roblox-Regeln und das Urheberrecht. Ich habe die Datei deshalb **nur gelesen und als Ideen-Referenz** genutzt – **nichts daraus übernommen** (kein Code, keine Asset-IDs, keine Namen). Übernommen wurden nur Ideen, alles ist neu programmiert:

| Idee aus der Referenz | Umsetzung hier |
|---|---|
| Gekaufte Teile fliegen vom Spieler im Bogen heran, schweben kurz und fallen gemeinsam an ihren Platz; dabei nur der lokale Transparenz-Faktor; Kollisions-Ersatz während des Flugs | `KebabFX.animateBuild` (Einflug-Stil) |
| Kauf-Ton steigt bei schnellen Kauf-Serien | `KebabFX.comboSound` |
| Neu freigeschaltete Käufe: Umriss am Objekt + Zeiger am Bildschirmrand | `KebabFX.newHint` |
| Erinnerung, wenn man sich ein Einkommens-Objekt schon länger leisten kann | Kaufkraft-Hinweis in der Ziel-Karte (12 s) |
| Anzeige direkt am Einkommens-Objekt mit Einnahme, Fortschritt und Upgrade-Knopf | `KebabStandBoard` (Verkaufswert, Upgrade-Stand) + 🆕 Upgrade-Felder daneben |

**Bewusst nicht übernommen** (andere Spielmechanik, bräuchte deine Entscheidung): Wiedergeburt/„Ascension“, Investoren, Minispiele, Handy-Angebote, Offline-Einnahmen, Freundes-Bonus.

### Referenzen (ehrlich)

Ich konnte weder Roblox Studio noch die Toolbox öffnen – **es sind keine Creator-Store-Modelle oder -Sounds eingebaut**, nur die Möglichkeit, sie ohne Code-Änderung einzusetzen. Die Bau-Animation folgt dem in der Roblox-Community üblichen Vorgehen für Tycoon-Käufe (Endposition merken, Teile versetzen und unsichtbar machen, zurück-tweenen und **am Ende exakt zurücksetzen**, weil Tweens nicht immer genau ankommen), vgl. die DevForum-Threads [„How to make animations for tycoon purchases“](https://devforum.roblox.com/t/how-to-make-animations-for-tycoon-purchases/913573) und [„How to tween parts in a model for a tycoon game“](https://devforum.roblox.com/t/how-to-tween-parts-in-a-model-for-a-tycoon-game/1393412). Die Ei-Animation orientiert sich am bekannten Muster von Pet-Spielen (Ei zittert stärker, Blitz, Seltenheitsfarben).

---

## 11. Wie wurde getestet? (ehrlich)

Ich konnte **nicht in echtem Roblox** spielen. Stattdessen:

1. **Typprüfung** aller Dateien mit dem offiziellen Luau-Analyzer gegen Roblox-API-Definitionen (luau-lsp) – keine echten Typfehler (nur Hinweise wie ungenutzte Variablen).
2. **Laufzeit-Simulation** (`tests/simulation`): eine nachgebaute Roblox-Umgebung mit virtueller Zeit, die die **echten** Spieldateien ausführt (Server, alle drei LocalScripts und die Client-Module) und **jede gesetzte Eigenschaft, Klasse und jeden Enum-Wert gegen die Roblox-API prüft**. Tweens laufen dort wie in Roblox schrittweise (mit Easing). Aktueller Stand: **0 Laufzeitfehler, 0 fehlgeschlagene Prüfungen (13.476 Einzelprüfungen)**. Geprüft u. a.:
   - 🆕 **Spielstart:** Begrüßung mit „Los geht's“ sichtbar; vorher steht der Spieler noch nicht auf dem Grundstück; danach direkt neben dem ersten Pad (Schritt 2), „continue“ nur einmal; Pfeil, Zielring und Banner vorhanden; Bauplan-Hologramm am Pad.
   - 🆕 **Bau-Animation:** neue Teile sind markiert (`Built`, `BuildSeq`, `BuildTime`), die Animation läuft im Client (Teile im Flug, nur lokal ausgeblendet, unsichtbare Kollisions-Kopien vorhanden), und **danach steht jedes Teil exakt an der Server-Position** mit unveränderter Transparenz und Kollision (Vergleich mit einem frischen Server-Neubau); die Kollisions-Kopien sind wieder weg; ein normaler Neubau (z. B. beim Beitritt) wird nicht animiert.
   - 🆕 **NEU-Hinweise:** Ein Kauf, der etwas Neues freischaltet, erzeugt Umriss und Zeiger mit dem Namen des neuen Objekts; geht man hin, verschwindet beides. **Kaufkraft-Erinnerung** nach 12 s; Ziel-Karte zeigt „Jetzt kaufbar“.
   - **Stand-Anzeige:** nur in der Nähe der eigenen Theke sichtbar, zeigt den Verkaufswert und bei zu wenig Geld „Fehlt $X“; 🆕 sie ist nur noch Anzeige (kein Knopf).
   - 🆕 **Abgelehnter Kauf:** nichts gekauft, nichts abgebucht, genau eine Ablehnung mit Fehlbetrag, **kein Bau-Effekt, keine Bau-Markierung**; Mehrfach-Antippen begrenzt; der Pad-Knopf kehrt exakt in seine Ruhelage zurück (kein schrittweises Absinken) und bekommt seine Farbe zurück.
   - 🆕 **Erfolgreicher Kauf per Pad:** doppeltes Antippen bucht genau einmal ab, genau ein Bau-Effekt für den Besitzer, Banner mit dem Namen des Gebäudes.
   - 🆕 **Tutorial:** Tutorial-Kunde kommt schnell durch das Tor; erster Verkauf = $15 + $185 Startbonus = $250; danach sind der nächste Kauf und das erste Upgrade bezahlbar; Startbonus wird auch bei zurückgesetztem Schritt **nie zweimal** gezahlt.
   - 🆕 **Ziel-Karte & Wegweiser:** zeigt Meilenstein und nächsten Kauf; 📍 erzeugt Pfeil und Zielring genau auf dem richtigen Pad; der Shop hebt den empfohlenen Kauf hervor.
   - 🆕 **Teleport:** Markt (am Brunnen) und Heim (eigenes Grundstück), Abklingzeit gegen Spam, Menüknopf „Markt“ mit Blende (Blende danach wieder weg).
   - 🆕 **Geld-Meilenstein** wird genau einmal gefeiert.
   - 🆕 **Lebendige Welt:** Schiebetüren sind zu, öffnen sich genau um ihre Schiebestrecke, wenn jemand davorsteht, und schließen wieder; Mitarbeiter haben mindestens 4 verschiedene Tätigkeiten, ihre Arme bewegen sich und **keine Figur steckt im Boden oder schwebt**; Stufe 9 = 18 Stufen-Laternen; Marktbesucher (2–5) bleiben auf der Insel, laufen herum und stehen nie im Brunnenbecken.
   - 🆕 **Upgrade-Felder:** Feld „Geheimrezept“ liegt neben der Theke; mit zu wenig Geld kein Kauf, **genau eine** Ablehnungs-Rückmeldung und das Schild zeigt „Fehlt $X“; mit Geld zeigt es „Drauftreten!“, Betreten kauft **genau eine Stufe** und das Schild zeigt sofort den nächsten Preis; weiter draufstehen kauft nichts; herunter- und wieder draufgehen kauft die nächste Stufe. Nach dem Vollausbau bleiben nur Upgrade-Felder übrig, nach dem Ausreizen aller Upgrades gar keine Felder mehr. Die Stand-Anzeige hat keine Kaufknöpfe mehr.
   - 🆕 **Optik geprüft per UI-Bild:** Shop, Upgrades, Pets, Aufgaben, Tagesbonus und HUD werden aus der Simulation exportiert und gerendert (Bilder oben) – so habe ich die neue Gestaltung tatsächlich angesehen statt sie nur zu beschreiben.
   - 🆕 **Tagesbonus:** Menüknopf mit Abzeichen, Fenster mit 7 Tagen, Abholen per Knopf (Geld genau einmal, XP), am selben Tag kein zweites Mal (auch nicht per direkter Anfrage), Folgetag = Tag 2 mit exaktem Betrag, zwei schnelle Anfragen = genau eine Belohnung, Lücke → Tag 1, nach Tag 7 → Tag 1, rückwärts laufende Uhr → nichts; kaputte gespeicherte Werte werden bereinigt.
   - 🆕 **Pet-Paket:** Modelle „Dog“ und „Squid“ (Groß-/Kleinschreibung, Alias) werden gefunden, fremde Scripts entfernt, Teile verankert ohne Kollision, Größe 3,2 Studs, eigene Seltenheit bleibt; fehlende Pets und ohne Ordner → eingebautes Modell.
   - 🆕 **PBR-Texturen:** ohne Paket keine Änderung; mit Paket (auch in Unterordnern) werden Gras/Fels ersetzt, Varianten mit falschem Basis-Material ignoriert, alle Baumstämme bekommen Rinde; `KebabPBR = false` schaltet ab.
   - 🆕 **Pet-Animationen:** abgelegtes Pet ist kurz noch sichtbar und verschwindet dann; ausgerüstetes Pet erscheint klein und wächst auf volle Größe; bleibende Pets werden nicht neu erzeugt; Freudensprung nach einem Verkauf und Landung.
   - Weltaufbau; Tore/Schilder zur Straße; Bänke; Bäume; kein Z-Fighting; Bergring; **Ei-Stationen und Quiz-Stand liegen auf der Insel, außerhalb des Brunnenbeckens, überschneiden keine Laternen/Bänke/Beete und blockieren den Spawn nicht**.
   - Tutorial, Kunden, Verkauf, Cooldown, Rate-Limit, Bot-Spiel über 40 Minuten, danach alle 40 Objekte und alle Upgrades.
   - **UI:** alle Menüknöpfe links/rechts öffnen genau ein Panel; in jedem Panel werden alle Knöpfe gedrückt (Tabs, Kaufen, Ausrüsten, Quiz-Schwierigkeit, Optionen …) – ohne Fehler; jedes Panel schließt mit ✕; Shop-Terminal, Ei-Station und Quiz-Stand öffnen das richtige Menü; „Öffnen“ eines Eis kann abgebrochen werden.
   - **Quests:** Meilenstein abholen (Geld gutgeschrieben), kein zweites Abholen, unfertige/unbekannte/ungültige IDs abgelehnt; wiederholbare Runde: Fortschritt nur über Server-Ereignis, Abholen genau einmal, kein Neustart vor Ablauf der Wartezeit, Neustart danach; Stufe-5-Aufgabe gesperrt.
   - **Quiz:** Lösung wird nicht an den Client geschickt; offene Frage kann nicht neu gewürfelt werden; zu schnelle Antwort abgelehnt; ungültige Auswahl abgelehnt; richtige Antwort → Geld + XP + Erklärung; Cooldown greift; falsche Antwort → richtige Lösung angezeigt, keine Belohnung; alle Fragen belohnt → Übungsmodus ohne Geld; Zeitlimit.
   - **Ziehung:** je Ei 100.000 Ziehungen mit der echten Server-Funktion – Ergebnis z. B. Basic: 70.041 / 19.898 / 7.030 / 2.925 / **106** (erwartet 70.000 / 20.000 / 7.000 / 2.900 / 100); Grenzwerte (Los 7000 → Common, 7001 → Uncommon, 9990 → Epic, 9991–10000 → Legendary); Summe jedes Eis = 100 %; seltenere und teurere Pets sind stärker.
   - **Kauf über den Server:** gesperrtes Ei kostet nichts; ungültige Ei-IDs/Typen abgelehnt; exakter Preis abgebucht; Pet als eigenes Exemplar gespeichert; **doppelte Anfrage-ID wird nicht doppelt abgebucht**; zu wenig Geld → nichts passiert; volles Inventar → keine Abbuchung; 130 echte Ziehungen liefern nur Pets dieses Eis (~70 % Common); jedes Ei einmal geöffnet.
   - **Inventar & Boni:** Ausrüsten per Exemplar-ID, Multiplikator additiv (×1,05 + ×1,1 = ×1,15) und wirkt auf den Verkaufspreis; kein doppeltes Ausrüsten/Ablegen; ausgerüstete Pets nicht freilassbar; Freilassen; 2 Plätze kaufen → 5, kein 6.; „Beste ausrüsten“; Deckel ×12 greift (5 × Legendary).
   - **Animation/UI:** Station-Prompt öffnet das Ei; Bestätigung zeigt alle 5 Chancen; Kauf zieht Geld ab; nach 1,2 s läuft die Animation noch, danach erscheint das Ergebnis mit dem tatsächlich gezogenen Pet; Überspringen zeigt das Ergebnis sofort; erzwungenes Legendary (Test-Zufall) zeigt „Sonnenkaiser Leo“, Meldung „LEGENDÄR“ beim Spieler und Servermeldung beim anderen Spieler (nicht an sich selbst); Sammlung listet die Pets.
   - **Pets folgen (Client):** Pets erscheinen neben dem Spieler, folgen nach einem 30-Studs-Sprung weich nach, nicht unter dem Boden, alle Teile verankert ohne Kollision; „fremde Pets ausblenden“ lässt eigene sichtbar; alle 20 Modelle bauen, Aura nur bei Epic/Legendary, Partikel ab Rare.
   - **Team-Einteilung:** ungültige Werte abgelehnt, alle in die Küche, zurück auf automatisch.
   - **Speichern:** Verlassen/Wiederkommen – Gebäude, **jedes Pet-Exemplar, ausgerüstete Pets, Plätze, geöffnete/freigeschaltete Eier, entdeckte Pets, Quest-Abholungen, Quiz-Fortschritt, XP und Einstellungen** wiederhergestellt, nächste Pet-ID frei; alter Spielstand (Pets direkt gekauft) wird in Exemplare umgewandelt; 4-Spieler-Limit; fremde Pads wirkungslos; DataStore-Ausfall überschreibt nichts; Studio ohne API; Sitzungssperre; Speichern beim Herunterfahren; Developer-Product-Quittung ohne doppelte Gutschrift.
3. **Bilder** oben: aus der Simulation exportiert und mit three.js gerendert (das Bild der Bau-Animation ist ein echter Zwischenstand der Animation, ca. 0,5 s nach dem Kauf).

**Nicht getestet** (geht nur in echtem Roblox): wie flüssig und schön die Animationen *aussehen*, ob Partikel, Licht und Blende auf deinem Gerät gut wirken, echte Bildrate, Touch-Gefühl, die tatsächliche Wirkung der Roblox-Standardanimationen (Kunden/Besucher) und Sounds (es sind keine eingetragen).

🆕 **Gefunden durch den UI-Nachbau:** Bisher setzte der UI-Baukasten farbige Hintergründe **und** Farbverläufe gleichzeitig. Ein Roblox-`UIGradient` multipliziert aber die Hintergrundfarbe und färbt auch die Schrift ein – Panels wirkten dadurch in echtem Roblox fast schwarz und Knopftexte waren eingefärbt (z. B. grüne Schrift auf grünem Knopf). Jetzt bekommt jedes Objekt mit Verlauf automatisch einen weißen Grund, und Text-Objekte bekommen nie einen Verlauf. Außerdem zog die Pad-Anzeige eine zweite Geldänderung innerhalb einer Sekunde erst bis zu 5 s später nach (behoben).

Die Tests haben echte Fehler gefunden, die behoben sind – in der vorigen Version z. B.: der Pad-Knopf wäre bei wiederholt abgelehnten Käufen schrittweise abgesunken; eine Schiebetür oder ein Mitarbeiter, der genau während seiner Bau-Animation erfasst wird, hätte sich die verschobene Position gemerkt (jetzt kommt die Ruhelage vom Server bzw. aus der Animation); eine Stufen-Laterne stand auf dem Kundenweg; eine lokale Funktion wurde vor ihrer Definition aufgerufen. Frühere Versionen: UI-Knöpfe mit eigenen Feldern an Instanzen, fehlende Module in Place-Datei/Rojo, eine Bank vor dem Quiz-Pult, eine Lua-Falle (`x and nil or y`) beim Legendary-Zoom, ein fehlendes `require`.

Selbst ausführen (PC mit Node.js):
```bash
cd tests/simulation
npm install
npm run api       # Roblox-API-Definitionen laden (erzeugt api.luau)
npm test          # komplette Simulation (~2–3 min)
npm run balance   # Wirtschafts-Simulation
npm run balance-eggs   # Wirtschaft mit Eiern
# 🆕 UI-Bilder (braucht Playwright mit Chromium):
SCENARIO_FILE=uishots_scenario.luau node run.mjs   # exportiert shots/ui_*.json
node uirender.mjs ui_shop.json ui_daily.json      # -> shots/ui_shop.png, shots/ui_daily.png
```

---

## 12. Checkliste: Was du in Studio selbst testen musst

Diese Punkte kann eine Simulation **nicht** beweisen – bitte einmal in Studio durchgehen:

| # | Test | Wie |
|---|---|---|
| 1 | Aussehen von Schriften, Licht, Terrain, Partikeln | Play (F5), über die Map laufen, Tag/Nacht abwarten (12 min pro Tag). |
| 2 | **iPad-/Handy-UI** | *Test → Device* → iPad, iPhone (quer), Laptop. Alle Menüs öffnen, Texte lesbar, nichts abgeschnitten. Notfalls in *Optionen* die UI-Größe anpassen. |
| 3 | Touch-Bedienung | Auf einem echten iPad/Handy über die Roblox-App (nach Veröffentlichen, privat lassen). |
| 4 | Quests | Stand bauen → *Aufgaben* → „Abholen“ → Geld steigt; zweiter Klick geht nicht. |
| 5 | Quiz richtig/falsch + Cooldown | Am Brunnen-Quiz-Stand eine Frage richtig, eine falsch beantworten; 20 s Wartezeit beobachten. |
| 6 | Eier | Vor Stufe 3: Station zeigt 🔒. Ab Stufe 3 Basic Egg öffnen: Animation flüssig? Ergebnis passt zum Pet, das folgt? „Überspringen“ und „Nochmal“ testen. Zum schnellen Testen in Studio: in `KebabConfig` kurzzeitig `Config.StartMoney` erhöhen (danach zurücksetzen!). |
| 6b | Pets folgen | Laufen, springen, Treppen, Rampen, Fahrbahn – Pets dürfen nicht im Boden stecken oder zittern; 5 Pets in Formation; Effekte reduzieren testen. |
| 6c | Sounds | Eigene Sound-IDs in `KebabSounds` eintragen (Abschnitt 10) und anhören. |
| 6d | 🆕 Erste Minuten | Mit neuem Spielstand (oder `STORE_NAME` ändern): Begrüßung → „Los geht's“ → stehst du vor dem Pad? Pfeil/Ring/Hologramm sichtbar? Bau-Animation flüssig? Kommt der Kunde durchs Tor? Fliegen die Münzen nach dem Verkauf? Bonus da? Shop-Hinweis verständlich? |
| 6e | 🆕 Bau-Animationen | Ein Gebäude, eine Maschine, einen Mitarbeiter und Deko kaufen – fliegen die Teile schön heran, steht danach alles richtig, flackern Schilder/Lichter nicht? Bei großen Gebäuden (Fabrik, Zentrale) auf die Bildrate achten. Mit zu wenig Geld aufs Pad stellen: wackelt es rot, kommt die Meldung, wird **nichts** gebaut? |
| 6h | 🆕 Stand-Anzeige & NEU | An die eigene Theke gehen: Anzeige lesbar, hüpft bei Verkäufen, stimmt „Fehlt $X“? Nach einem Kauf, der etwas freischaltet: Umriss und „NEU!“-Zeiger sichtbar und verständlich? |
| 6i | 🆕 Tagesbonus | *🎁 Bonus* öffnen, „Abholen“ → Geld/XP steigen, Knopf verschwindet, Countdown läuft. Zweites Abholen geht nicht. Den Tageswechsel (Tag 2, Lücke, Tag 7) habe ich in der Simulation mit verstellter Uhr geprüft; in echt: am nächsten Tag wieder spielen und schauen, ob Tag 2 kommt (Speichern muss aktiv sein). |
| 6j | 🆕 Pet-Paket (optional) | Pets-Ordner wie in Abschnitt 10 einsetzen, ein Basic Egg öffnen: sieht der Hund/die Katze aus wie im Paket, läuft in die richtige Richtung, steht auf dem Boden? |
| 6k | 🆕 PBR-Texturen (optional) | Paket in MaterialService legen, Play: Gras, Berge, Baumstämme ansehen (Tag und Nacht, verschiedene Geräte – PBR kostet etwas Leistung). |
| 6l | 🆕 Neuer Look | Menüs öffnen (Shop, Pets, Aufgaben, Bonus), auf Handy/Tablet/PC: Konturen, Schrift, Farben gut lesbar? Wirken die Farben in der Welt zu stark, in `KebabWorld` (`buildLighting`) `Saturation` (0,28) bzw. `Bloom` senken. |
| 6m | 🆕 Bodenplatten | Upgrade-Feld betreten: genau eine Stufe? Runter und wieder drauf: nächste Stufe? Leuchtet der Knopf grün/rot passend zum Geld? Ist das Schild aus der Nähe und von weitem lesbar? |
| 6f | 🆕 Lebendige Welt | Schiebetüren an Laden/Halle/Zentrale, Mitarbeiter-Bewegungen, Marktbesucher am Brunnen, Laternen je Stufe, Pets (Ausrüsten/Ablegen, Sprung nach Verkauf, Hinsetzen). |
| 6g | 🆕 Effekte reduzieren | In *Optionen* einschalten: Animationen kürzer, weniger Partikel – läuft es auf schwachen Geräten flüssiger? |
| 7 | Speichern | API-Zugriff an (Abschnitt 5), spielen, Stop, wieder Play: Geld, Gebäude, Pets, Quests, Quiz bleiben. |
| 8 | Mehrspieler | *Test → Clients and Servers → 2–4 Players*: jeder eigenes Grundstück, eigene Pets sichtbar bei allen, Servermeldung bei Legendary, fremde Pads/Quests/Pets unbeeinflusst. |
| 9 | Leistung | *View → Stats / MicroProfiler* (Strg+F6), besonders auf schwächeren Geräten; ggf. `StreamingEnabled` einschalten. |
| 10 | Robux | Nach Eintragen der IDs: Testkauf in Studio für jedes Produkt. |
| 11 | NPC-Animationen | Kunden und Marktbesucher nutzen die Roblox-Standardanimationen (Laufen `507777826`, Stehen `507766388`, Jubeln `507770677`, Winken `507770239`, Zeigen `507770453`); prüfen, ob sie laden. |

---

## 13. Anpassen & erweitern

* **Preise/Wirkungen/neue Items:** `KebabConfig` → `Config.Items` (neue Gruppe: Bau-Funktion in `KebabStructures`, Zone + Pad-Position in `KebabLayout`).
* **Eier/Pets/Chancen/Multiplikatoren:** nur in `KebabPetConfig`. Ein Pet tauschen: Eintrag in `PetConfig.Pets` (eindeutige `id`, `egg`, `rarity`) **und** eine Bau-Funktion in `KebabPetModels.builders` mit gleicher `id`; im Ei bei `pets` eintragen. Die Startprüfung meldet Fehler (falsche Summe, Reihenfolge, Stärke) sofort in der Ausgabe. **Gespeicherte IDs nie umbenennen.**
* **Quests:** `KebabQuestConfig` – Meilensteine (`kind` = owned / stat / stage / staff / pets / category / upgrades) oder wiederholbare Aufgaben (`event` = sale / serve / earn / quiz / produce).
* **Animationen:** Dauer und Stil der Bau-Animation in `KebabFX.animateBuild` (`GROUP_STYLE` in `KebabWorldFX` legt fest, welche Gruppe wie aufgebaut wird); Tutorial-Texte in `KebabClient` (`tutorialText`), Startbonus in `KebabTutorial` (`START_BONUS`); Zahl der Marktbesucher in `KebabAmbient` (`MAX_VISITORS`).
* **Sounds / eigene Modelle / Texturen:** Abschnitt 10.
* **Tagesbonus:** Beträge in `KebabConfig` (`Config.DailyRewards`).
* 🆕 **Aussehen:** UI-Farben und Schriften in `KebabUIKit` (`Kit.Theme`, `Kit.Outline`), Pad-Farben je Kategorie in `KebabConfig` (`Config.CategoryColors`), Lage der Upgrade-Felder in `KebabLayout` (`Layout.UpgradePadPositions`), Licht/Sättigung in `KebabWorld` (`buildLighting`), Baumfarben in `KebabParts.tree`.
* **Quizfragen:** `KebabQuizData` (nur Server).
* **Spielstand zurücksetzen (Test):** in `KebabData` den `STORE_NAME` ändern (z. B. `_v2`).

---

## 14. Fehlersuche

| Meldung / Problem | Lösung |
|---|---|
| `Infinite yield possible on ... WaitForChild("KebabXYZ")` | Datei fehlt oder ist falsch benannt/am falschen Ort (Tabelle in Abschnitt 3). Häufig: `KebabUIKit`/`KebabPanels`/`KebabFX`/`KebabStandBoard` nicht neben `KebabClient`, oder `KebabSounds`/`KebabAssets` fehlen in ReplicatedStorage. |
| „Speichern ist in dieser Umgebung nicht erlaubt“ | Studio-API-Zugriff einschalten oder veröffentlicht testen (Abschnitt 5). |
| „Dein Spielstand konnte nicht geladen werden …“ | Roblox-DataStores gerade gestört. Später neu beitreten – der alte Spielstand bleibt unangetastet. |
| Keine UI sichtbar | `KebabClient` muss ein **LocalScript** in `StarterPlayerScripts` sein. |
| Robux-Shop zeigt „Noch nicht eingerichtet“ | IDs in `KebabConfig` sind noch `0` (Abschnitt 6). |
| Pets aus dem Pet-Paket erscheinen nicht | Ordner muss `ReplicatedStorage › KebabAssetOverrides › Pets` heißen und **Models** enthalten (nicht nur MeshParts). Nur die 11 passenden Namen werden verwendet (Abschnitt 10). |
| Pet aus dem Paket läuft rückwärts/seitwärts | Am Modell Attribut `YawOffset` = `180` bzw. `90` setzen. |
| PBR-Texturen wirken nicht | Ordner `Textures` muss in **MaterialService** liegen; Ausgabe zeigt „[KebabMaterials] N PBR-Texturen aktiv“. Abschalten mit Attribut `KebabPBR = false` an MaterialService. |
| Quiz: „Nächste Frage in … Sekunden“ | Gewollter Cooldown (20 s). |
| Pets anderer Spieler fehlen | *Optionen → Pets anderer Spieler anzeigen* einschalten. |
| „Dein Pet-Inventar ist voll (150)“ | Im Menü *Pets → Meine Pets* doppelte Pets freilassen. |
| Kein Ton (Bauen, Geld, Ei-Öffnung …) | Es sind absichtlich keine Sound-IDs eingetragen: in `KebabSounds` eintragen (Abschnitt 10) und *Optionen → Soundeffekte* an. |
| Eigenes Creator-Store-Modell erscheint nicht / falsch gedreht | Ordnername `KebabAssetOverrides` und Unterordner/Modellname genau wie in Abschnitt 10; Drehung mit Attribut `YawOffset` korrigieren. In der Ausgabe stehen Warnungen mit `[KebabAssets]`. |
| Animationen ruckeln auf dem Handy | *Optionen → Effekte reduzieren* einschalten. |
| Tutorial erscheint nicht mehr | Gewollt: es wird nur einmal gezeigt (gespeichert). Zum erneuten Testen `STORE_NAME` in `KebabData` ändern. |
| Berge erscheinen erst nach ein paar Sekunden | Normal: Terrain wird beim Serverstart im Hintergrund erzeugt. |

---

## 15. Anhang: Einrichtung auf dem iPad (Studio Lite)

Wie Variante C in Abschnitt 4: jede Datei als passendes Objekt anlegen, exakt benennen, Inhalt einfügen (auf GitHub „Raw“ → alles kopieren; prüfen, dass die letzte Zeile mitkopiert wurde – bei Modulen `return …`). Falls `StarterPlayerScripts` fehlt, die drei LocalScripts **und** die fünf Client-ModuleScripts (`KebabUIKit`, `KebabPanels`, `KebabHatch`, `KebabFX`, `KebabStandBoard`) gemeinsam in `StarterGui` legen. Game Settings, die in Studio Lite fehlen, lassen sich im Creator Dashboard im Browser einstellen.

---

## 16. 🆕 Angehängte Dateien: geprüft, übernommen, abgelehnt

Ich habe alle sieben Dateien mit einem eigenen Leser für das Roblox-Binärformat vollständig ausgelesen (Objektbaum, Eigenschaften, **alle Script-Quelltexte**). Nichts davon wurde ausgeführt. Alle Scripts waren lesbar (nichts verschlüsselt; der Kommentar `[CODE HIDDEN]` in DailyReward ist nur Leerraum). **Nicht prüfen konnte ich**, wie die Bilder, Meshes, Texturen und Sounds hinter den Asset-IDs aussehen bzw. klingen – die liegen auf den Roblox-Servern und lassen sich nur in Studio ansehen.

**Nutzungsrechte:** Keine der Dateien enthält eine Lizenz für das Paket selbst. Ausnahmen innerhalb des Pet-Systems: die Open-Source-Bibliothek *ProfileService* (MadStudio) und der Zahlenformatierer *DoubleConversion* (BSD-2-Clause, Blockzez). Das „$40 Pet System“ ist dem Namen nach ein Kaufprodukt. Weil dieses Repository öffentlich sein kann, habe ich **keinen Code, keine Modelldaten und keine Asset-IDs aus den Dateien ins Repository kopiert**. Was sich lohnt, setzt du in Studio mit deiner eigenen Kopie ein (Anleitungen in Abschnitt 10) – oder es wurde als Idee **neu programmiert**.

| Datei | Was drin ist (ausgelesen) | Ergebnis |
|---|---|---|
| **$40 Pet System.rbxl** | 808 Objekte, 46 Scripts: Datenspeicherung mit ProfileService, `Manager` (673 Zeilen), Event-/Boost-/Market-Service, Client-Module für Eier, Inventar, Schaukasten-Animation; **2 Eier** (Basic, Jelly) mit je 5 Pets, Seltenheiten Common–Mythic, Größen Baby/Big/Huge, Shiny/Void, Crafting, limitierte Pets, Robux-Eier; **40 Pet-Modelle** (je ein MeshPart mit Textur, 6 mit `Flying`-Markierung); 28 Sounds; Hauptmenü und Schaukasten-GUI. | **Pet-Modelle: nutzbar** über `KebabAssetOverrides` (11 passen zu unseren Pets, Abschnitt 10). **Code: nicht übernommen** – unser Pet-System (Abschnitt 8) deckt Eier, Inventar, Ausrüsten, Folgen, Seltenheiten, Multiplikatoren und Speichern bereits ab, und das Paket hat schwere Sicherheitslücken (unten). Eine zweite Speicherbibliothek neben `KebabData` (das schon Sitzungssperre hat) würde nur doppelte Systeme erzeugen. |
| **DailyReward1.0.rbxm** | 32 Objekte, 5 Scripts (Server 160 Zeilen, ein Leaderstats-Script, 3 LocalScripts), RemoteEvent, kleine GUI mit Geschenk-Bild; Hinweis auf YouTube/Discord „Venex“. | **Idee übernommen, Code nicht:** neuer, sicherer Tagesbonus `KebabDaily` mit 7-Tage-Reihe (Abschnitt 8). Probleme im Original: Zwischen Prüfen (`GetAsync`) und Speichern (`SetAsync`) wartet der Server – **zwei schnelle Klicks = doppelte Belohnung**; eigener DataStore ohne Wiederholung; das mitgelieferte Leaderstats-Script speichert **bei jeder Geldänderung** (`SetAsync` → Drosselung/Datenverlust) und lädt ohne Fehlerbehandlung; wer zu früh klickt, wird **gekickt**; Countdown-Schleife pro Spieler auf dem Server. |
| **Stylized_PBR_Textures.rbxm** | 83 Objekte: **73 MaterialVariants** in 9 Unterordnern (Gras, Erde, Fels, Pflaster, Wände, Dächer, Holz, Rinde, Metall …), keine Scripts. Einige Namen doppelt (`MaterialVariant` ×5, `Ground_06` ×3, `Wood`/`wood`). | **Übernommen (optional):** `KebabMaterials` nutzt die Varianten, wenn du den Ordner in *MaterialService* legst (Abschnitt 10). Verwendet werden nur eindeutige Namen mit passendem Basis-Material. Wände/Dächer/Straßen bleiben unverändert, weil ich das Aussehen nicht prüfen konnte. |
| **YourUpgradesUI.rbxm** | 210 Objekte, **keine Scripts**: Upgrade-Fenster mit den Kategorien Power/Magic/Defense, „Buy“/„Switch To“, 13 Bild-IDs. | **Nicht übernommen:** reine Optik ohne Logik, für ein anderes Spielprinzip. Unsere Upgrades gibt es im Shop (Vorher → Nachher) und direkt an der Theke (`KebabStandBoard`). |
| **MoreGUI.rbxm** | 407 Objekte, **keine Scripts**: Fenster „Index“ (Normal/Golden/Diamond/Ruby/Neon), „Offline“ („While offline you earned!“ mit ×2), „Rebirth“, Shop mit Starter/Pro Pack, Hinweiszeile. | **Nicht übernommen:** nur Layouts. Offline-Einnahmen mit ×2 und Rebirth wären neue Spielmechaniken (×2 bräuchte zudem ein echtes Developer Product) – das sollst du entscheiden. Eine Pet-Sammlung (Index) haben wir schon. |
| **Shop_gui.rbxm** | 229 Objekte, **keine Scripts**: Shop mit „Cash only“, „Items only“, „Pro Pack“ (+$100K, +$10M …). | **Nicht übernommen:** Layout ohne Kauf-Logik und ohne Produkte. Unser Robux-Shop funktioniert mit echten IDs (Abschnitt 6) und zeigt ehrlich „Noch nicht eingerichtet“, solange keine eingetragen sind. |
| **store.rbxm** | 487 Objekte, **keine Scripts**: Laden mit Codes („Redeem Code“), Game Passes (V.I.P, Premium Pass, Shiny Hunter …), Gold-Paketen; Texte verweisen auf ein anderes Spiel („Follow @Yobest BYTR …“). | **Nicht übernommen:** fremde Texte/Bilder eines anderen Spiels, keine Logik. |

**Sicherheitslücken im „$40 Pet System“** (im Quelltext nachgesehen – deshalb kein Code übernommen):
* **Der Client würfelt das Pet selbst** und schickt es an den Server (`AddValueToTable:FireServer(NewPet, "Pets")`); der Server speichert ungeprüft, was kommt → jeder Exploiter kann sich jedes Pet in jeder Größe geben.
* `AddValue` (RemoteEvent) addiert **beliebige Werte**, die der Client schickt, zum Spielstand.
* `CanOpenEgg` rechnet `Anzahl × Preis` mit der Anzahl vom Client – eine **negative Anzahl ergibt Geld statt Kosten**; ein unbekannter Ei-Name lässt den Server-Aufruf abstürzen.
* Beim Laden wird jedem Spieler `Wins = 250000000000` gesetzt (Test-Wert vergessen).
* Robux-Käufe über `PromptProductPurchaseFinished` statt `ProcessReceipt` (keine sichere Kaufbestätigung); ein benötigtes Modul `LimitedPets` fehlt in der Datei (Laufzeitfehler beim Kauf).
* Die Drop-Chancen der Eier ergeben nicht 100 % (Basic 99,1 %, Jelly 99,95 %).
* Pets folgen über einen Tween **pro Frame** mit Versatz in Weltkoordinaten (dreht nicht mit dem Spieler).

Unser System macht all das serverseitig: Ziehung nur auf dem Server, ganzzahlige Gewichte mit exakt 100 %, Anfrage-IDs gegen Doppelkäufe, nie negatives Geld, Rate-Limit (Abschnitt 8 und 11).

**Was nach dieser Runde neu bzw. geändert ist:**

| Komponente | Art | Änderung |
|---|---|---|
| `KebabDaily` | neu (Server) | Tagesbonus mit 7-Tage-Reihe, sicher und gespeichert |
| `KebabMaterials` | neu (Server) | optionale PBR-Texturen aus MaterialService |
| `KebabAssets` | geändert | Modellnamen ohne Groß-/Kleinschreibung, Alias `Squid` → Krake, Anleitung für das Pet-Paket |
| `KebabConfig` | geändert | `Config.DailyRewards`, `Config.dailyReward` |
| `KebabData` | geändert | Spielstand-Feld `Daily` (mit Bereinigung, alte Spielstände bekommen Standardwerte) |
| `KebabEconomy` / `KebabMain` | geändert | Tagesbonus im Status, Anfrage `DailyClaim`, Texturen beim Start |
| `KebabPanels` / `KebabClient` | geändert | Fenster „Tagesbonus“, Knopf 🎁 Bonus mit Abzeichen, einmaliger Hinweis |
| `tests/simulation/attachments.luau` | neu | Tests für Pet-Paket, Tagesbonus und Texturen |
