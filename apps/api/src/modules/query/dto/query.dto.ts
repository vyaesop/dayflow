import { ApiPropertyOptional } from '@nestjs/swagger';
import { Transform, Type } from 'class-transformer';
import {
  ArrayMaxSize,
  IsArray,
  IsBoolean,
  IsIn,
  IsInt,
  IsObject,
  IsOptional,
  IsString,
  IsUUID,
  Matches,
  Max,
  MaxLength,
  Min,
} from 'class-validator';
import { BadRequestException } from '@nestjs/common';

/**
 * Board item paging. `filters` and `sort` take the saved-view shapes
 * (`{conjunction, rules}` and `[{field, direction}]`) and are validated
 * exactly like a saved view's config.
 */
export class BoardItemsQueryDto {
  @ApiPropertyOptional({ description: 'Saved view whose filters/sort apply' })
  @IsOptional()
  @IsUUID()
  viewId?: string;

  @ApiPropertyOptional({ description: 'Overrides the view\'s filters: {conjunction: "and"|"or", rules: [...]}' })
  @IsOptional()
  @IsObject()
  filters?: Record<string, unknown>;

  @ApiPropertyOptional({ description: 'Overrides the view\'s sort: [{field, direction}]', type: [Object] })
  @IsOptional()
  @IsArray()
  sort?: unknown[];

  @ApiPropertyOptional({ description: 'Only this group' })
  @IsOptional()
  @IsUUID()
  groupId?: string;

  @ApiPropertyOptional({ description: '1..500, default 100' })
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(500)
  limit?: number;

  @ApiPropertyOptional({ description: 'nextCursor from the previous page' })
  @IsOptional()
  @IsString()
  @MaxLength(4000)
  cursor?: string;
}

/** Parses a JSON-encoded query-string parameter (GET variant of the paged read). */
export function parseJsonParam(raw: string | undefined, name: string): unknown {
  if (raw === undefined || raw === '') return undefined;
  try {
    return JSON.parse(raw);
  } catch {
    throw new BadRequestException(`${name} must be JSON`);
  }
}

const SORTS = ['date', 'name', 'created_at', 'updated_at'] as const;

export class CrossBoardQueryDto {
  @ApiPropertyOptional({ description: 'Case-insensitive substring of the item name' })
  @IsOptional()
  @IsString()
  @MaxLength(200)
  q?: string;

  @ApiPropertyOptional({ type: [String], description: 'User ids (or "me"); matches items where any people column has one of them' })
  @IsOptional()
  @IsArray()
  @ArrayMaxSize(50)
  @IsString({ each: true })
  assigneeIds?: string[];

  @ApiPropertyOptional({ description: 'true: primary status is a done label; false: it is not' })
  @IsOptional()
  @IsBoolean()
  done?: boolean;

  @ApiPropertyOptional({ example: '2026-11-01', description: 'Primary date column on or after (inclusive)' })
  @IsOptional()
  @Matches(/^\d{4}-\d{2}-\d{2}$/)
  dateFrom?: string;

  @ApiPropertyOptional({ example: '2026-11-30', description: 'Primary date column on or before (inclusive)' })
  @IsOptional()
  @Matches(/^\d{4}-\d{2}-\d{2}$/)
  dateTo?: string;

  @ApiPropertyOptional({ type: [String] })
  @IsOptional()
  @IsArray()
  @ArrayMaxSize(500)
  @IsUUID('all', { each: true })
  boardIds?: string[];

  @ApiPropertyOptional({ type: [String] })
  @IsOptional()
  @IsArray()
  @ArrayMaxSize(500)
  @IsUUID('all', { each: true })
  workspaceIds?: string[];

  @ApiPropertyOptional({ description: 'Default true' })
  @IsOptional()
  @IsBoolean()
  includeSubitems?: boolean;

  @ApiPropertyOptional({ enum: SORTS, description: 'Default date (missing dates last)' })
  @IsOptional()
  @IsIn(SORTS)
  sort?: (typeof SORTS)[number];

  @ApiPropertyOptional({ enum: ['asc', 'desc'] })
  @IsOptional()
  @IsIn(['asc', 'desc'])
  direction?: 'asc' | 'desc';

  @ApiPropertyOptional({ description: '1..500, default 100' })
  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(500)
  limit?: number;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(2000)
  cursor?: string;

  @ApiPropertyOptional({ description: 'Count every match (first page only)' })
  @IsOptional()
  @IsBoolean()
  withTotal?: boolean;
}

const SEARCH_TYPES = ['boards', 'items', 'cells', 'updates', 'files', 'people'] as const;
export type SearchType = (typeof SEARCH_TYPES)[number];

const csv = ({ value }: { value: unknown }) =>
  typeof value === 'string' ? value.split(',').map((v) => v.trim()).filter(Boolean) : value;

/** Query string of `GET /search/full`. Lists are comma-separated. */
export class FullSearchQueryDto {
  @ApiPropertyOptional({ description: 'Search text; websearch syntax ("quoted phrase", -exclude, or)' })
  @IsString()
  @MaxLength(200)
  q!: string;

  @ApiPropertyOptional({ description: `Comma-separated subset of ${SEARCH_TYPES.join(', ')}` })
  @IsOptional()
  @Transform(csv)
  @IsArray()
  @IsIn(SEARCH_TYPES, { each: true })
  types?: SearchType[];

  @ApiPropertyOptional({ description: 'Comma-separated board ids' })
  @IsOptional()
  @Transform(csv)
  @IsArray()
  @ArrayMaxSize(200)
  @IsUUID('all', { each: true })
  boardIds?: string[];

  @ApiPropertyOptional({ description: 'Comma-separated workspace ids' })
  @IsOptional()
  @Transform(csv)
  @IsArray()
  @ArrayMaxSize(200)
  @IsUUID('all', { each: true })
  workspaceIds?: string[];

  @ApiPropertyOptional({ description: 'Comma-separated board types: main, shareable, private' })
  @IsOptional()
  @Transform(csv)
  @IsArray()
  @IsIn(['main', 'shareable', 'private'], { each: true })
  boardTypes?: Array<'main' | 'shareable' | 'private'>;

  @ApiPropertyOptional({ description: 'Include archived boards and items (never trashed ones)' })
  @IsOptional()
  @Transform(({ value }) => value === true || value === 'true')
  @IsBoolean()
  includeArchived?: boolean;

  @ApiPropertyOptional({ description: 'Per result type, 1..50 (default 10)' })
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(50)
  limit?: number;
}
