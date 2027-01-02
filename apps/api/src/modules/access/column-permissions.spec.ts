import { BadRequestException } from '@nestjs/common';
import { describe, expect, it } from 'vitest';
import {
  canEditColumn,
  canViewColumn,
  hiddenColumnIdsFor,
  normalizeColumnPermissions,
  redactActivityPayload,
  redactEventPayload,
  redactItem,
  stripHiddenValues,
  type ColumnViewer,
} from './column-permissions';

const ME = '11111111-1111-4111-8111-111111111111';
const OTHER = '22222222-2222-4222-8222-222222222222';
const TEAM = '33333333-3333-4333-8333-333333333333';

const me = (overrides: Partial<ColumnViewer> = {}): ColumnViewer => ({ userId: ME, teamIds: [], isManager: false, ...overrides });

describe('normalizeColumnPermissions', () => {
  it('returns null for no restrictions', () => {
    expect(normalizeColumnPermissions(null)).toBeNull();
    expect(normalizeColumnPermissions(undefined)).toBeNull();
    expect(normalizeColumnPermissions({})).toBeNull();
    expect(normalizeColumnPermissions({ edit: null, view: null })).toBeNull();
  });

  it('canonicalises targets: defaults, de-duplication, lower-case ids', () => {
    expect(normalizeColumnPermissions({ edit: { userIds: [ME, ME.toUpperCase()] } })).toEqual({
      edit: { userIds: [ME], teamIds: [] },
      view: null,
    });
    expect(normalizeColumnPermissions({ view: { teamIds: [TEAM] }, edit: {} })).toEqual({
      edit: { userIds: [], teamIds: [] },
      view: { userIds: [], teamIds: [TEAM] },
    });
  });

  it('is strict about shape', () => {
    expect(() => normalizeColumnPermissions([])).toThrow(BadRequestException);
    expect(() => normalizeColumnPermissions({ admin: {} })).toThrow(/not a known field/);
    expect(() => normalizeColumnPermissions({ edit: { userIds: [ME], owners: true } })).toThrow(/not a known field/);
    expect(() => normalizeColumnPermissions({ edit: { userIds: 'x' } })).toThrow(/must be an array/);
    expect(() => normalizeColumnPermissions({ edit: { userIds: ['not-an-id'] } })).toThrow(/must contain ids/);
    expect(() => normalizeColumnPermissions({ view: 'everyone' })).toThrow(/object or null/);
  });
});

describe('canViewColumn / canEditColumn', () => {
  const editOnly = { edit: { userIds: [OTHER], teamIds: [TEAM] }, view: null };
  const viewRestricted = { edit: null, view: { userIds: [OTHER], teamIds: [TEAM] } };

  it('allows everything on unrestricted columns', () => {
    expect(canViewColumn(null, me())).toBe(true);
    expect(canEditColumn(null, me())).toBe(true);
  });

  it('restricts editing to listed people and teams', () => {
    expect(canViewColumn(editOnly, me())).toBe(true);
    expect(canEditColumn(editOnly, me())).toBe(false);
    expect(canEditColumn(editOnly, me({ userId: OTHER }))).toBe(true);
    expect(canEditColumn(editOnly, me({ teamIds: [TEAM] }))).toBe(true);
  });

  it('hides restricted columns, and what you cannot see you cannot edit', () => {
    expect(canViewColumn(viewRestricted, me())).toBe(false);
    expect(canEditColumn(viewRestricted, me())).toBe(false);
    expect(canViewColumn(viewRestricted, me({ teamIds: [TEAM] }))).toBe(true);
    expect(canEditColumn(viewRestricted, me({ teamIds: [TEAM] }))).toBe(true);
  });

  it('always lets board owners and admins through', () => {
    const lockedDown = { edit: { userIds: [], teamIds: [] }, view: { userIds: [], teamIds: [] } };
    expect(canViewColumn(lockedDown, me({ isManager: true }))).toBe(true);
    expect(canEditColumn(lockedDown, me({ isManager: true }))).toBe(true);
    expect(canEditColumn(lockedDown, me())).toBe(false);
  });

  it('fails closed on a malformed stored value', () => {
    expect(canViewColumn({ view: 'garbage' }, me())).toBe(false);
    expect(canViewColumn({ view: 'garbage' }, me({ isManager: true }))).toBe(true);
  });
});

describe('read-side stripping', () => {
  const hidden = new Set(['c-secret']);

  it('computes the hidden set for a viewer', () => {
    const cols = [
      { id: 'c-open', permissions: null },
      { id: 'c-secret', permissions: { view: { userIds: [OTHER] } } },
      { id: 'c-team', permissions: { view: { teamIds: [TEAM] } } },
    ];
    expect([...hiddenColumnIdsFor(cols, me({ teamIds: [TEAM] }))]).toEqual(['c-secret']);
    expect(hiddenColumnIdsFor(cols, me({ isManager: true })).size).toBe(0);
  });

  it('strips values without copying when nothing is hidden', () => {
    const values = { 'c-open': { text: 'a' }, 'c-secret': { number: 9 } };
    expect(stripHiddenValues(values, new Set())).toBe(values);
    expect(stripHiddenValues(values, hidden)).toEqual({ 'c-open': { text: 'a' } });
  });

  it('strips items and their subitems', () => {
    const item = {
      id: 'i',
      values: { 'c-secret': { number: 1 }, 'c-open': { text: 'x' } },
      subitems: [{ id: 's', values: { 'c-secret': { number: 2 } }, subitems: [] }],
    };
    expect(redactItem(item, hidden)).toEqual({
      id: 'i',
      values: { 'c-open': { text: 'x' } },
      subitems: [{ id: 's', values: {}, subitems: [] }],
    });
  });

  it('blanks hidden cells in events instead of dropping them (seq stays gapless)', () => {
    const changed = { itemId: 'i', columnId: 'c-secret', columnType: 'number', value: { number: 5 }, previous: { number: 4 }, version: 3 };
    expect(redactEventPayload('cell.changed', changed, hidden)).toEqual({ ...changed, value: null, previous: null, redacted: true });
    const visible = { ...changed, columnId: 'c-open' };
    expect(redactEventPayload('cell.changed', visible, hidden)).toBe(visible);
    expect(
      redactEventPayload('item.created', { groupId: 'g', item: { values: { 'c-secret': 1, 'c-open': 2 }, subitems: [] } }, hidden),
    ).toEqual({ groupId: 'g', item: { values: { 'c-open': 2 }, subitems: [] } });
    expect(redactEventPayload('column.updated', { columnId: 'c-secret', patch: { title: 'Salary' } }, hidden)).toEqual({
      columnId: 'c-secret',
      patch: {},
      redacted: true,
    });
    const other = { itemId: 'i' };
    expect(redactEventPayload('item.updated', other, hidden)).toBe(other);
  });

  it('keeps only identifiers of hidden activity', () => {
    expect(redactActivityPayload({ columnId: 'c-secret', columnTitle: 'Salary', from: 1, to: 2 }, hidden)).toEqual({
      columnId: 'c-secret',
      redacted: true,
    });
    const visible = { columnId: 'c-open', from: 1 };
    expect(redactActivityPayload(visible, hidden)).toBe(visible);
  });
});
