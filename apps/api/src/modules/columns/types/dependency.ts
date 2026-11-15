import { normalizeDependencySettings } from '../../relations/settings';
import { linkBacked } from './links';

/** Blocked-by links between items of one board (settings: `mode`, `dateColumnId`). */
export const dependencyType = linkBacked('dependency', {
  defaultSettings: () => ({ mode: 'flexible' }),
  normalizeSettings: (input) => normalizeDependencySettings(input),
  transfer: {
    // Dependencies are board-internal; they never follow an item to another board.
    mapped: false,
    remapSettings(raw, columnIdMap) {
      const s = typeof raw === 'object' && raw !== null ? { ...(raw as Record<string, unknown>) } : {};
      if (typeof s.dateColumnId === 'string') s.dateColumnId = columnIdMap.get(s.dateColumnId) ?? s.dateColumnId;
      return s;
    },
  },
});
