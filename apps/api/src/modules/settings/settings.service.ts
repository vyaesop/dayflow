import { BadRequestException, ForbiddenException, Inject, Injectable, NotFoundException } from '@nestjs/common';
import { eq } from 'drizzle-orm';
import type { AuthContext } from '../../common/auth-context';
import { Database, DRIZZLE, type Executor } from '../../db/db.module';
import { runAsAccount, withRlsBypass } from '../../db/tenant-scope';
import { accounts, accountSettings, userProfiles } from '../../db/schema';
import { FilesService } from '../files/files.service';
import { AuditService } from '../security/audit.service';
import {
  CALENDARS,
  DEFAULT_LOCALE,
  mergeSettings,
  parseSettingsPatch,
  resolveSettings,
  SettingsValidationError,
  storedFromRow,
  userPrefsSchema,
  type Branding,
  type Calendar,
  type Feature,
  type ResolvedSettings,
  type SettingsPatch,
  type StoredSettings,
} from './settings.schema';

/** Cached per process; a save invalidates its own process at once and others within the TTL. */
const CACHE_TTL_MS = 30_000;

/** What emails and other server-side renderers need about an organisation. */
export interface OrgBrand {
  name: string;
  primaryColor: string | null;
  logoUrl: string | null;
}

export interface PublicBranding {
  displayName: string;
  logoUrl: string | null;
  primaryColor: string | null;
  accentColor: string | null;
  loginMessage: string | null;
}

export function featureDisabled(feature: Feature): ForbiddenException {
  return new ForbiddenException({
    statusCode: 403,
    code: 'feature_disabled',
    feature,
    message: `The ${feature.replace(/_/g, ' ')} module is turned off for this organisation.`,
  });
}

/**
 * Organisation settings: read (every member, resolved with the caller's own
 * overrides), update (admins, audit-logged), and the lookups the rest of the
 * API makes — feature flags, the organisation time zone, email branding.
 */
