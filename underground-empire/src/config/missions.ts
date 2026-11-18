import type { Amounts, MissionGoal } from '../game/types';

export interface MainMissionDef {
  text: string;
  hint: string;
  goal: MissionGoal;
  reward: Amounts;
}

/** The guided long-term mission chain. Always gives the player a clear next objective. */
export const MAIN_MISSIONS: MainMissionDef[] = [
  { text: 'Baue 5 Erz von Hand ab', hint: 'Tippe rechts auf die Felswand von Etage -1.', goal: { kind: 'manual', count: 5 }, reward: { money: 40 } },
  { text: 'Baue einen Generator', hint: 'Tippe auf ein freies Feld (+) und wähle den Generator.', goal: { kind: 'build', target: 'generator', count: 1 }, reward: { money: 60 } },
  { text: 'Baue eine Mine', hint: 'Minen brauchen Strom: Baue sie neben den Generator.', goal: { kind: 'build', target: 'mine', count: 1 }, reward: { money: 80 } },
  { text: 'Produziere 30 Erz', hint: 'Die Mine arbeitet von allein. Mehr Minen = mehr Erz.', goal: { kind: 'produce', target: 'ore', count: 30 }, reward: { money: 120 } },
  { text: 'Baue eine Erzschmelze', hint: 'Sie macht aus 2 Erz 1 Metall, und Metall ist viel mehr wert.', goal: { kind: 'build', target: 'ore_processing', count: 1 }, reward: { money: 150 } },
  { text: 'Verkaufe 20 Metall', hint: 'Im Markt verkaufen oder „Auto“ einschalten.', goal: { kind: 'sell', target: 'metal', count: 20 }, reward: { money: 200 } },
  { text: 'Stelle eine Person ein', hint: 'Tippe auf ein Gebäude → „Personal einstellen“.', goal: { kind: 'hire', count: 1 }, reward: { money: 100 } },
  { text: 'Gib jemandem einen Arbeitsplatz', hint: 'Mit Personal arbeitet ein Gebäude fast 3× so schnell.', goal: { kind: 'assign', count: 1 }, reward: { money: 150 } },
  { text: 'Verbessere ein Gebäude auf Stufe 3', hint: 'Gebäude antippen → „Verbessern“.', goal: { kind: 'level', count: 3 }, reward: { money: 250 } },
  { text: 'Verdiene insgesamt 2.000 $', hint: 'Mehr Minen und Schmelzen bauen, Metall verkaufen.', goal: { kind: 'earn', count: 2000 }, reward: { money: 300 } },
  { text: 'Grabe Etage -2 frei', hint: 'Tippe unten auf den gesperrten Fels.', goal: { kind: 'floor', count: 2 }, reward: { money: 400, rp: 15 } },
  { text: 'Verbessere den Aufzug auf Stufe 2', hint: 'Der Aufzug transportiert alles von tieferen Etagen. Tippe auf den Schacht.', goal: { kind: 'elevator', count: 2 }, reward: { money: 400 } },
  { text: 'Baue eine Raffinerie', hint: 'Treibstoff braucht man für Kraftwerke und Elektronik.', goal: { kind: 'build', target: 'fuel_refinery', count: 1 }, reward: { money: 500 } },
  { text: 'Baue ein Metallwerk', hint: 'Macht aus Metall wertvolle Bauteile.', goal: { kind: 'build', target: 'metal_factory', count: 1 }, reward: { money: 600 } },
  { text: 'Produziere 50 Bauteile', hint: 'Bauteile brauchst du für Etage -3.', goal: { kind: 'produce', target: 'components', count: 50 }, reward: { money: 1000, rp: 10 } },
  { text: 'Baue ein Kraftwerk', hint: 'Viel Strom aus Treibstoff, für große Fabriken.', goal: { kind: 'build', target: 'power_station', count: 1 }, reward: { money: 1500 } },
  { text: 'Grabe Etage -3 frei', hint: 'Unten wartet die Fertigung.', goal: { kind: 'floor', count: 3 }, reward: { money: 2500, rp: 30 } },
  { text: 'Baue ein Elektronikwerk', hint: 'Braucht Metall und Treibstoff.', goal: { kind: 'build', target: 'electronics_factory', count: 1 }, reward: { money: 3000 } },
  { text: 'Baue ein Montagewerk', hint: 'Bauteile + Elektronik = Maschinen.', goal: { kind: 'build', target: 'assembly_plant', count: 1 }, reward: { money: 6000 } },
  { text: 'Produziere 20 Maschinen', hint: 'Maschinen bringen viel Geld.', goal: { kind: 'produce', target: 'machinery', count: 20 }, reward: { money: 10000, rp: 30 } },
  { text: 'Grabe Etage -4 frei', hint: 'Verwaltung und Forschung.', goal: { kind: 'floor', count: 4 }, reward: { money: 15000 } },
  { text: 'Baue ein Büro', hint: 'Managerinnen erzeugen Daten.', goal: { kind: 'build', target: 'office', count: 1 }, reward: { money: 15000 } },
  { text: 'Baue ein Forschungslabor', hint: 'Macht aus Daten Forschungspunkte.', goal: { kind: 'build', target: 'research_lab', count: 1 }, reward: { money: 20000, rp: 20 } },
  { text: 'Schließe 5 Forschungen ab', hint: 'Öffne „Forschung“.', goal: { kind: 'research', count: 5 }, reward: { money: 40000 } },
  { text: 'Grabe Etage -5 frei', hint: 'Hightech-Industrie.', goal: { kind: 'floor', count: 5 }, reward: { money: 100000, rp: 100 } },
  { text: 'Baue eine Hightech-Fabrik', hint: 'Braucht die Forschung „Mikrofertigung“.', goal: { kind: 'build', target: 'advanced_facility', count: 1 }, reward: { money: 150000 } },
  { text: 'Produziere 10 Tech-Module', hint: 'Elektronik + Maschinen + Daten.', goal: { kind: 'produce', target: 'modules', count: 10 }, reward: { money: 250000, rp: 150 } },
  { text: 'Verdiene 1 Mio. $ in diesem Durchlauf', hint: 'Danach ist der Neuaufbau möglich.', goal: { kind: 'earn', count: 1_000_000 }, reward: { money: 200000 } },
  { text: 'Starte einen Neuaufbau', hint: 'Menü → Neuaufbau. Bringt dauerhafte Boni!', goal: { kind: 'prestige', count: 1 }, reward: { money: 5000 } },
  { text: 'Grabe Etage -6 frei', hint: 'Braucht die Forschung „Erdwärme-Erkundung“.', goal: { kind: 'floor', count: 6 }, reward: { money: 1000000, rp: 500 } },
  { text: 'Baue ein Erdwärmewerk', hint: 'Riesige Strommengen ohne Treibstoff.', goal: { kind: 'build', target: 'geothermal', count: 1 }, reward: { money: 2000000 } },
  { text: 'Grabe Etage -7 frei', hint: 'Braucht die Forschung „Quantentheorie“.', goal: { kind: 'floor', count: 7 }, reward: { money: 5000000 } },
  { text: 'Produziere 5 Quantenkerne', hint: 'Das Endprodukt deines Imperiums.', goal: { kind: 'produce', target: 'cores', count: 5 }, reward: { money: 20000000 } },
];

