import { describe, expect, it } from 'vitest';
import { ForbiddenException } from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { FeatureGuard, FEATURE_METADATA } from './feature.guard';
import {
  checkColor,
  contrastRatio,
  DEFAULT_FEATURES,
  EMPTY_SETTINGS,
  mergeSettings,
  normalizeHex,
  parseSettingsPatch,
  resolveSettings,
  SettingsValidationError,
  storedFromRow,
} from './settings.schema';
import type { SettingsService } from './settings.service';
import { featureDisabled } from './settings.service';

const account = { id: 'a1', name: 'Planning Commission', slug: 'pc', logoUrl: null };

function expectInvalid(body: unknown, code = 'invalid_settings'): SettingsValidationError {
  try {
    parseSettingsPatch(body);
  } catch (err) {
    expect(err).toBeInstanceOf(SettingsValidationError);
    expect((err as SettingsValidationError).code).toBe(code);
    return err as SettingsValidationError;
  }
  throw new Error(`expected ${JSON.stringify(body)} to be rejected`);
}

describe('colour contrast', () => {
  it('computes WCAG ratios', () => {
    expect(contrastRatio('#000000', '#FFFFFF')).toBe(21);
    expect(contrastRatio('#FFFFFF', '#FFFFFF')).toBe(1);
    expect(contrastRatio('#5B5BD6', '#FFFFFF')).toBeGreaterThan(4.5);
  });

  it('normalizes hex and checks colours against the theme', () => {
    expect(normalizeHex('0a7c3e')).toBe('#0A7C3E');
    expect(normalizeHex('#abc')).toBeNull();
    expect(checkColor('#FFD400', 'primary').ok).toBe(false);
    expect(checkColor('#0A7C3E', 'primary').ok).toBe(true);
    expect(checkColor('#0B0B0B', 'primary').warnings[0]).toMatch(/dark theme/);
  });
});

describe('parseSettingsPatch', () => {
  it('accepts a full valid patch and normalizes colours', () => {
    const patch = parseSettingsPatch({
      branding: { displayName: 'Planning Commission', primaryColor: '0a7c3e', accentColor: '#1F5FAD', loginMessage: 'Welcome' },
      terminology: { en: { board: { singular: 'Project', plural: 'Projects' } }, am: { item: { singular: 'ተግባር' } } },
      locale: { timezone: 'Africa/Addis_Ababa', calendar: 'both', currency: 'ETB', weekStart: 'sunday', dateFormat: 'dd/MM/yyyy' },
      features: { automations: false },
    });
    expect(patch.branding?.primaryColor).toBe('#0A7C3E');
    expect(patch.locale?.currency).toBe('ETB');
  });

  it('rejects bad values with a path', () => {
    expect(expectInvalid({ locale: { timezone: 'Mars/Olympus' } }).path).toBe('locale.timezone');
    expectInvalid({ locale: { currency: 'XYZ1' } });
    expectInvalid({ locale: { calendar: 'julian' } });
    expectInvalid({ features: { teleport: true } });
    expectInvalid({ terminology: { en: { board: { singular: '{name}' } } } });
    expectInvalid({ terminology: { fr: { board: { singular: 'Tableau' } } } });
    expectInvalid({ branding: { primaryColor: 'green' } }, 'invalid_color');
    expectInvalid({ branding: { logoUrl: 'http://insecure.example/logo.png' } });
    expectInvalid({ surprise: 1 });
  });

  it('rejects a primary colour that fails contrast with white labels', () => {
    const err = expectInvalid({ branding: { primaryColor: '#FFD400' } }, 'insufficient_contrast');
    expect((err.details as { contrast: { onLight: number } }).contrast.onLight).toBeLessThan(4.5);
  });
});

