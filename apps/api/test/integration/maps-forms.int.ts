import { randomUUID } from 'node:crypto';
import { Pool } from 'pg';
import { afterAll, beforeAll, describe, expect, inject, it } from 'vitest';
import { issueTimingToken } from '../../src/modules/forms/forms.logic';
import { apiUrl, db, eventually, expectStatus, request, signup, type Session } from './client';

/** The integration API's JWT_SECRET (global-setup.ts): lets tests mint an "older" page timing token. */
const TIMING_SECRET = 'form-timing:integration-test-secret-0123456789abcdef';
const pageToken = (formId: string, ageMs = 10_000) => issueTimingToken(TIMING_SECRET, formId, Date.now() - ageMs);

async function setupBoard(owner: Session) {
  const workspaces = expectStatus(await owner.call('GET', '/v1/workspaces'), 200);
  const board = expectStatus(
    await owner.call('POST', '/v1/boards', { workspaceId: workspaces.body[0].id, name: `Plan ${randomUUID().slice(0, 6)}`, template: 'blank' }),
    201,
  ).body;
  const boardId: string = board.id;
  const col = async (type: string, title: string) => expectStatus(await owner.call('POST', `/v1/boards/${boardId}/columns`, { type, title }), 201).body.id as string;
  const geo = await col('geo', 'Parcel');
  const email = await col('email', 'Email');
  const notes = await col('text', 'Notes');
  const budget = await col('number', 'Budget');
  const full = expectStatus(await owner.call('GET', `/v1/boards/${boardId}`), 200).body;
  const status = full.columns.find((c: any) => c.type === 'status' && c.scope === 'items');
  return { boardId, groups: full.groups.map((g: any) => g.id as string) as string[], geo, email, notes, budget, status: status.id as string, labels: status.settings.labels };
}

async function createItem(s: Session, boardId: string, groupId: string, name: string, values?: Record<string, unknown>): Promise<string> {
  return expectStatus(await s.call('POST', `/v1/boards/${boardId}/items`, { groupId, name, values }), 201).body.id;
}

const point = (lng: number, lat: number) => ({ geometry: { type: 'Point', coordinates: [lng, lat] } });
const parcel = (lng: number, lat: number) => ({
  geometry: { type: 'Polygon', coordinates: [[[lng, lat], [lng + 0.01, lat], [lng + 0.01, lat + 0.01], [lng, lat + 0.01], [lng, lat]]] },
  label: 'Plot',
});

/** Posts an HTML form (urlencoded) to /f/<token>. */
async function postPage(token: string, fields: Record<string, string | string[]>, headers: Record<string, string> = {}) {
  const body = new URLSearchParams();
  for (const [k, v] of Object.entries(fields)) for (const one of Array.isArray(v) ? v : [v]) body.append(k, one);
  const res = await fetch(`${apiUrl()}/f/${token}`, { method: 'POST', headers: { 'content-type': 'application/x-www-form-urlencoded', ...headers }, body });
  return { status: res.status, text: await res.text(), headers: res.headers };
}

async function itemsOf(boardId: string): Promise<Array<{ id: string; name: string }>> {
  const { rows } = await db().query(`select id, name from items where board_id = $1 and parent_item_id is null order by created_at`, [boardId]);
  return rows;
}

async function cellOf(itemId: string, columnId: string): Promise<any> {
  const { rows } = await db().query('select value from column_values where item_id = $1 and column_id = $2', [itemId, columnId]);
  return rows[0]?.value ?? null;
}

