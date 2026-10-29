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
| **Stufen-Laternen entlang der Einfahrt** | | |
| ![](docs/bilder/14_stufenlaternen.png) | | |

### 🆕 Idle-Tycoon-Umbau: aufgeräumte UI und Geschäfte mit Stationen

| **🆕 HUD: Heim · Geld · Level · Markt ganz oben** | **HUD nach ein paar Minuten** | **Anzeigen über den Stationen** |
|---|---|---|
| ![](docs/bilder/19_ui_hud.png) | ![](docs/bilder/20_ui_hud_fortschritt.png) | ![](docs/bilder/21_stations_anzeigen.png) |
| **Grundstück mit Stationen und Kauf-Feldern** | **🆕 Rebirth: ×2 je Rebirth** | **Offline-Einnahmen** |
| ![](docs/bilder/24_grundstueck_stationen.png) | ![](docs/bilder/22_ui_rebirth.png) | ![](docs/bilder/23_ui_offline.png) |
| **Shop (Game Passes)** | **Meine Pets** | **Tagesbonus** |
| ![](docs/bilder/15_ui_shop.png) | ![](docs/bilder/25_ui_pets.png) | ![](docs/bilder/17_ui_tagesbonus.png) |
| **🆕 Echter Eingang: Profiküche** | **🆕 Begehbare Lobby der Zentrale** | **🆕 Seiteneingang Laden/Restaurant** |
| ![](docs/bilder/26_eingang_kueche.png) | ![](docs/bilder/27_eingang_zentrale.png) | ![](docs/bilder/28_eingang_laden.png) |
| **🆕 Ei-Stand: E = 1, R = 3, T = Auto** | **🆕 3 Eier schlüpfen gleichzeitig** | **🆕 Auto-Delete** |
| ![](docs/bilder/29_ei_stand_knoepfe.png) | ![](docs/bilder/30_schluepfen_3.png) | ![](docs/bilder/31_auto_delete.png) |
| **🆕 Ei-Karte: unbekannte Pets schwarz** | **🆕 Küche eingerichtet** | **🆕 Lagerhalle mit Stapler & Paletten** |
| ![](docs/bilder/32_ei_karte.png) | ![](docs/bilder/33_kueche_innen.png) | ![](docs/bilder/34_lager_innen.png) |
| **🆕 Deko vor den Eingängen** | **🆕 Pet-Inventar: Raster + Details** | **🆕 Pet-Schmiede (5 → ⭐ Gold)** |
| ![](docs/bilder/35_aussen_deko.png) | ![](docs/bilder/36_pet_details.png) | ![](docs/bilder/37_pet_schmiede.png) |
| **🆕 Sitzungsaufgaben & Meilensteine** | | |
| ![](docs/bilder/38_aufgaben_sitzung.png) | | |

### 🆕 Eigene 3D-Pets (selbst modelliert) und Autos (Kenney, CC0)

![Eigene Pets 1](docs/bilder/39_eigene_pets_1.png)
![Eigene Pets 2](docs/bilder/40_eigene_pets_2.png)
![Autos](docs/bilder/41_autos_kenney.png)

> Die Bilder sind **aus den echten Modelldateien** gerendert (three.js), die du in Studio importierst. In Roblox sehen Licht und Materialien etwas anders aus; Farben und Formen sind dieselben. Anleitung: Abschnitt 10, „Eigene 3D-Pets und Autos importieren“.

> **🆕 Zu den UI-Bildern:** Sie sind **keine Roblox-Screenshots**. Der Hintergrund ist ein 3D-Bild aus der Simulation (die schwebenden Stations-Anzeigen sind dort nicht zu sehen, deshalb sind sie als eigenes Bild gerendert). Ein eigenes Werkzeug (`tests/simulation/guiexport.luau` + `uirender.html`) liest die **echten** UI-Objekte aus der Simulation aus (Positionen, Größen, Farben, Verläufe, Konturen, Texte) und baut sie im Browser nach – inklusive der Roblox-Regel, dass ein Farbverlauf die Hintergrund- und Textfarbe **multipliziert**. 3D-Vorschauen (ViewportFrames) erscheinen dort nur als „3D“-Platzhalter, Schriften sind Fredoka One/Montserrat statt der Roblox-Originale.

---

