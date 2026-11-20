// German number formatting: decimal comma, compact suffixes.
const UNITS = ['', 'K', ' Mio', ' Mrd', ' Bio', ' Brd', ' Trd'];

const dec = (v: number, d: number) => v.toFixed(d).replace('.', ',');

/** Compact number formatting: 1234 -> 1,23K, 2_500_000 -> 2,50 Mio */
export function fmt(n: number, digits = 2): string {
  if (!isFinite(n)) return '0';
  const neg = n < 0;
  let v = Math.abs(n);
  if (v < 1000) {
    const s = v < 10 && v % 1 !== 0 ? dec(v, 1) : Math.floor(v).toString();
    return (neg ? '-' : '') + s;
  }
  let u = 0;
  while (v >= 1000 && u < UNITS.length - 1) { v /= 1000; u++; }
  const d = v >= 100 ? 0 : v >= 10 ? 1 : digits;
  return (neg ? '-' : '') + dec(v, d) + UNITS[u];
}

export function fmtMoney(n: number): string {
  const a = Math.abs(n);
  const body = a > 0 && a < 1 ? dec(a, 2) : fmt(a);
  return (n < 0 ? '-' : '') + body + ' $';
}

export function fmtRate(n: number): string {
  if (Math.abs(n) < 0.005) return '0/s';
  const a = Math.abs(n);
  const s = a < 10 ? dec(a, a < 1 ? 2 : 1) : fmt(a);
  return (n < 0 ? '-' : '+') + s + '/s';
}

export function fmtTime(sec: number): string {
  sec = Math.max(0, Math.floor(sec));
  const h = Math.floor(sec / 3600), m = Math.floor((sec % 3600) / 60), s = sec % 60;
  if (h > 0) return `${h} Std ${m.toString().padStart(2, '0')} Min`;
  if (m > 0) return `${m} Min ${s.toString().padStart(2, '0')} s`;
  return `${s} s`;
}

export function pct(v: number): string {
  return Math.round(v * 100) + ' %';
}

export function escapeHtml(s: string): string {
  return s.replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c] as string));
}