async function createForm(owner: Session, b: Awaited<ReturnType<typeof setupBoard>>, patch: Record<string, unknown> = {}) {
  const view = expectStatus(await owner.call('POST', `/v1/boards/${b.boardId}/views`, { type: 'form', name: 'Consultation' }), 201).body;
  const form = expectStatus(
    await owner.call('PATCH', `/v1/views/${view.id}/form`, {
      title: 'Master plan consultation',
      description: 'Tell us what you think.',
      questions: [
        { field: 'name', label: 'Your name', required: true },
        { field: b.email, required: true },
        { field: b.status, label: 'Topic' },
        { field: b.geo, label: 'Location', help: 'Where?' },
        { field: b.notes, label: 'Comments' },
      ],
      ...patch,
    }),
    200,
  ).body;
  return { view, form };
}

afterAll(async () => {
  await db().end();
});

describe('geography column', () => {
  let alice: Session;
  let b: Awaited<ReturnType<typeof setupBoard>>;
  const ids: Record<string, string> = {};

  beforeAll(async () => {
    alice = await signup({ fullName: 'Planner' });
    b = await setupBoard(alice);
    ids.addis = await createItem(alice, b.boardId, b.groups[0], 'Bole parcel', { [b.geo]: parcel(38.79, 8.99), [b.budget]: { number: 1200 } });
    ids.piazza = await createItem(alice, b.boardId, b.groups[0], 'Piazza', { [b.geo]: point(38.75, 9.035) });
    ids.madrid = await createItem(alice, b.boardId, b.groups[0], 'Madrid', { [b.geo]: point(-3.7, 40.4) });
    ids.none = await createItem(alice, b.boardId, b.groups[0], 'No place');
  });

  it('validates writes and stores the bbox', async () => {
    expect(await cellOf(ids.addis, b.geo)).toMatchObject({ label: 'Plot', bbox: [38.79, 8.99, 38.8, 9] });
    const bad = await alice.call('PUT', `/v1/items/${ids.none}/columns/${b.geo}`, { value: { geometry: { type: 'Polygon', coordinates: [[[0, 0], [1, 0], [1, 1], [0, 1]]] } } });
    expect(bad.status).toBe(400);
    expect(JSON.stringify(bad.body)).toMatch(/closed/);
    expect((await alice.call('PUT', `/v1/items/${ids.none}/columns/${b.geo}`, { value: point(200, 0) })).status).toBe(400);
  });

  it('filters by emptiness and bounding box in SQL', async () => {
    const query = async (rule: Record<string, unknown>) => {
      const res = expectStatus(
        await alice.call('POST', `/v1/boards/${b.boardId}/items/query`, { filters: { conjunction: 'and', rules: [{ id: 'r', field: b.geo, ...rule }] }, limit: 100 }),
        200,
      );
      expect(res.body.evaluation).toBe('sql');
      return res.body.items.map((i: { id: string }) => i.id).sort();
    };
    expect(await query({ operator: 'is_empty' })).toEqual([ids.none]);
    expect(await query({ operator: 'within_bbox', value: [33, 3, 48, 15] })).toEqual([ids.addis, ids.piazza].sort());
    expect(await query({ operator: 'within_bbox', value: [38.7, 9.0, 38.8, 9.1] })).toEqual([ids.piazza]);
    const invalid = await alice.call('POST', `/v1/boards/${b.boardId}/items/query`, {
      filters: { conjunction: 'and', rules: [{ id: 'r', field: b.geo, operator: 'within_bbox', value: [10, 0, 0, 10] }] },
    });
    expect(invalid.status).toBe(400);
    // Not sortable: a sort on it keeps board order.
    const sorted = expectStatus(await alice.call('POST', `/v1/boards/${b.boardId}/items/query`, { sort: [{ field: b.geo, direction: 'desc' }], limit: 100 }), 200);
    expect(sorted.body.items.map((i: { id: string }) => i.id)).toEqual([ids.addis, ids.piazza, ids.madrid, ids.none]);
  });

  it('exports CSV as WKT and saves map view config', async () => {
    const csv = expectStatus(await alice.call('GET', `/v1/boards/${b.boardId}/export.csv`), 200).body as string;
    expect(csv).toContain('POINT (38.75 9.035)');
    expect(csv).toContain('POLYGON ((38.79 8.99, 38.8 8.99');
    const view = expectStatus(
      await alice.call('POST', `/v1/boards/${b.boardId}/views`, { type: 'map', name: 'Map', config: { geoColumnIds: [b.geo], colorColumnId: b.status } }),
      201,
    ).body;
    expect(view.config).toMatchObject({ geoColumnIds: [b.geo], colorColumnId: b.status });
    expect((await alice.call('POST', `/v1/boards/${b.boardId}/views`, { type: 'map', name: 'Bad', config: { colorColumnId: b.notes } })).status).toBe(400);
  });

  it('round-trips a board through GeoJSON export and import', async () => {
    expectStatus(await alice.call('PUT', `/v1/items/${ids.addis}/columns/${b.status}`, { value: { labelId: b.labels[0].id } }), 200);
    const exported = await fetch(`${apiUrl()}/v1/boards/${b.boardId}/geojson`, { headers: { authorization: `Bearer ${alice.accessToken}` } });
    expect(exported.status).toBe(200);
    expect(exported.headers.get('content-type')).toContain('application/geo+json');
    const fc = await exported.json();
    expect(fc.type).toBe('FeatureCollection');
    expect(fc.features).toHaveLength(3);
    const bole = fc.features.find((f: any) => f.id === ids.addis);
    expect(bole).toMatchObject({ geometry: parcel(38.79, 8.99).geometry, properties: { name: 'Bole parcel', label: 'Plot', Budget: expect.stringContaining('1') } });

    const target = await setupBoard(alice);
    const imported = expectStatus(await alice.call('POST', `/v1/boards/${target.boardId}/geojson`, { featureCollection: fc }), 201).body;
    expect(imported).toMatchObject({ created: 3, errors: [] });
    const items = await itemsOf(target.boardId);
    expect(items.map((i) => i.name).sort()).toEqual(['Bole parcel', 'Madrid', 'Piazza']);
    const newBole = items.find((i) => i.name === 'Bole parcel')!;
    expect(await cellOf(newBole.id, target.geo)).toMatchObject({ geometry: parcel(38.79, 8.99).geometry, label: 'Plot' });
    expect(await cellOf(newBole.id, target.budget)).toEqual({ number: 1200 });
    expect(await cellOf(newBole.id, target.status)).toEqual({ labelId: target.labels[0].id });

    // Re-export of the copy equals the original (ids aside).
    const again = expectStatus(await alice.call('GET', `/v1/boards/${target.boardId}/geojson`), 200).body;
    const strip = (c: any) => c.features.map((f: any) => ({ geometry: f.geometry, properties: f.properties })).sort((x: any, y: any) => x.properties.name.localeCompare(y.properties.name));
    expect(strip(again)).toEqual(strip(fc));

    const broken = expectStatus(
      await alice.call('POST', `/v1/boards/${target.boardId}/geojson`, {
        type: 'FeatureCollection',
        features: [{ type: 'Feature', geometry: { type: 'Point', coordinates: [500, 0] }, properties: { name: 'x' } }],
      }),
      201,
    ).body;
    expect(broken.created).toBe(0);
    expect(broken.errors[0].message).toMatch(/longitude/);
  });

  it('imports files over the default 100kb body limit', async () => {
    const target = await setupBoard(alice);
    const ring = Array.from({ length: 6000 }, (_, i) => [38 + Math.cos((i / 6000) * 2 * Math.PI) / 10, 9 + Math.sin((i / 6000) * 2 * Math.PI) / 10]);
    const feature = { type: 'Feature', geometry: { type: 'LineString', coordinates: ring }, properties: { name: 'Long road' } };
    expect(JSON.stringify(feature).length).toBeGreaterThan(150_000);
    const res = await alice.call('POST', `/v1/boards/${target.boardId}/geojson`, { featureCollection: { type: 'FeatureCollection', features: [feature] } });
    expect(res.status).toBe(201);
  });

  it('is switched off by the maps feature flag', async () => {
    expectStatus(await alice.call('PATCH', '/v1/account/settings', { features: { maps: false }, maps: { tileUrl: '/tiles/{z}/{x}/{y}.png' } }), 200);
    const settings = expectStatus(await alice.call('GET', '/v1/account/settings'), 200).body;
    expect(settings.maps).toMatchObject({ tileUrl: '/tiles/{z}/{x}/{y}.png', tileAttribution: '© OpenStreetMap contributors' });
    const denied = await alice.call('GET', `/v1/boards/${b.boardId}/geojson`);
    expect(denied.status).toBe(403);
    expect(denied.body.code).toBe('feature_disabled');
    expect((await alice.call('POST', `/v1/boards/${b.boardId}/views`, { type: 'map', name: 'Map 2' })).status).toBe(403);
    expectStatus(await alice.call('PATCH', '/v1/account/settings', { features: { maps: null } }), 200);
  });
});

