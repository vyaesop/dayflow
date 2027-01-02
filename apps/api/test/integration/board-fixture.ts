import { db, expectStatus, type Session } from './client';
import { normalizeGeoValue } from '../../src/modules/columns/geo';
import { Rng } from './random';

/**
 * Builds boards for the query-layer tests: structure through the API (so
 * columns, groups and members are exactly what users get), then items and
 * cells bulk-inserted straight into Postgres with random but well-formed
 * values — thousands of cell writes through HTTP would make the differential
 * test take minutes without testing anything extra.
 */

export const ALL_TYPES = [
  'status',
  'dropdown',
  'tags',
  'people',
  'vote',
  'date',
  'timeline',
  'text',
  'long_text',
  'email',
  'phone',
  'link',
  'location',
  'number',
  'rating',
  'checkbox',
  'files',
  'item_id',
  'creation_log',
  'last_updated',
  'auto_number',
  'approval',
  'currency',
  'geo',
] as const;

export interface FixtureColumn {
  id: string;
  type: string;
  title: string;
  settings: Record<string, unknown>;
}

export interface Fixture {
  boardId: string;
  groupIds: string[];
  columns: FixtureColumn[];
  userIds: string[];
  /** Strings that occur in names/text cells, for text filters that actually hit. */
  textSamples: string[];
  numberSamples: number[];
}

const WORDS = [
  'Launch',
  'launch',
  'LAUNCH',
  'plan',
  'Café',
  'cafe',
  'École',
  'Öl',
  'straße',
  'ΣΟΦΟΣ',
  'naïve',
  'Q3',
  'q3-report',
  'q3_report',
  'alpha',
  'Alpha',
  'beta',
  '42',
  '7',
  'zeta',
  'a-b',
  'ab',
  'a b',
  'x.y',
  'Z',
  'émile',
  'Emile',
];

export function randomText(rng: Rng): string {
  const n = rng.int(1, 3);
  return Array.from({ length: n }, () => rng.pick(WORDS)).join(rng.pick([' ', ' ', '-', '']));
}

function isoDay(base: Date, offsetDays: number): string {
  const d = new Date(base.getFullYear(), base.getMonth(), base.getDate() + offsetDays);
  const pad = (n: number) => String(n).padStart(2, '0');
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
}

export function randomDay(rng: Rng): string {
  return isoDay(new Date(), rng.int(-70, 70));
}

