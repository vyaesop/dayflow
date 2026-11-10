import { describe, expect, it } from 'vitest';
import {
  boardCapabilities,
  decideWrite,
  effectiveBoardRole,
  maxBoardRole,
  peopleValueAssigns,
  PERMISSION_MODES,
  type AccountRole,
  type BoardRole,
  type PermissionMode,
  type WriteAction,
} from './permissions';

const ME = '11111111-1111-4111-8111-111111111111';
const OTHER = '22222222-2222-4222-8222-222222222222';
const TEAM = '33333333-3333-4333-8333-333333333333';

describe('maxBoardRole', () => {
  it('picks the highest role and ignores gaps', () => {
    expect(maxBoardRole([])).toBeNull();
    expect(maxBoardRole([null, undefined])).toBeNull();
    expect(maxBoardRole(['viewer', 'member'])).toBe('member');
    expect(maxBoardRole(['member', null, 'owner', 'viewer'])).toBe('owner');
  });
});

describe('effectiveBoardRole', () => {
  const role = (accountRole: AccountRole, boardType: 'main' | 'private' | 'shareable', directRole: BoardRole | null, teamRoles: BoardRole[] = []) =>
    effectiveBoardRole({ accountRole, boardType, directRole, teamRoles });

  it('treats account admins as owners everywhere', () => {
    expect(role('admin', 'private', null)).toBe('owner');
    expect(role('admin', 'main', 'viewer')).toBe('owner');
  });

  it('is the max of the direct role and every team role', () => {
    expect(role('member', 'private', 'viewer', ['member'])).toBe('member');
    expect(role('member', 'private', 'member', ['viewer'])).toBe('member');
    expect(role('member', 'private', null, ['viewer', 'owner'])).toBe('owner');
    expect(role('member', 'private', 'owner', ['viewer'])).toBe('owner');
  });

  it('gives main-board members an implicit member role, overridden by any explicit one', () => {
    expect(role('member', 'main', null)).toBe('member');
    expect(role('member', 'main', 'viewer')).toBe('viewer');
    expect(role('member', 'main', null, ['viewer'])).toBe('viewer');
    expect(role('member', 'main', 'viewer', ['owner'])).toBe('owner');
  });

  it('has no role on restricted boards without a membership', () => {
    expect(role('member', 'private', null)).toBeNull();
    expect(role('member', 'shareable', null)).toBeNull();
  });

  it('clamps read-only account roles to viewer', () => {
    expect(role('viewer', 'main', null)).toBe('viewer');
    expect(role('viewer', 'private', 'owner')).toBe('viewer');
    expect(role('viewer', 'private', null, ['member'])).toBe('viewer');
    expect(role('guest', 'shareable', 'member')).toBe('viewer');
  });

  it('never lets guests reach boards implicitly or via teams on non-shareable boards', () => {
    expect(role('guest', 'main', null)).toBeNull();
    expect(role('guest', 'private', null, ['owner'])).toBeNull();
    expect(role('guest', 'main', null, ['member'])).toBeNull();
    expect(role('guest', 'shareable', null, ['member'])).toBe('viewer');
  });
});