## Inhalt
1. [Was ist fertig?](#1-was-ist-fertig)
2. [Architektur](#2-architektur)
3. [Dateien – Name, Ort, Typ](#3-dateien--name-ort-typ)
4. [Einrichtung in Roblox Studio (PC)](#4-einrichtung-in-roblox-studio-pc)
5. [Einstellungen im Creator Dashboard](#5-einstellungen-im-creator-dashboard)
6. [Robux-Produkte einrichten (echte IDs eintragen)](#6-robux-produkte-einrichten-echte-ids-eintragen)
7. [🆕 Spielablauf, Geschäfte und Preise](#7-spielablauf-geschäfte-und-preise--idle-tycoon)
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
| **Brunnenplatz** | Auf der Mittelinsel rund um den Brunnen: **4 Ei-Stände** (Basic, Premium, Elite, Legendary) mit runder Plattform und Leuchtrand, Sockel, **großem, schwebendem und sich drehendem Ei**, Licht und Funken, Schild mit Name und Preis und **5 Vorschau-Pets im Halbkreis** (Seltenheit + Chance darüber) mit eigener Deko je Preisniveau. 🆕 Über dem Ei schwebt pro Spieler eine **Karte mit den 5 Pets** – noch nie gezogene Pets sind **schwarz mit „???“**, die Vorschau-Figuren ebenso. Dazu ein **Quiz-Stand**. Spawn, Ring und Wege bleiben frei (per Test geprüft). |
| **Grafik (neu)** | Fahrzeuge in 5 Typen (Limousine, Kleinwagen, Transporter, Taxi, Pickup) mit Scheiben, Säulen, Felgen, Scheinwerfern, Rücklichtern, Grill, Spiegeln und Kennzeichen – im Straßenverkehr, auf dem Parkplatz und am Drive-In; Hallen mit Fassadendetails, Fenstern, Eingängen, Vordächern; Lager mit Regalen und Paletten; Lieferwagen mit Details. Kunden-NPCs mit vielen Farbpaletten (Haut, Haare, Kleidung) und **Accessoires** (Mützen, Caps, Brillen, Rucksäcke …) aus Parts – keine externen Assets nötig. |
| **Grundstücke** | Max. 4 Spieler, jeder genau ein Grundstück (serverseitig); 5. Spieler wird höflich abgewiesen; Grundstück wird beim Verlassen freigegeben und aufgeräumt. |
| **Spielstart & Tutorial** | Kompakte Begrüßung *„Dein eigenes Dönerimperium beginnt jetzt!“* mit **„Los geht's!“** → Blende → du stehst **direkt vor deinem ersten Kauf-Feld** (Pfeil, leuchtender Ring, Bauplan-Hologramm). 🆕 Drei Schritte: Stand kaufen → an der Station **E drücken** (erster Verkauf, einmalig **$25 Startbonus**) → **aufs Feld der Station stellen** (erste Stufe). Schmales Hinweis-Banner, „📍 Hinbringen“, wird gespeichert, erscheint **nur einmal**, jederzeit überspringbar. |
| **Animationen (neu)** | **Bau-Animation** für alle Gebäude, Maschinen, Erweiterungen, Lager, Fabriken und Deko: Die Teile **fliegen von dir aus im Bogen heran**, schweben kurz und **plumpsen gemeinsam an ihren Platz** (Staub, Funken, Lichtring, Banner mit Namen) – **nur nach erfolgreichem Server-Kauf**. Mehrere Käufe hintereinander klingen immer etwas höher. Pads reagieren beim Betreten, wackeln rot bei zu wenig Geld (mit Fehlbetrag), neue Pads steigen aus dem Boden. Mitarbeiter erscheinen mit Funkeln, 🆕 Stufenkäufe mit grünem Ring am Stations-Feld, Stufenaufstieg mit großem Banner + Konfetti, Geld-Meilensteine, Quest-Belohnungen (Münzen fliegen zur Geldanzeige), Schiebetüren, Teleport mit Blende, Pets ploppen beim Ausrüsten auf. Übersicht in Abschnitt 9. |
| **🆕 Stations-Anzeigen & NEU-Hinweise** | Über jeder Station schwebt eine Karte in der Farbe des Geschäfts: **Name, Stufe, Verdienst pro Durchlauf (groß), Fortschrittsbalken** des laufenden Durchlaufs (läuft flüssig im Client), Status („▶ E drücken“ / „⏳ Wird zubereitet“ / „⚙ Automatisch · $X/s“). 🆕 Hinweise zu Stufen („⬆ Aufs Feld: $X“) stehen **nur im Tutorial** auf der großen Anzeige; danach steht der Preis der nächsten Stufe nur noch klein direkt über dem Feld (sichtbar aus ≤ 24 Studs). Statt Kauf-Erinnerungen gibt es nur noch eine **kleine Meldung, wenn ein neues Gebäude freigeschaltet werden kann**. Bei jeder Auszahlung hüpft der Betrag und „+$X“ steigt auf. Erscheint ein neues Kauf-Feld, bekommt es einen **leuchtenden Umriss** und einen **„NEU!“-Zeiger**. |
| **🆕 „Nächster Kauf“** | Unten in der Mitte, klein und immer sichtbar: Symbol, Name und Wirkung des **nächsten Kauf-Felds**, Fortschrittsbalken bis zum Preis („✅ Jetzt kaufbar“) und ein 📍-Knopf, der dich mit Pfeil zum Feld führt. |
| **Lebendige Welt (neu)** | Mitarbeiter mit erkennbaren Tätigkeiten (bedienen, schneiden, Maschine, packen, tragen, Büro, Pause), Kunden jubeln/winken mit Döner in der Hand und werden sichtbar ungeduldig, **Marktbesucher** schlendern um den Brunnen und schauen sich Ei-Stationen und Quiz an, **Stufen-Laternen** entlang der Einfahrt (jede Stufe verändert sichtbar die Welt), Produktionsanzeige über der Fabrik, Pets springen bei Verkäufen vor Freude und setzen sich hin, wenn du stehst. |
| **Sounds & eigene Modelle (neu)** | Alle Soundeffekte zentral in `KebabSounds` (**leer – keine erfundenen IDs**, einfach eintragen). Pets, Eier und Autos lassen sich **ohne Code-Änderung** durch Modelle aus dem Creator Store ersetzen (`KebabAssetOverrides`, fremde Scripts werden automatisch entfernt). Abschnitt 10. |
| **🆕 Tagesbonus** | Knopf **🎁 Bonus** links (rotes Abzeichen, wenn etwas wartet): **7-Tage-Reihe** mit wachsender Belohnung (Geld nach deinem Einkommen + XP, Tag 7 am größten), Countdown bis zum nächsten Bonus. Einmal pro Kalendertag (UTC), Lücke = zurück auf Tag 1. Idee aus der angehängten Datei *DailyReward1.0*, aber **sicher neu programmiert** (dort war doppeltes Abholen möglich). Abschnitt 8. |
| **🆕 Pet-Paket & PBR-Texturen (optional)** | Die **Pet-Modelle aus dem „$40 Pet System“** lassen sich durch einfaches Hineinziehen des Pets-Ordners verwenden (11 passende Pets, z. B. Dog, Cat, Fox, Dragon, Phoenix; „Squid“ für die Krake). Das **Texturpaket „Stylized PBR Textures“** ersetzt – wenn es in *MaterialService* liegt – Gras, Fels, Erde, Sand, Pflaster und Baumrinde. Beides ist optional, ohne die Dateien sieht alles aus wie bisher. Abschnitt 10 und 16. |
| **🆕 Kaufen nur auf runden Bodenplatten** | Alles wird gekauft, indem du dich auf ein **rundes Feld am Boden** stellst – alle 40 Felder liegen auf **deinem Grundstück**. 🆕 **Streng der Reihe nach:** kaufbar ist immer **nur das nächste Feld**, die zwei danach stehen als **kleine graue Vorschau-Felder mit 🔒** daneben („🔒 Zuerst: …“), damit man sieht, was kommt. Der Server lehnt jeden anderen Kauf ab (auch per Remote) und sagt, was zuerst gekauft werden muss; gekaufte Felder verschwinden und können nie ein zweites Mal gekauft werden. Stufen kaufst du auf dem Feld der jeweiligen **Station** (draufbleiben = weiter kaufen, immer schneller). Feld-Knopf **grün = kaufbar**, **rot = Geld fehlt** (wackelt, mit Fehlbetrag). Fremde Felder sind wirkungslos. |
| **🆕 Neuer Look (bunter, kräftiger)** | UI im Cartoon-Stil wie in den Beispielbildern: **dicke schwarze Konturen**, kräftige Farbverläufe, runde Schrift (Fredoka One) mit Umriss, **quadratische Menü-Kacheln** mit großem Symbol, Karten in der Farbe ihrer Kategorie, grüne/blaue 3D-Knöpfe mit Glanz, rotes ✕. Welt: kräftigeres Gras und Wasser, **farbige Dächer** (statt grau), Pastell-Fassaden, **bunte Blütenbäume** (rosa, gold, orange), klarere Luft, stärkere Farbsättigung und etwas Bloom. |
| **Kunden** | NPC-Kunden kommen weiterhin über den Gehweg, stellen sich an und werden automatisch bedient – 🆕 **nur noch als Deko**; das Geld kommt aus den Geschäften (Abschnitt 7). |
| **🆕 Wirtschaft (Idle-Tycoon)** | Geld nur serverseitig; **8 Geschäfte** mit Stufen (bis 500), Durchläufe von 1–16 s, Verdopplung alle 25 Stufen; 40 Kauf-Felder (Geschäft freischalten, ×2/×3/×5-Multiplikatoren, Manager, Monument ×2 auf alles); **Rebirth mit ×2-Multiplikator** (jeder Rebirth verdoppelt alles: ×2, ×4, ×8 …); **Offline-Einnahmen** (50 %, max. 4 h). Dazu XP & Level (+1 % pro Level, max. +20 %) und **Pet-Multiplikator** (additiv, max. ×12). Die alten 6 Upgrade-Linien und Lieferwagen-Boni entfallen. |
| **🆕 Echte Eingänge** | Alle Gebäude mit Wänden haben jetzt eine **echte Öffnung in der Wand** (vorher hingen die Schiebetüren vor einer geschlossenen Wand bzw. Glasfront): Küche, Drive-In, Kühlhaus, Produktion, Fabrik, Verpackung, Lagerhalle, Laderampe, Lieferzentrale, Filialen, Großfabrik, Laden/Restaurant (Seiteneingang) und der Kiosk (Personaleingang). Die **Zentrale** hat im Erdgeschoss eine **begehbare Lobby** mit Empfangstresen, Logo-Wand, Sofas und Pflanzen. Die Glas-Schiebetüren gehen auf, wenn jemand davorsteht, und haben keine Kollision; Rahmen aus zwei Pfosten und Sturz, Sockel und Fensterbank sind an der Tür unterbrochen. Ein Test prüft für jeden Eingang einen freien Laufweg von draußen bis 6 Studs ins Innere. |
| **🆕 Einrichtung (innen & außen)** | Gebäude sind nicht mehr leer: je nach Art **Kisten-Stapel, Fässer, Regale mit Gläsern, Topfpflanzen, Schreibtische, Hochregale**, in Industriehallen **Paletten und ein Gabelstapler**, **Hängelampen** unter der Decke und **Bodenmarkierungen**. Vor den Eingängen stehen **Pflanzkübel, eine Bank und ein Mülleimer**. Die Möbel werden automatisch nur auf freie Flächen gestellt: Eingänge, Laufwege, Stationen und Kauf-Felder bleiben frei (per Test geprüft). |
| **🆕 Asset-Bibliothek (3D-Modelle aus deinen Dateien)** | Die Place-Datei enthält jetzt echte Modelle aus den angehängten Dateien (ohne Skripte): **5 Low-Poly-Laubbäume, Pflanzen, Blumen, Steine, Gras und Laternen** aus *Dino Tycoon* sowie **11 Pet-Modelle** aus dem *$40 Pet System*. Alle Bäume, Blumenbeete und Straßenlaternen der Welt werden daraus gebaut; ohne Bibliothek gibt es die eingebauten Modelle. Analyse aller Dateien (was übernommen wurde, was nicht und warum): [`docs/ANALYSE.md`](docs/ANALYSE.md). |
| **🆕 Eigene 3D-Pets & Animationen** | **Alle 20 Pets selbst modelliert** (weiche, runde Formen, große glänzende Augen, Wangen und typische Extras wie Kochmütze, Krone, Zauberhut, Lava-Panzer und Kristallstacheln), erzeugt mit `tools/petgen` als eine Datei `assets/pets/KebabPets.glb` zum **einmaligen Import** in Studio. **Animationen** (für eigene und eingebaute Pets): Ohren wackeln und zucken, Schwanz wedelt (beim Laufen und Freuen schneller), Flügel und Flossen schlagen (fliegende Pets dauernd), die Glückskatze winkt, Augen blinzeln, nach 18 s Stillstand **schlafen** die Pets mit „z Z“, Flammen, Lava und Kristalle **pulsieren**. Die Pets freuen sich bei jedem Verkauf, Kauf, Stufenaufstieg und Rebirth. |
| **🆕 Autos (Kenney Car Kit, CC0)** | Limousine, Kleinwagen, Transporter, Taxi und Pickup aus dem frei nutzbaren *Car Kit* von Kenney (Lizenz CC0, liegt bei), als eine Datei `assets/vehicles/KebabCars.glb`. Nach dem Import fahren sie im Straßenverkehr, stehen auf dem Parkplatz und kommen zum Drive-In. |
| **Mitarbeiter** | Mitarbeiter-Felder sind jetzt **Manager**: sie lassen ein Geschäft automatisch laufen. Die Figuren arbeiten sichtbar auf dem Grundstück weiter (Theke, Küche, Fabrik …). Das Team-Menü wurde entfernt, um die UI schlank zu halten. |
| **🆕 Aufgaben** | **⏱️ Sitzungsaufgaben** (8, jede genau einmal pro Spielsitzung, beim nächsten Beitritt wieder neu) und **🏆 dauerhafte Meilensteine** (52, jeder genau einmal für immer), getrennt in zwei Reitern. Fortschrittsbalken, „Abholen“-Knopf, Abzeichen am Menüknopf. Siehe Abschnitt 8. |
| **Quiz (neu)** | 36 Fragen (leicht/mittel/schwer) zu Döner, Kochen, Wirtschaft und Allgemeinwissen, Multiple Choice, sofortige Rückmeldung mit Erklärung, Belohnung Geld + XP, Cooldown. Siehe Abschnitt 8. |
| **🆕 Eier & Pets (Hatching wie in Pet-Simulatoren)** | 4 Eier mit je 5 Pets = **20 Pets**, feste Drop-Chancen 70 / 20 / 7 / 2,9 / **0,1 %**, **gewichtete Ziehung nur auf dem Server**. Am Ei-Stand: **E = 1 Ei, R = 3 Eier, T = Auto**, **Auto-Delete** für bekannte Gewöhnliche/Ungewöhnliche/Seltene; geöffnet wird nur direkt am Stand (Server prüft), **keine Stufen-Sperre**. **Schlüpf-Animation** für 1 oder 3 Eier (Wackeln, Blitz, Strahlenkranz in Seltenheitsfarbe, „NEU!“), antippen überspringt. Einnahmen-Multiplikatoren ×1,05 bis ×5 (additiv, max. ×12), Servermeldung bei Legendary, Inventar mit Einzelexemplaren (bis 150), Ausrüsten/Ablegen/Freilassen, „Beste ausrüsten“, 3 → 5 Pet-Plätze, Pets folgen in Formation. Das **Menü „Meine Pets“ zeigt nur Pets, die du besitzt**. Siehe Abschnitt 8. |
| **🆕 UI (aufgeräumt)** | Bewusst wenig auf dem Bildschirm: 🆕 **eine kompakte Leiste ganz oben**: 🏠 **Heim** | **Geld** mit Münze und „+$X/s“ | **Level** mit XP-Balken | 🎪 **Markt** (Heim und Markt immer mit einem Tipp erreichbar), **6 quadratische Kacheln** (links: 🛒 Shop, 🐾 Pets, 🔁 Rebirth, 🎁 Bonus; rechts: 📜 Aufgaben, ⚙️ Optionen) mit roten Zahl-Abzeichen, unten das „Nächster Kauf“-Feld. Fenster: **Shop** (Game Passes/Produkte), **Meine Pets** (🆕 Raster + Details, nur eigene Pets), 🆕 **Pet-Schmiede**, **Rebirth**, **Tagesbonus**, **Aufgaben**, **Quiz** (am Quiz-Stand), **Optionen** (inkl. 🏠 Heim / 🎪 Markt). Banner warten, solange ein Fenster offen ist. Automatische Skalierung (iPad ≈ 100 %, Handy quer ≈ 55 %), zusätzlich einstellbar. |
| **Optionen** | Geld-Popups, Pfeil, Tag/Nacht, **Pets anderer Spieler anzeigen**, **Effekte reduzieren**, **Soundeffekte**, **Meldungen über seltene Pets anderer**, UI-Größe, Heim-Teleport, Tutorial überspringen, Speicherstatus. Werden gespeichert. |
| **Speichern** | DataStore mit Wiederholungen, Sitzungssperre, Autosave (2 min), Speichern beim Verlassen und Herunterfahren. **Ein fehlgeschlagener Ladevorgang führt nie zum Überschreiben.** Gespeichert werden jetzt auch XP, Quests, Quiz-Fortschritt, **jedes Pet-Exemplar (ID, Pet, Ei, Seltenheit, Multiplikator)**, ausgerüstete Pets, Pet-Plätze, freigeschaltete Eier, entdeckte Pets, Zahl geöffneter Eier und die Team-Einteilung. Alte Spielstände werden automatisch ergänzt (Pets aus der Vorversion werden zu Exemplaren). |
| **Robux** | Game Passes und Developer Products über die offiziellen APIs. **Es sind keine IDs erfunden** – solange die IDs `0` sind, zeigt der Robux-Shop „Noch nicht eingerichtet“. |

**Noch von dir einzurichten bzw. in echtem Roblox zu prüfen:** echte Robux-IDs (Abschnitt 6), **Sound-IDs** (Abschnitt 10 – bisher ist alles stumm), Max. Spieler = 4 und API-Zugriff (Abschnitt 5), und die Punkte der Checkliste in Abschnitt 12 (Aussehen der Animationen, Leistung, Touch-Bedienung auf deinen Geräten). **Alles wurde nur in einer Simulation getestet, nicht in echtem Roblox Studio** (Abschnitt 11).

**🆕 Bewusst noch offen (Master-Runde, ehrlich):**
* **Komplette Neugestaltung aller Fenster:** Diese Runde hat die obere Leiste, das Pet-Inventar, die neue Pet-Schmiede und das Aufgaben-Fenster neu aufgebaut. Shop, Rebirth, Tagesbonus und Optionen haben weiter das bisherige Cartoon-Design. Sobald deine angekündigten Referenzbilder da sind, baue ich sie danach um.
* **Autos:** 🆕 erledigt mit dem *Car Kit* von Kenney (CC0), siehe „Eigene 3D-Pets und Autos importieren“.
* **Charaktere/NPCs:** Kunden und Mitarbeiter sind noch die eingebauten Figuren. Freie, animierte Figuren (z. B. Quaternius, CC0) gibt es nur als FBX/Blend mit eigenem Skelett. Für Roblox müssten sie auf das R15-Skelett umgebaut werden, die Animationen in deinem Konto hochgeladen und das NPC-System umgestellt werden. Das ist ein eigener größerer Schritt, den ich ohne Studio nicht prüfen kann.
* **UI-Grafiken aus dem Internet:** Freie UI-Pakete (z. B. Kenney UI Pack, CC0) bestehen aus Bildern, die man ebenfalls in deinem Konto hochladen müsste. Das UI ist deshalb weiter im Code gezeichnet. Für eine Neugestaltung nach Vorlage brauche ich weiterhin deine Referenzbilder.
* **Bilder der neuen 3D-Modelle:** Die Meshes waren für mich nicht abrufbar, deshalb gibt es keine Bilder davon.

---

## 2. Architektur

```
ReplicatedStorage
├── KebabConfig            (ModuleScript)  Geschäfte, Kauf-Felder (Reihenfolge, Wirkung), Rebirth, Formeln, XP/Level, Robux-IDs
├── KebabPetConfig         (ModuleScript)  ZENTRALE Ei-/Pet-Konfiguration: Eier, Preise, Drop-Chancen, Multiplikatoren
├── KebabPetPalette 🆕     (ModuleScript)  Farben/Materialien der eigenen 3D-Pets (erzeugt von tools/petgen)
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
├── KebabPlots             (ModuleScript)  Grundstücke, Kauf-Felder (nur die nächsten 4), Stationen, Wiederherstellung
├── KebabEconomy           (ModuleScript)  Geld, XP, Käufe der Felder, Boni, Zustand für den Client
├── KebabEarners 🆕        (ModuleScript)  Geschäfte: Stationen, Durchläufe, Stufen (Feld), Manager, Offline-Einnahmen
├── KebabRebirth 🆕        (ModuleScript)  Rebirth: ×2 je Rebirth, steigende Voraussetzung
├── KebabCustomers         (ModuleScript)  Kunden-NPCs und Lieferwagen (nur noch Deko)
├── KebabTutorial          (ModuleScript)  Tutorial-Schritte, Start am ersten Feld, Startbonus
├── KebabAmbient           (ModuleScript)  Marktbesucher rund um den Brunnen
├── KebabDaily 🆕          (ModuleScript)  Tagesbonus (7-Tage-Reihe), sicher serverseitig
├── KebabMaterials 🆕      (ModuleScript)  optionale PBR-Texturen aus MaterialService
├── KebabMonetization      (ModuleScript)  Game Passes, Developer Products
├── KebabQuests            (ModuleScript)  Quest-Fortschritt und Abholen
├── KebabQuiz              (ModuleScript)  Quiz-Ablauf, Prüfung, Cooldown
├── KebabQuizData          (ModuleScript)  Fragen mit Lösungen (nur auf dem Server!)
├── KebabPets              (ModuleScript)  Ei kaufen + gewichtete Ziehung, Inventar, Ausrüsten, Plätze, Multiplikator
└── KebabData              (ModuleScript)  DataStore: Laden, Speichern, Sperre
StarterPlayer
└── StarterPlayerScripts
    ├── KebabUIKit         (ModuleScript)  UI-Bausteine (Panels, Knöpfe, Balken, Skalierung)
    ├── KebabPanels        (ModuleScript)  alle Fenster (Shop, Meine Pets, Rebirth, Tagesbonus, Aufgaben, Quiz, Optionen)
    ├── KebabHatch         (ModuleScript)  Schlüpf-Animation für 1 oder 3 Eier
    ├── KebabEggStand 🆕   (ModuleScript)  Ei-Stände: Pets-Karte (unbekannte schwarz), Leiste E/R/T, Auto-Delete
    ├── KebabFX            (ModuleScript)  Animations-Baukasten: Bau-Animation, Partikel, Banner, Münzflug, Blende, NEU-Hinweise
    ├── KebabEarnerBoards 🆕 (ModuleScript) Anzeigen über den Stationen: Stufe, Verdienst, Balken, Preis
    ├── KebabClient        (LocalScript)   HUD, „Nächster Kauf“, Menü-Kacheln, Tutorial, Offline-Fenster, Meldungen, Banner
    ├── KebabWorldFX       (LocalScript)   Welt-Effekte: Bau-Animationen, Pads, Mitarbeiter, Türen, Spieße, Verkehr, Tag/Nacht
    └── KebabPetFollow     (LocalScript)   Pets folgen ihren Besitzern, Aus-/Abrüst-Animation, Freudensprung
```

* **Server entscheidet alles.** Der Client schickt höchstens eine ID („kaufe `fox`“, „hole Quest `m_stand` ab“, „Antwort Nr. 2“, „Rebirth“). Preise, Reihenfolge der Felder, Durchläufe und Auszahlungen der Geschäfte, Belohnungen und richtige Quiz-Antworten kennt nur der Server. 🆕 Stufen werden nicht per Remote gekauft, sondern nur, solange der Charakter auf dem Feld steht (Server prüft den Abstand bei jeder Stufe); Verkaufen per E geht nur in der Nähe der eigenen Station.
* 🆕 **Durchläufe** laufen auf dem Server (`Workspace:GetServerTimeNow()`); die Stationen tragen Start/Ende als Attribute, der Balken läuft im Client flüssig daraus.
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
| `KebabConfig` | ModuleScript | ReplicatedStorage | [`src/ReplicatedStorage/KebabConfig.luau`](src/ReplicatedStorage/KebabConfig.luau) | 914 |
| `KebabPetConfig` | ModuleScript | ReplicatedStorage | [`src/ReplicatedStorage/KebabPetConfig.luau`](src/ReplicatedStorage/KebabPetConfig.luau) | 271 |
| `KebabPetPalette` 🆕 | ModuleScript | ReplicatedStorage | [`src/ReplicatedStorage/KebabPetPalette.luau`](src/ReplicatedStorage/KebabPetPalette.luau) | 291 |
| `KebabQuestConfig` | ModuleScript | ReplicatedStorage | [`src/ReplicatedStorage/KebabQuestConfig.luau`](src/ReplicatedStorage/KebabQuestConfig.luau) | 177 |
| `KebabPetModels` | ModuleScript | ReplicatedStorage | [`src/ReplicatedStorage/KebabPetModels.luau`](src/ReplicatedStorage/KebabPetModels.luau) | 861 |
| `KebabVehicleModels` | ModuleScript | ReplicatedStorage | [`src/ReplicatedStorage/KebabVehicleModels.luau`](src/ReplicatedStorage/KebabVehicleModels.luau) | 163 |
| `KebabSounds` | ModuleScript | ReplicatedStorage | [`src/ReplicatedStorage/KebabSounds.luau`](src/ReplicatedStorage/KebabSounds.luau) | 108 |
| `KebabAssets` | ModuleScript | ReplicatedStorage | [`src/ReplicatedStorage/KebabAssets.luau`](src/ReplicatedStorage/KebabAssets.luau) | 360 |
| `KebabMain` | **Script** | ServerScriptService | [`src/ServerScriptService/KebabMain.server.luau`](src/ServerScriptService/KebabMain.server.luau) | 376 |
| `KebabLayout` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabLayout.luau`](src/ServerScriptService/KebabLayout.luau) | 269 |
| `KebabParts` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabParts.luau`](src/ServerScriptService/KebabParts.luau) | 410 |
| `KebabWorld` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabWorld.luau`](src/ServerScriptService/KebabWorld.luau) | 1096 |
| `KebabStructures` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabStructures.luau`](src/ServerScriptService/KebabStructures.luau) | 1826 |
| `KebabPlots` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabPlots.luau`](src/ServerScriptService/KebabPlots.luau) | 628 |
| `KebabEconomy` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabEconomy.luau`](src/ServerScriptService/KebabEconomy.luau) | 453 |
| `KebabCustomers` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabCustomers.luau`](src/ServerScriptService/KebabCustomers.luau) | 976 |
| `KebabEarners` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabEarners.luau`](src/ServerScriptService/KebabEarners.luau) | 479 |
| `KebabRebirth` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabRebirth.luau`](src/ServerScriptService/KebabRebirth.luau) | 77 |
| `KebabTutorial` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabTutorial.luau`](src/ServerScriptService/KebabTutorial.luau) | 242 |
| `KebabAmbient` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabAmbient.luau`](src/ServerScriptService/KebabAmbient.luau) | 224 |
| `KebabMonetization` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabMonetization.luau`](src/ServerScriptService/KebabMonetization.luau) | 156 |
| `KebabQuests` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabQuests.luau`](src/ServerScriptService/KebabQuests.luau) | 395 |
| `KebabQuiz` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabQuiz.luau`](src/ServerScriptService/KebabQuiz.luau) | 207 |
| `KebabQuizData` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabQuizData.luau`](src/ServerScriptService/KebabQuizData.luau) | 127 |
| `KebabPets` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabPets.luau`](src/ServerScriptService/KebabPets.luau) | 548 |
| `KebabDaily` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabDaily.luau`](src/ServerScriptService/KebabDaily.luau) | 94 |
| `KebabMaterials` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabMaterials.luau`](src/ServerScriptService/KebabMaterials.luau) | 114 |
| `KebabData` | ModuleScript | ServerScriptService | [`src/ServerScriptService/KebabData.luau`](src/ServerScriptService/KebabData.luau) | 571 |
| `KebabUIKit` | ModuleScript | StarterPlayer › StarterPlayerScripts | [`src/StarterPlayerScripts/KebabUIKit.luau`](src/StarterPlayerScripts/KebabUIKit.luau) | 408 |
| `KebabPanels` | ModuleScript | StarterPlayer › StarterPlayerScripts | [`src/StarterPlayerScripts/KebabPanels.luau`](src/StarterPlayerScripts/KebabPanels.luau) | 1068 |
| `KebabHatch` | ModuleScript | StarterPlayer › StarterPlayerScripts | [`src/StarterPlayerScripts/KebabHatch.luau`](src/StarterPlayerScripts/KebabHatch.luau) | 406 |
| `KebabFX` | ModuleScript | StarterPlayer › StarterPlayerScripts | [`src/StarterPlayerScripts/KebabFX.luau`](src/StarterPlayerScripts/KebabFX.luau) | 1224 |
| `KebabEarnerBoards` | ModuleScript | StarterPlayer › StarterPlayerScripts | [`src/StarterPlayerScripts/KebabEarnerBoards.luau`](src/StarterPlayerScripts/KebabEarnerBoards.luau) | 237 |
| `KebabEggStand` | ModuleScript | StarterPlayer › StarterPlayerScripts | [`src/StarterPlayerScripts/KebabEggStand.luau`](src/StarterPlayerScripts/KebabEggStand.luau) | 446 |
| `KebabClient` | **LocalScript** | StarterPlayer › StarterPlayerScripts | [`src/StarterPlayerScripts/KebabClient.client.luau`](src/StarterPlayerScripts/KebabClient.client.luau) | 1251 |
| `KebabWorldFX` | **LocalScript** | StarterPlayer › StarterPlayerScripts | [`src/StarterPlayerScripts/KebabWorldFX.client.luau`](src/StarterPlayerScripts/KebabWorldFX.client.luau) | 1065 |
| `KebabPetFollow` | **LocalScript** | StarterPlayer › StarterPlayerScripts | [`src/StarterPlayerScripts/KebabPetFollow.client.luau`](src/StarterPlayerScripts/KebabPetFollow.client.luau) | 732 |