/** After the chain ends, endless scaling goals. */
export function endlessMission(n: number): MainMissionDef {
  const target = Math.round(1e8 * Math.pow(3, n));
  return { text: `Verdiene insgesamt ${target.toLocaleString('de-DE')} $`, hint: 'Wachsen, automatisieren, neu aufbauen.',
    goal: { kind: 'money', count: target }, reward: { money: Math.round(target * 0.05) } };
}

export interface DailyTemplate {
  id: string;
  make(floors: number, rand: () => number): { text: string; goal: MissionGoal; reward: Amounts };
}

const DAILY_ITEMS = ['ore', 'metal', 'components', 'electronics', 'machinery', 'modules', 'cores'];
const ITEM_LABEL: Record<string, string> = { ore: 'Erz', metal: 'Metall', components: 'Bauteile', electronics: 'Elektronik',
  machinery: 'Maschinen', modules: 'Tech-Module', cores: 'Quantenkerne' };
const ITEM_COUNT = [400, 150, 60, 30, 12, 5, 2];

export const DAILY_TEMPLATES: DailyTemplate[] = [
  { id: 'produce', make(floors, rand) {
      const max = Math.min(DAILY_ITEMS.length - 1, Math.max(0, floors - 1));
      const i = Math.max(0, max - Math.floor(rand() * 2));
      const c = ITEM_COUNT[i];
      return { text: `Produziere ${c} ${ITEM_LABEL[DAILY_ITEMS[i]]}`, goal: { kind: 'produce', target: DAILY_ITEMS[i], count: c },
        reward: { money: Math.round(150 * Math.pow(4.5, floors - 1)), rp: floors >= 4 ? 10 * floors : 0 } };
    } },
  { id: 'earn', make(floors) {
      const c = Math.round(1500 * Math.pow(5, floors - 1));
      return { text: `Verdiene ${c.toLocaleString('de-DE')} $`, goal: { kind: 'money', count: c }, reward: { money: Math.round(c * 0.2) } };
    } },
  { id: 'upgrades', make(floors) {
      const c = 3 + floors;
      return { text: `Führe ${c} Verbesserungen durch`, goal: { kind: 'upgrades', count: c }, reward: { money: Math.round(200 * Math.pow(4.5, floors - 1)) } };
    } },
  { id: 'build', make(floors) {
      const c = 2 + Math.floor(floors / 2);
      return { text: `Baue ${c} Gebäude`, goal: { kind: 'build', count: c }, reward: { money: Math.round(200 * Math.pow(4.5, floors - 1)) } };
    } },
  { id: 'orders', make(floors) {
      return { text: 'Erfülle 1 Sonderauftrag', goal: { kind: 'orders', count: 1 }, reward: { money: Math.round(300 * Math.pow(4.5, floors - 1)) } };
    } },
];