export async function buildBoard(
  owner: Session,
  others: Session[],
  rng: Rng,
  options: { items: number; emptiness: number; name?: string },
): Promise<Fixture> {
  const workspaces = expectStatus(await owner.call('GET', '/v1/workspaces'), 200);
  const board = expectStatus(
    await owner.call('POST', '/v1/boards', { workspaceId: workspaces.body[0].id, name: options.name ?? 'Differential board' }),
    201,
  );
  const boardId: string = board.body.id;

  for (const title of ['Second group', 'Third group']) {
    expectStatus(await owner.call('POST', `/v1/boards/${boardId}/groups`, { title }), 201);
  }
  // Bob joins the board (named in sorts); Carol stays outside it (sorts by raw id).
  if (others[0]) {
    expectStatus(await owner.call('POST', `/v1/boards/${boardId}/members`, { userId: others[0].userId }), 201);
  }

  for (const type of ALL_TYPES) {
    const settings =
      type === 'dropdown' || type === 'tags'
        ? {
            options: [
              { id: 'opt-a', label: 'Alpha', color: 'blue' },
              { id: 'opt-b', label: 'Beta', color: 'green' },
              { id: 'opt-c', label: 'Gamma', color: 'red' },
            ],
          }
        : undefined;
    expectStatus(
      await owner.call('POST', `/v1/boards/${boardId}/columns`, { type, title: `${type} col`, settings }),
      201,
    );
  }

  const full = expectStatus(await owner.call('GET', `/v1/boards/${boardId}`), 200);
  const groupIds: string[] = full.body.groups.map((g: { id: string }) => g.id);
  const columns: FixtureColumn[] = full.body.columns.filter((c: { scope: string }) => c.scope === 'items');
  const userIds = [owner.userId, ...others.map((o) => o.userId), rng.uuid()];

  const textSamples: string[] = [];
  const numberSamples: number[] = [];
  const { rows: serialRows } = await db().query('select coalesce(max(serial), 0)::int as s from items where board_id = $1', [boardId]);
  let serial: number = serialRows[0].s;
  const usedPositions = new Set<number>();
  const position = () => {
    let p: number;
    do p = rng.int(-500000, 500000) / 7; while (usedPositions.has(p));
    usedPositions.add(p);
    return p;
  };
  const stamp = () => {
    const ms = Date.now() + rng.int(-80, 80) * 86_400_000 + rng.int(0, 86_399_999);
    return `${new Date(ms).toISOString().slice(0, 23)}${String(rng.int(0, 999)).padStart(3, '0')}Z`;
  };

  type ItemSpec = {
    id: string;
    groupId: string;
    name: string;
    position: number;
    parentId: string | null;
    archived: boolean;
    trashed: boolean;
  };
  const specs: ItemSpec[] = [];
  for (let i = 0; i < options.items; i++) {
    const name = rng.chance(0.15) && specs.length ? rng.pick(specs).name : randomText(rng);
    textSamples.push(name);
    const roll = rng.next();
    specs.push({
      id: rng.uuid(),
      groupId: rng.pick(groupIds),
      name,
      position: position(),
      parentId: null,
      archived: roll < 0.05,
      trashed: roll >= 0.05 && roll < 0.08,
    });
  }
  // Subitems never take part in filtering; they ride along under their parent.
  for (let i = 0; i < Math.floor(options.items / 8); i++) {
    const parent = rng.pick(specs.filter((s) => !s.parentId));
    specs.push({
      id: rng.uuid(),
      groupId: parent.groupId,
      name: `sub ${randomText(rng)}`,
      position: position(),
      parentId: parent.id,
      archived: rng.chance(0.1),
      trashed: false,
    });
  }

  const itemRows = specs.map((s) => {
    const created = stamp();
    return [
      s.id,
      boardId,
      s.groupId,
      s.name,
      s.position,
      s.parentId,
      ++serial,
      created,
      rng.chance(0.3) ? created : stamp(),
      s.archived ? new Date().toISOString() : null,
      s.trashed ? new Date().toISOString() : null,
    ];
  });
  // Parents first: subitems reference them.
  await insertRows(
    'items',
    ['id', 'board_id', 'group_id', 'name', 'position', 'parent_item_id', 'serial', 'created_at', 'updated_at', 'archived_at', 'trashed_at'],
    itemRows,
  );

  const labelIdsOf = (c: FixtureColumn) => ((c.settings.labels as Array<{ id: string }>) ?? []).map((l) => l.id);
  const cellRows: unknown[][] = [];
  for (const spec of specs) {
    for (const column of columns) {
      if (rng.chance(options.emptiness)) continue;
      const value = randomCell(rng, column, userIds, labelIdsOf(column), textSamples, numberSamples);
      if (value === undefined) continue;
      cellRows.push([rng.uuid(), spec.id, column.id, value === null ? null : JSON.stringify(value)]);
    }
  }
  await insertRows('column_values', ['id', 'item_id', 'column_id', 'value'], cellRows);

  return { boardId, groupIds, columns, userIds, textSamples, numberSamples };
}

