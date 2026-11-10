import { describe, expect, it } from 'vitest';
import { canonicalJson, decodeCursor, encodeCursor, fingerprint, isKeyValue } from './cursor';

const isAt = (v: unknown): v is { g: string; k: Array<string | number | null> } =>
  !!v && typeof (v as { g?: unknown }).g === 'string' && Array.isArray((v as { k?: unknown }).k);

describe('cursor', () => {
  const query = { boardId: 'b', filters: { conjunction: 'and', rules: [] }, sort: [{ field: 'name', direction: 'asc' }] };

  it('round-trips an opaque, URL-safe token', () => {
    const at = { g: 'group-1', k: ['école', 3.25, null, 'id-9'] };
    const token = encodeCursor(query, at);
    expect(token).toMatch(/^[A-Za-z0-9_-]+$/);
    expect(decodeCursor(token, query, isAt)).toEqual(at);
  });

  it('is bound to the query, regardless of key order', () => {
    const token = encodeCursor(query, { g: 'g', k: [] });
    const reordered = { sort: query.sort, filters: { rules: [], conjunction: 'and' }, boardId: 'b' };
    expect(decodeCursor(token, reordered, isAt)).toEqual({ g: 'g', k: [] });
    expect(() => decodeCursor(token, { ...query, sort: [] }, isAt)).toThrow(/does not belong/);
  });

  it('rejects malformed tokens with a 400', () => {
    for (const bad of ['', 'not a cursor', '!!!', Buffer.from('{"v":2}').toString('base64url'), Buffer.from('[]').toString('base64url')]) {
      expect(() => decodeCursor(bad, query, isAt)).toThrow(/cursor/i);
    }
    const wrongShape = encodeCursor(query, { o: 1 });
    expect(() => decodeCursor(wrongShape, query, isAt)).toThrow(/Malformed/);
  });

  it('fingerprints canonically', () => {
    expect(canonicalJson({ b: 1, a: [{ d: undefined, c: 2 }] })).toBe('{"a":[{"c":2}],"b":1}');
    expect(fingerprint({ a: 1, b: 2 })).toBe(fingerprint({ b: 2, a: 1 }));
    expect(fingerprint({ a: 1 })).not.toBe(fingerprint({ a: 2 }));
  });

  it('accepts only JSON key values', () => {
    expect([null, 'x', 1.5].every(isKeyValue)).toBe(true);
    expect([undefined, Infinity, {}, []].some(isKeyValue)).toBe(false);
  });
});