export interface AchievementDef {
  id: string;
  name: string;
  desc: string;
  goal: MissionGoal;
}

/** Achievements are permanent (survive Reconstruction) and each grants +1% global production. */
export const ACHIEVEMENTS: AchievementDef[] = [
  { id: 'first_build', name: 'Spatenstich', desc: 'Baue dein erstes Gebäude.', goal: { kind: 'build', count: 1 } },
  { id: 'build25', name: 'Industriepark', desc: 'Baue 25 Gebäude.', goal: { kind: 'build', count: 25 } },
  { id: 'build100', name: 'Betondschungel', desc: 'Baue 100 Gebäude.', goal: { kind: 'build', count: 100 } },
  { id: 'earn10k', name: 'Erste Gewinne', desc: 'Verdiene insgesamt 10.000 $.', goal: { kind: 'money', count: 1e4 } },
  { id: 'earn1m', name: 'Millionär', desc: 'Verdiene insgesamt 1 Mio. $.', goal: { kind: 'money', count: 1e6 } },
  { id: 'earn1b', name: 'Tycoon', desc: 'Verdiene insgesamt 1 Mrd. $.', goal: { kind: 'money', count: 1e9 } },
  { id: 'floor3', name: 'Tiefer graben', desc: 'Grabe Etage -3 frei.', goal: { kind: 'floor', count: 3 } },
  { id: 'floor5', name: 'Tiefenindustrie', desc: 'Grabe Etage -5 frei.', goal: { kind: 'floor', count: 5 } },
  { id: 'floor7', name: 'Quantentiefe', desc: 'Grabe Etage -7 frei.', goal: { kind: 'floor', count: 7 } },
  { id: 'staff10', name: 'Teamplayer', desc: 'Beschäftige 10 Personen gleichzeitig.', goal: { kind: 'hire', count: 10 } },
  { id: 'staff30', name: 'Großer Arbeitgeber', desc: 'Beschäftige 30 Personen gleichzeitig.', goal: { kind: 'hire', count: 30 } },
  { id: 'research10', name: 'Gelehrt', desc: 'Schließe 10 Forschungen ab.', goal: { kind: 'research', count: 10 } },
  { id: 'research25', name: 'Visionär', desc: 'Schließe 25 Forschungen ab.', goal: { kind: 'research', count: 25 } },
  { id: 'level10', name: 'Feinschliff', desc: 'Bringe ein Gebäude auf Stufe 10.', goal: { kind: 'level', count: 10 } },
  { id: 'elevator8', name: 'Expresslift', desc: 'Bringe den Aufzug auf Stufe 8.', goal: { kind: 'elevator', count: 8 } },
  { id: 'orders5', name: 'Zuverlässig', desc: 'Erfülle 5 Sonderaufträge.', goal: { kind: 'orders', count: 5 } },
  { id: 'prestige1', name: 'Stärker zurück', desc: 'Starte einen Neuaufbau.', goal: { kind: 'prestige', count: 1 } },
  { id: 'prestige5', name: 'Phönix-Industrie', desc: 'Starte 5 Neuaufbauten.', goal: { kind: 'prestige', count: 5 } },
];
