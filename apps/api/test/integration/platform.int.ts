import ExcelJS from 'exceljs';
import { readFileSync } from 'node:fs';
import { createServer, type IncomingMessage, type Server } from 'node:http';
import { join } from 'node:path';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { verifySignature } from '../../src/modules/platform/webhooks/signature';
import { addMember, apiUrl, db, eventually, expectStatus, request, signup, type Session } from './client';

const fixtures = join(__dirname, '..', 'fixtures', 'platform');

afterAll(async () => {
  await db().end();
});

async function createToken(session: Session, body: Record<string, unknown>): Promise<string> {
  const res = expectStatus(await session.call('POST', '/v1/api-tokens', { name: 'test', ...body }), 201);
  return res.body.token as string;
}

async function upload(session: Session, fileName: string, bytes: Buffer | string, source?: string) {
  const form = new FormData();
  form.append('file', new Blob([typeof bytes === 'string' ? bytes : new Uint8Array(bytes)]), fileName);
  if (source) form.append('source', source);
  const res = await fetch(`${apiUrl()}/v1/imports`, { method: 'POST', headers: { authorization: `Bearer ${session.accessToken}` }, body: form });
  const body: any = await res.json();
  if (res.status !== 201) throw new Error(`upload ${res.status}: ${JSON.stringify(body)}`);
  return body;
}

async function runImport(session: Session, imported: any, target: Record<string, unknown>) {
  const mapping = { ...imported.preview.suggestedMapping, target };
  expectStatus(await session.call('POST', `/v1/imports/${imported.id}/start`, mapping), 201);
  return eventually(async () => {
    const res = expectStatus(await session.call('GET', `/v1/imports/${imported.id}`), 200);
    if (res.body.status === 'failed') throw new Error(`import failed: ${res.body.failureReason}`);
    return res.body.status === 'completed' ? res.body : null;
  }, 30_000);
}

function columnByTitle(board: any, title: string, scope = 'items') {
  return board.columns.find((c: any) => c.title === title && c.scope === scope);
}

function labelOf(column: any, value: any): string | undefined {
  return column.settings.labels.find((l: any) => l.id === value?.labelId)?.label;
}

