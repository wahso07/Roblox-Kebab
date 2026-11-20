// Dev tool: renders every species (and all mutations of a few) for art review.
import { creatureURL } from '../creatures/art';
import { SPECIES } from '../config/species';
import { MUTATION_IDS } from '../config/mutations';

const out = document.getElementById('out')!;
let html = '<h2>Alle Arten</h2><div class="g">';
for (const s of SPECIES) html += `<div class="c"><img src="${creatureURL(s.art, s.id, s.stage, null, 3)}"><div>${s.num}. ${s.name}</div></div>`;
html += '</div><h2>Mutationen</h2><div class="g">';
for (const id of ['sprossel', 'zundfuchs', 'quarzling', 'nachtpanther']) {
  const s = SPECIES.find(x => x.id === id)!;
  for (const m of MUTATION_IDS) html += `<div class="c"><img src="${creatureURL(s.art, s.id, s.stage, m, 3)}"><div>${s.name} · ${m}</div></div>`;
}
out.innerHTML = html + '</div>';