🆕 = neu in dieser Version (`KebabShop` und `KebabStandBoard` sind entfallen – in Studio löschen, falls vorhanden). **Achtung:** `KebabUIKit`, `KebabPanels`, `KebabHatch`, `KebabFX` und `KebabEarnerBoards` sind **ModuleScripts**, die direkt **neben** `KebabClient` in `StarterPlayerScripts` liegen müssen (die Client-Scripts laden sie mit `script.Parent`).

Sonst brauchst du **keine** Objekte von Hand anzulegen: Welt, Remotes, NPC-Vorlagen und Kollisionsgruppen erzeugt das Spiel selbst.

---

## 4. Einrichtung in Roblox Studio (PC)

**Variante A – fertige Place-Datei (empfohlen):**
1. [`build/KebabEmpire.rbxlx`](build/KebabEmpire.rbxlx) herunterladen (auf GitHub: Datei öffnen → „Download raw file“).
2. Roblox Studio → *Datei → Öffnen* (bzw. *Open from File*) → `KebabEmpire.rbxlx`. Alle **37 Scripts** liegen am richtigen Ort.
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

## 7. Spielablauf, Geschäfte und Preise (🆕 Idle-Tycoon)

> 🆕 **Umbau nach dem Prinzip von „Sell Lemons“** – die *Spielmechanik* (Geschäfte mit Stufen, Manager, Felder nacheinander, Rebirth, Offline-Einnahmen) wurde nachgebaut. **Es wurde kein Code, kein Modell, kein Bild und keine Asset-ID aus der Sell-Lemons-Datei übernommen**; alles ist eigener Code mit Dönern statt Zitronen. Die Kunden-NPCs sind jetzt reine Deko – Geld kommt aus den Geschäften.

**Ablauf:** Begrüßung → „Los geht's!“ → aufs erste Feld treten (**Erster Dönerstand, $10**) → am Stand erscheint eine **Station** mit Anzeige → **Taste E** (bzw. Antippen) startet einen Verkauf, der Balken läuft 1 s, dann gibt es Geld (+ einmalig $25 Startbonus) → **auf das runde Feld der Station stellen**: solange du drauf stehst, wird Stufe um Stufe gekauft (erst langsam, dann immer schneller: 0,5 s → 0,1 s) → die nächsten Kauf-Felder (immer nur **4 gleichzeitig sichtbar**, in fester Reihenfolge) bringen neue Geschäfte, Multiplikatoren und **Manager**. Mit Manager läuft ein Geschäft **automatisch**, auch während du woanders bist.

**Geschäfte:** Jeder Durchlauf bringt *Verdienst = Grundwert × Stufe × 2^(Stufe ÷ 25) × Multiplikatoren der Felder × Bonus (Level, Pets, Rebirth-Multiplikator)*. Alle 25 Stufen verdoppelt sich der Wert (Meldung „⚡ Verdienst verdoppelt!“). Stufenpreis = Grundpreis × 1,12^(Stufe − 1), höchstens Stufe 500.

| # | Geschäft | Dauer | Verdienst Stufe 1 | Preis Stufe 2 | freigeschaltet durch | Manager |
|---|---|---|---|---|---|---|
| 1 | 🥙 Dönerstand | 1 s | $1 | $3 | Erster Dönerstand ($10) | Erster Mitarbeiter ($2.300) |
| 2 | ☀️ Sitzterrasse | 2 s | $24 | $90 | Sitzterrasse ($44.0K) | Zweiter Mitarbeiter ($940K) |
| 3 | 🍳 Profiküche | 3 s | $450 | $2.800 | Profiküche ($2.80M) | Dritter Mitarbeiter ($3.60M) |
| 4 | 🚗 Drive-In | 4 s | $8.000 | $93.6K | Drive-In-Schalter ($15.0M) | Vierter Mitarbeiter ($38.0M) |
| 5 | 🥩 Fleischproduktion | 6 s | $156K | $3.04M | Kühlhaus & Zutatenlager ($52.0M) | Produktionsleiter ($70.0M) |
| 6 | 🏭 Dönerfabrik | 8 s | $2.72M | $100.0M | Dönerfabrik ($270M) | Fabrikarbeiter ($400M) |
| 7 | 🚚 Lieferdienst | 12 s | $54.0M | $3.29B | Laderampe ($1.90B) | Lieferwagen ($3.30B) |
| 8 | 🏢 Döner-Konzern | 16 s | $960M | $110B | Unternehmenszentrale ($14.0B) | Geschäftsführer ($20.0B) |

