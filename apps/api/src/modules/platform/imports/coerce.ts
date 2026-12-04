import { parseGeoText } from '../../columns/geo';
/**
 * Text → Dayflow cell value conversion for imports, plus the detectors the
 * preview uses to suggest column types. Everything here is pure.
 */
export type DateOrder = 'auto' | 'DMY' | 'MDY';

export interface Member {
  userId: string;
  email: string;
  fullName: string;
}

const MONTHS: Record<string, number> = {
  jan: 1, feb: 2, mar: 3, apr: 4, may: 5, jun: 6, jul: 7, aug: 8, sep: 9, sept: 9, oct: 10, nov: 11, dec: 12,
  january: 1, february: 2, march: 3, april: 4, june: 6, july: 7, august: 8, september: 9, october: 10, november: 11, december: 12,
};

function pad(n: number): string {
  return String(n).padStart(2, '0');
}

function realDate(y: number, m: number, d: number): boolean {
  const dt = new Date(Date.UTC(y, m - 1, d));
  return dt.getUTCFullYear() === y && dt.getUTCMonth() === m - 1 && dt.getUTCDate() === d;
}

function fullYear(y: number): number {
  return y < 100 ? (y < 70 ? 2000 + y : 1900 + y) : y;
}

function parseTime(raw: string | undefined, meridiem?: string): string | undefined {
  if (!raw) return undefined;
  const m = /^(\d{1,2}):(\d{2})(?::\d{2}(?:\.\d+)?)?$/.exec(raw);
  if (!m) return undefined;
  let h = Number(m[1]);
  const min = Number(m[2]);
  if (meridiem) {
    const pm = meridiem.toLowerCase() === 'pm';
    if (h === 12) h = pm ? 12 : 0;
    else if (pm) h += 12;
  }
  if (h > 23 || min > 59) return undefined;
  return `${pad(h)}:${pad(min)}`;
}

export interface ParsedDate {
  date: string;
  time?: string;
}

/**
 * Parses the date formats people actually export: ISO (`2026-03-04`,
 * `2026-03-04T10:30:00Z`, `2026-03-04 10:30`), slashed/dotted day-first or
 * month-first (`04/03/2026`, `3.4.26` — `order` decides when ambiguous;
 * `auto` picks day-first only when the first number is > 12), Jira's
 * `04/Mar/26 10:30 AM`, `4 Mar 2026`, `Mar 4, 2026`, and Excel serial day
 * numbers. Returns null when nothing matches.
 */
