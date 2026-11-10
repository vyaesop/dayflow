import { displayValue, type QueryColumn } from '../boards/view-query';

/**
 * Message templates for notify / create item / create update actions.
 *
 * Placeholders (unknown ones are left as typed, so a literal `{` is safe):
 * - `{item.name}`, `{item.id}` (the item's #serial), `{group.name}`
 * - `{board.name}`
 * - `{column:<columnId>}` — the cell rendered as text (status label, people
 *   names, dates…), empty when the cell is empty
 * - `{user.name}` — the person who triggered the rule (empty for schedules)
 * - `{update.text}` — the posted update, for "when an update is posted"
 */

export type Placeholder =
  | { kind: 'item.name' | 'item.id' | 'group.name' | 'board.name' | 'user.name' | 'update.text'; raw: string }
  | { kind: 'column'; columnId: string; raw: string };

const PLACEHOLDER = /\{(item\.name|item\.id|group\.name|board\.name|user\.name|update\.text|column:([A-Za-z0-9_-]{1,100}))\}/g;

export function placeholdersIn(template: string): Placeholder[] {
  const out: Placeholder[] = [];
  for (const m of template.matchAll(PLACEHOLDER)) {
    if (m[2]) out.push({ kind: 'column', columnId: m[2], raw: m[0] });
    else out.push({ kind: m[1] as Exclude<Placeholder['kind'], 'column'>, raw: m[0] });
  }
  return out;
}

export interface TemplateContext {
  item?: { name: string; serial?: number; values: Record<string, unknown>; createdAt?: string; updatedAt?: string } | null;
  groupName?: string;
  boardName: string;
  columns: QueryColumn[];
  /** userId → display name, for people cells and `{user.name}`. */
  memberNames: Record<string, string>;
  triggerUserId?: string | null;
  updateText?: string;
}

/** Renders a template; the result is trimmed and capped at `maxLength`. */
export function renderTemplate(template: string, ctx: TemplateContext, maxLength = 2_000): string {
  const rendered = template.replace(PLACEHOLDER, (_match, key: string, columnId?: string) => {
    if (columnId) {
      const column = ctx.columns.find((c) => c.id === columnId);
      if (!column || !ctx.item) return '';
      return displayValue(
        column,
        { id: '', name: ctx.item.name, position: 0, values: ctx.item.values, serial: ctx.item.serial, createdAt: ctx.item.createdAt, updatedAt: ctx.item.updatedAt },
        { userId: null, now: new Date(), memberNames: ctx.memberNames },
      );
    }
    switch (key) {
      case 'item.name':
        return ctx.item?.name ?? '';
      case 'item.id':
        return ctx.item?.serial !== undefined ? `#${ctx.item.serial}` : '';
      case 'group.name':
        return ctx.groupName ?? '';
      case 'board.name':
        return ctx.boardName;
      case 'user.name':
        return ctx.triggerUserId ? (ctx.memberNames[ctx.triggerUserId] ?? '') : '';
      case 'update.text':
        return ctx.updateText ?? '';
      default:
        return _match;
    }
  });
  const trimmed = rendered.trim();
  return trimmed.length > maxLength ? `${trimmed.slice(0, maxLength - 1)}…` : trimmed;
}
