import { BadRequestException } from '@nestjs/common';
import { z } from 'zod';

export const BLOCK_TYPES = ['paragraph', 'heading1', 'heading2', 'heading3', 'bullet', 'numbered', 'check', 'quote', 'code', 'divider', 'board'] as const;

/** Keeps one document under what a single request may carry. */
export const MAX_DOCUMENT_BYTES = 1_000_000;

const blockSchema = z
  .object({
    id: z.string().min(1).max(60),
    type: z.enum(BLOCK_TYPES),
    /** Plain text with `**bold**`, `_italic_`, `~~strike~~` and `` `code` `` marks. */
    text: z.string().max(20_000).default(''),
    /** `check` blocks. */
    checked: z.boolean().optional(),
    /** `board` blocks: a link; its name is looked up per reader. */
    boardId: z.string().uuid().optional(),
  })
  .refine((b) => b.type !== 'board' || b.boardId, { message: 'required for a board block', path: ['boardId'] });

const blocksSchema = z.array(blockSchema).max(3_000);

export type Block = z.infer<typeof blockSchema>;

export function parseBlocks(raw: unknown): Block[] {
  const parsed = blocksSchema.safeParse(raw);
  if (!parsed.success) {
    const issue = parsed.error.issues[0];
    throw new BadRequestException(`Invalid blocks — ${issue.path.length ? `${issue.path.join('.')}: ` : ''}${issue.message}`);
  }
  if (Buffer.byteLength(JSON.stringify(parsed.data)) > MAX_DOCUMENT_BYTES) {
    throw new BadRequestException('This document is too long. Split it into several documents.');
  }
  return parsed.data;
}
