import { describe, expect, it } from 'vitest';
import { EMPTY_SETTINGS, mergeSettings, parseSettingsPatch, resolveSettings } from '../settings/settings.schema';
import { escapeHtml, pickLanguage, renderFormPage, stringsFor } from './forms.html';
import {
  acceptingSubmissions,
  checkTiming,
  configFromRow,
  DEFAULT_FORM_CONFIG,
  honeypotTripped,
  issueTimingToken,
  MIN_FILL_MS,
  parseFormPatch,
  parseSubmission,
  validateQuestions,
  type FormColumn,
} from './forms.logic';
import { verdict } from './rate-buckets';

const SECRET = 'test-secret';
const columns: FormColumn[] = [
  { id: '00000000-0000-4000-8000-000000000001', type: 'email', title: 'Email', settings: {} },
  { id: '00000000-0000-4000-8000-000000000002', type: 'status', title: 'Topic', settings: { labels: [{ id: 'roads', label: 'Roads', color: 'blue', isDone: false }] } },
  { id: '00000000-0000-4000-8000-000000000003', type: 'geo', title: 'Where', settings: {} },
  { id: '00000000-0000-4000-8000-000000000004', type: 'files', title: 'Photos', settings: {} },
  { id: '00000000-0000-4000-8000-000000000005', type: 'formula', title: 'Score', settings: {} },
];
const [email, topic, where, photos, formula] = columns.map((c) => c.id);
const q = (field: string, required = false) => ({ field, label: null, help: null, required });

describe('form bot checks', () => {
  it('rejects a filled honeypot', () => {
    expect(honeypotTripped({ website: 'http://spam' })).toBe(true);
    expect(honeypotTripped({ website: '' })).toBe(false);
    expect(honeypotTripped({})).toBe(false);
  });

  it('checks the signed time-to-submit token', () => {
    const t0 = 1_800_000_000_000;
    const token = issueTimingToken(SECRET, 'form-1', t0);
    expect(checkTiming(SECRET, 'form-1', token, t0 + MIN_FILL_MS + 1)).toBe('ok');
    expect(checkTiming(SECRET, 'form-1', token, t0 + 500)).toBe('too_fast');
    expect(checkTiming(SECRET, 'form-1', token, t0 + 2 * 24 * 3600 * 1000)).toBe('expired');
    expect(checkTiming(SECRET, 'form-2', token, t0 + 10_000)).toBe('invalid');
    expect(checkTiming('other', 'form-1', token, t0 + 10_000)).toBe('invalid');
    // Backdating the timestamp breaks the signature.
    expect(checkTiming(SECRET, 'form-1', token.replace(/^\d+/, String(t0 - 60_000)), t0 + 10_000)).toBe('invalid');
    expect(checkTiming(SECRET, 'form-1', undefined, t0)).toBe('invalid');
  });

  it('computes token-bucket verdicts', () => {
    expect(verdict(3.2, { burst: 10, perHour: 3600 })).toEqual({ allowed: true, retryAfter: 0 });
    expect(verdict(0.5, { burst: 10, perHour: 3600 })).toEqual({ allowed: false, retryAfter: 1 });
    expect(verdict(0, { burst: 10, perHour: 30 })).toEqual({ allowed: false, retryAfter: 120 });
  });

  it('knows when a form accepts submissions', () => {
    const now = new Date('2026-12-04T10:00:00Z');
    expect(acceptingSubmissions({ isOpen: true, closesAt: null }, now)).toBe(true);
    expect(acceptingSubmissions({ isOpen: false, closesAt: null }, now)).toBe(false);
    expect(acceptingSubmissions({ isOpen: true, closesAt: new Date('2026-12-04T09:59:59Z') }, now)).toBe(false);
    expect(acceptingSubmissions({ isOpen: true, closesAt: new Date('2026-12-05T00:00:00Z') }, now)).toBe(true);
  });
});