describe('decideWrite', () => {
  const decide = (
    mode: PermissionMode,
    action: WriteAction,
    options: { accountRole?: AccountRole; role?: BoardRole | null; isAssigned?: boolean } = {},
  ) =>
    decideWrite({
      accountRole: options.accountRole ?? 'member',
      role: options.role === undefined ? 'member' : options.role,
      mode,
      action,
      isAssigned: options.isAssigned,
    });
  const allowed = (...args: Parameters<typeof decide>) => decide(...args).allowed;
  const code = (...args: Parameters<typeof decide>) => {
    const d = decide(...args);
    return d.allowed ? null : d.code;
  };
  const ACTIONS: WriteAction[] = ['structure', 'create_item', 'edit_item', 'post_update', 'precheck'];

  it('refuses read-only account roles before anything else', () => {
    for (const mode of PERMISSION_MODES) {
      for (const action of ACTIONS) {
        expect(code(mode, action, { accountRole: 'viewer', role: 'owner' })).toBe('account_read_only');
        expect(code(mode, action, { accountRole: 'guest', role: 'viewer' })).toBe('account_read_only');
      }
    }
  });

  it('never limits board owners or account admins, whatever the mode', () => {
    for (const mode of PERMISSION_MODES) {
      for (const action of ACTIONS) {
        expect(allowed(mode, action, { role: 'owner' })).toBe(true);
        expect(allowed(mode, action, { accountRole: 'admin', role: null })).toBe(true);
        expect(allowed(mode, action, { accountRole: 'admin', role: 'viewer', isAssigned: false })).toBe(true);
      }
    }
  });

  it('keeps board viewers (and people with no role) read-only', () => {
    for (const mode of PERMISSION_MODES) {
      for (const action of ACTIONS) {
        expect(code(mode, action, { role: 'viewer' })).toBe('board_viewer');
        expect(code(mode, action, { role: null })).toBe('board_viewer');
      }
    }
  });

  it('edit_everything: members do anything', () => {
    for (const action of ACTIONS) expect(allowed('edit_everything', action)).toBe(true);
  });

  it('edit_content: items and values yes, structure no', () => {
    expect(code('edit_content', 'structure')).toBe('board_structure_locked');
    expect(allowed('edit_content', 'create_item')).toBe(true);
    expect(allowed('edit_content', 'edit_item')).toBe(true);
    expect(allowed('edit_content', 'edit_item', { isAssigned: false })).toBe(true);
    expect(allowed('edit_content', 'post_update')).toBe(true);
    expect(allowed('edit_content', 'precheck')).toBe(true);
  });

  it('edit_assigned_rows: only assigned items, no new items, no structure', () => {
    expect(code('edit_assigned_rows', 'structure')).toBe('board_structure_locked');
    expect(code('edit_assigned_rows', 'create_item')).toBe('board_assigned_rows_only');
    expect(code('edit_assigned_rows', 'edit_item', { isAssigned: false })).toBe('board_assigned_rows_only');
    expect(code('edit_assigned_rows', 'edit_item')).toBe('board_assigned_rows_only');
    expect(allowed('edit_assigned_rows', 'edit_item', { isAssigned: true })).toBe(true);
    expect(allowed('edit_assigned_rows', 'post_update')).toBe(true);
    expect(allowed('edit_assigned_rows', 'precheck')).toBe(true);
  });

  it('view_only: members may only write updates', () => {
    for (const action of ['structure', 'create_item', 'edit_item', 'precheck'] as WriteAction[]) {
      expect(code('view_only', action, { isAssigned: true })).toBe('board_view_only');
    }
    expect(allowed('view_only', 'post_update')).toBe(true);
  });

  it('explains every refusal with a message', () => {
    const d = decide('view_only', 'edit_item');
    expect(d.allowed).toBe(false);
    if (!d.allowed) expect(d.message).toMatch(/view-only/);
  });
});

describe('boardCapabilities', () => {
  it('summarises the mode for a member', () => {
    expect(boardCapabilities('member', 'member', 'edit_assigned_rows')).toEqual({
      canEditStructure: false,
      canCreateItems: false,
      canEditItems: true,
      canEditAllItems: false,
      canPostUpdates: true,
      canManage: false,
    });
    expect(boardCapabilities('member', 'member', 'view_only')).toMatchObject({ canEditItems: false, canPostUpdates: true });
    expect(boardCapabilities('member', 'owner', 'view_only')).toMatchObject({ canEditAllItems: true, canManage: true });
    expect(boardCapabilities('viewer', 'viewer', 'edit_everything')).toMatchObject({ canEditItems: false, canPostUpdates: false });
  });
});

describe('peopleValueAssigns', () => {
  it('matches the user directly or through a team', () => {
    expect(peopleValueAssigns({ userIds: [ME] }, ME, [])).toBe(true);
    expect(peopleValueAssigns({ userIds: [OTHER] }, ME, [])).toBe(false);
    expect(peopleValueAssigns({ userIds: [], teamIds: [TEAM] }, ME, [TEAM])).toBe(true);
    expect(peopleValueAssigns({ userIds: [], teamIds: [TEAM] }, ME, [])).toBe(false);
    expect(peopleValueAssigns(null, ME, [TEAM])).toBe(false);
    expect(peopleValueAssigns({ userIds: 'nope' }, ME, [])).toBe(false);
  });
});
