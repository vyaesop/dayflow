import { BadRequestException, ConflictException, ForbiddenException, Inject, Injectable, NotFoundException } from '@nestjs/common';
import { and, desc, eq, inArray, ne, notInArray, or, type SQL } from 'drizzle-orm';
import type { AuthContext } from '../../common/auth-context';
import { Database, DRIZZLE, type Tx } from '../../db/db.module';
import { boardIsLive } from '../../db/live';
import { boards, documents, documentVersions, userProfiles } from '../../db/schema';
import { BoardAccessService } from '../access/board-access.service';
import { parseBlocks, type Block } from './blocks';

type Row = typeof documents.$inferSelect;
export type DocumentAccess = 'private' | 'view' | 'edit';

/** One person's autosaves within this window become a single history entry. */
const HISTORY_WINDOW_MS = 10 * 60_000;
const MAX_VERSIONS = 100;

/**
 * Documents: private to their owner, or open to every non-guest member to
 * read or to edit. Writers send the version they started from; a write from
 * an older one is refused with 409 `document_changed`, never merged.
 */
@Injectable()
export class DocumentsService {
  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly boardAccess: BoardAccessService,
  ) {}

  async list(auth: AuthContext) {
    const rows = await this.db
      .select({
        id: documents.id,
        title: documents.title,
        access: documents.access,
        ownerUserId: documents.ownerUserId,
        ownerName: userProfiles.fullName,
        updatedAt: documents.updatedAt,
      })
      .from(documents)
      .leftJoin(userProfiles, eq(userProfiles.userId, documents.ownerUserId))
      .where(this.readable(auth))
      .orderBy(desc(documents.updatedAt), desc(documents.id))
      .limit(500);
    return rows.map((r) => ({ ...r, updatedAt: r.updatedAt.toISOString() }));
  }

  async get(auth: AuthContext, id: string) {
    return this.present(auth, await this.find(auth, id));
  }

  async create(auth: AuthContext, dto: { title: string; access?: DocumentAccess; blocks?: unknown }) {
    if (readOnly(auth)) throw new ForbiddenException('Your role cannot create documents');
    const [row] = await this.db
      .insert(documents)
      .values({
        accountId: auth.accountId,
        ownerUserId: auth.userId,
        updatedByUserId: auth.userId,
        title: dto.title.trim(),
        access: dto.access ?? 'private',
        blocks: parseBlocks(dto.blocks ?? []),
      })
      .returning();
    return this.present(auth, row);
  }

  async update(auth: AuthContext, id: string, dto: { title?: string; access?: DocumentAccess; blocks?: unknown; baseVersion?: number }) {
    const content = dto.title !== undefined || dto.blocks !== undefined;
    if (content && dto.baseVersion === undefined) throw new BadRequestException('baseVersion is required to change the title or the text');
    const blocks = dto.blocks === undefined ? undefined : parseBlocks(dto.blocks);

    const { row, conflict } = await this.db.transaction(async (tx) => {
      const current = await this.lock(tx, auth, id);
      if (!canEdit(auth, current)) throw new ForbiddenException('You can read this document but not change it');
      if (dto.access !== undefined && !canManage(auth, current)) throw new ForbiddenException('Only the owner or an admin can change who sees this document');
      if (content && dto.baseVersion !== current.version) return { row: current, conflict: true };
      if (content) await this.keepVersion(tx, auth, current);
      const [updated] = await tx
        .update(documents)
        .set({
          ...(dto.access !== undefined && { access: dto.access }),
          ...(content && {
            title: dto.title?.trim() ?? current.title,
            blocks: blocks ?? current.blocks,
            version: current.version + 1,
            updatedByUserId: auth.userId,
            updatedAt: new Date(),
          }),
        })
        .where(eq(documents.id, id))
        .returning();
      return { row: updated, conflict: false };
    });
    const document = await this.present(auth, row);
    if (conflict) {
      throw new ConflictException({ statusCode: 409, code: 'document_changed', message: 'Someone else changed this document', document });
    }
    return document;
  }

  async remove(auth: AuthContext, id: string): Promise<{ ok: true }> {
    if (!canManage(auth, await this.find(auth, id))) throw new ForbiddenException('Only the owner or an admin can delete this document');
    await this.db.delete(documents).where(and(eq(documents.id, id), eq(documents.accountId, auth.accountId)));
    return { ok: true };
  }

  /** Earlier contents, newest first. */
  async versions(auth: AuthContext, id: string) {
    await this.find(auth, id);
    const rows = await this.db
      .select({ id: documentVersions.id, version: documentVersions.version, title: documentVersions.title, savedAt: documentVersions.savedAt, authorName: userProfiles.fullName })
      .from(documentVersions)
      .leftJoin(userProfiles, eq(userProfiles.userId, documentVersions.authorUserId))
      .where(eq(documentVersions.documentId, id))
      .orderBy(desc(documentVersions.version));
    return rows.map((r) => ({ ...r, savedAt: r.savedAt.toISOString() }));
  }

  async version(auth: AuthContext, id: string, versionId: string) {
    await this.find(auth, id);
    const row = await this.findVersion(this.db, id, versionId);
    const blocks = row.blocks as Block[];
    return { id: row.id, version: row.version, title: row.title, blocks, boards: await this.boardNames(auth, blocks), savedAt: row.savedAt.toISOString() };
  }

  /** Makes an earlier version current again; what it replaces is kept. */
  async restore(auth: AuthContext, id: string, versionId: string) {
    const row = await this.db.transaction(async (tx) => {
      const current = await this.lock(tx, auth, id);
      if (!canEdit(auth, current)) throw new ForbiddenException('You can read this document but not change it');
      const old = await this.findVersion(tx, id, versionId);
      await this.keepVersion(tx, auth, current, true);
      const [updated] = await tx
        .update(documents)
        .set({ title: old.title, blocks: old.blocks, version: current.version + 1, updatedByUserId: auth.userId, updatedAt: new Date() })
        .where(eq(documents.id, id))
        .returning();
      return updated;
    });
    return this.present(auth, row);
  }

  // ------------------------------------------------------------------ helpers

  /**
   * Copies the content about to be replaced into the history, unless the same
   * person has one from the last few minutes.
   */
  private async keepVersion(tx: Tx, auth: AuthContext, current: Row, always = false): Promise<void> {
    if (!always && current.updatedByUserId === auth.userId) {
      const [last] = await tx
        .select({ createdAt: documentVersions.createdAt })
        .from(documentVersions)
        .where(eq(documentVersions.documentId, current.id))
        .orderBy(desc(documentVersions.version))
        .limit(1);
      if (Date.now() - (last?.createdAt ?? current.createdAt).getTime() < HISTORY_WINDOW_MS) return;
    }
    await tx.insert(documentVersions).values({
      accountId: current.accountId,
      documentId: current.id,
      version: current.version,
      title: current.title,
      blocks: current.blocks,
      authorUserId: current.updatedByUserId,
      savedAt: current.updatedAt,
    });
    const keep = tx
      .select({ id: documentVersions.id })
      .from(documentVersions)
      .where(eq(documentVersions.documentId, current.id))
      .orderBy(desc(documentVersions.version))
      .limit(MAX_VERSIONS);
    await tx.delete(documentVersions).where(and(eq(documentVersions.documentId, current.id), notInArray(documentVersions.id, keep)));
  }

  private async findVersion(exec: Database | Tx, documentId: string, versionId: string) {
    const [row] = await exec
      .select()
      .from(documentVersions)
      .where(and(eq(documentVersions.id, versionId), eq(documentVersions.documentId, documentId)))
      .limit(1);
    if (!row) throw new NotFoundException('Version not found');
    return row;
  }

  /** The caller's own documents plus open ones; guests never see open ones. */
  private readable(auth: AuthContext): SQL | undefined {
    const mine = eq(documents.ownerUserId, auth.userId);
    return and(eq(documents.accountId, auth.accountId), auth.role === 'guest' ? mine : or(mine, ne(documents.access, 'private')));
  }

  private async find(auth: AuthContext, id: string): Promise<Row> {
    const [row] = await this.db.select().from(documents).where(and(eq(documents.id, id), this.readable(auth))).limit(1);
    if (!row) throw new NotFoundException('Document not found');
    return row;
  }

  private async lock(tx: Tx, auth: AuthContext, id: string): Promise<Row> {
    const [row] = await tx.select().from(documents).where(and(eq(documents.id, id), this.readable(auth))).for('update').limit(1);
    if (!row) throw new NotFoundException('Document not found');
    return row;
  }

  /** Names of the linked boards this reader can open; the others stay unnamed. */
  private async boardNames(auth: AuthContext, blocks: Block[]): Promise<Record<string, string>> {
    const ids = [...new Set(blocks.flatMap((b) => (b.type === 'board' && b.boardId ? [b.boardId] : [])))];
    if (ids.length === 0) return {};
    const rows = await this.db
      .select({ id: boards.id, name: boards.name })
      .from(boards)
      .where(and(eq(boards.accountId, auth.accountId), boardIsLive(), inArray(boards.id, ids), this.boardAccess.visibleTo(auth)));
    return Object.fromEntries(rows.map((b) => [b.id, b.name]));
  }

  private async present(auth: AuthContext, row: Row) {
    const blocks = row.blocks as Block[];
    const [editor] = row.updatedByUserId
      ? await this.db.select({ name: userProfiles.fullName }).from(userProfiles).where(eq(userProfiles.userId, row.updatedByUserId)).limit(1)
      : [];
    return {
      id: row.id,
      title: row.title,
      access: row.access as DocumentAccess,
      ownerUserId: row.ownerUserId,
      canEdit: canEdit(auth, row),
      canManage: canManage(auth, row),
      version: row.version,
      blocks,
      boards: await this.boardNames(auth, blocks),
      updatedAt: row.updatedAt.toISOString(),
      updatedByName: editor?.name ?? null,
    };
  }
}

const readOnly = (auth: AuthContext): boolean => auth.role === 'viewer' || auth.role === 'guest';

function canEdit(auth: AuthContext, row: Row): boolean {
  return !readOnly(auth) && (canManage(auth, row) || row.access === 'edit');
}

/** Sharing and deleting. Admins manage open documents, never private ones of others. */
function canManage(auth: AuthContext, row: Row): boolean {
  return !readOnly(auth) && (row.ownerUserId === auth.userId || (row.access !== 'private' && auth.role === 'admin'));
}
