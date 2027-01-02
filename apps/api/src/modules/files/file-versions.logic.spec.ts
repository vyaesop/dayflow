import { Readable } from 'node:stream';
import { describe, expect, it } from 'vitest';
import { redactEventPayload } from '../access/column-permissions';
import { matchesTrigger } from '../automations/automation-logic';
import { mapDomainEvent } from '../platform/webhooks/webhook-events';
import type { DomainEvent } from '../events/event-types';
import {
  isLockActive,
  lockedByOther,
  lockExpiry,
  nextVersionNumber,
  normalizeChangeNote,
  sha256Hex,
  sha256OfStream,
  versionDeleteDenial,
  versionObjectKey,
} from './file-versions.logic';

describe('version numbering', () => {
  it('starts at 1 and continues past the highest number, even with gaps from deletes', () => {
    expect(nextVersionNumber([])).toBe(1);
    expect(nextVersionNumber([1, 2, 3])).toBe(4);
    expect(nextVersionNumber([4, 1])).toBe(5);
  });

  it('normalizes change notes', () => {
    expect(normalizeChangeNote('  revised setbacks ')).toBe('revised setbacks');
    expect(normalizeChangeNote('   ')).toBeNull();
    expect(normalizeChangeNote(undefined)).toBeNull();
    expect(() => normalizeChangeNote('x'.repeat(1001))).toThrow(/1000/);
  });

  it('keys versions under the file, with a sanitized extension', () => {
    expect(versionObjectKey('acc', 'file', 'ver', 'plan "v2".PDF')).toBe('acc/file/v/ver.PDF');
    expect(versionObjectKey('acc', 'file', 'ver', 'noext')).toBe('acc/file/v/ver');
  });
});

describe('checksums', () => {
  const known = 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad'; // sha256("abc")

  it('hashes buffers and streams identically', async () => {
    expect(sha256Hex(Buffer.from('abc'))).toBe(known);
    const streamed = await sha256OfStream(Readable.from([Buffer.from('a'), Buffer.from('bc')]));
    expect(streamed).toEqual({ sha256: known, sizeBytes: 3 });
  });
});

describe('check-out locks', () => {
  const now = new Date('2026-11-15T12:00:00Z');
  const lock = { lockedByUserId: 'bob', lockedAt: now, lockExpiresAt: lockExpiry(now, 30) };

  it('expire after the configured time', () => {
    expect(lock.lockExpiresAt.toISOString()).toBe('2026-11-15T12:30:00.000Z');
    expect(isLockActive(lock, new Date('2026-11-15T12:29:59Z'))).toBe(true);
    expect(isLockActive(lock, new Date('2026-11-15T12:30:00Z'))).toBe(false);
    expect(isLockActive({ lockedByUserId: null, lockedAt: null, lockExpiresAt: null }, now)).toBe(false);
  });

  it('block everyone but the holder while active', () => {
    expect(lockedByOther(lock, 'alice', now)).toBe(true);
    expect(lockedByOther(lock, 'bob', now)).toBe(false);
    expect(lockedByOther(lock, 'alice', new Date('2026-11-15T13:00:00Z'))).toBe(false);
  });
});

describe('deleting versions', () => {
  it('never deletes the current version; otherwise uploader or manager', () => {
    expect(versionDeleteDenial({ isCurrent: true, isUploader: true, isManager: true })).toMatch(/current/);
    expect(versionDeleteDenial({ isCurrent: false, isUploader: true, isManager: false })).toBeNull();
    expect(versionDeleteDenial({ isCurrent: false, isUploader: false, isManager: true })).toBeNull();
    expect(versionDeleteDenial({ isCurrent: false, isUploader: false, isManager: false })).toMatch(/uploader/);
  });
});

describe('version events', () => {
  const payload = {
    fileId: 'f',
    versionId: 'v',
    versionNumber: 2,
    itemId: 'i',
    updateId: null,
    columnId: 'c',
    fileName: 'plan.pdf',
    sizeBytes: 10,
    changeNote: 'secret note',
  };
  const event = { type: 'file.version_added', itemId: 'i', payload } as unknown as DomainEvent;

  it('are redacted when their Files column is hidden', () => {
    expect(redactEventPayload('file.version_added', payload, new Set(['c']))).toEqual({ fileId: 'f', itemId: 'i', columnId: 'c', redacted: true });
    expect(redactEventPayload('file.version_restored', payload, new Set(['other']))).toBe(payload);
  });

  it('map to webhooks and fire the "new version uploaded" trigger', () => {
    expect(mapDomainEvent(event)).toEqual([{ type: 'file.version_added', data: payload }]);
    expect(matchesTrigger({ type: 'file_version_added', config: {} }, event)).toBe(true);
    expect(matchesTrigger({ type: 'file_version_added', config: { columnId: 'c' } }, event)).toBe(true);
    expect(matchesTrigger({ type: 'file_version_added', config: { columnId: 'x' } }, event)).toBe(false);
    expect(matchesTrigger({ type: 'file_version_added', config: {} }, { ...event, type: 'file.version_restored' })).toBe(true);
    expect(matchesTrigger({ type: 'update_posted', config: {} }, event)).toBe(false);
  });
});
