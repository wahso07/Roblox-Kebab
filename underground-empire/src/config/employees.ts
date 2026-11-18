import type { BuildingCategory, JobId } from '../game/types';

export interface JobDef {
  id: JobId;
  name: string;
  salary: number; // $/s at level 1
  desc: string;
  /** categories where this job is most effective (in addition to building.jobs) */
  good: BuildingCategory[];
  color: string;
}

export const JOBS: Record<JobId, JobDef> = {
  worker: { id: 'worker', name: 'Worker', salary: 0.2, color: '#f28c28', good: ['resource'],
    desc: 'Runs mines, processors and simple production lines.' },
  technician: { id: 'technician', name: 'Technician', salary: 0.35, color: '#5b8fc7', good: ['infrastructure'],
    desc: 'Keeps power and refineries running. Repairs breakdowns at their workplace for free.' },
  engineer: { id: 'engineer', name: 'Engineer', salary: 0.6, color: '#eef2f5', good: ['manufacturing'],
    desc: 'Drives factories, assembly lines and reactors.' },
  manager: { id: 'manager', name: 'Manager', salary: 0.8, color: '#7b8592', good: ['management'],
    desc: 'Runs offices and training. Each assigned manager adds +2% global efficiency per level.' },
  scientist: { id: 'scientist', name: 'Scientist', salary: 0.9, color: '#5fd068', good: ['research'],
    desc: 'Generates research in laboratories and technology centers.' },
};

export const JOB_IDS: JobId[] = ['worker', 'technician', 'engineer', 'manager', 'scientist'];

/** Jobs become available to hire as the facility grows (floors unlocked). */
export const JOB_UNLOCK_FLOOR: Record<JobId, number> = { worker: 1, technician: 1, engineer: 2, manager: 4, scientist: 4 };

export const FIRST_NAMES = ['Alex', 'Mara', 'Jonas', 'Lea', 'Tariq', 'Ines', 'Viktor', 'Sofia', 'Noah', 'Emre', 'Kira', 'Paul',
  'Nadia', 'Ben', 'Yuki', 'Omar', 'Lina', 'Felix', 'Zoe', 'Hugo', 'Ada', 'Milan', 'Rosa', 'Theo', 'Elif', 'Sam', 'Ivo', 'Nora'];
export const LAST_NAMES = ['Becker', 'Okafor', 'Novak', 'Hansen', 'Ruiz', 'Kowalski', 'Yilmaz', 'Lindqvist', 'Moreau', 'Tanaka',
  'Weber', 'Costa', 'Petrov', 'Haddad', 'Fischer', 'Silva', 'Brandt', 'Ivanova', 'Kraus', 'Duval', 'Meyer', 'Sato'];
