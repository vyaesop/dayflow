import { z } from 'zod';
import { isValidTimeZone } from '../automations/automation-time';

/**
 * Organisation settings: the shapes, defaults, validation and resolution
 * rules. Pure (no Nest, no database) so the unit tests and the service share
 * one definition.
 */

// ------------------------------------------------------------------ constants

/** Modules an organisation can switch off. A missing flag means enabled. */
export const FEATURES = [
  'automations',
  'agile',
  'time_tracking',
  'formulas',
  'public_api',
  'webhooks',
  'import_export',
  'sso',
  // Map view + geography column (docs/api/maps.md) and public forms (docs/api/forms.md).
  'maps',
  'forms',
] as const;
export type Feature = (typeof FEATURES)[number];

/** Core nouns an organisation can rename. */
export const NOUNS = ['workspace', 'board', 'group', 'item', 'subitem', 'update'] as const;
export type Noun = (typeof NOUNS)[number];

/** Locales terminology may be given for (`am` is accepted ahead of the Amharic translation). */
export const TERM_LOCALES = ['en', 'es', 'zh', 'am'] as const;
export const LANGUAGES = ['en', 'es', 'zh', 'am'] as const;
export const CALENDARS = ['gregorian', 'ethiopian', 'both'] as const;
export const WEEK_STARTS = ['monday', 'sunday', 'saturday'] as const;
/** `locale` = follow the reader's language conventions. */
export const DATE_FORMATS = ['locale', 'dd/MM/yyyy', 'MM/dd/yyyy', 'yyyy-MM-dd', 'dd.MM.yyyy', 'd MMM yyyy'] as const;
export const NUMBER_FORMATS = ['locale', '1,234.56', '1.234,56', '1 234,56', '1234.56'] as const;

export type Calendar = (typeof CALENDARS)[number];

export interface Branding {
  displayName: string | null;
  logoUrl: string | null;
  primaryColor: string | null;
  accentColor: string | null;
  loginMessage: string | null;
}

export interface LocaleDefaults {
  defaultLanguage: (typeof LANGUAGES)[number];
  timezone: string;
  calendar: Calendar;
  weekStart: (typeof WEEK_STARTS)[number];
  dateFormat: (typeof DATE_FORMATS)[number];
  numberFormat: (typeof NUMBER_FORMATS)[number];
  currency: string;
}

export interface TermForms {
  singular?: string;
  plural?: string;
}
export type Terminology = Partial<Record<(typeof TERM_LOCALES)[number], Partial<Record<Noun, TermForms>>>>;
export type Features = Record<Feature, boolean>;

export const DEFAULT_BRANDING: Branding = {
  displayName: null,
  logoUrl: null,
  primaryColor: null,
  accentColor: null,
  loginMessage: null,
};

export const DEFAULT_LOCALE: LocaleDefaults = {
  defaultLanguage: 'en',
  timezone: 'UTC',
  calendar: 'gregorian',
  weekStart: 'monday',
  dateFormat: 'locale',
  numberFormat: 'locale',
  currency: 'USD',
};

/**
 * Map tiles and overlays (docs/api/maps.md). The default is OpenStreetMap's
 * public tile server, which is fine for evaluation only: production should
 * self-host tiles (data sovereignty, and OSM's tile usage policy).
 */
export interface MapSettings {
  /** XYZ template with `{z}`, `{x}`, `{y}` (and optionally `{s}`, `{r}`). */
  tileUrl: string;
  tileAttribution: string;
  maxZoom: number;
  /** Optional WMS endpoint drawn over the tiles (e.g. the commission's GIS server). */
  wmsUrl: string | null;
  /** Comma-separated WMS layer names. */
  wmsLayers: string | null;
}

export const DEFAULT_MAPS: MapSettings = {
  tileUrl: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
  tileAttribution: '© OpenStreetMap contributors',
  maxZoom: 19,
  wmsUrl: null,
  wmsLayers: null,
};

export const DEFAULT_FEATURES: Features = Object.fromEntries(FEATURES.map((f) => [f, true])) as Features;

/** The light theme's card surface and the dark theme's (apps/mobile tokens). */
export const THEME_LIGHT_SURFACE = '#FFFFFF';
export const THEME_DARK_SURFACE = '#1B1D25';
/** WCAG AA for normal text: buttons put white labels on the primary colour. */
export const MIN_PRIMARY_CONTRAST = 4.5;
/** WCAG 1.4.11 non-text contrast: accents are chips, focus rings, icons. */
export const MIN_ACCENT_CONTRAST = 3;