| Nr. | Kauf-Feld | Preis | Wirkung |
|---|---|---|---|
| 1 | Erster Dönerstand | $10 | Neues Geschäft: 🥙 Dönerstand |
| 2 | Leuchtreklame | $84 | ×2 Verdienst Dönerstand |
| 3 | Zweiter Dönerspieß | $340 | ×2 Verdienst Dönerstand |
| 4 | Erster Mitarbeiter | $2.300 | 🤵 Manager: Dönerstand läuft automatisch |
| 5 | Soßen-Bar | $5.500 | ×3 Verdienst Dönerstand |
| 6 | Sitzterrasse | $44.0K | Neues Geschäft: ☀️ Sitzterrasse |
| 7 | Dönerladen | $58.0K | ×3 Verdienst Dönerstand |
| 8 | Getränkekühlschrank | $400K | ×2 Verdienst Dönerstand |
| 9 | Zweiter Mitarbeiter | $940K | 🤵 Manager: Sitzterrasse läuft automatisch |
| 10 | Blumenbeete | $1.10M | ×2 Verdienst Sitzterrasse |
| 11 | Firmenflaggen | $2.20M | ×2 Verdienst Sitzterrasse |
| 12 | Profiküche | $2.80M | Neues Geschäft: 🍳 Profiküche |
| 13 | Pommes-Fritteuse | $3.00M | ×2 Verdienst Profiküche |
| 14 | Dritter Mitarbeiter | $3.60M | 🤵 Manager: Profiküche läuft automatisch |
| 15 | Salat- & Soßenstation | $4.60M | ×3 Verdienst Profiküche |
| 16 | Lichterketten | $7.20M | ×2 Verdienst Sitzterrasse |
| 17 | Großes Restaurant | $8.80M | ×3 Verdienst Dönerstand |
| 18 | Drive-In-Schalter | $15.0M | Neues Geschäft: 🚗 Drive-In |
| 19 | Kundenparkplatz | $28.0M | ×2 Verdienst Drive-In |
| 20 | Vierter Mitarbeiter | $38.0M | 🤵 Manager: Drive-In läuft automatisch |
| 21 | Kühlhaus & Zutatenlager | $52.0M | Neues Geschäft: 🥩 Fleischproduktion |
| 22 | Fleisch-Produktionslinie | $60.0M | ×2 Verdienst Fleischproduktion |
| 23 | Produktionsleiter | $70.0M | 🤵 Manager: Fleischproduktion läuft automatisch |
| 24 | Fladenbrot-Bäckerei | $100M | ×3 Verdienst Fleischproduktion |
| 25 | Dönerfabrik | $270M | Neues Geschäft: 🏭 Dönerfabrik |
| 26 | Förderbänder | $340M | ×3 Verdienst Dönerfabrik |
| 27 | Fabrikarbeiter | $400M | 🤵 Manager: Dönerfabrik läuft automatisch |
| 28 | Verpackungsstation | $650M | ×2 Verdienst Dönerfabrik |
| 29 | Lagerhalle | $940M | ×2 Verdienst Dönerfabrik |
| 30 | Laderampe | $1.90B | Neues Geschäft: 🚚 Lieferdienst |
| 31 | Lieferwagen | $3.30B | 🤵 Manager: Lieferdienst läuft automatisch |
| 32 | Zweiter Lieferwagen | $6.60B | ×2 Verdienst Lieferdienst |
| 33 | Roller-Lieferzentrale | $9.20B | ×3 Verdienst Lieferdienst |
| 34 | Unternehmenszentrale | $14.0B | Neues Geschäft: 🏢 Döner-Konzern |
| 35 | Geschäftsführer | $20.0B | 🤵 Manager: Döner-Konzern läuft automatisch |
| 36 | Hubschrauberlandeplatz | $29.0B | ×2 Verdienst Döner-Konzern |
| 37 | Filiale Nord | $41.0B | ×3 Verdienst Döner-Konzern |
| 38 | Filiale Süd | $63.0B | ×3 Verdienst Döner-Konzern |
| 39 | Großfabrik | $110B | ×5 Verdienst Döner-Konzern |
| 40 | Goldenes Döner-Monument | $230B | ×2 alle Geschäfte |

**Rebirth (🔁 links im Menü):** 🆕 **Jeder Rebirth verdoppelt dauerhaft den Verdienst aller Geschäfte** – ×2 nach dem ersten, ×4 nach dem zweiten, ×8 nach dem dritten usw. Voraussetzung: im aktuellen Durchgang mit Geschäften **$2 Mrd.** verdient haben; jeder weitere Rebirth braucht **60-mal so viel** ($120 Mrd., $7,2 Bio., …). Zurückgesetzt werden Geld, Felder/Gebäude und Stufen; Multiplikator, Pets, Level, Aufgaben, Tagesbonus und Einstellungen bleiben. Das Fenster zeigt groß „Jetzt ×4 ➜ Nach dem Rebirth ×8“ und den Fortschritt; die Kachel bekommt ein rotes Abzeichen, sobald der Rebirth bereit ist. Doppelte Sicherheitsabfrage („Ja, Rebirth jetzt!“), alles wird auf dem Server geprüft.

**Lohnt sich der Rebirth?** Simulation (`npm run balance`, ohne Eier, der Bot macht den Rebirth sofort, wenn er bereit ist):

| Durchgang | Multiplikator | Voraussetzung | Dauer |
|---|---|---|---|
| 1 | ×1 | $2 Mrd. | 29 min |
| 2 | ×2 | $120 Mrd. | 28 min |
| 3 | ×4 | $7,2 Bio. | 25 min |
| 4 | ×8 | $432 Bio. | 12 min |
| 5 | ×16 | $25,9 Billiarden | 14 min |
| 6 | ×32 | $1,56 Trillionen | 67 min |
| 7 | ×64 | $93 Trillionen | > 4 h (Langzeitziel) |

Mit jedem Rebirth kommst du deutlich weiter, und die ersten Geschäfte sind viel schneller wieder da. Ab dem 6. Rebirth ist das Langzeitziel erreicht – dafür sind dann Pets, das Legendary Egg und die hohen Stufen wichtig. Die Werte stehen in `Config.Rebirth` (`multiplier`, `baseCost`, `costGrowth`).

**Offline-Einnahmen:** Wenn du mindestens 1 Minute weg warst, zahlen deine **automatischen** Geschäfte **50 %** ihres Einkommens nach, höchstens für **4 Stunden** – mit einem kleinen Fenster „Während du weg warst …“.

**Turbo-Grill (Game Pass, falls eingerichtet):** alle Durchläufe 15 % schneller.

**Balancing (ehrlich):** Die Preise wurden mit einem vereinfachten Bot eingestellt (`npm run balance`, rechnet nur mit den Formeln aus `KebabConfig`): neue Geschäfte nach etwa **3 / 9 / 16 / 24 / 35 / 51 / 69 min**, alles gekauft (Monument) nach rund **110 min** – ohne Pets, Quests und Rebirth (Tabelle in Abschnitt 8). Zusätzlich spielt in der Laufzeit-Simulation ein Bot 15 Minuten wie ein Mensch (E drücken, Felder kaufen, Stufen kaufen) – siehe Abschnitt 11. Wie es sich in echt anfühlt, musst du in Studio testen.

Alle Werte stehen in `src/ReplicatedStorage/KebabConfig.luau` (`Config.Earners`, `Config.ItemRoles`, `Config.PurchaseOrder`, `Config.Rebirth`, `Config.Offline`) und können dort angepasst werden (**Item- und Geschäfts-IDs nie umbenennen** – sie werden gespeichert). Die Positionen der Stationen stehen in `KebabLayout` (`StationPositions`, `PadPositions`).

---

## 8. Quests, Quiz, Eier & Pets, Level

### Quests (📜 Aufgaben)
* 🆕 **Zwei klar getrennte Arten** im Fenster 📜 Aufgaben (zwei Reiter):
* **⏱️ Sitzungsaufgaben** (8): *Dönerschicht* (X Döner verkaufen), *Persönlicher Service* (X Verkäufe selbst starten), *Umsatzziel* (X in dieser Sitzung verdienen), *Ausbau-Tag* (10 Geschäftsstufen kaufen), *Neues bauen* (Kauf-Felder kaufen), *Volle Produktion* (erscheint, sobald ein Geschäft einen Manager hat), *Glückspilz* (3 Eier öffnen; erscheint, sobald man sich Eier leisten kann), *Wissensdurst* (Quiz). **Jede gibt es genau einmal pro Spielsitzung.** Der Stand liegt nur im Speicher des Servers und wird nie gespeichert. Beim nächsten Beitritt beginnen alle wieder von vorn, mit Zielen passend zum dann aktuellen Einkommen.
* **🏆 Dauerhafte Meilensteine** (52): vom ersten Stand über *Stufe 25/100/250*, *Voll ausgebaut* (alle Felder eines Geschäfts), jedes neue Gebäude, *5/15/30/40 Felder*, *$1 Mio./10 Mio./1 Mrd./1 Bio. verdient*, Rebirths, *10/50/250 Eier*, *seltenes/episches/legendäres Pet entdeckt*, *5/10/20 Pets entdeckt* und *Goldschmied* (erste Pet-Schmiede) bis zum Imperiums-Denkmal. **Jeder genau einmal, für immer** (gespeichert in `data.Quests.Claimed`, eindeutige IDs). Der Fortschritt kommt aus gespeicherten Statistiken, deshalb bekommen auch alte Spielstände sofort ihren Fortschritt.
* **Regeln (serverseitig):** Fortschritt zählt nur durch echte Server-Ereignisse (Verkauf, Einnahme, Kauf, Stufe, Ei, richtige Quizantwort). Der Client kann nur „abholen“ anfragen. Erst wird „abgeholt“ markiert, dann bezahlt, deshalb geben doppelte Klicks und schnelle Anfragen **keine zweite Belohnung**. Belohnungen richten sich nach dem Einkommen (ca. 1 Minute) und lassen sich nicht ausnutzen, um Käufe zu überspringen. Der Menüknopf zeigt die Zahl abholbarer Aufgaben.

### Quiz (❓ am Brunnen oder im Menü)
* 36 Fragen in 3 Schwierigkeiten (🟢 leicht, 🟡 mittel, 🔴 schwer, 🎲 Zufall). Antworten werden vom Server gemischt; **der Client erfährt die richtige Antwort erst nach dem Antworten**.
* Sofortige Rückmeldung (grün/rot), Erklärung, Belohnung: Geld (wächst mit deinem Einkommen: 45/90/180 Sekunden Einnahmen, mindestens $100/$250/$600) + XP (15/25/40).
* **Gegen Farming:** 20 s Cooldown nach jeder Antwort (gespeichert, gilt auch nach Rejoin), Antworten unter 1,5 s werden abgelehnt, Zeitlimit 90 s, keine „Neu würfeln“-Möglichkeit, **jede Frage wird nur einmal mit Geld belohnt**. Sind alle beantwortet, gibt es einen Übungsmodus (nur 5 XP).
* Neue Fragen: in `ServerScriptService › KebabQuizData` ergänzen (`id` eindeutig, `correct` = Nummer der richtigen Antwort).

### Eier & Pets (🥚 / 🐾)

**Ablauf (🆕 wie in Pet-Simulatoren):** Zu einem der 4 Ei-Stände am Brunnen gehen → über dem Ei schwebt eine **Karte mit allen 5 Pets, Seltenheit und Chance**; Pets, die du noch nie gezogen hast, sind **schwarze Silhouetten mit „???“** (auch die Figuren am Stand sind für dich schwarz) → unten erscheint eine Leiste mit runden Knöpfen: **E = 1 Ei öffnen**, **R = 3 Eier öffnen** (dreifacher Preis), **T = Auto** (öffnet immer weiter, bis das Geld nicht reicht, du weggehst oder T erneut drückst) und **⚙ Auto-Delete** → der **Server prüft (Geld, Inventar, ob du wirklich am Stand stehst) und zieht** → Schlüpf-Animation → das Pet ist entdeckt und auf der Karte in Farbe zu sehen. Es gibt **keine Stufen-Sperre** mehr: jedes Ei kann man öffnen, sobald man es bezahlen kann.

**Auto-Delete:** am Stand per ⚙ einstellbar für Gewöhnlich, Ungewöhnlich und Selten (Episch/Legendär nie). Gelöscht werden nur Pets, die du schon kennst – ein **neues Pet wird immer behalten**. Gelöschte Pets zählen trotzdem als geöffnet.

| Ei | Preis | Common 70 % | Uncommon 20 % | Rare 7 % | Epic 2,9 % | Legendary 0,1 % |
|---|---|---|---|---|---|---|
| **Basic Egg** (Wiesen-Ei) | $50 Mio. | Bello der Welpe ×1,05 | Mimi die Halstuch-Katze ×1,1 | Koch-Hoppel ×1,2 | Flammenfuchs ×1,35 | Goldene Glückskatze ×1,6 |
| **Premium Egg** (Imbiss-Ei) | $10 Mrd. | Pommi die Pommes ×1,15 | Ayri die Ayran-Flasche ×1,25 | Döni der Spieß ×1,4 | Wok-Meister Panda ×1,7 | Soßen-Krake Sultan ×2,2 |
| **Elite Egg** (Kristall-Ei) | $500 Mrd. | Kristall-Igel ×1,3 | Frost-Pinguin ×1,5 | Eulen-Magier ×1,8 | Kristall-Einhorn ×2,3 | Sternenwal ×3,2 |
| **Legendary Egg** (Kosmos-Ei) | $20 Bio. | Lava-Schildkröte ×1,6 | Robo-Wachhund ×2 | Phönix ×2,6 | Goldener Döner-Drache ×3,5 | Sonnenkaiser Leo ×5 |

