import { Body, Controller, Delete, Get, Param, ParseUUIDPipe, Patch, Post, Query, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiProperty, ApiPropertyOptional, ApiQuery, ApiTags } from '@nestjs/swagger';
import {
  ArrayMaxSize,
  ArrayMinSize,
  IsArray,
  IsIn,
  IsNumber,
  IsOptional,
  IsString,
  IsUUID,
  MaxLength,
  MinLength,
  ValidateIf,
} from 'class-validator';
import { CurrentAuth } from '../../common/current-auth.decorator';
import { ApiTokenScope } from '../../common/api-scopes';
import { JwtAuthGuard } from '../../common/jwt-auth.guard';
import type { AuthContext } from '../../common/auth-context';
import { FOLDER_COLORS, WorkspacesService } from './workspaces.service';

const KINDS = ['open', 'closed'] as const;
const ROLES = ['owner', 'member'] as const;

export class CreateWorkspaceDto {
  @ApiProperty({ example: 'Marketing' })
  @IsString()
  @MinLength(1)
  @MaxLength(120)
  name!: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(2000)
  description?: string;

  @ApiPropertyOptional({ enum: KINDS, default: 'open', description: 'closed: only workspace members see its main boards' })
  @IsOptional()
  @IsIn(KINDS)
  kind?: (typeof KINDS)[number];
}

export class UpdateWorkspaceDto {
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
  @MaxLength(2000)
  description?: string | null;

  @ApiPropertyOptional({ enum: KINDS })
  @IsOptional()
  @IsIn(KINDS)
  kind?: (typeof KINDS)[number];
}

export class AddWorkspaceMembersDto {
  @ApiProperty({ type: [String] })
  @IsArray()
  @ArrayMinSize(1)
  @ArrayMaxSize(500)
  @IsUUID('all', { each: true })
  userIds!: string[];

  @ApiPropertyOptional({ enum: ROLES, default: 'member' })
  @IsOptional()
  @IsIn(ROLES)
  role?: (typeof ROLES)[number];
}

export class ChangeWorkspaceMemberRoleDto {
  @ApiProperty({ enum: ROLES })
  @IsIn(ROLES)
  role!: (typeof ROLES)[number];
}

export class CreateFolderDto {
  @ApiProperty({ example: 'Q3 launches' })
  @IsString()
  @MinLength(1)
  @MaxLength(120)
  name!: string;

  @ApiPropertyOptional({ enum: FOLDER_COLORS, default: 'grey' })
  @IsOptional()
  @IsIn(FOLDER_COLORS)
  color?: string;

  @ApiPropertyOptional({ nullable: true, description: 'A top-level folder of the same workspace (one level of nesting)' })
  @IsOptional()
  @ValidateIf((_, v) => v !== null)
  @IsUUID()
  parentFolderId?: string | null;
}

export class UpdateFolderDto {
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MinLength(1)
  @MaxLength(120)
  name?: string;

  @ApiPropertyOptional({ enum: FOLDER_COLORS })
  @IsOptional()
  @IsIn(FOLDER_COLORS)
  color?: string;

  @ApiPropertyOptional({ nullable: true, description: 'null moves the folder to the top level' })
  @IsOptional()
  @ValidateIf((_, v) => v !== null)
  @IsUUID()
  parentFolderId?: string | null;

  @ApiPropertyOptional({ description: 'Sort key among folders' })
  @IsOptional()
  @IsNumber()
  position?: number;
}

export class MoveBoardDto {
  @ApiPropertyOptional({ description: 'Target workspace (defaults to the current one)' })
  @IsOptional()
  @IsUUID()
  workspaceId?: string;

  @ApiPropertyOptional({ nullable: true, description: 'Folder in the target workspace; null = workspace root' })
  @IsOptional()
  @ValidateIf((_, v) => v !== null)
  @IsUUID()
  folderId?: string | null;
}

@ApiTags('workspaces')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@ApiTokenScope({ read: 'boards:read', write: 'boards:write' })
@Controller()
export class WorkspacesController {
  constructor(private readonly workspaces: WorkspacesService) {}

