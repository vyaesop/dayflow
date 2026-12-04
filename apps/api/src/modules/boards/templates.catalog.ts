/**
 * Board template catalog.
 *
 * The built-in blueprints are template packs shipped with the API
 * (`apps/api/packs/template-*.json`, see docs/api/solution-packs.md), so they
 * version with it and use the same format as every other pack. The
 * `templates` table holds account-authored templates ("Save as template").
 */
import type { AgileBlueprint } from '../agile/agile-blueprint';
import { builtInTemplates } from '../packs/pack-catalog';

export interface TemplateColumn {
  type: string;
  title: string;
  settings?: Record<string, unknown>;
  /** `items` (default) or `subitems`. */
  scope?: 'items' | 'subitems';
  /**
   * Template-local id of the column: what other columns' settings (formula
   * refs, mirror, progress, dependency) use to reference it. Saved templates
   * use the source column id, pack templates the pack key. Remapped to the
   * new column ids when a board is created (no key = settings kept verbatim).
   */
  key?: string;
}

export interface TemplateItem {
  name: string;
  group: number;
  /** Cell values keyed by column title, resolved to column ids at apply time. */
  cells?: Record<string, unknown>;
}

export interface TemplateGroup {
  title: string;
  color: string;
}

export interface BoardTemplate {
  key: string;
  name: string;
  description: string;
  icon: string;
  accentColor: string;
  columns: TemplateColumn[];
  groups: TemplateGroup[];
  items: TemplateItem[];
  /** Agile setup (workflows, item types, sprints, estimate field) by column title. */
  agile?: AgileBlueprint;
  /** Template-local id of the source board (a self-connected board connects to the new board). */
  boardKey?: string;
}

/** The built-in templates, in gallery order. */
export function boardTemplates(): BoardTemplate[] {
  return builtInTemplates();
}

export function findTemplate(key: string): BoardTemplate | undefined {
  return boardTemplates().find((t) => t.key === key);
}

/** Maps an onboarding `workCategory` answer to the template to seed. */
export function templateForWorkCategory(workCategory: string | null | undefined): BoardTemplate {
  const direct = workCategory ? findTemplate(workCategory) : undefined;
  return direct ?? findTemplate('task_management')!;
}

/** Gallery view — the blueprint bodies are omitted. */
export function templateGallery() {
  return boardTemplates().map((t) => ({
    key: t.key,
    name: t.name,
    description: t.description,
    icon: t.icon,
    accentColor: t.accentColor,
    columnCount: t.columns.length,
    groupCount: t.groups.length,
    itemCount: t.items.length,
  }));
}