describe('mergeSettings', () => {
  it('merges terminology per locale and noun, and null clears', () => {
    let s = mergeSettings(EMPTY_SETTINGS, parseSettingsPatch({ terminology: { en: { board: { singular: 'Project', plural: 'Projects' }, item: { singular: 'Task' } } } }));
    s = mergeSettings(s, parseSettingsPatch({ terminology: { en: { item: { plural: 'Tasks' } } } }));
    expect(s.terminology.en).toEqual({ board: { singular: 'Project', plural: 'Projects' }, item: { singular: 'Task', plural: 'Tasks' } });
    s = mergeSettings(s, parseSettingsPatch({ terminology: { en: { board: null } } }));
    expect(s.terminology.en).toEqual({ item: { singular: 'Task', plural: 'Tasks' } });
    s = mergeSettings(s, parseSettingsPatch({ terminology: { en: null }, branding: { displayName: 'X' } }));
    expect(s.terminology).toEqual({});
    s = mergeSettings(s, parseSettingsPatch({ branding: { displayName: null } }));
    expect(s.branding).toEqual({});
  });
});

describe('resolveSettings', () => {
  it('fills defaults and applies user overrides on top of org defaults', () => {
    const stored = mergeSettings(EMPTY_SETTINGS, parseSettingsPatch({ locale: { timezone: 'Africa/Addis_Ababa', calendar: 'ethiopian' }, features: { agile: false } }));
    const r = resolveSettings({ account, stored, user: { language: 'es', timezone: null, calendarDisplay: 'both' }, canEdit: false, updatedAt: null });
    expect(r.branding.displayName).toBe('Planning Commission');
    expect(r.features).toEqual({ ...DEFAULT_FEATURES, agile: false });
    expect(r.locale.currency).toBe('USD');
    expect(r.effective).toMatchObject({ language: 'es', timezone: 'Africa/Addis_Ababa', calendar: 'both' });
  });

  it('ignores junk in stored JSON', () => {
    const s = storedFromRow({ branding: null, terminology: [], locale: 'x', features: { agile: false, nope: true, sso: 'no' } });
    expect(s.features).toEqual({ agile: false });
    expect(s.branding).toEqual({});
  });
});

describe('FeatureGuard', () => {
  function contextFor(feature: string | undefined, auth: object) {
    class Ctl {}
    const handler = () => undefined;
    if (feature) Reflect.defineMetadata(FEATURE_METADATA, feature, handler);
    return {
      getHandler: () => handler,
      getClass: () => Ctl,
      switchToHttp: () => ({ getRequest: () => ({ auth, headers: {} }) }),
    } as never;
  }

  const settings = (enabled: boolean) =>
    ({
      assertEnabled: async (_: string, f: 'agile') => {
        if (!enabled) throw featureDisabled(f);
      },
    }) as unknown as SettingsService;

  it('passes enabled features and refuses disabled ones with feature_disabled', async () => {
    const auth = { userId: 'u', accountId: 'a', role: 'member' };
    const on = new FeatureGuard(new Reflector(), settings(true), {} as never);
    await expect(on.canActivate(contextFor('agile', auth))).resolves.toBe(true);
    const off = new FeatureGuard(new Reflector(), settings(false), {} as never);
    const err = await off.canActivate(contextFor('agile', auth)).catch((e) => e);
    expect(err).toBeInstanceOf(ForbiddenException);
    expect(err.getResponse()).toMatchObject({ code: 'feature_disabled', feature: 'agile' });
    await expect(off.canActivate(contextFor(undefined, auth))).resolves.toBe(true);
  });
});

describe('resetting locale and feature keys', () => {
  it('treats null as "back to the default", as the docs promise', () => {
    let s = mergeSettings(EMPTY_SETTINGS, parseSettingsPatch({ locale: { weekStart: 'sunday', currency: 'ETB' }, features: { automations: false } }));
    expect(s.locale.weekStart).toBe('sunday');
    expect(s.features.automations).toBe(false);

    s = mergeSettings(s, parseSettingsPatch({ locale: { weekStart: null }, features: { automations: null } }));
    expect('weekStart' in s.locale).toBe(false);
    expect(s.locale.currency).toBe('ETB');
    expect('automations' in s.features).toBe(false);
    const resolved = resolveSettings({ account, stored: s, user: { language: 'en', timezone: null, calendarDisplay: null }, canEdit: true, updatedAt: null });
    expect(resolved.features.automations).toBe(DEFAULT_FEATURES.automations);
    expect(resolved.locale.weekStart).toBe('monday');
  });
});