* **Drop-Chancen** sind als ganzzahlige Gewichte von 10.000 hinterlegt (7000 / 2000 / 700 / 290 / 10) – Summe exakt 100 %, keine Rundungsfehler. Das Modul prüft beim Start, dass jedes Ei genau 5 Pets hat, die Seltenheiten in Reihenfolge sind, die Summe 100 % ergibt und seltenere Pets stärker sind. Die Chancen stehen an der Station, im Menü und im Bestätigungsfenster.
* **Seltenheit ≠ Stärke:** Die Seltenheit bestimmt nur die Chance; der Multiplikator steht separat in der Konfiguration. In jedem Ei ist das seltenste Pet das stärkste, und jedes teurere Ei ist in jeder Seltenheit stärker als das vorherige.
* **Verrechnung mehrerer Pets (additiv, nicht exponentiell):** `Pet-Multiplikator = 1 + Σ (Multiplikator − 1)` über alle ausgerüsteten Pets, **höchstens ×12**. Beispiel: ×1,5 + ×1,2 + ×1,1 → ×1,8 (nicht ×1,98). Er wirkt **einmal** auf den Verdienst aller Geschäfte: `Verdienst = Basis × (1 + Level-Bonus) × Pet-Multiplikator × Rebirth-Multiplikator`. Quest-, Quiz- und Robux-Belohnungen werden nicht multipliziert.
* **Pet-Plätze:** 3 frei; 4. Platz $20 Mrd., 5. Platz $1 Bio. (ohne Stufen-Sperre). „⭐ Beste ausrüsten“ wählt automatisch die stärksten.
* 🆕 **Inventar „Meine Pets“** (nur eigene Pets): links ein **Raster** mit allen eigenen Pets (gleiche Art und Stufe zusammengefasst, „×5“ = Anzahl, ✔ = ausgerüstet, ⭐/💎 = Stufe), rechts der **Detailbereich** des gewählten Pets: großes Bild, Name, Seltenheit, Multiplikator, Besitz/ausgerüstet und die Knöpfe Ausrüsten, Ablegen, 🔨 Schmiede und Freilassen (mit Bestätigung). Jedes gezogene Pet ist ein eigenes Exemplar; höchstens 150 (DataStore-Größe).
* 🆕 **Pet-Schmiede (bewusste Verbesserung, nichts passiert automatisch):** **5 gleiche Pets** (gleiche Art und Stufe) + Geld ergeben **1 Pet eine Stufe höher**: Normal → ⭐ **Gold** → 💎 **Diamant** (Höchststufe). Art und Seltenheit bleiben gleich, nur der Bonus wächst: `Multiplikator = 1 + (Basis − 1) × Faktor`, Gold ×1,75, Diamant ×3 (Beispiel Flammenfuchs ×1,35 → Gold ×1,61 → Diamant ×2,05). **Kosten:** Ei-Preis × 2 (Gold) bzw. × 4 (Diamant). Das Fenster zeigt vorher alten und neuen Wert, Fortschritt „3/5 Pets“ und die Kosten. **Erst der zweite Klick** („✔ Wirklich schmieden?“, Hinweis „5 Pets werden verbraucht“) schickt die Anfrage. Der **Server prüft** Pet-Art, Stufe (keine Kommazahlen, keine Stufe über Diamant), Anzahl, Besitz und Geld. Zuerst werden nicht ausgerüstete Exemplare verbraucht; wird ein ausgerüstetes gebraucht, nimmt das neue Pet seinen Platz ein. Eine wiederholte Anfrage-ID wird nicht doppelt ausgeführt. Der Gesamt-Multiplikator bleibt bei **höchstens ×12**, deshalb kann die Schmiede die Wirtschaft nicht sprengen. Gold-Pets tragen eine kleine Krone und Goldfunken, Diamant-Pets einen schwebenden Diamanten.
* 🆕 **Namensschilder über Pets:** klein (Name und Stufe in der Seltenheitsfarbe), erscheinen **erst aus der Nähe** (eigene Pets ab 16 Studs, fremde ab 10 Studs Kamera-Entfernung) und **blenden weich ein und aus**. Fremde Pets zeigen ihr Schild erst näher, damit es bei vielen Pets kein Gedränge gibt. Die Chance-Anzeigen über den Figuren am Ei-Stand sind nur noch aus ≤ 26 Studs sichtbar.
* **Sicherheit:** Ziehung nur auf dem Server (`Random`, Gewichte aus der Server-Kopie der Konfiguration). Der Client schickt nur Ei-ID und Anfrage-ID. Geprüft werden: gültiges Ei, Abstand zum Stand, Inventarplatz, Geld (Abbuchen + Ziehen ohne Unterbrechung), nur eine Ziehung gleichzeitig pro Spieler, Rate-Limit. Eine **wiederholte Anfrage-ID** liefert das alte Ergebnis ohne neue Abbuchung (keine Doppelzahlung, keine Gratis-Ziehung). Ausrüsten/Ablegen/Freilassen nur für eigene Exemplare.
* **Animation (🆕 KebabHatch):** Die Eier (1 oder 3 nebeneinander) springen in die Bildschirmmitte, **wackeln immer stärker** (Funken), dann **Blitz – das Ei platzt** und das Pet erscheint mit drehendem **Strahlenkranz in der Seltenheitsfarbe**, darunter Seltenheit, Name, Chance und Multiplikator, „**NEU!**“ beim ersten Mal bzw. „🗑️ Auto-Delete“. Legendär: goldener Schimmer, längere Anzeige, Meldung „🌟 LEGENDÄR!“ und Servermeldung an die anderen Spieler. **Antippen überspringt**; im Auto-Modus ist die Anzeige kürzer. Während der Animation sind Meldungen und die Leiste ausgeblendet. „Effekte reduzieren“ kürzt die Animation.
* **Sounds:** Es sind **keine Sound-IDs eingetragen** (ich erfinde keine). Eigene IDs jetzt zentral in `ReplicatedStorage › KebabSounds` eintragen (`hatchShake`, `hatchCrack`, `hatchReveal`, `hatchEpic`, `hatchLegendary`), siehe Abschnitt 10. Ohne IDs läuft alles stumm.
* **Pets folgen:** Formation für bis zu 5 Pets hinter dem Spieler, weiches Nachziehen, Laufhüpfer, fliegende Pets (Krake, Eule, Wal, Phönix, Drache) schweben, Bodenhöhe per Raycast, verankert ohne Kollision. Aura-Ringe (Epic/Legendary) pulsieren, Heiligenschein bei Legendary.
* 🆕 **Pet-Animationen:** Beim **Ausrüsten** ploppt das Pet mit Funken in seiner Seltenheitsfarbe auf (wächst von klein auf groß), beim **Ablegen** schrumpft es, dreht sich, steigt auf und verschwindet. Pets, die bleiben, werden dabei nicht neu erzeugt (kein Flackern). Nach einem **eigenen Verkauf** machen deine Pets einen Freudensprung mit Drehung; stehst du still, **setzen sie sich** und schauen sich um.

**Balancing** (🆕 `npm run balance`, vereinfachter Bot nur mit den Formeln aus `KebabConfig`; im zweiten Lauf gehen 25 % des Einkommens in Eier, die besten Pets werden ausgerüstet):

| Neues Geschäft | ohne Eier | mit Eiern |
|---|---|---|
| ☀️ Sitzterrasse | 2,8 min | 2,8 min |
| 🍳 Profiküche | 8,8 min | 8,8 min |
| 🚗 Drive-In | 16,1 min | 18,8 min |
| 🥩 Fleischproduktion | 23,9 min | 27,9 min |
| 🏭 Dönerfabrik | 35,4 min | 38,6 min |
| 🚚 Lieferdienst | 51,4 min | 49,2 min |
| 🏢 Döner-Konzern | 68,7 min | 61,0 min |
| Monument (alles gekauft) | 110 min | 83 min (Pet-Multiplikator ×2,65, 56 Eier) |

🆕 Die Ei-Preise wurden für die neue Wirtschaft stark erhöht (vorher hätten Eier das Spiel auf weniger als die Hälfte verkürzt: ×7,5 nach 1.500 Eiern). Jetzt kosten Eier anfangs etwas Tempo und lohnen sich später spürbar. Das Legendary Egg ($20 Bio.) ist bewusst ein Ziel für die Zeit nach dem ersten Rebirth. Alle Werte stehen zentral in `KebabPetConfig`.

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
| 3 | Draufstellen (oder „Bauen“ halten) → das Pad gibt sofort nach, der Server bucht ab ($10), das Hologramm löst sich auf und der **Stand baut sich auf**. Daneben erscheint die **Station** mit schwebender Anzeige. | Siehe „Bau- und Kaufanimationen“. Schritt 3. |
| 4 | 🆕 Banner: *„Verkaufe deinen ersten Döner: Geh zur Station und drück E (am Handy: Knopf antippen).“* – der Pfeil zeigt auf die Station. **E** startet einen Durchlauf, der Balken läuft 1 s, dann gibt es Geld (+„+$X“ an der Anzeige) und einmalig den **Startbonus $25**. | `Earners.startCycle` (nur in der Nähe der eigenen Station), Bonus nur einmal (Flag `Tutorial.Bonus` wird *vor* der Auszahlung gespeichert). Schritt 4. |
| 5 | 🆕 *„Stell dich auf das runde Feld der Station – das kauft Stufe 2 für $3.“* – draufstellen kauft Stufe um Stufe (erst langsam, dann schneller), solange Geld da ist. | `Earners.startBuying`: Server prüft Abstand (≤ 5,6 Studs) und Geld bei jeder Stufe. |
| 6 | Erste Stufe gekauft → **„🎉 Du bist startklar!“** – ab jetzt freies Spiel. Unten zeigt **„Nächster Kauf“** immer das nächste Feld. | Schritt 5 = fertig, wird gespeichert und erscheint nie wieder. |

* **Überspringen** jederzeit (Banner, Begrüßung oder *Optionen*). Wer schon etwas erledigt hat (z. B. alte Spielstände), springt automatisch zum passenden Schritt.
* **Tipps, wenn man hängt** (je Schritt nur einmal, als kleine Meldung): nach 25 s ohne Bauen, nach 15 s ohne Verkauf, nach 20 s ohne Stufenkauf.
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
| Mehrere Käufe/Stufen hintereinander | der Kauf-Ton wird bei jedem weiteren Kauf innerhalb von 2 s etwas höher |
| Neuer Kauf freigeschaltet | leuchtender Umriss am Pad (auch durch Wände sichtbar) + „NEU!“-Zeiger am Bildschirmrand; verschwindet, wenn du da bist oder gekauft hast (max. 3 gleichzeitig, nach 40 s) |
| 🆕 Station (Geschäft) | Anzeige mit Fortschrittsbalken; bei jeder Auszahlung hüpft der Betrag und „+$X“ steigt auf; Preis der nächsten Stufe wird grün, sobald bezahlbar |
| Mitarbeiter einstellen | Figur steigt mit Funkeln aus dem Boden, Banner „… eingestellt!“ |
| 🆕 Stufe kaufen (auf dem Stations-Feld) | grüner Ring am Feld, Kauf-Ton wird höher; alle 25 Stufen Meldung „⚡ Verdienst verdoppelt!“ |
| 🆕 Rebirth | großes Banner + Konfetti, Grundstück wird zurückgesetzt |
| 🆕 Zurück nach einer Pause | Fenster „Während du weg warst …“ mit den Offline-Einnahmen |
| Geld verdienen | Zähl-Animation der Geldanzeige, „+$X“ an der Station; beim Verkauf per E springen deine Pets vor Freude |
| Produktion | Balken über dem größten Produktionsgebäude, alle 5 s „+$…“ |
| Neue Unternehmensstufe | großes Banner mit freigeschalteten Objekten, Konfetti, Lichtsäule am Tor, **neue Laternen** entlang der Einfahrt (2 pro Stufe, Fahnen ab Stufe 5, golden auf Stufe 9) |
| Geld-Meilenstein ($1.000, $10.000, …) | Banner + Münzen (je Meilenstein einmal) |
| Quest/Meilenstein erreicht / abgeholt | Meldung, Ton, rotes Abzeichen an „Aufgaben“ / Münzen fliegen zur Geldanzeige, Konfetti |
| Level-Aufstieg | Meldung, Level-Anzeige pulsiert |
| Türen | Schiebetüren an Laden, Hallen und Zentrale öffnen sich, wenn Spieler oder Kunden davorstehen |
| Ei kaufen / öffnen / seltenes Pet | mehrphasige Ei-Animation (Abschnitt 8) |
| Pet ausrüsten / ablegen | Pet ploppt mit Funken auf / schrumpft und verschwindet |
| Teleport Heim ↔ Markt | kurze Blende, Lichtsäule und Ring am Ziel |
| Kunden | laufen mit Roblox-Standardanimation, Ungeduld-Sprechblase, jubeln oder winken mit Döner in der Hand |
| Mitarbeiter | erkennbare Tätigkeiten: bedienen (reicht Döner über die Theke), schneiden, Maschine bedienen, packen, tragen, Büro, Pause (streckt sich) |
| Marktbesucher | schlendern um den Brunnen, schauen Ei-Stationen und Quiz an, zeigen darauf, jubeln, winken, kurze Sprechblasen |

### 🆕 „Nächster Kauf“ & Wegweiser

* Unten in der Mitte: Symbol, Name und Kurzwirkung des **nächsten Kauf-Felds** (z. B. „Leuchtreklame ×2 🥙“), Balken *Geld / Preis* bzw. „✅ Jetzt kaufbar“ und **📍** – zeigt Pfeil und Ring zum Feld.
* 🆕 Erinnerungen an Käufe gibt es nicht mehr – nur eine **kleine Meldung „🏗️ Neues Gebäude freischaltbar: …“**, sobald du ein neues Geschäft bezahlen kannst (einmal je Gebäude). Hinweise zu Stufen gibt es nur im Tutorial.
* Meilensteine und Aufgaben stehen im Fenster **📜 Aufgaben** (rotes Abzeichen, wenn etwas abzuholen ist) – nicht mehr dauerhaft im HUD, damit der Bildschirm frei bleibt.

### Effekte reduzieren & Leistung

* **Optionen → „✨ Effekte reduzieren“:** Bau-Animation 0,45 s, weniger Partikel, Mitarbeiter-Animation nur jedes 3. Bild, kürzere Ei-Animation, keine Pet-Partikel.
* Effekte nur in Sichtweite (≤ 450 Studs), Mitarbeiter ≤ 130 Studs, Türen ≤ 220 Studs, Pets ≤ 220 Studs. Banner kommen nacheinander (max. 4 in der Warteschlange, gewöhnliche werden verworfen, Stufen-Banner nie), 🆕 warten, solange ein Fenster offen ist, und lassen sich antippen zum Schließen. Derselbe Sound höchstens alle 0,06 s.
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

### 🆕 Eigene 3D-Pets und Autos importieren (einmalig, ca. 3 Minuten)

Meshes müssen in **deinem** Roblox-Konto hochgeladen werden, das kann nur Studio. Deshalb liegen die Modelle als Importdateien bereit:

| Datei | Inhalt | Lizenz |
|---|---|---|
| [`assets/pets/KebabPets.glb`](assets/pets/KebabPets.glb) | alle 20 eigenen Pets (je ein Modell mit benannten Teilen) | selbst erstellt, gehört dir |
| [`assets/vehicles/KebabCars.glb`](assets/vehicles/KebabCars.glb) | 5 Autos (sedan, hatchback, van, taxi, pickup) | CC0, Kenney ([Lizenz](assets/vehicles/LICENSE-Kenney-CarKit.txt)) |

