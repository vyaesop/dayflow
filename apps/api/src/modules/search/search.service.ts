import { Inject, Injectable } from '@nestjs/common';
import { and, desc, eq, ilike, isNotNull, isNull, or, sql, type SQL } from 'drizzle-orm';
import { alias } from 'drizzle-orm/pg-core';
import { Database, DRIZZLE } from '../../db/db.module';
import { boardIsLive, itemIsLive } from '../../db/live';
import {
  accountMembers,
  boards,
  columns,
  columnValues,
  files,
  groups,
  items,
  updates,
  userProfiles,
  users,
  workspaces,
} from '../../db/schema';
import type { AuthContext } from '../../common/auth-context';
import { columnTypes } from '../columns/registry';
import { BoardAccessService } from '../access/board-access.service';
import type { SearchType } from '../query/dto/query.dto';
import { HL_START, HL_STOP, parseSearchQuery, prefixLexeme, toHighlight, type Highlight } from './search-text';

export interface SearchResults {
  boards: Array<{ id: string; name: string; workspaceName: string }>;
  items: Array<{ id: string; name: string; boardId: string; boardName: string; groupTitle: string; groupColor: string }>;
}

export interface FullSearchOptions {
  q: string;
  types?: SearchType[];
  boardIds?: string[];
  workspaceIds?: string[];
  boardTypes?: Array<'main' | 'shareable' | 'private'>;
  includeArchived?: boolean;
  limit?: number;
}

export interface ItemHit {
  id: string;
  name: string;
  boardId: string;
  boardName: string;
  groupId: string;
  groupTitle: string;
  groupColor: string;
  parentItemId: string | null;
  archived: boolean;
  rank: number;
  highlight: Highlight;
  /** Set when the hit is in a text/long-text cell rather than the name. */
  cell: { columnId: string; columnTitle: string; snippet: Highlight } | null;
}

export interface FullSearchResults {
  query: string;
  boards: Array<{
    id: string;
    name: string;
    type: string;
    workspaceId: string;
    workspaceName: string;
    archived: boolean;
    rank: number;
    highlight: Highlight;
    /** Matched passage of the description, when it matched there. */
    snippet: Highlight | null;
  }>;
  items: ItemHit[];
  updates: Array<{
    id: string;
    itemId: string | null;
    itemName: string | null;
    boardId: string;
    boardName: string;
    authorUserId: string;
    authorName: string | null;
    createdAt: string;
    rank: number;
    snippet: Highlight;
  }>;
  files: Array<{
    id: string;
    fileName: string;
    mimeType: string;
    itemId: string | null;
    itemName: string | null;
    updateId: string | null;
    boardId: string;
    boardName: string;
    createdAt: string;
    rank: number;
    highlight: Highlight;
  }>;
  people: Array<{
    userId: string;
    fullName: string;
    email: string;
    avatarUrl: string | null;
    rank: number;
    highlight: Highlight;
  }>;
}

/**
 * Column types whose cells full-text search reads (`searchKey: 'text'` on the
 * type definition), as constant SQL literals so the plan matches the partial
 * GIN index on `value ->> 'text'`.
 */
const SEARCHABLE_TYPES = sql.raw(
  columnTypes
    .ids((d) => d.searchKey === 'text')
    .map((t) => `'${t}'`)
    .join(', '),
);

const ALL_TYPES: SearchType[] = ['boards', 'items', 'cells', 'updates', 'files', 'people'];
/** Names: mark every hit. */
const NAME_HEADLINE = `StartSel=${HL_START}, StopSel=${HL_STOP}, HighlightAll=true`;
/** Long text: up to two fragments around the hits. */
const SNIPPET_HEADLINE = `StartSel=${HL_START}, StopSel=${HL_STOP}, MaxFragments=2, MaxWords=18, MinWords=6, FragmentDelimiter=" … "`;
/** Below this length trigrams are noise; prefix matching covers short queries. */
const MIN_FUZZY_LENGTH = 3;

