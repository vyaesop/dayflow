import { positionBetween, POSITION_STEP } from '../boards/positioning';

/**
 * Backlog rank math. A board-wide fractional rank, independent of an item's
 * group position (the same idea as `positioning.ts`): moving a block of
 * items writes only those rows, spread evenly between their new neighbours.
 * When the gap has collapsed below float precision the whole board is
 * renumbered instead.
 */

const MIN_GAP = 1e-6;

export interface Ranked {
  id: string;
  rank: number;
}

/** `count` ranks evenly spaced strictly between `before` and `after` (null = open end). */
export function ranksBetween(before: number | null, after: number | null, count: number): number[] {
  if (count <= 0) return [];
  if (before === null && after === null) return Array.from({ length: count }, (_, i) => (i + 1) * POSITION_STEP);
  if (after === null) return Array.from({ length: count }, (_, i) => before! + (i + 1) * POSITION_STEP);
  const low = before ?? 0;
  if (count === 1) return [before === null ? after / 2 : positionBetween(before, after)];
  const step = (after - low) / (count + 1);
  return Array.from({ length: count }, (_, i) => low + (i + 1) * step);
}

/** True when `count` items no longer fit between the neighbours at a safe spacing. */
export function needsRankRebalance(before: number | null, after: number | null, count: number): boolean {
  if (after === null) return false;
  const low = before ?? 0;
  return (after - low) / (count + 1) < MIN_GAP;
}

export interface RankPlacement {
  /** Place after this item; `null` = top of the board's ranking. */
  afterId?: string | null;
  /** Place before this item (used when `afterId` is omitted). */
  beforeId?: string | null;
}

/**
 * Plans moving `movingIds` (kept in the given order, contiguous) to a new
 * place in `ordered` (all ranked items of the board, ascending). Returns the
 * rank updates to apply; `rebalanced` means every item was renumbered.
 */
export function planRankMove(
  ordered: readonly Ranked[],
  movingIds: readonly string[],
  placement: RankPlacement,
): { updates: Map<string, number>; rebalanced: boolean } {
  const moving = new Set(movingIds);
  const rest = ordered.filter((r) => !moving.has(r.id));

  let index: number; // insertion index into `rest`
  if (placement.afterId !== undefined) {
    if (placement.afterId === null) index = 0;
    else {
      const at = rest.findIndex((r) => r.id === placement.afterId);
      if (at === -1) throw new Error(`Unknown anchor ${placement.afterId}`);
      index = at + 1;
    }
  } else if (placement.beforeId) {
    const at = rest.findIndex((r) => r.id === placement.beforeId);
    if (at === -1) throw new Error(`Unknown anchor ${placement.beforeId}`);
    index = at;
  } else {
    index = rest.length;
  }

  const before = index > 0 ? rest[index - 1].rank : null;
  const after = index < rest.length ? rest[index].rank : null;
  const updates = new Map<string, number>();

  if (!needsRankRebalance(before, after, movingIds.length)) {
    const ranks = ranksBetween(before, after, movingIds.length);
    movingIds.forEach((id, i) => updates.set(id, ranks[i]));
    return { updates, rebalanced: false };
  }

  const ids = rest.map((r) => r.id);
  ids.splice(index, 0, ...movingIds);
  ids.forEach((id, i) => updates.set(id, (i + 1) * POSITION_STEP));
  return { updates, rebalanced: true };
}