1. Studio öffnen → Reiter **Home** oder **Avatar** → **Import 3D**. `assets/pets/KebabPets.glb` wählen.
2. Im Import-Fenster die Voreinstellungen lassen (Upload an), **Import** klicken. Im Workspace erscheint ein Modell **KebabPets** mit 20 Pets.
3. **KebabPets** im Explorer in **ReplicatedStorage › KebabAssetOverrides** ziehen. Der Ordner ist in der Place-Datei schon da; sonst einen Ordner mit genau diesem Namen anlegen.
4. Dasselbe mit `assets/vehicles/KebabCars.glb` → Modell **KebabCars** ebenfalls nach **KebabAssetOverrides**.
5. **Play** drücken und ein Ei öffnen. Das Spiel nimmt automatisch die eigenen Pets: Sie haben Vorrang vor den Pets aus dem $40-Paket, und die eingebauten Pets bleiben als Rückfall. Größe, Bodenhöhe, Farben und Materialien stellt das Spiel selbst ein, über das automatisch erzeugte Modul `KebabPetPalette`.
6. Schauen Pets oder Autos **rückwärts**, am Modell **KebabPets** bzw. **KebabCars** das Attribut `YawOffset` = `180` setzen. Das gilt dann für alle darin.

**Ehrlich:** Den Import selbst konnte ich nicht ausführen. Der Code findet die Pets aber in allen üblichen Varianten: Modell je Pet, Ordner je Pet, oder Teilnamen mit Präfix wie `dog_Body`. Getestet ist das mit nachgestellten Importen (`tests/simulation/ownpets.luau`).

**Leistung:** Ein Pet hat ca. 14.000–33.000 Dreiecke. Roblox reduziert Meshes in der Entfernung automatisch. Wird es auf schwachen Handys eng, in `tools/petgen/petgen.py` `max_tris` senken und die Datei neu erzeugen: `python3 tools/petgen/petgen.py`. Das erzeugt die GLB und das Farb-Modul neu.

**Pets ändern oder neue bauen:** Jedes Pet ist eine Python-Funktion in `tools/petgen/petgen.py` aus Grundformen (Kugeln, Kapseln, Kegel, Ringe …), die weich verbunden werden. Benannte Teile animiert das Spiel automatisch: `EarL/EarR` (Ohren), `Tail` (Schwanz), `WingL/WingR` (Flügel/Flossen), `Eyes`/`Shine` (Blinzeln), `ArmR` (Winken). Vorschau: `node tools/petgen/render.mjs bild.png dog,cat` (braucht `three` und Playwright).

### 🆕 Pet-Modelle und Natur aus deinen Dateien (Asset-Bibliothek)

**Neu: schon in der Place-Datei.** Du hast geschrieben, dass alle angehängten Dateien dir gehören und verwendet werden dürfen. Deshalb liegen die passenden Modelle jetzt fertig in `build/KebabEmpire.rbxlx` unter **ReplicatedStorage › KebabAssetOverrides**:
* **Pets** (aus *$40 Pet System*): **Dog** → Bello, **Cat** → Mimi, **Fox** → Flammenfuchs, **Squid** → Soßen-Krake, **Penguin** → Frost-Pinguin, **Unicorn** → Kristall-Einhorn, **Whale** → Sternenwal, **Turtle** → Lava-Schildkröte, **Phoenix**, **Dragon** → Döner-Drache, **Lion** → Sonnenkaiser Leo. Die anderen 9 Pets (Hoppel, Glückskatze, Pommi, Ayri, Döni, Panda, Igel, Eule, Robo-Hund) gibt es im Paket nicht. Sie bleiben eingebaut.
* **Nature / Props** (aus *Dino Tycoon*): Laubbäume, Pflanzen, Blumen, Steine, Gras und eine Straßenlaterne.

Hast du schon einen eigenen Place, ziehe einfach [`build/KebabAssetLibrary.rbxmx`](build/KebabAssetLibrary.rbxmx) nach **ReplicatedStorage**, mit demselben Ergebnis. Schauen Pets in die falsche Richtung, am Modell das Attribut `YawOffset` = `180` (oder `90`) setzen. Größe und Bodenhöhe passt das Spiel an. Seltenheit, Chancen, Multiplikator und Name bleiben unsere, nur das Aussehen kommt aus dem Paket.

**Ehrlich:** Die Meshes und Texturen liegen auf den Roblox-Servern und waren für mich nicht abrufbar. Ich kenne Größen und IDs, habe das Aussehen aber **nicht gesehen**. Prüfe deshalb in Studio, ob dir die Bäume und Pets gefallen. Gefällt dir etwas nicht, lösch es einfach aus dem Ordner (zum Beispiel `Nature › Trees › Tree_07`), dann wird es nicht mehr verwendet. Wie man weitere Modelle aus einer Datei übernimmt, steht in [`docs/ANALYSE.md`](docs/ANALYSE.md).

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
| Erinnerung, wenn man sich etwas leisten kann | 🆕 nur noch für neue Gebäude: kleine Meldung „Neues Gebäude freischaltbar“ |
| 🆕 Einkommens-Objekte mit Stufen, Durchlauf-Balken und Verdienst-Anzeige; Stufen kaufen durch Draufstehen (immer schneller) | `KebabEarners` + `KebabEarnerBoards` (8 Döner-Geschäfte, eigene Formeln und Preise) |
| 🆕 Manager machen ein Geschäft automatisch; Felder erscheinen nacheinander | Mitarbeiter-Felder = Manager, `Config.PurchaseOrder` (immer 4 sichtbar) |
| 🆕 Wiedergeburt mit Multiplikator, Offline-Einnahmen | `KebabRebirth` (×2 je Rebirth, steigende Voraussetzung), Offline 50 % für max. 4 h |

Du hast mich danach gebeten, das Spiel „genau wie Sell Lemons“ nachzubauen und auch Code zu kopieren. **Das Kopieren habe ich abgelehnt** (fremder, dekompilierter Code und fremde Assets). Nachgebaut wurde stattdessen das **Spielprinzip** mit komplett eigenem Code, eigenen Zahlen und eigenen Part-Modellen. **Nicht übernommen:** Minispiele, Handy-Angebote, Freundes-Bonus.

### Referenzen (ehrlich)

