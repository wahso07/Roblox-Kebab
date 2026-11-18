/**
 * Tiny DOM morpher: updates `target` to match `html` while keeping existing
 * elements (and therefore focus, scroll position and in-flight taps) intact.
 */
export function morphHTML(target: HTMLElement, html: string): void {
  const tpl = document.createElement('template');
  tpl.innerHTML = html;
  morphChildren(target, tpl.content);
}

function morphChildren(from: Node, to: Node): void {
  const a = Array.from(from.childNodes);
  const b = Array.from(to.childNodes);
  for (let i = 0; i < b.length; i++) {
    const nb = b[i];
    const na = a[i];
    if (!na) { from.appendChild(nb); continue; }
    if (na.nodeType !== nb.nodeType || na.nodeName !== nb.nodeName || keyOf(na) !== keyOf(nb)) {
      from.replaceChild(nb, na);
      continue;
    }
    if (na.nodeType === Node.TEXT_NODE || na.nodeType === Node.COMMENT_NODE) {
      if (na.nodeValue !== nb.nodeValue) na.nodeValue = nb.nodeValue;
      continue;
    }
    const ea = na as Element, eb = nb as Element;
    syncAttrs(ea, eb);
    if (ea instanceof HTMLInputElement && document.activeElement === ea) continue;
    if (ea.tagName === 'svg') {
      if (ea.innerHTML !== eb.innerHTML) ea.innerHTML = eb.innerHTML;
      continue;
    }
    morphChildren(ea, eb);
  }
  for (let i = a.length - 1; i >= b.length; i--) from.removeChild(a[i]);
}

function keyOf(n: Node): string | null {
  return n.nodeType === Node.ELEMENT_NODE ? (n as Element).getAttribute('data-key') : null;
}

function syncAttrs(a: Element, b: Element) {
  for (const at of Array.from(a.attributes)) if (!b.hasAttribute(at.name)) a.removeAttribute(at.name);
  for (const at of Array.from(b.attributes)) if (a.getAttribute(at.name) !== at.value) a.setAttribute(at.name, at.value);
  if (a instanceof HTMLInputElement && b instanceof HTMLInputElement && document.activeElement !== a) {
    if (a.value !== b.getAttribute('value')) a.value = b.getAttribute('value') ?? '';
  }
  if (a instanceof HTMLButtonElement) a.disabled = b.hasAttribute('disabled');
}