describe('API tokens', () => {
  it('authenticates with scopes, denies session-only endpoints, and stops when revoked', async () => {
    const alice = await signup();
    const created = expectStatus(await alice.call('POST', '/v1/api-tokens', { name: 'reader', scopes: ['boards:read'] }), 201);
    const token: string = created.body.token;
    expect(token).toMatch(/^dfp_/);
    expect(created.body.display).toBe(`dfp_…${token.slice(-4)}`);

    const workspaces = await request('GET', '/v1/workspaces', { token });
    expectStatus(workspaces, 200);
    expect(workspaces.headers.get('ratelimit-limit')).toBeTruthy();
    expect(workspaces.headers.get('ratelimit-remaining')).toBeTruthy();

    const write = await request('POST', '/v1/boards', { token, body: { name: 'Nope' } });
    expect(write.status).toBe(403);
    expect(write.body.code).toBe('insufficient_scope');
    for (const path of ['/v1/api-tokens', '/v1/notifications']) {
      const denied = await request('GET', path, { token });
      expect(denied.status).toBe(403);
      expect(denied.body.code).toBe('token_not_allowed');
    }
    expect((await request('POST', '/v1/api-tokens', { token, body: { name: 'x', scopes: ['admin'] } })).status).toBe(403);

    const list = expectStatus(await alice.call('GET', '/v1/api-tokens'), 200);
    expect(list.body[0]).toMatchObject({ id: created.body.id, lastUsedAt: expect.any(String), status: 'active' });
    expect(JSON.stringify(list.body)).not.toContain(token);

    expectStatus(await alice.call('DELETE', `/v1/api-tokens/${created.body.id}`), 200);
    expect((await request('GET', '/v1/workspaces', { token })).status).toBe(401);
    expect((await request('GET', '/v1/workspaces', { token: token.slice(0, -1) + 'x' })).status).toBe(401);
  });

  it('stops working when the member is deactivated; admin scope needs an account token', async () => {
    const admin = await signup();
    const member = await addMember(admin, 'member');
    const token = await createToken(member, { scopes: ['boards:read', 'account:read'] });
    expectStatus(await request('GET', '/v1/me', { token }), 200);
    expect((await member.call('POST', '/v1/api-tokens', { name: 'x', scopes: ['admin'] })).status).toBe(400);
    expect((await member.call('POST', '/v1/api-tokens', { name: 'x', kind: 'account', scopes: ['admin'] })).status).toBe(403);

    expectStatus(await admin.call('POST', `/v1/members/${member.userId}/deactivate`), 201);
    expect((await request('GET', '/v1/workspaces', { token })).status).toBe(401);

    const adminToken = await createToken(admin, { kind: 'account', scopes: ['admin'] });
    expect(adminToken).toMatch(/^dfa_/);
    expectStatus(await request('GET', '/v1/members', { token: adminToken }), 200);
  });

  it('rate limits per token with RateLimit-* and Retry-After headers', async () => {
    const alice = await signup();
    const token = await createToken(alice, { scopes: ['boards:read'], rateLimitPerMinute: 1, rateLimitBurst: 2 });
    const first = expectStatus(await request('GET', '/v1/workspaces', { token }), 200);
    expect(first.headers.get('ratelimit-limit')).toBe('2');
    expect(first.headers.get('ratelimit-remaining')).toBe('1');
    expect(first.headers.get('ratelimit-policy')).toBe('1;w=60;burst=2');
    expectStatus(await request('GET', '/v1/workspaces', { token }), 200);
    const limited = await request('GET', '/v1/workspaces', { token });
    expect(limited.status).toBe(429);
    expect(limited.body.code).toBe('rate_limited');
    expect(Number(limited.headers.get('retry-after'))).toBeGreaterThan(0);
    expect(limited.headers.get('ratelimit-remaining')).toBe('0');
  });

  it('serves the public OpenAPI document and deprecation headers', async () => {
    const doc = expectStatus(await request('GET', '/v1/openapi.json'), 200).body;
    expect(doc.info.title).toBe('Dayflow Public API');
    expect(doc.paths['/v1/boards/{id}'].get['x-required-scope']).toBe('boards:read');
    expect(doc.paths['/v1/webhooks']).toBeTruthy();
    expect(doc.paths['/v1/auth/otp/request']).toBeUndefined();
    expect(doc.paths['/v1/api-tokens']).toBeUndefined();
    expect(doc.paths['/v1/updates/{id}/like'].post.deprecated).toBe(true);
    // Areas opened to tokens later: automations, agile, teams, links, approvals, file versions.
    expect(doc.paths['/v1/boards/{boardId}/automations'].get['x-required-scope']).toBe('automations:read');
    expect(doc.paths['/v1/boards/{boardId}/automations'].post['x-required-scope']).toBe('automations:write');
    expect(doc.paths['/v1/boards/{id}/sprints'].post['x-required-scope']).toBe('boards:write');
    expect(doc.paths['/v1/teams'].get['x-required-scope']).toBe('account:read');
    expect(doc.paths['/v1/teams'].post['x-required-scope']).toBe('teams:write');
    expect(doc.paths['/v1/items/{id}/links'].post['x-required-scope']).toBe('boards:write');
    expect(doc.paths['/v1/boards/{id}/formulas/validate'].post['x-required-scope']).toBe('boards:read');
    expect(doc.paths['/v1/items/{itemId}/approvals/{columnId}/approve'].post['x-required-scope']).toBe('boards:write');
    expect(doc.paths['/v1/files/{id}/versions'].get['x-required-scope']).toBe('boards:read');
  });

  it('opens automations, agile, teams and item links to tokens with the right scopes', async () => {
    const admin = await signup();
    const scopes = expectStatus(await admin.call('GET', '/v1/api-tokens/scopes'), 200).body.map((s: { scope: string }) => s.scope);
    expect(scopes).toEqual(expect.arrayContaining(['automations:read', 'automations:write', 'teams:write']));

    const workspaces = expectStatus(await admin.call('GET', '/v1/workspaces'), 200).body;
    const board = expectStatus(await admin.call('POST', '/v1/boards', { workspaceId: workspaces[0].id, name: 'Token areas', template: 'blank' }), 201).body;
    const full = expectStatus(await admin.call('GET', `/v1/boards/${board.id}`), 200).body;
    const item = async (name: string) =>
      expectStatus(await admin.call('POST', `/v1/boards/${board.id}/items`, { groupId: full.groups[0].id, name }), 201).body.id as string;
    const [a, b] = [await item('A'), await item('B')];
    const rule = { trigger: { type: 'item_created' }, actions: [{ type: 'archive_item' }] };

    const reader = await createToken(admin, { scopes: ['boards:read', 'account:read'] });
    // Agile and links: boards:read reads, boards:write is needed to write.
    expectStatus(await request('GET', `/v1/boards/${board.id}/agile`, { token: reader }), 200);
    expectStatus(await request('GET', `/v1/boards/${board.id}/sprints`, { token: reader }), 200);
    expectStatus(await request('GET', `/v1/items/${a}/links`, { token: reader }), 200);
    const linkDenied = await request('POST', `/v1/items/${a}/links`, { token: reader, body: { type: 'blocks', itemId: b } });
    expect(linkDenied.status).toBe(403);
    expect(linkDenied.body).toMatchObject({ code: 'insufficient_scope', requiredScope: 'boards:write' });
    // Automations need their own scope; boards:read is not enough.
    const autoDenied = await request('GET', `/v1/boards/${board.id}/automations`, { token: reader });
    expect(autoDenied.body).toMatchObject({ code: 'insufficient_scope', requiredScope: 'automations:read' });
    // Teams: account:read lists, teams:write manages.
    expectStatus(await request('GET', '/v1/teams', { token: reader }), 200);
    const teamDenied = await request('POST', '/v1/teams', { token: reader, body: { name: 'Nope' } });
    expect(teamDenied.body).toMatchObject({ code: 'insufficient_scope', requiredScope: 'teams:write' });

    const writer = await createToken(admin, { scopes: ['boards:write', 'automations:write', 'teams:write'] });
    expectStatus(await request('POST', `/v1/items/${a}/links`, { token: writer, body: { type: 'blocks', itemId: b } }), 201);
    expectStatus(await request('POST', `/v1/boards/${board.id}/releases`, { token: writer, body: { name: 'v1.0' } }), 201);
    const created = expectStatus(await request('POST', `/v1/boards/${board.id}/automations`, { token: writer, body: rule }), 201).body;
    expectStatus(await request('GET', `/v1/automations/${created.id}`, { token: writer }), 200);
    const team = expectStatus(await request('POST', '/v1/teams', { token: writer, body: { name: 'Token team' } }), 201).body;
    expect((await request('DELETE', `/v1/teams/${team.id}`, { token: writer })).status).toBeLessThan(300);

    // Scopes still never exceed the user's rights: a member's teams:write token cannot create teams.
    const member = await addMember(admin, 'member');
    const memberToken = await createToken(member, { scopes: ['teams:write'] });
    expect((await request('POST', '/v1/teams', { token: memberToken, body: { name: 'Member team' } })).status).toBe(403);
  });
});