export function parseDate(raw: string, order: DateOrder = 'auto'): ParsedDate | null {
  const s = raw.trim();
  if (!s) return null;
  let m: RegExpExecArray | null;

  if ((m = /^(\d{4})-(\d{1,2})-(\d{1,2})(?:[T ](\d{1,2}:\d{2}(?::\d{2}(?:\.\d+)?)?)(Z|[+-]\d{2}:?\d{2})?)?$/.exec(s))) {
    const [y, mo, d] = [Number(m[1]), Number(m[2]), Number(m[3])];
    if (!realDate(y, mo, d)) return null;
    if (m[5]) {
      // Absolute timestamp: normalise to UTC.
      const dt = new Date(s.replace(' ', 'T'));
      if (Number.isNaN(dt.getTime())) return null;
      const iso = dt.toISOString();
      const time = iso.slice(11, 16);
      return time === '00:00' ? { date: iso.slice(0, 10) } : { date: iso.slice(0, 10), time };
    }
    const time = parseTime(m[4]);
    return time && time !== '00:00' ? { date: `${y}-${pad(mo)}-${pad(d)}`, time } : { date: `${y}-${pad(mo)}-${pad(d)}` };
  }

  // 04/Mar/26 10:30 AM (Jira), 4-Mar-2026, 4 Mar 2026, 04/March/2026
  if ((m = /^(\d{1,2})[\s/.-]([A-Za-z]{3,9})[\s/.-](\d{2,4})(?:[\s,]+(\d{1,2}:\d{2}(?::\d{2})?)\s*([AaPp][Mm])?)?$/.exec(s))) {
    const mo = MONTHS[m[2].toLowerCase()];
    const [d, y] = [Number(m[1]), fullYear(Number(m[3]))];
    if (!mo || !realDate(y, mo, d)) return null;
    const time = parseTime(m[4], m[5]);
    return time && time !== '00:00' ? { date: `${y}-${pad(mo)}-${pad(d)}`, time } : { date: `${y}-${pad(mo)}-${pad(d)}` };
  }

  // Mar 4, 2026 / March 4 2026 (optionally with a time)
  if ((m = /^([A-Za-z]{3,9})\.?\s+(\d{1,2})(?:st|nd|rd|th)?,?\s+(\d{4})(?:[\s,]+(\d{1,2}:\d{2}(?::\d{2})?)\s*([AaPp][Mm])?)?$/.exec(s))) {
    const mo = MONTHS[m[1].toLowerCase()];
    const [d, y] = [Number(m[2]), Number(m[3])];
    if (!mo || !realDate(y, mo, d)) return null;
    const time = parseTime(m[4], m[5]);
    return time && time !== '00:00' ? { date: `${y}-${pad(mo)}-${pad(d)}`, time } : { date: `${y}-${pad(mo)}-${pad(d)}` };
  }

  // 04/03/2026, 4.3.26, 04-03-2026 (+ optional time)
  if ((m = /^(\d{1,2})[/.-](\d{1,2})[/.-](\d{2,4})(?:[\sT,]+(\d{1,2}:\d{2}(?::\d{2})?)\s*([AaPp][Mm])?)?$/.exec(s))) {
    const a = Number(m[1]);
    const b = Number(m[2]);
    const y = fullYear(Number(m[3]));
    let dayFirst: boolean;
    if (order === 'DMY') dayFirst = true;
    else if (order === 'MDY') dayFirst = false;
    else dayFirst = a > 12 && b <= 12;
    const [d, mo] = dayFirst ? [a, b] : [b, a];
    if (!realDate(y, mo, d)) return null;
    const time = parseTime(m[4], m[5]);
    return time && time !== '00:00' ? { date: `${y}-${pad(mo)}-${pad(d)}`, time } : { date: `${y}-${pad(mo)}-${pad(d)}` };
  }

  // Excel serial day number (1900 system), only in a plausible range (1982–2064).
  if (/^\d{5}(\.\d+)?$/.test(s)) {
    const serial = Number(s);
    if (serial >= 30000 && serial <= 60000) {
      const ms = Math.round((serial - 25569) * 86_400_000);
      const iso = new Date(ms).toISOString();
      return { date: iso.slice(0, 10) };
    }
  }
  return null;
}

/** `1,234.50`, `$1 234`, `12%`, `(3)` → numbers; null when not numeric. */
export function parseNumber(raw: string): number | null {
  let s = raw.trim();
  if (!s) return null;
  let negative = false;
  if (/^\(.*\)$/.test(s)) {
    negative = true;
    s = s.slice(1, -1);
  }
  s = s.replace(/^[\s$€£¥₹]+|[\s$€£¥₹%]+$/g, '').replace(/[\s,_](?=\d{3}\b)/g, '');
  if (!/^[+-]?(\d+\.?\d*|\.\d+)(e[+-]?\d+)?$/i.test(s)) return null;
  const n = Number(s);
  if (!Number.isFinite(n)) return null;
  return negative ? -n : n;
}

const TRUE_WORDS = new Set(['true', 'yes', 'y', '1', 'x', '✓', '✔', 'v', 'checked', 'done', 'on']);
const FALSE_WORDS = new Set(['false', 'no', 'n', '0', '', 'unchecked', 'off']);

export function parseCheckbox(raw: string): boolean | null {
  const s = raw.trim().toLowerCase();
  if (TRUE_WORDS.has(s)) return true;
  if (FALSE_WORDS.has(s)) return false;
  return null;
}

/** Splits a multi-value cell on commas, semicolons or newlines. */
export function splitList(raw: string): string[] {
  return [...new Set(raw.split(/[,;\n]/).map((v) => v.trim()).filter(Boolean))];
}

export function normalizeKey(value: string): string {
  return value.trim().toLowerCase().replace(/\s+/g, ' ');
}

/** Matches people by email (exact) or full name (case-insensitive). */
export function matchPeople(raw: string, members: Member[]): { userIds: string[]; unmatched: string[] } {
  const byEmail = new Map(members.map((m) => [m.email.toLowerCase(), m.userId]));
  const byName = new Map<string, string | null>();
  for (const m of members) {
    const key = normalizeKey(m.fullName);
    byName.set(key, byName.has(key) ? null : m.userId); // ambiguous names match nobody
  }
  const userIds: string[] = [];
  const unmatched: string[] = [];
  for (const part of splitList(raw)) {
    const emailMatch = /<([^>]+@[^>]+)>/.exec(part)?.[1] ?? (part.includes('@') ? part : null);
    const id = emailMatch ? byEmail.get(emailMatch.toLowerCase()) : byName.get(normalizeKey(part));
    if (id) userIds.push(id);
    else unmatched.push(part);
  }
  return { userIds: [...new Set(userIds)], unmatched };
}