Ich konnte weder Roblox Studio noch die Toolbox öffnen – **es sind keine Creator-Store-Modelle oder -Sounds eingebaut**, nur die Möglichkeit, sie ohne Code-Änderung einzusetzen. Die Bau-Animation folgt dem in der Roblox-Community üblichen Vorgehen für Tycoon-Käufe (Endposition merken, Teile versetzen und unsichtbar machen, zurück-tweenen und **am Ende exakt zurücksetzen**, weil Tweens nicht immer genau ankommen), vgl. die DevForum-Threads [„How to make animations for tycoon purchases“](https://devforum.roblox.com/t/how-to-make-animations-for-tycoon-purchases/913573) und [„How to tween parts in a model for a tycoon game“](https://devforum.roblox.com/t/how-to-tween-parts-in-a-model-for-a-tycoon-game/1393412). Die Ei-Animation orientiert sich am bekannten Muster von Pet-Spielen (Ei zittert stärker, Blitz, Seltenheitsfarben).

---

## 11. Wie wurde getestet? (ehrlich)

Ich konnte **nicht in echtem Roblox** spielen. Stattdessen:

1. **Typprüfung** aller Dateien mit dem offiziellen Luau-Analyzer gegen Roblox-API-Definitionen (luau-lsp) – keine echten Typfehler (nur Hinweise wie ungenutzte Variablen).
2. **Laufzeit-Simulation** (`tests/simulation`): eine nachgebaute Roblox-Umgebung mit virtueller Zeit, die die **echten** Spieldateien ausführt (Server, alle drei LocalScripts und die Client-Module) und **jede gesetzte Eigenschaft, Klasse und jeden Enum-Wert gegen die Roblox-API prüft**. Tweens laufen dort wie in Roblox schrittweise (mit Easing). Aktueller Stand: **0 Laufzeitfehler, 0 fehlgeschlagene Prüfungen (14.081 Einzelprüfungen)**. Geprüft u. a.:
   - 🆕 **Spielstart:** Begrüßung mit „Los geht's“ sichtbar; vorher steht der Spieler noch nicht auf dem Grundstück; danach direkt neben dem ersten Pad (Schritt 2), „continue“ nur einmal; Pfeil, Zielring und Banner vorhanden; Bauplan-Hologramm am Pad.
   - 🆕 **Bau-Animation:** neue Teile sind markiert (`Built`, `BuildSeq`, `BuildTime`), die Animation läuft im Client (Teile im Flug, nur lokal ausgeblendet, unsichtbare Kollisions-Kopien vorhanden), und **danach steht jedes Teil exakt an der Server-Position** mit unveränderter Transparenz und Kollision (Vergleich mit einem frischen Server-Neubau); die Kollisions-Kopien sind wieder weg; ein normaler Neubau (z. B. beim Beitritt) wird nicht animiert.
   - 🆕 **Idle-Kern (`idle.luau`):** Reihenfolge aller 40 Felder, jedes Geschäft hat Freischalt- und Manager-Feld; **nur die nächsten 4 Felder sind sichtbar**, ein späteres Feld lässt sich auch per Remote nicht vorziehen; Leuchtreklame verdoppelt den Dönerstand exakt; mit Manager läuft der Stand automatisch (Prompt verschwindet, Anzeige „Automatisch“, Einkommen in 10 s ≈ Wert/Dauer × 10); Stufe 25 verdoppelt; unbekannte/gesperrte Geschäfte und fehlendes Geld werden abgelehnt; alles kaufen → 8 Stationen, alle automatisch, keine Felder mehr; **Rebirth** (×2 je Rebirth, Voraussetzung steigt; 1 $ zu wenig → abgelehnt; mit genug Einnahmen: Geld/Felder/Stufen zurück, Pets bleiben, Verdienst exakt ×2, kein zweiter Rebirth ohne neue Einnahmen); **Offline-Einnahmen** (1 h → genau 50 %, Fenster erscheint; 48 h → auf 4 h gedeckelt; 10 s → nichts).
   - 🆕 **Spieler-Ablauf (`player.luau`):** Station erscheint nach dem Stand-Kauf, Prompt mit Taste E, Pfeil zeigt auf die Station; aus 60 Studs Entfernung kein Verkauf; Verkauf → Balken läuft, Spam startet keinen zweiten Durchlauf, Geld = Wert + $25 Startbonus; aufs Feld stellen kauft sofort Stufe 2, Draufbleiben kauft weiter, bis das Geld nicht mehr reicht; Heruntergehen stoppt das Kaufen.
   - 🆕 **Stations-Feld (`anim.luau`):** ohne Geld kein Kauf und **genau eine** Ablehnung (rot wackelndes Feld), Anzeige zeigt „⬆ Stufe N: $X“; kommt Geld, während man draufsteht, wird sofort gekauft; mit genug Geld zeigt die Anzeige „⬆ Aufs Feld“.
   - 🆕 **Echte Eingänge (`geometry_idle.luau`):** alle 15 Eingänge des voll ausgebauten Grundstücks haben einen freien Laufweg (von 3 Studs draußen bis 6 Studs drinnen, in Körperhöhe keine kollidierenden Teile) – dabei wurde eine Arbeitsplatte im Laden gefunden und gekürzt, die direkt hinter der neuen Tür stand. 🆕 Das gilt auch mit der neuen **Einrichtung** (Kisten, Regale, Stapler …): Eingänge, Stationen und Kauf-Felder bleiben frei – für jede der 40 Ausbaustufen wird das Grundstück dafür außerhalb der Welt nachgebaut.
   - 🆕 **Lage (`geometry_idle.luau`):** keine Station und kein Kauf-Feld steckt in einem Gebäude, das zu dem Zeitpunkt schon steht; Felder halten Abstand zu Stationen und untereinander (dabei wurde ein Feld gefunden und verschoben, das im Förderband der Produktion lag).
   - 🆕 **Bot spielt 15 Minuten** wie ein Mensch (E drücken, nächstes Feld kaufen, Stufen mit dem besten Verhältnis), und zwar **nach einem Rebirth (×2)** mit den Pets aus den vorherigen Tests: nach 15 Minuten **27 Felder**, Profiküche nach 3,1 min, Drive-In nach 6,0 min, **Dönerfabrik nach 13,2 min**, Einkommen $73,2 Mio./s. 🆕 Mit der **strengen Kaufreihenfolge** (nur das nächste Feld kaufbar) bleibt das Tempo praktisch gleich, weil die Reihenfolge schon nach Preis sortiert war. Zum Vergleich ohne Rebirth (vorherige Version, gleiche Bedingungen sonst): Drive-In erst nach 11,4 min – der ×2-Multiplikator macht den neuen Durchgang spürbar schneller.
   - 🆕 **NEU-Hinweise & Meldungen:** Nach einem Kauf erscheint das nächste Feld mit Umriss und Zeiger; geht man hin, verschwindet beides. Sobald ein neues Gebäude bezahlbar ist, kommt **genau eine** kleine Meldung „Neues Gebäude freischaltbar“ (vorher keine, keine allgemeine Kauf-Erinnerung mehr). Nach dem Tutorial zeigt die große Stations-Anzeige keinen Stufen-Hinweis mehr, der Preis steht klein über dem Feld und wird grün, wenn bezahlbar.
   - 🆕 **Ei-Stände (`eggs.luau`):** Karte über dem Ei mit allen Chancen, alle Pets zuerst schwarz mit „???“, Vorschau-Figuren am Stand schwarz; Schild und Stand verraten keine Pet-Namen; weg vom Stand wird das Öffnen abgelehnt (nichts abgebucht), am Stand erscheint die Leiste mit Preis; nur 1 oder 3 Eier; **E**: genau ein Ei bezahlt, Animation (nach 1 s wackelt das Ei noch, danach Pet mit Name und „NEU!“), danach Pet im Inventar und auf der Karte in Farbe, Vorschau-Figur wieder farbig; **R**: drei Eier, dreifacher Preis, Überspringen springt zum Ergebnis; **Auto-Delete** für Gewöhnlich gespeichert (Haken sichtbar), Legendär nicht löschbar, bekannte Gewöhnliche werden nicht behalten, neue Pets schon; **T**: öffnet genau so viele Eier, wie das Geld reicht, und schaltet sich dann aus; Weggehen beendet Auto; Menü „Meine Pets“ zeigt nur eigene Pets und keine Eier.
   - 🆕 **Aufgaben (`features.luau`):** mindestens 40 Meilensteine und 6 Sitzungsaufgaben; Meilenstein genau einmal abholbar; unbekannte/unfertige IDs abgelehnt; Sitzungsaufgaben stehen **nicht** im Spielstand; Fortschritt nur über Server-Ereignisse; Belohnung genau einmal, auch nach 400 s Warten kein zweites Mal; **neuer Beitritt = neue Sitzung** (Aufgabe beginnt von vorn, Meilenstein bleibt abgeholt); Stufen- und Kauf-Ereignisse zählen; NaN/negative Mengen werden ignoriert; „Volle Produktion“ erst mit Manager.
   - 🆕 **Kaufreihenfolge (`anim.luau`):** nur das nächste Feld ist kaufbar, die zwei folgenden sind Vorschau-Felder **ohne Kauf-Prompt**, ein Vorschau-Feld lässt sich auch per Remote nicht kaufen (Meldung nennt das Feld, das zuerst dran ist); nach dem Kauf wird das nächste Feld kaufbar und bekommt den NEU-Hinweis.
   - 🆕 **Pet-Schmiede (`pets2.luau`):** Werte und Kosten der Stufen; Stufen-Werte werden begrenzt (auch NaN/Text/zu groß); Attribut `EquippedPets` wird sicher gelesen; 4 Pets reichen nicht; ungültige Stufen/Pets abgelehnt **ohne Abbuchung**; zu wenig Geld → nichts verbraucht; Erfolg: genau 5 verbraucht, 1 Gold-Pet, exakter Preis, Zähler `Fusions`; ausgerüstetes Pet bleibt, wenn genug freie Exemplare da sind, sonst nimmt das neue seinen Platz ein; **gleiche Anfrage zweimal = einmal bezahlt**; Einkommens-Multiplikator nutzt den Stufen-Wert; Stufe übersteht das Laden, kaputte Werte werden bereinigt. Client: Gold-Pet folgt mit Krone; Namensschild aus der Nähe sichtbar (mit „Gold“), aus der Ferne aus. UI: eigene Kacheln für Gold-Pets, Anzahl, ✔-Markierung, Stufen-Abzeichen, Details per Klick, Schmiede öffnet aus dem Inventar mit dem gewählten Pet oben, alter → neuer Wert, **erster Klick fragt nur nach**, zweiter Klick schmiedet.
   - 🆕 **Asset-Bibliothek (`library.luau`):** Mit Ersatz-Vorlagen gleicher Struktur, weil die echten Meshes in der Simulation nicht ladbar sind. Baum aus der Bibliothek, auf Baumhöhe skaliert, **steht genau auf dem Boden**, ist mittig, verankert und fest. **Skripte in Vorlagen werden entfernt**, die Vorlage selbst bleibt unverändert. Ohne Bibliothek entsteht der eingebaute Baum. Laterne aus der Bibliothek mit nachts geschaltetem Licht (tagsüber aus), 15 Studs hoch. Blumenbeet mit Bibliotheks-Blumen. Zusätzlich wird die erzeugte Place-Datei geprüft: gültiges XML, eindeutige Referenzen, alle Mesh-Daten-Verweise auflösbar.
   - 🆕 **Eigene 3D-Pets (`ownpets.luau`):** Palette für alle 20 Pets. Mit nachgestelltem Import (MeshParts mit den Namen aus der GLB): Das eigene Pet wird verwendet, aus der Palette eingefärbt (Textur und SurfaceAppearance entfernt) und auf Pet-Höhe skaliert. Präfixe wie `whale_WingL` werden entfernt. Pets ohne Modell bleiben eingebaut. Im Spiel: Das Pet folgt, **Ohren und Schwanz bewegen sich**, das Ohr dreht um seinen Ansatz (kein Wegdriften), der fliegende Wal **schlägt mit den Flossen**, **die Augen blinzeln** und gehen wieder auf, nach langem Stillstand **schläft** das Pet („z Z“, Augen zu), beim Laufen **wacht es auf**. Ohne Import wieder der eingebaute Hund.
   - 🆕 **Abgelehnter Kauf:** nichts gekauft, nichts abgebucht, genau eine Ablehnung mit Fehlbetrag, **kein Bau-Effekt, keine Bau-Markierung**; Mehrfach-Antippen begrenzt; der Pad-Knopf kehrt exakt in seine Ruhelage zurück (kein schrittweises Absinken) und bekommt seine Farbe zurück.
   - 🆕 **Erfolgreicher Kauf per Pad:** doppeltes Antippen bucht genau einmal ab, genau ein Bau-Effekt für den Besitzer, Banner mit dem Namen des Gebäudes.
   - 🆕 **Tutorial:** Startbonus wird auch bei zurückgesetztem Schritt **nie zweimal** gezahlt; nach der ersten Stufe ist das Tutorial fertig.
   - 🆕 **„Nächster Kauf“ & Wegweiser:** zeigt das nächste Feld; 📍 erzeugt Pfeil und Zielring genau auf dem richtigen Feld.
   - 🆕 **Teleport:** Markt (am Brunnen) und Heim (eigenes Grundstück), Abklingzeit gegen Spam, Knopf „Markt“ in den Optionen mit Blende (Blende danach wieder weg).
   - 🆕 **Geld-Meilenstein** wird genau einmal gefeiert.
   - 🆕 **Lebendige Welt:** Schiebetüren sind zu, öffnen sich genau um ihre Schiebestrecke, wenn jemand davorsteht, und schließen wieder; Mitarbeiter haben mindestens 4 verschiedene Tätigkeiten, ihre Arme bewegen sich und **keine Figur steckt im Boden oder schwebt**; Stufe 9 = 18 Stufen-Laternen; Marktbesucher (2–5) bleiben auf der Insel, laufen herum und stehen nie im Brunnenbecken.
   - 🆕 **Optik geprüft per UI-Bild:** HUD (Start und nach ein paar Minuten), Stations-Anzeigen, Shop, Pets, Rebirth, Tagesbonus, Aufgaben, Optionen und das Offline-Fenster werden aus der Simulation exportiert und gerendert (Bilder oben) – dabei aufgefallen und behoben: zu langer Titel im „Nächster Kauf“-Feld, Banner, die sich über offene Fenster legten, überlappender Name/Stufe auf den Anzeigen, vier große Bauplan-Hologramme gleichzeitig auf dem Grundstück.
   - 🆕 **Tagesbonus:** Menüknopf mit Abzeichen, Fenster mit 7 Tagen, Abholen per Knopf (Geld genau einmal, XP), am selben Tag kein zweites Mal (auch nicht per direkter Anfrage), Folgetag = Tag 2 mit exaktem Betrag, zwei schnelle Anfragen = genau eine Belohnung, Lücke → Tag 1, nach Tag 7 → Tag 1, rückwärts laufende Uhr → nichts; kaputte gespeicherte Werte werden bereinigt.
   - 🆕 **Pet-Paket:** Modelle „Dog“ und „Squid“ (Groß-/Kleinschreibung, Alias) werden gefunden, fremde Scripts entfernt, Teile verankert ohne Kollision, Größe 3,2 Studs, eigene Seltenheit bleibt; fehlende Pets und ohne Ordner → eingebautes Modell.
   - 🆕 **PBR-Texturen:** ohne Paket keine Änderung; mit Paket (auch in Unterordnern) werden Gras/Fels ersetzt, Varianten mit falschem Basis-Material ignoriert, alle Baumstämme bekommen Rinde; `KebabPBR = false` schaltet ab.
   - 🆕 **Pet-Animationen:** abgelegtes Pet ist kurz noch sichtbar und verschwindet dann; ausgerüstetes Pet erscheint klein und wächst auf volle Größe; bleibende Pets werden nicht neu erzeugt; Freudensprung nach einem Verkauf und Landung.
   - Weltaufbau; Tore/Schilder zur Straße; Bänke; Bäume; kein Z-Fighting; Bergring; **Ei-Stationen und Quiz-Stand liegen auf der Insel, außerhalb des Brunnenbeckens, überschneiden keine Laternen/Bänke/Beete und blockieren den Spawn nicht**.
   - Rate-Limit, gesperrte/unbekannte/ungültige Käufe, danach alle 40 Felder der Reihe nach, jede Gebäudegruppe gebaut, Lieferwagen fahren Touren, alle Geschäfte verdienen automatisch.
   - **UI:** alle Menüknöpfe links/rechts öffnen genau ein Panel; in jedem Panel werden alle Knöpfe gedrückt (Tabs, Kaufen, Ausrüsten, Quiz-Schwierigkeit, Optionen …) – ohne Fehler; jedes Panel schließt mit ✕; Shop-Terminal und Quiz-Stand öffnen das richtige Menü; die Ei-Station hat keinen Menü-Prompt mehr (Bedienung über die Leiste am Stand).
   - **Quests:** Meilenstein abholen (Geld gutgeschrieben), kein zweites Abholen, unfertige/unbekannte/ungültige IDs abgelehnt; wiederholbare Runde: Fortschritt nur über Server-Ereignis, Abholen genau einmal, kein Neustart vor Ablauf der Wartezeit, Neustart danach; Stufe-5-Aufgabe gesperrt.
   - **Quiz:** Lösung wird nicht an den Client geschickt; offene Frage kann nicht neu gewürfelt werden; zu schnelle Antwort abgelehnt; ungültige Auswahl abgelehnt; richtige Antwort → Geld + XP + Erklärung; Cooldown greift; falsche Antwort → richtige Lösung angezeigt, keine Belohnung; alle Fragen belohnt → Übungsmodus ohne Geld; Zeitlimit.
   - **Ziehung:** je Ei 100.000 Ziehungen mit der echten Server-Funktion – Ergebnis z. B. Basic: 70.041 / 19.898 / 7.030 / 2.925 / **106** (erwartet 70.000 / 20.000 / 7.000 / 2.900 / 100); Grenzwerte (Los 7000 → Common, 7001 → Uncommon, 9990 → Epic, 9991–10000 → Legendary); Summe jedes Eis = 100 %; seltenere und teurere Pets sind stärker.
   - **Kauf über den Server:** Öffnen nur am Stand (sonst kostet es nichts); drei Eier auf einmal = dreifacher Preis; ungültige Ei-IDs/Typen abgelehnt; exakter Preis abgebucht; Pet als eigenes Exemplar gespeichert; **doppelte Anfrage-ID wird nicht doppelt abgebucht**; zu wenig Geld → nichts passiert; volles Inventar → keine Abbuchung; 130 echte Ziehungen liefern nur Pets dieses Eis (~70 % Common); jedes Ei einmal geöffnet.
   - **Inventar & Boni:** Ausrüsten per Exemplar-ID, Multiplikator additiv (×1,05 + ×1,1 = ×1,15) und wirkt auf den Verdienst der Geschäfte; kein doppeltes Ausrüsten/Ablegen; ausgerüstete Pets nicht freilassbar; Freilassen; 2 Plätze kaufen → 5, kein 6.; „Beste ausrüsten“; Deckel ×12 greift (5 × Legendary).
   - **Animation/UI (Endphase):** E am Premium-Stand kauft genau ein Ei, die Animation läuft und zeigt danach ein Premium-Pet; erzwungenes Legendary (Test-Zufall) zeigt nach dem Überspringen sofort „Sonnenkaiser Leo“, Meldung „LEGENDÄR“ beim Spieler (nach der Animation) und Servermeldung beim anderen Spieler (nicht an sich selbst); „Meine Pets“ listet die Pets gruppiert.
   - **Pets folgen (Client):** Pets erscheinen neben dem Spieler, folgen nach einem 30-Studs-Sprung weich nach, nicht unter dem Boden, alle Teile verankert ohne Kollision; „fremde Pets ausblenden“ lässt eigene sichtbar; alle 20 Modelle bauen, Aura nur bei Epic/Legendary, Partikel ab Rare.
   - **Team-Einteilung** (nur noch serverseitig, das Menü ist entfallen): ungültige Werte abgelehnt, alle in die Küche, zurück auf automatisch.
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
npm test          # komplette Simulation (~10–15 min, kauft u. a. zweimal alle 40 Felder)
npm run balance   # Wirtschafts-Simulation (ohne und mit Eiern)
# 🆕 UI-Bilder (braucht Playwright mit Chromium):
SCENARIO_FILE=uishots_scenario.luau node run.mjs   # exportiert shots/ui_*.json
node uirender.mjs ui_hud.json ui_rebirth.json ui_boards.json   # -> shots/*.png
SCENARIO_FILE=readme_tables.luau node run.mjs     # 🆕 Preistabellen für Abschnitt 7 aus KebabConfig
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
| 6 | 🆕 Eier | Zu einem Ei-Stand am Brunnen gehen: Ist die Karte über dem Ei lesbar, sind unbekannte Pets schwarz? Erscheint die Leiste? **E**, **R**, **T** am PC und Antippen am Handy testen. Animation flüssig, Ergebnis passt zum Pet, das danach folgt? Auto-Delete einstellen und prüfen. Nach dem ersten Ziehen: ist das Pet auf der Karte und am Stand in Farbe? |
| 6b | Pets folgen | Laufen, springen, Treppen, Rampen, Fahrbahn – Pets dürfen nicht im Boden stecken oder zittern; 5 Pets in Formation; Effekte reduzieren testen. |
| 6c | Sounds | Eigene Sound-IDs in `KebabSounds` eintragen (Abschnitt 10) und anhören. |
| 6d | 🆕 Erste Minuten | Mit neuem Spielstand (oder `STORE_NAME` ändern): Begrüßung → „Los geht's“ → stehst du vor dem Pad? Pfeil/Ring/Hologramm sichtbar? Bau-Animation flüssig? 🆕 Erscheint die Station mit Anzeige? Funktioniert **E** (am Handy: Knopf antippen), läuft der Balken, kommt das Geld? Kauft das Stations-Feld beim Draufstehen Stufe um Stufe? Bonus da? |
| 6e | 🆕 Bau-Animationen | Ein Gebäude, eine Maschine, einen Mitarbeiter und Deko kaufen – fliegen die Teile schön heran, steht danach alles richtig, flackern Schilder/Lichter nicht? Bei großen Gebäuden (Fabrik, Zentrale) auf die Bildrate achten. Mit zu wenig Geld aufs Pad stellen: wackelt es rot, kommt die Meldung, wird **nichts** gebaut? |
| 6h | 🆕 Stations-Anzeigen & NEU | Anzeigen über den Stationen aus der Nähe und aus ~60 Studs lesbar? Läuft der Balken flüssig (auch bei 1-s-Durchläufen)? Wird „⬆ Aufs Feld“ grün, sobald genug Geld da ist? Nach einem Kauf: erscheint das nächste Feld mit Umriss und „NEU!“-Zeiger? |
| 6i | 🆕 Tagesbonus | *🎁 Bonus* öffnen, „Abholen“ → Geld/XP steigen, Knopf verschwindet, Countdown läuft. Zweites Abholen geht nicht. Den Tageswechsel (Tag 2, Lücke, Tag 7) habe ich in der Simulation mit verstellter Uhr geprüft; in echt: am nächsten Tag wieder spielen und schauen, ob Tag 2 kommt (Speichern muss aktiv sein). |
| 6j | 🆕 **Asset-Bibliothek** (Bäume, Blumen, Laternen, 11 Pets) | Play und über die Map laufen: Gefallen dir die Bäume (Größe, Farbe), stehen sie auf dem Boden, blockieren sie keine Wege? Leuchten die Laternen nachts? Ein Basic Egg öffnen: Sieht Bello wie das Paket-Modell aus, läuft er in die richtige Richtung (sonst `YawOffset`)? Ist der Hund am Ei-Stand vor dem Entdecken komplett schwarz (Textur ausgeblendet)? Das Aussehen der Meshes konnte ich nicht sehen (Abschnitt 10). |
| 6t | 🆕 **Eigene Pets & Autos importieren** | Abschnitt 10 „Eigene 3D-Pets und Autos importieren“ durchgehen. Danach: Sehen die Pets aus wie auf den Bildern, schauen sie nach vorne, stehen sie auf dem Boden? Wedeln, blinzeln, schlafen sie (18 s stillstehen)? Fahren die Autos vorwärts (sonst `YawOffset` = 180)? Bildrate mit 4 Spielern × 5 Pets prüfen. |
| 6q | 🆕 **Pet-Schmiede** | 5 gleiche Pets sammeln → *Pets* → Pet anklicken → 🔨 Schmiede → Werte vorher/nachher lesen → zweimal klicken. Hat das neue Pet die Krone, steht „⭐ Gold …“ im Namensschild? Schild nur aus der Nähe sichtbar? |
| 6r | 🆕 **Sitzungsaufgaben** | Eine Sitzungsaufgabe abholen, Spiel verlassen und neu beitreten: Ist sie wieder offen (von vorn)? Meilensteine bleiben abgeholt. |
| 6s | 🆕 **Obere Leiste & Kaufreihenfolge** | Am Handy/iPad: Überdeckt die Leiste (Heim · Geld · Level · Markt) Roblox-Knöpfe? Funktionieren 🏠/🎪? Auf dem Grundstück: Ist nur ein Feld farbig und kaufbar, die zwei nächsten grau mit 🔒? |
| 6k | 🆕 PBR-Texturen (optional) | Paket in MaterialService legen, Play: Gras, Berge, Baumstämme ansehen (Tag und Nacht, verschiedene Geräte – PBR kostet etwas Leistung). |
| 6l | 🆕 Neuer Look | Menüs öffnen (Shop, Pets, Rebirth, Aufgaben, Bonus, Optionen), auf Handy/Tablet/PC: Konturen, Schrift, Farben gut lesbar? Wirken die Farben in der Welt zu stark, in `KebabWorld` (`buildLighting`) `Saturation` (0,28) bzw. `Bloom` senken. |
| 6m | 🆕 Bodenplatten & Stufen | Auf ein Stations-Feld stellen: wird erst langsam, dann schneller gekauft? Stoppt es sofort beim Heruntergehen? Kauf-Felder: ein kaufbares + zwei graue Vorschau-Felder, das nächste wird nach dem Kauf farbig? Leuchtet der Knopf grün/rot passend zum Geld? |
| 6n | 🆕 Idle-Balance | 20–30 Minuten normal spielen: kommt regelmäßig etwas Neues (Ziel: neues Geschäft nach ~2, 6, 12, 20, 30 min)? Zu schnell/zu langsam → Preise in `Config.ItemRoles` bzw. `Config.Earners` anpassen. |
| 6o | 🆕 Rebirth & Offline | Sobald das Abzeichen an „Rebirth“ erscheint: Fenster öffnen, Rebirth zweimal bestätigen: alles zurück auf Anfang, verdienen die Geschäfte jetzt doppelt so viel? Mit Manager das Spiel verlassen, nach ≥ 1 min wiederkommen: Fenster „Während du weg warst …“ (Speichern muss aktiv sein). |
| 6p | 🆕 Eingänge | In mehrere Gebäude hineinlaufen (Kiosk-Personaleingang, Laden-Seiteneingang, Küche, Fabrik, Zentrale-Lobby): Gehen die Glastüren rechtzeitig auf? Bleibt man nirgends an Rahmen, Sockel oder Stufen hängen? Ist es drinnen hell genug? |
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
* 🆕 **Aussehen:** UI-Farben und Schriften in `KebabUIKit` (`Kit.Theme`, `Kit.Outline`), Pad-Farben je Kategorie in `KebabConfig` (`Config.CategoryColors`), Lage der Stationen und Kauf-Felder in `KebabLayout` (`Layout.StationPositions`, `Layout.PadPositions`), Licht/Sättigung in `KebabWorld` (`buildLighting`), Baumfarben in `KebabParts.tree`.
* **Quizfragen:** `KebabQuizData` (nur Server).
* **Spielstand zurücksetzen (Test):** in `KebabData` den `STORE_NAME` ändern (z. B. `_v2`).

---

## 14. Fehlersuche

| Meldung / Problem | Lösung |
|---|---|
| `Infinite yield possible on ... WaitForChild("KebabXYZ")` | Datei fehlt oder ist falsch benannt/am falschen Ort (Tabelle in Abschnitt 3). Häufig: `KebabUIKit`/`KebabPanels`/`KebabFX`/`KebabEarnerBoards` nicht neben `KebabClient`, oder `KebabSounds`/`KebabAssets` fehlen in ReplicatedStorage. |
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

Wie Variante C in Abschnitt 4: jede Datei als passendes Objekt anlegen, exakt benennen, Inhalt einfügen (auf GitHub „Raw“ → alles kopieren; prüfen, dass die letzte Zeile mitkopiert wurde – bei Modulen `return …`). Falls `StarterPlayerScripts` fehlt, die drei LocalScripts **und** die fünf Client-ModuleScripts (`KebabUIKit`, `KebabPanels`, `KebabHatch`, `KebabFX`, `KebabEarnerBoards`) gemeinsam in `StarterGui` legen. Game Settings, die in Studio Lite fehlen, lassen sich im Creator Dashboard im Browser einstellen.

---

## 16. 🆕 Angehängte Dateien: geprüft, übernommen, abgelehnt

> **🆕 Master-Runde:** Die neuen Dateien (*Dino Tycoon*, *PetSystemWithEggHatching*, *Full Pet System*, *Wheel Spin System*, *Bee Masters Simulator*) sind in [`docs/ANALYSE.md`](docs/ANALYSE.md) beschrieben. Weil du bestätigt hast, dass die Dateien dir gehören, sind die passenden **Modelle aus dem $40 Pet System und aus Dino Tycoon jetzt direkt in der Place-Datei**, als Asset-Bibliothek ohne Skripte. Code wurde weiterhin nicht übernommen, weil er in allen Paketen Sicherheitslücken hat (Liste unten bzw. in der Analyse). Die Ideen „Craft“ und „Glücksrad“ sind dort bewertet; „Craft“ steckt neu und sicher in der Pet-Schmiede.

Die folgenden Abschnitte beschreiben die erste Runde der Anhänge.

Ich habe alle sieben Dateien mit einem eigenen Leser für das Roblox-Binärformat vollständig ausgelesen (Objektbaum, Eigenschaften, **alle Script-Quelltexte**). Nichts davon wurde ausgeführt. Alle Scripts waren lesbar (nichts verschlüsselt; der Kommentar `[CODE HIDDEN]` in DailyReward ist nur Leerraum). **Nicht prüfen konnte ich**, wie die Bilder, Meshes, Texturen und Sounds hinter den Asset-IDs aussehen bzw. klingen – die liegen auf den Roblox-Servern und lassen sich nur in Studio ansehen.

**Nutzungsrechte:** Keine der Dateien enthält eine Lizenz für das Paket selbst. Ausnahmen innerhalb des Pet-Systems: die Open-Source-Bibliothek *ProfileService* (MadStudio) und der Zahlenformatierer *DoubleConversion* (BSD-2-Clause, Blockzez). Das „$40 Pet System“ ist dem Namen nach ein Kaufprodukt. Weil dieses Repository öffentlich sein kann, habe ich **keinen Code, keine Modelldaten und keine Asset-IDs aus den Dateien ins Repository kopiert**. Was sich lohnt, setzt du in Studio mit deiner eigenen Kopie ein (Anleitungen in Abschnitt 10) – oder es wurde als Idee **neu programmiert**.

| Datei | Was drin ist (ausgelesen) | Ergebnis |
|---|---|---|
| **$40 Pet System.rbxl** | 808 Objekte, 46 Scripts: Datenspeicherung mit ProfileService, `Manager` (673 Zeilen), Event-/Boost-/Market-Service, Client-Module für Eier, Inventar, Schaukasten-Animation; **2 Eier** (Basic, Jelly) mit je 5 Pets, Seltenheiten Common–Mythic, Größen Baby/Big/Huge, Shiny/Void, Crafting, limitierte Pets, Robux-Eier; **40 Pet-Modelle** (je ein MeshPart mit Textur, 6 mit `Flying`-Markierung); 28 Sounds; Hauptmenü und Schaukasten-GUI. | **Pet-Modelle: nutzbar** über `KebabAssetOverrides` (11 passen zu unseren Pets, Abschnitt 10). **Code: nicht übernommen** – unser Pet-System (Abschnitt 8) deckt Eier, Inventar, Ausrüsten, Folgen, Seltenheiten, Multiplikatoren und Speichern bereits ab, und das Paket hat schwere Sicherheitslücken (unten). Eine zweite Speicherbibliothek neben `KebabData` (das schon Sitzungssperre hat) würde nur doppelte Systeme erzeugen. |
| **DailyReward1.0.rbxm** | 32 Objekte, 5 Scripts (Server 160 Zeilen, ein Leaderstats-Script, 3 LocalScripts), RemoteEvent, kleine GUI mit Geschenk-Bild; Hinweis auf YouTube/Discord „Venex“. | **Idee übernommen, Code nicht:** neuer, sicherer Tagesbonus `KebabDaily` mit 7-Tage-Reihe (Abschnitt 8). Probleme im Original: Zwischen Prüfen (`GetAsync`) und Speichern (`SetAsync`) wartet der Server – **zwei schnelle Klicks = doppelte Belohnung**; eigener DataStore ohne Wiederholung; das mitgelieferte Leaderstats-Script speichert **bei jeder Geldänderung** (`SetAsync` → Drosselung/Datenverlust) und lädt ohne Fehlerbehandlung; wer zu früh klickt, wird **gekickt**; Countdown-Schleife pro Spieler auf dem Server. |
| **Stylized_PBR_Textures.rbxm** | 83 Objekte: **73 MaterialVariants** in 9 Unterordnern (Gras, Erde, Fels, Pflaster, Wände, Dächer, Holz, Rinde, Metall …), keine Scripts. Einige Namen doppelt (`MaterialVariant` ×5, `Ground_06` ×3, `Wood`/`wood`). | **Übernommen (optional):** `KebabMaterials` nutzt die Varianten, wenn du den Ordner in *MaterialService* legst (Abschnitt 10). Verwendet werden nur eindeutige Namen mit passendem Basis-Material. Wände/Dächer/Straßen bleiben unverändert, weil ich das Aussehen nicht prüfen konnte. |
| **YourUpgradesUI.rbxm** | 210 Objekte, **keine Scripts**: Upgrade-Fenster mit den Kategorien Power/Magic/Defense, „Buy“/„Switch To“, 13 Bild-IDs. | **Nicht übernommen:** reine Optik ohne Logik, für ein anderes Spielprinzip. 🆕 Stufen kauft man jetzt auf dem Feld der jeweiligen Station; die Anzeige darüber (`KebabEarnerBoards`) zeigt Preis und Stufe. |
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
