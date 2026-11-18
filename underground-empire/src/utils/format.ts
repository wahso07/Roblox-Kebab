const UNITS = ['', 'K', 'M', 'B', 'T', 'Qa', 'Qi'];

/** Compact number formatting: 1234 -> 1.23K */
export function fmt(n: number, digits = 2): string {
  if (!isFinite(n)) return '0';
  const neg = n < 0;
  let v = Math.abs(n);
  if (v < 1000) {
    const s = v < 10 && v % 1 !== 0 ? v.toFixed(1) : Math.floor(v).toString();
    return (neg ? '-' : '') + s;
  }
  let u = 0;
  while (v >= 1000 && u < UNITS.length - 1) { v /= 1000; u++; }
  const d = v >= 100 ? 0 : v >= 10 ? 1 : digits;
  return (neg ? '-' : '') + v.toFixed(d) + UNITS[u];
}

export function fmtMoney(n: number): string {
  const a = Math.abs(n);
  const body = a > 0 && a < 1 ? a.toFixed(2) : fmt(a);
  return (n < 0 ? '-$' : '$') + body;
}

export function fmtRate(n: number): string {
  if (Math.abs(n) < 0.005) return '0/s';
  const s = Math.abs(n) < 10 ? Math.abs(n).toFixed(Math.abs(n) < 1 ? 2 : 1) : fmt(Math.abs(n));
  return (n < 0 ? '-' : '+') + s + '/s';
}

export function fmtTime(sec: number): string {
  sec = Math.max(0, Math.floor(sec));
  const h = Math.floor(sec / 3600), m = Math.floor((sec % 3600) / 60), s = sec % 60;
  if (h > 0) return `${h}h ${m.toString().padStart(2, '0')}m`;
  if (m > 0) return `${m}m ${s.toString().padStart(2, '0')}s`;
  return `${s}s`;
}

export function pct(v: number): string {
  return Math.round(v * 100) + '%';
}

export function escapeHtml(s: string): string {
  return s.replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c] as string));
}
