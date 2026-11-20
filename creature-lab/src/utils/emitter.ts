type Handler = (payload?: any) => void;

/** Minimal event bus used to notify rendering/UI/audio about simulation events. */
export class Emitter {
  private map = new Map<string, Set<Handler>>();
  on(ev: string, fn: Handler): () => void {
    if (!this.map.has(ev)) this.map.set(ev, new Set());
    this.map.get(ev)!.add(fn);
    return () => this.map.get(ev)?.delete(fn);
  }
  emit(ev: string, payload?: unknown): void {
    this.map.get(ev)?.forEach(fn => fn(payload));
  }
}
