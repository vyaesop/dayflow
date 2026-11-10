import { BadRequestException } from '@nestjs/common';

/**
 * Item types (Epic, Story, Task, Bug, …) are a board-level setting. Each type
 * may require columns: setting an item to that type, creating an item with
 * it, or clearing one of those cells later is refused while a required cell
 * is empty. Items that already miss a required cell when the rule is added
 * are grandfathered (not blocked) and reported as flagged.
 */

export interface ItemTypeDef {
  id: string;
  name: string;
  icon: string;
  color: string;
  requiredColumnIds: string[];
}

const COLORS = ['blue', 'purple', 'green', 'pink', 'amber', 'red', 'teal', 'indigo', 'grey'];
const ICON = /^[a-z0-9_-]{1,40}$/;
const TYPE_ID = /^[A-Za-z0-9_-]{1,40}$/;

export function normalizeItemTypes(raw: unknown, boardColumnIds: ReadonlySet<string>): ItemTypeDef[] {
  if (!Array.isArray(raw)) throw new BadRequestException('itemTypes must be an array');
  if (raw.length > 30) throw new BadRequestException('A board may have at most 30 item types');
  const seen = new Set<string>();
  return raw.map((entry, index) => {
    if (typeof entry !== 'object' || entry === null) throw new BadRequestException(`itemTypes[${index}] must be an object`);
    const t = entry as Record<string, unknown>;
    const id = typeof t.id === 'string' ? t.id.trim() : '';
    if (!TYPE_ID.test(id) || seen.has(id)) throw new BadRequestException(`itemTypes[${index}].id must be a unique slug`);
    seen.add(id);
    const name = typeof t.name === 'string' ? t.name.trim() : '';
    if (!name || name.length > 60) throw new BadRequestException(`itemTypes[${index}].name must be 1..60 characters`);
    const icon = typeof t.icon === 'string' && ICON.test(t.icon) ? t.icon : 'task';
    const color = typeof t.color === 'string' && COLORS.includes(t.color) ? t.color : 'grey';
    const required = Array.isArray(t.requiredColumnIds) ? [...new Set(t.requiredColumnIds)] : [];
    for (const columnId of required) {
      if (typeof columnId !== 'string' || !boardColumnIds.has(columnId)) {
        throw new BadRequestException(`itemTypes[${index}].requiredColumnIds: unknown column "${String(columnId)}"`);
      }
    }
    return { id, name, icon, color, requiredColumnIds: required as string[] };
  });
}

/** Required columns of `type` that are empty on the item. */
export function missingRequiredColumns(type: ItemTypeDef | undefined, filledColumnIds: ReadonlySet<string>): string[] {
  if (!type) return [];
  return type.requiredColumnIds.filter((id) => !filledColumnIds.has(id));
}

/** Matches a type across boards by name (move to board), case-insensitively. */
export function matchTypeByName(sourceTypes: ItemTypeDef[], targetTypes: ItemTypeDef[], typeId: string): string | null {
  const source = sourceTypes.find((t) => t.id === typeId);
  if (!source) return null;
  const name = source.name.trim().toLowerCase();
  return targetTypes.find((t) => t.name.trim().toLowerCase() === name)?.id ?? null;
}