/** A well-formed cell for `column`; `null` stores SQL NULL, `undefined` stores no row. */
function randomCell(
  rng: Rng,
  column: FixtureColumn,
  userIds: string[],
  labelIds: string[],
  textSamples: string[],
  numberSamples: number[],
): unknown {
  if (rng.chance(0.04)) return null;
  switch (column.type) {
    case 'status':
      // Includes a label deleted from the column since ("unknown label").
      return { labelId: rng.chance(0.1) ? 'deleted-label' : rng.pick(labelIds) };
    case 'dropdown':
    case 'tags': {
      const ids = rng.subset(['opt-a', 'opt-b', 'opt-c', 'opt-gone'], 3);
      return ids.length ? { optionIds: ids } : undefined;
    }
    case 'people':
    case 'vote': {
      const ids = rng.subset(userIds, 3);
      return ids.length ? { userIds: ids } : undefined;
    }
    case 'date':
      return rng.chance(0.3) ? { date: randomDay(rng), time: '09:30' } : { date: randomDay(rng) };
    case 'timeline': {
      const a = randomDay(rng);
      const b = randomDay(rng);
      return a <= b ? { from: a, to: b } : { from: b, to: a };
    }
    case 'text':
    case 'long_text': {
      const text = randomText(rng);
      textSamples.push(text);
      return { text };
    }
    case 'email':
      return { email: `${rng.pick(['ann', 'Bob', 'zed', 'émile'])}${rng.int(1, 9)}@example.test` };
    case 'phone':
      return { phone: `+1 555 ${rng.int(100, 999)}` };
    case 'link':
      return { url: `https://${rng.pick(['a', 'B', 'c'])}.example.test/${rng.int(1, 50)}`, label: 'x' };
    case 'geo': {
      // Points and small squares around a few spots, so bbox filters both hit and miss.
      const [lng, lat] = rng.pick([[38.74, 9.03], [-3.7, 40.4], [116.4, 39.9], [0, 0], [5, 5]]);
      const d = rng.int(0, 3) / 10;
      const geometry = rng.chance(0.5)
        ? { type: 'Point', coordinates: [lng + d, lat - d] }
        : { type: 'Polygon', coordinates: [[[lng, lat], [lng + d + 0.1, lat], [lng + d + 0.1, lat + 0.1], [lng, lat + 0.1], [lng, lat]]] };
      return normalizeGeoValue(rng.chance(0.3) ? { geometry, label: 'Parcel' } : { geometry });
    }
    case 'location':
      return { address: `${rng.int(1, 99)} ${rng.pick(['Main St', 'main st', 'Élan Ave', 'Zoo Rd'])}` };
    case 'number': {
      const n = rng.pick([rng.int(-20, 20), rng.int(-1000, 1000) / 8, numberSamples[0] ?? 3, 0, 1e6 + 0.5]);
      numberSamples.push(n);
      return { number: n };
    }
    case 'rating':
      return { rating: rng.int(1, 5) };
    case 'checkbox':
      return rng.chance(0.5) ? { checked: true } : undefined;
    case 'files': {
      const n = rng.int(0, 3);
      return n ? { fileIds: Array.from({ length: n }, () => rng.uuid()) } : undefined;
    }
    case 'currency': {
      const amount = rng.pick(['0.00', '12.50', '-3.25', '1000000.00', '0.10', '99999999999.99', `${rng.int(-500, 500)}.${rng.int(10, 99)}`]);
      numberSamples.push(Number(amount));
      return { amount, currency: rng.pick(['ETB', 'ETB', 'USD']) };
    }
    case 'approval': {
      const state = rng.pick(['not_started', 'pending', 'pending', 'approved', 'rejected']);
      const pending = state === 'pending';
      return {
        state,
        step: state === 'not_started' ? null : rng.int(0, 2),
        round: state === 'not_started' ? rng.int(0, 1) : rng.int(1, 3),
        awaitingUserIds: pending ? rng.subset(userIds, 2) : [],
        awaitingTeamIds: pending && rng.chance(0.3) ? [rng.uuid()] : [],
        rounds: [],
      };
    }
    default:
      // item_id, creation_log, last_updated, auto_number: derived, never stored.
      return undefined;
  }
}

async function insertRows(table: string, cols: string[], rows: unknown[][]): Promise<void> {
  const chunk = Math.floor(30_000 / cols.length);
  for (let i = 0; i < rows.length; i += chunk) {
    const part = rows.slice(i, i + chunk);
    const params: unknown[] = [];
    const tuples = part.map((row) => `(${row.map((v) => `$${params.push(v)}`).join(', ')})`);
    await db().query(`insert into ${table} (${cols.join(', ')}) values ${tuples.join(', ')}`, params);
  }
}
