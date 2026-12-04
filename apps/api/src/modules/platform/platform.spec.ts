import ExcelJS from 'exceljs';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { describe, expect, it } from 'vitest';
import { requiredScope, scopeSatisfied } from '../../common/api-scopes';
import { deprecationHeaders } from '../../common/deprecation';
import { generateToken, hashToken, parseToken } from './api-tokens/token-format';
import { charge, effectivePolicy, rateLimitHeaders, refill } from './api-tokens/rate-limit';
import { buildPublicOpenApi } from './docs/public-openapi';
import { coerceCell, parseDate, parseNumber, suggestType } from './imports/coerce';
import { parseCsv, parseCsvText } from './imports/csv';
import { isJiraHeaders, jiraMapping } from './imports/jira';
import { cellValue, previewColumns, remapValue, validateMapping } from './imports/mapping';
import { mondayStructure, tabularStructure, type SourceRecord, type StructureEvent } from './imports/structure';
import { readXlsxRows } from './imports/xlsx';
import { SecretBox, signatureHeader, verifySignature } from './webhooks/signature';
import { guardedLookup, isBlockedAddress, validateTargetUrl } from './webhooks/ssrf';
import { mapDomainEvent } from './webhooks/webhook-events';

const fixtures = join(__dirname, '..', '..', '..', 'test', 'fixtures', 'platform');

async function collect(events: AsyncGenerator<StructureEvent>) {
  const out: { headers: string[]; subHeaders: string[]; board?: string; records: SourceRecord[] } = { headers: [], subHeaders: [], records: [] };
  for await (const e of events) {
    if (e.type === 'headers') out.headers = e.headers;
    else if (e.type === 'subheaders') out.subHeaders = e.headers;
    else if (e.type === 'board') out.board = e.name;
    else if (e.type === 'record') out.records.push(e.record);
  }
  return out;
}

