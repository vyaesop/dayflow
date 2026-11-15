import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  ArrayMaxSize,
  ArrayMinSize,
  IsArray,
  IsBoolean,
  IsIn,
  IsNumber,
  IsOptional,
  IsString,
  IsUUID,
  Matches,
  MaxLength,
  Min,
  MinLength,
  ValidateIf,
} from 'class-validator';

const ISO_DATE = /^\d{4}-\d{2}-\d{2}$/;

export class UpdateAgileSettingsDto {
  @ApiPropertyOptional({ description: 'Scrum mode: sprints + backlog (creates a Sprint column when the board has none)' })
  @IsOptional()
  @IsBoolean()
  sprintsEnabled?: boolean;

  @ApiPropertyOptional({ nullable: true, description: 'Number column used as the estimate (story points)' })
  @IsOptional()
  @ValidateIf((_, v) => v !== null)
  @IsUUID()
  estimateColumnId?: string | null;

  @ApiPropertyOptional({ nullable: true, description: 'Status column reports measure (default: first status column)' })
  @IsOptional()
  @ValidateIf((_, v) => v !== null)
  @IsUUID()
  statusColumnId?: string | null;

  @ApiPropertyOptional({
    description:
      'Item types [{id, name, icon, color, requiredColumnIds}] (replaces the list; creates a Type column when the board has none)',
    example: [{ id: 'bug', name: 'Bug', icon: 'bug', color: 'red', requiredColumnIds: [] }],
  })
  @IsOptional()
  @IsArray()
  itemTypes?: unknown[];

  @ApiPropertyOptional({ nullable: true, description: 'Type given to new items created without one' })
  @IsOptional()
  @ValidateIf((_, v) => v !== null)
  @IsString()
  defaultItemTypeId?: string | null;
}

export class SetWorkflowDto {
  @ApiPropertyOptional({ default: true })
  @IsOptional()
  @IsBoolean()
  enabled?: boolean;

  @ApiPropertyOptional({ type: [String], description: 'Labels an item may start at (new items get the first). Empty = any' })
  @IsOptional()
  @IsArray()
  initialLabelIds?: string[];

  @ApiPropertyOptional({ type: [String], description: 'Labels that count as done (default: labels marked isDone)' })
  @IsOptional()
  @IsArray()
  doneLabelIds?: string[];

  @ApiPropertyOptional({ default: false, description: 'Whether a set status may be cleared' })
  @IsOptional()
  @IsBoolean()
  allowClear?: boolean;

  @ApiProperty({
    description:
      'Rules [{from: labelId | "*", to: [labelId] | ["*"], conditions?: {onlyAssignees?, assigneeColumnId?, onlyBoardOwners?, requiredColumnIds?}}]',
    example: [
      { from: 'todo', to: ['in_progress'], conditions: { requiredColumnIds: ['<storyPointsColumnId>'] } },
      { from: '*', to: ['todo'] },
    ],
  })
  @IsArray()
  transitions!: unknown[];
}

export class CreateSprintDto {
  @ApiPropertyOptional({ example: 'Sprint 4', description: 'Defaults to "Sprint N"' })
  @IsOptional()
  @IsString()
  @MinLength(1)
  @MaxLength(120)
  name?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(1000)
  goal?: string;

  @ApiPropertyOptional({ example: '2026-11-02' })
  @IsOptional()
  @Matches(ISO_DATE)
  startDate?: string;

  @ApiPropertyOptional({ example: '2026-11-13' })
  @IsOptional()
  @Matches(ISO_DATE)
  endDate?: string;

  @ApiPropertyOptional({ description: 'Planned capacity in story points' })
  @IsOptional()
  @IsNumber()
  @Min(0)
  capacityPoints?: number;
}

export class UpdateSprintDto {
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MinLength(1)
  @MaxLength(120)
  name?: string;

  @ApiPropertyOptional({ nullable: true })
  @IsOptional()
  @ValidateIf((_, v) => v !== null)
  @IsString()
  @MaxLength(1000)
  goal?: string | null;

  @ApiPropertyOptional({ nullable: true })
  @IsOptional()
  @ValidateIf((_, v) => v !== null)
  @Matches(ISO_DATE)
  startDate?: string | null;

  @ApiPropertyOptional({ nullable: true })
  @IsOptional()
  @ValidateIf((_, v) => v !== null)
  @Matches(ISO_DATE)
  endDate?: string | null;

  @ApiPropertyOptional({ nullable: true })
  @IsOptional()
  @ValidateIf((_, v) => v !== null)
  @IsNumber()
  @Min(0)
  capacityPoints?: number | null;
}