// ----------------------------------------------------------------- colours

const HEX = /^#?([0-9a-fA-F]{6})$/;

export function normalizeHex(value: string): string | null {
  const m = HEX.exec(value.trim());
  return m ? `#${m[1].toUpperCase()}` : null;
}

function channel(c: number): number {
  const s = c / 255;
  return s <= 0.03928 ? s / 12.92 : ((s + 0.055) / 1.055) ** 2.4;
}

/** WCAG relative luminance of `#RRGGBB`. */
export function luminance(hex: string): number {
  const n = parseInt(hex.slice(1), 16);
  return 0.2126 * channel((n >> 16) & 0xff) + 0.7152 * channel((n >> 8) & 0xff) + 0.0722 * channel(n & 0xff);
}

/** WCAG contrast ratio between two `#RRGGBB` colours, 1–21, two decimals. */
export function contrastRatio(a: string, b: string): number {
  const [hi, lo] = [luminance(a), luminance(b)].sort((x, y) => y - x);
  return Math.round(((hi + 0.05) / (lo + 0.05)) * 100) / 100;
}

export interface ColorReport {
  color: string;
  /** Against white text / the light theme's surface. */
  onLight: number;
  /** Against the dark theme's surface. */
  onDark: number;
  ok: boolean;
  warnings: string[];
}

/**
 * Checks a brand colour against the app theme. The primary colour carries
 * white button labels, so it needs 4.5:1 with white; an accent needs 3:1
 * against the light surface. Weak contrast on the dark surface only warns
 * (the client lightens tints there).
 */
export function checkColor(color: string, role: 'primary' | 'accent'): ColorReport {
  const onLight = contrastRatio(color, THEME_LIGHT_SURFACE);
  const onDark = contrastRatio(color, THEME_DARK_SURFACE);
  const min = role === 'primary' ? MIN_PRIMARY_CONTRAST : MIN_ACCENT_CONTRAST;
  const warnings: string[] = [];
  if (onDark < MIN_ACCENT_CONTRAST) warnings.push(`low contrast on the dark theme (${onDark}:1)`);
  return { color, onLight, onDark, ok: onLight >= min, warnings };
}

// -------------------------------------------------------------- validation

export class SettingsValidationError extends Error {
  constructor(
    message: string,
    readonly code: string = 'invalid_settings',
    readonly path?: string,
    readonly details?: Record<string, unknown>,
  ) {
    super(message);
  }
}

const KNOWN_CURRENCIES: ReadonlySet<string> | null = (() => {
  const intl = Intl as unknown as { supportedValuesOf?: (key: string) => string[] };
  try {
    return intl.supportedValuesOf ? new Set(intl.supportedValuesOf('currency')) : null;
  } catch {
    return null;
  }
})();

export function isValidCurrency(code: unknown): code is string {
  if (typeof code !== 'string' || !/^[A-Z]{3}$/.test(code)) return false;
  return KNOWN_CURRENCIES ? KNOWN_CURRENCIES.has(code) : true;
}

/** Single line, no ICU/placeholder syntax so a noun can be spliced into any l10n string. */
const termString = z
  .string()
  .trim()
  .min(1)
  .max(40)
  .refine((s) => !/[{}<>\p{Cc}]/u.test(s), 'must not contain braces, angle brackets or control characters');

const nullableText = (max: number) => z.string().trim().max(max).nullable();

const brandingPatch = z
  .object({
    displayName: nullableText(80).refine((v) => v === null || v.length > 0, 'must not be empty'),
    logoUrl: z
      .string()
      .trim()
      .max(500)
      .refine((v) => /^\/v1\/files\/[0-9a-f-]{36}\/content$/.test(v) || /^https:\/\/\S+$/.test(v), 'must be an uploaded file or an https URL')
      .nullable(),
    primaryColor: z.string().nullable(),
    accentColor: z.string().nullable(),
    loginMessage: nullableText(500),
  })
  .partial()
  .strict();

const termForms = z.object({ singular: termString, plural: termString }).partial().strict();
const nounMap = z.object(Object.fromEntries(NOUNS.map((n) => [n, termForms.nullable()])) as Record<Noun, z.ZodNullable<typeof termForms>>).partial().strict();
const terminologyPatch = z
  .object(Object.fromEntries(TERM_LOCALES.map((l) => [l, nounMap.nullable()])) as Record<(typeof TERM_LOCALES)[number], z.ZodNullable<typeof nounMap>>)
  .partial()
  .strict();