// ------------------------------------------------------------------ webhooks

interface Received {
  path: string;
  headers: IncomingMessage['headers'];
  body: string;
}

describe('webhooks', () => {
  let server: Server;
  let base = '';
  const received: Received[] = [];
  let failNextOnRetry = 0;

  beforeAll(async () => {
    server = createServer((req, res) => {
      let body = '';
      req.on('data', (c) => (body += c));
      req.on('end', () => {
        received.push({ path: req.url ?? '', headers: req.headers, body });
        const parsed = JSON.parse(body || '{}');
        if (parsed.challenge) {
          res.writeHead(200, { 'content-type': 'application/json' }).end(JSON.stringify({ challenge: parsed.challenge }));
          return;
        }
        if (req.url === '/always-fail') return void res.writeHead(500).end('boom');
        if (req.url === '/flaky' && failNextOnRetry > 0) {
          failNextOnRetry -= 1;
          return void res.writeHead(500).end('try again');
        }
        res.writeHead(200).end('ok');
      });
    });
    await new Promise<void>((ok) => server.listen(0, '127.0.0.1', () => ok()));
    base = `http://127.0.0.1:${(server.address() as { port: number }).port}`;
  });

  afterAll(() => new Promise<void>((ok) => server.close(() => ok())));

  async function boardFor(session: Session) {
    const workspaces = expectStatus(await session.call('GET', '/v1/workspaces'), 200);
    const board = expectStatus(await session.call('POST', '/v1/boards', { workspaceId: workspaces.body[0].id, name: 'Hooks', template: 'blank' }), 201);
    const full = expectStatus(await session.call('GET', `/v1/boards/${board.body.id}`), 200).body;
    return { boardId: board.body.id as string, groupId: full.groups[0].id as string, status: full.columns.find((c: any) => c.type === 'status') };
  }

  it('verifies the URL, delivers signed events, retries on 500 and supports test + redelivery', async () => {
    const alice = await signup();
    const { boardId, groupId, status } = await boardFor(alice);
    const token = await createToken(alice, { scopes: ['webhooks:write', 'boards:write'] });

    const bad = await request('POST', '/v1/webhooks', { token, body: { url: 'http://127.0.0.1:1/flaky', events: ['*'], boardId } });
    expect(bad.status).toBe(400);

    const hook = expectStatus(
      await request('POST', '/v1/webhooks', { token, body: { url: `${base}/flaky`, events: ['item.created', 'status.changed'], boardId } }),
      201,
    ).body;
    expect(hook.secret).toMatch(/^whsec_/);
    const challenge = received.find((r) => r.path === '/flaky' && r.body.includes('challenge'))!;
    expect(verifySignature(hook.secret, String(challenge.headers['dayflow-signature']), challenge.body)).toEqual({ ok: true });

    failNextOnRetry = 1; // first delivery attempt answers 500
    const item = expectStatus(await alice.call('POST', `/v1/boards/${boardId}/items`, { groupId, name: 'Hooked' }), 201).body;
    const delivery = await eventually(async () => {
      const log = expectStatus(await request('GET', `/v1/webhooks/${hook.id}/deliveries`, { token }), 200).body;
      const d = log.find((x: any) => x.eventType === 'item.created');
      return d?.status === 'succeeded' ? d : null;
    }, 20_000);
    expect(delivery.attempts).toBe(2);
    expect(delivery.attemptLog[0].statusCode).toBe(500);
    expect(delivery.lastStatusCode).toBe(200);
    expect(delivery.lastLatencyMs).toEqual(expect.any(Number));

    const got = received.filter((r) => r.headers['dayflow-event'] === 'item.created');
    expect(got.length).toBe(2);
    const last = got[got.length - 1];
    expect(verifySignature(hook.secret, String(last.headers['dayflow-signature']), last.body)).toEqual({ ok: true });
    const payload = JSON.parse(last.body);
    expect(payload).toMatchObject({ type: 'item.created', boardId, itemId: item.id, webhookId: hook.id });
    expect(payload.data.item.name).toBe('Hooked');

    expectStatus(await alice.call('PUT', `/v1/items/${item.id}/columns/${status.id}`, { value: { labelId: status.settings.labels[0].id } }), 200);
    await eventually(async () => received.find((r) => r.headers['dayflow-event'] === 'status.changed'));
    expect(received.some((r) => r.headers['dayflow-event'] === 'cell.changed')).toBe(false); // not subscribed

    const test = expectStatus(await request('POST', `/v1/webhooks/${hook.id}/test`, { token }), 200).body;
    expect(test).toMatchObject({ eventType: 'webhook.test', status: 'succeeded', isTest: true });

    const redelivered = expectStatus(await request('POST', `/v1/webhooks/${hook.id}/deliveries/${delivery.id}/redeliver`, { token }), 201).body;
    await eventually(async () => {
      const d = expectStatus(await request('GET', `/v1/webhooks/${hook.id}/deliveries/${redelivered.id}`, { token }), 200).body;
      return d.status === 'succeeded';
    });
    const bodies = received.filter((r) => r.headers['dayflow-event'] === 'item.created').map((r) => JSON.parse(r.body).id);
    expect(new Set(bodies).size).toBe(1); // same event id across retries and redelivery
  });

  it('auto-disables after repeated failures and notifies the creator', async () => {
    const alice = await signup();
    const { boardId, groupId } = await boardFor(alice);
    const hook = expectStatus(await alice.call('POST', '/v1/webhooks', { url: `${base}/always-fail`, events: ['item.created'], boardId }), 201).body;
    for (const name of ['one', 'two']) expectStatus(await alice.call('POST', `/v1/boards/${boardId}/items`, { groupId, name }), 201);

    const disabled = await eventually(async () => {
      const h = expectStatus(await alice.call('GET', `/v1/webhooks/${hook.id}`), 200).body;
      return h.enabled ? null : h;
    }, 30_000);
    expect(disabled).toMatchObject({ disabledReason: 'failures' });
    expect(disabled.consecutiveFailures).toBeGreaterThanOrEqual(4);
    const { rows } = await db().query(`select payload from notifications where user_id = $1 and type = 'webhook_disabled'`, [alice.userId]);
    expect(rows).toHaveLength(1);
    expect(rows[0].payload.webhookId).toBe(hook.id);

    const reenabled = expectStatus(await alice.call('PATCH', `/v1/webhooks/${hook.id}`, { enabled: true }), 200).body;
    expect(reenabled).toMatchObject({ enabled: true, consecutiveFailures: 0 });
  });

  it('refuses account-wide webhooks for non-admins', async () => {
    const admin = await signup();
    const member = await addMember(admin, 'member');
    expect((await member.call('POST', '/v1/webhooks', { url: `${base}/ok`, events: ['*'] })).status).toBe(403);
  });
});

