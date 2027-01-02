import { z } from 'zod';

/**
 * Validation messages reach people as they are ("name: must have at least 1
 * character"), and zod's own wording ("Too small: expected string to have >=1
 * characters") is written for developers. Loaded for its side effect by
 * `config/env.ts`, which every process imports. Messages set on a schema win.
 */
const plural = (n: number | bigint, unit: string) => `${n} ${unit}${Number(n) === 1 ? '' : 's'}`;

export function plainMessage(issue: z.core.$ZodRawIssue): string | undefined {
  switch (issue.code) {
    case 'invalid_type':
      if (issue.input === undefined) return 'is required';
      if (issue.expected === 'int') return 'must be a whole number';
      return undefined;
    case 'too_small':
    case 'too_big': {
      const [limit, words] =
        issue.code === 'too_small'
          ? [issue.minimum, issue.inclusive === false ? 'more than' : 'at least']
          : [issue.maximum, issue.inclusive === false ? 'less than' : 'at most'];
      if (issue.origin === 'string') return `must have ${words} ${plural(limit, 'character')}`;
      if (issue.origin === 'array' || issue.origin === 'set') return `must have ${words} ${plural(limit, 'entry').replace('entrys', 'entries')}`;
      if (issue.origin === 'number' || issue.origin === 'int') return `must be ${words} ${limit}`;
      return undefined;
    }
    case 'invalid_value':
      return issue.values.length > 1 ? `must be one of ${issue.values.map(String).join(', ')}` : undefined;
    default:
      return undefined;
  }
}

z.config({ customError: plainMessage });