@Injectable()
export class SearchService {
  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly boardAccess: BoardAccessService,
  ) {}

  /**
   * Substring search across board and item names within the caller's account.
   * `%` and `_` are escaped so a query like "50%" is treated literally.
   *
   * The original `GET /search` contract, unchanged; the `ILIKE '%q%'`
   * predicates are now served by the trigram GIN indexes on the names.
   */
  async search(auth: AuthContext, rawQuery: string, limit = 20): Promise<SearchResults> {
    const query = rawQuery.trim();
    if (query.length < 2) return { boards: [], items: [] };

    const pattern = `%${escapeLike(query)}%`;

    const [boardRows, itemRows] = await Promise.all([
      this.db
        .select({ id: boards.id, name: boards.name, workspaceName: workspaces.name })
        .from(boards)
        .innerJoin(workspaces, eq(boards.workspaceId, workspaces.id))
        .where(
          and(
            eq(boards.accountId, auth.accountId),
            boardIsLive(),
            this.boardAccess.visibleTo(auth),
            or(ilike(boards.name, pattern), ilike(boards.description, pattern)),
          ),
        )
        .limit(limit),
      this.db
        .select({
          id: items.id,
          name: items.name,
          boardId: boards.id,
          boardName: boards.name,
          groupTitle: groups.title,
          groupColor: groups.color,
        })
        .from(items)
        .innerJoin(boards, eq(items.boardId, boards.id))
        .innerJoin(groups, eq(items.groupId, groups.id))
        .where(
          and(
            eq(boards.accountId, auth.accountId),
            itemIsLive(),
            boardIsLive(),
            this.boardAccess.visibleTo(auth),
            ilike(items.name, pattern),
          ),
        )
        // Prefix matches first, then alphabetical — cheap relevance without FTS.
        .orderBy(sql`case when ${items.name} ilike ${escapeLike(query) + '%'} then 0 else 1 end`, items.name)
        .limit(limit),
    ]);

    return { boards: boardRows, items: itemRows };
  }

  /**
   * Full-text search across boards (name, description), items (name and
   * text/long-text cells), updates (their plain text), files (names) and
   * people, grouped by type and ranked (`GET /search/full`).
   *
   * Matching is Postgres FTS over generated `search_vector` columns
   * (`dayflow_search`: accent-folded, unstemmed) with
   * `websearch_to_tsquery`, plus a prefix match on the word still being
   * typed; names also match fuzzily by trigram word similarity so typos
   * still find things. Ranking is `ts_rank` plus the trigram similarity.
   * Highlights come from `ts_headline` as plain text + ranges.
   *
   * Visibility is the board read rule: the caller's account, boards they can
   * see (`visibleTo`), never trashed boards or items, archived ones only with
   * `includeArchived`. Updates and files inherit their board's (and item's)
   * visibility; people are the account's active members.
   */
  async fullSearch(auth: AuthContext, options: FullSearchOptions): Promise<FullSearchResults> {
    const raw = options.q.trim().slice(0, 200);
    const empty: FullSearchResults = { query: raw, boards: [], items: [], updates: [], files: [], people: [] };
    const parsed = parseSearchQuery(raw);
    if (!parsed.websearch && !parsed.prefix) return empty;

    const parts: SQL[] = [];
    if (parsed.websearch) parts.push(sql`websearch_to_tsquery('dayflow_search', ${parsed.websearch})`);
    if (parsed.prefix) parts.push(sql`to_tsquery('dayflow_search', ${prefixLexeme(parsed.prefix)})`);
    const tsq = sql`(${sql.join(parts, sql` && `)})`;
    const fuzzy = raw.length >= MIN_FUZZY_LENGTH;
    const limit = Math.min(Math.max(options.limit ?? 10, 1), 50);
    const wanted = new Set(options.types?.length ? options.types : ALL_TYPES);
    const includeArchived = options.includeArchived === true;

    // Board scope shared by every board-bound type.
    const boardScope = and(
      eq(boards.accountId, auth.accountId),
      isNull(boards.trashedAt),
      includeArchived ? undefined : isNull(boards.archivedAt),
      this.boardAccess.visibleTo(auth),
      options.boardIds?.length ? sql`${boards.id} = any(${sql.param(options.boardIds)}::uuid[])` : undefined,
      options.workspaceIds?.length ? sql`${boards.workspaceId} = any(${sql.param(options.workspaceIds)}::uuid[])` : undefined,
      options.boardTypes?.length ? sql`${boards.type}::text = any(${sql.param(options.boardTypes)}::text[])` : undefined,
    );
    const itemScope = and(isNull(items.trashedAt), includeArchived ? undefined : isNull(items.archivedAt));
    // Column view permissions: hidden cells neither match nor show a snippet.
    const hidden = wanted.has('items') || wanted.has('cells') ? await this.boardAccess.hiddenColumnIdsInAccount(auth) : [];

    const [boardHits, nameHits, cellHits, updateHits, fileHits, peopleHits] = await Promise.all([
      wanted.has('boards') ? this.searchBoards(boardScope, tsq, raw, fuzzy, limit) : [],
      wanted.has('items') ? this.searchItemNames(boardScope, itemScope, tsq, raw, fuzzy, limit) : [],
      wanted.has('items') || wanted.has('cells') ? this.searchCells(boardScope, itemScope, tsq, limit, hidden) : [],
      wanted.has('updates') ? this.searchUpdates(boardScope, includeArchived, tsq, limit) : [],
      wanted.has('files') ? this.searchFiles(boardScope, includeArchived, raw, limit) : [],
      wanted.has('people') ? this.searchPeople(auth, raw, fuzzy, limit) : [],
    ]);

    // Name and cell hits for the same item collapse into its best one.
    const byItem = new Map<string, ItemHit>();
    for (const hit of [...nameHits, ...cellHits]) {
      const seen = byItem.get(hit.id);
      if (!seen || hit.rank > seen.rank) byItem.set(hit.id, hit);
    }
    const itemsOut = [...byItem.values()].sort((a, b) => b.rank - a.rank || a.id.localeCompare(b.id)).slice(0, limit);

    return { query: raw, boards: boardHits, items: itemsOut, updates: updateHits, files: fileHits, people: peopleHits };
  }

  private async searchBoards(scope: SQL | undefined, tsq: SQL, raw: string, fuzzy: boolean, limit: number) {
    const rank = sql<number>`(ts_rank(${boards.searchVector}, ${tsq}) * 2 + ${fuzzy ? sql`word_similarity(${raw}, ${boards.name})` : sql`0`})::float8`;
    const rows = await this.db
      .select({
        id: boards.id,
        name: boards.name,
        type: boards.type,
        workspaceId: boards.workspaceId,
        workspaceName: workspaces.name,
        archivedAt: boards.archivedAt,
        rank,
        headline: sql<string>`ts_headline('dayflow_search', ${boards.name}, ${tsq}, ${NAME_HEADLINE})`,
        snippet: sql<string | null>`case when ${boards.description} is not null
          and to_tsvector('dayflow_search'::regconfig, ${boards.description}) @@ ${tsq}
          then ts_headline('dayflow_search', ${boards.description}, ${tsq}, ${SNIPPET_HEADLINE}) end`,
      })
      .from(boards)
      .innerJoin(workspaces, eq(boards.workspaceId, workspaces.id))
      .where(and(scope, or(sql`${boards.searchVector} @@ ${tsq}`, fuzzy ? sql`${raw} <% ${boards.name}` : undefined)))
      .orderBy(desc(rank), boards.id)
      .limit(limit);
    return rows.map((r) => ({
      id: r.id,
      name: r.name,
      type: r.type,
      workspaceId: r.workspaceId,
      workspaceName: r.workspaceName,
      archived: r.archivedAt !== null,
      rank: Number(r.rank),
      highlight: toHighlight(r.headline, r.name, raw),
      snippet: r.snippet ? toHighlight(r.snippet, r.snippet, raw) : null,
    }));
  }

  /**
   * Item names: full-text first; trigram similarity only tops the list up
   * when full-text found fewer than `limit` (typos, partial words). Items are
   * the largest table, and a broad fuzzy term can match a large share of it —
   * running it unconditionally cost ~10x on a 95k-item account
   * (scripts/query-bench.ts) and let near-misses crowd out real matches.
   */
  private async searchItemNames(
    boardScope: SQL | undefined,
    itemScope: SQL | undefined,
    tsq: SQL,
    raw: string,
    fuzzy: boolean,
    limit: number,
  ): Promise<ItemHit[]> {
    const exact = await this.itemNameQuery(boardScope, itemScope, tsq, raw, 'fts', limit);
    if (!fuzzy || exact.length >= limit) return exact;
    const near = await this.itemNameQuery(boardScope, itemScope, tsq, raw, 'trigram', limit);
    const seen = new Set(exact.map((h) => h.id));
    return [...exact, ...near.filter((h) => !seen.has(h.id))].slice(0, limit);
  }

  private async itemNameQuery(
    boardScope: SQL | undefined,
    itemScope: SQL | undefined,
    tsq: SQL,
    raw: string,
    mode: 'fts' | 'trigram',
    limit: number,
  ): Promise<ItemHit[]> {
    const rank =
      mode === 'fts'
        ? sql<number>`(ts_rank(${items.searchVector}, ${tsq}) * 2 + word_similarity(${raw}, ${items.name}))::float8`
        : sql<number>`(word_similarity(${raw}, ${items.name}))::float8`;
    const match =
      mode === 'fts'
        ? sql`${items.searchVector} @@ ${tsq}`
        : sql`${raw} <% ${items.name} and not (${items.searchVector} @@ ${tsq})`;
    const rows = await this.db
      .select({
        id: items.id,
        name: items.name,
        boardId: boards.id,
        boardName: boards.name,
        groupId: groups.id,
        groupTitle: groups.title,
        groupColor: groups.color,
        parentItemId: items.parentItemId,
        archivedAt: items.archivedAt,
        boardArchivedAt: boards.archivedAt,
        rank,
        headline: sql<string>`ts_headline('dayflow_search', ${items.name}, ${tsq}, ${NAME_HEADLINE})`,
      })
      .from(items)
      .innerJoin(boards, eq(items.boardId, boards.id))
      .innerJoin(groups, eq(items.groupId, groups.id))
      .where(and(boardScope, itemScope, match))
      .orderBy(desc(rank), items.id)
      .limit(limit);
    return rows.map((r) => ({
      id: r.id,
      name: r.name,
      boardId: r.boardId,
      boardName: r.boardName,
      groupId: r.groupId,
      groupTitle: r.groupTitle,
      groupColor: r.groupColor,
      parentItemId: r.parentItemId,
      archived: r.archivedAt !== null || r.boardArchivedAt !== null,
      rank: Number(r.rank),
      highlight: toHighlight(r.headline, r.name, raw),
      cell: null,
    }));
  }

  /** Text and long-text cells, through the partial expression GIN index (same expression, same predicate). */
  private async searchCells(
    boardScope: SQL | undefined,
    itemScope: SQL | undefined,
    tsq: SQL,
    limit: number,
    hidden: string[] = [],
  ): Promise<ItemHit[]> {
    const doc = sql`to_tsvector('dayflow_search'::regconfig, (${columnValues.value} ->> 'text'))`;
    const text = sql`(${columnValues.value} ->> 'text')`;
    // No weight multiplier: a cell hit ranks below an equally good name hit.
    const rank = sql<number>`(ts_rank(${doc}, ${tsq}))::float8`;
    const rows = await this.db
      .select({
        id: items.id,
        name: items.name,
        boardId: boards.id,
        boardName: boards.name,
        groupId: groups.id,
        groupTitle: groups.title,
        groupColor: groups.color,
        parentItemId: items.parentItemId,
        archivedAt: items.archivedAt,
        boardArchivedAt: boards.archivedAt,
        columnId: columns.id,
        columnTitle: columns.title,
        rank,
        snippet: sql<string>`ts_headline('dayflow_search', ${text}, ${tsq}, ${SNIPPET_HEADLINE})`,
      })
      .from(columnValues)
      .innerJoin(columns, eq(columnValues.columnId, columns.id))
      .innerJoin(items, eq(columnValues.itemId, items.id))
      .innerJoin(boards, eq(items.boardId, boards.id))
      .innerJoin(groups, eq(items.groupId, groups.id))
      .where(
        and(
          boardScope,
          itemScope,
          sql`${columnValues.value} ? 'text'`,
          sql`${columns.type} in (${SEARCHABLE_TYPES})`,
          sql`${doc} @@ ${tsq}`,
          hidden.length ? sql`not (${columns.id} = any(${sql.param(hidden)}::uuid[]))` : undefined,
        ),
      )
      .orderBy(desc(rank), items.id)
      .limit(limit);
    return rows.map((r) => ({
      id: r.id,
      name: r.name,
      boardId: r.boardId,
      boardName: r.boardName,
      groupId: r.groupId,
      groupTitle: r.groupTitle,
      groupColor: r.groupColor,
      parentItemId: r.parentItemId,
      archived: r.archivedAt !== null || r.boardArchivedAt !== null,
      rank: Number(r.rank),
      highlight: { text: r.name, ranges: [] },
      cell: { columnId: r.columnId, columnTitle: r.columnTitle, snippet: toHighlight(r.snippet, r.snippet, '') },
    }));
  }

  private async searchUpdates(boardScope: SQL | undefined, includeArchived: boolean, tsq: SQL, limit: number) {
    const rank = sql<number>`(ts_rank(${updates.searchVector}, ${tsq}))::float8`;
    const rows = await this.db
      .select({
        id: updates.id,
        itemId: updates.itemId,
        itemName: items.name,
        boardId: boards.id,
        boardName: boards.name,
        authorUserId: updates.authorUserId,
        authorName: userProfiles.fullName,
        createdAt: updates.createdAt,
        rank,
        snippet: sql<string>`ts_headline('dayflow_search', ${updates.bodyText}, ${tsq}, ${SNIPPET_HEADLINE})`,
      })
      .from(updates)
      .innerJoin(boards, eq(updates.boardId, boards.id))
      .leftJoin(items, eq(updates.itemId, items.id))
      .leftJoin(userProfiles, eq(updates.authorUserId, userProfiles.userId))
      .where(
        and(
          boardScope,
          sql`${updates.searchVector} @@ ${tsq}`,
          // An item update is as visible as its item; board discussion needs only the board.
          or(isNull(updates.itemId), and(isNull(items.trashedAt), includeArchived ? undefined : isNull(items.archivedAt))),
        ),
      )
      .orderBy(desc(rank), desc(updates.createdAt))
      .limit(limit);
    return rows.map((r) => ({
      id: r.id,
      itemId: r.itemId,
      itemName: r.itemName,
      boardId: r.boardId,
      boardName: r.boardName,
      authorUserId: r.authorUserId,
      authorName: r.authorName,
      createdAt: r.createdAt.toISOString(),
      rank: Number(r.rank),
      snippet: toHighlight(r.snippet, r.snippet, ''),
    }));
  }

  /** File names by trigram: substring (`ILIKE`, index-backed) or word similarity. */
  private async searchFiles(boardScope: SQL | undefined, includeArchived: boolean, raw: string, limit: number) {
    const pattern = `%${escapeLike(raw)}%`;
    const rank = sql<number>`(word_similarity(${raw}, ${files.fileName}) + case when ${files.fileName} ilike ${pattern} then 1 else 0 end)::float8`;
    const fileItem = alias(items, 'file_item');
    const rows = await this.db
      .select({
        id: files.id,
        fileName: files.fileName,
        mimeType: files.mimeType,
        itemId: files.itemId,
        itemName: fileItem.name,
        updateId: files.updateId,
        boardId: boards.id,
        boardName: boards.name,
        createdAt: files.createdAt,
        rank,
      })
      .from(files)
      .innerJoin(boards, eq(files.boardId, boards.id))
      .leftJoin(fileItem, eq(files.itemId, fileItem.id))
      .where(
        and(
          boardScope,
          isNotNull(files.boardId),
          or(ilike(files.fileName, pattern), raw.length >= MIN_FUZZY_LENGTH ? sql`${raw} <% ${files.fileName}` : undefined),
          or(isNull(files.itemId), and(isNull(fileItem.trashedAt), includeArchived ? undefined : isNull(fileItem.archivedAt))),
        ),
      )
      .orderBy(desc(rank), desc(files.createdAt))
      .limit(limit);
    return rows.map((r) => ({
      id: r.id,
      fileName: r.fileName,
      mimeType: r.mimeType,
      itemId: r.itemId,
      itemName: r.itemName,
      updateId: r.updateId,
      boardId: r.boardId,
      boardName: r.boardName,
      createdAt: r.createdAt.toISOString(),
      rank: Number(r.rank),
      highlight: toHighlight(null, r.fileName, raw),
    }));
  }

  /** Active members of the caller's account, by name (substring or trigram) or email. */
  private async searchPeople(auth: AuthContext, raw: string, fuzzy: boolean, limit: number) {
    const pattern = `%${escapeLike(raw)}%`;
    // Accent-folded on both sides ("zoe" finds "Zoë"); the account's members
    // are a small set, so the unindexable unaccent() costs nothing here.
    const folded = sql`unaccent(${userProfiles.fullName}) ilike unaccent(${pattern})`;
    const rank = sql<number>`(${fuzzy ? sql`word_similarity(unaccent(${raw}), unaccent(${userProfiles.fullName}))` : sql`0`} + case when ${folded} then 1 else 0 end)::float8`;
    const rows = await this.db
      .select({
        userId: accountMembers.userId,
        fullName: userProfiles.fullName,
        email: users.email,
        avatarUrl: userProfiles.avatarUrl,
        rank,
      })
      .from(accountMembers)
      .innerJoin(userProfiles, eq(accountMembers.userId, userProfiles.userId))
      .innerJoin(users, eq(accountMembers.userId, users.id))
      .where(
        and(
          eq(accountMembers.accountId, auth.accountId),
          eq(accountMembers.status, 'active'),
          or(
            folded,
            ilike(users.email, pattern),
            fuzzy ? sql`unaccent(${raw}) <% unaccent(${userProfiles.fullName})` : undefined,
          ),
        ),
      )
      .orderBy(desc(rank), userProfiles.fullName)
      .limit(limit);
    return rows.map((r) => ({ ...r, rank: Number(r.rank), highlight: toHighlight(null, r.fullName, raw) }));
  }
}

/** Escapes LIKE wildcards so user input matches literally. */
function escapeLike(value: string): string {
  return value.replace(/[\\%_]/g, (match) => `\\${match}`);
}
