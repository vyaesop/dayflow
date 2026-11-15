/**
 * Organisation settings: read/resolve, admin-only updates with validation and
 * audit, per-user overrides, feature flags (403 feature_disabled), the
 * organisation time zone as the automation default, logo and public branding.
 */
import { describe, expect, it } from 'vitest';
import { addMember, apiUrl, db, expectStatus, request, signup } from './client';
import { boardWithItem, uploadMultipart } from './files-helpers';

// 1×1 transparent PNG.
const PNG = Buffer.from(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
  'base64',
);

describe('organisation settings', () => {
  it('every member reads resolved defaults; only admins change them, audited', async () => {
    const admin = await signup({ fullName: 'Ada Admin' });
    const member = await addMember(admin, 'member');

    const initial = expectStatus(await member.call('GET', '/v1/account/settings'), 200).body;
    expect(initial.canEdit).toBe(false);
    expect(initial.locale).toMatchObject({ timezone: 'UTC', calendar: 'gregorian', currency: 'USD' });
    expect(initial.features.automations).toBe(true);
    expect(initial.branding.displayName).toBeTruthy();

    const denied = await member.call('PATCH', '/v1/account/settings', { locale: { currency: 'ETB' } });
    expect(denied.status).toBe(403);

    const patch = {
      branding: { displayName: 'Planning Commission', primaryColor: '#0a7c3e', loginMessage: 'Sign in with your ministry email' },
      terminology: { en: { board: { singular: 'Project', plural: 'Projects' } } },
      locale: { timezone: 'Africa/Addis_Ababa', calendar: 'both', currency: 'ETB', weekStart: 'sunday' },
    };
    const saved = expectStatus(await admin.call('PATCH', '/v1/account/settings', patch), 200).body;
    expect(saved.canEdit).toBe(true);
    expect(saved.branding).toMatchObject({ displayName: 'Planning Commission', primaryColor: '#0A7C3E' });
    expect(saved.terminology.en.board).toEqual({ singular: 'Project', plural: 'Projects' });

    const seen = expectStatus(await member.call('GET', '/v1/account/settings'), 200).body;
    expect(seen.locale).toMatchObject({ timezone: 'Africa/Addis_Ababa', currency: 'ETB', calendar: 'both' });
    expect(seen.effective.timezone).toBe('Africa/Addis_Ababa');

    const { rows } = await db().query(
      "select actor_user_id, metadata from audit_log where account_id = $1 and action = 'account.settings_updated'",
      [admin.accountId],
    );
    expect(rows).toHaveLength(1);
    expect(rows[0].actor_user_id).toBe(admin.userId);
    expect(rows[0].metadata.sections.sort()).toEqual(['branding', 'locale', 'terminology']);
    expect(rows[0].metadata.after.locale.currency).toBe('ETB');
  });

  it('validates input: time zone, currency, contrast, unknown keys', async () => {
    const admin = await signup();
    const bad = async (body: unknown) => (await admin.call('PATCH', '/v1/account/settings', body)).body;
    expect((await admin.call('PATCH', '/v1/account/settings', { locale: { timezone: 'Mars/Base' } })).status).toBe(400);
    expect(await bad({ locale: { timezone: 'Mars/Base' } })).toMatchObject({ code: 'invalid_settings', path: 'locale.timezone' });
    expect(await bad({ locale: { currency: 'ZZZ' } })).toMatchObject({ path: 'locale.currency' });
    expect(await bad({ branding: { primaryColor: '#FFE600' } })).toMatchObject({ code: 'insufficient_contrast' });
    expect(await bad({ features: { teleport: false } })).toMatchObject({ code: 'invalid_settings' });
    expect(await bad({ terminology: { en: { item: { singular: 'Task {x}' } } } })).toMatchObject({ code: 'invalid_settings' });
  });

  it('resolves user overrides on top of the organisation defaults', async () => {
    const admin = await signup();
    const member = await addMember(admin, 'member');
    expectStatus(await admin.call('PATCH', '/v1/account/settings', { locale: { timezone: 'Africa/Addis_Ababa', calendar: 'ethiopian' } }), 200);

    const me = expectStatus(await member.call('PATCH', '/v1/me', { timezone: 'Europe/Madrid', calendarDisplay: 'both' }), 200).body;
    expect(me.user).toMatchObject({ timezone: 'Europe/Madrid', calendarDisplay: 'both' });
    let s = expectStatus(await member.call('GET', '/v1/account/settings'), 200).body;
    expect(s.user).toMatchObject({ timezone: 'Europe/Madrid', calendarDisplay: 'both' });
    expect(s.effective).toMatchObject({ timezone: 'Europe/Madrid', calendar: 'both' });
    expect(s.locale.timezone).toBe('Africa/Addis_Ababa');

    expect((await member.call('PATCH', '/v1/me', { timezone: 'Nowhere/City' })).status).toBe(400);
    expectStatus(await member.call('PATCH', '/v1/me', { timezone: null, calendarDisplay: null }), 200);
    s = expectStatus(await member.call('GET', '/v1/account/settings'), 200).body;
    expect(s.effective).toMatchObject({ timezone: 'Africa/Addis_Ababa', calendar: 'ethiopian' });
  });

  it('feature flags turn modules off server-side with 403 feature_disabled', async () => {
    const admin = await signup();
    expectStatus(await admin.call('GET', '/v1/automations/recipes'), 200);
    const token = expectStatus(await admin.call('POST', '/v1/api-tokens', { name: 'ci', scopes: ['boards:read'] }), 201).body.token as string;
    expectStatus(await request('GET', '/v1/workspaces', { token }), 200);

    expectStatus(await admin.call('PATCH', '/v1/account/settings', { features: { automations: false, public_api: false, webhooks: false } }), 200);
    const off = await admin.call('GET', '/v1/automations/recipes');
    expect(off.status).toBe(403);
    expect(off.body).toMatchObject({ code: 'feature_disabled', feature: 'automations' });
    expect((await admin.call('GET', '/v1/webhooks')).body).toMatchObject({ code: 'feature_disabled', feature: 'webhooks' });
    const tokenOff = await request('GET', '/v1/workspaces', { token });
    expect(tokenOff.status).toBe(403);
    expect(tokenOff.body).toMatchObject({ code: 'feature_disabled', feature: 'public_api' });
    // Unrelated modules keep working; the flags are visible to the client.
    expectStatus(await admin.call('GET', '/v1/workspaces'), 200);
    expect(expectStatus(await admin.call('GET', '/v1/account/settings'), 200).body.features).toMatchObject({ automations: false, agile: true });

    expectStatus(await admin.call('PATCH', '/v1/account/settings', { features: { automations: true, public_api: true } }), 200);
    expectStatus(await admin.call('GET', '/v1/automations/recipes'), 200);
    expectStatus(await request('GET', '/v1/workspaces', { token }), 200);
  });

  it('automations default to the organisation time zone', async () => {
    const admin = await signup();
    expectStatus(await admin.call('PATCH', '/v1/account/settings', { locale: { timezone: 'Africa/Addis_Ababa' } }), 200);
    const { boardId } = await boardWithItem(admin);
    const rule = expectStatus(
      await admin.call('POST', `/v1/boards/${boardId}/automations`, { trigger: { type: 'item_created' }, actions: [{ type: 'archive_item' }] }),
      201,
    ).body;
    expect(rule.timezone).toBe('Africa/Addis_Ababa');
  });

  it('stores an uploaded logo and exposes login branding publicly by slug', async () => {
    const admin = await signup();
    const member = await addMember(admin, 'member');
    const file = { name: 'logo.png', type: 'image/png', bytes: PNG };
    expect((await uploadMultipart(apiUrl(), member.accessToken, '/v1/account/settings/logo', file)).status).toBe(403);
    const res = expectStatus(await uploadMultipart(apiUrl(), admin.accessToken, '/v1/account/settings/logo', file), 201).body;
    expect(res.branding.logoUrl).toMatch(/^\/v1\/files\/[0-9a-f-]{36}\/content$/);
    expectStatus(await request('GET', res.branding.logoUrl), 200);

    expectStatus(await admin.call('PATCH', '/v1/account/settings', { branding: { loginMessage: 'Welcome back' } }), 200);
    const pub = expectStatus(await request('GET', `/v1/public/accounts/${res.account.slug}/branding`), 200).body;
    expect(pub).toMatchObject({ logoUrl: res.branding.logoUrl, loginMessage: 'Welcome back' });
    expect(Object.keys(pub).sort()).toEqual(['accentColor', 'displayName', 'loginMessage', 'logoUrl', 'primaryColor']);
    expect((await request('GET', '/v1/public/accounts/no-such-org-slug/branding')).status).toBe(404);

    const removed = expectStatus(await admin.call('DELETE', '/v1/account/settings/logo'), 200).body;
    expect(removed.branding.logoUrl).toBeNull();
  });
});
