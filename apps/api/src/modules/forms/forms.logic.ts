import { createHmac, timingSafeEqual } from 'node:crypto';
import { BadRequestException } from '@nestjs/common';
import { z } from 'zod';
import { normalizeColumnValue } from '../boards/column-values';
import type { ColumnSettings } from '../columns/column-type';
import { parseGeoText } from '../columns/geo';
import { ISO_DATE, UUID } from '../columns/helpers';
import { parseCheckbox, parseNumber } from '../platform/imports/coerce';

/**
 * Public forms — the pure parts: the stored config, which columns can be
 * questions, turning submitted answers into cell values, and the bot checks
 * (honeypot + time-to-submit). No Nest services, no database.
 */

/** Column types a form can ask for. `files` only when the form allows uploads. */
export const QUESTION_TYPES = [
  'text',
  'long_text',
  'email',
  'phone',
  'link',
  'number',
  'rating',
  'date',
  'status',
  'dropdown',
  'tags',
  'checkbox',
  'location',
  'geo',
  'files',
] as const;

export const NAME_FIELD = 'name';
export const MAX_QUESTIONS = 50;
/** Hard cap of one upload; a form may lower it (`maxUploadMb`). */
export const MAX_UPLOAD_MB = 15;
/** Faster than this from page load to submit is a bot. */
export const MIN_FILL_MS = 3_000;
/** A page older than this must be reloaded (stale timing token). */
export const MAX_FILL_MS = 24 * 60 * 60 * 1000;
/** The honeypot input: hidden from people, filled in by naive bots. */
export const HONEYPOT_FIELD = 'website';
export const TIMING_FIELD = '_t';

/** Per-IP and per-form token buckets (Postgres, see forms.service). */
export const IP_LIMIT = { burst: 10, perHour: 30 };
export const FORM_LIMIT = { burst: 60, perHour: 600 };

export interface FormQuestion {
  /** `name` (the item name) or a column id. */
  field: string;
  label: string | null;
  help: string | null;
  required: boolean;
}

export interface FormConfig {
  title: string | null;
  description: string | null;
  questions: FormQuestion[];
  groupId: string | null;
  thankYouMessage: string | null;
  showLogo: boolean;
  allowFiles: boolean;
  maxUploadMb: number;
}

export const DEFAULT_FORM_CONFIG: FormConfig = {
  title: null,
  description: null,
  questions: [{ field: NAME_FIELD, label: null, help: null, required: true }],
  groupId: null,
  thankYouMessage: null,
  showLogo: true,
  allowFiles: false,
  maxUploadMb: 5,
};

const text = (max: number) => z.string().trim().max(max).nullable().transform((v) => (v ? v : null));

const questionSchema = z
  .object({
    field: z.string().min(1).max(64),
    label: text(200).optional().default(null),
    help: text(500).optional().default(null),
    required: z.boolean().optional().default(false),
  })
  .strict();

/** PATCH body (every key optional). `isOpen`, `closesAt`, `requireSignIn` live on the row. */
export const formPatchSchema = z
  .object({
    title: text(120),
    description: text(2000),
    questions: z.array(questionSchema).max(MAX_QUESTIONS),
    groupId: z.string().regex(UUID).nullable(),
    thankYouMessage: text(1000),
    showLogo: z.boolean(),
    allowFiles: z.boolean(),
    maxUploadMb: z.number().int().min(1).max(MAX_UPLOAD_MB),
    isOpen: z.boolean(),
    closesAt: z.string().datetime({ offset: true }).nullable(),
    requireSignIn: z.boolean(),
  })
  .partial()
  .strict();
export type FormPatch = z.infer<typeof formPatchSchema>;

export function invalidForm(message: string, path?: string): BadRequestException {
  return new BadRequestException({ statusCode: 400, code: 'invalid_form', message, ...(path ? { path } : {}) });
}

export function parseFormPatch(body: unknown): FormPatch {
  const parsed = formPatchSchema.safeParse(body ?? {});
  if (!parsed.success) {
    const issue = parsed.error.issues[0];
    const path = issue.path.join('.');
    throw invalidForm(`${path || 'body'}: ${issue.message}`, path);
  }
  return parsed.data;
}

