/**
 * Ethiopian-calendar date presets through the paged endpoint: the same saved
 * filter ("this month", "this EFY") resolves to EC/EFY ranges for a requester
 * whose effective calendar is Ethiopian, and to Gregorian ones otherwise.
 * Storage stays Gregorian ISO; only the preset ranges change.
 */
import { beforeAll, describe, expect, it } from 'vitest';
import {
  ecMonthRange,
  efyOfJdn,
  efyRange,
  gcToJdn,
  jdnToIso,
  type JdnRange,
} from '../../src/common/ethiopian-calendar';
import { expectStatus, signup, type Session } from './client';

const now = new Date();
const today = gcToJdn({ year: now.getFullYear(), month: now.getMonth() + 1, day: now.getDate() });

describe('Ethiopian calendar presets (paged endpoint)', () => {
  let owner: Session;
  let boardId: string;
  let dateColumn: string;
  const byDate = new Map<string, string>();

  const ecMonth = ecMonthRange(today);
  const efy = efyRange(efyOfJdn(today));
  const edges = (r: JdnRange) => [r.from - 1, r.from, r.to, r.to + 1].map(jdnToIso);

  beforeAll(async () => {
    owner = await signup({ fullName: 'Abebe Calendar' });
    const workspaces = expectStatus(await owner.call('GET', '/v1/workspaces'), 200);
    boardId = expectStatus(await owner.call('POST', '/v1/boards', { workspaceId: workspaces.body[0].id, name: 'EC presets' }), 201).body.id;
    let full = expectStatus(await owner.call('GET', `/v1/boards/${boardId}`), 200).body;
    if (!full.columns.some((c: { type: string; scope: string }) => c.type === 'date' && c.scope === 'items')) {
      expectStatus(await owner.call('POST', `/v1/boards/${boardId}/columns`, { type: 'date', title: 'Due' }), 201);
      full = expectStatus(await owner.call('GET', `/v1/boards/${boardId}`), 200).body;
    }
    dateColumn = full.columns.find((c: { type: string; scope: string }) => c.type === 'date' && c.scope === 'items').id;
    const groupId = full.groups[0].id;
    const days = new Set([...edges(ecMonth), ...edges(efy), jdnToIso(today)]);
    for (const day of days) {
      const item = expectStatus(await owner.call('POST', `/v1/boards/${boardId}/items`, { groupId, name: `due ${day}` }), 201).body;
      expectStatus(await owner.call('PUT', `/v1/items/${item.id}/columns/${dateColumn}`, { value: { date: day } }), 200);
      byDate.set(day, item.id);
    }
  });

  async function datesMatching(preset: string): Promise<string[]> {
    const page = expectStatus(
      await owner.call('POST', `/v1/boards/${boardId}/items/query`, {
        limit: 500,
        filters: { conjunction: 'and', rules: [{ id: 'r1', field: dateColumn, operator: 'is', value: preset }] },
      }),
      200,
    ).body;
    expect(page.evaluation).toBe('sql');
    const ids = new Set(page.items.map((i: { id: string }) => i.id));
    return [...byDate].filter(([, id]) => ids.has(id)).map(([day]) => day).sort();
  }

  const inRange = (r: JdnRange) => [...byDate.keys()].filter((d) => d >= jdnToIso(r.from) && d <= jdnToIso(r.to)).sort();

  it('"this month" is the current EC month (Pagume included) for an Ethiopian-calendar user', async () => {
    expectStatus(await owner.call('PATCH', '/v1/me', { calendarDisplay: 'ethiopian' }), 200);
    const got = await datesMatching('this_month');
    expect(got).toEqual(inRange(ecMonth));
    expect(got).toContain(jdnToIso(ecMonth.from));
    expect(got).toContain(jdnToIso(ecMonth.to));
    expect(got).not.toContain(jdnToIso(ecMonth.from - 1));
    expect(got).not.toContain(jdnToIso(ecMonth.to + 1));
  });

  it('follows the organisation calendar when the user has no override (both → EC)', async () => {
    expectStatus(await owner.call('PATCH', '/v1/me', { calendarDisplay: null }), 200);
    expectStatus(await owner.call('PATCH', '/v1/account/settings', { locale: { calendar: 'both' } }), 200);
    expect(await datesMatching('this_month')).toEqual(inRange(ecMonth));
  });

  it('a Gregorian override restores Gregorian months', async () => {
    expectStatus(await owner.call('PATCH', '/v1/me', { calendarDisplay: 'gregorian' }), 200);
    const first = gcToJdn({ year: now.getFullYear(), month: now.getMonth() + 1, day: 1 });
    const last = gcToJdn({ year: now.getFullYear(), month: now.getMonth() + 2, day: 1 }) - 1;
    expect(await datesMatching('this_month')).toEqual(inRange({ from: first, to: last }));
  });

  it('"this EFY" is Hamle 1 – Sene 30 for every calendar', async () => {
    const expected = inRange(efy);
    expect(expected).toContain(jdnToIso(efy.from));
    expect(await datesMatching('this_efy')).toEqual(expected);
    expectStatus(await owner.call('PATCH', '/v1/me', { calendarDisplay: 'ethiopian' }), 200);
    expect(await datesMatching('this_efy')).toEqual(expected);
  });
});
