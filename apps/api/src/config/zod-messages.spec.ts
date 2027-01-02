import { describe, expect, it } from 'vitest';
import { z } from 'zod';
import './env';

const message = (schema: z.ZodType, value: unknown) => schema.safeParse(value).error?.issues[0].message;

describe('validation messages', () => {
  it('are worded for people', () => {
    expect(message(z.string(), undefined)).toBe('is required');
    expect(message(z.string().min(1), '')).toBe('must have at least 1 character');
    expect(message(z.string().max(2), 'abc')).toBe('must have at most 2 characters');
    expect(message(z.array(z.string()).min(2), [])).toBe('must have at least 2 entries');
    expect(message(z.number().max(3), 4)).toBe('must be at most 3');
    expect(message(z.number().positive(), 0)).toBe('must be more than 0');
    expect(message(z.number().int(), 1.5)).toBe('must be a whole number');
    expect(message(z.enum(['a', 'b']), 'c')).toBe('must be one of a, b');
  });

  it('leave a message set on the schema alone', () => {
    expect(message(z.string().min(1, 'pick a name'), '')).toBe('pick a name');
  });
});