describe('API tokens', () => {
  it('generates prefixed tokens that parse and checksum-verify', () => {
    const pat = generateToken('personal');
    const admin = generateToken('account');
    expect(pat).toMatch(/^dfp_[0-9A-Za-z]{46}$/);
    expect(admin.startsWith('dfa_')).toBe(true);
    expect(parseToken(pat)).toEqual({ kind: 'personal', prefix: 'dfp_', token: pat });
    expect(parseToken(admin)?.kind).toBe('account');
    expect(hashToken(pat)).toMatch(/^[0-9a-f]{64}$/);
  });

  it('rejects typos, wrong prefixes and junk', () => {
    const pat = generateToken('personal');
    const flipped = pat.slice(0, 10) + (pat[10] === 'a' ? 'b' : 'a') + pat.slice(11);
    expect(parseToken(flipped)).toBeNull();
    expect(parseToken(`dfx_${pat.slice(4)}`)).toBeNull();
    expect(parseToken('dfp_short')).toBeNull();
    expect(parseToken('eyJhbGciOi.jwt.token')).toBeNull();
  });

  it('resolves scope rules by method with implications', () => {
    const rw = { read: 'boards:read', write: 'boards:write' } as const;
    expect(requiredScope(rw, 'GET')).toBe('boards:read');
    expect(requiredScope(rw, 'post')).toBe('boards:write');
    expect(requiredScope('updates:write', 'GET')).toBe('updates:write');
    expect(scopeSatisfied(['boards:write'], 'boards:read')).toBe(true);
    expect(scopeSatisfied(['boards:read'], 'boards:write')).toBe(false);
    expect(scopeSatisfied(['admin'], 'webhooks:write')).toBe(true);
    expect(scopeSatisfied(['boards:write'], 'updates:write')).toBe(false);
    expect(scopeSatisfied(['automations:write'], 'automations:read')).toBe(true);
    expect(scopeSatisfied(['automations:read'], 'automations:write')).toBe(false);
    expect(scopeSatisfied(['boards:write'], 'automations:read')).toBe(false);
    expect(scopeSatisfied(['admin'], 'teams:write')).toBe(true);
  });

  it('computes token-bucket charges and headers', () => {
    const policy = effectivePolicy({ perMinute: 300, burst: 60 }, { perMinute: 60, burst: null });
    expect(policy).toEqual({ perMinute: 60, burst: 60 });
    expect(effectivePolicy({ perMinute: 300, burst: 60 }, { perMinute: 1000 })).toEqual({ perMinute: 300, burst: 60 });
    expect(refill(policy, null, 0)).toBe(60);
    expect(refill(policy, 0, 1000)).toBeCloseTo(1);
    expect(charge(0.5)).toEqual({ allowed: false, remaining: 0.5 });
    expect(charge(3)).toEqual({ allowed: true, remaining: 2 });
    const ok = rateLimitHeaders(policy, 2, true);
    expect(ok['RateLimit-Limit']).toBe('60');
    expect(ok['RateLimit-Remaining']).toBe('2');
    expect(ok['RateLimit-Policy']).toBe('60;w=60;burst=60');
    expect(ok['Retry-After']).toBeUndefined();
    expect(rateLimitHeaders(policy, 0.5, false)['Retry-After']).toBe('1');
  });

  it('formats deprecation headers', () => {
    const h = deprecationHeaders({ since: '2026-11-01', sunset: '2027-05-01' });
    expect(h.Deprecation).toBe(`@${Date.parse('2026-11-01') / 1000}`);
    expect(h.Sunset).toBe('Sat, 01 May 2027 00:00:00 GMT');
    expect(h.Link).toContain('rel="deprecation"');
  });

  it('keeps only token-scoped operations in the public OpenAPI document', () => {
    const doc = buildPublicOpenApi({
      openapi: '3.0.0',
      info: { title: 'x', version: '1' },
      paths: {
        '/v1/boards/{id}': {
          get: { 'x-dayflow-token-scope': { read: 'boards:read', write: 'boards:write' }, responses: { 200: { $ref: '#/components/schemas/Board' } } },
          post: { 'x-dayflow-token-scope': { read: 'boards:read', write: 'boards:write' }, 'x-dayflow-deprecation': { since: '2026-11-01' } },
        },
        '/v1/auth/login': { post: { responses: {} } },
      },
      components: { schemas: { Board: { type: 'object' }, LoginDto: { type: 'object' } } },
    } as never);
    expect(Object.keys(doc.paths)).toEqual(['/v1/boards/{id}']);
    const item = doc.paths['/v1/boards/{id}'] as Record<string, Record<string, unknown>>;
    expect(item.get['x-required-scope']).toBe('boards:read');
    expect(item.post['x-required-scope']).toBe('boards:write');
    expect(item.post.deprecated).toBe(true);
    expect(Object.keys(doc.components!.schemas!)).toEqual(['Board']);
  });
});

describe('webhook signatures', () => {
  const secret = 'whsec_test';
  const body = JSON.stringify({ type: 'item.created' });

  it('signs and verifies, rejecting tampering and stale timestamps', () => {
    const now = 1_800_000_000;
    const header = signatureHeader(secret, body, now);
    expect(header).toMatch(/^t=1800000000,v1=[0-9a-f]{64}$/);
    expect(verifySignature(secret, header, body, { now })).toEqual({ ok: true });
    expect(verifySignature(secret, header, body + ' ', { now })).toEqual({ ok: false, reason: 'mismatch' });
    expect(verifySignature('other', header, body, { now })).toEqual({ ok: false, reason: 'mismatch' });
    expect(verifySignature(secret, header, body, { now: now + 301 })).toEqual({ ok: false, reason: 'timestamp' });
    expect(verifySignature(secret, 'garbage', body, { now })).toEqual({ ok: false, reason: 'malformed' });
    // Rotation: any matching v1 entry is accepted.
    const rotated = `${header},v1=${'0'.repeat(64)}`;
    expect(verifySignature(secret, rotated, body, { now })).toEqual({ ok: true });
  });

  it('encrypts stored secrets reversibly and authenticates them', () => {
    const box = new SecretBox('key-material');
    const sealed = box.seal('whsec_abc');
    expect(sealed).not.toContain('whsec_abc');
    expect(box.open(sealed)).toBe('whsec_abc');
    expect(() => new SecretBox('other').open(sealed)).toThrow();
  });

  it('maps domain events to public webhook events', () => {
    const base = { id: 7, accountId: 'a', boardId: 'b', itemId: 'i', seq: 1, actorUserId: null, originClientId: null, createdAt: new Date() };
    const status = mapDomainEvent({
      ...base,
      type: 'cell.changed',
      payload: { itemId: 'i', columnId: 'c', columnType: 'status', value: { labelId: 'done' }, previous: null, version: 2 },
    });
    expect(status.map((m) => m.type)).toEqual(['cell.changed', 'status.changed']);
    expect(status[1].data).toMatchObject({ labelId: 'done', previousLabelId: null });
    expect(mapDomainEvent({ ...base, type: 'item.deleted', payload: { itemId: 'i', reason: 'archived' } })[0].type).toBe('item.archived');
    expect(mapDomainEvent({ ...base, type: 'item.updated', payload: { itemId: 'i', patch: { version: 3 } } })).toEqual([]);
    expect(
      mapDomainEvent({ ...base, type: 'cell.changed', payload: { itemId: 'i', columnId: 'c', columnType: 'text', value: null, previous: null, version: 2, redacted: true } as never }),
    ).toEqual([]);
  });
});

