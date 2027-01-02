import type { ImportableType } from './coerce';
import type { ColumnMapping, ColumnPreview, ImportMapping } from './mapping';

/**
 * Jira "Export → CSV (all fields)" preset. Jira repeats a header once per
 * value for multi-value fields (`Labels`, `Labels`, `Sprint`, `Sprint`, …);
 * our header de-duplication turns those into `Labels`, `Labels (2)`, … and
 * the preset merges them back.
 *
 * | Jira                         | Dayflow                                        |
 * | ---------------------------- | ---------------------------------------------- |
 * | Summary                      | item name                                      |
 * | Issue key                    | text column "Jira key" (also the parent key)   |
 * | Issue Type                   | status column "Type"                           |
 * | Status                       | status column "Status" (Done/Closed = done)    |
 * | Priority                     | status column "Priority"                       |
 * | Assignee, Reporter           | people columns (matched by name or email)      |
 * | Created, Due date (Due Date) | date columns                                   |
 * | Labels (all of them)         | tags column "Labels"                           |
 * | Sprint (last one)            | the item's group ("Backlog" when empty)        |
 * | Story Points / Story point estimate / Custom field (Story Points) | number column "Story points" |
 * | Parent / Parent id           | Sub-tasks become subitems of their parent; other issue types keep a "Parent" text column |
 * | Description                  | long text                                      |
 */
const JIRA_REQUIRED = ['summary', 'issue key', 'issue type'];

export function isJiraHeaders(headers: string[]): boolean {
  const set = new Set(headers.map((h) => baseHeader(h).toLowerCase()));
  return JIRA_REQUIRED.every((h) => set.has(h));
}

/** `Labels (2)` → `Labels`; `Custom field (Story Points)` stays as is. */
function baseHeader(header: string): string {
  return header.replace(/\s\(\d+\)$/, '').trim();
}

interface FieldSpec {
  match: RegExp;
  title: string;
  type: ImportableType;
  /** Merge every column with the same base header. */
  multi?: boolean;
}

const FIELDS: FieldSpec[] = [
  { match: /^issue key$/i, title: 'Jira key', type: 'text' },
  { match: /^issue type$/i, title: 'Type', type: 'status' },
  { match: /^status$/i, title: 'Status', type: 'status' },
  { match: /^priority$/i, title: 'Priority', type: 'status' },
  { match: /^assignee$/i, title: 'Assignee', type: 'people' },
  { match: /^reporter$/i, title: 'Reporter', type: 'people' },
  { match: /^created$/i, title: 'Created', type: 'date' },
  { match: /^due ?date$/i, title: 'Due date', type: 'date' },
  { match: /^labels$/i, title: 'Labels', type: 'tags', multi: true },
  { match: /^(story points|story point estimate|custom field \(story points\)|custom field \(story point estimate\))$/i, title: 'Story points', type: 'number' },
  { match: /^description$/i, title: 'Description', type: 'long_text' },
  { match: /^components?$/i, title: 'Components', type: 'tags', multi: true },
  { match: /^resolved$/i, title: 'Resolved', type: 'date' },
];

export function jiraMapping(headers: string[], columns: ColumnPreview[]): Omit<ImportMapping, 'target'> {
  const bases = headers.map(baseHeader);
  const find = (re: RegExp) => bases.findIndex((h) => re.test(h));
  const all = (re: RegExp) => bases.flatMap((h, i) => (re.test(h) ? [i] : []));

  const nameColumn = Math.max(0, find(/^summary$/i));
  const keyIdx = find(/^issue key$/i);
  const idIdx = find(/^issue id$/i);
  const typeIdx = find(/^issue type$/i);
  const parentIdx = find(/^(parent|parent id)$/i);
  const parentKeyIdx = find(/^parent key$/i);
  const sprintIdxs = all(/^sprint$/i);

  // Newer exports put the numeric parent *id* in "Parent"; older ones a key.
  const parentSamples = parentIdx >= 0 ? columns[parentIdx]?.samples ?? [] : [];
  const parentHoldsIds = parentSamples.length > 0 && parentSamples.every((s) => /^\d+$/.test(s));
  const parentColumn = parentKeyIdx >= 0 ? parentKeyIdx : parentIdx >= 0 ? parentIdx : null;
  const keyColumn = parentColumn === parentIdx && parentHoldsIds && idIdx >= 0 ? idIdx : keyIdx >= 0 ? keyIdx : null;

  const used = new Set<number>([nameColumn, ...sprintIdxs]);
  const mapped: ColumnMapping[] = [];
  for (const spec of FIELDS) {
    const indexes = all(spec.match).filter((i) => !used.has(i));
    if (indexes.length === 0) continue;
    const [first, ...rest] = indexes;
    indexes.forEach((i) => used.add(i));
    mapped.push({
      index: first,
      action: 'create',
      type: spec.type,
      title: spec.title,
      ...(spec.multi && rest.length ? { mergeIndexes: rest } : {}),
    });
  }
  // A plain "Parent" text column for non-subtask children (stories under epics).
  if (parentColumn !== null && !used.has(parentColumn)) {
    used.add(parentColumn);
    mapped.push({ index: parentColumn, action: 'create', type: 'text', title: 'Parent' });
  }
  for (const c of columns) if (!used.has(c.index)) mapped.push({ index: c.index, action: 'skip' });
  mapped.sort((a, b) => a.index - b.index);

  return {
    nameColumn,
    groupColumns: sprintIdxs,
    defaultGroup: 'Backlog',
    parentColumn,
    keyColumn,
    subitemFilter: typeIdx >= 0 ? { column: typeIdx, values: ['Sub-task', 'Subtask', 'Sub-Task'] } : null,
    dateOrder: 'auto',
    columns: mapped,
  };
}