/** Whatever is stored, as a full config (defaults for missing or malformed keys). */
export function configFromRow(raw: unknown): FormConfig {
  const obj = (raw && typeof raw === 'object' && !Array.isArray(raw) ? raw : {}) as Record<string, unknown>;
  const str = (v: unknown) => (typeof v === 'string' && v ? v : null);
  const questions = Array.isArray(obj.questions)
    ? obj.questions.flatMap((q) => {
        const p = questionSchema.safeParse(q);
        return p.success ? [p.data] : [];
      })
    : DEFAULT_FORM_CONFIG.questions;
  const maxUploadMb = typeof obj.maxUploadMb === 'number' && obj.maxUploadMb >= 1 && obj.maxUploadMb <= MAX_UPLOAD_MB ? obj.maxUploadMb : 5;
  return {
    title: str(obj.title),
    description: str(obj.description),
    questions,
    groupId: str(obj.groupId),
    thankYouMessage: str(obj.thankYouMessage),
    showLogo: obj.showLogo !== false,
    allowFiles: obj.allowFiles === true,
    maxUploadMb,
  };
}

export interface FormColumn {
  id: string;
  type: string;
  title: string;
  settings: unknown;
  scope?: string;
}

/** Item-level columns that can be asked for. */
export function questionableColumns(columns: FormColumn[], allowFiles: boolean): FormColumn[] {
  return columns.filter(
    (c) => (c.scope ?? 'items') === 'items' && (QUESTION_TYPES as readonly string[]).includes(c.type) && (allowFiles || c.type !== 'files'),
  );
}

/** Checks questions against the board: known columns, no duplicates, files only when allowed. */
export function validateQuestions(questions: FormQuestion[], columns: FormColumn[], allowFiles: boolean): FormQuestion[] {
  const allowed = new Set(questionableColumns(columns, allowFiles).map((c) => c.id));
  const seen = new Set<string>();
  questions.forEach((q, i) => {
    if (seen.has(q.field)) throw invalidForm(`questions[${i}]: "${q.field}" is asked twice`, `questions.${i}.field`);
    seen.add(q.field);
    if (q.field !== NAME_FIELD && !allowed.has(q.field)) {
      throw invalidForm(`questions[${i}]: "${q.field}" is not a column a form can ask for`, `questions.${i}.field`);
    }
  });
  return questions;
}

// ------------------------------------------------------------------ answers

/** A submitted answer: a string (HTML form), a list (multi-selects), or a structured value (JSON clients). */
export type RawAnswer = string | string[] | Record<string, unknown> | number | boolean | null | undefined;

function first(raw: RawAnswer): string {
  if (Array.isArray(raw)) return (raw[0] ?? '').trim();
  if (typeof raw === 'number' || typeof raw === 'boolean') return String(raw);
  return typeof raw === 'string' ? raw.trim() : '';
}

function list(raw: RawAnswer): string[] {
  const values = Array.isArray(raw) ? raw : typeof raw === 'string' ? [raw] : [];
  return values.map((v) => String(v).trim()).filter(Boolean);
}

/**
 * The raw cell value for one answer (before the column type's own
 * validation), or null when unanswered. Throws BadRequestException with a
 * message suitable for showing next to the question.
 *
 * HTML forms post strings; selects post label/option ids; geo questions post
 * `<id>__lat` / `<id>__lng` (merged into `{lat, lng}` by the caller) or text
 * (GeoJSON, WKT, "lat, lng").
 */
export function answerToRaw(type: string, raw: RawAnswer): unknown {
  if (raw && typeof raw === 'object' && !Array.isArray(raw)) {
    // A structured value from a JSON client, except the lat/lng pair of a geo question.
    if (type === 'geo' && ('lat' in raw || 'lng' in raw)) {
      const lat = parseNumber(String(raw.lat ?? ''));
      const lng = parseNumber(String(raw.lng ?? ''));
      if (lat === null && lng === null) return null;
      if (lat === null || lng === null) throw new BadRequestException('Enter both latitude and longitude');
      return { geometry: { type: 'Point', coordinates: [lng, lat] } };
    }
    return raw;
  }
  const s = first(raw);
  switch (type) {
    case 'text':
    case 'long_text':
      return s ? { text: s } : null;
    case 'email':
      return s ? { email: s } : null;
    case 'phone':
      return s ? { phone: s } : null;
    case 'link':
      return s ? { url: s } : null;
    case 'location':
      return s ? { address: s } : null;
    case 'number': {
      if (!s) return null;
      const n = parseNumber(s);
      if (n === null) throw new BadRequestException('Enter a number');
      return { number: n };
    }
    case 'rating': {
      if (!s) return null;
      const n = Number(s);
      if (!Number.isInteger(n)) throw new BadRequestException('Choose a rating');
      return { rating: n };
    }
    case 'date':
      if (!s) return null;
      if (!ISO_DATE.test(s)) throw new BadRequestException('Enter a date as YYYY-MM-DD');
      return { date: s };
    case 'status':
      return s ? { labelId: s } : null;
    case 'dropdown':
    case 'tags': {
      const ids = list(raw);
      return ids.length ? { optionIds: [...new Set(ids)] } : null;
    }
    case 'checkbox': {
      if (!s) return null;
      const checked = parseCheckbox(s) ?? s === 'on';
      return checked ? { checked: true } : null;
    }
    case 'geo':
      return s ? parseGeoText(s) : null;
    default:
      throw new BadRequestException('This question cannot be answered here');
  }
}