// ------------------------------------------------------------ import/export

describe('import and export', () => {
  it('imports a CSV with status, people, dates, groups and subitems, reporting row errors', async () => {
    const alice = await signup({ fullName: 'Alice Import' });
    const csv = readFileSync(join(fixtures, 'tasks.csv'), 'utf8').replace('OWNER_EMAIL', alice.email);
    const imported = await upload(alice, 'tasks.csv', csv);
    expect(imported.source).toBe('csv');
    const types = Object.fromEntries(imported.preview.columns.map((c: any) => [c.header, c.suggestedType]));
    expect(types).toMatchObject({ Status: 'status', Owner: 'people', 'Due date': 'date', Estimate: 'number' });
    const headers: string[] = imported.preview.headers;
    expect(imported.preview.suggestedMapping.groupColumns).toEqual([headers.indexOf('Group')]);
    expect(imported.preview.suggestedMapping.parentColumn).toBe(headers.indexOf('Parent'));

    const done = await runImport(alice, imported, { newBoard: { name: 'Imported CSV' } });
    expect(done.progress).toMatchObject({ totalRows: 4, createdItems: 3, createdSubitems: 1 });
    const messages = done.errors.map((e: any) => `${e.row}:${e.column}:${e.message}`).join('\n');
    expect(messages).toMatch(/4:Owner:No account member matches "Nobody Known"/);
    expect(messages).toMatch(/4:Due date:"not a date" is not a recognised date/);

    const board = expectStatus(await alice.call('GET', `/v1/boards/${done.boardId}`), 200).body;
    expect(board.groups.map((g: any) => g.title)).toEqual(['Sprint 1', 'Sprint 2']);
    const items = board.groups.flatMap((g: any) => g.items);
    const design = items.find((i: any) => i.name === 'Design homepage');
    const statusCol = columnByTitle(board, 'Status');
    expect(labelOf(statusCol, design.values[statusCol.id])).toBe('Working on it');
    expect(statusCol.settings.labels.find((l: any) => l.label === 'Done').isDone).toBe(true);
    expect(design.values[columnByTitle(board, 'Owner').id]).toEqual({ userIds: [alice.userId] });
    expect(design.values[columnByTitle(board, 'Due date').id]).toEqual({ date: '2026-03-04' });
    expect(design.values[columnByTitle(board, 'Estimate').id]).toEqual({ number: 3 });
    expect(items.find((i: any) => i.name === 'Write copy, v2').values[columnByTitle(board, 'Due date').id]).toEqual({ date: '2026-04-03' });
    expect(design.subitems.map((s: any) => s.name)).toEqual(['Hero image']);
    const subStatus = columnByTitle(board, 'Status', 'subitems');
    expect(labelOf(subStatus, design.subitems[0].values[subStatus.id])).toBe('Done');
  });

  it('imports a Jira CSV export with the Jira preset', async () => {
    const alice = await signup();
    const imported = await upload(alice, 'jira.csv', readFileSync(join(fixtures, 'jira.csv')));
    expect(imported.source).toBe('jira');
    const done = await runImport(alice, imported, { newBoard: { name: 'Jira' } });
    expect(done.progress).toMatchObject({ createdItems: 2, createdSubitems: 1 });

    const board = expectStatus(await alice.call('GET', `/v1/boards/${done.boardId}`), 200).body;
    expect(board.groups.map((g: any) => g.title)).toEqual(['Sprint 2']);
    const login = board.groups[0].items.find((i: any) => i.name === 'Login page');
    expect(login.values[columnByTitle(board, 'Jira key').id]).toEqual({ text: 'DF-1' });
    expect(labelOf(columnByTitle(board, 'Status'), login.values[columnByTitle(board, 'Status').id])).toBe('In Progress');
    expect(labelOf(columnByTitle(board, 'Priority'), login.values[columnByTitle(board, 'Priority').id])).toBe('High');
    expect(login.values[columnByTitle(board, 'Created').id]).toEqual({ date: '2026-01-12', time: '10:30' });
    expect(login.values[columnByTitle(board, 'Story points').id]).toEqual({ number: 5 });
    const labels = columnByTitle(board, 'Labels');
    const labelNames = login.values[labels.id].optionIds.map((id: string) => labels.settings.options.find((o: any) => o.id === id).label);
    expect(labelNames.sort()).toEqual(['auth', 'frontend']);
    expect(login.subitems.map((s: any) => s.name)).toEqual(['Add OTP field']);
    const statusCol = columnByTitle(board, 'Status');
    expect(statusCol.settings.labels.find((l: any) => l.label === 'Done').isDone).toBe(true);
  });

  it('exports a board to Excel and re-imports it (round trip), sync and as a job', async () => {
    const alice = await signup({ fullName: 'Alice Export' });
    const csv = readFileSync(join(fixtures, 'tasks.csv'), 'utf8').replace('OWNER_EMAIL', alice.email);
    const source = await runImport(alice, await upload(alice, 'tasks.csv', csv), { newBoard: { name: 'Round trip' } });
    const original = expectStatus(await alice.call('GET', `/v1/boards/${source.boardId}`), 200).body;
    const item = original.groups[0].items[0];
    expectStatus(await alice.call('POST', `/v1/items/${item.id}/updates`, { body: 'Exported update' }), 201);

    const token = await createToken(alice, { scopes: ['boards:read'] });
    const res = await fetch(`${apiUrl()}/v1/boards/${source.boardId}/export.xlsx?includeUpdates=true`, { headers: { authorization: `Bearer ${token}` } });
    expect(res.status).toBe(200);
    const bytes = Buffer.from(await res.arrayBuffer());
    const wb = new ExcelJS.Workbook();
    await wb.xlsx.load(bytes as never);
    expect(wb.worksheets.map((w) => w.name)).toEqual(['Round trip', 'Updates']);
    expect(JSON.stringify(wb.getWorksheet('Updates')!.getSheetValues())).toContain('Exported update');

    const reimported = await upload(alice, 'Round_trip.xlsx', bytes);
    expect(reimported.source).toBe('monday');
    expect(reimported.preview.boardName).toBe('Round trip');
    const copy = await runImport(alice, reimported, { newBoard: { name: 'Round trip copy' } });
    expect(copy.errors).toEqual([]);
    const board = expectStatus(await alice.call('GET', `/v1/boards/${copy.boardId}`), 200).body;
    const shape = (b: any) =>
      b.groups.map((g: any) => ({
        title: g.title,
        items: g.items.map((i: any) => ({
          name: i.name,
          status: labelOf(columnByTitle(b, 'Status'), i.values[columnByTitle(b, 'Status').id]) ?? null,
          due: i.values[columnByTitle(b, 'Due date').id] ?? null,
          owner: i.values[columnByTitle(b, 'Owner').id] ?? null,
          subitems: i.subitems.map((s: any) => s.name),
        })),
      }));
    expect(shape(board)).toEqual(shape(original));

    const job = expectStatus(await alice.call('POST', `/v1/boards/${source.boardId}/exports`, { includeUpdates: false }), 201).body;
    const finished = await eventually(async () => {
      const e = expectStatus(await alice.call('GET', `/v1/exports/${job.id}`), 200).body;
      return e.status === 'completed' ? e : null;
    });
    expect(finished.itemCount).toBe(4);
    const download = await fetch(`${apiUrl()}${finished.downloadUrl}`, { headers: { authorization: `Bearer ${alice.accessToken}` } });
    expect(download.status).toBe(200);
    expect(Buffer.from(await download.arrayBuffer()).subarray(0, 2).toString()).toBe('PK');
  });
});
