import type { Amounts, MissionGoal } from '../game/types';

export interface MainMissionDef {
  text: string;
  hint: string;
  goal: MissionGoal;
  reward: Amounts;
}

/** The guided long-term mission chain. Always gives the player a clear next objective. */
export const MAIN_MISSIONS: MainMissionDef[] = [
  { text: 'Dig 5 ore by hand', hint: 'Tap the rock wall at the right end of floor -1.', goal: { kind: 'manual', count: 5 }, reward: { money: 40 } },
  { text: 'Build a Generator', hint: 'Open Build, choose Generator and tap a free slot.', goal: { kind: 'build', target: 'generator', count: 1 }, reward: { money: 60 } },
  { text: 'Build a Mine', hint: 'Mines need electricity. Place it next to your generator.', goal: { kind: 'build', target: 'mine', count: 1 }, reward: { money: 80 } },
  { text: 'Produce 30 ore', hint: 'Mines produce automatically. More mines = more ore.', goal: { kind: 'produce', target: 'ore', count: 30 }, reward: { money: 120 } },
  { text: 'Build an Ore Processing facility', hint: 'Turns 2 ore into 1 metal, which is worth far more.', goal: { kind: 'build', target: 'ore_processing', count: 1 }, reward: { money: 150 } },
  { text: 'Sell 20 metal', hint: 'Open Market and sell metal.', goal: { kind: 'sell', target: 'metal', count: 20 }, reward: { money: 200 } },
  { text: 'Hire a worker', hint: 'Open Staff. Unstaffed buildings run at only 30%.', goal: { kind: 'hire', count: 1 }, reward: { money: 100 } },
  { text: 'Assign an employee to a building', hint: 'Select a building and tap Assign, or use the Staff menu.', goal: { kind: 'assign', count: 1 }, reward: { money: 150 } },
  { text: 'Upgrade a building to level 3', hint: 'Select a building and tap Upgrade.', goal: { kind: 'level', count: 3 }, reward: { money: 250 } },
  { text: 'Earn $2,000 in total', hint: 'Keep selling metal. Build more mines and processors.', goal: { kind: 'earn', count: 2000 }, reward: { money: 300 } },
  { text: 'Unlock floor -2', hint: 'Tap the locked rock below floor -1.', goal: { kind: 'floor', count: 2 }, reward: { money: 400, rp: 15 } },
  { text: 'Upgrade the elevator to level 2', hint: 'Floors below -1 depend on elevator capacity. Tap the elevator shaft.', goal: { kind: 'elevator', count: 2 }, reward: { money: 400 } },
  { text: 'Build a Fuel Refinery', hint: 'Fuel feeds power stations and electronics.', goal: { kind: 'build', target: 'fuel_refinery', count: 1 }, reward: { money: 500 } },
  { text: 'Build a Metal Factory', hint: 'Turns metal into components.', goal: { kind: 'build', target: 'metal_factory', count: 1 }, reward: { money: 600 } },
  { text: 'Produce 50 components', hint: 'Components are needed for floor -3.', goal: { kind: 'produce', target: 'components', count: 50 }, reward: { money: 1000, rp: 10 } },
  { text: 'Build a Power Station', hint: 'Fuel-powered electricity for bigger factories.', goal: { kind: 'build', target: 'power_station', count: 1 }, reward: { money: 1500 } },
  { text: 'Unlock floor -3', hint: 'Manufacturing awaits below.', goal: { kind: 'floor', count: 3 }, reward: { money: 2500, rp: 30 } },
  { text: 'Build an Electronics Factory', hint: 'Needs metal and fuel.', goal: { kind: 'build', target: 'electronics_factory', count: 1 }, reward: { money: 3000 } },
  { text: 'Build an Assembly Plant', hint: 'Components + electronics = machinery.', goal: { kind: 'build', target: 'assembly_plant', count: 1 }, reward: { money: 6000 } },
  { text: 'Produce 20 machinery', hint: 'Machinery sells well and unlocks floor -5.', goal: { kind: 'produce', target: 'machinery', count: 20 }, reward: { money: 10000, rp: 30 } },
  { text: 'Unlock floor -4', hint: 'Management and research.', goal: { kind: 'floor', count: 4 }, reward: { money: 15000 } },
  { text: 'Build an Office', hint: 'Managers generate data.', goal: { kind: 'build', target: 'office', count: 1 }, reward: { money: 15000 } },
  { text: 'Build a Research Laboratory', hint: 'Scientists turn data into research points.', goal: { kind: 'build', target: 'research_lab', count: 1 }, reward: { money: 20000, rp: 20 } },
  { text: 'Complete 5 research projects', hint: 'Open Research.', goal: { kind: 'research', count: 5 }, reward: { money: 40000 } },
  { text: 'Unlock floor -5', hint: 'Advanced industry.', goal: { kind: 'floor', count: 5 }, reward: { money: 100000, rp: 100 } },
  { text: 'Build Advanced Manufacturing', hint: 'Requires Microfabrication research.', goal: { kind: 'build', target: 'advanced_facility', count: 1 }, reward: { money: 150000 } },
  { text: 'Produce 10 tech modules', hint: 'Electronics + machinery + data.', goal: { kind: 'produce', target: 'modules', count: 10 }, reward: { money: 250000, rp: 150 } },
  { text: 'Earn $1M this run', hint: 'Reconstruction becomes available.', goal: { kind: 'earn', count: 1_000_000 }, reward: { money: 200000 } },
  { text: 'Perform a Reconstruction', hint: 'Settings → Reconstruction. Permanent bonuses!', goal: { kind: 'prestige', count: 1 }, reward: { money: 5000 } },
  { text: 'Unlock floor -6', hint: 'Requires Geothermal Survey research.', goal: { kind: 'floor', count: 6 }, reward: { money: 1000000, rp: 500 } },
  { text: 'Build a Geothermal Plant', hint: 'Fuel-free mega power.', goal: { kind: 'build', target: 'geothermal', count: 1 }, reward: { money: 2000000 } },
  { text: 'Unlock floor -7', hint: 'Requires Quantum Theory research.', goal: { kind: 'floor', count: 7 }, reward: { money: 5000000 } },
  { text: 'Produce 5 quantum cores', hint: 'The final product of the empire.', goal: { kind: 'produce', target: 'cores', count: 5 }, reward: { money: 20000000 } },
];