export class StartSprintDto {
  @ApiPropertyOptional({ description: 'Defaults to the stored start date, else today' })
  @IsOptional()
  @Matches(ISO_DATE)
  startDate?: string;

  @ApiPropertyOptional({ description: 'Required unless already set on the sprint' })
  @IsOptional()
  @Matches(ISO_DATE)
  endDate?: string;
}

export class CompleteSprintDto {
  @ApiProperty({
    description: "Where unfinished items go: 'backlog', 'new_sprint' (creates the next sprint) or a planned sprint's id",
    example: 'backlog',
  })
  @IsString()
  @Matches(/^(backlog|new_sprint|[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})$/i)
  moveOpenItemsTo!: string;
}

export class ItemIdsDto {
  @ApiProperty({ type: [String] })
  @IsArray()
  @ArrayMinSize(1)
  @ArrayMaxSize(200)
  @IsUUID('4', { each: true })
  itemIds!: string[];
}

export class RankItemsDto extends ItemIdsDto {
  @ApiPropertyOptional({ nullable: true, description: 'Place after this item; null = top of the backlog ranking' })
  @IsOptional()
  @ValidateIf((_, v) => v !== null)
  @IsUUID()
  afterItemId?: string | null;

  @ApiPropertyOptional({ description: 'Place before this item (when afterItemId is omitted)' })
  @IsOptional()
  @IsUUID()
  beforeItemId?: string;
}

export class CreateReleaseDto {
  @ApiProperty({ example: 'v1.2.0' })
  @IsString()
  @MinLength(1)
  @MaxLength(80)
  name!: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(2000)
  description?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @Matches(ISO_DATE)
  startDate?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @Matches(ISO_DATE)
  releaseDate?: string;
}

export class UpdateReleaseDto {
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MinLength(1)
  @MaxLength(80)
  name?: string;

  @ApiPropertyOptional({ nullable: true })
  @IsOptional()
  @ValidateIf((_, v) => v !== null)
  @IsString()
  @MaxLength(2000)
  description?: string | null;

  @ApiPropertyOptional({ nullable: true })
  @IsOptional()
  @ValidateIf((_, v) => v !== null)
  @Matches(ISO_DATE)
  startDate?: string | null;

  @ApiPropertyOptional({ nullable: true })
  @IsOptional()
  @ValidateIf((_, v) => v !== null)
  @Matches(ISO_DATE)
  releaseDate?: string | null;
}

export class ReleaseVersionDto {
  @ApiPropertyOptional({ description: 'Defaults to the planned release date, else today' })
  @IsOptional()
  @Matches(ISO_DATE)
  releaseDate?: string;

  @ApiPropertyOptional({
    enum: ['move', 'remove', 'keep'],
    description:
      'What to do with unresolved items: move them to `moveToReleaseId`, remove the fix version, or keep them. ' +
      'Required when the version has unresolved items (422 release_has_unresolved_items otherwise).',
  })
  @IsOptional()
  @IsIn(['move', 'remove', 'keep'])
  unresolved?: 'move' | 'remove' | 'keep';

  @ApiPropertyOptional()
  @IsOptional()
  @IsUUID()
  moveToReleaseId?: string;
}

export class SetFixVersionsDto {
  @ApiProperty({ type: [String], description: 'Replaces the item\'s fix versions' })
  @IsArray()
  @ArrayMaxSize(50)
  @IsUUID('4', { each: true })
  releaseIds!: string[];
}

export class DateRangeQuery {
  @ApiPropertyOptional({ example: '2026-10-01' })
  @IsOptional()
  @Matches(ISO_DATE)
  from?: string;

  @ApiPropertyOptional({ example: '2026-10-31' })
  @IsOptional()
  @Matches(ISO_DATE)
  to?: string;

  @ApiPropertyOptional({ description: 'Status column (default: the board\'s report status column)' })
  @IsOptional()
  @IsUUID()
  columnId?: string;

  @ApiPropertyOptional({
    enum: ['day', 'month', 'quarter'],
    description:
      "Created vs resolved: also roll the days up into `periods`. `month` = calendar months (Ethiopian months, Pagume included, when the organisation's calendar is ethiopian/both); `quarter` = fiscal quarters (EFY quarters for an Ethiopian-calendar organisation, else Gregorian quarters).",
  })
  @IsOptional()
  @IsIn(['day', 'month', 'quarter'])
  groupBy?: 'day' | 'month' | 'quarter';
}