describe('public forms', () => {
  let alice: Session;
  let b: Awaited<ReturnType<typeof setupBoard>>;
  let form: any;

  beforeAll(async () => {
    alice = await signup({ fullName: 'Commission Admin' });
    b = await setupBoard(alice);
    ({ form } = await createForm(alice, b));
  });

  it('builds a form with an unguessable share link', async () => {
    expect(form.token).toMatch(/^[A-Za-z0-9_-]{43}$/);
    expect(form.url).toBe(`${apiUrl()}/f/${form.token}`);
    expect(form.questions.map((q: any) => q.field)).toEqual(['name', b.email, b.status, b.geo, b.notes]);
    expect(form.questionableColumnIds).toEqual(expect.arrayContaining([b.geo, b.email, b.status, b.notes, b.budget]));
    expect(form).toMatchObject({ isOpen: true, acceptingSubmissions: true, submissionCount: 0, requireSignIn: false, allowFiles: false });
    const bad = await alice.call('PATCH', `/v1/views/${form.viewId}/form`, { questions: [{ field: randomUUID() }] });
    expect(bad.status).toBe(400);
    expect(bad.body.code).toBe('invalid_form');
  });

  it('serves a script-free HTML page in the visitor\'s language', async () => {
    const page = await fetch(`${apiUrl()}/f/${form.token}`, { headers: { 'accept-language': 'es-ES,es;q=0.9' } });
    expect(page.status).toBe(200);
    const html = await page.text();
    expect(html).toContain('Master plan consultation');
    expect(html).toContain('lang="es"');
    expect(html).toContain('Enviar');
    expect(html).toContain('name="website"');
    expect(html).not.toMatch(/<script/i);
    expect(html).not.toMatch(/https?:\/\/(?!127\.0\.0\.1)/); // no third-party assets
    const definition = expectStatus(await request('GET', `/v1/public/forms/${form.token}`), 200).body;
    expect(definition.questions.find((q: any) => q.field === b.status).options.length).toBeGreaterThan(0);
  });

  it('creates an item through the normal write path, which fires automations', async () => {
    const rule = expectStatus(
      await alice.call('POST', `/v1/boards/${b.boardId}/automations`, {
        trigger: { type: 'item_created' },
        actions: [{ type: 'set_column', columnId: b.budget, value: { number: 7 } }],
      }),
      201,
    ).body;
    const res = await postPage(form.token, {
      _t: pageToken(form.id),
      website: '',
      name: 'Abebe Kebede',
      [b.email]: 'abebe@example.org',
      [b.status]: b.labels[0].id,
      [`${b.geo}__lat`]: '9.03',
      [`${b.geo}__lng`]: '38.74',
      [b.notes]: 'More green space, please',
    });
    expect(res.status, res.text).toBe(201);
    expect(res.text).toContain('Thank you');

    const [item] = await itemsOf(b.boardId);
    expect(item.name).toBe('Abebe Kebede');
    expect(await cellOf(item.id, b.email)).toEqual({ email: 'abebe@example.org' });
    expect(await cellOf(item.id, b.geo)).toMatchObject({ geometry: { type: 'Point', coordinates: [38.74, 9.03] } });
    const { rows: events } = await db().query(`select payload, actor_user_id from domain_events where item_id = $1 and type = 'item.created'`, [item.id]);
    expect(events[0]).toMatchObject({ actor_user_id: null, payload: { via: { formId: form.id } } });
    const { rows: activity } = await db().query(`select payload from activity_log where item_id = $1 and event = 'item_created'`, [item.id]);
    expect(activity[0].payload.via).toEqual({ formId: form.id });
    const { rows: audit } = await db().query(`select actor_type, metadata from audit_log where action = 'form.submitted' and target_id = $1`, [item.id]);
    expect(audit[0]).toMatchObject({ actor_type: 'system', metadata: { formId: form.id } });

    await eventually(async () => (await cellOf(item.id, b.budget))?.number === 7, 15_000);
    const runs = expectStatus(await alice.call('GET', `/v1/automations/${rule.id}/runs`), 200).body;
    expect(runs.length).toBeGreaterThan(0);
    const after = expectStatus(await alice.call('GET', `/v1/views/${form.viewId}/form`), 200).body;
    expect(after.submissionCount).toBe(1);
  });

  it('re-renders with errors, drops honeypot spam and refuses too-fast posts', async () => {
    const before = (await itemsOf(b.boardId)).length;
    const invalid = await postPage(form.token, { _t: pageToken(form.id), name: '', [b.email]: 'nope' });
    expect(invalid.status).toBe(400);
    expect(invalid.text).toContain('This question is required.');
    expect(invalid.text).toContain('value="nope"');

    const spam = await postPage(form.token, { _t: pageToken(form.id), website: 'http://buy.example', name: 'Bot', [b.email]: 'bot@example.org' });
    expect(spam.status).toBe(201);
    const fast = await postPage(form.token, { _t: pageToken(form.id, 100), name: 'Speedy', [b.email]: 'fast@example.org' });
    expect(fast.status).toBe(400);
    const forged = await postPage(form.token, { _t: `${Date.now() - 60_000}.${'x'.repeat(32)}`, name: 'Forger', [b.email]: 'f@example.org' });
    expect(forged.status).toBe(400);
    expect((await itemsOf(b.boardId)).length).toBe(before);
  });

  it('accepts JSON submissions and rate-limits per IP', async () => {
    const other = await setupBoard(alice);
    const { form: f } = await createForm(alice, other);
    const ok = await request('POST', `/v1/public/forms/${f.token}/submissions`, {
      body: { _t: pageToken(f.id), answers: { name: 'Json Person', [other.email]: 'json@example.org', [other.geo]: parcel(38.7, 9) } },
    });
    expect(ok.status, JSON.stringify(ok.body)).toBe(201);
    // IP bucket: 10 requests of burst; invalid submissions are charged too.
    const statuses: number[] = [];
    for (let i = 0; i < 10; i++) statuses.push((await postPage(f.token, { _t: pageToken(f.id), name: '' })).status);
    expect(statuses.slice(0, 9).every((s) => s === 400)).toBe(true);
    expect(statuses[9]).toBe(429);
    const limited = await postPage(f.token, { _t: pageToken(f.id), name: 'Late', [other.email]: 'late@example.org' });
    expect(limited.status).toBe(429);
    expect(Number(limited.headers.get('retry-after'))).toBeGreaterThan(0);
  });

  it('closes, rotates and requires sign-in', async () => {
    const other = await setupBoard(alice);
    const { form: f } = await createForm(alice, other);
    expectStatus(await alice.call('PATCH', `/v1/views/${f.viewId}/form`, { isOpen: false }), 200);
    const closed = await postPage(f.token, { _t: pageToken(f.id), name: 'Too late', [other.email]: 'x@example.org' });
    expect(closed.status).toBe(403);
    expect(closed.text).toContain('This form is closed');
    expect((await fetch(`${apiUrl()}/f/${f.token}`)).status).toBe(403);

    const past = new Date(Date.now() - 60_000).toISOString();
    const reopened = expectStatus(await alice.call('PATCH', `/v1/views/${f.viewId}/form`, { isOpen: true, closesAt: past }), 200).body;
    expect(reopened.acceptingSubmissions).toBe(false);
    expectStatus(await alice.call('PATCH', `/v1/views/${f.viewId}/form`, { closesAt: null }), 200);

    const rotated = expectStatus(await alice.call('POST', `/v1/views/${f.viewId}/form/rotate-token`), 201).body;
    expect(rotated.token).not.toBe(f.token);
    expect((await fetch(`${apiUrl()}/f/${f.token}`)).status).toBe(404);
    expect((await fetch(`${apiUrl()}/f/${rotated.token}`)).status).toBe(200);

    expectStatus(await alice.call('PATCH', `/v1/views/${f.viewId}/form`, { requireSignIn: true }), 200);
    expect((await fetch(`${apiUrl()}/f/${rotated.token}`)).status).toBe(403);
    const anonymous = await request('POST', `/v1/public/forms/${rotated.token}/submissions`, { body: { _t: pageToken(f.id), answers: { name: 'Anon', [other.email]: 'a@example.org' } } });
    expect(anonymous.status).toBe(403);
    const member = await alice.call('POST', `/v1/forms/${rotated.token}/submissions`, { _t: pageToken(f.id), answers: { name: 'Staff', [other.email]: 'staff@example.org' } });
    expect(member.status, JSON.stringify(member.body)).toBe(201);
    const { rows } = await db().query(`select created_by_user_id from items where board_id = $1`, [other.boardId]);
    expect(rows).toEqual([{ created_by_user_id: alice.userId }]);
    const outsider = await signup();
    expect((await outsider.call('POST', `/v1/forms/${rotated.token}/submissions`, { _t: pageToken(f.id), answers: { name: 'X' } })).status).toBe(404);
  });

  it('keeps forms tenant-isolated (API and row-level security)', async () => {
    const mallory = await signup();
    expect((await mallory.call('GET', `/v1/views/${form.viewId}/form`)).status).toBe(404);
    expect((await mallory.call('PATCH', `/v1/views/${form.viewId}/form`, { isOpen: false })).status).toBe(404);
    expect((await mallory.call('POST', `/v1/views/${form.viewId}/form/rotate-token`)).status).toBe(404);

    const app = new Pool({ connectionString: inject('appDatabaseUrl'), max: 1 });
    try {
      const client = await app.connect();
      try {
        await client.query('begin');
        await client.query(`select set_config('app.account_id', $1, true), set_config('app.rls_bypass', 'off', true)`, [mallory.accountId]);
        expect((await client.query('select id from board_forms')).rows).toEqual([]);
        expect((await client.query('update board_forms set is_open = false where id = $1', [form.id])).rowCount).toBe(0);
      } finally {
        await client.query('rollback');
        client.release();
      }
    } finally {
      await app.end();
    }
  });

  it('is switched off by the forms feature flag', async () => {
    expectStatus(await alice.call('PATCH', '/v1/account/settings', { features: { forms: false } }), 200);
    expect((await fetch(`${apiUrl()}/f/${form.token}`)).status).toBe(404);
    const denied = await alice.call('GET', `/v1/views/${form.viewId}/form`);
    expect(denied.body.code).toBe('feature_disabled');
    expectStatus(await alice.call('PATCH', '/v1/account/settings', { features: { forms: null } }), 200);
  });
});