describe('SSRF guards', () => {
  it('blocks private, loopback, link-local and reserved addresses', () => {
    for (const ip of ['127.0.0.1', '10.1.2.3', '172.16.0.1', '172.31.255.255', '192.168.1.1', '169.254.169.254', '100.64.0.1', '0.0.0.0', '224.0.0.1', '::1', '::', 'fe80::1', 'fc00::1', 'fd12::3', '::ffff:127.0.0.1', '::ffff:10.0.0.1', '64:ff9b::a9fe:a9fe', '2001:db8::1']) {
      expect(isBlockedAddress(ip), ip).toBe(true);
    }
    for (const ip of ['8.8.8.8', '1.1.1.1', '172.32.0.1', '2606:4700:4700::1111', '::ffff:8.8.8.8']) {
      expect(isBlockedAddress(ip), ip).toBe(false);
    }
  });

  it('validates URLs statically', () => {
    const prod = { httpsOnly: true, allowPrivate: false };
    expect(() => validateTargetUrl('http://example.com/hook', prod)).toThrow(/https/);
    expect(() => validateTargetUrl('https://user:pw@example.com/', prod)).toThrow(/credentials/);
    expect(() => validateTargetUrl('https://127.0.0.1/', prod)).toThrow(/private/);
    expect(() => validateTargetUrl('https://[::1]/', prod)).toThrow(/private/);
    expect(() => validateTargetUrl('https://metadata.internal/', prod)).toThrow(/internal/);
    expect(validateTargetUrl('https://example.com/hook', prod).hostname).toBe('example.com');
  });

  it('checks every resolved address and pins to a vetted one', async () => {
    const policy = { httpsOnly: true, allowPrivate: false };
    const resolver = (addresses: string[]) => (_h: string, _o: unknown, cb: (e: null, a: Array<{ address: string; family: number }>) => void) =>
      cb(null, addresses.map((address) => ({ address, family: address.includes(':') ? 6 : 4 })));
    const lookup = (addresses: string[]) =>
      new Promise<{ err: Error | null; address: unknown }>((ok) =>
        guardedLookup(policy, resolver(addresses) as never)('example.com', {}, (err, address) => ok({ err, address })),
      );
    expect(await lookup(['93.184.216.34'])).toEqual({ err: null, address: '93.184.216.34' });
    const mixed = await lookup(['93.184.216.34', '10.0.0.5']);
    expect(mixed.err?.message).toMatch(/blocked address \(10\.0\.0\.5\)/);
  });
});

describe('import value maps', () => {
  it('remaps status labels and list entries case-insensitively, dropping empty targets', () => {
    expect(remapValue('in prog', { 'In Prog': 'Working on it' }, false)).toBe('Working on it');
    expect(remapValue('Other', { 'In Prog': 'Working on it' }, false)).toBe('Other');
    expect(remapValue('J. Smith; bob', { 'j. smith': 'jane@agency.gov', Bob: '' }, true)).toBe('jane@agency.gov');
    const record = { line: 2, cells: ['x', 'Done', 'a, b'] } as never;
    expect(cellValue(record, 2, undefined, true, { a: 'b' })).toBe('b');
    expect(cellValue(record, 1, undefined, false)).toBe('Done');
  });

  it('validates value maps', () => {
    const base = { nameColumn: 0, columns: [{ index: 1, action: 'create' as const, type: 'status' as const, title: 'S', valueMap: { a: 'b' } }] };
    expect(validateMapping({ ...base, target: { boardId: 'x' } }, ['n', 's'], [])).toEqual([]);
    const bad = { ...base, columns: [{ ...base.columns[0], valueMap: { a: 1 } as never }] };
    expect(validateMapping({ ...bad, target: { boardId: 'x' } }, ['n', 's'], [])[0]).toContain('invalid valueMap');
  });
});

