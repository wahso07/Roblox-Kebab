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
  worker: { id: 'worker', name: 'Arbeiter', salary: 0.2, color: '#f28c28', good: ['resource'],
    desc: 'Bedient Minen, Schmelzen und einfache Anlagen.' },
  technician: { id: 'technician', name: 'Technikerin', salary: 0.35, color: '#5b8fc7', good: ['infrastructure'],
    desc: 'Hält Strom und Raffinerien am Laufen und repariert Ausfälle an ihrem Arbeitsplatz schnell.' },
  engineer: { id: 'engineer', name: 'Ingenieur', salary: 0.6, color: '#eef2f5', good: ['manufacturing'],
    desc: 'Leitet Fabriken, Montagelinien und Reaktoren.' },
  manager: { id: 'manager', name: 'Managerin', salary: 0.8, color: '#7b8592', good: ['management'],
    desc: 'Leitet Büros und Schulungen. Jede Managerin bringt +2 % Tempo für alles pro Stufe.' },
  scientist: { id: 'scientist', name: 'Forscher', salary: 0.9, color: '#5fd068', good: ['research'],
    desc: 'Erzeugt Forschungspunkte in Laboren.' },
};

export const JOB_IDS: JobId[] = ['worker', 'technician', 'engineer', 'manager', 'scientist'];

/** Jobs become available to hire as the facility grows (floors unlocked). */
export const JOB_UNLOCK_FLOOR: Record<JobId, number> = { worker: 1, technician: 1, engineer: 2, manager: 4, scientist: 4 };

export const FIRST_NAMES = ['Alex', 'Mara', 'Jonas', 'Lea', 'Tariq', 'Ines', 'Viktor', 'Sofia', 'Noah', 'Emre', 'Kira', 'Paul',
  'Nadia', 'Ben', 'Yuki', 'Omar', 'Lina', 'Felix', 'Zoe', 'Hugo', 'Ada', 'Milan', 'Rosa', 'Theo', 'Elif', 'Sam', 'Ivo', 'Nora'];
export const LAST_NAMES = ['Becker', 'Okafor', 'Novak', 'Hansen', 'Ruiz', 'Kowalski', 'Yilmaz', 'Lindqvist', 'Moreau', 'Tanaka',
  'Weber', 'Costa', 'Petrov', 'Haddad', 'Fischer', 'Silva', 'Brandt', 'Ivanova', 'Kraus', 'Duval', 'Meyer', 'Sato'];
