import { icon } from './icons';

const r = (name: string) => icon(name, 14);
const chain = (...steps: string[]) => `<div class="hchain">${steps.join('<span class="fl-arrow">➜</span>')}</div>`;
const item = (ic: string, label: string) => `<span class="fl-item">${icon(ic, 18)}<small>${label}</small></span>`;

/** Content of the in-game guide (Menü → Anleitung). */
export const HELP_TOPICS: { icon: string; title: string; body: string }[] = [
  { icon: 'hand', title: 'Steuerung', body: `
    <ul><li><b>Ziehen</b> verschiebt die Ansicht, <b>zwei Finger</b> (oder das Mausrad) zoomen.</li>
    <li><b>Antippen</b> öffnet ein Gebäude mit allen Infos und Knöpfen.</li>
    <li>Tippe auf ein <b>leeres Feld (+)</b>, um dort etwas zu bauen.</li>
    <li>Rechts am Rand springst du direkt zu einer Etage.</li></ul>` },
  { icon: 'build', title: 'Bauen', body: `
    <p>Öffne <b>Bauen</b>, wähle ein Gebäude und tippe auf ein <b class="good">grünes Feld</b>. Unten bestätigst du mit „Bauen“.</p>
    <p>Jedes Gebäude kannst du <b>verbessern</b>: Es wird schneller und sieht ab Stufe 5 und 10 sogar anders aus.</p>` },
  { icon: 'power', title: 'Strom', body: `
    <p>Fast jede Maschine braucht Strom. Oben siehst du <b>Verbrauch / Erzeugung</b>.</p>
    <p>Reicht der Strom nicht, werden <b>alle</b> Maschinen langsamer. Dann hilft ein neuer oder verbesserter Generator, später ein Kraftwerk.</p>` },
  { icon: 'production', title: 'Produktionsketten', body: `
    <p>Aus einfachen Rohstoffen werden wertvolle Produkte. Jede Stufe ist mehr wert als die vorige!</p>
    ${chain(item('ore', 'Erz'), item('metal', 'Metall'), item('components', 'Bauteile'))}
    ${chain(item('metal', 'Metall') + item('fuel', 'Treibstoff'), item('electronics', 'Elektronik'))}
    ${chain(item('components', 'Bauteile') + item('electronics', 'Elektronik'), item('machinery', 'Maschinen'))}
    <p>Fehlt Material, zeigt ein Gebäude „Material fehlt“. Baue dann mehr Zulieferer.</p>` },
  { icon: 'staff', title: 'Personal', body: `
    <p>Ohne Personal arbeitet ein Gebäude nur mit 35 %. Tippe auf ein Gebäude und dann auf <b>Personal einstellen</b>: Die passende Person wird eingestellt und direkt zugewiesen.</p>
    <p>Personal sammelt Erfahrung, steigt auf und wird besser. Jede Person kostet laufend Gehalt.</p>` },
  { icon: 'market', title: 'Markt & Lager', body: `
    <p>Im <b>Markt</b> verkaufst du Waren. Mit <b>Auto</b> wird alles über dem eingestellten Vorrat automatisch verkauft.</p>
    <p>Jede Ware hat ein ${r('box')} Lagerlimit. Ist das Lager voll, stoppt die Produktion: verkaufen oder eine Lagerhalle bauen.</p>
    <p>Viel auf einmal verkaufen senkt den Preis kurz. Er erholt sich wieder.</p>` },
  { icon: 'elevator', title: 'Etagen & Aufzug', body: `
    <p>Tippe auf den gesperrten Fels unter deiner tiefsten Etage, um eine <b>neue Etage</b> freizugraben. Jede Etage bringt neue Gebäude.</p>
    <p>Alles von Etage -2 und tiefer fährt mit dem <b>Aufzug</b>. Ist er überlastet, wird es unten langsamer. Tippe auf den Schacht, um ihn zu verbessern.</p>` },
  { icon: 'research', title: 'Forschung & Automatisierung', body: `
    <p>Forschungspunkte ${r('rp')} bekommst du für Ziele und später aus Forschungslaboren.</p>
    <p>Forschung macht dich schneller, schaltet neue Gebäude frei und <b>automatisiert</b> deine Fabrik: Maschinen ohne Personal arbeiten dann bis zu 85 %.</p>` },
  { icon: 'missions', title: 'Ziele, Aufträge & Ereignisse', body: `
    <p>Oben steht immer dein <b>nächstes Ziel</b>, mit Belohnung. Unter <b>Aufträge</b> findest du Tagesaufträge, Ereignisse und Erfolge.</p>
    <p>Ereignisse wie Gratis-Lieferungen oder Sonderaufträge bringen Bonusgeld. Ausfälle repariert die Crew kostenlos nach 90 s.</p>` },
  { icon: 'prestige', title: 'Neuaufbau', body: `
    <p>Ab 1 Mio. $ verdient in einem Durchlauf kannst du neu aufbauen. Du fängst von vorn an, bekommst aber <b>Baupläne</b>: Jeder macht dich dauerhaft 3 % schneller.</p>` },
  { icon: 'gear', title: 'Offline & Speichern', body: `
    <p>Deine Fabrik arbeitet weiter, auch wenn das Spiel zu ist (bis zu 4 Stunden, erweiterbar). Beim Zurückkommen siehst du, was passiert ist.</p>
    <p>Das Spiel speichert automatisch. Unter Einstellungen kannst du einen Sicherungscode erstellen.</p>` },
];
