import { normalizeConnectBoardsSettings } from '../../relations/settings';
import { linkBacked } from './links';

/** Links to items on other boards (settings: `boardIds`, optional two-way pairing). */
export const connectBoardsType = linkBacked('connect_boards', {
  defaultSettings: () => ({ boardIds: [] }),
  normalizeSettings: (input) => normalizeConnectBoardsSettings(input),
  transfer: {
    // Links move with the item (relations/relations-transfer.ts).
    mapped: true,
    remapSettings(raw, _columnIdMap, boardIdMap) {
      const s = typeof raw === 'object' && raw !== null ? { ...(raw as Record<string, unknown>) } : {};
      if (Array.isArray(s.boardIds)) s.boardIds = (s.boardIds as string[]).map((id) => boardIdMap.get(id) ?? id);
      delete s.pairedColumnId;
      delete s.twoWay;
      return s;
    },
  },
});