/** True when a normalised cell counts as answered for a required question. */
function answered(value: Record<string, unknown> | null): boolean {
  return value !== null && Object.keys(value).length > 0;
}

export interface ParsedSubmission {
  name: string | null;
  values: Record<string, unknown>;
  /** Field → message, in question order. */
  errors: Record<string, string>;
  /** Files questions that were answered (the uploads are handled by the caller). */
  fileFields: string[];
}

/**
 * Validates every answer against its question and column (the column type's
 * own `normalizeValue` runs here, so errors can be shown per question; the
 * item write path validates again). Files questions are reported in
 * `fileFields` when `uploads` has files for them.
 */
export function parseSubmission(
  config: FormConfig,
  columns: FormColumn[],
  answers: Record<string, RawAnswer>,
  uploads: Record<string, number> = {},
): ParsedSubmission {
  const byId = new Map(columns.map((c) => [c.id, c]));
  const out: ParsedSubmission = { name: null, values: {}, errors: {}, fileFields: [] };
  for (const q of config.questions) {
    if (q.field === NAME_FIELD) {
      const name = first(answers[NAME_FIELD]).slice(0, 500);
      if (name) out.name = name;
      else if (q.required) out.errors[q.field] = 'required';
      continue;
    }
    const column = byId.get(q.field);
    if (!column) continue; // a deleted column: the question disappears
    if (column.type === 'files') {
      if (!config.allowFiles) continue;
      if ((uploads[q.field] ?? 0) > 0) out.fileFields.push(q.field);
      else if (q.required) out.errors[q.field] = 'required';
      continue;
    }
    try {
      const raw = answerToRaw(column.type, answers[q.field]);
      const value = raw === null ? null : normalizeColumnValue(column.type, (column.settings ?? {}) as ColumnSettings, raw);
      if (answered(value)) out.values[q.field] = value;
      else if (q.required) out.errors[q.field] = 'required';
    } catch (err) {
      const response = (err as BadRequestException).getResponse?.();
      const message = typeof response === 'object' && response && 'message' in response ? (response as { message: unknown }).message : (err as Error).message;
      out.errors[q.field] = Array.isArray(message) ? String(message[0]) : String(message);
    }
  }
  return out;
}

// ------------------------------------------------------------ bot checks

/** `<issuedAtMs>.<hmac>`: embedded in the page, proves when it was served. */
export function issueTimingToken(secret: string, formId: string, now = Date.now()): string {
  return `${now}.${sign(secret, formId, now)}`;
}

function sign(secret: string, formId: string, at: number): string {
  return createHmac('sha256', secret).update(`form:${formId}:${at}`).digest('base64url').slice(0, 32);
}

export type TimingVerdict = 'ok' | 'too_fast' | 'expired' | 'invalid';

/** Checks the page's timing token: authentic, not too fast, not stale. */
export function checkTiming(secret: string, formId: string, token: unknown, now = Date.now()): TimingVerdict {
  if (typeof token !== 'string') return 'invalid';
  const m = /^(\d{10,16})\.([A-Za-z0-9_-]{32})$/.exec(token);
  if (!m) return 'invalid';
  const at = Number(m[1]);
  const expected = Buffer.from(sign(secret, formId, at));
  const given = Buffer.from(m[2]);
  if (expected.length !== given.length || !timingSafeEqual(expected, given)) return 'invalid';
  const elapsed = now - at;
  if (elapsed < MIN_FILL_MS) return 'too_fast';
  if (elapsed > MAX_FILL_MS) return 'expired';
  return 'ok';
}

/** True when the honeypot input carries anything (a person never sees it). */
export function honeypotTripped(answers: Record<string, unknown>): boolean {
  const v = answers[HONEYPOT_FIELD];
  return typeof v === 'string' ? v.trim() !== '' : v !== undefined && v !== null;
}

/** Whether submissions are accepted right now. */
export function acceptingSubmissions(row: { isOpen: boolean; closesAt: Date | null }, now = new Date()): boolean {
  return row.isOpen && (!row.closesAt || row.closesAt.getTime() > now.getTime());
}
