import { BALANCE } from '../config/balance';
import type { BuildingDef } from '../game/types';

export const speedMult = (level: number) => 1 + BALANCE.level.speed * (level - 1);
export const powerUse = (d: BuildingDef, level: number) => (d.power < 0 ? -d.power * (1 + BALANCE.level.power * (level - 1)) : 0);
export const powerOut = (d: BuildingDef, level: number) => (d.power > 0 ? d.power * (1 + BALANCE.level.producerPower * (level - 1)) : 0);
export const fuelUse = (d: BuildingDef, level: number) => (d.fuel ?? 0) * (1 + 0.35 * (level - 1));
export const upkeepOf = (d: BuildingDef, level: number) => d.upkeep * (1 + BALANCE.level.upkeep * (level - 1));
export const visualStage = (level: number) => (level >= BALANCE.stages[2] ? 2 : level >= BALANCE.stages[1] ? 1 : 0);
