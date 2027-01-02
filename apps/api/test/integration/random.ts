/**
 * Seeded randomness for the query-layer tests, so a failing differential case
 * is reproducible from the seed printed with the failure.
 */
export class Rng {
  private state: number;

  constructor(seed: number) {
    this.state = seed >>> 0;
  }

  /** mulberry32: tiny, fast, and good enough for test data. */
  next(): number {
    this.state = (this.state + 0x6d2b79f5) >>> 0;
    let t = this.state;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  }

  int(min: number, max: number): number {
    return min + Math.floor(this.next() * (max - min + 1));
  }

  chance(p: number): boolean {
    return this.next() < p;
  }

  pick<T>(list: readonly T[]): T {
    return list[Math.floor(this.next() * list.length)];
  }

  /** A random subset (possibly empty), in random order. */
  subset<T>(list: readonly T[], max = list.length): T[] {
    const shuffled = [...list].sort(() => this.next() - 0.5);
    return shuffled.slice(0, this.int(0, Math.min(max, list.length)));
  }

  uuid(): string {
    const hex = () => this.int(0, 15).toString(16);
    const block = (n: number) => Array.from({ length: n }, hex).join('');
    return `${block(8)}-${block(4)}-4${block(3)}-${this.pick(['8', '9', 'a', 'b'])}${block(3)}-${block(12)}`;
  }
}

export function seedFromEnv(name: string, fallback: number): number {
  const raw = process.env[name];
  const parsed = raw ? Number(raw) : NaN;
  return Number.isFinite(parsed) ? parsed : fallback;
}
