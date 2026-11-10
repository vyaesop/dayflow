/**
 * Mirror column aggregation — pure. A mirror shows one column of the items
 * linked through a connect-boards column, reduced to a single cell.
 */

export type MirrorKind = 'number' | 'status' | 'date' | 'people' | 'text';

export const MIRROR_AGGREGATIONS: Record<MirrorKind, readonly string[]> = {
  number: ['sum', 'avg', 'min', 'max', 'count'],
  status: ['list', 'battery'],
  date: ['earliest', 'latest', 'range'],
  people: ['union'],
  text: ['join', 'count'],
};

export const DEFAULT_MIRROR_AGGREGATION: Record<MirrorKind, string> = {
  number: 'sum',
  status: 'list',
  date: 'range',
  people: 'union',
  text: 'join',
};

/** The mirror kind of a target column type; null when it cannot be mirrored. */
export function mirrorKindOf(columnType: string): MirrorKind | null {
  switch (columnType) {
    case 'number':
    case 'rating':
    case 'vote':
    case 'checkbox':
      return 'number';
    case 'status':
      return 'status';
    case 'date':
    case 'timeline':
      return 'date';
    case 'people':
      return 'people';
    case 'text':
    case 'long_text':
    case 'email':
    case 'phone':
    case 'link':
    case 'location':
    case 'dropdown':
    case 'tags':
      return 'text';
    default:
      return null;
  }
}

export interface MirrorSource {
  /** The target column on the linked item's board. */
  column: { type: string; settings: unknown };
  /** The linked item's stored cell for that column. */
  value: unknown;
}

export interface StatusEntry {
  label: string;
  color: string;
  isDone: boolean;
}

export type MirrorValue =
  | { kind: 'number'; aggregation: string; number: number; count: number; display: string }
  | { kind: 'status'; aggregation: 'list'; labels: StatusEntry[]; display: string }
  | {
      kind: 'status';
      aggregation: 'battery';
      battery: Array<StatusEntry & { count: number }>;
      done: number;
      total: number;
      display: string;
    }
  | { kind: 'date'; aggregation: string; from: string; to: string; display: string }
  | { kind: 'people'; aggregation: 'union'; userIds: string[]; display: string }
  | { kind: 'text'; aggregation: string; text: string; count: number; display: string };

function rec(v: unknown): Record<string, unknown> | null {
  return typeof v === 'object' && v !== null && !Array.isArray(v) ? (v as Record<string, unknown>) : null;
}

function strings(v: unknown): string[] {
  return Array.isArray(v) ? v.filter((x): x is string => typeof x === 'string') : [];
}

function numberOf(source: MirrorSource): number | null {
  const cell = rec(source.value);
  switch (source.column.type) {
    case 'number':
      return typeof cell?.number === 'number' ? cell.number : null;
    case 'rating':
      return typeof cell?.rating === 'number' ? cell.rating : null;
    case 'vote':
      return cell ? strings(cell.userIds).length : null;
    case 'checkbox':
      return cell?.checked === true ? 1 : 0;
    default:
      return null;
  }
}

function statusOf(source: MirrorSource): StatusEntry | null {
  const cell = rec(source.value);
  const labels = (rec(source.column.settings)?.labels ?? []) as Array<{ id: string; label: string; color: string; isDone?: boolean }>;
  const label = Array.isArray(labels) ? labels.find((l) => l.id === cell?.labelId) : undefined;
  return label ? { label: label.label, color: label.color, isDone: label.isDone === true } : null;
}

function spanOf(source: MirrorSource): { from: string; to: string } | null {
  const cell = rec(source.value);
  if (!cell) return null;
  if (source.column.type === 'date') return typeof cell.date === 'string' ? { from: cell.date, to: cell.date } : null;
  if (typeof cell.from === 'string' && typeof cell.to === 'string') return { from: cell.from, to: cell.to };
  return null;
}