  @Get('workspaces')
  @ApiOperation({ summary: 'Workspaces you can see, with their folders and visible boards' })
  list(@CurrentAuth() auth: AuthContext) {
    return this.workspaces.list(auth);
  }

  @Post('workspaces')
  @ApiOperation({ summary: 'Create a workspace (you become its owner)' })
  create(@CurrentAuth() auth: AuthContext, @Body() dto: CreateWorkspaceDto) {
    return this.workspaces.create(auth, dto);
  }

  @Get('workspaces/:id')
  @ApiOperation({ summary: 'One workspace with folders, visible boards and (for members) its members' })
  get(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.workspaces.get(auth, id);
  }

  @Patch('workspaces/:id')
  @ApiOperation({ summary: 'Rename a workspace, change its description or open/closed kind (workspace owners, admins)' })
  update(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Body() dto: UpdateWorkspaceDto) {
    return this.workspaces.update(auth, id, dto);
  }

  @Delete('workspaces/:id')
  @ApiOperation({ summary: 'Delete a workspace (workspace owners, admins); 409 workspace_not_empty unless moveBoardsTo is given' })
  @ApiQuery({ name: 'moveBoardsTo', required: false, description: 'Workspace that receives the boards' })
  remove(
    @CurrentAuth() auth: AuthContext,
    @Param('id', ParseUUIDPipe) id: string,
    @Query('moveBoardsTo', new ParseUUIDPipe({ optional: true })) moveBoardsTo?: string,
  ) {
    return this.workspaces.remove(auth, id, moveBoardsTo);
  }

  @Get('workspaces/:id/members')
  @ApiOperation({ summary: 'Workspace members (anyone who can see the workspace)' })
  members(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.workspaces.listMembers(auth, id);
  }

  @Post('workspaces/:id/members')
  @ApiOperation({ summary: 'Add people to a workspace, or set their role (workspace owners, admins)' })
  addMembers(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Body() dto: AddWorkspaceMembersDto) {
    return this.workspaces.addMembers(auth, id, dto.userIds, dto.role ?? 'member');
  }

  @Patch('workspaces/:id/members/:userId')
  @ApiOperation({ summary: "Change someone's workspace role (workspace owners, admins)" })
  changeMemberRole(
    @CurrentAuth() auth: AuthContext,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('userId', ParseUUIDPipe) userId: string,
    @Body() dto: ChangeWorkspaceMemberRoleDto,
  ) {
    return this.workspaces.addMembers(auth, id, [userId], dto.role);
  }

  @Delete('workspaces/:id/members/:userId')
  @ApiOperation({ summary: 'Remove someone from a workspace (owners, admins; anyone may leave)' })
  removeMember(
    @CurrentAuth() auth: AuthContext,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('userId', ParseUUIDPipe) userId: string,
  ) {
    return this.workspaces.removeMember(auth, id, userId);
  }

  @Post('workspaces/:id/folders')
  @ApiOperation({ summary: 'Create a folder (or a sub-folder, one level deep) in a workspace' })
  createFolder(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Body() dto: CreateFolderDto) {
    return this.workspaces.createFolder(auth, id, dto);
  }

  @Patch('folders/:id')
  @ApiOperation({ summary: 'Rename, recolor, re-parent or reorder a folder' })
  updateFolder(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Body() dto: UpdateFolderDto) {
    return this.workspaces.updateFolder(auth, id, dto);
  }

  @Delete('folders/:id')
  @ApiOperation({ summary: 'Delete a folder; its boards and sub-folders move up one level' })
  deleteFolder(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.workspaces.deleteFolder(auth, id);
  }

  @Post('boards/:id/move')
  @ApiOperation({ summary: 'Move a board to another workspace and/or folder (board owners, admins)' })
  moveBoard(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Body() dto: MoveBoardDto) {
    return this.workspaces.moveBoard(auth, id, dto);
  }
}