/** After the chain ends, endless scaling goals. */
export function endlessMission(n: number): MainMissionDef {
  const target = Math.round(1e8 * Math.pow(3, n));
  return { text: `Earn $${target.toLocaleString('en-US')} in total`, hint: 'Grow, automate, reconstruct.',
    goal: { kind: 'money', count: target }, reward: { money: Math.round(target * 0.05) } };
}

export interface DailyTemplate {
  id: string;
  make(floors: number, rand: () => number): { text: string; goal: MissionGoal; reward: Amounts };
}

const DAILY_ITEMS = ['ore', 'metal', 'components', 'electronics', 'machinery', 'modules', 'cores'];
const ITEM_LABEL: Record<string, string> = { ore: 'ore', metal: 'metal', components: 'components', electronics: 'electronics',
  machinery: 'machinery', modules: 'tech modules', cores: 'quantum cores' };
const ITEM_COUNT = [400, 150, 60, 30, 12, 5, 2];

export const DAILY_TEMPLATES: DailyTemplate[] = [
  { id: 'produce', make(floors, rand) {
      const max = Math.min(DAILY_ITEMS.length - 1, Math.max(0, floors - 1));
      const i = Math.max(0, max - Math.floor(rand() * 2));
      const c = ITEM_COUNT[i];
      return { text: `Produce ${c} ${ITEM_LABEL[DAILY_ITEMS[i]]}`, goal: { kind: 'produce', target: DAILY_ITEMS[i], count: c },
        reward: { money: Math.round(150 * Math.pow(4.5, floors - 1)), rp: floors >= 4 ? 10 * floors : 0 } };
    } },
  { id: 'earn', make(floors) {
      const c = Math.round(1500 * Math.pow(5, floors - 1));
      return { text: `Earn $${c.toLocaleString('en-US')}`, goal: { kind: 'money', count: c }, reward: { money: Math.round(c * 0.2) } };
    } },
  { id: 'upgrades', make(floors) {
      const c = 3 + floors;
      return { text: `Perform ${c} upgrades`, goal: { kind: 'upgrades', count: c }, reward: { money: Math.round(200 * Math.pow(4.5, floors - 1)) } };
    } },
  { id: 'build', make(floors) {
      const c = 2 + Math.floor(floors / 2);
      return { text: `Construct ${c} buildings`, goal: { kind: 'build', count: c }, reward: { money: Math.round(200 * Math.pow(4.5, floors - 1)) } };
    } },
  { id: 'orders', make(floors) {
      return { text: 'Complete 1 special production order', goal: { kind: 'orders', count: 1 }, reward: { money: Math.round(300 * Math.pow(4.5, floors - 1)) } };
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
  { id: 'first_build', name: 'Groundbreaking', desc: 'Construct your first building.', goal: { kind: 'build', count: 1 } },
  { id: 'build25', name: 'Industrial Park', desc: 'Construct 25 buildings.', goal: { kind: 'build', count: 25 } },
  { id: 'build100', name: 'Concrete Jungle', desc: 'Construct 100 buildings.', goal: { kind: 'build', count: 100 } },
  { id: 'earn10k', name: 'First Profits', desc: 'Earn $10,000 in total.', goal: { kind: 'money', count: 1e4 } },
  { id: 'earn1m', name: 'Millionaire', desc: 'Earn $1,000,000 in total.', goal: { kind: 'money', count: 1e6 } },
  { id: 'earn1b', name: 'Tycoon', desc: 'Earn $1,000,000,000 in total.', goal: { kind: 'money', count: 1e9 } },
  { id: 'floor3', name: 'Going Deeper', desc: 'Unlock floor -3.', goal: { kind: 'floor', count: 3 } },
  { id: 'floor5', name: 'Deep Industry', desc: 'Unlock floor -5.', goal: { kind: 'floor', count: 5 } },
  { id: 'floor7', name: 'Quantum Depths', desc: 'Unlock floor -7.', goal: { kind: 'floor', count: 7 } },
  { id: 'staff10', name: 'Team Player', desc: 'Employ 10 people at once.', goal: { kind: 'hire', count: 10 } },
  { id: 'staff30', name: 'Big Employer', desc: 'Employ 30 people at once.', goal: { kind: 'hire', count: 30 } },
  { id: 'research10', name: 'Scholar', desc: 'Complete 10 research projects.', goal: { kind: 'research', count: 10 } },
  { id: 'research25', name: 'Visionary', desc: 'Complete 25 research projects.', goal: { kind: 'research', count: 25 } },
  { id: 'level10', name: 'Fine-Tuned', desc: 'Upgrade a building to level 10.', goal: { kind: 'level', count: 10 } },
  { id: 'elevator8', name: 'Express Lift', desc: 'Upgrade the elevator to level 8.', goal: { kind: 'elevator', count: 8 } },
  { id: 'orders5', name: 'Reliable Supplier', desc: 'Complete 5 special orders.', goal: { kind: 'orders', count: 5 } },
  { id: 'prestige1', name: 'Rebuilt Stronger', desc: 'Perform a Reconstruction.', goal: { kind: 'prestige', count: 1 } },
  { id: 'prestige5', name: 'Phoenix Industries', desc: 'Perform 5 Reconstructions.', goal: { kind: 'prestige', count: 5 } },
];
