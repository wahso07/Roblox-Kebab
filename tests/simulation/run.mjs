import { Lua } from '@luau-rs/luau';
import fs from 'fs';
import path from 'path';
const here = path.dirname(new URL(import.meta.url).pathname);
const lua = await Lua.create({ sandbox: false });
lua.setMemoryLimit(1024*1024*1024);
lua.globals.set('__load', lua.createFunction((p, env) => {
  const src = fs.readFileSync(p, 'utf8');
  return lua.load(src, { name: '@' + path.basename(p), environment: env ?? undefined });
}));
lua.globals.set('print', lua.createFunction((...a) => { console.log(a.map(x => typeof x === 'object' && x !== null ? String(x) : x).join(' ')); }));
lua.globals.set('__write', lua.createFunction((p, s) => { fs.writeFileSync(p, s); }, { args: [String, String] }));
lua.globals.set('__API', lua.load(fs.readFileSync(path.join(here,'api.luau'),'utf8'), {name:'@api'}).call()[0]);
lua.globals.set('SRC', path.resolve(here, '../../src') + '/');
lua.globals.set('HERE', here + '/');
lua.globals.set('SCENARIO', process.argv[2] || 'all');
lua.globals.set('SCENARIO_FILE', process.env.SCENARIO_FILE || 'scenario.luau');
const t0 = Date.now();
try {
  const out = lua.execute(fs.readFileSync(path.join(here, process.env.RUNNER || 'runner.luau'), 'utf8'), { name: '@runner' });
  console.log('result:', out);
} catch (e) { console.log('FATAL', e.message); process.exitCode = 1; }
console.log('time', (Date.now()-t0)/1000, 's');