describe('import parsers', () => {
  it('parses quoted CSV with embedded commas, quotes, newlines, BOM and CRLF', async () => {
    const rows = await parseCsvText('﻿a,b,c\r\n"x, y","he said ""hi""","multi\nline"\r\n\r\n1,,3');
    expect(rows).toEqual([
      ['a', 'b', 'c'],
      ['x, y', 'he said "hi"', 'multi\nline'],
      ['1', '', '3'],
    ]);
    expect(await parseCsvText('a;b\n1;2')).toEqual([['a', 'b'], ['1', '2']]);
    expect(await parseCsvText('a\tb\n1\t2')).toEqual([['a', 'b'], ['1', '2']]);
  });

  it('streams CSV split across arbitrary chunk boundaries', async () => {
    const text = readFileSync(join(fixtures, 'tasks.csv'), 'utf8');
    const chunks = text.match(/[\s\S]{1,7}/g)!.map((c) => Buffer.from(c));
    const out: string[][] = [];
    for await (const row of parseCsv(chunks)) out.push(row.cells);
    expect(out).toEqual(await parseCsvText(text));
    expect(out[2][0]).toBe('Write copy, v2');
    expect(out).toHaveLength(5);
  });

  it('parses common date formats and numbers', () => {
    expect(parseDate('2026-03-04')).toEqual({ date: '2026-03-04' });
    expect(parseDate('2026-03-04 14:30')).toEqual({ date: '2026-03-04', time: '14:30' });
    expect(parseDate('04/03/2026', 'DMY')).toEqual({ date: '2026-03-04' });
    expect(parseDate('04/03/2026', 'MDY')).toEqual({ date: '2026-04-03' });
    expect(parseDate('25/03/2026')).toEqual({ date: '2026-03-25' });
    expect(parseDate('12/Jan/26 10:30 AM')).toEqual({ date: '2026-01-12', time: '10:30' });
    expect(parseDate('12/Jan/26 1:05 PM')).toEqual({ date: '2026-01-12', time: '13:05' });
    expect(parseDate('Mar 5, 2026')).toEqual({ date: '2026-03-05' });
    expect(parseDate('5 March 2026')).toEqual({ date: '2026-03-05' });
    expect(parseDate('2026-02-31')).toBeNull();
    expect(parseDate('not a date')).toBeNull();
    expect(parseNumber('1,234.5')).toBe(1234.5);
    expect(parseNumber('$12')).toBe(12);
    expect(parseNumber('(3)')).toBe(-3);
    expect(parseNumber('abc')).toBeNull();
  });

  it('coerces cells and reports unmatched values', () => {
    const members = [{ userId: 'u1', email: 'ann@example.com', fullName: 'Ann Lee' }];
    const ctx = { labels: new Map([['done', 'l1']]), options: new Map([['a', 'o1']]), members, dateOrder: 'auto' as const };
    expect(coerceCell('status', 'Done', ctx)).toEqual({ value: { labelId: 'l1' } });
    expect(coerceCell('status', 'Nope', ctx).error).toMatch(/No status label/);
    expect(coerceCell('people', 'ann lee; ANN@example.com, Bob', ctx)).toEqual({ value: { userIds: ['u1'] }, error: 'No account member matches "Bob"' });
    expect(coerceCell('tags', 'a, b', ctx)).toEqual({ value: { optionIds: ['o1'] }, error: 'Unknown option(s): b' });
    expect(coerceCell('checkbox', 'yes', ctx)).toEqual({ value: { checked: true } });
    expect(coerceCell('timeline', '2026-01-01 → 2026-01-31', ctx)).toEqual({ value: { from: '2026-01-01', to: '2026-01-31' } });
    expect(coerceCell('date', 'soon', ctx).error).toMatch(/not a recognised date/);
  });

  it('suggests column types from headers and values', () => {
    const members = [{ userId: 'u1', email: 'ann@example.com', fullName: 'Ann Lee' }];
    expect(suggestType('Status', ['Done', 'Working'], members)).toBe('status');
    expect(suggestType('Owner', ['Ann Lee'], members)).toBe('people');
    expect(suggestType('Due date', ['2026-01-01', '2026-02-01'], members)).toBe('date');
    expect(suggestType('Estimate', ['1', '2.5', '3'], members)).toBe('number');
    expect(suggestType('Phase', ['a', 'b', 'a', 'b'], members)).toBe('status');
    expect(suggestType('Remarks', ['free text one', 'another', 'third thing'], members)).toBe('text');
  });

  it('builds the Jira preset from a Jira CSV export', async () => {
    const text = readFileSync(join(fixtures, 'jira.csv'), 'utf8');
    const parsed = await collect(tabularStructure(parseCsv([text])));
    expect(isJiraHeaders(parsed.headers)).toBe(true);
    expect(parsed.headers).toContain('Labels (2)');
    const mapping = jiraMapping(parsed.headers, previewColumns(parsed.headers, parsed.records, []));
    const h = (name: string) => parsed.headers.indexOf(name);
    expect(mapping.nameColumn).toBe(h('Summary'));
    expect(mapping.groupColumns).toEqual([h('Sprint'), h('Sprint (2)')]);
    expect(mapping.parentColumn).toBe(h('Parent'));
    expect(mapping.keyColumn).toBe(h('Issue id')); // Parent holds numeric ids
    expect(mapping.subitemFilter?.column).toBe(h('Issue Type'));
    const byTitle = Object.fromEntries(mapping.columns.filter((c) => c.action === 'create').map((c) => [c.title, c]));
    expect(byTitle['Jira key'].type).toBe('text');
    expect(byTitle['Status'].type).toBe('status');
    expect(byTitle['Priority'].type).toBe('status');
    expect(byTitle['Assignee'].type).toBe('people');
    expect(byTitle['Created'].type).toBe('date');
    expect(byTitle['Story points'].type).toBe('number');
    expect(byTitle['Labels']).toMatchObject({ type: 'tags', mergeIndexes: [h('Labels (2)')] });
  });

  it('reads the monday.com Excel layout: board, groups, items and subitem blocks', async () => {
    const wb = new ExcelJS.Workbook();
    const ws = wb.addWorksheet('Board');
    ws.addRow(['Launch plan']);
    ws.addRow([]);
    ws.addRow(['This week']);
    ws.addRow(['Name', 'Subitems', 'Owner', 'Status']);
    ws.addRow(['Write brief', 'Outline, Draft', 'Ann Lee', 'Done']);
    ws.addRow(['Subitems', 'Name', 'Status']);
    ws.addRow(['', 'Outline', 'Done']);
    ws.addRow(['', 'Draft', 'Working on it']);
    ws.addRow(['Only a name']);
    ws.addRow([]);
    ws.addRow(['Next week']);
    ws.addRow(['Name', 'Status', 'Owner']); // columns reordered: aligned by name
    ws.addRow(['Ship', 'Stuck', 'Bob']);
    ws.addRow(['', '', '3']); // footer/summary row
    const buffer = Buffer.from(await wb.xlsx.writeBuffer());
    const parsed = await collect(mondayStructure(readXlsxRows(buffer)));
    expect(parsed.board).toBe('Launch plan');
    expect(parsed.headers).toEqual(['Name', 'Subitems', 'Owner', 'Status']);
    expect(parsed.subHeaders).toEqual(['Name', 'Status']);
    const simple = parsed.records.map((r) => [r.kind, r.group, r.cells[0]]);
    expect(simple).toEqual([
      ['item', 'This week', 'Write brief'],
      ['subitem', 'This week', 'Outline'],
      ['subitem', 'This week', 'Draft'],
      ['item', 'This week', 'Only a name'],
      ['item', 'Next week', 'Ship'],
    ]);
    expect(parsed.records[1].parentLine).toBe(parsed.records[0].line);
    expect(parsed.records[4].cells).toEqual(['Ship', '', 'Bob', 'Stuck']);
  });
});
