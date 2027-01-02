import { describe, expect, it } from 'vitest';
import { parseBlocks } from './blocks';

describe('document blocks', () => {
  it('fills in missing text and drops unknown keys', () => {
    expect(parseBlocks([{ id: 'a', type: 'divider', evil: 1 }])).toEqual([{ id: 'a', type: 'divider', text: '' }]);
  });

  it('refuses unknown types, board blocks without a board and oversized documents', () => {
    expect(() => parseBlocks([{ id: 'a', type: 'html', text: '<b>' }])).toThrow(/type/);
    expect(() => parseBlocks([{ id: 'a', type: 'board' }])).toThrow(/boardId/);
    const long = Array.from({ length: 60 }, (_, i) => ({ id: `${i}`, type: 'paragraph', text: 'x'.repeat(19_000) }));
    expect(() => parseBlocks(long)).toThrow(/too long/);
  });
});