const localePatch = z
  .object({
    defaultLanguage: z.enum(LANGUAGES).nullable(),
    timezone: z.string().refine(isValidTimeZone, 'must be an IANA time zone such as Africa/Addis_Ababa').nullable(),
    calendar: z.enum(CALENDARS).nullable(),
    weekStart: z.enum(WEEK_STARTS).nullable(),
    dateFormat: z.enum(DATE_FORMATS).nullable(),
    numberFormat: z.enum(NUMBER_FORMATS).nullable(),
    currency: z.string().refine(isValidCurrency, 'must be an ISO 4217 code such as ETB').nullable(),
  })
  .partial()
  .strict();

const featuresPatch = z
  .object(Object.fromEntries(FEATURES.map((f) => [f, z.boolean().nullable()])) as Record<Feature, z.ZodNullable<z.ZodBoolean>>)
  .partial()
  .strict();

/** http(s) URL or a same-origin path (self-hosted tiles behind the API's host). */
const serverUrl = z
  .string()
  .trim()
  .max(500)
  .refine((v) => /^(https?:\/\/[^\s<>"]+|\/[^\s<>"]*)$/.test(v), 'must be an http(s) URL or a path starting with /');

const mapsPatch = z
  .object({
    tileUrl: serverUrl.refine((v) => ['{z}', '{x}', '{y}'].every((p) => v.includes(p)), 'must contain {z}, {x} and {y}').nullable(),
    tileAttribution: z
      .string()
      .trim()
      .min(1)
      .max(300)
      .refine((s) => !/[<>\p{Cc}]/u.test(s), 'must not contain angle brackets or control characters')
      .nullable(),
    maxZoom: z.number().int().min(1).max(22).nullable(),
    wmsUrl: serverUrl.nullable(),
    wmsLayers: z
      .string()
      .trim()
      .max(300)
      .regex(/^[\w:.\-, ]*$/, 'must be comma-separated layer names')
      .nullable(),
  })
  .partial()
  .strict();

export const settingsPatchSchema = z
  .object({ branding: brandingPatch, terminology: terminologyPatch, locale: localePatch, features: featuresPatch, maps: mapsPatch })
  .partial()
  .strict();

export type SettingsPatch = z.infer<typeof settingsPatchSchema>;

export const userPrefsSchema = z
  .object({
    timezone: z.string().refine(isValidTimeZone, 'must be an IANA time zone').nullable(),
    calendarDisplay: z.enum(CALENDARS).nullable(),
  })
  .partial();

/** Parses a PATCH body; throws SettingsValidationError with the first problem's path. */
export function parseSettingsPatch(body: unknown): SettingsPatch {
  const parsed = settingsPatchSchema.safeParse(body ?? {});
  if (!parsed.success) {
    const issue = parsed.error.issues[0];
    const path = issue.path.join('.');
    throw new SettingsValidationError(`${path || 'body'}: ${issue.message}`, 'invalid_settings', path);
  }
  const patch = parsed.data;
  for (const role of ['primary', 'accent'] as const) {
    const key = role === 'primary' ? 'primaryColor' : 'accentColor';
    const raw = patch.branding?.[key];
    if (raw === undefined || raw === null) continue;
    const hex = normalizeHex(raw);
    if (!hex) throw new SettingsValidationError(`branding.${key}: must be a #RRGGBB colour`, 'invalid_color', `branding.${key}`);
    const report = checkColor(hex, role);
    if (!report.ok) {
      throw new SettingsValidationError(
        `branding.${key}: ${hex} has a contrast of ${report.onLight}:1 against white; at least ${role === 'primary' ? MIN_PRIMARY_CONTRAST : MIN_ACCENT_CONTRAST}:1 is required`,
        'insufficient_contrast',
        `branding.${key}`,
        { contrast: report },
      );
    }
    patch.branding![key] = hex;
  }
  return patch;
}

// ------------------------------------------------------------------ merging

export interface StoredSettings {
  branding: Partial<Branding>;
  terminology: Terminology;
  locale: Partial<LocaleDefaults>;
  features: Partial<Features>;
  maps: Partial<MapSettings>;
}

export const EMPTY_SETTINGS: StoredSettings = { branding: {}, terminology: {}, locale: {}, features: {}, maps: {} };

/**
 * Applies a validated patch to the stored documents. Branding/locale keys
 * set to null are cleared (back to the default); a terminology locale or noun
 * set to null removes that override; an empty form string is never stored.
 */