const EMAIL = /^[^\s@]{1,64}@[^\s@]+\.[^\s@]{2,}$/;
const URL_RE = /https?:\/\/[^\s"'<>]+/i;
const PHONE = /^[+()\-\s\d]{6,32}$/;

export interface CoerceContext {
  labels: Map<string, string>; // normalized label text → label id
  options: Map<string, string>; // normalized option text → option id
  members: Member[];
  dateOrder: DateOrder;
  ratingMax?: number;
}

export type Coerced = { value: Record<string, unknown> | null; error?: string };

/** Converts one imported text cell to a value for `type`; never throws. */
export function coerceCell(type: string, raw: string, ctx: CoerceContext): Coerced {
  const s = raw.trim();
  if (!s) return { value: null };
  switch (type) {
    case 'text':
      return { value: { text: s.slice(0, 5000) } };
    case 'long_text':
      return { value: { text: s.slice(0, 20_000) } };
    case 'number': {
      const n = parseNumber(s);
      return n === null ? { value: null, error: `"${s}" is not a number` } : { value: { number: n } };
    }
    case 'status': {
      const id = ctx.labels.get(normalizeKey(s));
      return id ? { value: { labelId: id } } : { value: null, error: `No status label "${s}" (a status column holds at most 40 labels)` };
    }
    case 'dropdown':
    case 'tags': {
      const ids: string[] = [];
      const missing: string[] = [];
      for (const part of splitList(s)) {
        const id = ctx.options.get(normalizeKey(part));
        if (id) ids.push(id);
        else missing.push(part);
      }
      return {
        value: ids.length ? { optionIds: [...new Set(ids)] } : null,
        error: missing.length ? `Unknown option(s): ${missing.join(', ')}` : undefined,
      };
    }
    case 'people': {
      const { userIds, unmatched } = matchPeople(s, ctx.members);
      return {
        value: userIds.length ? { userIds } : null,
        error: unmatched.length ? `No account member matches ${unmatched.map((u) => `"${u}"`).join(', ')}` : undefined,
      };
    }
    case 'date': {
      const d = parseDate(s, ctx.dateOrder);
      return d ? { value: d.time ? { date: d.date, time: d.time } : { date: d.date } } : { value: null, error: `"${s}" is not a recognised date` };
    }
    case 'timeline': {
      const parts = s.split(/\s+(?:-|–|to)\s+|\s*→\s*/);
      if (parts.length === 2) {
        const from = parseDate(parts[0], ctx.dateOrder);
        const to = parseDate(parts[1], ctx.dateOrder);
        if (from && to && from.date <= to.date) return { value: { from: from.date, to: to.date } };
      }
      const single = parseDate(s, ctx.dateOrder);
      if (single) return { value: { from: single.date, to: single.date } };
      return { value: null, error: `"${s}" is not a date range (use "2026-01-01 - 2026-01-31")` };
    }
    case 'checkbox': {
      const b = parseCheckbox(s);
      return b === null ? { value: null, error: `"${s}" is not a yes/no value` } : { value: b ? { checked: true } : null };
    }
    case 'email': {
      const email = /<([^>]+)>/.exec(s)?.[1] ?? s.split(/\s+-\s+/).pop()!.trim();
      return EMAIL.test(email) ? { value: { email } } : { value: null, error: `"${s}" is not an email address` };
    }
    case 'phone':
      return PHONE.test(s) ? { value: { phone: s } } : { value: null, error: `"${s}" is not a phone number` };
    case 'link': {
      const url = URL_RE.exec(s)?.[0];
      if (!url) return { value: null, error: `"${s}" has no http(s) URL` };
      const label = s.replace(url, '').replace(/\s*-\s*$/, '').trim();
      return { value: label ? { url, label: label.slice(0, 200) } : { url } };
    }
    case 'location':
      return { value: { address: s.slice(0, 500) } };
    case 'geo':
      // GeoJSON text, WKT (what the CSV/Excel export writes) or "lat, lng".
      try {
        return { value: parseGeoText(s) as Record<string, unknown> | null };
      } catch (err) {
        return { value: null, error: `"${s.slice(0, 60)}" is not a geometry: ${(err as Error).message}` };
      }
    case 'rating': {
      const n = parseNumber(s);
      const max = ctx.ratingMax ?? 5;
      return n !== null && Number.isInteger(n) && n >= 1 && n <= max
        ? { value: { rating: n } }
        : { value: null, error: `"${s}" is not a rating between 1 and ${max}` };
    }
    default:
      return { value: null, error: `Column type "${type}" cannot be imported` };
  }
}

export const IMPORTABLE_TYPES = [
  'text',
  'long_text',
  'number',
  'status',
  'dropdown',
  'tags',
  'people',
  'date',
  'timeline',
  'checkbox',
  'email',
  'phone',
  'link',
  'location',
  'rating',
  'geo',
] as const;
export type ImportableType = (typeof IMPORTABLE_TYPES)[number];

/** Header-name hints (checked before looking at values). */
const HEADER_HINTS: Array<[RegExp, ImportableType]> = [
  [/^(status|state|stage|priority|progress|phase)$/i, 'status'],
  [/^(owner|owners|assignee|assignees|assigned to|person|people|reporter|responsible|team members?)$/i, 'people'],
  [/(^|\s)(date|due|deadline|created|updated|start|end|resolved)(\s|$)/i, 'date'],
  [/^(timeline|date range|duration window)$/i, 'timeline'],
  [/e-?mail/i, 'email'],
  [/^(phone|mobile|tel|telephone)( number)?$/i, 'phone'],
  [/^(link|url|website|web site)$/i, 'link'],
  [/^(tags|labels|components)$/i, 'tags'],
  [/^(location|address|city)$/i, 'location'],
  [/^(geometry|geom|wkt|geojson|shape|footprint)$/i, 'geo'],
  [/^(description|notes?|details|comments?|summary text)$/i, 'long_text'],
];

/**
 * Suggests a column type from its header and sample values. Status is
 * suggested for low-cardinality repeated text; people when most values
 * match account members.
 */
export function suggestType(header: string, samples: string[], members: Member[]): ImportableType {
  const values = samples.map((v) => v.trim()).filter(Boolean);
  for (const [re, type] of HEADER_HINTS) {
    if (re.test(header.trim())) {
      if (type === 'date' && values.length && values.filter((v) => parseDate(v)).length / values.length < 0.6) break;
      return type;
    }
  }
  if (values.length === 0) return 'text';
  const share = (pred: (v: string) => boolean) => values.filter(pred).length / values.length;
  if (share((v) => parseCheckbox(v) !== null && !/^\d+$/.test(v)) >= 0.9) return 'checkbox';
  if (share((v) => parseNumber(v) !== null) >= 0.9) return 'number';
  if (share((v) => parseDate(v) !== null) >= 0.8) return 'date';
  if (share((v) => EMAIL.test(v)) >= 0.8) return 'email';
  if (share((v) => URL_RE.test(v)) >= 0.8) return 'link';
  if (members.length && share((v) => matchPeople(v, members).unmatched.length === 0) >= 0.6) return 'people';
  if (values.some((v) => v.length > 200)) return 'long_text';
  const distinct = new Set(values.map(normalizeKey));
  if (distinct.size <= Math.min(40, Math.max(2, Math.ceil(values.length / 2))) && values.length >= 3) return 'status';
  return 'text';
}

const DONE_WORDS = /^(done|complete|completed|closed|resolved|finished|shipped|released)$/i;
const LABEL_COLORS = ['blue', 'amber', 'green', 'red', 'purple', 'teal', 'pink', 'indigo', 'grey'];

/** Status labels for distinct imported values (max 40), with done-ish words marked done. */
export function labelsFor(values: string[]): Array<{ id: string; label: string; color: string; isDone: boolean }> {
  const out: Array<{ id: string; label: string; color: string; isDone: boolean }> = [];
  const seen = new Set<string>();
  for (const raw of values) {
    const label = raw.trim().slice(0, 80);
    const key = normalizeKey(label);
    if (!label || seen.has(key)) continue;
    seen.add(key);
    const done = DONE_WORDS.test(label);
    const color = done ? 'green' : /stuck|blocked|critical|highest|urgent/i.test(label) ? 'red' : LABEL_COLORS[out.length % LABEL_COLORS.length];
    out.push({ id: `imp_${out.length + 1}_${slug(label)}`, label, color, isDone: done });
    if (out.length === 40) break;
  }
  return out;
}

export function slug(value: string): string {
  return (
    value
      .toLowerCase()
      .normalize('NFKD')
      .replace(/[^\w]+/g, '_')
      .replace(/^_+|_+$/g, '')
      .slice(0, 30) || 'x'
  );
}