describe('form config', () => {
  it('validates patches and questions', () => {
    expect(parseFormPatch({ title: '  Plan  ', questions: [{ field: email, required: true }] })).toEqual({
      title: 'Plan',
      questions: [q(email, true)],
    });
    expect(() => parseFormPatch({ maxUploadMb: 100 })).toThrow();
    expect(() => parseFormPatch({ nope: 1 })).toThrow();
    expect(validateQuestions([q('name'), q(email), q(where)], columns, false)).toHaveLength(3);
    expect(() => validateQuestions([q(email), q(email)], columns, false)).toThrow(/twice/);
    expect(() => validateQuestions([q(formula)], columns, false)).toThrow(/not a column/);
    expect(() => validateQuestions([q(photos)], columns, false)).toThrow(/not a column/);
    expect(validateQuestions([q(photos)], columns, true)).toHaveLength(1);
    expect(configFromRow({})).toEqual(DEFAULT_FORM_CONFIG);
  });

  it('turns answers into cell values with per-question errors', () => {
    const config = { ...DEFAULT_FORM_CONFIG, questions: [q('name', true), q(email, true), q(topic), q(where)] };
    const ok = parseSubmission(config, columns, { name: ' Abebe ', [email]: 'a@example.org', [topic]: 'roads', [where]: { lat: '9.03', lng: '38.74' } });
    expect(ok.errors).toEqual({});
    expect(ok.name).toBe('Abebe');
    expect(ok.values[email]).toEqual({ email: 'a@example.org' });
    expect(ok.values[topic]).toEqual({ labelId: 'roads' });
    expect(ok.values[where]).toMatchObject({ geometry: { type: 'Point', coordinates: [38.74, 9.03] } });

    const bad = parseSubmission(config, columns, { [email]: 'not-an-email', [topic]: 'nope', [where]: { lat: '95', lng: '1' } });
    expect(bad.errors.name).toBe('required');
    expect(Object.keys(bad.errors).sort()).toEqual(['name', email, topic, where].sort());
  });
});

describe('public page', () => {
  it('picks the language: ?lang, Accept-Language, org default, English', () => {
    expect(pickLanguage('zh', 'es', 'en')).toBe('zh');
    expect(pickLanguage(undefined, 'fr-FR, es;q=0.8, en;q=0.5', 'en')).toBe('es');
    expect(pickLanguage(undefined, 'am-ET', 'zh')).toBe('am');
    expect(pickLanguage(undefined, 'fr', 'am')).toBe('am');
    expect(pickLanguage(undefined, 'fr', 'zh')).toBe('zh');
    expect(pickLanguage(undefined, undefined, 'am')).toBe('am');
    expect(pickLanguage(undefined, undefined, 'fr')).toBe('en');
    expect(Object.keys(stringsFor('am'))).toEqual(Object.keys(stringsFor('en')));
  });

  it('renders escaped, script-free HTML with the honeypot and timing token', () => {
    const html = renderFormPage({
      lang: 'es',
      brand: { name: 'Comisión <b>', logoUrl: 'https://tracker.example/logo.png', primaryColor: '#0A7C3E' },
      title: 'Plan <script>alert(1)</script>',
      config: { ...DEFAULT_FORM_CONFIG, questions: [{ field: topic, label: 'Tema', help: null, required: true }] },
      columns,
      action: '/f/abc',
      timingToken: '123.abc',
    });
    expect(html).not.toMatch(/<script/i);
    expect(html).toContain(escapeHtml('Plan <script>alert(1)</script>'));
    expect(html).toContain('name="website"');
    expect(html).toContain('name="_t" value="123.abc"');
    expect(html).toContain('<option value="roads">Roads</option>');
    expect(html).toContain('Enviar');
    // Third-party logos are never loaded.
    expect(html).not.toContain('tracker.example');
  });
});

describe('maps settings', () => {
  it('defaults to OpenStreetMap and validates overrides', () => {
    const resolved = (stored = EMPTY_SETTINGS) =>
      resolveSettings({
        account: { id: 'a', name: 'A', slug: 'a', logoUrl: null },
        stored,
        user: { language: null, timezone: null, calendarDisplay: null },
        canEdit: true,
        updatedAt: null,
      });
    expect(resolved().maps.tileUrl).toBe('https://tile.openstreetmap.org/{z}/{x}/{y}.png');
    expect(resolved().features.maps).toBe(true);
    expect(resolved().features.forms).toBe(true);
    const stored = mergeSettings(
      EMPTY_SETTINGS,
      parseSettingsPatch({ maps: { tileUrl: '/tiles/{z}/{x}/{y}.png', wmsUrl: 'https://gis.example.gov.et/wms', wmsLayers: 'parcels,zoning' } }),
    );
    expect(resolved(stored).maps).toMatchObject({ tileUrl: '/tiles/{z}/{x}/{y}.png', wmsLayers: 'parcels,zoning', maxZoom: 19 });
    expect(() => parseSettingsPatch({ maps: { tileUrl: 'https://tiles.example/{z}.png' } })).toThrow(/\{z\}/);
    expect(() => parseSettingsPatch({ maps: { tileAttribution: '<script>' } })).toThrow();
    expect(resolved(mergeSettings(stored, parseSettingsPatch({ maps: { tileUrl: null } }))).maps.tileUrl).toContain('openstreetmap');
  });
});