export function mergeSettings(stored: StoredSettings, patch: SettingsPatch): StoredSettings {
  const branding = { ...stored.branding };
  for (const [k, v] of Object.entries(patch.branding ?? {})) {
    if (v === null) delete branding[k as keyof Branding];
    else (branding as Record<string, unknown>)[k] = v;
  }
  // `null` resets a key to its default, as for branding.
  const locale = withoutNulls({ ...stored.locale, ...(patch.locale ?? {}) }) as StoredSettings['locale'];
  const features = withoutNulls({ ...stored.features, ...(patch.features ?? {}) }) as StoredSettings['features'];
  const maps = withoutNulls({ ...(stored.maps ?? {}), ...(patch.maps ?? {}) }) as StoredSettings['maps'];
  const terminology: Terminology = JSON.parse(JSON.stringify(stored.terminology ?? {}));
  for (const [loc, nouns] of Object.entries(patch.terminology ?? {})) {
    const l = loc as keyof Terminology;
    if (nouns === null) {
      delete terminology[l];
      continue;
    }
    const current = { ...(terminology[l] ?? {}) };
    for (const [noun, forms] of Object.entries(nouns ?? {})) {
      const n = noun as Noun;
      if (forms === null) delete current[n];
      else {
        const next = { ...(current[n] ?? {}), ...forms };
        if (Object.keys(next).length) current[n] = next;
      }
    }
    if (Object.keys(current).length) terminology[l] = current;
    else delete terminology[l];
  }
  return { branding, terminology, locale, features, maps };
}

// --------------------------------------------------------------- resolution

export interface UserPrefs {
  language: string | null;
  timezone: string | null;
  calendarDisplay: Calendar | null;
}

export interface ResolvedSettings {
  account: { id: string; name: string; slug: string };
  branding: Branding;
  terminology: Terminology;
  locale: LocaleDefaults;
  features: Features;
  maps: MapSettings;
  user: UserPrefs;
  /** What applies to this user: their overrides on top of the organisation's defaults. */
  effective: LocaleDefaults & { language: string };
  canEdit: boolean;
  updatedAt: string | null;
}

export function resolveSettings(input: {
  account: { id: string; name: string; slug: string; logoUrl: string | null };
  stored: StoredSettings;
  user: UserPrefs;
  canEdit: boolean;
  updatedAt: Date | null;
}): ResolvedSettings {
  const { stored, user } = input;
  const branding: Branding = { ...DEFAULT_BRANDING, ...stored.branding };
  branding.displayName ??= input.account.name;
  branding.logoUrl ??= input.account.logoUrl;
  const locale: LocaleDefaults = { ...DEFAULT_LOCALE, ...stored.locale };
  const features: Features = { ...DEFAULT_FEATURES, ...stored.features };
  return {
    account: { id: input.account.id, name: input.account.name, slug: input.account.slug },
    branding,
    terminology: stored.terminology ?? {},
    locale,
    features,
    maps: { ...DEFAULT_MAPS, ...(stored.maps ?? {}) },
    user,
    effective: {
      ...locale,
      language: user.language ?? locale.defaultLanguage,
      timezone: user.timezone ?? locale.timezone,
      calendar: user.calendarDisplay ?? locale.calendar,
    },
    canEdit: input.canEdit,
    updatedAt: input.updatedAt?.toISOString() ?? null,
  };
}

/** Coerces whatever is in the JSON columns into the stored shape (drops keys a newer/older build wrote). */
export function storedFromRow(
  row: { branding: unknown; terminology: unknown; locale: unknown; features: unknown; maps?: unknown } | undefined,
): StoredSettings {
  if (!row) return EMPTY_SETTINGS;
  const obj = (v: unknown) => (v && typeof v === 'object' && !Array.isArray(v) ? (v as Record<string, unknown>) : {});
  const features = Object.fromEntries(Object.entries(obj(row.features)).filter(([k, v]) => (FEATURES as readonly string[]).includes(k) && typeof v === 'boolean'));
  return {
    branding: obj(row.branding) as Partial<Branding>,
    terminology: obj(row.terminology) as Terminology,
    locale: obj(row.locale) as Partial<LocaleDefaults>,
    features: features as Partial<Features>,
    maps: Object.fromEntries(Object.entries(obj(row.maps)).filter(([k]) => k in DEFAULT_MAPS)) as Partial<MapSettings>,
  };
}

function withoutNulls<T extends Record<string, unknown>>(value: T): Partial<T> {
  return Object.fromEntries(Object.entries(value).filter(([, v]) => v !== null)) as Partial<T>;
}
