import { Body, Controller, Delete, Get, HttpCode, Param, ParseUUIDPipe, Patch, Post, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiProperty, ApiPropertyOptional, ApiTags } from '@nestjs/swagger';
import { IsArray, IsIn, IsInt, IsOptional, IsString, Matches, MaxLength, Min } from 'class-validator';
import { ApiTokenScope } from '../../common/api-scopes';
import type { AuthContext } from '../../common/auth-context';
import { CurrentAuth } from '../../common/current-auth.decorator';
import { JwtAuthGuard } from '../../common/jwt-auth.guard';
import { BLOCK_TYPES } from './blocks';
import { DocumentsService, type DocumentAccess } from './documents.service';

const ACCESS = ['private', 'view', 'edit'];
const BLOCKS_DOC = `Blocks in order: {id, type: ${BLOCK_TYPES.join('|')}, text, checked?, boardId?}`;

export class CreateDocumentDto {
  @ApiProperty({ example: 'Site visit notes' })
  @IsString()
  @Matches(/\S/, { message: 'title must not be blank' })
  @MaxLength(200)
  title!: string;

  @ApiPropertyOptional({ enum: ACCESS, description: 'What every non-guest member may do (default private)' })
  @IsOptional()
  @IsIn(ACCESS)
  access?: DocumentAccess;

  @ApiPropertyOptional({ type: [Object], description: BLOCKS_DOC })
  @IsOptional()
  @IsArray()
  blocks?: unknown[];
}

export class UpdateDocumentDto {
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @Matches(/\S/, { message: 'title must not be blank' })
  @MaxLength(200)
  title?: string;

  @ApiPropertyOptional({ enum: ACCESS })
  @IsOptional()
  @IsIn(ACCESS)
  access?: DocumentAccess;

  @ApiPropertyOptional({ type: [Object], description: `Replaces the text. ${BLOCKS_DOC}` })
  @IsOptional()
  @IsArray()
  blocks?: unknown[];

  @ApiPropertyOptional({ description: 'The version being edited; required with title or blocks. 409 document_changed when it is not the current one' })
  @IsOptional()
  @IsInt()
  @Min(1)
  baseVersion?: number;
}

@ApiTags('documents')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@ApiTokenScope({ read: 'boards:read', write: 'boards:write' })
@Controller('documents')
export class DocumentsController {
  constructor(private readonly documents: DocumentsService) {}

  @Get()
  @ApiOperation({ summary: 'Your documents and the open ones, last changed first' })
  list(@CurrentAuth() auth: AuthContext) {
    return this.documents.list(auth);
  }

  @Post()
  @ApiOperation({ summary: 'Create a document' })
  create(@CurrentAuth() auth: AuthContext, @Body() dto: CreateDocumentDto) {
    return this.documents.create(auth, dto);
  }

  @Get(':id')
  @ApiOperation({ summary: 'A document with its text' })
  get(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.documents.get(auth, id);
  }

  @Patch(':id')
  @ApiOperation({ summary: 'Change the title, the text or who sees it' })
  update(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Body() dto: UpdateDocumentDto) {
    return this.documents.update(auth, id, dto);
  }

  @Delete(':id')
  @ApiOperation({ summary: 'Delete a document and its history for good (owner, or an admin for open ones)' })
  remove(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.documents.remove(auth, id);
  }

  @Get(':id/versions')
  @ApiOperation({ summary: 'Earlier versions, newest first' })
  versions(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.documents.versions(auth, id);
  }

  @Get(':id/versions/:versionId')
  @ApiOperation({ summary: 'The text of an earlier version' })
  version(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Param('versionId', ParseUUIDPipe) versionId: string) {
    return this.documents.version(auth, id, versionId);
  }

  @Post(':id/versions/:versionId/restore')
  @HttpCode(200)
  @ApiOperation({ summary: 'Make an earlier version current; the replaced text is kept in the history' })
  restore(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Param('versionId', ParseUUIDPipe) versionId: string) {
    return this.documents.restore(auth, id, versionId);
  }
}