@Injectable()
export class SettingsService {
  private readonly cache = new Map<string, { at: number; stored: StoredSettings; updatedAt: Date | null }>();

  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly audit: AuditService,
    private readonly files: FilesService,
  ) {}

  // ------------------------------------------------------------- lookups

  async stored(accountId: string): Promise<{ stored: StoredSettings; updatedAt: Date | null }> {
    const hit = this.cache.get(accountId);
    if (hit && Date.now() - hit.at < CACHE_TTL_MS) return hit;
    const [row] = await this.db.select().from(accountSettings).where(eq(accountSettings.accountId, accountId)).limit(1);
    const entry = { at: Date.now(), stored: storedFromRow(row), updatedAt: row?.updatedAt ?? null };
    this.cache.set(accountId, entry);
    if (this.cache.size > 5_000) this.cache.delete(this.cache.keys().next().value!);
    return entry;
  }

  async isEnabled(accountId: string, feature: Feature): Promise<boolean> {
    return (await this.stored(accountId)).stored.features[feature] !== false;
  }

  async assertEnabled(accountId: string, feature: Feature): Promise<void> {
    if (!(await this.isEnabled(accountId, feature))) throw featureDisabled(feature);
  }

  /** The organisation's IANA time zone (default UTC). */
  async timezoneFor(accountId: string): Promise<string> {
    return (await this.stored(accountId)).stored.locale.timezone ?? DEFAULT_LOCALE.timezone;
  }

  /**
   * The organisation's calendar for server-side grouping (reports, budget
   * roll-ups): `ethiopian` when the org calendar is `ethiopian` or `both`
   * (EC is the primary calendar in `both`), else `gregorian`.
   */
  async calendarFor(accountId: string): Promise<'gregorian' | 'ethiopian'> {
    const calendar = (await this.stored(accountId)).stored.locale.calendar ?? DEFAULT_LOCALE.calendar;
    return calendar === 'gregorian' ? 'gregorian' : 'ethiopian';
  }

  /**
   * How date presets resolve for a requester: their effective calendar
   * (`calendarDisplay` override, else the org's; `both` counts as Ethiopian),
   * the org week start, and the time zone when one was configured.
   */
  async presetOptionsFor(
    accountId: string,
    userId: string | null,
  ): Promise<{ calendar: 'gregorian' | 'ethiopian'; weekStart: 'monday' | 'sunday' | 'saturday'; timeZone?: string }> {
    const { locale } = (await this.stored(accountId)).stored;
    let profile: { timezone: string | null; calendarDisplay: string | null } | undefined;
    if (userId) {
      [profile] = await this.db
        .select({ timezone: userProfiles.timezone, calendarDisplay: userProfiles.calendarDisplay })
        .from(userProfiles)
        .where(eq(userProfiles.userId, userId))
        .limit(1);
    }
    const display = (CALENDARS as readonly string[]).includes(profile?.calendarDisplay ?? '') ? (profile!.calendarDisplay as Calendar) : null;
    const calendar = display ?? locale.calendar ?? DEFAULT_LOCALE.calendar;
    const timeZone = profile?.timezone ?? locale.timezone ?? undefined;
    return {
      calendar: calendar === 'gregorian' ? 'gregorian' : 'ethiopian',
      weekStart: locale.weekStart ?? DEFAULT_LOCALE.weekStart,
      ...(timeZone ? { timeZone } : {}),
    };
  }

  /** The organisation's default currency (ISO 4217) — new currency columns start with it. */
  async currencyFor(accountId: string): Promise<string> {
    return (await this.stored(accountId)).stored.locale.currency ?? DEFAULT_LOCALE.currency;
  }

  async brandFor(accountId: string): Promise<OrgBrand | null> {
    const [account] = await this.db
      .select({ name: accounts.name, logoUrl: accounts.logoUrl })
      .from(accounts)
      .where(eq(accounts.id, accountId))
      .limit(1);
    if (!account) return null;
    const { branding } = (await this.stored(accountId)).stored;
    return {
      name: branding.displayName ?? account.name,
      primaryColor: branding.primaryColor ?? null,
      logoUrl: branding.logoUrl ?? account.logoUrl ?? null,
    };
  }

  /** Login-screen branding by account slug — unauthenticated, so only what a login page shows. */
  async publicBranding(slug: string): Promise<PublicBranding> {
    // Unauthenticated: only the slug lookup crosses accounts (row-level
    // security); the settings read then runs as the resolved account.
    const [account] = await withRlsBypass('settings.public-branding', () =>
      this.db
        .select({ id: accounts.id, name: accounts.name, logoUrl: accounts.logoUrl })
        .from(accounts)
        .where(eq(accounts.slug, slug))
        .limit(1),
    );
    if (!account) throw new NotFoundException('No such organisation');
    const { branding } = (await runAsAccount(account.id, () => this.stored(account.id))).stored;
    return {
      displayName: branding.displayName ?? account.name,
      logoUrl: branding.logoUrl ?? account.logoUrl ?? null,
      primaryColor: branding.primaryColor ?? null,
      accentColor: branding.accentColor ?? null,
      loginMessage: branding.loginMessage ?? null,
    };
  }

  // ------------------------------------------------------------ endpoints

  async get(auth: AuthContext): Promise<ResolvedSettings> {
    const [account] = await this.db
      .select({ id: accounts.id, name: accounts.name, slug: accounts.slug, logoUrl: accounts.logoUrl })
      .from(accounts)
      .where(eq(accounts.id, auth.accountId))
      .limit(1);
    if (!account) throw new NotFoundException('Account not found');
    const [profile] = await this.db
      .select({ language: userProfiles.language, timezone: userProfiles.timezone, calendarDisplay: userProfiles.calendarDisplay })
      .from(userProfiles)
      .where(eq(userProfiles.userId, auth.userId))
      .limit(1);
    const { stored, updatedAt } = await this.stored(auth.accountId);
    return resolveSettings({
      account,
      stored,
      user: {
        language: profile?.language ?? null,
        timezone: profile?.timezone ?? null,
        calendarDisplay: (CALENDARS as readonly string[]).includes(profile?.calendarDisplay ?? '') ? (profile!.calendarDisplay as Calendar) : null,
      },
      canEdit: auth.role === 'admin',
      updatedAt,
    });
  }

  async update(auth: AuthContext, body: unknown): Promise<ResolvedSettings> {
    this.assertAdmin(auth);
    let patch;
    try {
      patch = parseSettingsPatch(body);
    } catch (err) {
      throw toHttp(err);
    }
    this.cache.delete(auth.accountId);
    const before = (await this.stored(auth.accountId)).stored;
    const after = mergeSettings(before, patch);
    await this.save(auth, after);
    const sections = Object.keys(patch) as (keyof StoredSettings)[];
    await this.audit.record(auth, {
      action: 'account.settings_updated',
      targetType: 'account',
      targetId: auth.accountId,
      metadata: {
        sections,
        before: Object.fromEntries(sections.map((s) => [s, before[s]])),
        after: Object.fromEntries(sections.map((s) => [s, after[s]])),
      },
    });
    return this.get(auth);
  }

  /** Stores an uploaded image as the organisation logo (through the files storage driver). */
  async uploadLogo(auth: AuthContext, file: Express.Multer.File): Promise<ResolvedSettings> {
    this.assertAdmin(auth);
    if (!file) throw new BadRequestException('No file received');
    const stored = await this.files.upload(auth, file, {}, { imageOnly: true });
    return this.setLogo(auth, stored.url);
  }

  async removeLogo(auth: AuthContext): Promise<ResolvedSettings> {
    this.assertAdmin(auth);
    return this.setLogo(auth, null);
  }

  /** Per-user overrides (time zone, calendar display); language stays on PATCH /me. */
  async updateUserPrefs(userId: string, body: { timezone?: string | null; calendarDisplay?: string | null }): Promise<void> {
    const parsed = userPrefsSchema.safeParse(body);
    if (!parsed.success) {
      const issue = parsed.error.issues[0];
      throw new BadRequestException({ code: 'invalid_settings', message: `${issue.path.join('.')}: ${issue.message}`, path: issue.path.join('.') });
    }
    const patch: Partial<typeof userProfiles.$inferInsert> = {};
    if (parsed.data.timezone !== undefined) patch.timezone = parsed.data.timezone;
    if (parsed.data.calendarDisplay !== undefined) patch.calendarDisplay = parsed.data.calendarDisplay;
    if (Object.keys(patch).length === 0) return;
    await this.db.update(userProfiles).set({ ...patch, updatedAt: new Date() }).where(eq(userProfiles.userId, userId));
  }

  /**
   * Merges a solution pack's settings fragment (already validated with
   * `parseSettingsPatch`) inside the pack's install transaction, audited in
   * the same transaction. The caller checks the admin role. Call
   * `forget(accountId)` after the commit.
   */
  async applyFragment(auth: AuthContext, patch: SettingsPatch, exec: Executor, packId: string): Promise<void> {
    this.cache.delete(auth.accountId);
    const before = (await this.stored(auth.accountId)).stored;
    const after = mergeSettings(before, patch);
    await this.save(auth, after, exec);
    const sections = Object.keys(patch) as (keyof StoredSettings)[];
    await this.audit.record(
      auth,
      {
        action: 'account.settings_updated',
        targetType: 'account',
        targetId: auth.accountId,
        metadata: {
          sections,
          via: { pack: packId },
          before: Object.fromEntries(sections.map((s) => [s, before[s]])),
          after: Object.fromEntries(sections.map((s) => [s, after[s]])),
        },
      },
      exec,
    );
  }

  /** Drops the cached settings of an account (after a transaction that changed them committed or rolled back). */
  forget(accountId: string): void {
    this.cache.delete(accountId);
  }

  // -------------------------------------------------------------- helpers

  private async setLogo(auth: AuthContext, url: string | null): Promise<ResolvedSettings> {
    this.cache.delete(auth.accountId);
    const before = (await this.stored(auth.accountId)).stored;
    const branding: Partial<Branding> = { ...before.branding };
    if (url) branding.logoUrl = url;
    else delete branding.logoUrl;
    await this.db.transaction(async (tx) => {
      await this.save(auth, { ...before, branding }, tx);
      await tx.update(accounts).set({ logoUrl: url, updatedAt: new Date() }).where(eq(accounts.id, auth.accountId));
    });
    await this.audit.record(auth, {
      action: 'account.settings_updated',
      targetType: 'account',
      targetId: auth.accountId,
      metadata: { sections: ['branding'], before: { logoUrl: before.branding.logoUrl ?? null }, after: { logoUrl: url } },
    });
    return this.get(auth);
  }

  private async save(auth: AuthContext, next: StoredSettings, exec: Executor = this.db): Promise<void> {
    const now = new Date();
    await exec
      .insert(accountSettings)
      .values({ accountId: auth.accountId, ...next, updatedByUserId: auth.userId, updatedAt: now })
      .onConflictDoUpdate({
        target: accountSettings.accountId,
        set: { ...next, updatedByUserId: auth.userId, updatedAt: now },
      });
    this.cache.delete(auth.accountId);
  }

  private assertAdmin(auth: AuthContext): void {
    if (auth.role !== 'admin') {
      throw new ForbiddenException({ code: 'admin_only', message: 'Only account admins can change organisation settings' });
    }
  }
}

function toHttp(err: unknown): Error {
  if (err instanceof SettingsValidationError) {
    return new BadRequestException({ statusCode: 400, code: err.code, message: err.message, path: err.path, ...(err.details ?? {}) });
  }
  return err as Error;
}