function textOf(source: MirrorSource): string | null {
  const cell = rec(source.value);
  if (!cell) return null;
  switch (source.column.type) {
    case 'text':
    case 'long_text':
      return typeof cell.text === 'string' ? cell.text : null;
    case 'email':
      return typeof cell.email === 'string' ? cell.email : null;
    case 'phone':
      return typeof cell.phone === 'string' ? cell.phone : null;
    case 'link':
      return typeof cell.url === 'string' ? cell.url : null;
    case 'location':
      return typeof cell.address === 'string' ? cell.address : null;
    case 'dropdown':
    case 'tags': {
      const options = (rec(source.column.settings)?.options ?? []) as Array<{ id: string; label: string }>;
      const labels = strings(cell.optionIds)
        .map((id) => (Array.isArray(options) ? options.find((o) => o.id === id)?.label : undefined))
        .filter((l): l is string => !!l);
      return labels.length ? labels.join(', ') : null;
    }
    default:
      return null;
  }
}

function formatNumber(n: number): string {
  return Number.isInteger(n) ? String(n) : String(Number(n.toPrecision(12)));
}

/**
 * Reduces the linked items' cells. Sources whose column is of another kind
 * are ignored; `null` means nothing to show (no linked item has a value).
 */
export function aggregateMirror(kind: MirrorKind, aggregation: string | undefined, sources: MirrorSource[]): MirrorValue | null {
  const agg = aggregation && MIRROR_AGGREGATIONS[kind].includes(aggregation) ? aggregation : DEFAULT_MIRROR_AGGREGATION[kind];
  const relevant = sources.filter((s) => mirrorKindOf(s.column.type) === kind);

  switch (kind) {
    case 'number': {
      const nums = relevant.map(numberOf).filter((n): n is number => n !== null);
      if (nums.length === 0) return null;
      let n: number;
      switch (agg) {
        case 'avg':
          n = nums.reduce((s, x) => s + x, 0) / nums.length;
          break;
        case 'min':
          n = Math.min(...nums);
          break;
        case 'max':
          n = Math.max(...nums);
          break;
        case 'count':
          n = nums.length;
          break;
        default:
          n = nums.reduce((s, x) => s + x, 0);
      }
      return { kind, aggregation: agg, number: n, count: nums.length, display: formatNumber(n) };
    }

    case 'status': {
      const entries = relevant.map(statusOf).filter((e): e is StatusEntry => e !== null);
      if (entries.length === 0) return null;
      if (agg === 'battery') {
        const buckets = new Map<string, StatusEntry & { count: number }>();
        for (const e of entries) {
          const key = `${e.label}\u0000${e.color}`;
          const bucket = buckets.get(key) ?? { ...e, count: 0 };
          bucket.count++;
          buckets.set(key, bucket);
        }
        const done = entries.filter((e) => e.isDone).length;
        return {
          kind,
          aggregation: 'battery',
          battery: [...buckets.values()],
          done,
          total: entries.length,
          display: `${done}/${entries.length} done`,
        };
      }
      return { kind, aggregation: 'list', labels: entries, display: entries.map((e) => e.label).join(', ') };
    }

    case 'date': {
      const spans = relevant.map(spanOf).filter((s): s is { from: string; to: string } => s !== null);
      if (spans.length === 0) return null;
      const earliest = spans.reduce((m, s) => (s.from < m ? s.from : m), spans[0].from);
      const latest = spans.reduce((m, s) => (s.to > m ? s.to : m), spans[0].to);
      if (agg === 'earliest') return { kind, aggregation: agg, from: earliest, to: earliest, display: earliest };
      if (agg === 'latest') return { kind, aggregation: agg, from: latest, to: latest, display: latest };
      return {
        kind,
        aggregation: 'range',
        from: earliest,
        to: latest,
        display: earliest === latest ? earliest : `${earliest} → ${latest}`,
      };
    }

    case 'people': {
      const ids = [...new Set(relevant.flatMap((s) => strings(rec(s.value)?.userIds)))];
      if (ids.length === 0) return null;
      return { kind, aggregation: 'union', userIds: ids, display: ids.length === 1 ? '1 person' : `${ids.length} people` };
    }

    case 'text': {
      const texts = relevant.map(textOf).filter((t): t is string => t !== null && t !== '');
      if (texts.length === 0) return null;
      if (agg === 'count') {
        return { kind, aggregation: 'count', text: String(texts.length), count: texts.length, display: String(texts.length) };
      }
      const text = texts.join(', ');
      return { kind, aggregation: 'join', text, count: texts.length, display: text };
    }
  }
}
