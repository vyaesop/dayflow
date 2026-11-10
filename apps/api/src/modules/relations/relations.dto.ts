import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { IsIn, IsInt, IsISO8601, IsOptional, IsString, IsUUID, MaxLength, Min } from 'class-validator';
import { LINK_TYPES, type LinkType } from './links.service';

export class AddLinkDto {
  @ApiProperty({ enum: LINK_TYPES, description: 'How the other item relates to this one, read from this item' })
  @IsIn(LINK_TYPES)
  type!: LinkType;

  @ApiProperty({ description: 'The other item' })
  @IsUUID()
  itemId!: string;
}

export class ManualTimeEntryDto {
  @ApiProperty({ example: '2026-11-01T09:00:00Z' })
  @IsISO8601()
  startedAt!: string;

  @ApiPropertyOptional({ example: '2026-11-01T10:30:00Z', description: 'Either endedAt or durationSeconds' })
  @IsOptional()
  @IsISO8601()
  endedAt?: string;

  @ApiPropertyOptional({ example: 5400 })
  @IsOptional()
  @IsInt()
  @Min(1)
  durationSeconds?: number;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(500)
  note?: string;
}

export class UpdateTimeEntryDto {
  @ApiPropertyOptional()
  @IsOptional()
  @IsISO8601()
  startedAt?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsISO8601()
  endedAt?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsInt()
  @Min(1)
  durationSeconds?: number;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(500)
  note?: string;
}

export class ValidateFormulaDto {
  @ApiProperty({ example: 'IF({Status} = "Done", {Budget}, 0)' })
  @IsString()
  @MaxLength(2000)
  formula!: string;

  @ApiPropertyOptional({ description: 'The formula column being edited (enables the cycle check)' })
  @IsOptional()
  @IsUUID()
  columnId?: string;

  @ApiPropertyOptional({ enum: ['items', 'subitems'] })
  @IsOptional()
  @IsIn(['items', 'subitems'])
  scope?: 'items' | 'subitems';
}
